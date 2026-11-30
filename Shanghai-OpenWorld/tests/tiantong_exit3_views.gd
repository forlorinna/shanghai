extends SceneTree
## Visually record the normal Tiantong Exit 3 instantiated by game.begin("free").
const Game = preload("res://game/main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var baseline := "baseline" in OS.get_cmdline_user_args()
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 1
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.still_photo = true
	game.player.hide()
	game.camera.near = .07
	game.camera.fov = 61.0
	var output := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
	var route: Dictionary = game.metro.public_access.tiantong
	var ramp: Node3D = route.ramp
	game.world.warm(route.mouth)
	if not baseline:
		for suffix in ["Near","Far"]:
			var model := ramp.get_node_or_null("TiantongRoadExit3"+suffix)
			if model == null or model.scene_file_path != "res://assets/models/metro/tiantong_exit3_%s.glb" % suffix.to_lower():
				push_error("Missing Tiantong Exit 3 model: "+suffix)
				quit(1)
				return
			print("METRO_MODEL ",model.get_path()," ",model.scene_file_path)
			for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				if mesh.name in ["TTFlamedGranite","TTCanopyGlass"]:
					var material := mesh.get_active_material(0) as StandardMaterial3D
					print("METRO_MATERIAL ",mesh.name," ",material.roughness," ",material.transparency,
						" ",material.albedo_texture.resource_path if material.albedo_texture else "base_color",
						" lod ",mesh.visibility_range_begin," ",mesh.visibility_range_end)
		var access: Array = game.metro.entrance_ids()
		if access.size() != 7 or not access.has("lujiazui14") or game.metro.entrance_line("lujiazui14") != "14":
			push_error("Map enumeration missing an existing street entrance")
			quit(1)
			return
		print("METRO_MAP_ENTRANCES ",access.size()," ",access)
	if DisplayServer.get_name() != "headless":
		var offset: float = .42-route.mouth.y
		await _capture(game.camera,ramp,Vector3(.12,1.58+offset,-8.52),Vector3(0,1.78+offset,.5),output,"front")
		await _capture(game.camera,ramp,Vector3(-2.12,1.61+offset,-5.76),Vector3(0,1.88+offset,.2),output,"side")
		await _capture(game.camera,ramp,Vector3(.06,1.55+offset,-2.12),Vector3(0,.73+offset,3.75),output,"down")
	quit()

func _capture(camera: Camera3D, ramp: Node3D, eye: Vector3, target: Vector3, directory: String, key: String) -> void:
	camera.global_position = ramp.to_global(eye)
	camera.look_at(ramp.to_global(target))
	for settle in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var status := root.get_texture().get_image().save_png(directory.path_join(key+".png"))
	print("METRO_VISUAL ",key," ",status," ",RenderingServer.get_current_rendering_method()," ",camera.global_position)
