extends SceneTree
## Follow the normal ground-road vehicle path under the independent Pearl Ring.
const Game = preload("res://game/main.tscn")
const Atlas = preload("res://ui/atlas.gd")
const ROAD_IDS := ["8793738", "1298040459", "1298040457", "1108472459",
	"1126658992", "1108464062", "1108472460"]
const SHORT_ID := "1298040457"
var game: Node3D
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failed += 1

func _run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 1
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	var roads := {}
	for row: Array in game.world.data.roads:
		roads[row[0]] = row
	_check(roads.has(SHORT_ID), "1.79 m road connection in live city data")
	if not roads.has(SHORT_ID):
		quit(1)
		return
	var nodes := PackedVector2Array()
	for id in ROAD_IDS:
		var row: Array = roads[id]
		_check(row[2] == 1 and row[5].lanes == 3, "one-way three-lane ground segment " + id)
		var way := PackedVector2Array()
		for pair in row[3]:
			way.append(Vector2(pair[0], pair[1]))
		for i in range(1, way.size()):
			var a: int = game.streets.point_ids[way[i-1]]
			var b: int = game.streets.point_ids[way[i]]
			_check(game.streets.graph.are_points_connected(a, b, false)
				and not game.streets.graph.are_points_connected(b, a, false), "directed AStar edge " + id)
		if not nodes.is_empty():
			_check(nodes[-1] == way[0], "closed real-world endpoint " + id)
			way.remove_at(0)
		nodes.append_array(way)
	_check(nodes[0] == nodes[-1], "all seven ground arcs form a continuous directed circuit")

	var stub: Array = roads[SHORT_ID][3]
	var short_start := Vector2(stub[0][0], stub[0][1])
	var short_end := Vector2(stub[-1][0], stub[-1][1])
	var short_track := {}
	for item: Array in game.streets.track_entries[short_start]:
		if item[0].roundabout and item[0].length < 2.0:
			short_track = item[0]
	_check(not short_track.is_empty() and not game.streets.tracks.has(short_track),
		"AI registers the stub only as a junction, not a spawn site")
	if not short_track.is_empty():
		var entry := {"feature": short_track, "heading": 1, "distance": short_track.length}
		_check(game.streets._advance(entry, short_end, short_start.direction_to(short_end)),
			"AI crosses the short segment to an exact mapped endpoint")
		var next: Curve2D = entry.feature.line
		_check(next.get_point_position(0) == short_end and entry.heading == 1,
			"AI stays in permitted direction at the west junction")

	var origin: Vector3 = game.world.skywalk.position
	_check(game.world.skywalk.bridges.ring[0][1] > 7.0,
		"Pearl Ring is independently loaded above street level")
	_check(game.place("lz_roundabout", true).distance_to(game.place("lz_mingzhu_ring", true)) > 15.0,
		"separate road and footbridge street navigation anchors")
	game.world.warm(origin)
	await physics_frame
	await physics_frame
	await _drive(nodes)
	if "visual" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _capture(origin)
	print("LUJIAZUI_R24_RESULT ", failed)
	quit(0 if failed == 0 else 1)

func _drive(nodes: PackedVector2Array) -> void:
	var path := Curve2D.new()
	path.bake_interval = .45
	for point in nodes:
		path.add_point(point)
	var waypoints := PackedVector2Array()
	var length := path.get_baked_length()
	for index in range(ceil(length / 3.0) + 1):
		var distance := minf(float(index) * 3.0, length)
		var at := path.sample_baked(distance)
		var look := path.sample_baked(fposmod(distance - 1.4, length)).direction_to(
			path.sample_baked(fposmod(distance + 1.4, length)))
		waypoints.append(at + Vector2(-look.y, look.x) * 1.5)
	var heading := waypoints[0].direction_to(waypoints[1])
	var car: CharacterBody3D = game.spawn_car(0, Vector3(waypoints[0].x, .10, waypoints[0].y),
		atan2(-heading.x, -heading.y))
	game.enter_vehicle(car)
	var target := 1
	var restart_done := false
	for frame in 4600:
		var at := Vector2(car.position.x, car.position.z)
		while target < waypoints.size() and at.distance_to(waypoints[target]) < 2.6:
			target += 1
		if target == waypoints.size():
			print("LZ_R24_DRIVE frames ", frame, " tracked_length_m ", snappedf(length,.1),
				" model 0 stopped_and_restarted ", restart_done)
			_check(restart_done, "stop and restart on the real ground circuit")
			game.touch_flags.clear()
			return
		if not restart_done and target > waypoints.size() / 2:
			game.touch_flags.clear()
			game.touch_flags.handbrake = true
			for brake_frame in 45:
				await physics_frame
			if absf(car.speed) > .20:
				break
			game.touch_flags.clear()
			restart_done = true
		var look := at.direction_to(waypoints[target])
		var goal_yaw := atan2(-look.x, -look.y)
		var turn_error := wrapf(goal_yaw - car.rotation.y, -PI, PI)
		game.touch_flags.steer_left = turn_error > .085
		game.touch_flags.steer_right = turn_error < -.085
		game.touch_flags.accelerate = car.speed < 6.0
		await physics_frame
	game.touch_flags.clear()
	_check(false, "ground vehicle failed to follow the circuit at waypoint %d position %s" % [target, car.position])

func _capture(origin: Vector3) -> void:
	var args := OS.get_cmdline_user_args()
	var prefix := args[args.find("visual") + 1]
	game.ui.hide()
	game.player.hide()
	var frame := Camera3D.new()
	frame.projection = Camera3D.PROJECTION_ORTHOGONAL
	frame.size = 295.0
	frame.far = 450.0
	root.add_child(frame)
	frame.position = origin + Vector3(0, 196, 0)
	frame.look_at(origin, Vector3.FORWARD)
	frame.make_current()
	for index in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(prefix + "-orthographic.png")
	var atlas := Atlas.new()
	atlas.game = game
	atlas.position = Vector2(280, 50)
	atlas.size = Vector2(640, 500)
	atlas.zoom = 7
	root.add_child(atlas)
	atlas.midpoint = atlas._meters_to_uv(origin)
	for index in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(prefix + "-atlas.png")
	atlas.queue_free()
	frame.queue_free()
