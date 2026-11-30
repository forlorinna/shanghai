extends SceneTree
## Desktop capture harness using the same player input and physical vehicle as the local game.
const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
const RING := ["8793738","1298040459","1298040457","1108472459","1126658992","1108464062","1108472460"]
var game: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2)
	var mode := args[0]
	assert(mode in ["ring","bridge"])
	var output := args[1]
	DirAccess.make_dir_recursive_absolute(output)
	game = Game.instantiate()
	root.add_child(game)
	game.settings.merge({"auto":false,"traffic":false,"crowds":0.0,"quality":0,"aa":0,"reality_world":true},true)
	game.apply_settings()
	game.begin("free")
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var curve := _route(mode)
	var offset := 1.6 if mode=="ring" else 2.4
	var start := _lane(curve,2.0,offset)
	var tangent := start.direction_to(_lane(curve,6.0,offset))
	var car: CharacterBody3D = game.spawn_car(Car.RANGE_ROVER_SPORT,Vector3(start.x,.16,start.y),atan2(-tangent.x,-tangent.y))
	game.world.warm(car.position)
	game.teleport(car.position-car.global_basis.x*2.1+Vector3.UP*.10)
	game.yaw = car.rotation.y-1.64
	game.pitch = -.14
	game._camera(.12,true)
	await physics_frame
	for frame in 12:
		await process_frame
	await _snapshot(output,"next-to-vehicle")
	print("L494_RECORD_READY ",mode)
	for frame in 8:
		await process_frame
	game.press_action("vehicle")
	check(game.driving==car,"player vehicle action entered the real car")
	var begin := car.position
	var stepped := false
	var target := 5.0
	for frame in 3800:
		var waypoint := _lane(curve,target,offset)
		var local := Vector2(car.position.x,car.position.z)
		if local.distance_to(waypoint)<3.2:
			target += 3.0
			if target>=curve.get_baked_length()-2.0:
				print("L494_RECORD_RESULT ",mode," completed at ",frame," frames")
				quit()
				return
			waypoint = _lane(curve,target,offset)
		var direction := local.direction_to(waypoint)
		var error := wrapf(atan2(-direction.x,-direction.y)-car.rotation.y,-PI,PI)
		game.touch_flags.steer_left = error>.07
		game.touch_flags.steer_right = error<-.07
		game.touch_flags.accelerate = car.speed<6.3
		if not stepped and begin.distance_to(car.position)>(4.0 if mode=="ring" else 36.0):
			stepped = true
			await _snapshot(output,mode+"-moving")
			print("L494_CAPTURE_MOVING ",mode," ",car.position," speed ",car.speed)
		await physics_frame
	print("L494_RECORD_RESULT ",mode," timed out")
	quit(1)

func _route(mode: String) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = .50
	if mode=="bridge":
		var ways: Array = game.world.transport.bridge_ways
		for pair in [ways[1].local_xz.front(),ways[0].local_xz.front(),ways[0].local_xz.back(),ways[2].local_xz.back()]:
			curve.add_point(Vector2(pair[0],pair[1]))
	else:
		var roads := {}
		for record in game.world.data.roads:
			roads[record[0]] = record[3]
		for key in RING:
			for node in roads[key]:
				var p := Vector2(node[0],node[1])
				if curve.point_count == 0 or p!=curve.get_point_position(curve.point_count-1):
					curve.add_point(p)
	return curve

func _lane(curve: Curve2D, distance: float, offset: float) -> Vector2:
	var start := curve.sample_baked(distance)
	var heading := curve.sample_baked(maxf(0.0,distance-1.3)).direction_to(curve.sample_baked(distance+1.3))
	return start+Vector2(-heading.y,heading.x)*offset

func _snapshot(path: String, label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK)

func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		quit(1)
