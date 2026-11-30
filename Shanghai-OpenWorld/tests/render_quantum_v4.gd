extends SceneTree

const GameScene = preload("res://game/main.tscn")
const Quality = preload("res://systems/quality.gd")
const AFTERNOON := 18.0 + 4.0 / 60.0
const EYE := Vector3(568, 342, 235)
const TARGET := Vector3(142, 80, -363)
var game
var output: String
var frames: Array = []
var traces: FileAccess
var checks_failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	seed(43192)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 4
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game, {"hour":AFTERNOON,"weather":1,"clock_locked":true,"weather_locked":true})
	if "asset-closeups" in args:
		game.climate.apply_controls(game,{"hour":12.,"weather":0})
		await _shot("bench-and-railing",Vector3(-1123.1,1.71,-437.2),Vector3(-1117.2,1.30,-445.2))
		await _shot("palace-corner",Vector3(-1189,8,-549),Vector3(-1233,17,-519))
		var bench_instances := 0
		for item in game.world.find_children("BundScanBenches","MultiMeshInstance3D",true,false):
			bench_instances += item.multimesh.instance_count
		_check(bench_instances > 0,"Baked map contains %d actual CC0 bench instances in mounted tiles" % bench_instances)
		FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
		quit(checks_failed)
		return
	await _shot("financial-342-cloud", EYE, TARGET)
	if "isolate" in args:
		game.climate.sun.shadow_enabled = false
		await _shot("financial-no-shadow", EYE, TARGET)
		game.climate.sun.shadow_enabled = true
		RenderingServer.global_shader_parameter_set("diagnostic_plain",true)
		await _shot("financial-plain-material", EYE, TARGET)
		RenderingServer.global_shader_parameter_set("diagnostic_plain",false)
		_set_layer(["paint"], false)
		await _shot("financial-no-paint", EYE, TARGET)
		_set_layer(["paint"], true)
		_set_layer(["SliceDrive","roads","footways","SlicePaved"], false)
		await _shot("financial-no-roads", EYE, TARGET)
		_set_layer(["SliceDrive","roads","footways","SlicePaved"], true)
		_set_layer(["ground","BackingLand","Contact"], false)
		await _shot("financial-no-ground-contact", EYE, TARGET)
		_set_layer(["ground","BackingLand","Contact"], true)
	var peace: Vector3 = game.place("peace",false)
	await _shot("bund-1m7-cloud", peace+Vector3(64,1.62,53), peace+Vector3(0,23,1))
	if "details" in args:
		var palace: Vector3 = game.place("peace",false) + Vector3(22,0,58)
		for mood in [["noon",12.,0,0],["1930-on",19.5,0,1],["2341-off",23.+41./60.,0,2],["2341-on",23.+41./60.,0,1],["rain",19.5,4,1]]:
			game.climate.apply_controls(game,{"hour":mood[1],"weather":mood[2],"light_mode":mood[3]})
			await _shot("bund-"+mood[0],palace+Vector3(75,4,-22),palace+Vector3(-4,15,5))
		game.climate.apply_controls(game,{"hour":12.,"weather":0,"light_mode":0})
		await _shot("bund-promenade",Vector3(-1080,1.74,-431),Vector3(-1099,1.8,-526))
	if "heights" in args:
		for altitude in [17,100,300,500,1000]:
			await _shot("financial-%d" % altitude,Vector3(EYE.x,altitude,EYE.z),TARGET)
	var swfc: Vector3 = game.place("swfc",false)
	for angle in [0.12, 1.02, PI+0.12]:
		var opening := swfc + Vector3.UP*453.0
		var offset := Vector3(0,0,98).rotated(Vector3.UP,angle)
		await _shot("swfc-%d" % roundi(rad_to_deg(angle)), opening+offset, opening)
	if "details" in args:
		game.still_photo = false
		game.teleport(Vector3(-720,342,-447))
		game.ui.force_touch = true
		game.ui.open("game")
		game.ui.show()
		game.press_action("flight")
		await _shot("flight-map",Vector3(-725,346,-452),Vector3(-260,60,-470))
	await _run_checks()
	FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	print("RESULT ",checks_failed," failure(s)")
	quit(checks_failed)

func _set_layer(names: Array, enabled: bool) -> void:
	for label in names:
		for item in game.world.find_children(label,"MeshInstance3D",true,false):
			item.visible = enabled

func _shot(id: String, eye: Vector3, target: Vector3) -> void:
	game.camera.position = eye
	game.camera.look_at(target)
	game.camera.fov = 57.0
	game.camera.near = Quality.camera_near(eye.y,false,eye.y >= 17.0)
	game.world.warm(eye)
	for tick in 45:
		game.world.stream(eye,0.14)
	game.world.landmarks.update_lod(eye,game.quality,1.0,1.0)
	# Hold the same world state while changing diagnostic layers.
	var timings: Array[float] = []
	var start := Time.get_ticks_usec()
	for frame in 5:
		await process_frame
		var end := Time.get_ticks_usec()
		timings.append((end-start)/1000.0)
		start = end
	timings.sort()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(output.path_join(id+".png"))==OK)
	var record := {"id":id,"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],
		"fov":game.camera.fov,"near":game.camera.near,"far":game.camera.far,"clock":game.climate.hour,
		"weather":game.climate.weather,"date":game.climate.date_at(),"quality":game.quality,
		"renderer":str(RenderingServer.get_current_rendering_method()),"version":ProjectSettings.get_setting("application/config/version"),
		"map":"Reality" if game.world.reality_world else "Performance","tiles":game.world.loaded.keys(),
		"sample_frame_ms":{"median":timings[2],"max_of_5":timings[4]},
		"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"mount_ms":game.world.mount_time_ms,"static_mib":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0}
	frames.append(record)
	print("CAPTURE ", JSON.stringify(record))
	if game.world.has_method("trace_visible_assets"):
		for row in game.world.trace_visible_assets(game.camera):
			row["view"] = id
			traces.store_line(JSON.stringify(row))

func _run_checks() -> void:
	if not game.world.has_method("trace_visible_assets"):
		return
	var swfc: Node3D = game.world.landmarks.get_node("swfc")
	var query := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ONE,16)
	for height in [428.0,454.0,470.0,485.0]:
		query.from = swfc.to_global(Vector3(0,height,42))
		query.to = swfc.to_global(Vector3(0,height,-42))
		var hit := not swfc.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		_check(hit == (height==428.0 or height==485.0), "SWFC physical aperture at %s m" % height)
	var jamb := 23.0 if "--v08-legacy-models" in OS.get_cmdline_user_args() else 31.0
	query.from = swfc.to_global(Vector3(jamb,454,42))
	query.to = swfc.to_global(Vector3(jamb,454,-42))
	_check(not swfc.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),"Side jamb still collides")
	var checks_data: Array = game.world.trace_visible_assets(game.camera)
	_check(not checks_data.is_empty(),"Runtime trace records mounted assets")
	_check(Quality.camera_near(342.0,false,true) > .9 and is_equal_approx(Quality.camera_near(342.0,true,true),.13),
		"Aerial and first-person clipping remain independent")
	if game.ui.screen=="game":
		var atlas: Control = game.ui.hud.find_children("*","Control",true,false).filter(
			func(node: Control): return node.get_script() == preload("res://ui/atlas.gd"))[0]
		_check(atlas.road_strokes.size() > 0, "OSM road vectors remain present over the river")

func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		checks_failed += 1
