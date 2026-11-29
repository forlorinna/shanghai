extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"),FileAccess.WRITE)
	seed(90291)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 3
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	if "jinmao-v10" in args:
		var anchor: Vector3 = game.world.landmarks.get_node("jinmao").position
		await _shot("jinmao-street",anchor+Vector3(44,1.7,-57),anchor+Vector3(10,19,-23))
		await _shot("jinmao-crown",anchor+Vector3(-63,408.5,85),anchor+Vector3(0,397.5,0))
		await _shot("jinmao-elevation",anchor+Vector3(-198,208,375),anchor+Vector3(0,212,0))
		var summary := FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE)
		summary.store_string(JSON.stringify(frames,"  "))
		quit()
		return
	if "bund-distance" in args:
		await _shot("bund-distance",Vector3(-213,165,55),Vector3(-1090,31,41))
		await _shot("bund-pair",Vector3(-977,6,59),Vector3(-1079,18,43))
		var comparison := FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE)
		comparison.store_string(JSON.stringify(frames,"  "))
		quit()
		return
	for item in [["jinmao",420.5],["swfc",492.0],["shanghai",632.0]]:
		var key: String = item[0]
		var height: float = item[1]
		var tower: Node3D = game.world.landmarks.get_node(key)
		var anchor := tower.position
		await _shot(key+"-street",anchor+Vector3(-48,1.7,48),anchor+Vector3(0,23,0))
		await _shot(key+"-crown",anchor+Vector3(-63,height-12,85),anchor+Vector3(0,height-23,0))
	await _shot("skyline-300m",Vector3(-860,300,-670),Vector3(42,260,-255))
	game.climate.apply_controls(game,{"hour":20.5,"weather":0,"clock_locked":true})
	await _shot("skyline-night",Vector3(-860,75,-670),Vector3(42,206,-255))
	await _shot("river-night-1m7",Vector3(-1050,2.0,-482),Vector3(43,162,-384))
	game.climate.apply_controls(game,{"hour":17.85,"weather":4,"clock_locked":true,"weather_locked":true})
	await _shot("skyline-rain-30m",Vector3(-992,30,-560),Vector3(156,118,-302))
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	await _shot("skyline-500m",Vector3(-1120,500,-680),Vector3(42,185,-255))
	await _shot("skyline-1000m",Vector3(-1320,1000,-800),Vector3(42,155,-255))
	if game.world.reality_index.buildings.has("178410323"):
		for sample in [["bund-1","178410323"],["bund-2","178410325"]]:
			var building: Dictionary = game.world.reality_index.buildings[sample[1]]
			var anchor := Vector3(building.center[0],0,building.center[1])
			game.climate.apply_controls(game,{"hour":11.0,"weather":0,"clock_locked":true})
			await _shot(sample[0]+"-street",anchor+Vector3(71,1.7,10),anchor+Vector3(0,14,0))
			await _shot(sample[0]+"-roof",anchor+Vector3(29,54,33),anchor+Vector3(0,15,0))
			game.climate.apply_controls(game,{"hour":20.0,"weather":0,"clock_locked":true})
			await _shot(sample[0]+"-night",anchor+Vector3(66,6.2,-9),anchor+Vector3(0,15,0))
	var report := FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify(frames,"  "))
	quit()
