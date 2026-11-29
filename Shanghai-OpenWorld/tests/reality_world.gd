extends SceneTree

const Game = preload("res://game/main.tscn")
var result := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		result += 1

func _run() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	game.begin("free")
	game.settings.reality_world = true
	game.apply_settings()
	var world = game.world
	var spec: Dictionary = world.reality_index.buildings["164968674"]
	var at := Vector3(spec.center[0],float(spec.height)+1.0,spec.center[1])
	world.warm(at)
	await physics_frame
	var tile: Node3D = world.loaded[spec.tile]
	verify(world.chunk_path(spec.tile).contains("/reality/"),"The selected mode resolves a Reality scene")
	verify(tile.has_node("ifc_south_near") and tile.has_node("ifc_south_far"),"IFC renders distinctly authored near and far GLBs")
	verify(world.city_skyline.has_node("ifc_south_far"),"IFC skyline survives beyond streamed tiles")
	var ground: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*6.0,1))
	verify(not ground.is_empty() and absf(ground.get("position",Vector3.ZERO).y-float(spec.height))<.11,
		"IFC roof retains its physical landing envelope")
	game.settings.reality_world = false
	game.apply_settings()
	verify(world.chunk_path(spec.tile).contains("/chunks/"),"Performance resolves the baseline tile")
	verify(not world.loaded[spec.tile].has_node("ifc_south_near"),"Mode switch replaces the loaded scene rather than renaming it")
	game.settings.reality_world = true
	game.apply_settings()
	verify(world.loaded[spec.tile].has_node("ifc_south_near"),"Switching back restores the new geometry")
	game.photography.enter(game)
	game.photography.set_altitude(game,2000)
	game.photography.vertical_view(game)
	verify(is_equal_approx(game.camera.position.y,2000) and game.camera.rotation.x<-1.54,"Photo camera reaches 2 km with a top-down view")
	game.photography.orbit_site(game,Vector3(0,250,-345),180)
	game.photography.zoom(game,-.4)
	verify(game.photography.orbiting and game.photography.radius<150,"Orbit focus and zoom update independently of the player")
	var coords: Vector2 = game.photography.map_coordinates(Vector3.ZERO)
	verify(absf(coords.x-121.498)<.00002 and absf(coords.y-31.236)<.00002,"Photo camera reports the mapped longitude and latitude")
	game.photography.leave(game)
	verify(not game.still_photo,"Photo exit resumes regular game camera control")
	quit(result)
