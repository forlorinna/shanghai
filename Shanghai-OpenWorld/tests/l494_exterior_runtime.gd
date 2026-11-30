extends SceneTree
const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
const RRS = preload("res://assets/vehicles/rrs_l494_vehicle.gd")
const Diagnostics = preload("res://systems/build_diagnostics.gd")
var failures := 0
var game: Node3D
var rover: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func check(result: bool, label: String) -> void:
	print("EXTERIOR ", "PASS " if result else "FAIL ",label)
	failures += int(not result)

func _run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	game.settings.merge({"auto":false,"traffic":false,"crowds":0.0,"quality":0,"aa":0,"reality_world":true},true)
	game.apply_settings()
	game.begin("new", Car.RANGE_ROVER_SPORT)
	rover = game.cars[0]
	var near: Node3D = rover.shell.get_node_or_null("ImportedBody")
	var middle: Node3D = rover.range_rover_middle
	check(near != null and near.scene_file_path == RRS.NEAR,"normal start binds a new high LOD")
	check(middle != null and middle.scene_file_path == RRS.MID,"driving LOD is a separate packed scene")
	if not near or not middle:
		quit(1)
		return
	for asset in [near,middle]:
		check(asset.get_child(0).get_child_count()>0,"appearance scene is populated: "+asset.scene_file_path)
		check(asset.find_children("*0F016*","MeshInstance3D",true,false).size()==2,"two physical owner plates: "+asset.scene_file_path)
	game.enter_vehicle(rover)
	rover.door_timer = 0
	game.camera_mode = 0
	RRS.update_visible_lod(rover)
	check(middle.visible and not near.visible,"third-person renders middle")
	rover.animate_wheels(.016,5.0)
	RRS.update_visible_lod(rover)
	check(rover.range_rover_mid_wheels[0].transform.is_equal_approx(rover.wheel_spinning[0].transform),"middle wheel rotation follows driving rig")
	var report: Dictionary = Diagnostics.inspect(game)
	check(report.current_vehicle.visible_scene==RRS.MID and report.current_vehicle.lod=="middle","diagnostics reports actual visible LOD")
	game.camera_mode = 1
	RRS.update_visible_lod(rover)
	check(near.visible and not middle.visible,"first-person restores high LOD")
	var ai := Car.new()
	ai.create(game,Car.RANGE_ROVER_SPORT,Color.WHITE,true,true)
	game.add_child(ai)
	var ai_body: Node3D = ai.shell.get_node("ImportedBody")
	check(ai_body.scene_file_path==RRS.TRAFFIC and ai.plate_text!=RRS.NUMBER,"low traffic model avoids reusing owner's plate")
	for part: MeshInstance3D in ai_body.find_children("*0F016*","MeshInstance3D",true,false):
		check(not part.visible,"traffic hides fixed number on "+str(part.name))
	ai.free()
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size()>0:
		await _capture(OS.get_cmdline_user_args()[0])
	print("L494_EXTERIOR_RESULT ", failures)
	quit(failures)

func _capture(folder: String) -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.ui.hide()
	game.set_physics_process(false)
	rover.set_physics_process(false)
	game.still_photo = true
	rover.driver_door.basis = rover.door_closed
	RRS.update_visible_lod(rover)
	for pose in [
		["front",Vector3(0,1.00,-7.3)],
		["rear",Vector3(0,1.00,7.3)],
		["left",Vector3(-8.7,1.00,0)],
		["right",Vector3(8.7,1.00,0)],
		["corner-front",Vector3(-4.9,2.25,-5.6)],
		["corner-rear",Vector3(5.0,2.25,5.6)],
		["front-plate",Vector3(0,.83,-3.65)],
		["rear-plate",Vector3(0,1.01,3.65)],
	]:
		game.camera.global_position = rover.to_global(pose[1])
		game.camera.look_at(rover.global_position+Vector3.UP*.96)
		game.camera.fov = 46.0 if not str(pose[0]).ends_with("plate") else 36.0
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(str(pose[0])+".png"))==OK,"Godot capture "+str(pose[0]))
	var diag := FileAccess.open(folder.path_join("visible-asset.json"),FileAccess.WRITE)
	diag.store_string(JSON.stringify(Diagnostics.inspect(game).current_vehicle,"  "))
