extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	output = arguments[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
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
	game.climate.apply_controls(game, {"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var bridge: Node3D = game.world.landmarks.get_node("bridge")
	await _shot("bridge-approach-1m7",Vector3(-1177.32996,5.42,-988.66199),bridge.to_global(Vector3(0,7.12-bridge.position.y,46)))
	await _shot("bridge-side-30m", Vector3(-1086,30,-1049), Vector3(-1171,5,-1043))
	if "after" in arguments:
		await _shot("river-mouth-300m", Vector3(-901,300,-939), Vector3(-1171,5,-1043))
		game.climate.apply_controls(game,{"hour":17.85,"weather":0,"clock_locked":true,"weather_locked":true})
		await _shot("bridge-blue-hour",Vector3(-1086,30,-1049),Vector3(-1171,5,-1043))
		game.climate.apply_controls(game,{"hour":19.8,"weather":4,"clock_locked":true,"weather_locked":true})
		await _shot("bridge-rain",Vector3(-1086,30,-1049),Vector3(-1171,5,-1043))
	if not frames.is_empty():
		var report := FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE)
		report.store_string(JSON.stringify(frames,"  "))
	quit()
