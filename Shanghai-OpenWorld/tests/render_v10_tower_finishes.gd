extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	seed(39204)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 2
	game.settings.reality_world = true
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game, {"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var jinmao: Node3D = game.world.landmarks.get_node("jinmao")
	var swfc: Node3D = game.world.landmarks.get_node("swfc")
	if DisplayServer.get_name() != "headless":
		await _shot("jinmao-podium", jinmao.position + Vector3(-117,19.6,39.5), jinmao.position + Vector3(-58,11.5,-8))
		await _shot("jinmao-crown", jinmao.position + Vector3(-63,375,85), jinmao.position + Vector3(0,382,0))
		await _shot("swfc-portal", swfc.to_global(Vector3(56,421,101)), swfc.to_global(Vector3(0,455,0)))
	var applied := {}
	for entry: Dictionary in game.world.landmarks.models:
		if entry.key not in ["jinmao", "swfc"]:
			continue
		for detail in ["near","mid","far"]:
			if entry[detail] == null:
				continue
			var mesh_count := 0
			for item: MeshInstance3D in entry[detail].find_children("*","MeshInstance3D",true,false):
				var art := item.material_override as ShaderMaterial
				if art == null:
					_check(false, "%s %s %s missing surface material" % [entry.key, detail, item.name])
					continue
				mesh_count += 1
				var material_name := item.mesh.surface_get_material(0).resource_name
				var id := "%s/%s/%s" % [entry.key, detail, material_name]
				applied[id] = {"finish":str(art.get_shader_parameter("finish")), "rough":art.get_shader_parameter("rough"),
					"has_color_scan":art.get_shader_parameter("color_tex") != null}
				_check(applied[id].has_color_scan, "%s color scan binding" % id)
			_check(mesh_count > 0, "%s %s loaded real meshes" % [entry.key, detail])
	var record := FileAccess.open(output.path_join("material-bindings.json"), FileAccess.WRITE)
	record.store_string(JSON.stringify(applied, "  "))
	print("TOWER_FINISH_RESULT ", checks_failed)
	quit(checks_failed)
