extends SceneTree

# OSM outlines retained as light collision proxies. Landmark GLBs own the
# visible walls and roofs in both map modes and at skyline distance.
const HAND_MODELLED_BUILDINGS := {"167061959": 19.67, "165591946": 22.0, "967281057": 6.80}
# The memorial's complete Blender mesh owns both visible surfaces and collision.
const HUANGPU_MEMORIAL_WAYS := ["524424597", "524424600", "524424604"]
# Keep the same recognizable commercial complex geometry in both modes.
const COMMERCIAL_BUILDINGS := ["526005642", "164968674", "423304682", "40779113"]

const CITY_SHADER = preload("res://shaders/city.gdshader")
const TREE_SHADER = preload("res://shaders/tree.gdshader")
const CONTACT_SHADER = preload("res://shaders/ground_contact.gdshader")
const POOL_SHADER = preload("res://shaders/light_pool.gdshader")
const WATER_SHADER = preload("res://shaders/huangpu.gdshader")
const BUILDING_COLORS := [
	Color("#8098a3"), Color("#879695"), Color("#8e8c82"), Color("#a1a29a"), Color("#566f82"),
	Color("#c6ab89"), Color("#aaa092"), Color("#bdad94"), Color("#8e8376"), Color("#b6a898"),
]
const PBR = preload("res://systems/pbr_materials.gd")
const BUND_REVEALS := Rect2(-1325,-770,250,520)
const PUDONG_REVEALS := Rect2(-355,-605,580,430)
const SLICE := Rect2(-284, -562, 200, 200)
const SLICE_FACADES := ["166125926", "1211163026", "1211163027", "965081037", "965004729", "1211163028"]
const ROAD_COLORS := [Color("#858686"), Color("#39404a"), Color("#313946"), Color("#2b3440"), Color("#6b7174")]
var surfaces: Dictionary
var origin := Vector3.ZERO
var solid := PackedVector3Array()
var materials: Array[Material] = []
var wall_u := Vector3.ZERO
var wall_origin := Vector3.ZERO
var style := 0.0
var wall_seed := 0.0
var shoreline: Array[PackedVector2Array] = []
var foliage: ArrayMesh
var leaf_material: ShaderMaterial
var prop_center: Vector3
var prop_yaw := 0.0
var uv_hint := Vector2.INF
var street_center := false
var contact_range := 0.0
var wall_normal := Vector3.ZERO
var slice_materials: Dictionary = {}
var props: Dictionary = {}
var roof_ducts: Array = []
var roof_kit: PackedScene
var reality: Dictionary = {}
var baking_reality := false
var reality_tiles: Array = []
var reality_architecture: Dictionary = {}
var pavers: ShaderMaterial
var natural_tree: Dictionary
var natural_tree_far: Dictionary
var kit_meshes: Dictionary = {}
var kit_placements: Dictionary = {}
const ROOF_KITS := ["air_plant","skylight","vent_bank"]

# The OSM compiler emits this unique source elevation for the old bridge.
const WAIBAIDU_TILES := ["-5_-4", "-5_-5"]
const WAIBAIDU_LEGACY_ELEVATION := 3.6

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A rendering backend is required to save MultiMesh instance buffers.")
		quit(1)
		return
	for i in range(8):
		var mat := ShaderMaterial.new()
		mat.shader = WATER_SHADER if i == 4 else CITY_SHADER
		if i != 4:
			mat.set_shader_parameter("surface_type", i)
			var surface: String = ["concrete", "asphalt", "concrete", "concrete", "", "paving", "grass", "asphalt"][i]
			for row in [["color_tex","albedo.jpg"], ["normal_tex","normal.png"], ["material_tex","rma.png"]]:
				mat.set_shader_parameter(row[0], load("res://assets/textures/pbr/%s_%s" % [surface, row[1]]))
			if i == 0:
				PBR.scan(mat,"concrete",["color_tex","normal_tex","material_tex"])
				PBR.scan(mat,"granite",["heritage_albedo","heritage_normal","heritage_arm"])
				PBR.scan(mat,"brick",["brick_albedo","brick_normal","brick_arm"])
				mat.set_shader_parameter("photographic",true)
		materials.append(mat)
	PBR.scan(materials[6],"grass",["color_tex","normal_tex","material_tex"])
	var pool := ShaderMaterial.new()
	pool.shader = POOL_SHADER
	materials.append(pool)
	var contact := ShaderMaterial.new()
	contact.shader = CONTACT_SHADER
	materials.append(contact)
	var distance_mat := ShaderMaterial.new()
	distance_mat.shader = CITY_SHADER
	distance_mat.set_shader_parameter("surface_type", 10)
	materials.append(distance_mat)
	for type in [1, 5]:
		var material := materials[type] as ShaderMaterial
		var texture_name := "asphalt_02" if type == 1 else "precast_stone_paving"
		var pattern := "res://assets/textures/lujiazui/%s_%s_1k.jpg"
		material.set_shader_parameter("color_tex", load(pattern % [texture_name, "diff"]))
		material.set_shader_parameter("normal_tex", load(pattern % [texture_name, "nor_gl"]))
		material.set_shader_parameter("material_tex", load(pattern % [texture_name, "arm"]))
		material.set_shader_parameter("photographic", true)
		slice_materials[type] = materials.size()
		materials.append(material)
	for entry in [["frame","metal",1,.52,.51,1.6], ["glass","metal",2,.35,.23,1.9],
		["stone","granite",0,0.0,.73,2.25], ["roof","concrete",6,0.0,.81,2.8],
		["roof_tile","roof",6,0.0,.79,2.1], ["roof_metal","metal",1,.56,.48,1.2]]:
		var material := PBR.make(entry[1],entry[2],Color.WHITE,entry[4],entry[3],entry[5],true)
		if entry[0] == "glass":
			PBR.glazing(material,"office",false)
		slice_materials[entry[0]] = materials.size()
		materials.append(material)
	var soil := PBR.make("soil",0,Color("#b5a492"),.93,0.0,2.2)
	slice_materials["soil"] = materials.size()
	materials.append(soil)
	var promenade := materials[5].duplicate() as ShaderMaterial
	PBR.scan(promenade,"bund_setts",["color_tex","normal_tex","material_tex"])
	promenade.set_shader_parameter("photographic",true)
	slice_materials["promenade"] = materials.size()
	materials.append(promenade)
	slice_materials["rail"] = materials.size()
	materials.append(PBR.make("metal",1,Color("#59676a"),.49,.65,1.5))
	for label in ROOF_KITS + ["historic_bay","metal_bay","drainage"]:
		kit_meshes[label] = _read_kit(label)
	roof_kit = load("res://assets/scenery/roof/air_duct.glb")
	for label in ["tree", "lamp", "bench", "planter"]:
		var asset := (load("res://assets/scenery/lujiazui/%s.glb" % label) as PackedScene).instantiate() as Node3D
		var part := asset as MeshInstance3D
		if not part:
			part = asset.find_children("*", "MeshInstance3D", true, false)[0]
		var prop_mesh := part.mesh
		if label == "tree":
			prop_mesh = prop_mesh.duplicate() as Mesh
			for index in prop_mesh.get_surface_count():
				var surface := prop_mesh.surface_get_material(index) as BaseMaterial3D
				if surface and surface.resource_name.contains("leaves"):
					var leaves := surface.duplicate() as BaseMaterial3D
					leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					leaves.alpha_scissor_threshold = .40
					prop_mesh.surface_set_material(index, leaves)
		props[label] = {"mesh":prop_mesh, "transform":part.transform if part != asset else Transform3D.IDENTITY}
		asset.free()
	leaf_material = ShaderMaterial.new()
	leaf_material.shader = TREE_SHADER
	leaf_material.set_shader_parameter("PlaneLeaf", load("res://assets/textures/pbr/foliage.png"))
	foliage = _make_foliage()
	baking_reality = "--reality" in OS.get_cmdline_user_args()
	reality = JSON.parse_string(FileAccess.get_file_as_string("res://maps/reality/index.json"))
	reality_tiles = reality.tiles
	for ident: String in reality.buildings:
		if not _uses_authored_building(ident):
			continue
		var spec: Dictionary = reality.buildings[ident]
		reality_architecture[spec.tile] = reality_architecture.get(spec.tile, []) + [spec]
	if baking_reality:
		var bench := (load("res://assets/scenery/lujiazui/bund_bench.glb") as PackedScene).instantiate() as Node3D
		var bench_mesh: MeshInstance3D = bench.find_children("*","MeshInstance3D",true,false)[0]
		props["bund_bench"] = {"mesh":bench_mesh.mesh,"transform":bench_mesh.transform}
		bench.free()
		for item: Array in [["street_lamp_01","props"],["planter_box_02","props"],["shrub_02","vegetation"]]:
			var path := "res://assets/runtime/%s/%s.glb" % [item[1],item[0]]
			var asset := (load(path) as PackedScene).instantiate() as Node3D
			var mesh: MeshInstance3D = asset if asset is MeshInstance3D else asset.find_children("*","MeshInstance3D",true,false)[0]
			props[item[0]] = {"mesh":mesh.mesh,"transform":mesh.transform}
			asset.free()
		pavers = materials[5].duplicate() as ShaderMaterial
		PBR.scan(pavers, "sidewalk", ["color_tex","normal_tex","material_tex"])
		pavers.set_shader_parameter("photographic",true)
		slice_materials["reality_pavers"] = materials.size()
		materials.append(pavers)
		var asphalt := materials[slice_materials[1]].duplicate() as ShaderMaterial
		PBR.scan(asphalt,"roads",["color_tex","normal_tex","material_tex"])
		slice_materials["reality_asphalt"] = materials.size()
		materials.append(asphalt)
		natural_tree = _read_reality_tree("reality_tree")
		natural_tree_far = _read_reality_tree("reality_tree_far")
	var city: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/city.json"))
	for polygon in city.water:
		for ring in polygon:
			var edge := PackedVector2Array()
			for point in ring:
				edge.append(Vector2(point[0], point[1]))
			shoreline.append(edge)
	var only_tiles: Array[String] = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--tile="):
			only_tiles.append(argument.trim_prefix("--tile="))
	var bake_skyline := only_tiles.is_empty() or "--skyline" in OS.get_cmdline_user_args()
	if bake_skyline:
		var skyline := Node3D.new()
		skyline.name = "Skyline"
		for tile in city.tiles:
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/source/chunks/%s.json" % tile))
			var buildings: Array = data.get("buildings",[])
			if buildings.is_empty():
				continue
			surfaces = {}
			origin = _center(tile)
			var group := Node3D.new()
			group.name = "Distant_" + tile.replace("-", "N")
			group.set_meta("tile",tile)
			group.position = origin
			skyline.add_child(group)
			group.owner = skyline
			_attach_distant(group, buildings)
			if group.get_child_count() > 0:
				group.get_child(0).owner = skyline
		_bake_background(skyline, city.tiles)
		for specs: Array in reality_architecture.values():
			for spec: Dictionary in specs:
				_place_reality_building(skyline, spec, "far", Vector3.ZERO, 425.0, 0.0)
		var directory := "res://maps/reality/" if baking_reality else "res://maps/chunks/"
		_save(skyline, directory+"skyline.scn")
	var tile_ids: Array = reality_tiles if baking_reality else city.tiles
	if not baking_reality:
		var transport: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/transport_v9.json"))
		tile_ids = tile_ids + transport.get("surface_extensions", {}).keys()
	if not only_tiles.is_empty():
		tile_ids = tile_ids.filter(func(tile: String) -> bool: return tile in only_tiles)
	for tile in tile_ids:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/source/chunks/%s.json" % tile))
		_bake(tile, data)
	print("Map bake complete, ", tile_ids.size(), " chunk scenes", " plus skyline" if bake_skyline else "")
	quit()

func _bake_background(skyline: Node3D, ids: Array) -> void:
	# One low, continuous georeferenced land-and-water mesh under the streamed tiles.
	# Keep it off the reflection camera and below the detailed height to avoid seams.
	surfaces = {}
	origin = Vector3.ZERO
	for tile in ids:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/source/chunks/%s.json" % tile))
		_flat(data.get("land",[]),-.18,"BackingLand",Color("#7a7e72"))
		_flat(data.get("water",[]),-.83,"BackingWater",Color("#404947"))
		for row: Array in data.get("road",[]):
			if float(row[1]) < 1.0:
				_flat(row[2],-.115,"BackingRoad",Color("#5a5b55") if int(row[0]) in [1,2,3] else Color("#898882"))
	for label in ["BackingLand", "BackingWater", "BackingRoad"]:
		_attach(skyline,label,4 if label=="BackingWater" else 2)
		var item := skyline.get_node_or_null(label) as MeshInstance3D
		if item == null:
			continue
		item.layers = 2


func _center(key: String) -> Vector3:
	var pair := key.split("_")
	return Vector3((float(pair[0]) + 0.5) * 256.0, 0, (float(pair[1]) + 0.5) * 256.0)

func _uses_authored_building(ident: String) -> bool:
	return reality.buildings.has(ident) and (baking_reality or ident in COMMERCIAL_BUILDINGS)

func _attach_distant(root: Node3D, buildings: Array) -> void:
	var related := []
	for building in buildings:
		if HAND_MODELLED_BUILDINGS.has(building[0]) or building[0] in HUANGPU_MEMORIAL_WAYS:
			continue
		if not _uses_authored_building(building[0]):
			_building(building, "HLOD", false)
			related.append(_asset_record(building,"HLOD"))
	_attach(root, "HLOD", 10, 405.0)
	root.set_meta("building_records",related)

func _asset_record(building: Array, mesh: String) -> Array:
	var ring: Array = building[3][0]
	return [building[0],Vector3(ring[0][0],float(building[1])*.6,ring[0][1]),mesh]

func _surface(key: String) -> SurfaceTool:
	if not surfaces.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[key] = st
	return surfaces[key]

func _point(a: Array, index: int, height: float) -> Vector3:
	return Vector3(float(a[index]), height, float(a[index + 1]))

func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3, collision := false) -> void:
	if (b - a).cross(c - a).length_squared() < 0.000001:
		return
	var st := _surface(key)
	for point in [a, b, c]:
		st.set_color(color)
		st.set_normal(normal)
		var uv := Vector2((point - wall_origin).dot(wall_u), wall_seed)
		if uv_hint.is_finite():
			var local: Vector3 = (point - prop_center).rotated(Vector3.UP, -prop_yaw)
			uv = Vector2(local.x / uv_hint.x, local.z / uv_hint.y) + Vector2.ONE * 0.5
		if key == "Contact":
			uv = Vector2((point-wall_origin).dot(wall_normal) / contact_range, 0)
		elif key == "water":
			uv.x = _shore_distance(Vector2(point.x, point.z))
		st.set_uv(uv)
		st.set_uv2(Vector2(style, 0.0))
		st.add_vertex(point - origin)
		if collision:
			solid.append(point - origin)

func _shore_distance(p: Vector2) -> float:
	var value := 38.0 * 38.0
	for ring in shoreline:
		for i in range(1, ring.size()):
			var from := ring[i - 1]
			var end := ring[i]
			if p.x < minf(from.x, end.x) - 38 or p.x > maxf(from.x, end.x) + 38 or p.y < minf(from.y, end.y) - 38 or p.y > maxf(from.y, end.y) + 38:
				continue
			value = minf(value, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, from, end)))
	return sqrt(value)

func _flat(data: Array, height: float, key: String, color: Color, collision := false) -> void:
	for index in range(0, data.size(), 6):
		var a := _point(data, index, height)
		var b := _point(data, index + 2, height)
		var c := _point(data, index + 4, height)
		if (b - a).cross(c - a).y > 0:
			_tri(key, a, c, b, color, Vector3.UP, collision)
		else:
			_tri(key, a, b, c, color, Vector3.UP, collision)

func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3, collision := false) -> void:
	_tri(key, a, b, c, color, normal, collision)
	_tri(key, a, c, d, color, normal, collision)

func _make_foliage() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var randomizer := RandomNumberGenerator.new()
	randomizer.seed = 14778
	for i in 15:
		var a := i * 2.39996
		var height := randomizer.randf_range(-0.96, 1.43)
		var reach := 0.85 if i > 5 else 0.34
		var pivot := Vector3(cos(a) * reach, height, sin(a) * reach)
		var size := randomizer.randf_range(1.35, 2.22)
		var basis := Basis.from_euler(Vector3(randomizer.randf_range(-0.77, 0.77), a, randomizer.randf_range(-0.45, 0.45)))
		var entries := [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,0), Vector2(1,1), Vector2(0,1)]
		for uv in entries:
			surface.set_uv(uv)
			surface.set_normal((basis.z + Vector3.UP * 0.32).normalized())
			surface.add_vertex(pivot + basis * Vector3((uv.x - 0.5) * size, (0.5 - uv.y) * size, 0))
	return surface.commit()

func _box_surface(key: String, center: Vector3, size: Vector3, yaw: float, color: Color, collision := false) -> void:
	var half := size * 0.5
	var corners := [
		Vector3(-half.x,-half.y,-half.z), Vector3(half.x,-half.y,-half.z),
		Vector3(half.x,-half.y,half.z), Vector3(-half.x,-half.y,half.z),
		Vector3(-half.x,half.y,-half.z), Vector3(half.x,half.y,-half.z),
		Vector3(half.x,half.y,half.z), Vector3(-half.x,half.y,half.z),
	]
	for i in corners.size():
		corners[i] = center + corners[i].rotated(Vector3.UP, yaw)
	for face in [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7], [3,2,1,0]]:
		var a: Vector3 = corners[face[0]]
		var b: Vector3 = corners[face[1]]
		var c: Vector3 = corners[face[2]]
		var d: Vector3 = corners[face[3]]
		_quad(key, a, b, c, d, color, (c-a).cross(b-a).normalized(), collision)

func _fixture(row: Array) -> void:
	var p := _point(row, 0, 0)
	var yaw: float = row[2]
	var direction := Basis(Vector3.UP, yaw)
	var variant := int(row[3])
	var grey := Color("#63706e")
	var warm := Color("#8b684a")
	var concrete := Color("#a7a198")
	var black := Color("#3f4748")
	match variant:
		0:
			_box_surface("StreetDetail", p + Vector3.UP * .49, Vector3(.36,.98,.35), yaw, grey)
			_box_surface("StreetDetail", p + Vector3.UP * .99, Vector3(.40,.08,.39), yaw, black)
		1:
			for offset in [-.62,.62]:
				_box_surface("StreetDetail", p + direction.z * offset + Vector3.UP * .21, Vector3(.45,.42,.10), yaw, grey)
			for offset in [-.17,-.05,.07,.19]:
				_box_surface("StreetDetail", p + direction.x * offset + Vector3.UP * .47, Vector3(.085,.07,1.56), yaw, warm)
			_box_surface("StreetDetail", p + direction.x * .23 + Vector3.UP * .72, Vector3(.07,.28,1.53), yaw, warm)
		2:
			_box_surface("StreetDetail", p + Vector3.UP * .37, Vector3(.23,.74,.23), yaw, Color("#9e372e"))
			_box_surface("StreetDetail", p + Vector3.UP * .70, Vector3(.32,.13,.30), yaw, Color("#ad4a36"))
			_box_surface("StreetDetail", p + Vector3.UP * .49, Vector3(.46,.13,.17), yaw, Color("#9e372e"))
		3:
			for j in [-1.0,0.0,1.0]:
				_box_surface("StreetDetail", p + direction.z * j * 0.65 + Vector3.UP * .35, Vector3(.095,.70,.095), yaw, grey)
		4:
			_box_surface("StreetDetail", p + Vector3.UP * .18, Vector3(.62,.36,1.25), yaw, concrete)
			_box_surface("StreetDetail", p + Vector3.UP * .37, Vector3(.51,.045,1.12), yaw, Color("#806740"))
		5:
			_box_surface("StreetDetail", p + Vector3.UP * .48, Vector3(.46,.96,.72), yaw, Color("#647370"))
		6:
			for offset in [-.69,.69]:
				_box_surface("StreetDetail", p + direction.z * offset + Vector3.UP * 1.14, Vector3(.08,2.28,.08), yaw, grey)
			_box_surface("StreetDetail", p + Vector3.UP * 2.31, Vector3(.87,.045,1.64), yaw, grey)
			_box_surface("StreetDetail", p + direction.x*.43 + Vector3.UP*1.8, Vector3(.035,.33,1.40), yaw, Color("#35616d"))
		7:
			var start := p + Vector3.UP * .068
			for j in 16:
				var a := j * TAU / 16.0
				var b := (j+1) * TAU / 16.0
				_tri("StreetDetail", start, start+Vector3(cos(a)*.31,0,sin(a)*.31), start+Vector3(cos(b)*.31,0,sin(b)*.31), black, Vector3.UP)

func _pool(at: Vector3, heading: float) -> void:
	prop_center = at
	prop_yaw = heading
	var direction := Basis(Vector3.UP, heading)
	var a := direction.x * 3.7
	var b := direction.z * 5.4
	uv_hint = Vector2(7.4, 10.8)
	_quad("Spill", at-a-b, at+a-b, at+a+b, at-a+b, Color("#e5b77f"), Vector3.UP)
	uv_hint = Vector2.INF

func _building(record: Array, key: String, collision: bool) -> void:
	var height: float = record[1]
	style = float(record[2])
	wall_seed = float(absi(str(record[0]).hash()) % 173)
	var color: Color = BUILDING_COLORS[int(record[2])]
	if not collision:
		_flat(record[4], height, key, color.darkened(.26), false)
	else:
		_flat(record[4], height, "RoofTile" if int(record[2]) >= 5 else "RoofMembrane", color.lightened(.08), true)
	if not collision and height > 12.0 and record[3].size() == 1:
		_distant_roof(record[3][0],height,color,int(wall_seed))
	var detailed := false
	if collision and not record[3].is_empty():
		var outline: Array = record[3][0]
		var polygon := PackedVector2Array()
		var middle := Vector2.ZERO
		for point in outline:
			polygon.append(Vector2(point[0],point[1]))
			middle += polygon[-1]
		middle /= maxf(1, polygon.size())
		detailed = record[0] in SLICE_FACADES or ((BUND_REVEALS.has_point(middle) or PUDONG_REVEALS.has_point(middle)) and height <= 72.0 and height >= 12.0)
		if height > 9.5 and polygon.size() > 3:
			_roof_accessories(polygon,middle,height,color,detailed)
	for ring in record[3]:
		for j in ring.size():
			var a := _point(ring[j], 0, 0)
			var b := _point(ring[(j + 1) % ring.size()], 0, 0)
			var normal := (b - a).cross(Vector3.UP).normalized()
			wall_u = a.direction_to(b)
			wall_origin = a
			if detailed and a.distance_to(b) > 2.3:
				solid.append_array([a-origin, a+Vector3.UP*height-origin, b+Vector3.UP*height-origin,
					a-origin, b+Vector3.UP*height-origin, b-origin])
				_panel_facade(a, b, height, normal, color)
			else:
				_quad(key, a, a + Vector3.UP * height, b + Vector3.UP * height, b,
					color, normal, collision)
			if street_center and collision and a.distance_to(b) > 1.3:
				var from := a + Vector3.UP*.087
				var end := b + Vector3.UP*.087
				wall_normal = normal
				contact_range = 1.18
				_quad("Contact",from,end,end+normal*contact_range,from+normal*contact_range,Color.WHITE,Vector3.UP)
			if street_center and collision and height > 8.0 and not detailed:
				var crevice := normal * .18
				var width := a.distance_to(b)
				var yaw := atan2(wall_u.x, wall_u.z)
				if width > 5.0:
					var center := a.lerp(b,.5)
					_box_surface("StreetDetail", center + crevice + Vector3.UP*4.25, Vector3(.50,.20,width*.94), yaw, color.lightened(.07))
					if style > 4.5 and width > 7.0:
						for jx in range(1, mini(9, floori(width/2.7))):
							var source := a + wall_u * jx * 2.7 + crevice + Vector3.UP*1.92
							_box_surface("StreetDetail", source, Vector3(.41,3.84,.24), yaw, color.lightened(.15))
			if int(record[2]) >= 5 and collision and height > 12.0:
				for h in [3.05, height - 0.75, height - 2.0]:
					var offset := normal * 0.12
					var c: Vector3 = a + Vector3.UP * h + offset
					var d: Vector3 = b + Vector3.UP * h + offset
					_quad("details", c - offset * 2.0, c + Vector3.UP * 0.26 - offset * 2.0,
						d + Vector3.UP * 0.26 - offset * 2.0, d - offset * 2.0, color.lightened(0.22), normal)
					_quad("details", c, c + Vector3.UP * 0.26, d + Vector3.UP * 0.26, d,
						color.lightened(0.22), normal)

func _distant_roof(outline: Array, height: float, tone: Color, variation: int) -> void:
	var form := PackedVector2Array()
	var center := Vector2.ZERO
	var longest := 0.0
	var bearing := 0.0
	for index in outline.size():
		var a := Vector2(outline[index][0],outline[index][1])
		var b := Vector2(outline[(index+1)%outline.size()][0],outline[(index+1)%outline.size()][1])
		form.append(a)
		center += a
		var span := a.distance_to(b)
		if span > longest:
			longest = span
			bearing = atan2(b.x-a.x,b.y-a.y)
	center /= float(form.size())
	var span := minf(5.4,longest*.23)
	if span < 2.0 or variation%7 == 0:
		return
	for corner: Vector2 in [Vector2(-span,-span*.65),Vector2(span,-span*.65),Vector2(-span,span*.65),Vector2(span,span*.65)]:
		if not Geometry2D.is_point_in_polygon(center+corner.rotated(-bearing),form):
			return
	var cap := .64+float(variation%4)*.31
	var at := Vector3(center.x,height+cap*.5,center.y)
	_box_surface("HLOD",at,Vector3(span*1.58,cap,span*1.05),bearing,tone.darkened(.32))
	if variation%3 == 0:
		_box_surface("HLOD",at+Vector3.UP*cap*.62,Vector3(span*1.01,.30,span*.69),bearing,tone.lightened(.07))

func _roof_accessories(form: PackedVector2Array, middle: Vector2, height: float, color: Color, detailed: bool) -> void:
	if not Geometry2D.is_point_in_polygon(middle,form):
		return
	var longest := 0.0
	var bearing := 0.0
	for index in form.size():
		var a := form[index]
		var b := form[(index+1)%form.size()]
		var length := a.distance_to(b)
		if length > longest:
			longest = length
			bearing = atan2(b.x-a.x,b.y-a.y)
		if length < 3.2:
			continue
		var ab := Vector3((a.x+b.x)*.5,height+.23,(a.y+b.y)*.5)
		var angle := atan2(b.x-a.x,b.y-a.y)
		_box_surface("RoofTrim",ab,Vector3(.20,.46,length),angle,color.lightened(.17))
		if detailed:
			_box_surface("RoofMetal",ab+Vector3.UP*.255,Vector3(.28,.055,length),angle,Color("#8b9697"))
	var center := Vector3(middle.x,height,middle.y)
	var rotated := Vector3.RIGHT.rotated(Vector3.UP,bearing)
	if longest > 11.0 and Geometry2D.is_point_in_polygon(middle+Vector2(rotated.x,rotated.z)*2.6,form):
		_box_surface("RoofTrim",center+Vector3.UP*.78+rotated*1.55,Vector3(3.2,1.56,2.45),bearing,color.lightened(.12))
		_box_surface("RoofMetal",center+Vector3.UP*1.65+rotated*1.55,Vector3(3.32,.16,2.56),bearing,Color("#a1aba8"))
		_box_surface("RoofMetal",center+Vector3.UP*.035-rotated*1.1,Vector3(.82,.06,2.4),bearing,Color("#747a79"))
	if longest >= 7.5:
		var center2 := Vector2(center.x,center.z)
		var roof_offset := rotated * -1.50 if longest > 11.0 else Vector3.ZERO
		center2 += Vector2(roof_offset.x,roof_offset.z)
		var axes := [Vector2(-1.18,-.80),Vector2(1.18,-.80),Vector2(-1.18,.80),Vector2(1.18,.80)]
		var fits := true
		for corner: Vector2 in axes:
			if not Geometry2D.is_point_in_polygon(center2+corner.rotated(-bearing),form):
				fits = false
				break
		if fits:
			var label: String = ROOF_KITS[posmod(int(wall_seed),ROOF_KITS.size())]
			if detailed or int(wall_seed)%3 != 0:
				_place_kit(label,Transform3D(Basis(Vector3.UP,bearing),center+roof_offset))

	if detailed and longest >= 13.0 and roof_ducts.size() < 14:
		var at := center-rotated*1.9
		if Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),form):
			roof_ducts.append([at,bearing])

func _read_kit(label: String) -> Mesh:
	var pack := "street" if label == "drainage" else "buildings"
	var detail := "far" if label == "drainage" else "near"
	var packed := load("res://assets/models/%s/%s_%s.glb" % [pack,label,detail]) as PackedScene
	var kit := packed.instantiate()
	var result := ArrayMesh.new()
	var finishes: Dictionary = {
		"Plinth": ["concrete",0,Color("#9b9790"),.74,0.0],
		"Limestone": ["sandstone",0,Color("#c9bb9f"),.76,0.0],
		"Steel": ["metal",1,Color("#515d65"),.53,.57],
		"Silver": ["metal",1,Color("#aab4bb"),.44,.60],
		"Copper": ["metal",1,Color("#7f674d"),.47,.45],
		"Glazing": ["metal",2,Color("#80a3ae"),.26,0.0],
	}
	for item: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		for index in item.mesh.get_surface_count():
			var name := String(item.mesh.surface_get_material(index).resource_name)
			var spec: Array = finishes[name]
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,item.mesh.surface_get_arrays(index))
			var material := PBR.make(spec[0],spec[1],spec[2],spec[3],spec[4],1.25)
			if name == "Glazing":
				PBR.glazing(material,"office",false)
			result.surface_set_material(result.get_surface_count()-1,material)
	kit.free()
	return result

func _place_kit(label: String, transform: Transform3D) -> void:
	if not kit_placements.has(label):
		kit_placements[label] = []
	transform.origin -= origin
	kit_placements[label].append(transform)

func _attach_kits(root: Node3D) -> void:
	for label in kit_placements:
		var transforms: Array = kit_placements[label]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = kit_meshes[label]
		batch.instance_count = transforms.size()
		for index in transforms.size():
			batch.set_instance_transform(index,transforms[index])
		var item := MultiMeshInstance3D.new()
		item.name = "Blender_" + label
		item.multimesh = batch
		item.visibility_range_end = 90.0 if label == "drainage" else (160.0 if label.ends_with("_bay") else 430.0)
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(item)
		item.owner = root

func _attach_roof_ducts(root: Node3D) -> void:
	for item in roof_ducts:
		var kit := roof_kit.instantiate() as Node3D
		kit.position = item[0]-origin
		kit.rotation.y = item[1]
		root.add_child(kit)
		kit.owner = root
		var views := kit.find_children("*","MeshInstance3D",true,false)
		if kit is MeshInstance3D:
			views.append(kit)
		for view: MeshInstance3D in views:
			view.visibility_range_end = 175.0

func _panel_facade(a: Vector3, b: Vector3, height: float, normal: Vector3, color: Color) -> void:
	var wall := a.direction_to(b)
	var count := maxi(1, roundi(a.distance_to(b) / (2.35 if style < 2.5 else 3.05)))
	var step := a.distance_to(b) / count
	var floors := maxi(1, roundi((height - 4.15) / 3.32))
	var floor_height := (height-4.15) / floors
	var stone := color.lightened(.16)
	var frame := Color("#444d52") if style < 2.5 else Color("#635f59")
	for column in count:
		var x := column*step
		if column%3 == int(wall_seed)%3:
			var basis := Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
			var position := a+wall*(x+step*.50)+normal*.07+Vector3.UP*(4.30 if style >= 5.0 else .31)
			var label := "historic_bay" if style >= 5.0 else "metal_bay"
			_place_kit(label,Transform3D(basis.scaled_local(Vector3(step*.50,1.0,1.0)),position))

		for level in floors+1:
			var y := 4.15+(level-1)*floor_height if level else 0.0
			var h := floor_height if level else 4.15
			var mullion := .105 if style < 2.5 else .24
			var base := .20 if level == 0 else .51
			var glass_color := Color("#66818f").lerp(Color("#334b55"), float((column*13+level*17)%11)/11.0)
			if level == 0:
				glass_color = glass_color.darkened(.17)
				_facade_rect("FacadeStone", a, wall, normal, x, y, step, .15, .22, stone)
			_facade_rect("FacadeGlass", a, wall, normal, x+mullion, y+base, step-mullion*2, h-base-.28, .055, glass_color)
			_facade_rect("FacadeFrame", a, wall, normal, x, y+base, mullion, h-base-.25, .18, frame)
			_facade_rect("FacadeFrame", a, wall, normal, x+step-mullion, y+base, mullion, h-base-.25, .18, frame)
			_facade_rect("FacadeStone", a, wall, normal, x, y+h-.30, step, .30, .25, stone)
			_facade_rect("FacadeFrame", a, wall, normal, x+step*.55, y+base, .046, h-base-.29, .16, frame)
			if level:
				_facade_rect("FacadeStone", a, wall, normal, x, y, step, base+.025, .21, stone.darkened(.13))
			var reveal_a := a + wall*(x+mullion) + Vector3.UP*(y+base)
			var reveal_b := a + wall*(x+step-mullion) + Vector3.UP*(y+base)
			_quad("FacadeFrame", reveal_a+normal*.05, reveal_b+normal*.05,
				reveal_b+normal*.23, reveal_a+normal*.23, frame, Vector3.UP)

func _facade_rect(key: String, start: Vector3, wall: Vector3, normal: Vector3,
		x: float, y: float, w: float, h: float, offset: float, color: Color) -> void:
	var a := start + wall*x + Vector3.UP*y + normal*offset
	var b := a + wall*w
	_quad(key,a,a+Vector3.UP*h,b+Vector3.UP*h,b,color,normal)

func _too_close(points: Array, point: Vector2, spacing: float) -> bool:
	for row: Array in points:
		if point.distance_squared_to(Vector2(row[0],row[1])) < spacing*spacing:
			return true
	return false

func _prop_batch(root: Node3D, label: String, selection: String, items: Array, scale_factor: float, max_distance: float, min_distance := 0.0) -> void:
	if items.is_empty():
		return
	var info: Dictionary = props[selection]
	var mesh := info.mesh as Mesh
	var center := _batch_anchor(items)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = items.size()
	for i in items.size():
		var item: Array = items[i]
		var variation := clampf(item[2], .80, 1.22) if selection == "tree" else 1.0
		var angle := i * 2.39 if selection == "tree" else float(item[2]) + (PI*.5 if selection in ["bench","planter"] else 0.0)
		var sizing := scale_factor * variation
		var height := mesh.get_aabb().size.y
		if selection == "tree":
			sizing *= 5.6 / maxf(height, .01)
		elif selection in ["lamp","street_lamp_01"]:
			sizing *= 5.5 / maxf(height, .01)
		elif selection == "shrub_02":
			sizing *= .82 / maxf(height,.01)
		elif selection == "planter_box_02":
			sizing *= .61 / maxf(height,.01)
		var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE*sizing)
		var at := Vector3(item[0],.035,item[1])-origin-center-basis*Vector3(0,mesh.get_aabb().position.y,0)
		multi.set_instance_transform(i, Transform3D(basis, at)*info.transform)
	var result := MultiMeshInstance3D.new()
	result.name = label
	result.position = center
	result.multimesh = multi
	result.visibility_range_begin = min_distance
	result.visibility_range_end = max_distance
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if label.begins_with("TreeRealityNear") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(result)
	result.owner = root

func _attach(root: Node3D, key: String, material: int, begin := 0.0, end := 0.0) -> void:
	if not surfaces.has(key):
		return
	var st: SurfaceTool = surfaces[key]
	st.index()
	var mi := MeshInstance3D.new()
	mi.name = key
	if key in ["ground","seabed","roads","footways","lawn","paint","water","Contact","Spill","SliceDrive","SlicePaved","BundPromenade"]:
		mi.layers = 2
	mi.mesh = st.commit()
	mi.material_override = materials[material]
	mi.visibility_range_begin = begin
	mi.visibility_range_end = end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key in ["buildings", "near_buildings", "StreetDetail", "FacadeFrame", "FacadeStone"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.owner = root

func _batch_anchor(items: Array) -> Vector3:
	var sum := Vector3.ZERO
	for item: Array in items:
		sum += _point(item, 0, 0)
	return sum/float(items.size()) - origin

func _batch(root: Node3D, label: String, items: Array, mesh: Mesh, color: Color, height: float, distance_limit: float, begin := 0.0, override: Material = null) -> void:
	if items.is_empty():
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.87
	var center := _batch_anchor(items) if begin > 0 else Vector3.ZERO
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = items.size()
	for index in items.size():
		var item: Array = items[index]
		var scale_factor: float = item[2] if label != "LampPoles" else 1.0
		var yaw := float(index % 17) * 0.31 if label.begins_with("Tree") else 0.0
		multi.set_instance_transform(index, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_factor), _point(item, 0, height * scale_factor) - origin - center))
	var mi := MultiMeshInstance3D.new()
	mi.name = label
	mi.position = center
	mi.multimesh = multi
	mi.material_override = override if override != null else material
	mi.visibility_range_begin = begin
	mi.visibility_range_end = distance_limit
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.owner = root

func _bake(key: String, data: Dictionary) -> void:
	roof_ducts = []
	kit_placements = {}
	surfaces = {}
	solid = PackedVector3Array()
	var root := Node3D.new()
	root.name = "Chunk_" + key.replace("-", "N")
	root.set_meta("tile",key)
	origin = _center(key)
	street_center = not data.get("street_props", []).is_empty()
	root.position = origin
	_flat(data.get("land", []), 0.0, "collision_only", Color.WHITE, true)
	_flat(data.get("ground", []), 0.0, "ground", Color("#77796c"))
	_flat(data.get("water", []), -0.62, "water", Color.WHITE)
	_flat(data.get("water", []), -5.4, "seabed", Color("#26352e"), true)
	_flat(data.get("park", []), 0.017, "lawn", Color("#58735a"))
	_flat(data.get("bare_ground", []), .022, "Soil", Color.WHITE)
	for row in data.get("road", []):
		# Map data retains the bridge for cartography. V9 owns its surface and collision.
		if key in WAIBAIDU_TILES and (is_equal_approx(float(row[1]), WAIBAIDU_LEGACY_ELEVATION+.044) or is_equal_approx(float(row[1]), WAIBAIDU_LEGACY_ELEVATION+.022)):
			continue
		var rank := int(row[0])
		var key_name := "footways" if rank in [0, 4] else "roads"
		if Rect2(Vector2(origin.x,origin.z)-Vector2(128,128), Vector2(256,256)).intersects(SLICE):
			key_name = "SlicePaved" if key_name == "footways" else "SliceDrive"
		_flat(row[2], row[1], key_name, Color("#a8a49d") if rank in [0, 4] else ROAD_COLORS[rank].lightened(0.36),row[1]>1.0)
	if baking_reality:
		_flat(data.get("promenade",[]),.024,"BundPromenade",Color("#aaa193"))
		var benches := []
		var fixtures := []
		var shrubs := []
		for row: Array in data.get("bund_rail",[]):
			var a := _point(row,0,.04)
			var b := _point(row,2,.04)
			var mid := (a+b)*.5
			var yaw := atan2(b.x-a.x,b.z-a.z)
			var length := a.distance_to(b)
			_box_surface("BundRailing",a+Vector3.UP*.54,Vector3(.09,1.08,.09),yaw,Color.WHITE)
			_box_surface("BundRailing",mid+Vector3.UP*1.04,Vector3(.10,.08,length),yaw,Color.WHITE)
			_box_surface("BundRailing",mid+Vector3.UP*.48,Vector3(.06,.065,length),yaw,Color.WHITE)
			for bar in range(1,maxi(2,roundi(length/.20))):
				var at := a.lerp(b,float(bar)/maxi(2,roundi(length/.20)))
				_box_surface("BundRailing",at+Vector3.UP*.58,Vector3(.027,.91,.027),yaw,Color.WHITE)
			var side := (b-a).cross(Vector3.UP).normalized()
			_quad("collision_only",a,b,b+Vector3.UP*1.08,a+Vector3.UP*1.08,Color.WHITE,side,true)
			if row.size() >= 6 and length>1.8 and (roundi(mid.x/4.0)+roundi(mid.z/4.0))%13==0:
				var inward := Vector3(row[4],0,row[5]).normalized()
				var place := mid+inward*3.3
				if _too_close(benches,Vector2(place.x,place.z),13.0):
					continue
				var view := -inward
				var seat_yaw := atan2(view.x,view.z)
				benches.append([place.x,place.z,seat_yaw])
				_box_surface("collision_only",place+Vector3.UP*.31,Vector3(1.7,.55,.55),seat_yaw,Color.WHITE,true)
			if row.size() >= 6 and length > 1.8 and (roundi(mid.z/4.0)%9)==0:
				var inland := Vector3(row[4],0,row[5]).normalized()
				var at := mid+inland*1.6
				if not _too_close(fixtures,Vector2(at.x,at.z),14.0):
					fixtures.append([at.x,at.z,yaw])
				var planting := mid+inland*5.5
				if not _too_close(shrubs,Vector2(planting.x,planting.z),14.0):
					shrubs.append([planting.x,planting.z,yaw])
		_prop_batch(root,"BundScanBenches","bund_bench",benches,1.0,240.0)
		_prop_batch(root,"RealityStreetLamps","street_lamp_01",fixtures,1.0,270.0)
		_prop_batch(root,"RealityPlantContainers","planter_box_02",shrubs,1.0,175.0)
		_prop_batch(root,"RealityShrubs","shrub_02",shrubs,1.0,135.0)
	else:
		_flat(data.get("promenade",[]),0.0,"ground",Color("#77796c"))
	for row in data.get("marks", []):
		if key in WAIBAIDU_TILES and is_equal_approx(float(row[4]), WAIBAIDU_LEGACY_ELEVATION+.072):
			continue
		var a := _point(row, 0, row[4])
		var b := _point(row, 2, row[4])
		var side := (b - a).cross(Vector3.UP).normalized() * 0.075
		_quad("paint", a - side, b - side, b + side, a + side, Color("#ddd9bf"), Vector3.UP)
	var seats: Array = []
	var planters: Array = []
	for row in data.get("street_props", []):
		if SLICE.has_point(Vector2(row[0],row[1])) and int(row[3]) in [1,4]:
			if int(row[3]) == 1:
				seats.append(row)
			else:
				planters.append(row)
				var center := Vector3(row[0],.076,row[1])
				_box_surface("Soil",center,Vector3(.48,.075,1.04),float(row[2]),Color.WHITE)
		elif int(row[3]) == 7:
			_place_kit("drainage",Transform3D(Basis(Vector3.UP,float(row[2])),Vector3(row[0],.069,row[1])))
		else:
			_fixture(row)
	_prop_batch(root, "BenchAsset", "bench", seats, 1.0, 95.0)
	_prop_batch(root, "PlanterAsset", "planter", planters, .90, 95.0)
	for row in data.get("crossings", []):
		var p := _point(row, 0, .074)
		var direction := Basis(Vector3.UP, row[2])
		var width: float = row[3]
		for ix in range(-floori(width), floori(width)+1):
			if ix % 2 == 0:
				_box_surface("paint", p + direction.x * ix * .49, Vector3(.38,.009,2.9), row[2], Color("#d5d3c6"))
	for row in data.get("lamps", []):
		var p := _point(row, 0, 5.5)
		var forward := Vector3(sin(row[2]), 0, cos(row[2]))
		var side := forward.cross(Vector3.UP)
		if street_center:
			_pool(Vector3(p.x,.084,p.z) + side*3.15, row[2])
		_quad("lamp_glow", p - side * 0.25, p - side * 0.25 + forward * 0.54,
			p + side * 0.25 + forward * 0.54, p + side * 0.25, Color("#ffe2a3"), Vector3.UP)
	for row in data.get("supports", []):
		if key in WAIBAIDU_TILES and is_equal_approx(float(row[2]), WAIBAIDU_LEGACY_ELEVATION):
			continue
		var p := _point(row, 0, 0.0)
		var h: float = row[2]
		var ring := [[p.x - 0.81, p.z - 0.72], [p.x - 0.81, p.z + 0.72], [p.x + 0.81, p.z + 0.72], [p.x + 0.81, p.z - 0.72]]
		for j in 4:
			var a := _point(ring[j], 0, 0.0)
			var b := _point(ring[(j + 1) % 4], 0, 0.0)
			_quad("details", a, a + Vector3.UP * h, b + Vector3.UP * h, b, Color("#686a66"), (b - a).cross(Vector3.UP).normalized(), true)
	var distant := {}
	for building in data.get("skyline", []):
		distant[building[0]] = true
	var related := []
	for building in data.get("buildings", []):
		if building[0] in HUANGPU_MEMORIAL_WAYS:
			continue
		if HAND_MODELLED_BUILDINGS.has(building[0]):
			_replacement_collision(building, HAND_MODELLED_BUILDINGS[building[0]])
			continue
		if _uses_authored_building(building[0]):
			var spec: Dictionary = reality.buildings[building[0]]
			var roof := float(spec.height)
			if spec.key == "bund18":
				# Survey-uncertain main roof follows the authored elevation; the set-back roof uses its mesh.
				roof = 20.92
			elif spec.key == "bank23":
				# Use the roof slope in its own collision mesh. Keep OSM for the walls.
				roof -= 4.7
			elif spec.key == "news17":
				roof -= 5.6
			elif spec.key == "bank24":
				roof -= 1.0
			_replacement_collision(building, roof)
		else:
			var mesh := "near_buildings" if distant.has(building[0]) else "buildings"
			_building(building, mesh, true)
			related.append(_asset_record(building,mesh))
	root.set_meta("building_records",related)
	for spec: Dictionary in reality_architecture.get(key,[]):
		_place_reality_building(root, spec, "near", origin, 0.0, 205.0)
		_place_reality_building(root, spec, "far", origin, 205.0, 425.0)
	_attach(root, "ground", 2)
	_attach(root, "roads", slice_materials.reality_asphalt if baking_reality else 1)
	_attach(root, "footways", slice_materials.reality_pavers if baking_reality else 5)
	_attach(root, "SliceDrive", slice_materials.reality_asphalt if baking_reality else slice_materials[1])
	_attach(root, "SlicePaved", slice_materials.reality_pavers if baking_reality else slice_materials[5])
	_attach(root, "BundPromenade", slice_materials.promenade)
	_attach(root, "BundRailing", slice_materials.rail, 0.0, 480.0)
	_attach(root, "FacadeFrame", slice_materials["frame"])
	_attach(root, "FacadeGlass", slice_materials["glass"])
	_attach(root, "FacadeStone", slice_materials["stone"])
	_attach(root, "lawn", 6)
	_attach(root, "paint", 7, 0.0, 285.0)
	_attach(root, "water", 4)
	_attach(root, "seabed", 2)
	_attach(root, "buildings", 0, 0.0, 410.0)
	_attach(root, "RoofMembrane", slice_materials.roof, 0.0, 410.0)
	_attach(root, "RoofTile", slice_materials.roof_tile, 0.0, 410.0)
	_attach(root, "RoofTrim", slice_materials.stone, 0.0, 320.0)
	_attach(root, "RoofMetal", slice_materials.roof_metal, 0.0, 270.0)
	_attach_roof_ducts(root)
	_attach_kits(root)
	_attach(root,"Soil",slice_materials.soil)
	_attach(root, "near_buildings", 0, 0.0, 407.0)
	_attach(root, "details", 2, 0.0, 300.0)
	_attach(root, "lamp_glow", 3, 0.0, 430.0)
	_attach(root, "StreetDetail", 2, 0.0, 210.0)
	_attach(root, "Spill", 8, 0.0, 180.0)
	_attach(root, "Contact", 9, 0.0, 128.0)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.115
	trunk.bottom_radius = 0.22
	trunk.rings = 0
	trunk.radial_segments = 6
	trunk.height = 3.9
	var trees: Array = data.get("trees", [])
	var photo_trees: Array = []
	var base_trees: Array = []
	for row: Array in trees:
		if baking_reality:
			photo_trees.append(row)
		elif SLICE.has_point(Vector2(row[0],row[1])):
			if not _too_close(photo_trees, Vector2(row[0],row[1]), 12.5):
				photo_trees.append(row)
		else:
			base_trees.append(row)
	if baking_reality:
		var vegetation_cells := {}
		for row in photo_trees:
			var cell := Vector2i(floori(row[0]/80.0),floori(row[1]/80.0))
			vegetation_cells[cell] = vegetation_cells.get(cell,[]) + [row]
		var identifier := 0
		for items: Array in vegetation_cells.values():
			props["tree"] = natural_tree
			_prop_batch(root,"TreeRealityNear"+str(identifier),"tree",items,1.38,87.0)
			props["tree"] = natural_tree_far
			_prop_batch(root,"TreeRealityFar"+str(identifier),"tree",items,1.38,223.0,87.0)
			identifier += 1
	else:
		_prop_batch(root, "TreePhotographic", "tree", photo_trees, 1.18, 112.0)
	_batch(root, "TreeTrunks", base_trees, trunk, Color("#625b4d"), 1.95, 430.0)
	_batch(root, "TreeFoliage", base_trees, foliage, Color.WHITE, 4.85, 155.0, 0.0, leaf_material)
	_batch(root, "TreeSliceTrunksLOD", photo_trees, trunk, Color("#625b4d"), 1.95, 430.0, 220.0 if baking_reality else 110.0)
	var canopy := SphereMesh.new()
	canopy.radial_segments = 7
	canopy.rings = 4
	canopy.radius = 1.67
	canopy.height = 2.9
	_batch(root, "TreeCrowns", base_trees, canopy, Color("#445539"), 4.8, 480.0, 150.0)
	_batch(root, "TreeSliceCrownsLOD", photo_trees, canopy, Color("#445539"), 4.8, 480.0, 220.0 if baking_reality else 110.0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.050
	pole.bottom_radius = 0.11
	pole.radial_segments = 6
	pole.rings = 0
	pole.height = 5.5
	var lamps: Array = data.get("lamps", [])
	var photo_lamps: Array = []
	var base_lamps: Array = []
	for row: Array in lamps:
		if SLICE.has_point(Vector2(row[0],row[1])):
			photo_lamps.append(row)
		else:
			base_lamps.append(row)
	_prop_batch(root, "LampAssets", "lamp", photo_lamps, 1.0, 160.0)
	_batch(root, "LampPoles", base_lamps, pole, Color("#3b4349"), 2.75, 380.0)
	_batch(root, "LampPolesLOD", photo_lamps, pole, Color("#3b4349"), 2.75, 380.0, 157.0)
	if not solid.is_empty():
		var body := StaticBody3D.new()
		body.name = "Geometry"
		var collider := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(solid)
		collider.shape = shape
		root.add_child(body)
		body.owner = root
		body.add_child(collider)
		collider.owner = root
	_save(root, ("res://maps/reality/%s.scn" if baking_reality else "res://maps/chunks/%s.scn") % key)

func _replacement_collision(record: Array, height: float) -> void:
	_flat(record[4],height,"collision_only",Color.WHITE,true)
	for ring in record[3]:
		for i in ring.size():
			var a := _point(ring[i],0,0)
			var b := _point(ring[(i+1)%ring.size()],0,0)
			_quad("collision_only",a,a+Vector3.UP*height,b+Vector3.UP*height,b,Color.WHITE,
				(b-a).cross(Vector3.UP).normalized(),true)

func _place_reality_building(root: Node3D, spec: Dictionary, detail: String,
		anchor: Vector3, start: float, end: float) -> void:
	var pack: PackedScene = load("res://assets/models/reality/%s_%s.glb" % [spec.key,detail])
	var model := pack.instantiate() as Node3D
	model.scene_file_path = ""
	model.name = "%s_%s" % [spec.key,detail]
	model.set_meta("asset_id",spec.key)
	model.set_meta("source_mesh",pack.resource_path)
	model.set_meta("detail",detail)
	model.set_meta("tile",spec.tile)
	model.position = Vector3(spec.center[0],0.0,spec.center[1])-anchor
	root.add_child(model)
	model.owner = root
	for item: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var source := String(item.mesh.surface_get_material(0).resource_name)
		var material: ShaderMaterial
		if source in ["AuroraMedia","CitiMedia"]:
			material = ShaderMaterial.new()
			material.shader = preload("res://shaders/aurora_media.gdshader")
			if source == "CitiMedia":
				material.set_shader_parameter("panel",Vector4(float(spec.center[1])-25.0,25.0,50.0,139.6))
				material.set_shader_parameter("cool",Color("#225178"))
				material.set_shader_parameter("warm",Color("#c55b67"))
		elif source in ["Glazing","GlassDark","GoldGlazing"]:
			material = PBR.make("metal",2,Color.WHITE,.20,0.0,1.75)
			PBR.glazing(material,spec.key,source == "GlassDark")
			if spec.key == "aurora" and source == "GoldGlazing":
				material.set_shader_parameter("finish",Color("#d2b66f"))
				material.set_shader_parameter("rough",.19)
			elif spec.key in ["bank23","bund18"]:
				material.set_shader_parameter("finish",Color("#4f5b50") if spec.key=="bank23" else Color("#514841"))
				material.set_shader_parameter("rough",.30)
				if spec.key == "bund18":
					material.set_shader_parameter("modeled_glazing",true)
					material.set_shader_parameter("finish",Color("#41494d"))
		elif source in ["Steel","Silver"]:
			var family := "brushed_meta" if spec.key in ["citigroup","taiping"] else "metal"
			if spec.key == "bund18":
				material = PBR.make(family,1,Color("#333738"),.65,.26,1.2)
			else:
				material = PBR.make(family,1,Color("#98a3ab") if source == "Silver" else Color("#5d6a74"),.49,.54,1.2)
		elif source in ["NightRose","NightWarm"]:
			material = PBR.make("metal",4,Color("#bc554f") if source == "NightRose" else Color("#bd946b"),.43,0.0,1.2)
		elif spec.key == "bund18":
			var surface := {
				"Limestone":["ashlar","#99958b",.81,0.0,.68],
				"Plinth":["coursed_stone","#716e67",.86,0.0,.44],
				"AshlarEdge":["granite_news","#a5a095",.76,0.0,.75],
				"DressedGranite":["granite_news","#8f8a80",.85,0.0,.78],
				"Bund18Relief":["ashlar","#aaa08f",.72,0.0,.92],
				"BronzeGate":["metal","#2e3434",.59,.38,.10],
				"Roof":["historic_roof","#77756e",.86,0.0,.07],
			} as Dictionary
			var entry: Array = surface.get(source,["ashlar","#a69f90",.79,0.0,.68])
			material = PBR.make(entry[0],int(source == "BronzeGate"),Color(entry[1]),entry[2],entry[3],1.85)
			material.set_shader_parameter("bund_wash",entry[4])
		elif spec.key == "bank23":
			var historic := {
				"Limestone":["ashlar","#b6ab98"],
				"Plinth":["coursed_stone","#8b8372"],"AshlarEdge":["bund_granite","#c8b9a1"],
				"BlueTile":["roof","#546668"],"Roof":["roof","#a2988a"]
			} as Dictionary
			var entry: Array = historic.get(source,["ashlar","#b6aa97"])
			material = PBR.make(entry[0],0,Color(entry[1]),.79,0.0,2.0)
			material.set_shader_parameter("bund_wash",.68 if source not in ["Roof","BlueTile"] else .13)
		elif spec.key == "palace":
			var surface := {"Limestone":["bund_granite","#b7ab99"],"Brick":["brick","#b98d79"],
				"Plinth":["bund_granite","#827f76"],"Roof":["roof","#a49c8b"],"Copper":["metal","#587366"]} as Dictionary
			var profile: Array = surface.get(source,["concrete","#a8a396"])
			material = PBR.make(profile[0],1 if source=="Copper" else 0,Color(profile[1]),.76,.37 if source=="Copper" else 0.,2.25)
			material.set_shader_parameter("bund_wash",.75 if source!="Copper" else .24)
		elif spec.key in ["asia_bund1","shanghai_club_bund2"]:
			var surface := {
				"Limestone":["ashlar","#c0b09c"], "AshlarEdge":["bund_granite","#c9baa6"],
				"RusticatedStone":["granite_news","#ac937b"], "HistoricRoof":["historic_roof","#807e77"]
			} as Dictionary
			var finish: Array = surface.get(source, ["ashlar","#b9ac9a"])
			var tint := Color(finish[1])
			if spec.key == "shanghai_club_bund2" and source == "Limestone":
				tint = Color("#c9c0ae")
			material = PBR.make(finish[0],0,tint,.78,0.0,1.72)
			material.set_shader_parameter("bund_wash",.28 if source == "HistoricRoof" else .68)
		elif spec.key in ["news17","bank24"]:
			var stone := "granite_news" if spec.key=="news17" else "granite_bank"
			var family := "historic_roof" if source in ["BlueTile","Roof"] else ("plaster_news" if source=="BalconyPlaster" else stone)
			var tint := Color("#716e65") if source=="Roof" else (Color("#727a75") if source=="BlueTile" else Color("#b5a38b"))
			material = PBR.make(family,0,tint,.78,0.,1.8)
			material.set_shader_parameter("bund_wash",.65 if source not in ["BlueTile","Roof"] else .20)
		elif spec.key in ["citigroup","taiping"]:
			material = PBR.make("slab_citi" if source=="Plinth" else "concrete",0,Color("#9d9a8b"),.76,0.,2.6)
		else:
			material = PBR.make("ashlar" if source == "Limestone" else "concrete",0,Color("#a8a396"),.76,0.0,3.0)
		item.material_override = material
		if detail == "near" and ((spec.key in ["bank23","news17","bank24"] and source == "BlueTile") or (spec.key == "bund18" and source == "Roof")):
			var shape := item.mesh.create_trimesh_shape()
			shape.backface_collision = true
			var roof_body := StaticBody3D.new()
			roof_body.name = "RoofCollision"
			roof_body.collision_layer = 1 | 16
			roof_body.collision_mask = 0
			item.add_child(roof_body)
			roof_body.owner = root
			var collider := CollisionShape3D.new()
			collider.shape = shape
			roof_body.add_child(collider)
			collider.owner = root
		item.visibility_range_begin = start
		item.visibility_range_end = end
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detail == "near" and source not in ["AuroraMedia","CitiMedia"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cursor: Node = item
		while cursor != model:
			cursor.owner = root
			cursor = cursor.get_parent()
	if spec.key == "aurora":
		var signboard := Label3D.new()
		signboard.text = "AURORA"
		signboard.font_size = 85
		signboard.pixel_size = .049
		signboard.modulate = Color("#792b20")
		signboard.outline_size = 0
		signboard.position = Vector3(-24.9,182.5,0.0)
		signboard.rotation.y = -PI/2
		signboard.visibility_range_begin = start
		signboard.visibility_range_end = end
		model.add_child(signboard)
		signboard.owner = root

func _read_reality_tree(label: String) -> Dictionary:
	var pack := load("res://assets/models/vegetation/%s.glb" % label) as PackedScene
	var asset := pack.instantiate() as Node3D
	var views := asset.find_children("*","MeshInstance3D",true,false)
	var tree := (asset if asset is MeshInstance3D else views[0]) as MeshInstance3D
	var mesh := tree.mesh.duplicate() as Mesh
	for index in mesh.get_surface_count():
		var original := mesh.surface_get_material(index) as BaseMaterial3D
		var name := original.resource_name.to_lower()
		if name.contains("leav"):
			var canopy := ShaderMaterial.new()
			canopy.shader = preload("res://shaders/reality_canopy.gdshader")
			canopy.set_shader_parameter("canopy_color",original.albedo_texture)
			canopy.set_shader_parameter("canopy_normal",original.normal_texture)
			canopy.set_shader_parameter("canopy_arm",original.roughness_texture)
			mesh.surface_set_material(index,canopy)
		elif name.contains("trunk"):
			var material := original.duplicate() as BaseMaterial3D
			material.albedo_texture = load("res://assets/textures/reality/bark_albedo.jpg")
			material.normal_texture = load("res://assets/textures/reality/bark_normal.jpg")
			material.normal_enabled = true
			material.roughness_texture = load("res://assets/textures/reality/bark_arm.jpg")
			material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			material.ao_texture = material.roughness_texture
			material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			material.ao_enabled = true
			mesh.surface_set_material(index,material)
	asset.free()
	return {"mesh":mesh,"transform":Transform3D.IDENTITY}

func _save(root: Node3D, path: String) -> void:
	var packed := PackedScene.new()
	var error := packed.pack(root)
	if error == OK:
		error = ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not bake %s (%s)" % [path, error])
	root.free()
