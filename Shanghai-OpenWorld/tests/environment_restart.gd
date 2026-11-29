extends SceneTree

const Scene = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_restart")

func _restart() -> void:
	var game = Scene.instantiate()
	root.add_child(game)
	if "seed" in OS.get_cmdline_user_args():
		game.begin("free")
		game.climate.apply_controls(game,{"hour":23.+41./60.,"weather":12,"temperature":-6.,"wind_speed":11.0,
			"snow":.65,"clock_locked":true,"weather_locked":true,"light_mode":1,"bund":.71,"pudong":.42})
		game.save_game(false)
		print("Wrote the test save from a fresh Godot process")
		quit()
		return
	game.begin("continue")
	await physics_frame
	await physics_frame
	var c = game.climate
	var ok: bool = (absf(c.hour-(23.+41./60.))<.00005 and c.weather==12
		and c.controls.temperature==-6. and c.controls.wind_speed==11.0 and c.snow_depth>=.65
		and c.controls.clock_locked and c.controls.weather_locked
		and is_equal_approx(c.bund_light,.71) and is_equal_approx(c.pudong_light,.42))
	print("PASS New Godot process restores 23:41, blizzard, snow, wind, locks and bank lights" if ok else "FAIL persisted environment did not match")
	quit(0 if ok else 1)
