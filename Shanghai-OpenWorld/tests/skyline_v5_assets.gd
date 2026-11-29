extends SceneTree

const GameScene = preload("res://game/main.tscn")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = GameScene.instantiate()
	root.add_child(game)
	game.settings.reality_world = true
	game.settings.auto = false
	game.apply_settings()
	game.begin("free")
	for alias in ["bank23","bund18"]:
		var spec: Dictionary = game.world.reality_index.buildings.values().filter(
			func(candidate): return candidate.key==alias)[0]
		game.world.warm(Vector3(spec.center[0],0,spec.center[1]))
		var tile: Node3D = game.world.loaded[spec.tile]
		var building: Node3D = tile.get_node_or_null(alias+"_near")
		var distant: Node3D = game.world.city_skyline.get_node_or_null(alias+"_far")
		_check(building and distant and "models/reality" in building.get_meta("source_mesh",""),
			alias+" mounted from distinct near and distant assets")
		if alias=="bank23":
			game.teleport(Vector3(spec.center[0]+25,1.0,spec.center[1]))
			await physics_frame
			await physics_frame
			var query := PhysicsRayQueryParameters3D.create(Vector3(spec.center[0],68,spec.center[1]),
				Vector3(spec.center[0],55,spec.center[1]),17)
			var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
			print("Roof query ",hit.get("position",Vector3.ZERO)," ",hit.get("collider",null))
			_check(not hit.is_empty() and hit.position.y>61.6,"Bank of China highest roof carries collision")
	for key in ["jinmao","shanghai"]:
		var variants: Array = game.world.landmarks.models.filter(func(entry): return entry.key==key)
		var parts: Array = variants[0].near.find_children("*","MeshInstance3D",true,false)
		var expected := "JinMaoTrim" if key=="jinmao" else "TowerSkin"
		var names := parts.map(func(mesh): return mesh.mesh.surface_get_material(0).resource_name)
		_check(expected in names,key+" main runtime variant uses reconstructed geometry")
	print("RESULT ",failed," failure(s)")
	quit(failed)

func _check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ",description)
	if not ok:
		failed += 1
