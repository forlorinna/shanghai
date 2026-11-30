extends SceneTree

const Game = preload("res://game/main.tscn")
const Regions = preload("res://systems/offline_regions.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var inputs := OS.get_cmdline_user_args()
	if inputs.size() != 2:
		quit(2)
		return
	var key := FileAccess.get_file_as_string(Regions.KEY_PATH)
	var expected := {"pudong-a003":"0_0", "bund-b018":"-5_-2"}
	for path in inputs:
		var installed := Regions.install_file(path,Regions.ROOT,key)
		if installed.get("region") not in expected:
			push_error("Region failed signature, file or compatibility check: "+str(installed))
			quit(1)
			return
		print("REGION_IMPORT ", installed.region, " revision ",installed.revision)
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.traffic = false
	game.settings.reality_world = true
	game.apply_settings()
	game.begin("free")
	for region in expected:
		var tile: String = expected[region]
		var mounted: String = game.world.chunk_path(tile)
		var coords: PackedStringArray = tile.split("_")
		var center := Vector3((float(coords[0])+.5)*256,.2,(float(coords[1])+.5)*256)
		game.world.warm(center)
		if not mounted.begins_with("res://hd_regions/"+region+"/") or not game.world.loaded.has(tile):
			push_error("The actual city tile was not mounted or loaded: "+tile)
			quit(1)
			return
		print("REGION_WARM ",tile," ",mounted)
	print("V10_REGION_PREVIEW_RESULT PASS")
	quit(0)
