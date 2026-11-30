extends "res://tests/render_quantum_v4.gd"

const SITE := Vector3(-1050.710,0,-921.207)
const WEST := Vector3(-.99993,.0,.01190)

func _run() -> void:
	var params := OS.get_cmdline_user_args()
	output = params[0]
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"),FileAccess.WRITE)
	seed(73022)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 2
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game,{"hour":11.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var world: Node3D = game.world
	var site := world.get_node_or_null("HuangpuMemorial") as Node3D
	_check(site != null and site.position.distance_to(SITE) < .025,"world integration and OSM anchor")
	if site == null:
		quit(1)
		return
	_check(not game.world.is_water(site.position),"monument on dry land at the south bank")
	var opposite_bank := Vector3(-1084.0,3.8,-1066.0)
	_check(not game.world.is_water(opposite_bank),"Suzhou opposite-bank view on dry land")
	for detail in ["near","far"]:
		var node := site.get_node(detail)
		_check(node.get_meta("source_mesh").ends_with("huangpu_memorial_%s.glb" % detail),"runtime binding "+detail)
	game.world.warm(SITE)
	await physics_frame
	await physics_frame
	var tile: Node3D = world.loaded.get("-5_-4")
	var legacy_count := 0
	if tile != null:
		for building in tile.get_meta("building_records", []):
			if building[0] in ["524424597", "524424600", "524424604"]:
				legacy_count += 1
	_check(tile != null and legacy_count == 0,"legacy OSM monument boxes omitted from active tile")
	var water_test := world.get_world_3d().direct_space_state
	for row in [[14.5,2.0],[34.5,2.0],[24.5,3.86],[42.0,0.12]]:
		var point := SITE + WEST * float(row[0])
		var result: Dictionary = water_test.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*7,point+Vector3.DOWN*.3,1))
		_check(not result.is_empty() and absf(float(result.position.y)-float(row[1]))<1.0,
			"walkable west profile at %.1f m from centre" % row[0])
	if DisplayServer.get_name() != "headless":
		var views := [
			["from-waibaidu",Vector3(-1171,4.8,-1030.0),SITE+Vector3.UP*25.],
			["from-bund-path",SITE+Vector3(-56,2.05,38),SITE+Vector3.UP*25.],
			["from-suzhou-bank",opposite_bank,SITE+Vector3.UP*24.],
			["public-plaza",SITE+Vector3(-23,5.3,18),SITE+Vector3.UP*9.],
			["from-air",SITE+Vector3(120.,94.,120.),SITE+Vector3.UP*14.]
		]
		for view in views:
			await _shot(view[0],view[1],view[2])
		game.climate.apply_controls(game,{"hour":20.0,"weather":0,"clock_locked":true,"weather_locked":true})
		await _shot("park-evening",SITE+Vector3(-56,2.05,38),SITE+Vector3.UP*25.)
	FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	print("HUANGPU_MEMORIAL_RESULT ",checks_failed)
	quit(1 if checks_failed else 0)
