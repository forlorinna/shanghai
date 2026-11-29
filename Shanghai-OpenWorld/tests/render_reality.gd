extends SceneTree

const Game = preload("res://game/main.tscn")
var game
var output := "res://builds/reality-v2/screenshots"
var selected := PackedStringArray()
var metrics: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _setup(actor: Vector3) -> void:
	game.still_photo = false
	game.ui.open("game")
	game.teleport(actor)
	game.yaw = 0.0
	game.pitch = -.24
	game.camera_mode = 0

func _flight(actor: Vector3, heading: float, gear := 2) -> void:
	_setup(actor)
	game.yaw = heading
	game.player.hero.rotation.y = heading
	game.press_action("flight")
	game.player.flight.gear = gear

func _capture(id: String, eye: Vector3, target: Vector3, hour: float, weather: int,
		preset := 5, hero := false, lens := 64.0) -> void:
	if not selected.is_empty() and id not in selected:
		return
	game.settings.quality = preset
	game.apply_settings()
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.visible = hero
	game.camera.position = eye
	game.camera.look_at(target)
	game.camera.fov = lens
	game.still_photo = true
	game.world.warm(eye)
	game.climate.hour = hour
	game.climate.weather = weather
	game.climate.wetness = .97 if weather == 4 else 0.0
	game.climate.tick(game,.12,game.player.position)
	game.world.landmarks.update_lod(eye,preset,1.0,.5)
	game.reflection.update_view(game,.3)
	RenderingServer.render_loop_enabled = true
	for _frame in (8 if weather == 4 else 5):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_png(output.path_join(id+".png")) != OK:
		push_error("Could not save " + id)
		quit(1)
		return
	var row := {"id":id, "width":img.get_width(), "height":img.get_height(),
		"renderer":str(RenderingServer.get_current_rendering_method()), "preset":preset,
		"camera_y":eye.y, "camera":[eye.x,eye.y,eye.z], "target":[target.x,target.y,target.z],
		"local_time":hour, "weather":weather, "fov":lens, "reality_world":game.world.reality_world,
		"tile_ms":game.world.mount_time_ms, "frame_times":str(game.rendering.frame_times()),
		"player_y":float(game.player.position.y), "flying":game.player.flight.active,
		"speed_kmh":float(game.player.velocity.length()*3.6), "chunks":game.world.loaded.size(),
		"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"static_mib":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0}
	metrics.append(row)
	print("SHOT ",JSON.stringify(row))
	RenderingServer.render_loop_enabled = false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	if args.size() > 1 and not args[1].is_empty():
		selected = args[1].split(",")
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled = false
	seed(7074)
	game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.lock_noon = false
	game.settings.reality_world = true
	game.apply_settings()
	game.settings.crowds = .32
	game.settings.traffic_density = .44
	game.begin("new")
	var pearl: Vector3 = game.place("pearl",false)
	var shanghai: Vector3 = game.place("shanghai",false)
	var swfc: Vector3 = game.place("swfc",false)
	var jinmao: Vector3 = game.place("jinmao",false)
	var peace: Vector3 = game.place("peace",false)
	var customs: Vector3 = game.place("customs",false)
	var street := Vector3(-247,.08,-495)
	_setup(street)
	var slot: Dictionary = game.streets.spawn_space(Vector3(-245,0,-528))
	var car = game.spawn_car(0,slot.pos,slot.yaw,Color("#4e5662"))
	await _capture("01-pearl-street",pearl+Vector3(60,2.4,109),pearl+Vector3(0,59,0),12.0,0,5,false,70.0)
	_setup(pearl+Vector3(-37,248,32))
	await _capture("02-pearl-glass",pearl+Vector3(-29,255,27),pearl+Vector3(0,263,0),12.0,0,5,false,63.0)
	_flight(pearl+Vector3(42,457,38),.4)
	await _ticks(36)
	var actor: Vector3 = game.player.position
	await _capture("03-pearl-summit",actor+Vector3(8,3,7),pearl+Vector3(0,439,0),14.0,0,5,true,65.0)
	_setup(shanghai+Vector3(58,1,46))
	await _capture("04-shanghai-podium",shanghai+Vector3(57,3.9,57),shanghai+Vector3(0,27,0),12.0,0,5,false,67.0)
	await _capture("05-shanghai-glass",shanghai+Vector3(33,192,25),shanghai+Vector3(15,192,9),14.6,1,5,false,57.0)
	await _capture("06-shanghai-roof",shanghai+Vector3(8,672,48),shanghai+Vector3(0,607,0),14.5,0,5,false,58.0)
	await _capture("07-jin-mao",jinmao+Vector3(126,390,-124),jinmao+Vector3(0,320,0),15.25,0,5,false,54.0)
	await _capture("08-swfc",swfc+Vector3(125,510,-150),swfc+Vector3(0,443,0),15.1,0,5,false,57.0)
	_setup(street)
	await _capture("09-skywalk",Vector3(-255,2.4,-516),Vector3(-182,6,-472),14.0,0,5,false,59.0)
	_setup(customs+Vector3(28,.1,5))
	await _capture("10-customs",customs+Vector3(60,5.5,26),customs+Vector3(0,27,1),12.1,0,5,false,68.0)
	_setup(peace+Vector3(38,.1,22))
	await _capture("11-peace-stone",peace+Vector3(29,5.9,27),peace+Vector3(14,7.8,20),15.0,0,5,false,55.0)
	_setup(Vector3(-1110,.25,-466))
	await _capture("12-bund-dusk",Vector3(-1047,30,-460),Vector3(-1188,42,-344),17.0+53.0/60.0,0,5,false,67.0)
	_setup(Vector3(-1095,.18,-326))
	var bund_slot: Dictionary = game.streets.spawn_space(Vector3(-1107,0,-379))
	var cab = game.spawn_car(3,bund_slot.pos,bund_slot.yaw,Color("#495c50"))
	game.enter_vehicle(cab)
	Input.action_press("move_up")
	await _ticks(35)
	Input.action_release("move_up")
	var driver_eye: Vector3 = cab.global_position + cab.global_basis.z*7.0 + Vector3.UP*3.2
	await _capture("13-bund-rain-drive",driver_eye,cab.global_position-cab.global_basis.z*18.0+Vector3.UP*2,20.2,4,5,false,68.0)
	if game.driving:
		game.leave_vehicle(true)
	_flight(Vector3(-808,16,-468),.5)
	await _ticks(24)
	actor = game.player.position
	await _capture("14-river-flight",actor+Vector3(2,2,7),Vector3(-296,80,-630),16.0,0,5,true,66.0)
	_setup(Vector3(-1050,0.25,-320))
	await _capture("15-river-surface",Vector3(-1030,5.4,-320),Vector3(-510,13,-607),15.4,0,5,false,67.0)
	for height in [100.0,300.0,500.0,1000.0,2000.0]:
		var identifier: String = {100.0:"16",300.0:"17",500.0:"18",1000.0:"19",2000.0:"20"}[height]+"-aerial-"+str(int(height))
		var eye := Vector3(742,height,531)
		await _capture(identifier,eye,Vector3(-520,32,-371),14.25,0,5,false,62.0)
	_setup(street)
	await _capture("21-car",car.position+car.global_basis*Vector3(3.1,1.34,-4.2),
		car.position+Vector3.UP*.64,14.0,0,5,false,62.0)
	await _capture("22-player",street+Vector3(2.5,1.9,3.6),street+Vector3(0,1.21,0),14.0,0,5,true,61.0)
	_flight(swfc+Vector3(0,508,2),-.64)
	await _ticks(45)
	game.press_action("flight")
	for tick_index in 340:
		await physics_frame
		if not game.player.flight.active:
			break
	await _ticks(12)
	actor = game.player.position
	if game.player.flight.active or absf(actor.y-492.15)>.4:
		push_error("Roof landing validation failed")
		quit(1)
		return
	await _capture("23-landable-roof",actor+Vector3(7.6,4,9),actor+Vector3(-2.0,.7,-2.8),16.1,0,5,true,67.0)
	_setup(street)
	await _capture("24-pavement",Vector3(-248,1.31,-522),Vector3(-237,.10,-509),12.0,0,5,false,63.0)
	var base_eye := Vector3(-331,73,-467)
	var base_look := Vector3(-104,108,-286)
	await _capture("25-reality",base_eye,base_look,16.7,0,5,false,63.0)
	game.settings.reality_world = false
	game.apply_settings()
	await _capture("25-performance",base_eye,base_look,16.7,0,5,false,63.0)
	FileAccess.open(output.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(metrics,"  "))
	quit()
