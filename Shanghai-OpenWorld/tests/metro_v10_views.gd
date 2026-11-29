extends SceneTree
## Captures actual street and platform geometry from named public-reference views.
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
	game.ui.open("pause")
	game.ui.hide()
	game.still_photo = true
	game.player.hide()
	game.camera.near = .08
	game.camera.fov = 64.0
	var evidence := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
	for id in ["tiantong","pudong14"]:
		var route: Dictionary = game.metro.public_access[id]
		var ramp: Node3D = route.ramp
		game.world.warm(route.mouth)
		await _capture(game.camera,ramp.to_global(Vector3(.36,1.65,-6.3)),
			ramp.to_global(Vector3(0,1.29,.6)),evidence,id+"-street")
		game.metro._open_network(route.station,route.line)
		game.metro._set_access_cover(true)
		var stop: Node3D = game.metro.stations[route.station+route.line].root
		var sign_side := -1.0 if id=="tiantong" else 1.0
		await _capture(game.camera,stop.to_global(Vector3(26.25*sign_side,1.68,5.10)),
			stop.to_global(Vector3(3.5*sign_side,1.59,4.48)),evidence,id+"-platform")
		game.metro.reset()
		await process_frame
	quit()

func _capture(camera: Camera3D, eye: Vector3, target: Vector3, directory: String, key: String) -> void:
	camera.global_position = eye
	camera.look_at(target)
	for settle in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var status := root.get_texture().get_image().save_png(directory.path_join(key+".png"))
	print("METRO_VISUAL ",key," ",status," ",RenderingServer.get_current_rendering_method()," ",eye," ",target)
