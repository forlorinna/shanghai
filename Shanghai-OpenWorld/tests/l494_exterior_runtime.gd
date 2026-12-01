extends SceneTree
const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
const RRS = preload("res://assets/vehicles/rrs_l494_vehicle.gd")
const Imported = preload("res://assets/vehicles/imported_vehicle.gd")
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
	var require_optics := OS.get_cmdline_user_args().has("--require-oem-optics")
	var require_registered := OS.get_cmdline_user_args().has("--require-photo-registered")
	for asset in [near,middle]:
		check(asset.get_child(0).get_child_count()>0,"appearance scene is populated: "+asset.scene_file_path)
		check(asset.find_children("*0F016*","MeshInstance3D",true,false).size()==2,"two physical owner plates: "+asset.scene_file_path)
		if require_optics:
			_check_optics(asset)
		if require_registered:
			_check_registered(asset)
		if OS.get_cmdline_user_args().has("--require-body-reset"):
			_check_bonnet(asset)
	if "--require-angular-rear" in OS.get_cmdline_user_args():
		for asset in [near, middle, rover.range_rover_far]:
			check(asset != null and asset.find_child("Angular rear tailgate stamping*", true, false) != null
				and asset.find_child("Angular bumper upper fold*", true, false) != null
				and asset.find_child("Angular bumper lower fold*", true, false) != null,
				"production LOD has separate angular tailgate and bumper surfaces")
	if "--require-a-pillar" in OS.get_cmdline_user_args():
		for asset in [near, middle, rover.range_rover_far]:
			check(asset != null, "A pillar revision has a production scene")
			if asset == null:
				continue
			check(asset.find_children("A pillar windscreen-to-door return*", "MeshInstance3D", true, false).size() == 2,
				"both rebuilt A pillars loaded at " + asset.scene_file_path)
			check(asset.find_children("*door raised colour-matched pull*", "MeshInstance3D", true, false).size() == 4,
				"all four solid grips loaded at " + asset.scene_file_path)
			check(asset.find_children("*door recessed grip finger pocket*", "MeshInstance3D", true, false).size() == 4,
				"all four grip pockets loaded at " + asset.scene_file_path)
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
	var far: Node3D = rover.range_rover_far
	check(far != null and far.scene_file_path == RRS.FAR,"parked owner car can use its own far LOD")
	if far and require_optics:
		_check_optics(far)
	if far and require_registered:
		_check_registered(far)
	var ai := Car.new()
	ai.create(game,Car.RANGE_ROVER_SPORT,Color.WHITE,true,true)
	check(ai.variant!=Car.RANGE_ROVER_SPORT and ai.plate_text!=RRS.NUMBER,"traffic request cannot create the owner car")
	ai.free()
	if require_optics:
		_check_lighting()
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size()>0 and not OS.get_cmdline_user_args()[0].begins_with("--"):
		await _capture(OS.get_cmdline_user_args()[0])
	print("L494_EXTERIOR_RESULT ", failures)
	quit(failures)

func _check_registered(asset: Node3D) -> void:
	var bonnet := asset.find_child("side-registration steep clamshell bonnet*", true, false) as MeshInstance3D
	check(bonnet != null, "registered bonnet loaded in " + asset.scene_file_path)
	if bonnet:
		var material := bonnet.get_active_material(0) as BaseMaterial3D
		check(material != null and material.clearcoat_enabled, "black paint retains GLB clearcoat")
	for end in ["Front", "Rear"]:
		var letters := asset.find_children(end + " RANGE ROVER raised *", "MeshInstance3D", true, false)
		check(letters.size() == 10, end + " uses ten raised bonnet or tailgate characters")

func _check_bonnet(asset: Node3D) -> void:
	var bonnet := asset.find_child("independent clamshell bonnet*",true,false) as MeshInstance3D
	check(bonnet != null,"independent clamshell bonnet is visible in "+asset.scene_file_path)
	if bonnet:
		var material := bonnet.get_active_material(0) as BaseMaterial3D
		check(material and material.normal_enabled and material.normal_texture and material.clearcoat_enabled,
			"runtime bonnet retains the baked tangent normal and clearcoat")

func _check_optics(asset: Node3D) -> void:
	for part in ["convex_tinted_projector_objective", "inboard_ribbed_reflector_chamber",
		"Light_Day_rising_outer_light_guide", "Light_Tail_folded_outer_red_wing",
		"lower_clear_ribbed_reverse_lens"]:
		var count := 0
		for mesh in asset.find_children("*","MeshInstance3D",true,false):
			count += int(str(mesh.name).replace(" ","_").contains(part))
		check(count==2,"both sides use "+part+" in "+asset.scene_file_path)

func _check_lighting() -> void:
	check(rover.model_headlights.size()>=4 and rover.model_brakelights.size()>=12 and
		rover.indicator_materials.size()>=8,"new optical meshes bind to existing vehicle light controls")
	Imported.lighting(rover,true,false,false,false)
	check(rover.model_headlights.all(func(lamp): return lamp.emission_enabled),
		"night enables the new front light guides")
	Imported.lighting(rover,false,true,false,false)
	check(rover.model_brakelights.all(func(lamp):
		return lamp.emission_enabled and is_equal_approx(lamp.emission_energy_multiplier,2.4)
	),"braking brightens the new rear optics")
	Imported.lighting(rover,false,false,false,false)

func _capture(folder: String) -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.ui.hide()
	game.set_physics_process(false)
	rover.set_physics_process(false)
	if OS.get_cmdline_user_args().has("--comparison-lane"):
		# Reuse the previous version's street camera anchor for unobstructed
		# comparisons. This moves the already-verified unique opening vehicle.
		var anchor: Dictionary = game.streets.spawn_space(game.start_position())
		rover.position = anchor.pos
		rover.rotation.y = anchor.yaw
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
		["photo-reference-front",Vector3(-5.9,1.92,-6.8)],
		["photo-reference-rear",Vector3(-6.1,1.84,6.8)],
		["top",Vector3(0,9.8,.15)],
		["front-plate",Vector3(0,.83,-3.65)],
		["rear-plate",Vector3(0,1.01,3.65)],
	]:
		game.camera.global_position = rover.to_global(pose[1])
		game.camera.look_at(rover.global_position+Vector3.UP*.96)
		game.camera.fov = 46.0 if not str(pose[0]).ends_with("plate") else 36.0
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(str(pose[0])+".png"))==OK,"Godot capture "+str(pose[0]))
	for closeup in [
		["front-lamp",Vector3(.96,1.14,-3.16),Vector3(.72,1.00,-2.26)],
		["rear-lamp",Vector3(.99,1.19,3.21),Vector3(.72,1.02,2.30)],
	]:
		game.camera.global_position = rover.to_global(closeup[1])
		game.camera.look_at(rover.to_global(closeup[2]))
		game.camera.fov = 38.0
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(str(closeup[0])+".png"))==OK,
			"Godot capture "+str(closeup[0]))
	var diag := FileAccess.open(folder.path_join("visible-asset.json"),FileAccess.WRITE)
	diag.store_string(JSON.stringify(Diagnostics.inspect(game).current_vehicle,"  "))
