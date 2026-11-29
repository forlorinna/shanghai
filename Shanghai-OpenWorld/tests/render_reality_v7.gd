extends "res://tests/render_quantum_v4.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"), FileAccess.WRITE)
	seed(61291)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 4
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game,{"hour":12.,"weather":0,"clock_locked":true,"weather_locked":true})
	if "calibration" in args:
		await _shot("bund-17-street",Vector3(-1163,3.25,-431),Vector3(-1234,18,-457))
		await _shot("bund-24-roof",Vector3(-1141,47,-695),Vector3(-1234,20,-658))
		game.climate.apply_controls(game,{"hour":19.8,"weather":4,"light_mode":1})
		await _shot("bund-rain",Vector3(-1163,3.25,-431),Vector3(-1234,18,-457))
		FileAccess.open(output.path_join("benchmark.json"),FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
		quit()
		return
	await _shot("bund-17-street",Vector3(-1163,3.25,-431),Vector3(-1234,18,-457))
	await _shot("bund-24-roof",Vector3(-1141,47,-695),Vector3(-1234,20,-658))
	await _shot("pudong-30",Vector3(-447,30,115),Vector3(-192,61,-10))
	await _shot("pudong-300",Vector3(-870,300,385),Vector3(-98,81,-91))
	game.climate.apply_controls(game,{"hour":18.16,"weather":1,"light_mode":1})
	await _shot("pudong-dusk",Vector3(-870,300,385),Vector3(-98,81,-91))
	game.climate.apply_controls(game,{"hour":19.5,"weather":0,"light_mode":1})
	await _shot("bund-night",Vector3(-1087,19,-410),Vector3(-1227,19,-457))
	game.climate.apply_controls(game,{"hour":19.8,"weather":4,"light_mode":1})
	await _shot("bund-rain",Vector3(-1163,3.25,-431),Vector3(-1234,18,-457))
	if "extended" in args:
		game.climate.apply_controls(game,{"hour":21.0,"weather":11,"snow":0.6})
		await _shot("bund-snow",Vector3(-1163,3.25,-431),Vector3(-1234,18,-457))
		game.climate.apply_controls(game,{"hour":12.,"weather":0,"snow":0.})
		await _shot("bund-1m7",Vector3(-1142,1.7,-424),Vector3(-1234,16,-465))
		await _shot("pudong-100",Vector3(-798,100,670),Vector3(-93,85,-91))
		await _shot("pudong-500",Vector3(-870,500,385),Vector3(-98,72,-91))
		await _material_stage()
	FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE).store_string(JSON.stringify(frames,"  "))
	quit()

func _material_stage() -> void:
	var pbr := preload("res://systems/pbr_materials.gd")
	var base := Vector3(-510,690,-273)
	var materials := ["granite_news","granite_bank","slab_citi","roads","sidewalk","historic_roof","brushed_meta","plaster_news"]
	for index in materials.size():
		var label: String = materials[index]
		var sample := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .65
		sphere.height = 1.3
		sample.mesh = sphere
		sample.material_override = pbr.make(label,1 if label=="brushed_meta" else 0,Color.WHITE,.78,.55 if label=="brushed_meta" else 0.0,1.0)
		sample.position = base + Vector3((float(index%4)-1.5)*1.63,1.76 if index<4 else .08,0)
		game.add_child(sample)
	game.settings.fog_enabled = false
	game.climate.apply_controls(game,{"hour":12.,"weather":0})
	await _shot("material-stage",base+Vector3(0,1.3,6.9),base+Vector3(0,.95,0))
