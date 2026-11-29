extends SceneTree
const Game = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.begin("free")
	game.metro._open_network("lujiazui",false)
	var stop: Dictionary = game.metro.stations.lujiazui2
	var station: Node3D = stop.root
	game.player.position = station.to_global(Vector3(-1.4,1.08,8.13))
	game.player.velocity = Vector3.ZERO
	var row: MultiMeshInstance3D = stop.escalators[0]
	for frame in 12:
		await physics_frame
	var start: Vector3 = station.to_local(game.player.position)
	var first := row.multimesh.get_instance_transform(0)
	for frame in 180:
		await physics_frame
	var finish: Vector3 = station.to_local(game.player.position)
	var second := row.multimesh.get_instance_transform(0)
	var carried := finish.z-start.z>.9 and finish.y-start.y>.45
	var rendered_treads := DisplayServer.get_name() != "headless"
	var success := carried and (not rendered_treads or not first.is_equal_approx(second))
	print("PASS " if success else "FAIL ","escalator carries a stationary player: ",start," -> ",finish, "; tread transforms checked: ",rendered_treads)
	var args := OS.get_cmdline_user_args()
	if rendered_treads and not args.is_empty():
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0]) != OK:
			success = false
	quit(0 if success else 1)
