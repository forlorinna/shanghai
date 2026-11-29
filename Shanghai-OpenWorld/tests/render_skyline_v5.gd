extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"),FileAccess.WRITE)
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
	game.climate.apply_controls(game,{"hour":12.,"weather":0,"clock_locked":true,"weather_locked":true})
	await _shot("jin-mao",Vector3(135.,282.,-339.),Vector3(277.,300.,-124.))
	await _shot("tower",Vector3(550.,401.,343.),Vector3(302.,391.,25.))
	await _shot("finance-342",Vector3(-53.,342.,701.),Vector3(368.,298.,-3.))
	await _shot("bund-23",Vector3(-1160.,39.,-635.),Vector3(-1225.,37.,-595.))
	await _shot("bund-18",Vector3(-1148.,9.,-460.),Vector3(-1230.,19.,-488.))
	game.climate.apply_controls(game,{"hour":19.5,"weather":0,"light_mode":1})
	await _shot("bund-23-night",Vector3(-1160.,39.,-635.),Vector3(-1225.,37.,-595.))
	FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	quit()
