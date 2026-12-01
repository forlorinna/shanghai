extends RefCounted

const IDENTITY := "res://assets/build_identity.json"
const Car = preload("res://assets/vehicles/vehicle.gd")
const WORLD_DATA := ["res://maps/city.json", "res://maps/transport_v9.json", "res://maps/reality/index.json"]

static func identity() -> Dictionary:
	if not FileAccess.file_exists(IDENTITY):
		return {"build_code":0, "commit":"workspace", "map_revision":"workspace"}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(IDENTITY))
	return value if value is Dictionary else {"build_code":0, "commit":"invalid", "map_revision":"invalid"}

static func inspect(game) -> Dictionary:
	var build := identity()
	var vehicles := []
	var traffic_rows := []
	var missing_count := 0
	var legacy_visual_count := 0
	var current: Dictionary = {}
	for vehicle in game.cars:
		if not is_instance_valid(vehicle) or vehicle.is_queued_for_deletion():
			continue
		var row := _vehicle(vehicle)
		if row.fallback:
			missing_count += 1
		if vehicle == game.driving:
			current = row
		vehicles.append(row)
	for entry in game.streets.traffic:
		var vehicle = entry.node
		if is_instance_valid(vehicle) and not vehicle.is_queued_for_deletion():
			var row := _vehicle(vehicle)
			traffic_rows.append(row)
			missing_count += int(row.fallback)
	for path in WORLD_DATA:
		if not FileAccess.file_exists(path):
			missing_count += 1
	var visible := []
	if game.started:
		for row: Dictionary in game.world.trace_visible_assets(game.camera):
			missing_count += int(row.unbound_material)
			legacy_visual_count += int(row.fallback)
			visible.append(row)
	return {
		"build":build,
		"map":"Reality" if game.world.reality_world else "Performance",
		"renderer":str(RenderingServer.get_current_rendering_method()),
		"driver":str(RenderingServer.get_current_rendering_driver_name()),
		"mounted_tiles":game.offline_regions.mounted.duplicate(),
		"region_revisions":game.offline_regions.mounted_revisions.duplicate(),
		"incompatible_regions":game.offline_regions.incompatible_revisions.duplicate(),
		"current_vehicle":current, "city_vehicles":vehicles, "traffic_vehicles":traffic_rows,
		"missing_resource_bindings":missing_count, "legacy_extrusion_draws":legacy_visual_count, "visible_assets":visible,
	}

static func _vehicle(car) -> Dictionary:
	var body := car.shell.get_node_or_null("ImportedBody") as Node3D
	var actual := body
	var selected_lod := "traffic" if car.collision_layer == 8 else "near"
	if is_instance_valid(car.range_rover_far) and car.range_rover_far.visible:
		actual = car.range_rover_far
		selected_lod = "far"
	elif is_instance_valid(car.range_rover_middle) and car.range_rover_middle.visible:
		actual = car.range_rover_middle
		selected_lod = "middle"
	var mesh_paths := {}
	var surfaces := {}
	for item: MeshInstance3D in car.shell.find_children("*", "MeshInstance3D", true, false):
		if item.is_queued_for_deletion() or not item.is_visible_in_tree() or item.mesh == null:
			continue
		mesh_paths[item.mesh.resource_path] = true
		for index in item.mesh.get_surface_count():
			var material := item.get_active_material(index)
			var shader: ShaderMaterial = material as ShaderMaterial
			var from := "override" if item.material_override else ("surface override" if item.get_surface_override_material(index) else "mesh")
			var name := material.resource_name if material else ""
			var base := material as BaseMaterial3D
			var info := {"source":from, "name":name, "resource":material.resource_path if material else ""}
			if base and base.albedo_texture:
				info["albedo"] = base.albedo_texture.resource_path
			if shader and shader.shader:
				info["shader"] = shader.shader.resource_path
			surfaces[str(info)] = info
	var expected: bool = car.variant != Car.TYPES.find("motorcycle")
	return {"id":Car.TYPES[car.variant], "legacy_index":car.variant, "lod":selected_lod,
		"visible_scene":actual.scene_file_path if actual else "",
		"expected_mesh":car.expected_model_path(), "scene":body.scene_file_path if body else "",
		"fallback":expected and (body == null or body.scene_file_path != car.expected_model_path()),
		"mesh_paths":mesh_paths.keys(), "materials":surfaces.values()}

static func write(report: Dictionary) -> String:
	var path := "user://shanghai-build-diagnostics.txt"
	var output := FileAccess.open(path,FileAccess.WRITE)
	if not output:
		return ""
	output.store_string(JSON.stringify(report,"  "))
	return path if output.get_error() == OK else ""
