extends "res://tests/render_quantum_v4.gd"

const TILE := "-5_-2"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	seed(39118)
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
	var front := Vector3(-1207.34, 0.0, -491.165)
	var outward := Vector3(.99684, 0.0, -.07936)
	game.climate.apply_controls(game, {"hour":10.5,"weather":0,"clock_locked":true,"weather_locked":true})
	await _shot("bund18-street", front + 41.0 * outward + Vector3.UP * 1.75, front + Vector3.UP * 10.2)
	if "baseline" not in args:
		var model: Node3D = null
		for candidate: Node in game.world.find_children("bund18_near","Node3D",true,false):
			if candidate.get_meta("tile", "") == TILE:
				model = candidate
				break
		_check(model != null, "street camera loaded Bund 18 near scene")
		if model != null:
			for piece in ["Plinth","Limestone","AshlarEdge","GlassDark","BronzeGate","Bund18Relief","DressedGranite","NightWarm","Roof"]:
				var node := model.get_node_or_null(piece) as MeshInstance3D
				_check(node != null and node.material_override is ShaderMaterial, "baked public facade " + piece)
			_check(model.get_meta("source_mesh") == "res://assets/models/reality/bund18_near.glb", "correct independent asset binding")
			var roof := model.get_node_or_null("Roof/RoofCollision") as StaticBody3D
			_check(roof != null and roof.collision_layer == 17, "modeled roof collision for player and flight")
		var far := false
		for candidate: Node in game.world.find_children("bund18_far","Node3D",true,false):
			if candidate.get_meta("source_mesh", "") == "res://assets/models/reality/bund18_far.glb":
				far = true
		_check(far, "independent far scene is present in the loaded city")
		await _shot("bund18-entrance", front + 8.5 * outward + Vector3.UP * 1.75, front + Vector3.UP * 4.15)
		game.climate.apply_controls(game, {"hour":20.0,"weather":0,"clock_locked":true,"weather_locked":true})
		await _shot("bund18-night", front + 41.0 * outward + Vector3.UP * 1.75, front + Vector3.UP * 10.2)
	FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	print("BUND18_RESULT ", checks_failed)
	quit(1 if checks_failed else 0)
