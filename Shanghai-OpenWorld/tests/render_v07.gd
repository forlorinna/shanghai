extends SceneTree

const Game = preload("res://game/main.tscn")
var game
var output := "res://builds/v0.7/screenshots"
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
	game.settings.crowds = .32
	game.settings.traffic_density = .44
	game.begin("new")
	var street := Vector3(-247,.08,-495)
	var shanghai: Vector3 = game.place("shanghai",false)
	var customs: Vector3 = game.place("customs",false)
	var swfc: Vector3 = game.place("swfc",false)
	_setup(street)
	var slot: Dictionary = game.streets.spawn_space(Vector3(-245,0,-528))
	game.spawn_car(0,slot.pos,slot.yaw,Color("#4e5662"))
	await _capture("01-street",Vector3(-255,2.4,-516),Vector3(-182,6,-472),14.0,0,5,false,59.0)
	_setup(shanghai+Vector3(48,198,26))
	await _capture("02-shanghai-glass",shanghai+Vector3(45,192,22),shanghai+Vector3(21,194,-7),14.6,1,5,false,56.0)
	_setup(customs+Vector3(28,.10,5))
	await _capture("03-bund-stone",customs+Vector3(25,4.4,7),customs+Vector3(15,6.2,2),15.0,0,5,false,57.0)
	_setup(Vector3(-1095,.18,-326))
	await _capture("04-bund-rain-night",Vector3(-1081,5.1,-323),Vector3(-1218,17,-384),20.2,4,5,false,66.0)

	_flight(street,.38)
	await _ticks(21)
	var actor: Vector3 = game.player.position
	await _capture("05-takeoff",actor+Vector3(4.9,1.6,6.4),actor+Vector3(0,.9,-1.2),14.0,0,5,true,59.0)

	_flight(Vector3(381,287,-66),1.83,3)
	Input.action_press("move_up")
	await _ticks(46)
	Input.action_release("move_up")
	actor = game.player.position
	await _capture("06-between-towers",actor+Vector3(12,4,12),actor+Vector3(-19,-3,-16),15.2,0,5,true,67.0)

	_flight(Vector3(-285,480,-634),.32)
	await _ticks(86)
	actor = game.player.position
	await _capture("07-pearl-hover",actor+Vector3(-25,7,-35),Vector3(-274,472,-645),16.4,1,5,true,67.0)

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
	await _capture("08-roof-landing",actor+Vector3(5.6,3,8),actor+Vector3(-2.0,.7,-2.8),16.1,0,5,true,60.0)

	_setup(Vector3(-185,500,-350))
	await _capture("09-aerial-500m",Vector3(741,500,530),Vector3(-431,116,-367),16.6,1,5,false,60.0)
	_setup(Vector3(-278,1000,-340))
	await _capture("10-aerial-1000m",Vector3(725,1000,713),Vector3(-475,63,-374),16.9,2,5,false,62.0)
	_flight(Vector3(-440,228,-469),PI*.5,4)
	Input.action_press("move_up")
	for ticks in 240:
		await physics_frame
		if game.player.position.x < -775.0:
			break
	Input.action_release("move_up")
	actor = game.player.position
	await _capture("11-huangpu-crossing",actor+Vector3(12.6,6.4,10.4),actor+Vector3(-158,-40,-120),17.35,1,5,true,68.0)
	_setup(street)
	await _capture("12-matched-standard",Vector3(-255,2.4,-516),Vector3(-182,6,-472),14.0,0,2,false,59.0)
	_setup(street)
	await _capture("12-matched-ultra",Vector3(-255,2.4,-516),Vector3(-182,6,-472),14.0,0,5,false,59.0)
	FileAccess.open(output.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(metrics,"  "))
	quit()
