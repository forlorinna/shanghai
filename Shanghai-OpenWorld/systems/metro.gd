extends Node3D

const A = preload("res://scripts/art.gd")
const Passenger = preload("res://assets/characters/protagonist.gd")
const FONT = preload("res://assets/textures/city-font.otf")
const TransferTile = preload("res://assets/models/metro/transfer.glb")
const TICKET_PRICE := 3
const STREET_STATIONS := ["lujiazui", "nanjing", "yuyuan", "pudong"]
const STREET_LINES := {"lujiazui":"2", "nanjing":"2", "yuyuan":"14", "pudong":"2"}
const LINE_COLOR := {"2": Color("#83b936"), "10": Color("#9465a9"), "14": Color("#ad8d51")}
const DEPTH := {"2":-26.0, "14":-33.0, "10":-38.0}
const TRACK_Z := -2.68
const DOOR_STEP := 5.0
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
var nearby_passengers: Array[Node3D] = []
var population_stop := ""
var passenger_time := 0.0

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
	network = game.world.transport
	underground_environment = Environment.new()
	underground_environment.background_mode = Environment.BG_COLOR
	underground_environment.background_color = Color("#1d2125")
	underground_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	underground_environment.ambient_light_color = Color("#f0eee9")
	underground_environment.ambient_light_energy = .67
	underground_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	for key: String in STREET_STATIONS:
		var marker := Node3D.new()
		marker.name = "MetroExit_%s" % key
		marker.position = surface_point(key)
		add_child(marker)
		var red := A.material(Color("#9c293b"), .16, .55)
		var steel := A.material(Color("#3e565d"), .48, .44)
		for side in [-1.0, 1.0]:
			A.box(marker, Vector3(side * 1.42, 1.26, 0), Vector3(.19, 2.52, .26), steel)
		A.box(marker, Vector3(0, 2.6, 0), Vector3(3.13, .62, .32), red)
		_sign(marker, entrance_label(key), Vector3(0, 2.6, .175), .008, Color.WHITE)

func entrance_label(key: String) -> String:
	return _title(key) + game.bi(" · %s号口" % network.stations[key].exit.ref,
		" · Exit %s" % network.stations[key].exit.ref)

func active() -> bool:
	return is_instance_valid(underground)

func boarding() -> bool:
	return not onboard.is_empty()

func surface_point(key: String) -> Vector3:
	var exit: Array = network.stations[key].exit.local_xz
	return Vector3(exit[0], .13, exit[1])

func _closest_surface(at: Vector3) -> String:
	for key in STREET_STATIONS:
		if at.distance_to(surface_point(key)) < 6.5:
			return key
	return ""

func surface_hint(at: Vector3) -> String:
	var key := _closest_surface(at)
	return "" if key.is_empty() else "E · " + _title(key) + game.bi("站 · 进站", " · Enter station")

func enter_near(at: Vector3) -> bool:
	var key := _closest_surface(at)
	if key.is_empty() or active():
		return false
	home = key
	current_station = key
	current_line = STREET_LINES[key]
	outside_collision = game.player.collision_mask
	game.player.collision_mask = PUBLIC_COLLISION
	outside_camera = game.camera_mode
	outside_distance = game.camera_distance
	outside_environment = game.camera.environment
	game.inside = true
	game.world.hide()
	game.streets.hide()
	game.camera.environment = underground_environment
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
	var entry: Node3D = stations[current_station+current_line].root
	game.player.position = entry.to_global(Vector3(0, 4.035, 28.9))
	game.player.velocity = Vector3.ZERO
	game.pitch = -.09
	game.yaw = 0
	game._camera(0.016, true)
	game.notice(game.bi("地铁 · 先安检，再到闸机刷卡", "Metro · pass security, then tap in at the gates"))
	return true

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

func save_position() -> Vector3:
	if current_station in STREET_STATIONS:
		return surface_point(current_station)
	return surface_point(home)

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
		return "E · " + entrance_label(stop.key)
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
	if local.z > 27.1 and local.y > 3.2 and absf(local.x) < 2.2 and stop.key in STREET_STATIONS:
		var exit := surface_point(stop.key)
		reset()
		game.teleport(exit)
	elif not paid and local.y > 3.2 and local.z > 19.1 and local.z < 23.0:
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
				if _is_in_train(local):
					onboard = stop.line
	else:
		var service: Dictionary = services[onboard]
		if service.remaining > 0 and not _is_in_train(service.train.to_local(game.player.global_position)):
			onboard = ""
		elif service.remaining > 0:
			current_station = service.stops[service.target_index]

func _is_in_train(local: Vector3) -> bool:
	return absf(local.x) < 29.7 and absf(local.z) < 1.31 and local.y > -.44 and local.y < 1.85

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
		permit: bool) -> void:
	var opening := Node3D.new()
	opening.position = Vector3(x, 0, z)
	parent.add_child(opening)
	for side in [-1.0, 1.0]:
		var leaf := _prefab(opening, asset, Vector3(.482*side,0,0))
		leaves.append([leaf, side])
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
			entry[0].position.x = (.482 + .98 * amount) * entry[1]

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
			mesh.set_surface_override_material(0, polished_granite)
	_solid(root_node, Vector3(0,-.14,2.56), Vector3(65,.28,7.48))
	_solid(root_node, Vector3(0,3.9,22.06), Vector3(31,.2,16.1))
	var ramp := _solid(root_node, Vector3(0,1.9,10.07), Vector3(4.08,.20,8.96))
	ramp.rotation.x = -atan2(4.0,8.0)
	for x in [-2.13, 2.13]:
		var handrail := _solid(root_node, Vector3(x,2.50,10.07), Vector3(.12,1.25,8.93))
		handrail.rotation.x = ramp.rotation.x
	for x in [-17.35,17.35]:
		_solid(root_node, Vector3(x,1.95,6.2), Vector3(30.3,3.9,.20))
	for x in [-32.5,32.5]:
		_solid(root_node, Vector3(x,1.95,2.52), Vector3(.25,3.9,7.35))
	for x in [-15.54,15.54]:
		for section in [Vector2(18.35,8.7), Vector2(28.8,2.4)]:
			_solid(root_node, Vector3(x,5.9,section.x), Vector3(.24,3.8,section.y))
	for x in [-8.8,8.8]:
		_solid(root_node, Vector3(x,5.91,13.9), Vector3(13.4,3.82,.18))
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
	for x in range(-30,31,5):
		_make_doors(root_node,"screen"+line, x, -1.18, screens, true)
	for x in range(-33,33,5):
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
	if key in STREET_STATIONS:
		_panel(root_node, game.bi("出站  %s号口  ↑" % meta.exit.ref, "Exit %s  ↑" % meta.exit.ref),
			Vector3(0,6.27,29.95), Vector2(4.35,.45),Color("#293634"), PI)
	if can_transfer:
		var other: String = meta.lines[0] if meta.lines[1] == line else meta.lines[1]
		_panel(root_node, game.bi("换乘 %s号线  →" % other,"Transfer to Line %s  →" % other),
			Vector3(15.38,6.73,25.16), Vector2(4.5,.45),LINE_COLOR[other].darkened(.34), -PI/2)
	_panel(root_node, game.bi("自动售票", "Tickets"), Vector3(-9,6.02,27.94),Vector2(2.75,.33), tint, PI)
	_panel(root_node, game.bi("安检", "Security"), Vector3(3.35,6.13,23.74),Vector2(1.30,.26), tint)
	_panel(root_node, game.bi("乘客服务中心", "Passenger service"), Vector3(8,6.59,26.9),Vector2(3.34,.31), tint, PI)
	for x in [-21,-8,8,21]:
		_light(root_node,Vector3(x,3.25,2.7), Color("#eef5ff"), .74, 9.1)
	for x in [-10.0,0.0,10.0]:
		_light(root_node,Vector3(x,7.0,22.7), Color("#fff3dd"), .82, 10.1)
	var info := _panel(root_node,"",Vector3(0,2.75,4.5),Vector2(4.0,.39),Color("#20282a"),PI)
	stations[key+line] = {"root":root_node,"screens":screens,"gate":gate,"gate_collision":gate_block.get_child(0),
		"transfer_collision":transfer_block.get_child(0) if can_transfer else gate_block.get_child(0),
		"key":key,"line":line,"index":index,"info":info}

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
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	var path_nodes: Array[Vector3] = []
	for i in stops.size():
		var p: Vector3 = stations[stops[i]+line].root.position + Vector3(0,0,TRACK_Z)
		# Keep the entire platform straight, then ease the track onto the next mapped stop.
		if i > 0:
			path_nodes.append(p-Vector3(44,0,0))
		path_nodes.append(p)
		if i < stops.size()-1:
			path_nodes.append(p+Vector3(44,0,0))
	for i in path_nodes.size():
		var p := path_nodes[i]
		var in_tangent := Vector3.LEFT * minf(90,p.distance_to(path_nodes[i-1])*.25) if i>0 else Vector3.ZERO
		var out_tangent := Vector3.RIGHT * minf(90,p.distance_to(path_nodes[i+1])*.25) if i<path_nodes.size()-1 else Vector3.ZERO
		curve.add_point(p,in_tangent,out_tangent)
	var offsets: Array[float] = []
	for stop: String in stops:
		offsets.append(curve.get_closest_offset(stations[stop+line].root.position + Vector3(0,0,TRACK_Z)))
	_build_tunnel(curve, offsets)
	var train := Node3D.new()
	train.name = "Train_Line"+line
	underground.add_child(train)
	var doors := []
	var fronts := []
	for car in [-20.0,0.0,20.0]:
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
	_make_doors(train,"door"+line, 30.0,1.365,doors,true)
	_make_doors(train,"door"+line, 30.0,-1.365,doors,false)
	for x in [-30.0,30.0]:
		var cab := _prefab(train,"nose"+line,Vector3(x,0,0))
		cab.rotation.y = PI if x<0.0 else 0.0
		_solid(train,Vector3(x,1.22,0),Vector3(.20,2.44,2.83), TRAIN_COLLISION)
	_solid(train,Vector3(0,-.14,0),Vector3(60,.28,2.8), TRAIN_COLLISION)
	_solid(train,Vector3(0,2.55,0),Vector3(60,.19,2.8), TRAIN_COLLISION)
	for x in [-18,0,18]:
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
	if stops.has(home) and STREET_LINES[home]==line:
		origin = stops.find(home)
	var dwell := DWELL
	if line == "14" and home == "lujiazui":
		origin = stops.size()-1
		dwell = 36.0
	var index := mini(origin+1,stops.size()-1) if origin == 0 else origin-1
	var offset := float(offsets[origin])
	var service := {"line":line,"curve":curve,"stops":stops,"offsets":offsets,"target_index":origin,
		"subsequent":index, "offset":offset,"remaining":dwell,"velocity":0.0,"train":train,
		"doors":doors,"audio":sound,"announcement":announcement,"displays":fronts,"door_amount":0.0,"info_clock":0.0}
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

func _build_tunnel(curve: Curve3D, offsets: Array[float]) -> void:
	var rows := [[],[],[],[],[],[]]
	var length := curve.get_baked_length()
	var count := ceili(length/8.0)
	for i in count:
		var d0 := i*length/count
		var d1 := (i+1)*length/count
		var center := (d0+d1)*.5
		var in_station := false
		for offset in offsets:
			if absf(center-offset)<32:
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
