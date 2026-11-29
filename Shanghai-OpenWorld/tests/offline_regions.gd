extends SceneTree
const Regions = preload("res://systems/offline_regions.gd")
const World = preload("res://systems/world.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var directory := args[1]
	if args[0] == "live":
		call_deferred("_live_test",directory,args[2])
		return
	if args[0] == "pack":
		var scene := PackedScene.new()
		var tile := Node3D.new()
		tile.name = "SignedTestTile"
		tile.set_meta("tile","0_0")
		assert(scene.pack(tile)==OK)
		tile.free()
		var path := directory.path_join("tile.scn")
		assert(ResourceSaver.save(scene,path)==OK)
		for sample in ["good","outside"]:
			var pack := PCKPacker.new()
			assert(pack.pck_start(directory.path_join(sample+".pck"))==OK)
			var scope := "res://hd_regions/devtest/tiles/" if sample=="good" else "res://game/"
			assert(pack.add_file(scope+"0_0.scn",path)==OK)
			assert(pack.flush()==OK)
		quit()
		return
	var key := FileAccess.get_file_as_string(directory.path_join("test-pub.pem"))
	var install_dir := directory.path_join("installed")
	assert(Regions.install_file(directory.path_join("tampered.shpak"),install_dir,key).get("error")=="digest")
	assert(Regions.install_file(directory.path_join("foreign.shpak"),install_dir,key).get("error")=="invalid")
	assert(Regions.install_file(directory.path_join("wrong-key.shpak"),install_dir,key).get("error")=="invalid")
	assert(Regions.install_file(directory.path_join("one.shpak"),install_dir,key).get("revision")==1)
	assert(Regions.install_file(directory.path_join("two.shpak"),install_dir,key).get("revision")==2)
	var results := Regions._candidates(install_dir,key)
	assert(results.size()==2 and results[0].revision==2 and results[1].revision==1)
	var selected: Dictionary = results[0]
	assert(ProjectSettings.load_resource_pack(selected.file,false,selected.offset))
	var pack := load("res://hd_regions/devtest/tiles/0_0.scn") as PackedScene
	assert(pack != null and pack.get_state().get_node_name(0)=="SignedTestTile")
	var world := World.new()
	var manager := Regions.new()
	manager.mounted = {"0_0":pack.resource_path}
	world.offline_regions = manager
	assert(world.chunk_path("0_0")==pack.resource_path)
	assert(world._reject_offline("0_0",pack.resource_path))
	assert(not world.chunk_path("0_0").begins_with("res://hd_regions/"))
	world.free()
	manager.free()
	assert(DirAccess.rename_absolute(selected.file,selected.file+".disabled")==OK)
	results = Regions._candidates(install_dir,key)
	assert(results.size()==1 and results[0].revision==1)
	print("PASS signed region import, invalid signature, invalid path, corrupt bytes, namespaced mount, fallback and rollback")
	quit()

func _live_test(path: String, tile: String) -> void:
	var manager := Regions.new()
	root.add_child(manager)
	var imported := Regions.install_file(path,Regions.ROOT,manager.public_key_text)
	assert(not imported.has("error"),str(imported))
	manager.mount_installed([tile,"-5_-1"])
	var world := World.new()
	world.offline_regions = manager
	world.reality_world = true
	var scene_path := world.chunk_path(tile)
	assert(scene_path.begins_with("res://hd_regions/"))
	var scene := ResourceLoader.load(scene_path,"PackedScene") as PackedScene
	var base := ResourceLoader.load("res://maps/reality/%s.scn" % tile,"PackedScene") as PackedScene
	assert(scene != null and base != null)
	assert(scene.get_state().get_node_count()==base.get_state().get_node_count())
	var actual := scene.instantiate()
	assert(not actual.find_children("*asia_bund1*","Node3D",true,false).is_empty())
	assert(not actual.find_children("*shanghai_club_bund2*","Node3D",true,false).is_empty())
	assert(world.chunk_path("-5_-1").begins_with("res://hd_regions/"))
	assert(ResourceLoader.exists(world.chunk_path("-5_-1"),"PackedScene"))
	print("PASS shipped release key verifies and mounts actual Bund tile: ",scene_path," nodes ",scene.get_state().get_node_count())
	actual.free()
	world.free()
	manager.free()
	quit()
