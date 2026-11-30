extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.merge({"auto":false, "traffic":false, "crowds":0.0, "quality":2,
		"lock_noon":false, "city_theme":0, "reality_world":true}, true)
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game, {"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var initial: Dictionary = game.climate.snapshot()
	var jinmao: Node3D = game.world.landmarks.get_node("jinmao")
	var reference: Dictionary = {}
	var palette: Array[Dictionary] = []
	for child in jinmao.get_children():
		if child.scene_file_path.is_empty():
			continue
		var surfaces: Dictionary = {}
		for item: MeshInstance3D in child.find_children("*","MeshInstance3D",true,false):
			var matte: Material = item.mesh.surface_get_material(0)
			var override: ShaderMaterial = item.material_override as ShaderMaterial
			if not override or not matte:
				continue
			surfaces[matte.resource_name] = override
			palette.append({
				"model":child.scene_file_path,
				"slot":matte.resource_name,
				"tone":Color(override.get_shader_parameter("finish")).to_html(false),
				"roughness":override.get_shader_parameter("rough"),
				"metallic":override.get_shader_parameter("metal"),
				"reflection":override.get_shader_parameter("facade_reflection"),
				"color_texture":override.get_shader_parameter("color_tex").resource_path,
				"normal_texture":override.get_shader_parameter("normal_tex").resource_path,
				"orm_texture":override.get_shader_parameter("arm_tex").resource_path,
			})
		var glazing := surfaces.get("Glazing") as ShaderMaterial
		var frame := surfaces.get("JinMaoTrim") as ShaderMaterial
		_check(glazing != null and glazing.get_shader_parameter("finish") == Color("#43555e"),
			"%s facing glass is dark blue-gray" % child.scene_file_path)
		_check(frame != null and frame.get_shader_parameter("finish") == Color("#a8adb0"),
			"%s stainless trim is independently calibrated" % child.scene_file_path)
		_check(frame != null and frame.get_shader_parameter("metal") > 0.6 and glazing != null
			and is_zero_approx(glazing.get_shader_parameter("metal")), "metal and glazing have distinct PBR inputs")
		reference[child.scene_file_path] = FileAccess.get_sha256(child.scene_file_path)
	_check(reference.size() == 2, "both authored Jin Mao LODs were inspected")
	var anchor := jinmao.position
	var screenshots := DisplayServer.get_name() != "headless"
	if screenshots and not args.has("themes-only"):
		await _shot("jinmao-podium", anchor+Vector3(-117,19.6,39.5), anchor+Vector3(-58,11.5,-8))
		await _shot("jinmao-crown", anchor+Vector3(-63,375,85), anchor+Vector3(0,382,0))
		await _shot("jinmao-medium", anchor+Vector3(-360,190,-155), anchor+Vector3(0,210,0))
		await _shot("jinmao-far", anchor+Vector3(-840,275,-380), anchor+Vector3(0,227,0))
	var environment_states: Array[Dictionary] = []
	for i in game.climate.CITY_THEME_EN.size():
		game.climate.set_city_theme(game,i)
		var climate = game.climate
		_check(climate.visual_theme == i, "theme %d is active in the game world" % i)
		_check(climate.snapshot() == initial, "theme %d leaves the saved environment intact" % i)
		var config := ConfigFile.new()
		_check(config.load("user://preferences.cfg") == OK and config.get_value("settings","city_theme") == i,
			"theme %d round-trips through the standard preference file" % i)
		environment_states.append({"theme":i, "visible_hour":climate.display_hour(), "visible_weather":climate.display_weather(),
			"solar_elevation":climate.solar_elevation, "ambient":climate.environment.ambient_light_energy,
			"sun":climate.sun.light_energy,"exposure":climate.environment.tonemap_exposure,
			"clouds":climate.sky.get_shader_parameter("coverage"), "bund_lights":climate.bund_light})
		if screenshots:
			await _shot("theme-%d" % i,Vector3(-888,45,-385),Vector3(42,107,-197))
	game.settings.lock_noon = true
	game.climate.tick(game,0.12,game.focus())
	_check(game.climate.visual_theme == 0 and is_equal_approx(game.climate.display_hour(),12.0),
		"clear noon temporarily takes precedence over the saved visual theme")
	game.settings.lock_noon = false
	game.climate.tick(game,0.12,game.focus())
	_check(game.climate.visual_theme == 4,"the saved rain theme returns after the override")
	game.climate.set_city_theme(game,0)
	_check(game.climate.snapshot() == initial,"switching back to Real Shanghai restores the saved scene")
	var report := FileAccess.open(output.path_join("runtime.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),
		"palette":palette,"references":reference,"environment_states":environment_states}, "  "))
	print("R24_COLOR_RESULT ", checks_failed)
	quit(checks_failed)
