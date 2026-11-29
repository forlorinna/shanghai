extends SceneTree

const Game = preload("res://game/main.tscn")
var game
var output := "res://builds/v0.8/screenshots"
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
		"camera_y":eye.y, "player_y":float(game.player.position.y), "flying":game.player.flight.active,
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
	if args.size() > 1:
		selected = args[1].split(",")
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled = false
	seed(7074)
	game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.lock_noon = false
	game.settings.crowds = .32
	game.settings.traffic_density = .44
	game.begin("new")
	var street := Vector3(-247,.08,-495)
	var pearl: Vector3 = game.place("pearl",false)
	var shanghai: Vector3 = game.place("shanghai",false)
	var customs: Vector3 = game.place("customs",false)
	var swfc: Vector3 = game.place("swfc",false)
	_setup(street)
	var slot: Dictionary = game.streets.spawn_space(Vector3(-245,0,-528))
	game.spawn_car(0,slot.pos,slot.yaw,Color("#4e5662"))
	await _capture("01-noon",Vector3(-255,2.4,-516),Vector3(-182,6,-472),12.0,0,5,false,59.0)
	await _capture("02-golden",Vector3(-282,35,-414),Vector3(-165,54,-558),17.35,0,5,false,63.0)
	await _capture("03-night",Vector3(-285,32,-414),Vector3(-171,64,-574),20.2,0,5,false,63.0)
	_setup(pearl+Vector3(0,6,-50))
	await _capture("04-pearl-near",pearl+Vector3(-37,62,64),pearl+Vector3(0,96,0),12.0,0,5,false,64.0)
	_flight(pearl+Vector3(55,300,-40),.37)
	await _ticks(40)
	var actor: Vector3 = game.player.position
	await _capture("05-pearl-300m",actor+Vector3(6,4,-11),pearl+Vector3(0,285,0),12.0,0,5,true,68.0)
	_flight(Vector3(741,500,530),.6)
	await _ticks(15)
	await _capture("06-aerial-500m",Vector3(741,500,530),Vector3(-431,116,-367),14.25,0,5,false,60.0)
	_flight(Vector3(725,1000,713),.6)
	await _ticks(15)
	await _capture("07-aerial-1000m",Vector3(725,1000,713),Vector3(-475,63,-374),14.25,0,5,false,62.0)
	_setup(shanghai+Vector3(48,198,26))
	await _capture("08-glass",shanghai+Vector3(45,192,22),shanghai+Vector3(21,194,-7),14.6,1,5,false,56.0)
	_setup(customs+Vector3(28,.10,5))
	await _capture("09-stone",customs+Vector3(25,4.4,7),customs+Vector3(15,6.2,2),15.0,0,5,false,57.0)
	_setup(Vector3(-1080,.2,-318))
	await _capture("10-huangpu",Vector3(-1050,12,-320),Vector3(-565,8,-606),15.1,0,5,false,70.0)
	_flight(swfc+Vector3(0,508,2),-.64)
	await _ticks(45)
	game.press_action("flight")
	for ticks in 340:
		await physics_frame
		if not game.player.flight.active:
			break
	await _ticks(12)
	actor = game.player.position
	if game.player.flight.active or absf(actor.y-492.17)>.4:
		push_error("Roof landing did not settle before screenshot")
		quit(1)
		return
	await _capture("11-rooftop",actor+Vector3(7.6,4,9),actor+Vector3(-2.0,.7,-2.8),16.1,0,5,true,67.0)
	_setup(street)
	await _capture("12-matched-street",Vector3(-255,2.4,-516),Vector3(-182,6,-472),14.0,0,5,false,59.0)
	_setup(Vector3(-1095,.18,-326))
	await _capture("13-bund-rain",Vector3(-1081,5.1,-323),Vector3(-1218,17,-384),20.2,4,5,false,66.0)
	FileAccess.open(output.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(metrics,"  "))
	quit()
