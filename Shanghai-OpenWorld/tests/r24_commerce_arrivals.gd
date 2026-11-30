extends SceneTree

const Game = preload("res://game/main.tscn")
const Commerce = preload("res://systems/lujiazui_commerce.gd")
const MODELS := {
	"ifc_mall":"-1_-1",
	"ifc_south":"-1_-2",
	"ifc_north":"-1_-2",
	"super_brand_mall":"-2_-2",
}
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ") + description)
	if not ok:
		failures += 1

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 1
	game.settings.traffic = false
	game.settings.reality_world = false
	game.apply_settings()
	game.begin("free")
	var spawn: Vector3 = game.player.global_position
	game.settings.language = "zh"
	game.ui.open("map")
	var atlas: Control = game.ui.map_control
	var pairs: Array[Vector3] = []
	for key: String in Commerce.PLACES:
		atlas.select_commerce(key)
		var point := Commerce.arrival(key)
		_check(atlas.selected_commerce == key and atlas.selected.is_equal_approx(point), key+" selects its own arrival marker")
		game.set_destination(atlas.selected)
		_check(game.itinerary.size() >= 2 and game.itinerary[-1].is_equal_approx(Vector2(point.x, point.z)), key+" road graph reaches the ground arrival point")
		pairs.append(point)
		_check(game.player.global_position.distance_to(spawn) < .15, key+" route selection leaves the player at the start")
	_check(pairs[0].distance_to(pairs[1]) > 200, "two commercial destinations are geographically distinct")
	atlas.select_station("lujiazui")
	_check(atlas.selected_commerce.is_empty(), "metro selection clears commercial selection")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		atlas.select_commerce("ifc_mall")
		await _capture(args[0].path_join("commercial_map.png"))
	game.ui.open("game")
	game.clear_destination()
	for use_reality in [false,true]:
		game.settings.reality_world = use_reality
		game.apply_settings()
		var mode := "Reality" if use_reality else "Performance"
		for key: String in MODELS:
			var tile: String = MODELS[key]
			var row := tile.split("_")
			game.world.warm(Vector3((float(row[0])+.5)*256, .1, (float(row[1])+.5)*256))
			var piece: Node3D = game.world.loaded[tile]
			var near := piece.get_node_or_null(key+"_near")
			var far := piece.get_node_or_null(key+"_far")
			_check(near != null and near.get_meta("source_mesh","").ends_with(key+"_near.glb"), mode+" actual authored near: "+key)
			_check(far != null and far.get_meta("source_mesh","").ends_with(key+"_far.glb"), mode+" actual authored far: "+key)
			_check(game.world.city_skyline.has_node(key+"_far"), mode+" actual authored skyline: "+key)
			var legacy := false
			for record: Array in piece.get_meta("building_records", []):
				legacy = legacy or record[0] == _osm_id(key)
			_check(not legacy, mode+" no duplicate visible legacy shell: "+key)
		for key: String in Commerce.PLACES:
			await _walk_from_curb(game,key,mode)
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		await _record_street_comparison(game,args[0])
	print("COMMERCE_RESULT ", failures)
	quit(0 if failures == 0 else 1)

func _osm_id(key: String) -> String:
	var ids := {"ifc_south":"164968674", "ifc_north":"423304682"}
	return Commerce.PLACES[key].osm_way if Commerce.PLACES.has(key) else ids[key]

func _walk_from_curb(game, key: String, mode: String) -> void:
	var target := Commerce.arrival(key)
	var approach := target + Vector3(6.0, .12, 0)
	game.teleport(approach)
	game.yaw = PI*.5
	await physics_frame
	game.touch_vector = Vector2(0,-.88)
	var left := true
	for frame in 180:
		await physics_frame
		if game.player.global_position.distance_to(target) < .33:
			left = false
			break
	game.touch_vector = Vector2.ZERO
	_check(not left, mode+" player walked from curb to "+key+" distance %.2fm" % game.player.global_position.distance_to(target))

func _record_street_comparison(game, output: String) -> void:
	game.ui.hide()
	game.still_photo = true
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	for use_reality in [false,true]:
		game.settings.reality_world = use_reality
		game.apply_settings()
		for key: String in Commerce.PLACES:
			var arrival := Commerce.arrival(key)
			var offset := Vector3(17,2.1,25) if key == "ifc_mall" else Vector3(13,2.1,33)
			game.world.warm(arrival)
			game.camera.position = arrival+offset
			game.camera.look_at(Commerce.PLACES[key].facade)
			await _capture(output.path_join("%s-%s.png" % [key,"reality" if use_reality else "performance"]))

func _capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path) == OK,"Godot screenshot "+path.get_file())
