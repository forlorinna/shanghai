extends SceneTree

const Game := preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_record")

func _record() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 0
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	game.ui.hide()
	var bridge: Node3D = game.world.landmarks.get_node("bridge")
	game.world.warm(bridge.position)
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	for frame in 8:
		await physics_frame
	var car: CharacterBody3D = game.spawn_car(0,bridge.to_global(Vector3(2.4,.05,-49)), bridge.rotation.y+PI)
	game.enter_vehicle(car)
	game.camera_mode = 2
	car.set("speed",22.0)
	game.touch_flags.accelerate = true
	for frame in 300:
		await physics_frame
		if bridge.to_local(car.position).z > 49.0:
			print("DRIVE_CLIP_END ", bridge.to_local(car.position))
			quit()
			return
	push_error("The car did not reach the far end of the bridge")
	quit(1)
