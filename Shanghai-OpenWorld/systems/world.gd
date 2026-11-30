extends Node3D

const Skywalk = preload("res://systems/lujiazui_skywalk.gd")
const Landmarks = preload("res://assets/landmarks/landmarks.gd")
const YananTunnel = preload("res://systems/yanan_tunnel.gd")
const A = preload("res://scripts/art.gd")
const AERIAL_PERIMETER = preload("res://shaders/aerial_perimeter.gdshader")
const DISTANT_RIVER = preload("res://shaders/distant_huangpu.gdshader")
const CHUNK_PATH := "res://maps/chunks/%s.scn"
const REALITY_PATH := "res://maps/reality/%s.scn"
const TILE := 256.0
const TUNNEL_Y := -22.0
var data: Dictionary
var transport: Dictionary
var reality_world := true
var reality_index: Dictionary = {}
var city_skyline: Node3D
var loaded: Dictionary = {}
var pending: Dictionary = {}
var keys: Dictionary = {}
var water: Array[Array] = []
var surface_extensions: Array[Rect2] = []
var landmarks: Node3D
var skywalk := Skywalk.new()
var tunnel: PackedVector3Array
var yanan := YananTunnel.new()
var boat: Node3D
var ferry_path: PackedVector3Array
var ferry_segment := 0
var ferry_fraction := 0.0
var ferry_direction := 1
var ferry_pause := 10.0
var ferry_station := 0
var metro_markers: Array[Node3D] = []
var tunnel_segments: Node3D
const WAKE_MATERIAL = preload("res://shaders/wake.gdshader")
var stream_clock := 0.0
var aerial := false
var advance_tile := Vector2i(999,999)
var map_radius := 2
var active_tile := Vector2i(999, 999)
var threaded := true
var vegetation := 1.0
var prop_range := 200.0
var mount_time_ms := 0.0
var trace_hashes: Dictionary = {}
var missing_reality_paths: Dictionary = {}

var offline_regions: Node
var rejected_offline_tiles := {}

func start() -> void:
	threaded = DisplayServer.get_name() != "headless" and not OS.has_feature("web")
	data = JSON.parse_string(FileAccess.get_file_as_string("res://maps/city.json"))
	transport = JSON.parse_string(FileAccess.get_file_as_string("res://maps/transport_v9.json"))
	for key in data.tiles:
		keys[key] = true
	for tile: String in transport.get("surface_extensions", {}):
		var limits: Array = transport.surface_extensions[tile]
		var corner := Vector2(limits[0],limits[1])
		surface_extensions.append(Rect2(corner,Vector2(limits[2],limits[3])-corner))
		keys[tile] = true
	if offline_regions != null:
		offline_regions.mount_installed(data.tiles)
	for polygon in data.water:
		var rings := []
		for ring in polygon:
			var pts := PackedVector2Array()
			for p in ring:
				pts.append(Vector2(p[0], p[1]))
			rings.append(pts)
		water.append(rings)
	var source := FileAccess.get_file_as_string("res://maps/reality/index.json")
	if not source.is_empty():
		reality_index = JSON.parse_string(source)
	_load_city_skyline()
	landmarks = Landmarks.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.build(data.landmarks, data.bridge, transport)
	add_child(preload("res://systems/huangpu_memorial.gd").new())
	landmarks.set_reality_materials(reality_world)
	add_child(skywalk)
	skywalk.build()
	yanan.discover()
	tunnel = _points(data.tunnel, TUNNEL_Y)
	ferry_path = _points(data.ferry, -0.58)
	_build_tunnel()
	_build_ferry()
	_build_road_signs()

func chunk_path(key: String) -> String:
	if reality_world and offline_regions != null and not rejected_offline_tiles.has(key):
		var optional: String = offline_regions.mounted.get(key,"")
		if not optional.is_empty():
			return optional
	if reality_world and (key == "skyline" or key in reality_index.get("tiles", [])):
		var path := REALITY_PATH % key
		if ResourceLoader.exists(path):
			return path
		if not missing_reality_paths.has(path):
			missing_reality_paths[path] = true
			push_warning("Reality asset %s is unavailable; using the Performance scene" % path)
	return CHUNK_PATH % key

func _load_city_skyline() -> void:
	var path := chunk_path("skyline")
	var skyline := load(path) as PackedScene
	if skyline == null:
		push_warning("Could not load skyline %s; keeping the previous skyline" % path)
		return
	if is_instance_valid(city_skyline):
		remove_child(city_skyline)
		city_skyline.queue_free()
	city_skyline = skyline.instantiate()
	add_child(city_skyline)
	_aerial_context(city_skyline)

func set_reality(enabled: bool) -> void:
	if reality_world == enabled:
		return
	for key in pending.keys():
		if key in reality_index.get("tiles", []):
			ResourceLoader.load_threaded_get(pending[key])
			pending.erase(key)
	reality_world = enabled
	landmarks.set_reality_materials(enabled)
	_load_city_skyline()
	for key in loaded.keys():
		if key not in reality_index.get("tiles", []):
			continue
		var scene := load(chunk_path(key)) as PackedScene
		if scene == null:
			push_warning("Could not switch map tile %s; keeping the previous tile" % key)
			continue
		var previous: Node3D = loaded[key]
		remove_child(previous)
		previous.queue_free()
		_attach_chunk(key,scene)

func _aerial_context(distant: Node3D) -> void:
	var river := distant.get_node_or_null("BackingWater") as MeshInstance3D
	if river:
		var surface := ShaderMaterial.new()
		surface.shader = DISTANT_RIVER
		river.material_override = surface
	var falloff := MeshInstance3D.new()
	falloff.name = "UnmappedHorizon"
	falloff.position.y = -1.35
	falloff.layers = 2
	falloff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(16000,16000)
	falloff.mesh = plane
	var surface := ShaderMaterial.new()
	surface.shader = AERIAL_PERIMETER
	var bounds: Array = data.bounds
	surface.set_shader_parameter("bounds", Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
	for edge in [[1, "north_channel"],[3, "south_channel"],[0, "west_channel"]]:
		var axis := int(edge[0]) % 2
		var span := Vector2(INF,-INF)
		for pt: Vector2 in water[0][0]:
			if absf(pt[axis]-float(bounds[edge[0]])) < .07:
				span.x = minf(span.x,pt[1-axis])
				span.y = maxf(span.y,pt[1-axis])
		if span.is_finite():
			surface.set_shader_parameter(edge[1],span)
	falloff.material_override = surface
	distant.add_child(falloff)

func _points(rows: Array, height: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for row in rows:
		result.append(Vector3(row[0], height, row[1]))
	return result

func coordinate(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))

func id(tile: Vector2i) -> String:
	return "%s_%s" % [tile.x, tile.y]

func warm(at: Vector3) -> void:
	var center := coordinate(at)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var name_key := id(center + Vector2i(dx, dz))
			if keys.has(name_key) and not loaded.has(name_key):
				if pending.has(name_key):
					var waiting: PackedScene = ResourceLoader.load_threaded_get(pending[name_key])
					pending.erase(name_key)
					_attach_chunk(name_key, waiting)
				else:
					var packed: PackedScene = load(chunk_path(name_key))
					_attach_chunk(name_key, packed)

func _attach_chunk(key: String, scene: PackedScene) -> void:
	if scene == null and _reject_offline(key,chunk_path(key)):
		scene = load(chunk_path(key)) as PackedScene
	if scene == null:
		push_warning("Map tile %s could not load (%s); keeping the distant layer" % [key,chunk_path(key)])
		return
	var start_time := Time.get_ticks_usec()
	var piece := scene.instantiate()
	add_child(piece)
	loaded[key] = piece
	_chunk_quality(piece)
	mount_time_ms = (Time.get_ticks_usec() - start_time) / 1000.0

func trace_visible_assets(camera: Camera3D) -> Array:
	# View-frustum audit. Occlusion by other geometry is intentionally not inferred.
	var rows := []
	for entry: Dictionary in landmarks.models:
		for detail in ["near","mid","far"]:
			var model: Node3D = entry.get(detail)
			if model != null and model.visible:
				_trace_model(rows,camera,model,entry.key,detail,model.scene_file_path,"reference_rebuild")
	for piece: Node3D in loaded.values() + city_skyline.get_children():
		var tile: String = str(piece.get_meta("tile",""))
		var stage := "distant" if piece.get_parent() == city_skyline else "tile"
		var scene_path := chunk_path("skyline" if stage=="distant" else tile)
		for row: Array in piece.get_meta("building_records",[]):
			var mesh := piece.get_node_or_null(row[2]) as MeshInstance3D
			if mesh and camera.is_position_in_frustum(row[1]) and _trace_in_range(camera,mesh):
				rows.append(_trace_surface(mesh,row[0],row[1],stage,scene_path,"osm_extrusion",tile))
		for child: Node in piece.get_children():
			if child.has_meta("asset_id"):
				_trace_model(rows,camera,child,child.get_meta("asset_id"),child.get_meta("detail"),child.get_meta("source_mesh"),"reference_rebuild")
		if piece.has_meta("asset_id"):
			_trace_model(rows,camera,piece,piece.get_meta("asset_id"),piece.get_meta("detail"),piece.get_meta("source_mesh"),"reference_rebuild")
	return rows

func _trace_in_range(camera: Camera3D, mesh: MeshInstance3D) -> bool:
	var at := mesh.to_global(mesh.get_aabb().get_center())
	var distance := at.distance_to(camera.global_position)
	return mesh.is_visible_in_tree() and distance >= mesh.visibility_range_begin and (mesh.visibility_range_end<=0.0 or distance<mesh.visibility_range_end)

func _trace_model(rows: Array, camera: Camera3D, model: Node3D, key: String, detail: String, path: String, kind: String) -> void:
	var tile := id(coordinate(model.global_position))
	for node: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var at := node.to_global(node.get_aabb().get_center())
		if camera.is_position_in_frustum(at) and _trace_in_range(camera,node):
			rows.append(_trace_surface(node,key,at,detail,path,kind,tile))

func _trace_surface(mesh: MeshInstance3D, key: String, at: Vector3, detail: String, path: String, kind: String, tile: String) -> Dictionary:
	if not trace_hashes.has(path):
		trace_hashes[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	var textures := []
	var surfaces := []
	var unbound := false
	for index in mesh.mesh.get_surface_count():
		var material := mesh.get_active_material(index)
		var surface_textures := []
		if material is ShaderMaterial:
			for param: Dictionary in material.shader.get_shader_uniform_list():
				var tex: Variant = material.get_shader_parameter(param.name)
				if tex is Texture2D:
					surface_textures.append(tex.resource_path)
		elif material is BaseMaterial3D:
			for tex in [material.albedo_texture,material.normal_texture,material.roughness_texture,material.ao_texture,material.metallic_texture]:
				if tex is Texture2D:
					surface_textures.append(tex.resource_path)
		var source: String = material.shader.resource_path if material is ShaderMaterial else (material.resource_path if material else "")
		surfaces.append({"surface":index,"material":source,"textures":surface_textures})
		for texture in surface_textures:
			if texture not in textures:
				textures.append(texture)
		unbound = unbound or material==null
	return {"building_id":key,"tile":tile,"xyz":[at.x,at.y,at.z],"node":str(mesh.get_path()),"mesh":mesh.mesh.resource_path,
		"lod":detail,"source":path,"sha256":trace_hashes[path],"material":surfaces[0].material if not surfaces.is_empty() else "",
		"surfaces":surfaces,"textures":textures,"source_type":kind,"fallback":kind=="osm_extrusion",
		"unbound_material":unbound,"mesh_extent":str(mesh.get_aabb().size)}

func asset_in_center(camera: Camera3D) -> Dictionary:
	var center := camera.get_viewport().get_visible_rect().size*.5
	var best := center.length()*.17
	var selected := {}
	for record: Dictionary in trace_visible_assets(camera):
		var p := Vector3(record.xyz[0],record.xyz[1],record.xyz[2])
		var distance := center.distance_to(camera.unproject_position(p))
		if distance < best:
			best = distance
			selected = record
	return selected

func update_quality(quality: int, construction: float) -> void:
	prop_range = [95.0, 155.0, 210.0, 280.0, 350.0, 460.0][quality] * clampf(construction, 0.5, 1.2)
	for piece in loaded.values():
		_chunk_quality(piece)

func _chunk_quality(piece: Node3D) -> void:
	for child in piece.get_children():
		if child is MultiMeshInstance3D and String(child.name).begins_with("Tree"):
			child.multimesh.visible_instance_count = roundi(child.multimesh.instance_count * vegetation)
		elif child is GeometryInstance3D and String(child.name).begins_with("StreetDetail"):
			child.visibility_range_end = prop_range


func flight_boundary(at: Vector3) -> Vector3:
	var b: Array = data.bounds
	var point := Vector2(at.x,at.z)
	var nearest := point.clamp(Vector2(b[0],b[1])+Vector2.ONE*2.0,
		Vector2(b[2],b[3])-Vector2.ONE*2.0)
	for extension in surface_extensions:
		# Overlap the main world's flight margin at the actual shared border.
		var west_tile := extension.grow(-2.0).grow_side(SIDE_RIGHT,4.1)
		var on_tile := point.clamp(west_tile.position,west_tile.end)
		if point.distance_squared_to(on_tile) < point.distance_squared_to(nearest):
			nearest = on_tile
	return Vector3(nearest.x,at.y,nearest.y)

func flight_tile_ready(at: Vector3) -> bool:
	var key := id(coordinate(at))
	_request_tile(key)
	return not keys.has(key) or loaded.has(key)

func _reject_offline(key: String, path: String) -> bool:
	if not path.begins_with("res://hd_regions/"):
		return false
	rejected_offline_tiles[key] = true
	return true

func _request_tile(key: String) -> bool:
	if not keys.has(key) or loaded.has(key) or pending.has(key):
		return false
	var path := chunk_path(key)
	if threaded:
		if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
			if _reject_offline(key,path):
				return _request_tile(key)
			return false
		pending[key] = path
	else:
		var scene := load(path) as PackedScene
		if scene == null:
			if _reject_offline(key,path):
				return _request_tile(key)
			return false
		_attach_chunk(key, scene)
	return true

func _tile_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x-b.x), absi(a.y-b.y))

func stream(pos: Vector3, delta: float, lead := Vector3.ZERO) -> void:
	active_tile = coordinate(pos)
	aerial = pos.y > 180.0
	var radius := (1 if pos.y > 540.0 else 2) if aerial else map_radius
	advance_tile = coordinate(flight_boundary(pos + Vector3(lead.x, 0, lead.z).limit_length(460.0)*1.10))
	var mounted := 0
	for key in pending.keys():
		var path: String = pending[key]
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		pending.erase(key)
		if state != ResourceLoader.THREAD_LOAD_LOADED:
			if _reject_offline(key,path):
				_request_tile(key)
			continue
		var scene: PackedScene = ResourceLoader.load_threaded_get(path)
		var parts: Array = key.split("_")
		var cell := Vector2i(int(parts[0]),int(parts[1]))
		if not loaded.has(key) and (_tile_distance(cell,active_tile) <= radius+1 or _tile_distance(cell,advance_tile) <= 1):
			_attach_chunk(key, scene)
			mounted += 1
			if mounted == 2:
				break
	stream_clock += delta
	if stream_clock < .13:
		return
	stream_clock = 0
	var budget := maxi(0, 8 - pending.size()) if threaded else 3
	for horizon: Vector2i in [active_tile, coordinate(flight_boundary(pos+lead*.55)), advance_tile]:
		if budget > 0 and _request_tile(id(horizon)):
			budget -= 1
	for layer in range(1, radius + 1):
		for x in range(-layer, layer + 1):
			for z in range(-layer, layer + 1):
				if budget > 0 and maxi(absi(x),absi(z)) == layer and _request_tile(id(active_tile+Vector2i(x,z))):
					budget -= 1
	for key in loaded.keys():
		var row: Array = key.split("_")
		var cell := Vector2i(int(row[0]), int(row[1]))
		var distance := _tile_distance(cell,active_tile)
		if distance > radius+1 and _tile_distance(cell,advance_tile) > 1:
			loaded[key].queue_free()
			loaded.erase(key)
			continue
		var body := loaded[key].get_node_or_null("Geometry") as StaticBody3D
		if body:
			body.collision_layer = 1 if distance <= 1 or _tile_distance(cell,advance_tile) <= 1 else 0

func near_lamps(at: Vector3, count: int) -> Array:
	var candidates: Array = []
	for piece in loaded.values():
		var poles := piece.get_node_or_null("LampPoles") as MultiMeshInstance3D
		if poles == null or poles.position.distance_squared_to(at-piece.position) > 450.0*450.0:
			continue
		for index in poles.multimesh.instance_count:
			var anchor := poles.to_global(poles.multimesh.get_instance_transform(index).origin) + Vector3.UP * 2.70
			var distance := at.distance_squared_to(anchor)
			if distance < 55.0*55.0:
				candidates.append([distance,anchor])
	candidates.sort_custom(func(a,b): return a[0] < b[0])
	var result := []
	for i in mini(count,candidates.size()):
		result.append(candidates[i][1])
	return result

func is_water(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for polygon in water:
		if not Geometry2D.is_point_in_polygon(p, polygon[0]):
			continue
		var dry := false
		for i in range(1, polygon.size()):
			dry = dry or Geometry2D.is_point_in_polygon(p, polygon[i])
		if not dry:
			return true
	return false

func in_bounds(pos: Vector3) -> bool:
	var b: Array = data.bounds
	var point := Vector2(pos.x,pos.z)
	for section: Rect2 in surface_extensions:
		# Include the shared tile seam without opening the western map boundary elsewhere.
		var safe := Rect2(section.position + Vector2(.3,.3), section.size - Vector2(.6,.6))
		if safe.grow_side(SIDE_RIGHT,1.0).has_point(point):
			return true
	return pos.x > b[0] + 0.3 and pos.x < b[2] - 0.3 and pos.z > b[1] + 0.3 and pos.z < b[3] - 0.3

func last_end(index: int) -> Vector3:
	return tunnel[0] if index == 0 else tunnel[-1]

func gate(index: int) -> Vector3:
	var p := last_end(index)
	var other := tunnel[1] if index == 0 else tunnel[-2]
	p -= p.direction_to(other) * 13.0
	p.y = 0
	return p

func _build_tunnel() -> void:
	var root := Node3D.new()
	root.name = "YananTunnel"
	add_child(root)
	tunnel_segments = Node3D.new()
	tunnel_segments.name = "Underground"
	tunnel_segments.hide()
	root.add_child(tunnel_segments)
	var lane := A.textured("asphalt",Color("#a9abad"),.84,4.0)
	var wall := A.textured("concrete",Color("#97958a"),.84,4.8)
	var ceiling := A.material(Color("#4c4e4c"))
	var stripe := A.material(Color("#ead39e"), 0, 0.58, true)
	for i in range(1, tunnel.size()):
		var a := tunnel[i - 1]
		var b := tunnel[i]
		var length := a.distance_to(b) + 5.0
		var section := Node3D.new()
		tunnel_segments.add_child(section)
		section.position = (a + b) * 0.5
		section.rotation.y = atan2(a.x - b.x, a.z - b.z)
		A.box(section, Vector3(0, -0.45, 0), Vector3(15.5, 0.9, length), lane)
		A.collider(section, Vector3(0, -0.45, 0), Vector3(15.5, 0.9, length))
		A.box(section, Vector3(0, 5.7, 0), Vector3(16.8, 0.65, length), ceiling)
		A.collider(section, Vector3(0, 5.7, 0), Vector3(16.8, 0.65, length))
		for side in [-1, 1]:
			A.box(section, Vector3(side * 7.9, 2.55, 0), Vector3(0.58, 5.1, length), wall)
			# Short gaps at bends let the continuous drivable ribbon converge.
			A.collider(section, Vector3(side * 8.15, 2.55, 0), Vector3(0.52, 5.1, maxf(0.5, length - 10.0)))
			A.box(section, Vector3(side * 7.55, 1.45, 0), Vector3(0.06, 0.08, length), stripe)
		for j in range(-floori(length / 18), floori(length / 18) + 1):
			A.box(section, Vector3(0, 0.015, j * 8.8), Vector3(0.12, 0.025, 2.8), stripe)
			A.box(section, Vector3(0, 5.28, j * 8.8), Vector3(1.80, 0.14, 0.23), stripe)
	for index in 2:
		var gate_root := Node3D.new()
		root.add_child(gate_root)
		gate_root.position = gate(index)
		var interior := last_end(index)
		gate_root.rotation.y = atan2(gate_root.position.x - interior.x, gate_root.position.z - interior.z)
		for x in [-3.2, 3.2]:
			A.box(gate_root, Vector3(x, 1.5, 0), Vector3(0.23, 3, 0.23), stripe)
		A.box(gate_root, Vector3(0, 3, 0), Vector3(6.6, 0.16, 0.25), stripe)
		var sign := Label3D.new()
		sign.text = "旧版辅助过江 · 非车道\nLegacy assisted crossing · no roadway"
		sign.font = load("res://assets/textures/city-font.otf")
		sign.position = Vector3(0, 3.75, 0)
		sign.font_size = 42
		sign.pixel_size = 0.009
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		gate_root.add_child(sign)
		metro_markers.append(gate_root)

func _build_ferry() -> void:
	boat = Node3D.new()
	boat.name = "HuangpuFerry"
	add_child(boat)
	var sky := A.material(Color("#cad4d2"))
	var blue := A.material(Color("#2c7186"), 0.25)
	var glass := A.material(Color("#243c49"), 0.4)
	A.box(boat, Vector3(0, 0.37, 0.6), Vector3(8, 1.7, 27), blue)
	A.box(boat, Vector3(0, 1.28, 0), Vector3(8.5, 0.2, 29), sky)
	A.box(boat, Vector3(0, 2.36, 1), Vector3(6.1, 2.1, 17.0), sky)
	A.box(boat, Vector3(0, 3.1, 1), Vector3(6.2, 0.8, 17.15), glass)
	A.box(boat, Vector3(0, 3.57, 1), Vector3(6.5, 0.18, 17.8), sky)
	A.box(boat, Vector3(0, 4.5, 4.3), Vector3(1.3, 1.8, 1.2), blue)
	for x in [-3.8, 3.8]:
		A.box(boat, Vector3(x, 1.9, 0), Vector3(0.075, 0.09, 28), sky)
		for z in [-13, -9, -5, 0, 5, 9, 13]:
			A.box(boat, Vector3(x, 1.6, z), Vector3(0.075, 0.73, 0.075), sky)
	var wake := PlaneMesh.new()
	wake.size = Vector2(19,32)
	var wake_material := ShaderMaterial.new()
	wake_material.shader = WAKE_MATERIAL
	var wake_item := A.mesh(boat,wake,Vector3(0,.004,28.9),wake_material)
	wake_item.name = "Wake"
	wake_item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for index in 2:
		var p := ferry_path[0] if index == 0 else ferry_path[-1]
		var shore := Vector3(data.ferry_docks[index][0], p.y, data.ferry_docks[index][1])
		var dock := Node3D.new()
		dock.position = p.lerp(shore, 0.5) + Vector3.UP * 0.61
		dock.rotation.y = atan2(p.x - shore.x, p.z - shore.z)
		add_child(dock)
		var deck := Vector3(7.8, 0.38, p.distance_to(shore) + 12)
		A.box(dock, Vector3.ZERO, deck, A.material(Color("#7e7164")))
		A.collider(dock, Vector3.ZERO, deck)
		var sign := Label3D.new()
		sign.font = preload("res://assets/textures/city-font.otf")
		sign.text = "金陵东路渡口  /  JINLING EAST ROAD" if index == 0 else "东昌路渡口  /  DONGCHANG ROAD"
		sign.pixel_size = 0.007
		sign.font_size = 40
		sign.position = Vector3(0, 2.3, -4)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dock.add_child(sign)
	boat.position = ferry_path[0]

func move_ferry(delta: float) -> void:
	boat.get_node("Wake").visible = ferry_pause <= 0.0
	if ferry_pause > 0:
		ferry_pause = maxf(0, ferry_pause - delta)
		return
	var next := ferry_segment + ferry_direction
	var a := ferry_path[ferry_segment]
	var b := ferry_path[next]
	ferry_fraction += delta * 13.5 / a.distance_to(b)
	if ferry_fraction >= 1:
		ferry_segment = next
		ferry_fraction = 0
		boat.position = b
		if next == 0 or next == ferry_path.size() - 1:
			ferry_direction *= -1
			ferry_station = 0 if next == 0 else 1
			ferry_pause = 13.0
	else:
		boat.position = a.lerp(b, ferry_fraction)
		boat.rotation.y = lerp_angle(boat.rotation.y, atan2(a.x - b.x, a.z - b.z), delta * 1.6)
		boat.position.y += sin(Time.get_ticks_msec() * 0.0017) * 0.10

func _exit_tree() -> void:
	for key in pending:
		ResourceLoader.load_threaded_get(pending[key])
	pending.clear()

func set_tunnel_view(inside: bool) -> void:
	tunnel_segments.visible = inside

func _build_road_signs() -> void:
	var font: Font = load("res://assets/textures/city-font.otf")
	var post_mat := A.material(Color("#778382"),.42,.62)
	var board := A.material(Color("#244d5a"),.08,.79)
	for sign in [
		[Vector3(-178,.0,-552),.38,"陆家嘴环路","LUJIAZUI RING RD"],
		[Vector3(218,.0,22),1.23,"银城中路","YINCHENG MIDDLE RD"],
		[Vector3(-1082,.0,-438),PI*.93,"中山东一路","ZHONGSHAN E. 1ST RD"],
		[Vector3(-1231,.0,-544),PI*.21,"南京东路","NANJING E. RD"],
	]:
		var root := Node3D.new()
		root.position = sign[0]
		root.rotation.y = sign[1]
		add_child(root)
		A.cylinder(root,Vector3(0,1.45,0),2.90,.045,.044,post_mat,9)
		A.box(root,Vector3(0,2.66,0),Vector3(1.53,.44,.053),board)
		var label := Label3D.new()
		label.text = sign[2] + "
" + sign[3]
		label.font = font
		label.font_size = 36
		label.pixel_size = .0037
		label.outline_size = 0
		label.position = Vector3(0,2.67,.033)
		label.modulate = Color("#e7efe9")
		label.visibility_range_end = 65.0
		root.add_child(label)
