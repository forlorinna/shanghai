extends "res://tests/render_quantum_v4.gd"

const PODIUM := "967281057"
const MATERIALS := ["TowerSkin","TowerSteel","TowerRoof","TowerGold","TowerPodiumGlass"]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	assert(DirAccess.make_dir_recursive_absolute(output)==OK)
	traces = FileAccess.open(output.path_join("runtime_asset_trace.jsonl"),FileAccess.WRITE)
	seed(218720)
	game = GameScene.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 3
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	game.ui.open("pause")
	game.ui.hide()
	game.player.hero.hide()
	game.still_photo = true
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	var tower := game.world.landmarks.get_node("shanghai") as Node3D
	var active := {}
	for row: Dictionary in game.world.landmarks.models:
		if row.key=="shanghai":
			active = row
	_check(not active.is_empty(),"Shanghai Tower active in game world")
	if active.is_empty():
		quit(1)
		return
	for lod in ["near","mid","far"]:
		var model: Node = active[lod]
		var named := {}
		for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			named[mesh.mesh.surface_get_material(0).resource_name] = mesh.material_override
		var missing := false
		for label in MATERIALS:
			missing = missing or not named.has(label)
		_check(not missing and model.scene_file_path.ends_with("shanghai_"+lod+".glb"),"Shanghai %s loaded with its own shell, roofing, and pavilion" % lod)
		if lod == "near":
			var glass: StandardMaterial3D = named.get("TowerEntryGlass")
			_check(glass!=null and glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and named.has("TowerInner"),"Lobby glazing and independent inner wall both present")
	for index in 3:
		var distance: float = [70.,160.,251.][index]
		game.world.landmarks.update_lod(tower.to_global(Vector3(distance,23,0)),0,1.,.35)
		var expected: Node3D = [active.near,active.mid,active.far][index]
		var visible_count := int(active.near.visible)+int(active.mid.visible)+int(active.far.visible)
		_check(expected.visible and visible_count==1,"Single Shanghai LOD visible at %s m" % distance)
	_check(tower.has_node("PublicCurtainWall") and tower.has_node("FlightShell"),"New exterior hull serves pedestrian and flight collision")
	var duplicated := false
	for folder in ["chunks","reality"]:
		for scene in ["0_0","skyline"]:
			var path := "res://maps/%s/%s.scn" % [folder,scene]
			var tile: Node = (load(path) as PackedScene).instantiate()
			for node: Node in [tile]+tile.get_children():
				for record: Array in node.get_meta("building_records",[]):
					duplicated = duplicated or str(record[0])==PODIUM
			tile.free()
	_check(not duplicated,"Old podium absent in both map modes and skyline")
	if DisplayServer.get_name()!="headless":
		var select := args[1] if args.size()>1 else "all"
		if select in ["all","podium"]:
			await _shot("podium",tower.position+Vector3(-134,36,-45),tower.position+Vector3(-57,13,-15))
		if select in ["all","entry"]:
			await _shot("entry",tower.position+Vector3(-68,5,48),tower.position+Vector3(-27,8,27))
		if select in ["all","crown"]:
			await _shot("crown",tower.position+Vector3(-91,728,76),tower.position+Vector3(-4,605,-2))
		if select in ["all","profile"]:
			await _shot("profile",tower.position+Vector3(-690,291,190),tower.position+Vector3(0,312,0))
	var record := FileAccess.open(output.path_join("benchmark.json"), FileAccess.WRITE)
	record.store_string(JSON.stringify(frames,"  "))
	print("SHANGHAI_TOWER_RESULT ",checks_failed)
	quit(checks_failed)
