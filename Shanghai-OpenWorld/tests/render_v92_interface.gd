extends SceneTree

const Game = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	var dir := args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 1
	game.apply_settings()
	game.ui.open("title")
	if not await _capture(dir.path_join("title.png")):
		quit(1)
		return
	game.ui.open("offline")
	if not await _capture(dir.path_join("offline.png")):
		quit(1)
		return
	game.ui.force_touch = true
	game.begin("free")
	var captured := await _capture(dir.path_join("walk-hud.png"))
	var minimap: Control = game.ui.hud.get_child(0)
	var meters: Control = game.ui.hud.get_child(1)
	var separated := not minimap.get_global_rect().intersects(meters.get_global_rect())
	print("PASS " if separated else "FAIL ","minimap and status bars have separate bounds")
	quit(0 if captured and separated else 1)

func _capture(path: String) -> bool:
	for index in 10:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print("UI_FRAME ",image.get_size()," ",path)
	return image.save_png(path) == OK
