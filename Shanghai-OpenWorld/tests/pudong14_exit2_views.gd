extends SceneTree
## Compare the installed public entrance asset from street and descent viewpoints.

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
	var route: Dictionary = game.metro.public_access.pudong14
	var ramp: Node3D = route.ramp
	var loaded_near := ramp.get_node_or_null("JimoRoadExit2Near")
	var loaded_far := ramp.get_node_or_null("JimoRoadExit2Far")
	if loaded_near == null or loaded_far == null or not loaded_near.scene_file_path.ends_with("pudong14_exit2_near.glb") or not loaded_far.scene_file_path.ends_with("pudong14_exit2_far.glb"):
		push_error("Pudong South Road Exit 2 must reference both independent runtime meshes")
		quit(1)
		return
	print("ACTUAL_PUDONG14_EXIT2_NEAR ",loaded_near.scene_file_path)
	print("ACTUAL_PUDONG14_EXIT2_FAR ",loaded_far.scene_file_path)
	game.world.warm(route.mouth)
	var dir := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
	if DisplayServer.get_name() != "headless" and not dir.is_empty():
		await _capture(game.camera,ramp,Vector3(.36,1.65,-6.3),Vector3(0,1.29,.6),dir,"pudong14-exit2-front")
		await _capture(game.camera,ramp,Vector3(4.1,1.72,-5.5),Vector3(.12,1.54,.8),dir,"pudong14-exit2-side")
		await _capture(game.camera,ramp,Vector3(0,1.64,-.48),Vector3(0,-1.87,7.6),dir,"pudong14-exit2-down")
		await _capture(game.camera,ramp,Vector3(0,-.97,5.92),Vector3(0,1.76,-.35),dir,"pudong14-exit2-up")
	quit()

func _capture(camera: Camera3D, ramp: Node3D, eye: Vector3, target: Vector3, directory: String, key: String) -> void:
	camera.global_position = ramp.to_global(eye)
	camera.look_at(ramp.to_global(target))
	for settle in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var status := root.get_texture().get_image().save_png(directory.path_join(key+".png"))
	print("PUDONG14_EXIT2_VISUAL ",key," ",status," ",RenderingServer.get_current_rendering_method()," eye=",camera.global_position," target=",ramp.to_global(target)," fov=",camera.fov)
