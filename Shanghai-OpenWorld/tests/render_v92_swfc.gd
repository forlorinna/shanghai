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
	var active_entry: Dictionary
	for entry: Dictionary in game.world.landmarks.models:
		if entry.key == "swfc":
			active_entry = entry
	_check(not active_entry.is_empty(), "Runtime SWFC model")
	if active_entry.is_empty():
		quit(1)
		return
	for detail in ["near", "mid", "far"]:
		_check(active_entry[detail] != null and active_entry[detail].scene_file_path ==
			"res://assets/models/landmarks/swfc_%s.glb" % detail, "Runtime SWFC %s scene path" % detail)
		if active_entry[detail] == null:
			quit(1)
			return
		var plates: Array[Node] = active_entry[detail].find_children("*", "MeshInstance3D", true, false)
		for node: MeshInstance3D in plates:
			var art: ShaderMaterial = node.material_override
			_check(art != null and art.get_shader_parameter("color_tex") != null, "SWFC %s %s has a bound surface texture" % [detail,node.name])
	for index in 3:
		var distance: float = [60.0, 140.0, 240.0][index]
		game.world.landmarks.update_lod(tower.to_global(Vector3(distance,23,0)),0,1.,.35)
		var active: Node3D = [active_entry.near, active_entry.mid, active_entry.far][index]
		var visible_models := 0
		for detail in ["near", "mid", "far"]:
			if active_entry[detail].visible:
				visible_models += 1
		_check(active.visible and visible_models == 1, "SWFC one visible LOD at distance %s" % distance)
	await physics_frame
	await physics_frame
	for ray in [[0.,458.,false],[23.,450.,false],[-27.,469.,false],[0.,439.,true],
			[0.,476.,true],[31.,465.,true],[-32.,455.,true],[0.,15.,true]]:
		for direction in [-1.,1.]:
			var start := tower.to_global(Vector3(ray[0], ray[1], -direction * 58.0))
			var end := tower.to_global(Vector3(ray[0], ray[1], direction * 58.0))
			var query := PhysicsRayQueryParameters3D.create(start, end, 16)
			var hit := tower.get_world_3d().direct_space_state.intersect_ray(query)
			var tower_hit: bool = not hit.is_empty() and hit.collider.get_parent() == tower
			_check(tower_hit == ray[2], "SWFC collision ray x=%s y=%s dir=%s expected_hit=%s" % [ray[0],ray[1],direction,ray[2]])
	if DisplayServer.get_name() != "headless":
		await _shot("crown-oblique",tower.to_global(Vector3(56,421,101)),tower.to_global(Vector3(0,455,0)))
		await _shot("crown-opposite",tower.to_global(Vector3(-59,463,-116)),tower.to_global(Vector3(0,461,0)))
		await _shot("roof-view",tower.to_global(Vector3(0,567,58)),tower.to_global(Vector3(0,491.6,0)))
		await _shot("podium",tower.to_global(Vector3(104,12,25)),tower.to_global(Vector3(64,10,1)))
		await _shot("profile",tower.to_global(Vector3(40,185,-530)),tower.to_global(Vector3(0,255,0)))
		game.climate.apply_controls(game, {"hour":18.4,"weather":0,"clock_locked":true,"weather_locked":true})
		await _shot("crown-golden-hour",tower.to_global(Vector3(56,421,101)),tower.to_global(Vector3(0,455,0)))
		game.climate.apply_controls(game, {"hour":20.1,"weather":0,"clock_locked":true,"weather_locked":true})
		await _shot("crown-night",tower.to_global(Vector3(56,421,101)),tower.to_global(Vector3(0,455,0)))
		var record := FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE)
		if record:
			record.store_string(JSON.stringify(frames,"  "))
	print("RESULT %s renderer asset failures" % checks_failed)
	quit(1 if checks_failed else 0)
