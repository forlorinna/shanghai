extends "res://tests/render_quantum_v4.gd"

const LEGACY_PODIUM := "167061959"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"),FileAccess.WRITE)
	seed(98144)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 3
	game.settings.reality_world = "performance" not in args
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	var landmark: Node3D = game.world.landmarks.get_node("jinmao")
	var anchor := landmark.position
	var expect_rebuilt := "baseline" not in args
	var requested := args[1] if args.size()>1 else "all"
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	if requested in ["all","baseline","south-portal"]:
		await _shot("south-portal",anchor+Vector3(.58,1.72,62.5),anchor+Vector3(.61,7.05,29.5))
	if requested in ["all","baseline","west-podium"]:
		await _shot("west-podium",anchor+Vector3(-117,19.6,39.5),anchor+Vector3(-58,11.5,-8))
	if expect_rebuilt:
		if requested in ["all","canopy-interior"]:
			await _shot("canopy-interior",anchor+Vector3(.61,1.72,42.6),anchor+Vector3(.61,6.5,29.8))
		if requested in ["all","crown"]:
			await _shot("crown",anchor+Vector3(-63,408.5,85),anchor+Vector3(0,397.5,0))
		if requested in ["all","south-portal-night"]:
			game.climate.apply_controls(game,{"hour":20.15,"weather":0,"clock_locked":true,"weather_locked":true})
			await _shot("south-portal-night",anchor+Vector3(.58,1.72,62.5),anchor+Vector3(.61,7.05,29.5))
	await physics_frame
	var podium_bound := false
	for instance: MeshInstance3D in landmark.find_children("*","MeshInstance3D",true,false):
		if instance.mesh.surface_get_material(0).resource_name == "JinMaoCanopy":
			podium_bound = true
			print("JINMAO_MESH ",instance.get_path()," ",instance.mesh.resource_path)
	var legacy_found := false
	for path in ["res://maps/chunks/","res://maps/reality/"]:
		for scene in ["1_-1","skyline"]:
			var map: Node = (load(path+scene+".scn") as PackedScene).instantiate()
			for node: Node in [map]+map.get_children():
				for record: Array in node.get_meta("building_records", []):
					legacy_found = legacy_found or str(record[0])==LEGACY_PODIUM
			map.free()
	_check(podium_bound == expect_rebuilt,"independent canopy material exists in the streamed Jin Mao assets")
	_check(legacy_found != expect_rebuilt,"legacy west podium suppression in tile and skyline for both map modes")
	if expect_rebuilt:
		var world: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
		var passage := PhysicsRayQueryParameters3D.create(anchor+Vector3(.61,1.2,47.8),anchor+Vector3(.61,1.2,31.4),17)
		var roof := PhysicsRayQueryParameters3D.create(anchor+Vector3(.61,1.2,41),anchor+Vector3(.61,13,41),16)
		roof.hit_back_faces = true
		_check(world.intersect_ray(passage).is_empty(),"public access under canopy clear up to the closed entrance")
		var hit: Dictionary = world.intersect_ray(roof)
		_check(not hit.is_empty() and hit.collider.name=="FlightShell","canopy responds to flight collision queries")
	FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	print("JINMAO_RESULT ",checks_failed)
	quit(checks_failed)
