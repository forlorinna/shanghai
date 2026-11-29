extends SceneTree
const Game = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 2
	game.settings.traffic = false
	game.begin("free")
	game.metro.enter_near(game.metro.surface_point("lujiazui"))
	game.ui.open("pause")
	game.ui.hide()
	game.camera.near = .1
	game.camera.fov = 68
	var views := [
		["lujiazui2",Vector3(23,1.7,.66),Vector3(-22,1.4,.72)],
		["lujiazui14",Vector3(12.8,5.68,25.5),Vector3(-13,5.3,24)],
		["lujiazui14",Vector3(22,1.68,.50),Vector3(-19,1.57,1.35)],
		["yuyuan14",Vector3(13.3,5.65,25.6),Vector3(-13,5.8,22)]
	]
	for i in views.size():
		var view: Array = views[i]
		var station: Node3D = game.metro.stations[view[0]].root
		game.camera.global_position = station.to_global(view[1])
		game.camera.look_at(station.to_global(view[2]))
		for settle in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := "/dev/shm/metro-evidence/ref-view-%s.png" % i
		if image.save_png(path) != OK:
			quit(1)
			return
		print("CAPTURE ", path, " ", image.get_size(), " ", RenderingServer.get_current_rendering_method())
	quit()
