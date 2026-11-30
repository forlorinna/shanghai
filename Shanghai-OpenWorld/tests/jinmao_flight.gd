extends SceneTree

const Game := preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.traffic = false
	game.settings.quality = 0
	game.apply_settings()
	game.begin("free")
	var anchor: Vector3 = game.world.landmarks.get_node("jinmao").position
	game.teleport(anchor+Vector3(.61,.25,49.7))
	game.yaw = 0.0
	for frame in 12:
		await physics_frame
	game.press_action("flight")
	game.touch_flags["flight_up"] = true
	for frame in 85:
		await physics_frame
	game.touch_flags["flight_up"] = false
	game.press_action("flight_slower")
	game.touch_vector = Vector2(0,-1)
	var peak := 0.0
	for frame in 125:
		await physics_frame
		peak = maxf(peak, game.player.position.y)
	game.touch_vector = Vector2.ZERO
	var local: Vector3 = game.player.position-anchor
	var crossed: bool = local.z > 29.8 and local.z < 42.0 and peak > 12.0 and game.player.flight.active
	print("JIN_MAO_FLIGHT end ",local," highest ",peak," failures ",int(not crossed))
	quit(int(not crossed))
