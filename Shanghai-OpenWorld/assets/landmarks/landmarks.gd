extends Node3D

const A = preload("res://scripts/art.gd")
const PBR = preload("res://systems/pbr_materials.gd")
const BridgeRoad = preload("res://assets/landmarks/waibaidu_road.gd")
const MODEL_KEYS := ["pearl", "shanghai", "jinmao", "swfc", "convention", "peace", "customs", "bridge", "hsbc"]
const PALETTE := {
	"TowerSkinFrit": ["#8c9da2", 2, 0.08, .32], "TowerJoint": ["#81929b", 1, .42, .43],
	"TowerInner": ["#4e6674", 2, 0.10, .31], "TowerLouvre": ["#465967", 1, .36, .52],
	"TowerSteel": ["#a6acaa", 1, .55, .41], "TowerRoof": ["#5f6b6c", 6, 0.0, .78],
	"TowerGold": ["#ba873b", 1, .42, .39], "TowerPodiumGlass": ["#4f6f77", 2, .09, .24],
	"TowerGarden": ["#68754c", 0, 0.0, .88],
	"PearlGlass": ["#8e657a", 2, 0.0, .31],
	"Roof": ["#99978e", 6, 0.0, .76], "Brick": ["#995e4b", 0, 0.0, .82],
	"Limestone": ["#b7afa1", 0, 0.0, 0.78], "Plinth": ["#84827a", 0, 0.0, 0.78],
	"Steel": ["#657476", 1, 0.60, 0.48], "Silver": ["#9aa9ac", 1, 0.62, 0.42],
	"PortalAluminum": ["#b3c0c4", 1, 0.25, .48],
	"SWFCPodiumStone": ["#777d7e", 0, 0.0, .75], "SWFCPodiumRoof": ["#575c5c", 6, 0.0, .78],
	"SWFCPodiumGlass": ["#5c6e73", 2, 0.0, .26], "SWFCPodiumMetal": ["#a4acac", 1, .60, .41],
	"TowerSkin": ["#788e9c", 2, 0.0, .24], "TowerBelt": ["#8a9ca0", 1, .42, .51],
	"JinMaoTrim": ["#a7a9a1", 1, .42, .52],
	"JinMaoGranite": ["#8b8b7f", 0, 0.0, .68], "JinMaoShadow": ["#202725", 0, 0.0, .72],
	"JinMaoBronze": ["#8c6b44", 1, .53, .40], "JinMaoCanopy": ["#747e7a", 1, .25, .37],
	"JinMaoPaving": ["#a2a097", 0, 0.0, .78], "JinMaoGroundGlazing": ["#50646b", 2, 0.0, .34],
	"Glazing": ["#657d8d", 2, 0.50, 0.22], "GlassDark": ["#364853", 2, 0.38, 0.31],
	"Rose": ["#9d4160", 1, 0.35, 0.41], "Copper": ["#47655e", 1, 0.43, 0.58],
	"NightWarm": ["#f0af68", 3, 0.05, 0.44], "NightRose": ["#ed3868", 4, 0.12, 0.41],
	"NightCool": ["#70bbdf", 5, 0.12, 0.42], "Clock": ["#e5d4a1", 0, 0.0, 0.57],
}
# Separate the warm neutral metal of Jin Mao from the blue-gray SWFC glazing.
# These are photo-calibrated game values, not measured surface reflectance.
const TOWER_FINISH := {
	"jinmao": {
		"Glazing": ["#778488", 2, 0.0, .25],
		"GlassDark": ["#526063", 2, 0.0, .32],
		"Silver": ["#a6a6a1", 1, .62, .37],
		"Steel": ["#6f7475", 1, .60, .43],
		"JinMaoTrim": ["#afada6", 1, .62, .39],
		"JinMaoGranite": ["#99938a", 0, 0.0, .72],
		"JinMaoCanopy": ["#83817b", 1, .46, .39],
		"JinMaoGroundGlazing": ["#596367", 2, 0.0, .30],
		"PortalAluminum": ["#afa9a0", 1, .56, .40],
	},
	"swfc": {
		"Glazing": ["#557c98", 2, 0.0, .20],
		"GlassDark": ["#3d5a70", 2, 0.0, .27],
		"PortalAluminum": ["#9aa8b4", 1, .62, .43],
		"Silver": ["#8c9ba5", 1, .60, .43],
		"SWFCPodiumGlass": ["#596d78", 2, 0.0, .28],
		"SWFCPodiumMetal": ["#8e969b", 1, .58, .43],
	},
}
var models: Array[Dictionary] = []
var materials: Dictionary = {}
var lod_clock := 0.0

func build(specs: Array, bridge_ends: Array, transport: Dictionary = {}) -> void:
	for entry in specs:
		var key: String = entry[0]
		if key not in MODEL_KEYS and key != "wharf":
			continue
		var root := Node3D.new()
		root.name = key
		root.position = Vector3(entry[3][0], 0, entry[3][1])
		add_child(root)
		if key == "wharf":
			_wharf(root)
			continue
		var asset_key := "waibaidu_v9" if key == "bridge" and not transport.is_empty() else key
		var near := _mesh(root, asset_key, "near")
		var far := _mesh(root, asset_key, "far")
		far.hide()
		var revised_swfc := key == "swfc" and not _legacy_asset(key)
		var revised_shanghai := key == "shanghai" and not _legacy_asset(key)
		var mid: Node3D
		if revised_swfc or revised_shanghai:
			mid = _mesh(root, asset_key, "mid")
			mid.hide()
		if key in ["swfc", "peace", "customs", "hsbc"]:
			root.rotation.y = {"swfc":deg_to_rad(49.97885) if revised_swfc else 0.12,
				"peace":-0.27925,"customs":-0.33161,"hsbc":1.29}[key]
		if key == "bridge":
			var begin := Vector3(bridge_ends[0][0], 3.72, bridge_ends[0][1])
			var end := Vector3(bridge_ends[1][0], 3.72, bridge_ends[1][1])
			root.position = begin.lerp(end, .5)
			root.rotation.y = atan2(end.x-begin.x, end.z-begin.z)
			for part in [near, far]:
				part.scale.z = begin.distance_to(end) / 106.7
			_bridge_approaches(root, begin.distance_to(end) * 0.5, transport.bridge_ways)
		else:
			if revised_shanghai:
				_tower_public_wall(far, root)
			elif not revised_swfc:
				_place_collision(root, key)
			_flight_shell(far, root, key, revised_swfc)
		models.append({"root": root, "near": near, "mid": mid, "far": far, "key": key})

func set_reality_materials(enabled: bool) -> void:
	for entry in models:
		var key: String = entry.key
		if key not in ["peace","hsbc"]:
			continue
		for mode in ["near","far"]:
			for item: MeshInstance3D in entry[mode].find_children("*","MeshInstance3D",true,false):
				if item.mesh.surface_get_material(0).resource_name != "Limestone":
					continue
				if enabled:
					if not materials.has("ashlar/"+key):
						materials["ashlar/"+key] = PBR.make("ashlar",0,Color("#b7afa1"),.78,0.0,3.25)
					item.material_override = materials["ashlar/"+key]
					item.material_override.set_shader_parameter("bund_wash",1.0)
				else:
					item.material_override = _material("Limestone",key)

func _legacy_asset(key: String) -> bool:
	return OS.is_debug_build() and key not in ["hsbc","waibaidu_v9"] and "--v08-legacy-models" in OS.get_cmdline_user_args()

func _mesh(root: Node3D, key: String, detail: String) -> Node3D:
	var folder := "res://assets/models/landmarks"
	if _legacy_asset(key):
		folder = "res://assets/landmarks/models"
	var scene: PackedScene = load("%s/%s_%s.glb" % [folder,key,detail])
	var asset := scene.instantiate() as Node3D
	root.add_child(asset)
	for item in asset.find_children("*", "MeshInstance3D", true, false):
		var mat_name: String = item.mesh.surface_get_material(0).resource_name
		item.material_override = _material(mat_name, key)
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detail == "near" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return asset

func _material(mat_name: String, key := "") -> Material:
	var id := key+"/"+mat_name
	if materials.has(id):
		return materials[id]
	if mat_name == "TowerEntryGlass":
		var lobby_glass := StandardMaterial3D.new()
		lobby_glass.albedo_color = Color(.47,.63,.70,.47)
		lobby_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lobby_glass.cull_mode = BaseMaterial3D.CULL_BACK
		lobby_glass.roughness = .20
		lobby_glass.metallic = .10
		materials[id] = lobby_glass
		return lobby_glass
	var finish: Dictionary = TOWER_FINISH.get(key, {})
	var spec: Array = finish.get(mat_name, PALETTE.get(mat_name, PALETTE.Limestone))
	var family := "concrete"
	var meters := 2.1
	if mat_name == "Limestone" and key in ["peace","customs","hsbc"]:
		family = "granite" if key == "customs" else "sandstone"
		meters = 3.0 if key == "peace" else 2.25
	elif mat_name in ["Plinth","JinMaoGranite","JinMaoPaving","SWFCPodiumStone"]:
		family = "granite"
	elif mat_name == "TowerGarden":
		family = "grass"
	elif mat_name == "Brick":
		family = "brick"
	elif mat_name == "Clock":
		family = "marble"
		meters = 1.1
	elif mat_name == "Roof":
		family = "roof" if key in ["peace","customs","hsbc"] else "concrete"
	elif int(spec[1]) in [1,2]:
		family = "metal"
		meters = 1.5
	if key == "waibaidu_v9" and mat_name in ["Steel","Silver"]:
		family = "bridge_steel"
	var mat := PBR.make(family,int(spec[1]),Color(spec[0]),float(spec[3]),float(spec[2]),meters)
	if int(spec[1]) == 2:
		PBR.glazing(mat,"pearl" if mat_name == "PearlGlass" else key,mat_name in ["GlassDark","JinMaoGroundGlazing"])
		if finish.has(mat_name) or mat_name in ["TowerPodiumGlass","TowerSkinFrit","TowerInner"]:
			mat.set_shader_parameter("finish", Color(spec[0]))
			mat.set_shader_parameter("rough", float(spec[3]))
			if mat_name.ends_with("PodiumGlass"):
				mat.set_shader_parameter("story_height", 5.0)
	if key in ["peace","customs","hsbc"] and int(spec[1]) in [0,1,6]:
		mat.set_shader_parameter("bund_wash",.87 if key=="peace" else 1.05)
		mat.set_shader_parameter("clock_face",mat_name=="Clock")
	materials[id] = mat
	return mat

func _tower_public_wall(source: Node3D, root: Node3D) -> void:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh.surface_get_material(0).resource_name != "TowerSkin":
			continue
		var transform := root.global_transform.affine_inverse()*mesh.global_transform
		var vertices := mesh.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var a := transform*vertices[i]
			var b := transform*vertices[i+1]
			var c := transform*vertices[i+2]
			if maxf(a.y,maxf(b.y,c.y)) <= 24.0:
				faces.append_array([a,b,c])
	_mesh_collision(root,"PublicCurtainWall",1,faces)

func _flight_shell(source: Node3D, root: Node3D, key: String, revised_swfc: bool) -> void:
	# Lower landmark collisions already serve street and vehicle gameplay.
	# The imported far mesh provides continuous swept collision above the podium.
	var lower := float({"pearl":8.0,"shanghai":10.0,"jinmao":28.0,"swfc":36.0,
		"convention":19.9,"peace":30.9,"customs":25.9,"hsbc":25.9}.get(key,6.0))
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if revised_swfc and mesh.mesh.surface_get_material(0).resource_name.begins_with("SWFCPodium"):
			# Podium wall collision remains the public map polygon.
			continue
		var transform := root.global_transform.affine_inverse()*mesh.global_transform
		var vertices := mesh.mesh.get_faces()
		var low_canopy := key == "jinmao" and mesh.mesh.surface_get_material(0).resource_name == "JinMaoCanopy"
		for i in range(0,vertices.size(),3):
			var a := transform*vertices[i]
			var b := transform*vertices[i+1]
			var c := transform*vertices[i+2]
			if revised_swfc or low_canopy or maxf(a.y,maxf(b.y,c.y)) >= lower:
				faces.append_array([a,b,c])
	_mesh_collision(root,"FlightShell",16,faces)

func _mesh_collision(root: Node3D, label: String, layer: int, faces: PackedVector3Array) -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_child(collider)
	root.add_child(body)

func update_lod(at: Vector3, quality: int, scale_factor: float, delta: float) -> void:
	lod_clock += delta
	if lod_clock < 0.3:
		return
	lod_clock = 0.0
	var cutoff: float = [100.0, 175.0, 245.0, 355.0, 560.0, 750.0][quality] * scale_factor
	for entry in models:
		var anchor: Vector3 = entry.root.position
		var near_height := float({"shanghai":632.0,"jinmao":421.0,"swfc":492.0,"pearl":468.0}.get(entry.key,90.0))
		var above := maxf(0.0, at.y-near_height)
		var distance_sq := Vector2(at.x,at.z).distance_squared_to(Vector2(anchor.x,anchor.z))+above*above
		var close := distance_sq < cutoff*cutoff
		var use_mid := false
		if is_instance_valid(entry.mid):
			var mid_cutoff := cutoff * 2.05
			use_mid = not close and distance_sq < mid_cutoff*mid_cutoff
			entry.mid.visible = use_mid
		entry.near.visible = close
		entry.far.visible = not close and not use_mid

func _place_collision(root: Node3D, key: String) -> void:
	match key:
		"pearl":
			A.collider(root, Vector3(0,2.7,0), Vector3(36,5.4,34))
			A.collider(root, Vector3(0,43,0), Vector3(14,83,14))
			for i in 3:
				var angle := i*TAU/3.0 + .2
				A.collider(root,Vector3(cos(angle)*37,2,sin(angle)*37),Vector3(10,7,10))
		"shanghai":
			A.collider(root,Vector3(0,5,0),Vector3(58,10,57))
		"jinmao":
			A.collider(root,Vector3(0,14,0),Vector3(52,28,52))
			# Keep the porch open between its supports. The northern three
			# canopies use their own imported visuals and a similar open layout.
			for at in [Vector2(-8.06,31.86), Vector2(9.29,31.86),
					Vector2(-8.06,46.78), Vector2(9.29,46.78)]:
				A.collider(root,Vector3(at.x,3.82,at.y),Vector3(.88,7.64,.88))
			A.collider(root,Vector3(.61,3.82,30.85),Vector3(10.6,7.64,.13))
		"swfc":
			A.collider(root,Vector3(0,18,0),Vector3(54,36,38))
		"convention":
			A.collider(root,Vector3(0,10,2),Vector3(96,20,57))
			for x in [-48.0,48.0]:
				A.collider(root,Vector3(x,12,-17),Vector3(32,24,32))
		"peace":
			A.collider(root,Vector3(0,15.5,0),Vector3(55,31,46))
		"customs":
			A.collider(root,Vector3(0,13,0),Vector3(36,26,28))
		"hsbc":
			A.collider(root,Vector3(0,13,0),Vector3(62,26,43))

func _bridge_approaches(root: Node3D, half_span: float, ways: Array) -> void:
	var asphalt := A.textured("asphalt", Color("#888b88"), .82, 13.0)
	var paving := A.textured("paving", Color("#9c9d96"), .71, 13.0)
	var paint := A.material(Color("#e9dfc3"), 0.0, .78)
	for offset in [-7.4,7.4]:
		_bridge_surface(root, Vector3(offset,.15,-half_span), Vector3(offset,.15,half_span), 3.6, paving)
		A.collider(root,Vector3(signf(offset)*9.2,.63,0), Vector3(.13,1.08,2.0*half_span))
	for offset in [-5.53, 5.53]:
		A.collider(root,Vector3(offset,.39,0),Vector3(.16,.73,2.0*half_span))
	for z in range(-floori(half_span)+3, floori(half_span)-2, 5):
		for offset in [-1.86, 1.86]:
			A.box(root,Vector3(offset,.015,z),Vector3(.12,.025,2.7),paint)
	var connectors: Array[Vector3] = []
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var edge := Vector3(0,0,side*half_span)
		var way: Dictionary = ways[index+1]
		var ground: Array = way.local_xz[1] if way.node_ids[0] == ways[0].node_ids[index] else way.local_xz[0]
		var road := root.to_local(Vector3(ground[0],.035,ground[1]))
		connectors.append(road)
		for offset in [-7.4,7.4]:
			var delta := Vector3(offset,.15,0)
			_bridge_surface(root, edge + delta, road + delta, 3.6, paving)
	var road_controls: Array[Vector3] = [connectors[0],Vector3(0,0,-half_span),
		Vector3(0,0,half_span),connectors[1]]
	BridgeRoad.build(root,road_controls,11.2,asphalt)

func _bridge_surface(root: Node3D, a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var axes := Basis.looking_at(a.direction_to(b), Vector3.UP)
	var middle := a.lerp(b,.5) - axes.y*.145
	var shape := Vector3(width, .29, a.distance_to(b)+.10)
	var ramp := A.collider(root,middle,shape)
	ramp.basis = axes
	A.box(ramp,Vector3.ZERO,shape,material)

func _wharf(root: Node3D) -> void:
	root.rotation.y = deg_to_rad(-29)
	A.box(root, Vector3(0,0.5,0), Vector3(15,1,49), _material("Limestone"))
	A.collider(root, Vector3(0,0.5,0), Vector3(15,1,49))
	A.box(root, Vector3(0,4.8,0), Vector3(12,.65,38), _material("Copper"))
	for z in [-15,-5,5,15]:
		for x in [-5,5]:
			A.cylinder(root,Vector3(x,2.5,z),5,.35,.3,_material("Steel"),9)
