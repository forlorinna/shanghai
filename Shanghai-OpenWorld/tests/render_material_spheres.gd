extends SceneTree

const Lab = preload("res://tests/lighting_lab.tscn")
const PBR = preload("res://systems/pbr_materials.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var laboratory := Lab.instantiate()
	root.add_child(laboratory)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(.92,.92,.92)
	white.roughness = .42
	var metal := white.duplicate() as StandardMaterial3D
	metal.albedo_color = Color(.69,.71,.74)
	metal.metallic = 1.0
	metal.roughness = .18
	var glass := PBR.make("metal",2,Color("#8ba6b9"),.19,0.0,1.7)
	var stone := PBR.make("ashlar",0,Color("#c9bca9"),.83,0.0,1.55)
	for index in 4:
		var model := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .46
		sphere.height = .92
		model.mesh = sphere
		model.material_override = [white,metal,glass,stone][index]
		model.position = Vector3(index*2.41-3.615,2.39,0)
		laboratory.add_child(model)
	var folder := ProjectSettings.globalize_path("res://builds/reality-v2/lighting/spheres")
	DirAccess.make_dir_recursive_absolute(folder)
	for mode in ["dawn","morning","noon","afternoon","reported","evening","late"]:
		laboratory.calibrated(mode)
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(mode+".png"))==OK)
	quit()
