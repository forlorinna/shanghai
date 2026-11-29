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
	var max_step := 0.0
	var previous: Vector3 = game.player.position
	game.touch_vector = Vector2(0,-1)
	for frame in 270:
		await physics_frame
		var position: Vector3 = game.player.position
		max_step = maxf(max_step,position.distance_to(previous))
		previous = position
	game.touch_vector = Vector2.ZERO
	var local: Vector3 = game.player.position-anchor
	print("JIN_MAO_WALK start z49.7, final ",local," max per-frame movement ",max_step)
	var reached_exterior_door := local.z > 29.8 and local.z < 32.8 and absf(local.x-.61)<.24
	var failures := int(not reached_exterior_door or max_step >= .30)
	print("JIN_MAO_WALK_RESULT ",failures)
	quit(failures)
