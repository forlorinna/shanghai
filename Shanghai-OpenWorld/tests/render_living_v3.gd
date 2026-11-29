extends SceneTree

const Scene = preload("res://game/main.tscn")
var game
var out := ""
var scenes: Array = []

func _initialize() -> void:
	call_deferred("_run")

func shot(id: String, eye: Vector3, target: Vector3, change: Dictionary, fov := 57.0, hud := false) -> void:
	game.ui.open("game" if hud else "pause")
	game.ui.visible = hud
	game.still_photo = not hud
	game.player.hero.visible = hud
	game.camera.position = eye
	game.camera.look_at(target)
	game.camera.fov = fov
	game.world.warm(eye)
	game.climate.apply_controls(game,change)
	game.world.landmarks.update_lod(eye,game.quality,1.1,.5)
	game.reflection.update_view(game,.5)
	RenderingServer.render_loop_enabled = true
	for frame in (11 if game.climate.precipitation.z>.04 else 5):
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.save_png(out.path_join(id+".png"))==OK)
	var crowd: Dictionary = game.streets.crowd_counts(target,game.camera)
	var state: Dictionary = game.climate.snapshot()
	var entry := {"id":id,"eye":eye,"target":target,"fov":fov,"clock":state.hour,"date":game.climate.date_at(),
		"weather":state.weather,"snow":state.snow,"bund":game.climate.bund_light,"east":game.climate.pudong_light,
		"active_facade_lights":game.climate.bund_facades.current_count,"renderer":str(RenderingServer.get_current_rendering_method()),
		"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"crowd":crowd,
		"trail_segments":game.climate.tracks.points.size(),"tile_ms":game.world.mount_time_ms,
		"static_mib":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0}
	scenes.append(entry)
	print("CAPTURE ",JSON.stringify(entry))
	RenderingServer.render_loop_enabled = false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	seed(31246)
	RenderingServer.render_loop_enabled = false
	game = Scene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.reality_world = true
	game.settings.quality = 5
	game.settings.crowds = .9
	game.apply_settings()
	game.begin("free")
	if "river" in args:
		var change := {"hour":23.+41./60.,"weather":0,"light_mode":2,"clock_locked":true,"weather_locked":true}
		var eye := Vector3(-645,11,-188)
		var target := Vector3(-1100,37,-418)
		await shot("river-2341-off",eye,target,change,65.)
		change.light_mode = 1
		await shot("river-2341-on",eye,target,change,65.)
		FileAccess.open(out.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(scenes,"  "))
		quit()
		return
	var peace: Vector3 = game.place("peace",false)
	var aurora: Vector3 = game.place("aurora",false)
	var customs: Vector3 = game.place("customs",false)
	var hsbc: Vector3 = game.place("hsbc",false)
	var pearl: Vector3 = game.place("pearl",false)
	var bank := peace+Vector3(88,14,59)
	var focus := peace+Vector3(6,25,16)
	var aurora_eye := aurora+Vector3(-159,19,52)
	var aurora_at := aurora+Vector3(0,89,0)
	var late := 23.+41./60.
	var opts := [
		["noon",12.,0],["1930-on",19.5,1],["2341-off",late,2],["2341-on",late,1],
	]
	for option in opts:
		var change := {"hour":option[1],"weather":0,"light_mode":option[2],"snow":0.0,"wetness":0.0,"clock_locked":true,"weather_locked":true}
		await shot("bund-"+option[0],bank,focus,change)
		await shot("aurora-"+option[0],aurora_eye,aurora_at,change,54.)
	await shot("peace-street",peace+Vector3(29,5.9,27),peace+Vector3(14,7.8,20),{"hour":15.,"light_mode":0},55.)
	await shot("peace-side",peace+Vector3(25,19,87),peace+Vector3(8,29,23),{"hour":12.,"light_mode":0},58.)
	await shot("customs-night",customs+Vector3(69,13,24),customs+Vector3(0,29,0),{"hour":19.5,"light_mode":1},62.)
	await shot("hsbc-night",hsbc+Vector3(75,14,35),hsbc+Vector3(0,27,0),{"hour":19.5,"light_mode":1},59.)
	await shot("pearl-low-fly",pearl+Vector3(72,17,135),pearl+Vector3(0,64,0),{"hour":12.,"light_mode":0},68.)
	var street := Vector3(-248,1.75,-522)
	var street_look := Vector3(-178,7,-463)
	var roof := Vector3(480,497,-70)
	var roof_look := Vector3(468,491.82,-84)
	for option in [
		["clear",0,0.0,12.0,0,16.],["light",9,.23,12.0,0,-2.],["heavy",11,.62,12.0,0,-4.],
		["blizzard",12,1.,12.0,0,-9.],["night",11,.5,19.5,1,-5.],["melt",0,.29,12.,0,19.],
	]:
		var change := {"hour":option[3],"weather":option[1],"snow":option[2],"light_mode":option[4],
			"temperature":option[5],"wetness":.47 if option[0]=="melt" else 0.0}
		await shot("street-snow-"+option[0],street,street_look,change,60.)
		await shot("roof-snow-"+option[0],roof,roof_look,change,64.)
	game.ui.open("game")
	game.still_photo = false
	game.climate.apply_controls(game,{"weather":11,"snow":.69,"temperature":-4.})
	var slot: Dictionary = game.streets.spawn_space(Vector3(-245,0.,-528))
	var car = game.spawn_car(0,slot.pos,slot.yaw,Color("#314759"))
	game.teleport(slot.pos)
	game.enter_vehicle(car)
	Input.action_press("move_up")
	for frame in 115:
		await physics_frame
	Input.action_release("move_up")
	var back: Vector3 = car.global_basis.z
	var stop: Vector3 = car.position
	await shot("wet-snow-vehicle-tracks",stop+back*9.0+Vector3.UP*3.0,stop+Vector3.UP*.23,{},55.)
	game.leave_vehicle(true)
	game.still_photo = false
	game.teleport(Vector3(-792,100,-475))
	game.ui.open("game")
	game.press_action("flight")
	game.ui.force_touch = true
	game.ui.open("game")
	for frame in 15:
		await physics_frame
	var actor: Vector3 = game.player.position
	await shot("flight-hud",actor+Vector3(7,4,12),Vector3(-243,200,-551),{"hour":18.2,"weather":0,"snow":0.,"wetness":0.},60.,true)
	FileAccess.open(out.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(scenes,"  "))
	quit()
