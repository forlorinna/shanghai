extends SceneTree

const Game = preload("res://game/main.tscn")
const Regions = preload("res://systems/offline_regions.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2)
	var game = Game.instantiate()
	root.add_child(game)
	var key: String = game.offline_regions.public_key_text
	var old := Regions.install_file(args[0],Regions.ROOT,key)
	assert(not old.has("error"))
	var rejected := Regions.install_file(args[0],Regions.ROOT,key,24)
	assert(rejected.get("error")=="wrong_build")
	game.offline_regions.base_build = 24
	game.offline_regions.mount_installed(game.world.data.tiles)
	assert(game.offline_regions.mounted.is_empty())
	assert(game.offline_regions.incompatible_revisions.get("pudong-a003")==1)
	var current := Regions.install_file(args[1],Regions.ROOT,key,24)
	assert(not current.has("error") and current.revision==2)
	game.offline_regions.mount_installed(game.world.data.tiles)
	assert(game.offline_regions.mounted.get("0_0")=="res://hd_regions/pudong-a003/tiles/0_0.scn")
	assert(game.offline_regions.mounted_revisions.get("pudong-a003")==2)
	game.begin("new")
	assert(game.world.chunk_path("0_0")=="res://hd_regions/pudong-a003/tiles/0_0.scn")
	print("R24_REGIONS_PASS legacy rejected, new revision mounted and city started offline")
	quit()
