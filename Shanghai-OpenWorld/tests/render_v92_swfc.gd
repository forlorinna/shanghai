extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	output = OS.get_cmdline_user_args()[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	seed(92058)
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
	game.climate.apply_controls(game, {"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var tower: Node3D = game.world.landmarks.get_node("swfc")
	await _shot("crown-oblique",tower.to_global(Vector3(70,507,152)),tower.to_global(Vector3(0,457,0)))
	await _shot("crown-opposite",tower.to_global(Vector3(-59,463,-146)),tower.to_global(Vector3(0,461,0)))
	await _shot("roof-view",tower.to_global(Vector3(0,567,58)),tower.to_global(Vector3(0,491.6,0)))
	await _shot("ground-1m7",tower.to_global(Vector3(41,1.7,88)),tower.to_global(Vector3(0,29,0)))
	var record := FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE)
	if record:
		record.store_string(JSON.stringify(frames,"  "))
	var active_entry: Dictionary
	for entry: Dictionary in game.world.landmarks.models:
		if entry.key == "swfc":
			active_entry = entry
	_check(not active_entry.is_empty() and active_entry.near.scene_file_path == "res://assets/models/landmarks/swfc_near.glb", "Runtime SWFC scene path")
	for detail in ["near", "far"]:
		var plates: Array[Node] = active_entry[detail].find_children("*", "MeshInstance3D", true, false)
		for node: MeshInstance3D in plates:
			var art: ShaderMaterial = node.material_override
			_check(art != null and art.get_shader_parameter("color_tex") != null, "SWFC %s %s has a bound surface texture" % [detail,node.name])
	print("RESULT %s renderer asset failures" % checks_failed)
	quit(1 if checks_failed else 0)
