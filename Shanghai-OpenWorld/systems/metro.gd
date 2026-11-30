extends Node3D

const A = preload("res://scripts/art.gd")
const Passenger = preload("res://assets/characters/protagonist.gd")
const FONT = preload("res://assets/textures/city-font.otf")
const TransferTile = preload("res://assets/models/metro/transfer.glb")
const PudongExitNear = preload("res://assets/models/metro/pudong14_exit2_near.glb")
const PudongExitFar = preload("res://assets/models/metro/pudong14_exit2_far.glb")
const TiantongExitNear = preload("res://assets/models/metro/tiantong_exit3_near.glb")
const TiantongExitFar = preload("res://assets/models/metro/tiantong_exit3_far.glb")
const TIANTONG_APPROACH_HEIGHT := .42
const TICKET_PRICE := 3
const STREET_STATIONS := ["lujiazui", "nanjing", "yuyuan", "pudong", "tiantong", "pudong14"]
const STREET_LINES := {"lujiazui":"2", "nanjing":"2", "yuyuan":"14", "pudong":"2", "tiantong":"10", "pudong14":"14"}
const LINE_COLOR := {"2": Color("#83b936"), "10": Color("#9465a9"), "14": Color("#ad8d51")}
const DEPTH := {"2":-26.0, "14":-33.0, "10":-38.0}
const TRACK_Z := -2.68
const DOOR_STEP := 5.0
const ESCALATOR_STEPS := 25
const ESCALATOR_SPEED := .52
const DWELL := 17.0
const STATION_COLLISION := 1 << 16
const TRAIN_COLLISION := 1 << 17
const PUBLIC_COLLISION := STATION_COLLISION | TRAIN_COLLISION
const MAX_SPEED := 24.0
const ACCELERATION := 1.5

var network: Dictionary
var game: Node3D
var underground: Node3D
var stations: Dictionary
var services: Dictionary
var home := ""
var current_station := ""
var current_line := ""
var paid := false
var onboard := ""
var outside_collision: int
var outside_camera: int
var outside_distance: float
var outside_environment: Environment
var underground_environment: Environment
var rail_sound: AudioStreamWAV
var stone_material: StandardMaterial3D
var polished_granite: StandardMaterial3D
var pudong14_floor: StandardMaterial3D
var pudong14_glass: StandardMaterial3D
var pudong14_mullions: StandardMaterial3D
var nearby_passengers: Array[Node3D] = []
var population_stop := ""
var passenger_time := 0.0
var public_access: Dictionary
var entry_route: Dictionary
var access_covered := false

func configure(owner_game: Node3D) -> void:
	game = owner_game
	stone_material = StandardMaterial3D.new()
	stone_material.albedo_texture = preload("res://assets/textures/v08/marble_albedo.jpg")
	stone_material.roughness = .47
	stone_material.roughness_texture = preload("res://assets/textures/v08/marble_arm.jpg")
	stone_material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	stone_material.normal_enabled = true
	stone_material.normal_texture = preload("res://assets/textures/v08/marble_normal.jpg")
	stone_material.normal_scale = .25
	stone_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	polished_granite = stone_material.duplicate()
	polished_granite.albedo_texture = preload("res://assets/runtime/textures/v7_granite_news_albedo.jpg")
	polished_granite.normal_texture = preload("res://assets/runtime/textures/v7_granite_news_normal.jpg")
	polished_granite.roughness_texture = preload("res://assets/runtime/textures/v7_granite_news_arm.jpg")
	polished_granite.roughness = .30
	polished_granite.normal_scale = .16
	pudong14_floor = polished_granite.duplicate()
	pudong14_floor.roughness = .21
	pudong14_floor.metallic = 0.0
	pudong14_floor.metallic_specular = .63
	pudong14_floor.clearcoat_enabled = true
	pudong14_floor.clearcoat = .25
	pudong14_floor.clearcoat_roughness = .18
	pudong14_glass = A.material(Color("#263338a6"),.02,.20)
	pudong14_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pudong14_mullions = A.material(Color("#2f3536"),.48,.32)
	network = game.world.transport
	underground_environment = Environment.new()
	underground_environment.background_mode = Environment.BG_COLOR
	underground_environment.background_color = Color("#1d2125")
	underground_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	underground_environment.ambient_light_color = Color("#f0eee9")
	underground_environment.ambient_light_energy = .67
	underground_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	for key: String in STREET_STATIONS:
		_build_access(key,key,STREET_LINES[key],network.stations[key].exit)
	_build_access("lujiazui14","lujiazui","14",network.extra_exits.lujiazui14)

func _approach_node(at: Vector3, axis: Vector3) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.transform = Transform3D(Basis(Vector3(axis.z,0,-axis.x),Vector3.UP,axis),at)
	return node

func _build_access(id: String, key: String, line: String, source: Dictionary) -> void:
	var surface_height := TIANTONG_APPROACH_HEIGHT if id == "tiantong" else .13
	var mouth := Vector3(source.local_xz[0],surface_height,source.local_xz[1])
	var stop: Array = network.stations[key].line_stops[line].local_xz
	var doorway := Vector3(stop[0],DEPTH[line]+4.0,stop[1]+30.1)
	# These alignments cross a separate paid-area transfer gallery. The
	# street approach passes beneath it and rises only on the final leg.
	var clearance := 9.5 if id in ["nanjing","lujiazui14"] else 0.0
	var hall_length := 22.0 if clearance > 0.0 else 12.0
	var turn := doorway + Vector3(0,-clearance,hall_length)
	var side := -1.0 if mouth.x < doorway.x else 1.0
	var landing := turn + Vector3(side*8,0,0)
	var horizontal := (landing-mouth)*Vector3(1,0,1)
	var axis := horizontal.normalized()
	var distance := horizontal.length()
	var drop := mouth.y-landing.y
	var ramp_length := distance if id=="lujiazui" else minf(distance,58.0)
	if distance-ramp_length < 5.0:
		ramp_length = distance
	var has_street_heading := source.has("heading_degrees")
	if has_street_heading:
		var heading := deg_to_rad(float(source.heading_degrees))
		axis = Vector3(sin(heading),0,-cos(heading))
		ramp_length = float(source.ramp_m)
	var ramp := _approach_node(mouth,axis)
	ramp.name = "PublicApproach_" + id
	var ramp_bottom := ramp.to_global(Vector3(0,-drop,ramp_length))
	var junction := ramp_bottom + axis*5.0 if has_street_heading else ramp_bottom
	var gallery := landing-junction
	var gallery_length := gallery.length()
	_corridor_segment(ramp,ramp_length,drop,true,0.0,3.2 if gallery_length<.2 else 0.0)
	if has_street_heading:
		var approach := _approach_node(ramp_bottom,axis)
		_corridor_segment(approach,5.15,0.0,false,0.0,3.1,3.66,2.7)
		_approach_landing(junction)
	if gallery_length > .2:
		_build_access_gallery(id,junction,gallery,has_street_heading)
	var connector := _approach_node(landing,Vector3(-side,0,0))
	_corridor_segment(connector,8.05,0.0,false,2.2,2.2,3.66,3.2 if clearance > 0.0 else 0.0)
	var hall := _approach_node(turn,Vector3.FORWARD)
	var hall_span := hall_length + (.75 if clearance == 0.0 else 0.0)
	_corridor_segment(hall,hall_span,-clearance*hall_span/hall_length,false,3.0,0.0)
	for corner: Vector3 in [landing,turn]:
		_approach_landing(corner)
	var route := {"station":key,"line":line,"ref":source.ref,"mouth":mouth,
		"ramp":ramp,"landing":landing,"turn":turn,"doorway":doorway,"drop":drop,"ramp_length":ramp_length,
		"junction":junction}
	if id == "pudong14":
		_build_pudong14_exit2(ramp)
	elif id == "tiantong":
		_build_tiantong_exit3(ramp)
	elif has_street_heading:
		_build_referenced_entrance(ramp,route)
	else:
		var red := A.material(Color("#9c293b"),.16,.55)
		var steel := A.material(Color("#3e565d"),.48,.44)
		for post in [-1.91,1.91]:
			A.box(ramp,Vector3(post,1.26,.12),Vector3(.19,2.52,.26),steel)
		A.box(ramp,Vector3(0,2.6,.12),Vector3(4.12,.62,.32),red)
		_sign(ramp,_exit_label(route),Vector3(0,2.6,-.065),.008,Color.WHITE,PI)
	RenderingServer.global_shader_parameter_set("metro_access_" + str(public_access.size()),Vector4(mouth.x,mouth.z,axis.x,axis.z))
	public_access[id] = route

func _approach_landing(at: Vector3) -> void:
	_solid(self,at+Vector3.DOWN*.09,Vector3(4.55,.18,4.55))
	A.box(self,at+Vector3.DOWN*.09,Vector3(4.55,.18,4.55),polished_granite)

func _build_access_gallery(id: String, start: Vector3, direction: Vector3, turned: bool) -> void:
	var length := direction.length()
	var axis := direction/length
	var sections := ceili(length/18.0)
	var span := length/sections
	for section in sections:
		var gallery := _approach_node(start+axis*(span*section),axis)
		gallery.name = "AccessGallery_%s_%d" % [id,section]
		var opening := 3.4 if turned and section==0 else 0.0
		var landing_opening := 3.2 if section==sections-1 else 0.0
		_corridor_segment(gallery,span,0.0,false,opening,landing_opening,5.8,0.0,opening+1.4 if opening > 0.0 else 0.0)

func _mount_entrance_models(ramp: Node3D, prefix: String, near: PackedScene, far: PackedScene) -> Array[Node3D]:
	var models: Array[Node3D] = []
	for is_near in [true,false]:
		var scene := near if is_near else far
		var model := scene.instantiate() as Node3D
		model.name = prefix + ("Near" if is_near else "Far")
		ramp.add_child(model)
		models.append(model)
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			part.visibility_range_begin = 0.0 if is_near else 86.0
			part.visibility_range_end = 86.0 if is_near else 285.0
	return models

func _build_tiantong_exit3(ramp: Node3D) -> void:
	var models := _mount_entrance_models(ramp,"TiantongRoadExit3",TiantongExitNear,TiantongExitFar)
	var stone := polished_granite.duplicate() as StandardMaterial3D
	stone.roughness = .63
	stone.normal_scale = .22
	stone.albedo_color = Color("#b5b5ad")
	var glass := A.material(Color("#b3d3d42e"),.0,.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamp := A.material(Color("#eee9d8"),.0,.35)
	lamp.emission_enabled = true
	lamp.emission = Color("#fff2d2")
	lamp.emission_energy_multiplier = .54
	var finishes := {"TTFlamedGranite":stone,"TTCanopyGlass":glass,"TTLamp":lamp}
	for model in models:
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if finishes.has(part.name):
				part.set_surface_override_material(0,finishes[part.name])
	for sign_info in [
		["10",1.60,2.297,.936,.0029,Color.WHITE],
		["12",1.45,2.297,.936,.0029,Color.WHITE],
		["号线",1.27,2.292,.936,.0027,Color.WHITE],
		["天潼路站",0.08,2.325,.936,.0044,Color.WHITE],
		["Tiantong Road Station",0.08,2.245,.936,.0018,Color.WHITE],
		["3号口",-1.34,2.290,.936,.0045,Color.WHITE],
		["欢迎乘坐上海地铁　请从右侧通行",0.0,3.027,.166,.0034,Color("#93c59b")],
		["533",2.08,1.69,.19,.0029,Color.WHITE],
	]:
		var label := _sign(ramp,sign_info[0],Vector3(sign_info[1],sign_info[2],sign_info[3]),sign_info[4],sign_info[5],PI)
		label.visibility_range_end = 28.0
	var colliders := STATION_COLLISION | 1
	_solid(ramp,Vector3(0,-.09,-1.2),Vector3(6.30,.18,2.43),colliders)
	var slope := _solid(ramp,Vector3(0,-TIANTONG_APPROACH_HEIGHT*.5-.08,-2.94),
		Vector3(6.30,.18,Vector2(1.08,TIANTONG_APPROACH_HEIGHT).length()),colliders)
	slope.rotation.x = -atan2(TIANTONG_APPROACH_HEIGHT,1.08)
	_solid(ramp,Vector3(3.46,1.86,-1.71),Vector3(.20,3.72,4.18),colliders)
	for x in [-2.67,2.67]:
		_solid(ramp,Vector3(x,1.85,.45),Vector3(1.50,3.7,.34),colliders)
	for depth in [1.9,4.8,7.1]:
		_light(ramp,Vector3(0,2.1-depth*.43025,depth),Color("#f8eacc"),.42,4.8)

func _build_pudong14_exit2(ramp: Node3D) -> void:
	_mount_entrance_models(ramp,"JimoRoadExit2",PudongExitNear,PudongExitFar)
	var name_color := Color("#e5e4de")
	_sign(ramp,"14号线",Vector3(1.44,2.99,-.112),.007,Color("#dfc080"),PI)
	_sign(ramp,"浦东南路站",Vector3(0,3.02,-.112),.0078,name_color,PI)
	_sign(ramp,"South Pudong Road",Vector3(0,2.90,-.112),.0040,name_color,PI)
	_sign(ramp,"2号口",Vector3(-1.46,2.99,-.112),.0078,name_color,PI)
	# The protected central approach never crosses a wing or a bollard.
	for side in [-1.0,1.0]:
		_solid(ramp,Vector3(side*3.07,1.745,.30),Vector3(2.22,3.49,.55),STATION_COLLISION|1)
		for x in [.89,1.65]:
			_solid(ramp,Vector3(side*x,.42,-.34),Vector3(.13,.84,.13),STATION_COLLISION|1)
	for depth in [1.6,4.4,6.8]:
		_light(ramp,Vector3(0,2.38-depth*.428,depth),Color("#e6eff9"),.57,5.3)

func _build_referenced_entrance(ramp: Node3D, route: Dictionary) -> void:
	var tiantong: bool = route.station == "tiantong"
	var cladding := stone_material.duplicate() as StandardMaterial3D
	cladding.uv1_triplanar = true
	cladding.albedo_color = Color("#c9bb9e" if tiantong else "#a4aab2")
	var trim := A.material(Color("#3b4348"),.68,.42)
	var sign_bg := A.material(Color("#24282c"),.17,.58)
	var roof := A.material(Color("#a9adb3"),.34,.53)
	if tiantong:
		roof.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		roof.albedo_color = Color(.50,.66,.76,.53)
		roof.roughness = .24
	var inside := A.material(Color("#b6b2a9"),.13,.79)
	for side in [-1,1]:
		var face := A.box(ramp,Vector3(side*2.36,1.47,.26),Vector3(1.04,2.95,.49),cladding)
		_solid(ramp,face.position,Vector3(1.04,2.95,.49))
		A.box(ramp,Vector3(side*2.00,1.3,2.35),Vector3(.33,2.75,4.5),inside)
		for panel in range(1,5):
			A.box(ramp,Vector3(side*2.36,panel*.58,.005),Vector3(1.02,.013,.015),trim)
		if tiantong:
			for curb in range(3):
				A.box(ramp,Vector3(side*1.77,.06-curb*.055,-.4-curb*.28),Vector3(.47,.09,.30),cladding)
		else:
			for bar in range(1,8):
				A.box(ramp,Vector3(side*2.94,.72,-bar*.27),Vector3(.045,1.44,.045),trim)
			for height in [.18,1.2]:
				A.box(ramp,Vector3(side*2.94,height,-1.11),Vector3(.05,.055,1.96),trim)
	A.box(ramp,Vector3(0,2.98,.24),Vector3(5.77,.58,.62),cladding)
	A.box(ramp,Vector3(0,2.63,-.11),Vector3(3.76,.37,.11),sign_bg)
	_sign(ramp,"%s   %s" % [route.line,_exit_label(route)],Vector3(0,2.63,-.178),.008,Color.WHITE,PI)
	A.box(ramp,Vector3(0,3.35,1.11),Vector3(5.91,.14,3.7),roof)
	A.box(ramp,Vector3(0,1.34,5.98),Vector3(4.29,2.95,.22),cladding)
	for mullion in [-2.84,-1.87,-.94,0,.94,1.87,2.84]:
		A.box(ramp,Vector3(mullion,3.25,1.11),Vector3(.055,.13,3.70),trim)
	_light(ramp,Vector3(0,2.37,1.25),Color("#f4f0e2"),.48,5.3)


func _corridor_segment(parent: Node3D, distance: float, drop: float, surface: bool,
		start_gap: float, end_gap: float, width := 3.66, ceiling_gap := 0.0, ceiling_start := 0.0) -> void:
	var inclination := atan2(drop,distance)
	var slope_length := Vector2(distance,drop).length()
	var slab := Vector3(0,-drop*.5-.12,distance*.5)
	var floor_size := Vector3(width,.22,slope_length+.12)
	if width>4.0:
		var left := -width*.5
		var right := width*.5
		var near_z := -.07
		var far_z := distance+.07
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(PackedVector3Array([
			Vector3(left,-.01,near_z),Vector3(right,-.01,near_z),Vector3(right,-.01,far_z),
			Vector3(left,-.01,near_z),Vector3(right,-.01,far_z),Vector3(left,-.01,far_z)]))
		var deck := StaticBody3D.new()
		deck.collision_layer = STATION_COLLISION
		deck.collision_mask = 0
		var hit := CollisionShape3D.new()
		hit.shape = shape
		deck.add_child(hit)
		parent.add_child(deck)
	else:
		var floor := _solid(parent,slab,floor_size)
		floor.rotation.x = inclination
	A.box(parent,slab,floor_size,polished_granite).rotation.x = inclination
	var wall_material := A.material(Color("#475454"),.66,.32)
	var side_start := start_gap
	var side_end := distance-end_gap
	var side_mid := (side_start+side_end)*.5
	var side_length := (side_end-side_start)/cos(inclination)
	for x in [-width*.5-.05,width*.5+.05]:
		var barrier := Vector3(x,1.07-drop*side_mid/distance,side_mid)
		var wall_size := Vector3(.18,2.77,side_length)
		_solid(parent,barrier,wall_size).rotation.x = inclination
		A.box(parent,barrier,wall_size,wall_material).rotation.x = inclination
		var rail := A.box(parent, Vector3(x-signf(x)*.17,barrier.y-.08,side_mid),
			Vector3(.064,.065,side_length-.12),A.material(Color("#a9b6b7"),.35,.64))
		rail.rotation.x = inclination
	var uncovered := 7.65 if surface else ceiling_start
	var lid_end := distance-ceiling_gap
	var lid_z := (lid_end + uncovered)*.5
	var lid := Vector3(0,2.55 - drop*lid_z/distance,lid_z)
	var lid_size := Vector3(width+.21,.18,(lid_end-uncovered)/cos(inclination))
	_solid(parent,lid,lid_size).rotation.x = inclination
	A.box(parent,lid,lid_size,wall_material).rotation.x = inclination
	for z in range(3,int(distance),7):
		_light(parent,Vector3(0,2.02-drop*z/distance,z),Color("#eef4ff"),.58,7.7)
	if surface:
		# Individual nosings under the canopy; a smooth shared collision surface
		# prevents character capsules from snagging on the shallow treads.
		for step in range(1,int(distance/.42)):
			var z := step*.42
			A.box(parent,Vector3(0,-drop*z/distance-.066,z),
				Vector3(3.58,.076,.42),polished_granite)

func _exit_label(route: Dictionary) -> String:
	return _title(route.station) + game.bi(" · %s号口" % route.ref," · Exit %s" % route.ref)

func entrance_label(key: String) -> String:
	return _exit_label(public_access[key])

func entrance_ids() -> Array:
	return public_access.keys()

func entrance_line(key: String) -> String:
	return public_access[key].line

func active() -> bool:
	return is_instance_valid(underground)

func boarding() -> bool:
	return not onboard.is_empty()

func surface_point(key: String) -> Vector3:
	if public_access.has(key):
		return public_access[key].mouth
	var exit: Array = network.stations[key].exit.local_xz
	return Vector3(exit[0],.13,exit[1])

func surface_hint(at: Vector3) -> String:
	for route: Dictionary in public_access.values():
		if at.distance_to(route.mouth)<6.5:
			return _exit_label(route) + game.bi(" · 步行进站"," · Walk to concourse")
	return ""

func check_walk_in() -> void:
	if game.player.flight.active or game.player.driven or game.in_tunnel or game.on_ferry:
		return
	var at: Vector3 = game.player.global_position
	if not active():
		if game.inside or absf(at.y)>.8:
			return
		for route: Dictionary in public_access.values():
			var local: Vector3 = route.ramp.to_local(at)
			if absf(local.x)<1.60 and local.z>.27 and local.z<2.1 and absf(local.y)<.6:
				entry_route = route
				_open_network(route.station,route.line)
				return
	elif not boarding():
		if at.y>-.5:
			for route: Dictionary in public_access.values():
				var local: Vector3 = route.ramp.to_local(at)
				if absf(local.x)<2.0 and local.z<.10 and local.z> -4.0 and local.y>-.55:
					reset()
					return
		if not access_covered and at.y< -3.6:
			_set_access_cover(true)
		elif access_covered and at.y> -2.8:
			_set_access_cover(false)

func _access_for_stop(station: String, line: String) -> Dictionary:
	for route: Dictionary in public_access.values():
		if route.station==station and route.line==line:
			return route
	return {}

func _set_access_cover(value: bool) -> void:
	access_covered = value
	game.world.visible = not value
	game.streets.visible = not value
	game.camera.environment = underground_environment if value else outside_environment

func _open_network(key: String, initial_line: String) -> void:
	home = key
	current_station = key
	current_line = initial_line
	outside_collision = game.player.collision_mask
	game.player.collision_mask = PUBLIC_COLLISION
	outside_camera = game.camera_mode
	outside_distance = game.camera_distance
	outside_environment = game.camera.environment
	game.inside = true
	_set_access_cover(false)
	game.camera_distance = 2.8
	underground = Node3D.new()
	underground.name = "PublicMetroNetwork"
	add_child(underground)
	for line: String in network.routes:
		for stop: String in network.routes[line]:
			_build_station(stop, line)
		_build_service(line)
	for stop in ["lujiazui", "nanjing", "yuyuan"]:
		_build_transfer(stop)
	game.notice(game.bi("地铁 · 先安检，再到闸机刷卡", "Metro · pass security, then tap in at the gates"))

func reset() -> void:
	if active():
		underground.get_parent().remove_child(underground)
		underground.queue_free()
		underground = null
		game.inside = false
		game.world.show()
		game.streets.show()
		game.camera.environment = outside_environment
		game.player.collision_mask = outside_collision
		game.camera_mode = outside_camera
		game.camera_distance = outside_distance
	stations.clear()
	services.clear()
	paid = false
	nearby_passengers.clear()
	population_stop = ""
	current_station = ""
	current_line = ""
	onboard = ""
	access_covered = false

func save_position() -> Vector3:
	var route := _access_for_stop(current_station,current_line)
	if not route.is_empty():
		return route.mouth
	if current_station in STREET_STATIONS:
		return surface_point(current_station)
	return entry_route.get("mouth",surface_point(home))

func hint() -> String:
	if boarding():
		var service: Dictionary = services[onboard]
		var target: String = service.stops[service.target_index]
		if service.remaining > 0:
			return game.bi("车门开启 · ", "Doors open · ") + _title(target)
		return game.bi("%s号线 · 下一站 " % onboard, "Line %s · Next " % onboard) + _title(target)
	var stop := _nearest_station(44.0)
	if stop.is_empty():
		return game.bi("站内换乘通道", "Transfer passage")
	var local: Vector3 = stop.root.to_local(game.player.global_position)
	if local.z > 27.1 and local.y > 3.2 and absf(local.x) < 2.2 and stop.key in STREET_STATIONS:
		var route := _access_for_stop(stop.key,stop.line)
		if route.is_empty():
			return game.bi("经换乘通道前往出口", "Follow the transfer passage to the exit")
		return _exit_label(route) + game.bi(" · 步行出站"," · Walk to street")
	if not paid and local.y > 3.2 and local.z < 23.0 and local.z > 19.1:
		return game.bi("E · 闸机刷卡 ¥3", "E · Tap in ¥3")
	if local.y < 2.8:
		var service: Dictionary = services[stop.line]
		if _stopped_at(service, stop.key):
			var next := _title(service.stops[service.subsequent])
			return game.bi("%s号线 · 开门 · 往 " % stop.line, "Line %s · Doors open · To " % stop.line) + next
		var distance: float = absf(float(service.offsets[stop.index]) - float(service.offset))
		return game.bi("%s号线 · 距本站 %.0f 米" % [stop.line, distance], "Line %s · Train %.0f m away" % [stop.line, distance])
	return _title(stop.key) + game.bi(" · 站厅", " · Concourse")

func interact() -> void:
	if boarding():
		return
	var stop := _nearest_station(38.0)
	if stop.is_empty():
		return
	var local: Vector3 = stop.root.to_local(game.player.global_position)
	if not paid and local.y > 3.2 and local.z > 19.1 and local.z < 23.0:
		if game.money < TICKET_PRICE and not game.infinite_money:
			game.notice(game.bi("余额不足 · 单程需 ¥3", "Insufficient credit · tap in costs ¥3"))
			return
		if not game.infinite_money:
			game.money -= TICKET_PRICE
		paid = true
		for station: Dictionary in stations.values():
			station.gate.hide()
			station.gate_collision.set_deferred("disabled", true)
			station.transfer_collision.set_deferred("disabled", true)
		game.notice(game.bi("已刷卡 · 同一付费区内步行换乘", "Tapped in · walk to transfer within the paid area"))

func tick(delta: float) -> void:
	for line: String in services:
		_update_service(services[line], line, delta)
		_update_riders(services[line],delta)
	var nearby := _nearest_station(39.0)
	if not nearby.is_empty():
		_update_escalators(nearby,delta)
	game.player.collision_mask = PUBLIC_COLLISION
	if boarding() and services[onboard].remaining <= 0:
		game.player.collision_mask = TRAIN_COLLISION
	if not boarding():
		var stop := _nearest_station(39.0)
		if not stop.is_empty():
			current_station = stop.key
			current_line = stop.line
			_update_passengers(stop, delta)
			var service: Dictionary = services[stop.line]
			if paid and _stopped_at(service, stop.key):
				var local: Vector3 = service.train.to_local(game.player.global_position)
				if _is_in_train(local,stop.line):
					onboard = stop.line
	else:
		var service: Dictionary = services[onboard]
		if service.remaining > 0 and not _is_in_train(service.train.to_local(game.player.global_position),onboard):
			onboard = ""
		elif service.remaining > 0:
			current_station = service.stops[service.target_index]

func _is_in_train(local: Vector3, line: String) -> bool:
	return absf(local.x) < _train_half(line)-.30 and absf(local.z) < 1.31 and local.y > -.44 and local.y < 1.85

func _title(key: String) -> String:
	return game.bi(network.stations[key].zh, network.stations[key].en)

func _nearest_station(radius: float) -> Dictionary:
	var at: Vector3 = game.player.global_position
	var nearest := {}
	var closest := radius
	for stop: Dictionary in stations.values():
		var local: Vector3 = stop.root.to_local(at)
		if local.y < -1.5 or local.y > 8.2:
			continue
		var distance := Vector2(local.x*.66, local.z-9.0).length()
		if distance < closest:
			nearest = stop
			closest = distance
	return nearest

func _prefab(parent: Node3D, id: String, at := Vector3.ZERO) -> Node3D:
	var file := "res://assets/models/metro/%s.glb" % id
	var scene := load(file) as PackedScene
	var model := scene.instantiate() as Node3D
	model.position = at
	parent.add_child(model)
	return model

func _sign(parent: Node3D, message: String, at: Vector3, unit: float, color: Color, angle := 0.0) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 38
	label.pixel_size = unit
	label.text = message
	label.modulate = color
	label.outline_size = 0
	label.rotation.y = angle
	label.position = at
	parent.add_child(label)
	return label

func _panel(parent: Node3D, message: String, at: Vector3, size: Vector2, tint: Color, angle := 0.0) -> Label3D:
	var board := Node3D.new()
	board.position = at
	board.rotation.y = angle
	parent.add_child(board)
	A.box(board, Vector3.ZERO, Vector3(size.x, size.y, .083), A.material(tint, .12, .48))
	return _sign(board, message, Vector3(0, 0, .054), .0045, Color.WHITE)

func _light(parent: Node3D, at: Vector3, color: Color, energy: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.35
	parent.add_child(lamp)

func _solid(parent: Node3D, at: Vector3, size: Vector3, layer := STATION_COLLISION) -> StaticBody3D:
	var body := A.collider(parent, at, size)
	body.collision_layer = layer
	body.collision_mask = 0
	return body

func _make_doors(parent: Node3D, asset: String, x: float, z: float, leaves: Array,
		permit: bool, pudong_glazing := false) -> void:
	var opening := Node3D.new()
	opening.position = Vector3(x, 0, z)
	parent.add_child(opening)
	for side in [-1.0, 1.0]:
		var leaf := _prefab(opening, asset, Vector3(.482*side,0,0))
		if pudong_glazing:
			for pane: MeshInstance3D in leaf.find_children("*","MeshInstance3D",true,false):
				if str(pane.name).ends_with("_glass"):
					pane.set_surface_override_material(0,pudong14_glass)
				elif str(pane.name).ends_with("_alloy"):
					pane.set_surface_override_material(0,pudong14_mullions)
		leaves.append([leaf, side, permit])
	var barrier := _solid(opening, Vector3(0,1.08,0), Vector3(2.04,2.16,.11),
		TRAIN_COLLISION if asset.begins_with("door") else STATION_COLLISION)
	leaves.append([barrier.get_child(0), permit])

func _animate_doors(doors: Array, amount: float) -> void:
	for entry: Array in doors:
		if entry[0] is CollisionShape3D:
			var disabled: bool = amount > .72 and entry[1]
			if entry[0].disabled != disabled:
				entry[0].set_deferred("disabled", disabled)
		else:
			entry[0].position.x = (.482 + .98 * amount * float(entry[2])) * entry[1]

func _train_half(line: String) -> float:
	return 30.0 if line == "10" else 80.0

func _escalators(station: Node3D) -> Array[MultiMeshInstance3D]:
	var options: Array[MultiMeshInstance3D] = []
	var tread := BoxMesh.new()
	tread.size = Vector3(1.30,.145,.321)
	tread.material = A.material(Color("#49565d"),.58,.65)
	for side in [-1.0,1.0]:
		var belt := MultiMesh.new()
		belt.transform_format = MultiMesh.TRANSFORM_3D
		belt.mesh = tread
		belt.instance_count = ESCALATOR_STEPS
		var model := MultiMeshInstance3D.new()
		model.multimesh = belt
		model.position.x = side*1.40
		station.add_child(model)
		options.append(model)
		var middle := Vector3(side*1.40,1.90,10.07)
		var floor := _solid(station,middle,Vector3(1.34,.20,8.96))
		floor.rotation.x = -atan2(4.0,8.0)
		floor.constant_linear_velocity = Vector3(0,4,8).normalized()*(-side*ESCALATOR_SPEED)
	return options

func _update_escalators(stop: Dictionary, delta: float) -> void:
	stop.escalator_time += delta
	var phase: float = stop.escalator_time*ESCALATOR_SPEED*ESCALATOR_STEPS/8.94
	for node: MultiMeshInstance3D in stop.escalators:
		var direction := -signf(node.position.x)
		for i in ESCALATOR_STEPS:
			var offset := fposmod(i+phase*direction,ESCALATOR_STEPS)/ESCALATOR_STEPS
			var at := Vector3(0,4.0*offset-.068,6.11+8.0*offset)
			node.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))

func _build_station(key: String, line: String) -> void:
	var meta: Dictionary = network.stations[key]
	var local_xz: Array = meta.line_stops[line].local_xz
	var root_node := Node3D.new()
	root_node.name = "%s_Line%s" % [key,line]
	root_node.position = Vector3(local_xz[0], DEPTH[line], local_xz[1])
	underground.add_child(root_node)
	var interior := _prefab(root_node, key+line)
	for mesh: MeshInstance3D in interior.find_children("*", "MeshInstance3D", true, false):
		if str(mesh.name).ends_with("_stone"):
			mesh.set_surface_override_material(0, stone_material)
		elif str(mesh.name).ends_with("_granite"):
			mesh.set_surface_override_material(0, pudong14_floor if key == "pudong14" else polished_granite)
	if key in ["tiantong","pudong14"]:
		_platform_name_boards(root_node,key)
	var end := _train_half(line)+2.5
	_solid(root_node, Vector3(0,-.14,2.56), Vector3(end*2,.28,7.48))
	_solid(root_node, Vector3(0,3.9,22.06), Vector3(31,.2,16.1))
	var ramp := _solid(root_node, Vector3(0,1.9,10.07), Vector3(1.40,.20,8.96))
	ramp.rotation.x = -atan2(4.0,8.0)
	var escalators := _escalators(root_node)
	for x in [-2.13,-.72,.72,2.13]:
		var handrail := _solid(root_node, Vector3(x,2.50,10.07), Vector3(.12,1.25,8.93))
		handrail.rotation.x = ramp.rotation.x
	var side_mid := (end+2.2)*.5
	for x in [-side_mid,side_mid]:
		_solid(root_node, Vector3(x,1.95,6.2), Vector3(end-2.2,3.9,.20))
	for x in [-end,end]:
		_solid(root_node, Vector3(x,1.95,2.52), Vector3(.25,3.9,7.35))
	for x in [-15.54,15.54]:
		for section in [Vector2(18.35,8.7), Vector2(28.8,2.4)]:
			_solid(root_node, Vector3(x,5.9,section.x), Vector3(.24,3.8,section.y))
	for x in [-8.8,8.8]:
		_solid(root_node, Vector3(x,5.91,13.9), Vector3(13.4,3.82,.18))
	if not _access_for_stop(key,line).is_empty():
		for x in [-8.68,8.68]:
			_solid(root_node,Vector3(x,5.9,30.1),Vector3(13.64,3.8,.24))
	else:
		_solid(root_node, Vector3(0,5.9,30.1), Vector3(31,3.8,.24))
	_solid(root_node, Vector3(-15.54,5.9,25.15), Vector3(.25,3.8,4.84))
	var transfer_block := _solid(root_node, Vector3(15.54,5.9,25.15), Vector3(.25,3.8,4.84))
	var can_transfer: bool = meta.lines.size() > 1
	if not can_transfer:
		A.box(root_node, transfer_block.position, Vector3(.24,3.8,4.84), A.material(Color("#747a79"),.3,.49))
	var gate := A.box(root_node, Vector3(.0,4.57,19.35), Vector3(7.02,.38,.062),
		A.material(Color("#c5d6d0"), .31, .48))
	var gate_block := _solid(root_node, Vector3(0,5.28,19.35), Vector3(31,2.75,.12))
	for x in [-2.7,-1.35,0,1.35,2.7]:
		_solid(root_node, Vector3(x,4.51,19.2), Vector3(.37,1.02,1.02))
	for x in [-9.2,8.96]:
		A.box(root_node, Vector3(x,4.54,19.35), Vector3(12.62,1.07,.14), A.material(Color("#748486"),.40,.5))
		_solid(root_node, Vector3(x,4.57,19.35), Vector3(12.62,1.14,.12))
	var screens := []
	var door_end := int(_train_half(line))
	for x in range(-door_end,door_end+1,5):
		_make_doors(root_node,"screen"+line, x, -1.18, screens, true, key == "pudong14")
	for x in range(-door_end-3,door_end+3,5):
		_solid(root_node, Vector3(x+.5,1.25,-1.18), Vector3(2.92,2.5,.1))
	for x in [-25,-15,-6,6,15,25]:
		_solid(root_node, Vector3(x,1.99,3.7), Vector3(.65,3.98,.65))
	if not can_transfer:
		transfer_block.get_child(0).disabled = false
	var route: Array = network.routes[line]
	var index := route.find(key)
	var index_next := index - 1 if index > 0 else 1
	var tint: Color = LINE_COLOR[line].darkened(.32)
	for x in [-25,-12,0,12,25]:
		_panel(root_node, "%s   %s   %s" % [line, meta.zh, meta.en],
			Vector3(x,2.40,-.95), Vector2(3.65,.29), tint)
	for x in [-15,15]:
		_panel(root_node, game.bi("站台 · 往 ", "Platform · toward ") + _title(route[index_next]),
			Vector3(x,2.80,5.98), Vector2(3.8,.40), tint, PI)
	_panel(root_node, game.bi("↓  %s号线站台  %s" % [line,meta.zh], "↓ Platform %s  %s" % [line, meta.en]),
		Vector3(0,6.87,14.65), Vector2(5.4,.48),tint)
	_panel(root_node, game.bi("↑  经安检 · 刷卡进站", "↑ Screening · Tap in"),
		Vector3(0,6.53,19.45), Vector2(4.2,.47), tint)
	var access := _access_for_stop(key,line)
	if not access.is_empty():
		_panel(root_node, game.bi("出站  %s号口  ↑" % access.ref, "Exit %s  ↑" % access.ref),
			Vector3(0,6.27,29.95), Vector2(4.35,.45),Color("#293634"), PI)
	if can_transfer:
		var other: String = meta.lines[0] if meta.lines[1] == line else meta.lines[1]
		_panel(root_node, game.bi("换乘 %s号线  →" % other,"Transfer to Line %s  →" % other),
			Vector3(15.38,6.73,25.16), Vector2(4.5,.45),LINE_COLOR[other].darkened(.34), -PI/2)
	_panel(root_node, game.bi("自动售票", "Tickets"), Vector3(-9,6.02,27.94),Vector2(2.75,.33), tint, PI)
	_panel(root_node, game.bi("安检", "Security"), Vector3(3.35,6.13,23.74),Vector2(1.30,.26), tint)
	_panel(root_node, game.bi("乘客服务中心", "Passenger service"), Vector3(8,6.59,26.9),Vector2(3.34,.31), tint, PI)
	for x in range(-door_end+7,door_end-6,13):
		_light(root_node,Vector3(x,3.25,2.7), Color("#eef5ff"), .74, 12.8)
	for x in [-10.0,0.0,10.0]:
		_light(root_node,Vector3(x,7.0,22.7), Color("#fff3dd"), .82, 10.1)
	var info := _panel(root_node,"",Vector3(0,2.75,4.5),Vector2(4.0,.39),Color("#20282a"),PI)
	stations[key+line] = {"root":root_node,"screens":screens,"gate":gate,"gate_collision":gate_block.get_child(0),
		"transfer_collision":transfer_block.get_child(0) if can_transfer else gate_block.get_child(0),
		"key":key,"line":line,"index":index,"info":info,"escalators":escalators,"escalator_time":0.0}
	_update_escalators(stations[key+line],0.0)

func _platform_name_boards(parent: Node3D, station: String) -> void:
	var tiantong := station == "tiantong"
	var back := A.material(Color("#dedcce"),.03,.52)
	var frame := A.material(Color("#604831"),.22,.52)
	for x: float in [-21.0,21.0]:
		if not tiantong:
			A.box(parent,Vector3(x,2.02,6.035),Vector3(3.60,1.20,.045),frame)
			A.box(parent,Vector3(x,2.02,6.009),Vector3(3.50,1.11,.030),back)
			A.box(parent,Vector3(x,2.16,5.988),Vector3(3.34,.71,.021),frame)
		var title := "天潼路" if tiantong else "浦东南路"
		_sign(parent,title,Vector3(x,2.18,5.97),.0175,Color("#141817" if tiantong else "#fff7e7"),PI)
		var english := "Tiantong Road" if tiantong else "South Pudong Road"
		_sign(parent,english,Vector3(x,1.67,5.980),.006,Color("#201814"),PI)


func _build_transfer(key: String) -> void:
	var lines: Array = network.stations[key].lines
	var from: Node3D = stations[key+lines[0]].root
	var to: Node3D = stations[key+lines[1]].root
	var a := from.to_global(Vector3(15.45,4.007,25.15))
	var d := to.to_global(Vector3(15.45,4.007,25.15))
	var outer_x := maxf(a.x,d.x) + 23.0
	var b := Vector3(outer_x, a.y, a.z)
	var c := Vector3(outer_x, d.y, d.z)
	for pair in [[a,b],[b,c],[c,d]]:
		var start: Vector3 = pair[0]
		var end: Vector3 = pair[1]
		var distance := start.distance_to(end)
		if distance < .1:
			continue
		var passage := Node3D.new()
		underground.add_child(passage)
		passage.position = (start+end)*.5
		passage.look_at_from_position(passage.position, end, Vector3.UP)
		var count := ceili(distance/6.0)
		var span := (distance+2.02) / count
		for i in count:
			var z := (i+.5-count*.5)*span
			var model := TransferTile.instantiate() as Node3D
			model.position.z = z
			model.scale.z = span/6.0
			passage.add_child(model)
			if i%3==0:
				_light(passage,Vector3(0,2.45,z),Color("#e4edf0"),.83,10.0)
		_solid(passage,Vector3(0,-.10,0),Vector3(4.24,.2,distance+2.0))
		for x in [-2.1,2.1]:
			var middle := maxf(distance-4.4,.1)
			_solid(passage,Vector3(x,1.56,0),Vector3(.22,3.12,middle))
		if key=="lujiazui" and start==b:
			_panel(passage, "今朝踏浪 · 艺术通道   /   Transfer Gallery",Vector3(-1.96,2.19,-4),
				Vector2(4.7,.55),Color("#243841"),PI/2)

func _build_service(line: String) -> void:
	var stops: Array = network.routes[line]
	var half_train := _train_half(line)
	var approach := half_train + 14.0
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	var path_nodes: Array[Vector3] = []
	for i in stops.size():
		var p: Vector3 = stations[stops[i]+line].root.position + Vector3(0,0,TRACK_Z)
		# Keep the entire platform straight, then ease the track onto the next mapped stop.
		if i > 0:
			path_nodes.append(p-Vector3(approach,0,0))
		path_nodes.append(p)
		if i < stops.size()-1:
			path_nodes.append(p+Vector3(approach,0,0))
	for i in path_nodes.size():
		var p := path_nodes[i]
		var in_tangent := Vector3.LEFT * minf(90,p.distance_to(path_nodes[i-1])*.25) if i>0 else Vector3.ZERO
		var out_tangent := Vector3.RIGHT * minf(90,p.distance_to(path_nodes[i+1])*.25) if i<path_nodes.size()-1 else Vector3.ZERO
		curve.add_point(p,in_tangent,out_tangent)
	var offsets: Array[float] = []
	for stop: String in stops:
		offsets.append(curve.get_closest_offset(stations[stop+line].root.position + Vector3(0,0,TRACK_Z)))
	_build_tunnel(curve,offsets,half_train+2.0)
	var train := Node3D.new()
	train.name = "Train_Line"+line
	underground.add_child(train)
	var doors := []
	var fronts := []
	for car in range(10-int(half_train),int(half_train),20):
		_prefab(train,"car"+line,Vector3(car,0,0))
		for x in [-7.5,-2.5,2.5,7.5]:
			# Doors and the fixed glass bays alternate on a five-metre grid.
			var fixed: float = x + car
			for z in [-1.38,1.38]:
				_solid(train,Vector3(fixed,1.20,z),Vector3(3.02,2.4,.11), TRAIN_COLLISION)
		for x in [-10.0,-5.0,0.0,5.0]:
			_make_doors(train,"door"+line, x+car,1.365, doors,true)
			_make_doors(train,"door"+line, x+car,-1.365, doors,false)
		A.box(train,Vector3(car-.06,2.14,1.331),Vector3(.97,.19,.035),A.material(Color("#233137"),.3,.5))
		fronts.append(_sign(train,"",Vector3(car-.06,2.14,1.307),.0028,Color("#c2e7d4"),PI))
	_make_doors(train,"door"+line,half_train,1.365,doors,true)
	_make_doors(train,"door"+line,half_train,-1.365,doors,false)
	for x in [-half_train,half_train]:
		var cab := _prefab(train,"nose"+line,Vector3(x,0,0))
		cab.rotation.y = PI if x<0.0 else 0.0
		_solid(train,Vector3(x,1.22,0),Vector3(.20,2.44,2.83), TRAIN_COLLISION)
	_solid(train,Vector3(0,-.14,0),Vector3(half_train*2,.28,2.8), TRAIN_COLLISION)
	_solid(train,Vector3(0,2.55,0),Vector3(half_train*2,.19,2.8), TRAIN_COLLISION)
	for x in range(-int(half_train)+12,int(half_train)-11,18):
		_light(train,Vector3(x,2.22,0),Color("#f3f7ff"),.8,8.9)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = _train_sound()
	sound.max_distance = 38
	sound.unit_size = 6.0
	sound.volume_db = -40
	train.add_child(sound)
	sound.play()
	var announcement := AudioStreamPlayer3D.new()
	announcement.max_distance = 23.0
	announcement.unit_size = 4.0
	announcement.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	train.add_child(announcement)
	var origin := 1 if stops[1] == "lujiazui" else 0
	if stops.has(home) and current_line==line:
		origin = stops.find(home)
	var dwell := DWELL
	if home in STREET_STATIONS and current_line == line:
		# Give the first inbound session time for the walk from Exit 3.
		# Subsequent stops always use the standard dwell.
		dwell += 25.0
	if line == "14" and home == "lujiazui" and current_line != "14":
		origin = stops.size()-1
		dwell = 61.0
	if line == "10" and home == "nanjing" and current_line == "2":
		# The first train remains at Tiantong Road before its run via Nanjing.
		dwell = 86.0
	var index := mini(origin+1,stops.size()-1) if origin == 0 else origin-1
	var offset := float(offsets[origin])
	var service := {"line":line,"curve":curve,"stops":stops,"offsets":offsets,"target_index":origin,
		"subsequent":index, "offset":offset,"remaining":dwell,"velocity":0.0,"train":train,
		"doors":doors,"audio":sound,"announcement":announcement,"displays":fronts,"door_amount":0.0,"info_clock":0.0}
	service.riders = []
	service.visit = 0
	services[line] = service
	_pose_train(service)

func _pose_train(service: Dictionary) -> void:
	var curve: Curve3D = service.curve
	var offset: float = service.offset
	var train: Node3D = service.train
	train.position = curve.sample_baked(offset)
	var tangent := curve.sample_baked(minf(curve.get_baked_length(),offset+1)) - curve.sample_baked(maxf(0.0,offset-1))
	train.rotation.y = atan2(-tangent.z,tangent.x)

func _stopped_at(service: Dictionary, key: String) -> bool:
	return service.remaining > .0 and service.stops[service.target_index] == key and service.door_amount>.72

func _update_service(service: Dictionary, line: String, delta: float) -> void:
	var train: Node3D = service.train
	var local := train.to_local(game.player.global_position)
	var carry := onboard == line
	if service.remaining > 0:
		service.remaining = maxf(0,service.remaining-delta)
		if service.remaining == 0 and service.door_amount < .001:
			var last: int = service.target_index
			for entry: Dictionary in stations.values():
				if entry.line==line and entry.index==last:
					_animate_doors(entry.screens,0)
			service.target_index = service.subsequent
			var direction := signi(service.target_index - last)
			var station_count: int = service.stops.size()
			if service.target_index + direction < 0 or service.target_index + direction >= station_count:
				direction = -direction
			service.subsequent = service.target_index + direction
			if carry:
				var speaker: AudioStreamPlayer3D = service.announcement
				speaker.stream = load("res://assets/audio/metro/%s_%s.ogg" % [
					service.stops[service.target_index], game.bi("zh","en")])
				speaker.position.x = clampf(local.x,-25.0,25.0)
				speaker.volume_db = -12.0
				speaker.play()
		elif service.remaining == 0:
			service.remaining = .001
		var desired := 1.0 if service.remaining > 1.25 else 0.0
		service.door_amount = move_toward(service.door_amount,desired,delta*1.35)
	else:
		var goal: float = service.offsets[service.target_index]
		var difference: float = goal - service.offset
		var ideal := minf(MAX_SPEED,sqrt(2.0*ACCELERATION*absf(difference)))
		service.velocity = move_toward(service.velocity,ideal,ACCELERATION*delta)
		service.offset = move_toward(service.offset,goal,service.velocity*delta)
		if absf(goal-service.offset)<.008:
			service.offset = goal
			service.velocity = 0.0
			service.remaining = DWELL
			service.visit += 1
			var target: String = service.stops[service.target_index]
			if carry:
				game.notice(game.bi("列车到站 · ", "Now arriving · ") + _title(target))
				current_station = target
	_pose_train(service)
	if carry:
		game.player.global_position = train.to_global(local)
	var amount: float = service.door_amount
	var stop_key: String = service.stops[service.target_index]
	if not is_equal_approx(float(service.get("last_amount",-1.0)), amount):
		service.last_amount = amount
		_animate_doors(service.doors,amount)
		if service.remaining > 0:
			_animate_doors(stations[stop_key+line].screens,amount)
	var sound: AudioStreamPlayer3D = service.audio
	sound.volume_db = lerpf(-45.0,-13.0,smoothstep(0.0,21.0,service.velocity))
	sound.pitch_scale = lerpf(.72,1.35,service.velocity/MAX_SPEED)
	service.info_clock -= delta
	if service.info_clock <= 0:
		service.info_clock = .38
		var next_key: String = service.stops[service.subsequent] if service.remaining > 0 else stop_key
		for screen: Label3D in service.displays:
			screen.text = "%s  →  %s" % [line,_title(next_key)]
		for stop: Dictionary in stations.values():
			if stop.line != line:
				continue
			stop.info.text = game.bi("开门 · 往 ","Doors open · To ") + _title(next_key) if _stopped_at(service,stop.key) else (
				game.bi("列车距本站 %.0f m","Train %.0f m away") % absf(service.offsets[stop.index]-float(service.offset)))

func _build_tunnel(curve: Curve3D, offsets: Array[float], station_space: float) -> void:
	var rows := [[],[],[],[],[],[]]
	var length := curve.get_baked_length()
	var count := ceili(length/8.0)
	for i in count:
		var d0 := i*length/count
		var d1 := (i+1)*length/count
		var center := (d0+d1)*.5
		var in_station := false
		for offset in offsets:
			if absf(center-offset)<station_space:
				in_station = true
				break
		if in_station:
			continue
		var a := curve.sample_baked(d0)
		var b := curve.sample_baked(d1)
		var forward := (b-a).normalized()
		var rotation := Basis(Vector3.UP,atan2(-forward.z,forward.x))
		var middle := (a+b)*.5
		for index in rows.size():
			if index==5 and i%2==0:
				continue
			var layout: Array[Vector3] = [Vector3(0,-.78,0),Vector3(0,2.95,0),Vector3(0,1.05,-1.79),
				Vector3(0,1.05,1.79),Vector3(0,-.53,-.72),Vector3(0,1.88,1.647)]
			rows[index].append(Transform3D(rotation, middle + rotation*layout[index]))
			if index==4:
				rows[index].append(Transform3D(rotation,middle+rotation*Vector3(0,-.53,.72)))
	for index in rows.size():
		var asset := BoxMesh.new()
		var measurements: Array[Vector3] = [Vector3(8.22,.28,3.75),Vector3(8.22,.25,3.75),Vector3(8.22,3.69,.26),
			Vector3(8.22,3.69,.26),Vector3(8.22,.14,.083),Vector3(.53,.12,.05)]
		asset.size = measurements[index]
		asset.material = A.material(Color("#a19879") if index==5 else Color("#575853"), .08, .77, index==5)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = asset
		multimesh.instance_count = rows[index].size()
		for i in rows[index].size():
			multimesh.set_instance_transform(i, rows[index][i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = multimesh
		underground.add_child(draw)

func _train_sound() -> AudioStreamWAV:
	if rail_sound != null:
		return rail_sound
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 16000
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var samples := PackedByteArray()
	samples.resize(32000)
	for i in 16000:
		var t := float(i)/16000.0
		var rumble := sin(TAU*t*38.0)*(.4+cos(TAU*t*13.0)*.1)+sin(TAU*t*74.0)*.15+sin(TAU*t*271.0)*.06
		samples.encode_s16(i*2,roundi(rumble*12560.0))
	stream.data = samples
	stream.loop_end = 16000
	rail_sound = stream
	return stream


func _update_passengers(stop: Dictionary, delta: float) -> void:
	var station_id: String = stop.key + stop.line
	if population_stop != station_id:
		for passenger in nearby_passengers:
			passenger.queue_free()
		nearby_passengers.clear()
		population_stop = station_id
		var station: Node3D = stop.root
		for i in 4:
			var passenger := Passenger.new()
			passenger.build(i, true)
			station.add_child(passenger)
			nearby_passengers.append(passenger)
	passenger_time += delta
	for i in nearby_passengers.size():
		var passenger := nearby_passengers[i] as Passenger
		var cycle := passenger_time*.42 + i*1.71
		var walking := i%2 == 0
		var offset := sin(cycle)*3.6 if walking else 0.0
		if i<2:
			passenger.position = Vector3((-9.0 if i==0 else 7.0)+offset,4.025,24.6 if i==0 else 27.45)
		else:
			passenger.position = Vector3((-9.0 if i==2 else 12.0)+offset,.019,2.1)
		passenger.rotation.y = -PI*.5 if cos(cycle)>0 and walking else PI*.5
		passenger.animate(delta,absf(cos(cycle)*1.512) if walking else 0.0,"ground")


func _update_riders(service: Dictionary, delta: float) -> void:
	var train: Node3D = service.train
	var station_key: String = service.stops[service.target_index]
	var open_now := _stopped_at(service,station_key)
	var station: Node3D = stations[station_key+service.line].root
	if service.riders.is_empty() and open_now and game.player.global_position.distance_to(station.global_position)<42.0:
		for door_x in [-5.0,5.0]:
			var passenger := Passenger.new()
			passenger.build(2 if door_x<0 else 1,true)
			underground.add_child(passenger)
			passenger.global_position = station.to_global(Vector3(door_x,0,3.25))
			service.riders.append({"node":passenger,"door":door_x,"phase":"waiting","station":station_key,"board_after":service.visit,"last":""})
	for rider: Dictionary in service.riders:
		var actor := rider.node as Passenger
		if not actor.is_visible_in_tree():
			continue
		var target := actor.global_position
		match rider.phase:
			"waiting":
				if open_now and rider.station == station_key and service.visit >= rider.board_after:
					target = train.to_global(Vector3(rider.door,0,.45))
					if actor.global_position.distance_to(target)<.13:
						actor.reparent(train,true)
						rider.phase = "riding"
						rider.last = station_key
			"riding":
				if open_now and rider.last != station_key:
					actor.reparent(underground,true)
					rider.phase = "leaving"
			"leaving":
				target = station.to_global(Vector3(rider.door,0,3.25))
				if actor.global_position.distance_to(target)<.13:
					rider.phase = "waiting"
					rider.station = station_key
					rider.board_after = service.visit+1
		var difference := target-actor.global_position
		if difference.length_squared()>.017:
			actor.global_position = actor.global_position.move_toward(target,delta*1.58)
			actor.rotation.y = atan2(-difference.x,-difference.z)
		actor.animate(delta,1.58 if difference.length_squared()>.017 else 0.0,"ground")
