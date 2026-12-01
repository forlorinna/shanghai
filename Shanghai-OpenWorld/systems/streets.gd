extends Node3D

const A = preload("res://scripts/art.gd")
const Car = preload("res://assets/vehicles/vehicle.gd")
const Citizen = preload("res://assets/characters/citizen.gd")
const StreetPedestrian = preload("res://assets/characters/protagonist.gd")
const PREVIEW_ZONE := Rect2(-284, -562, 200, 200)
const AI_MODELS := [0, 0, 1, 2, 3, 3, 4, 5, Car.IONIQ_5, Car.MODEL_3]
const BRAKING := 7.0
const STOP_GAP := 1.65
const PAINT := [Color("#d4d7d0"), Color("#4d7491"), Color("#866d69"), Color("#637472"), Color("#383e47"), Color("#d3a741")]
var graph := AStar2D.new()
var point_ids: Dictionary = {}
var point_cells: Dictionary = {}
var index_grid: Dictionary = {}
var track_entries: Dictionary = {}
var tracks: Array[Dictionary] = []
var sidewalks: Array[Dictionary] = []
var traffic: Array[Dictionary] = []
var people: Array[Dictionary] = []
var detectives: Array[Dictionary] = []
var game
var bridge: Node3D
var build_clock := 0.0
var light_clock := 0.0
var signals: Array = []
var active_signals: Dictionary = {}
var signals_clock := 0.0
var crowd_target := 0
var parked_clearance := BoxShape3D.new()
var road_obstacle_probe := BoxShape3D.new()
const Env = preload("res://systems/environment_controls.gd")

func district(at: Vector3) -> String:
	if at.x < -1000.0:
		return "bund"
	if at.x < -135.0 and at.z < -345.0:
		return "pudong"
	return "office"

func population(at: Vector3) -> int:
	var climate = game.climate
	var setup: Dictionary = climate.controls
	var area := district(at)
	var base_count: int = [5,8,11,14,15,16][game.quality]
	var regional: float = setup.crowd_bund if area=="bund" else (setup.crowd_pudong if area=="pudong" else 1.)
	var mode_weight: float = [1.,.21,0.][setup.crowd_mode]
	var factors := Env.visitor_factor(climate.hour,area,climate.weather,int(setup.day_type))
	return clampi(roundi(base_count*factors*regional*mode_weight*float(game.settings.crowds)),0,36)

func crowd_counts(at: Vector3, camera: Camera3D) -> Dictionary:
	var nearby := 0
	var in_view := 0
	for entry in people:
		var position: Vector3 = entry.node.global_position+Vector3.UP
		if position.distance_to(at) < 160.0:
			nearby += 1
			if camera.is_position_in_frustum(position):
				in_view += 1
	return {"target":crowd_target,"active_local":nearby,"in_camera_frustum":in_view,"simulated":people.size()}

var signal_glow := [
	A.material(Color("#fa594a"), 0.0, 0.55, true),
	A.material(Color("#ffc572"), 0.0, 0.55, true),
	A.material(Color("#78e4af"), 0.0, 0.55, true),
]
var signal_housing := A.material(Color("#334349"))
var signal_dark := A.material(Color("#202b2a"))

func build(context, rows: Array, walking: Array) -> void:
	game = context
	signals = game.world.data.get("signals", [])
	for row in rows:
		var points := _coords(row[3])
		if points.size() < 2:
			continue
		for i in range(1, points.size()):
			var a := _graph_point(points[i - 1])
			var b := _graph_point(points[i])
			if a != b:
				graph.connect_points(a, b, not bool(row[2]))
		var roundabout: bool = row.size() > 5 and row[5].get("junction", "") == "roundabout"
		if not str(row[4]).ends_with("_link") and row[4] not in ["service", "motorway"]:
			_add_track(tracks, points, minf(2.5, float(row[1]) * 0.24), bool(row[2]), roundabout)
	var ways: Array = game.world.transport.bridge_ways
	bridge = game.world.landmarks.get_node_or_null("bridge")
	var bridge_points := _coords(ways[0].local_xz)
	var south := _coords(ways[1].local_xz)
	var north := _coords(ways[2].local_xz)
	_add_track(tracks,PackedVector2Array([south[0],bridge_points[0],bridge_points[1],north[1]]),2.4,false)
	for link in [[south[0],bridge_points[0]],[bridge_points[0],bridge_points[1]],[bridge_points[1],north[1]]]:
		var start := _graph_point(link[0])
		var finish := _graph_point(link[1])
		if not graph.are_points_connected(start,finish):
			graph.connect_points(start,finish,true)
	for row in walking:
		_add_track(sidewalks, _coords(row[3]), 0.0, false)

func _graph_point(p: Vector2) -> int:
	if point_ids.has(p):
		return point_ids[p]
	var ix := graph.get_available_point_id()
	point_ids[p] = ix
	graph.add_point(ix, p)
	var cell := Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))
	if not point_cells.has(cell):
		point_cells[cell] = []
	point_cells[cell].append(ix)
	return ix

func _coords(rows: Array) -> PackedVector2Array:
	var coords := PackedVector2Array()
	for row in rows:
		coords.append(Vector2(row[0], row[1]))
	return coords

func _add_track(target: Array[Dictionary], points: PackedVector2Array, offset: float, oneway: bool, roundabout := false) -> void:
	var line := Curve2D.new()
	line.bake_interval = 4.0
	for p in points:
		line.add_point(p)
	var length := line.get_baked_length()
	if length < (0.5 if roundabout else (20.0 if offset > 0 else 12.0)):
		return
	var feature := {"line":line, "length":length, "offset":offset, "oneway":oneway, "roundabout":roundabout, "lights":[]}
	if offset > 0 and not roundabout:
		var gate_a := line.get_point_position(0)
		var gate_b := line.get_point_position(line.point_count - 1)
		for row in signals:
			var at := Vector2(row[0], row[1])
			if minf(gate_a.distance_to(at), gate_b.distance_to(at)) < 11.0:
				var along := line.get_closest_offset(at)
				if line.sample_baked(along).distance_to(at) < 6.4:
					feature.lights.append([along, row[2]])
	if offset > 0:
		_register_track_entry(points[0], feature, 1)
		if not oneway:
			_register_track_entry(points[-1], feature, -1)
		# A mapped junction stub can connect traffic but must not be a spawn site.
		if length < 20:
			return
		var mid := line.sample_baked(length * 0.5)
		var tile := Vector2i(floori(mid.x / 256), floori(mid.y / 256))
		if not index_grid.has(tile):
			index_grid[tile] = []
		index_grid[tile].append(feature)
	target.append(feature)

func _register_track_entry(point: Vector2, feature: Dictionary, direction: int) -> void:
	if not track_entries.has(point):
		track_entries[point] = []
	track_entries[point].append([feature, direction])

func _route_candidates(at: Vector2) -> Array:
	var center := Vector2i(floori(at.x / 64.0), floori(at.y / 64.0))
	var choices: Array = []
	for x in range(-1, 2):
		for z in range(-1, 2):
			for point in point_cells.get(center + Vector2i(x, z), []):
				choices.append([at.distance_squared_to(graph.get_point_position(point)), point])
	choices.sort_custom(func(a, b): return a[0] < b[0])
	return choices.slice(0, 9) if not choices.is_empty() else [[0.0, graph.get_closest_point(at)]]

func route(a: Vector3, b: Vector3) -> PackedVector2Array:
	var start := Vector2(a.x, a.z)
	var finish := Vector2(b.x, b.z)
	if graph.get_point_count() == 0:
		return PackedVector2Array()
	var starts := _route_candidates(start)
	var ends := _route_candidates(finish)
	# Endpoints at junctions may only admit traffic in one direction.
	var options: Array = []
	for s in starts:
		for e in ends:
			options.append([s[0] + e[0], s[1], e[1]])
	options.sort_custom(func(left, right): return left[0] < right[0])
	for index in mini(48, options.size()):
		var option: Array = options[index]
		var route_points := graph.get_point_path(option[1], option[2])
		if route_points.is_empty():
			continue
		route_points.insert(0, start)
		route_points.append(finish)
		return route_points
	return PackedVector2Array()

func spawn_space(at: Vector3) -> Dictionary:
	var center := Vector2(at.x, at.z)
	var nearest := graph.get_point_position(graph.get_closest_point(center))
	var best := {"pos": Vector3(nearest.x, 0.10, nearest.y), "yaw":0.0}
	var dist := INF
	for tile in range(-1, 2):
		for j in range(-1, 2):
			var cell := Vector2i(floori(at.x / 256), floori(at.z / 256)) + Vector2i(tile, j)
			for road in index_grid.get(cell, []):
				var line: Curve2D = road.line
				var path_off := clampf(line.get_closest_offset(center), 4.0, float(road.length) - 4.0)
				var p := line.sample_baked(path_off)
				var look := p.direction_to(line.sample_baked(path_off + 2.0))
				var side := Vector2(-look.y, look.x) * float(road.offset)
				p += side
				var proximity := p.distance_squared_to(center)
				if proximity < dist:
					dist = proximity
					best = {"pos":Vector3(p.x, 0.08, p.y), "yaw":atan2(-look.x, -look.y)}
	return best

func reset_actors() -> void:
	for actors in [traffic, people, detectives]:
		for entry in actors:
			remove_child(entry.node)
			entry.node.queue_free()
		actors.clear()
	build_clock = 0.0
	light_clock = 0.0

func _roads_near(at: Vector2) -> Array:
	var roads: Array = []
	var cell := Vector2i(floori(at.x / 256.0), floori(at.y / 256.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			roads.append_array(index_grid.get(cell + Vector2i(i,j), []))
	return roads

func _on_travel_lane(at: Vector2, half_diagonal: float, roads: Array) -> bool:
	for road: Dictionary in roads:
		var line: Curve2D = road.line
		if line.get_closest_point(at).distance_to(at) < float(road.offset) + 1.85 + half_diagonal:
			return true
	return false

func parking_space(at: Vector3, model: int) -> Dictionary:
	var roadside := spawn_space(at)
	var forward := -Vector2(sin(roadside.yaw),cos(roadside.yaw))
	var side := Vector2(-forward.y,forward.x)
	var near := Vector2(roadside.pos.x,roadside.pos.z)
	var roads := _roads_near(near)
	var dims: Vector3 = Car.SIZES[model]
	var radius := Vector2(dims.x,dims.z).length() * .5
	for across in [5.,7.,9.5,12.,15.,19.,24.,30.]:
		for along in [0.,6.,-6.,12.,-12.,20.,-20.,32.,-32.,48.,-48.]:
			for sign in [1.,-1.]:
				var pos: Vector2 = near + forward * along + side * float(across) * float(sign)
				if _on_travel_lane(pos, radius, roads):
					continue
				var base := Vector3(pos.x,.12,pos.y)
				if game.world.is_water(base) or not game.world.in_bounds(base):
					continue
				if not _vehicle_space_free(base, float(roadside.yaw), dims, 1.0):
					continue
				var walk := base + Vector3(side.x,0,side.y) * (dims.x*.5 + 1.0) * float(sign)
				return {"pos":base, "yaw":roadside.yaw, "walk":walk}
	return {}

func _vehicle_space_free(at: Vector3, yaw: float, dims: Vector3, margin: float) -> bool:
	var radius := Vector2(dims.x,dims.z).length()*.5 + margin
	for other in _vehicles():
		var distance := Vector2(at.x-other.position.x,at.z-other.position.z).length()
		var other_size: Vector3 = other.size
		if absf(at.y-other.position.y)<2.4 and distance<radius+Vector2(other_size.x,other_size.z).length()*.5:
			return false
	parked_clearance.size = Vector3(dims.x + .22, maxf(.85,dims.y*.63), dims.z + .3)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = parked_clearance
	query.transform = Transform3D(Basis(Vector3.UP,yaw),at + Vector3.UP*(parked_clearance.size.y*.5+.21))
	query.collision_mask = 1 | 4 | 8
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _vehicles() -> Array:
	var all: Array = game.cars.duplicate()
	for group in [traffic,detectives]:
		for entry in group:
			all.append(entry.node)
	return all

func _lane_pose(feature: Dictionary, distance: float, heading: int) -> Array:
	var line: Curve2D = feature.line
	var p := line.sample_baked(distance)
	var look := line.sample_baked(clampf(distance-1.4*heading,0.0,feature.length)).direction_to(
		line.sample_baked(clampf(distance+1.4*heading,0.0,feature.length)))
	return [p + Vector2(-look.y,look.x)*float(feature.offset), look]

func _traffic_space(entry: Dictionary, model: int, focus: Vector3) -> Dictionary:
	var lane := _lane_pose(entry.feature,entry.distance,entry.heading)
	var p: Vector2 = lane[0]
	var look: Vector2 = lane[1]
	var at := Vector3(p.x,_vehicle_ground(p),p.y)
	var yaw := atan2(-look.x,-look.y)
	if at.distance_squared_to(focus)<24.0*24.0 or game.world.is_water(at):
		return {}
	return {"at":at,"yaw":yaw} if _vehicle_space_free(at,yaw,Car.SIZES[model],3.0) else {}

func _near_track(at: Vector3, walk: bool, minimum: float) -> Dictionary:
	var center := Vector2(at.x, at.z)
	var target: Array = sidewalks if walk else _roads_near(center)
	if target.is_empty():
		return {}
	for attempt in 24:
		var feature := target.pick_random() as Dictionary
		var progress := clampf(feature.line.get_closest_offset(center) + randf_range(-115, 115), 0, feature.length)
		var end := feature.line.sample_baked(progress) as Vector2
		var distance := end.distance_to(center)
		if distance > minimum and distance < 205.0:
			return {"feature": feature, "distance": progress, "heading": 1 if feature.oneway or randf() > 0.5 else -1}
	return {}

func tick(delta: float, at: Vector3) -> void:
	light_clock = fposmod(light_clock + delta, 22.0)
	signals_clock += delta
	if signals_clock > 0.35:
		signals_clock = 0.0
		_update_signals(at)
	build_clock += delta
	var cars := roundi([5, 10, 15, 19, 19, 19][game.quality] * float(game.settings.traffic_density)) if game.settings.get("traffic", true) else 0
	var citizens := population(at)
	if game.climate.controls.crowd_mode == 2:
		cars = 0
	var commute := 1.14 if district(at)=="office" and (game.climate.hour<9.5 or game.climate.hour>17.0 and game.climate.hour<19.0) else .88
	cars = roundi(cars*commute*(1.0-game.climate.precipitation.y*.22-game.climate.precipitation.z*.32))
	if game.in_tunnel or game.on_ferry:
		cars = 0
		citizens = 0
	crowd_target = citizens
	if build_clock > 0.14:
		build_clock = 0.0
		_spawn(at, cars, false)
		_spawn(at, citizens, true)
		for i in range(detectives.size() - 1, -1, -1):
			if detectives[i].node.position.distance_to(at) > 235 or i >= game.wanted or game.in_tunnel or game.on_ferry:
				detectives[i].node.queue_free()
				detectives.remove_at(i)
		if detectives.size() < game.wanted and not game.in_tunnel and not game.on_ferry:
			var entry := _near_track(at, false, 75)
			if not entry.is_empty():
				var space := _traffic_space(entry,6,at)
				if not space.is_empty():
					var police := Car.new()
					police.create(game,6,Color("#b0c5d9"),true,true)
					police.position = space.at
					police.rotation.y = space.yaw
					add_child(police)
					detectives.append({"node":police, "speed":0.0, "route":route(police.position, at), "wp":1, "timer":1.5})
	var vehicles := _vehicles()
	for entry in traffic:
		_drive(entry, delta, at, vehicles)
	for entry in people:
		_walk(entry,delta,at)
	for entry in detectives:
		_pursue(entry, delta, at, vehicles)

func _spawn(at: Vector3, limit: int, walk: bool) -> void:
	var actors := people if walk else traffic
	for i in range(actors.size() - 1, -1, -1):
		if actors[i].node.position.distance_to(at) > 235:
			actors[i].node.queue_free()
			actors.remove_at(i)
	if actors.size() > limit:
		# Release one actor per spawn interval, preferring the most distant.
		var farthest := 0
		for i in range(1,actors.size()):
			if actors[i].node.position.distance_squared_to(at) > actors[farthest].node.position.distance_squared_to(at):
				farthest = i
		actors[farthest].node.queue_free()
		actors.remove_at(farthest)
	if actors.size() >= limit:
		return
	var entry := _near_track(at, walk, 19 if walk else 31)
	if entry.is_empty():
		return
	var p: Vector2 = entry.feature.line.sample_baked(entry.distance)
	var node: Node3D
	if walk:
		if game.world.is_water(Vector3(p.x,0,p.y)):
			return
		for actor in actors:
			if Vector2(actor.node.position.x, actor.node.position.z).distance_to(p) < 3.0:
				return
		if PREVIEW_ZONE.has_point(p):
			node = StreetPedestrian.new()
			node.build(randi() % 4, true)
		else:
			node = Citizen.new()
			node.build(randi() % 12)
		node.scale = Vector3.ONE * randf_range(0.91, 1.05)
		node.position = Vector3(p.x,.04,p.y)
	else:
		var model: int = AI_MODELS.pick_random()
		var space := _traffic_space(entry,model,at)
		if space.is_empty():
			return
		node = Car.new()
		node.create(game,model,PAINT.pick_random(),true,true)
		node.position = space.at
		node.rotation.y = space.yaw
	add_child(node)
	entry.node = node
	entry.speed = 0.0
	entry.pace = randf_range(0.88, 1.18)
	entry.pause = 0.0
	actors.append(entry)

func _walk(entry: Dictionary, delta: float, player: Vector3) -> void:
	var node: Node3D = entry.node
	var feature: Dictionary = entry.feature
	var lane := _lane_pose(feature,entry.distance,entry.heading)
	var p: Vector2 = lane[0]
	var look: Vector2 = lane[1]
	var direction := Vector3(look.x,0,look.y)
	var climate = game.climate
	var target: float = 1.8 * float(entry.pace) * (1.0-climate.precipitation.z*.18)
	for other in people:
		if other.node == node:
			continue
		var gap: Vector3 = other.node.position-node.position
		if gap.length_squared() < 2.4 and gap.dot(direction) > .12:
			target = minf(target,maxf(.24,(gap.length()-.36)*1.3))
	var to_player := player-node.position
	if to_player.length_squared()<2.25 and direction.dot(to_player.normalized())>.65:
		target = 0.0
	if entry.pause > 0:
		entry.pause -= delta
		target = 0.0
	else:
		var visitors: bool = district(node.position)!="office" and climate.hour >= 17.5 and climate.hour <= 22.5
		if randf() < delta*(.045 if visitors else .012)*(1.0-climate.precipitation.y*.60):
			entry.pause = randf_range(1.5,5.2 if visitors else 3.0)
	entry.speed = move_toward(entry.speed,target,delta*3.1)
	node.position = Vector3(p.x,.018,p.y)
	node.rotation.y = lerp_angle(node.rotation.y,atan2(-look.x,-look.y),1.0-exp(-delta*8.0))
	node.animate(delta,entry.speed,"ground")
	entry.distance = clampf(entry.distance+float(entry.speed)*int(entry.heading)*delta,0.,feature.length)
	if entry.distance==0.0 or entry.distance==feature.length:
		entry.heading = 1 if entry.distance==0.0 else -1

func _brake_target(car, speed: float, wanted: float, forward: Vector3, vehicles: Array, player: Vector3) -> float:
	var side := Vector3(-forward.z,0,forward.x)
	var stopping := 3.0 + speed*.9 + speed*speed/(BRAKING*2.0)
	var toward_player: Vector3 = player-car.position
	if game.driving == null and absf(toward_player.y)<2.0 and toward_player.dot(forward)>0.0 and absf(toward_player.dot(side))<car.size.x*.5+.65:
		var distance: float = toward_player.dot(forward)-car.size.z*.5
		wanted = minf(wanted,sqrt(2.0*BRAKING*maxf(0.0,distance-STOP_GAP-speed*.55)))
	for other in vehicles:
		if other == car or other.is_queued_for_deletion():
			continue
		var relative: Vector3 = other.position-car.position
		var along := relative.dot(forward)
		if absf(relative.y)>2.4 or along<=0.0 or along>stopping+16.0:
			continue
		var ahead: Vector3 = -other.basis.z
		var sideways: Vector3 = other.basis.x
		var projection := absf(ahead.dot(forward))*float(other.size.z) + absf(sideways.dot(forward))*float(other.size.x)
		var width := absf(ahead.dot(side))*float(other.size.z) + absf(sideways.dot(side))*float(other.size.x)
		if absf(relative.dot(side)) > (float(car.size.x)+width)*.5+.18:
			continue
		var gap := along-(float(car.size.z)+projection)*.5
		var lead: float = maxf(0.0,float(other.speed)*ahead.dot(forward))
		var room := gap-STOP_GAP-speed*.7
		wanted = minf(wanted,sqrt(maxf(0.0,lead*lead+2.0*BRAKING*room)))
	return wanted

func _road_braking_distance(car, forward: Vector3, speed: float) -> float:
	# A bumper-height sweep ignores the road surface and detects solid posts,
	# buildings and bridge fixtures before the physical body reaches them.
	var distance := maxf(8.0, speed*.75 + speed*speed/(BRAKING*2.0) + STOP_GAP + 2.0)
	var start: Vector3 = car.global_position + forward * float(car.size.z)*.48 + Vector3.UP*.72
	road_obstacle_probe.size = Vector3(float(car.size.x)*.92,.54,.24)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = road_obstacle_probe
	query.transform = Transform3D(Basis(Vector3.UP,atan2(-forward.x,-forward.z)),start)
	query.motion = forward * distance
	query.collision_mask = 1
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return result[0] * distance if result.size()>=2 and result[0]<.999 else INF

func _drive(entry: Dictionary, delta: float, player: Vector3, vehicles: Array) -> void:
	var car: CharacterBody3D = entry.node
	var feature: Dictionary = entry.feature
	var heading: int = entry.heading
	var remaining: float = feature.length-entry.distance if heading==1 else entry.distance
	var lane := _lane_pose(feature,entry.distance,heading)
	var look: Vector2 = lane[1]
	var forward := Vector3(look.x,0,look.y)
	var target := (8.0 if car.variant == 4 else 12.0)*float(entry.pace)
	target *= 1.0-game.climate.wetness*.25-game.climate.snow_depth*.23
	if remaining<14.0:
		target = minf(target,4.3 + remaining*.22)
	for crossing in feature.lights:
		var until := (float(crossing[0])-float(entry.distance))*heading
		# Cars already in the intersection clear it when the phase changes.
		if until>=float(car.size.z)*.5 and _signal_phase(crossing[1])!=2:
			var room := until-float(car.size.z)*.5-.55-float(entry.speed)*.5
			target = minf(target,sqrt(2.0*BRAKING*maxf(0.,room)))
	target = _brake_target(car,entry.speed,target,forward,vehicles,player)
	entry.probe_time = float(entry.get("probe_time",0.0))-delta
	if entry.probe_time<=0.0:
		entry.probe_time = .15
		entry.obstacle_at = car.position
		entry.obstacle_gap = _road_braking_distance(car,forward,entry.speed)
	var prior: float = entry.speed
	var room: float = entry.obstacle_gap-car.position.distance_to(entry.obstacle_at)-STOP_GAP-prior*.55
	target = minf(target,sqrt(2.0*BRAKING*maxf(0.0,room)))
	entry.speed = move_toward(prior,target,delta*(BRAKING if target<prior else 2.6))
	var progress := clampf(float(entry.distance)+entry.speed*heading*delta,0.,feature.length)
	var point: Vector2 = _lane_pose(feature,progress,heading)[0]
	var desired := Vector3(point.x,_vehicle_ground(point),point.y)
	var offset := desired-car.position
	# Move through the physical world. A connecting track can start laterally
	# from the current lane, so also bound that transition by driving speed.
	var travel := offset.limit_length(float(entry.speed)*delta)
	var impact := car.move_and_collide(travel,false,.001)
	if impact:
		entry.speed = 0.0
	elif car.position.distance_squared_to(desired)<.04:
		entry.distance = progress
	car.speed = entry.speed
	car.rotation.y = lerp_angle(car.rotation.y,atan2(-look.x,-look.y),1.0-exp(-delta*6.0))
	car.animate_wheels(delta,entry.speed)
	car._lights(target<prior-.4 or target<.12,false,false)
	if remaining<.02 and entry.speed>.1 and car.position.distance_squared_to(desired)<.04:
		if not _advance(entry,point,look):
			entry.heading *= -1

func _vehicle_ground(point: Vector2) -> float:
	var default_height := .018
	if not is_instance_valid(bridge):
		return default_height
	var local := bridge.to_local(Vector3(point.x,0,point.y))
	if absf(local.x)>9.0 or absf(local.z)>85.0:
		return default_height
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x,12,point.y),
		Vector3(point.x,-1,point.y),1)
	var hit := bridge.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.name == "ContinuousDeck":
		return float(hit.position.y)+default_height
	return default_height

func _advance(entry: Dictionary, p: Vector2, previous: Vector2) -> bool:
	var from_line: Curve2D = entry.feature.line
	var terminal := from_line.get_point_position(from_line.point_count - 1 if entry.heading == 1 else 0)
	var exact: Array = []
	for item in track_entries.get(terminal, []):
		var candidate: Dictionary = item[0]
		if candidate == entry.feature or not (entry.feature.roundabout or candidate.roundabout):
			continue
		var heading: int = item[1]
		var line: Curve2D = candidate.line
		var start := line.get_point_position(0 if heading == 1 else line.point_count - 1)
		var reach := minf(4.0, candidate.length)
		var ahead := start.direction_to(line.sample_baked(reach if heading == 1 else candidate.length - reach))
		if previous.dot(ahead) >= -0.65:
			exact.append(item)
	if not exact.is_empty():
		var link: Array = exact.pick_random()
		entry.feature = link[0]
		entry.heading = link[1]
		entry.distance = 0.0 if entry.heading == 1 else entry.feature.length
		return true
	if entry.feature.roundabout:
		return false
	var tile := Vector2i(floori(p.x / 256), floori(p.y / 256))
	for candidate in index_grid.get(tile, []):
		if candidate == entry.feature or candidate.roundabout:
			continue
		var line: Curve2D = candidate.line
		for heading in ([1] if candidate.oneway else [1, -1]):
			var begin: Vector2 = line.sample_baked(0 if heading == 1 else candidate.length)
			if begin.distance_to(p) > float(candidate.offset) + float(entry.feature.offset) + 2.4:
				continue
			var ahead := begin.direction_to(line.sample_baked(4.0 if heading == 1 else float(candidate.length) - 4.0))
			if previous.dot(ahead) < -0.65:
				continue
			entry.feature = candidate
			entry.heading = heading
			entry.distance = 0.0 if heading == 1 else candidate.length
			return true
	return false

func _pursue(entry: Dictionary, delta: float, player: Vector3, vehicles: Array) -> void:
	var node: Node3D = entry.node
	var route_points: PackedVector2Array = entry.route
	var here := Vector2(node.position.x, node.position.z)
	var to_player := player.distance_to(node.position)
	entry.timer -= delta
	if (entry.timer <= 0 or entry.wp >= route_points.size()) and to_player > 10:
		entry.timer = 2.7
		entry.route = route(node.position, player)
		entry.wp = mini(1, entry.route.size())
		route_points = entry.route
	if entry.wp >= route_points.size():
		return
	var wp := route_points[entry.wp]
	var heading := here.direction_to(wp)
	var dist := here.distance_to(wp)
	if dist < 3.4:
		entry.wp += 1
	var speed := 0.0 if to_player < 10 else minf(19, dist * 2.3 + 4)
	speed = _brake_target(node,entry.speed,speed,Vector3(heading.x,0,heading.y),vehicles,player)
	entry.speed = move_toward(entry.speed,speed,delta*BRAKING)
	node.rotation.y = lerp_angle(node.rotation.y, atan2(-heading.x, -heading.y), 1.0 - exp(-delta * 4.5))
	var move := Vector3(heading.x, 0, heading.y) * minf(dist, entry.speed * delta)
	if not game.world.is_water(node.position + move) and node.move_and_collide(move,false,.001):
		entry.speed = 0.0
	node.speed = entry.speed
	node.animate_wheels(delta, entry.speed)
	node._lights(to_player < 10, true, true)

func nearby_police(at: Vector3) -> float:
	var result := INF
	for entry in detectives:
		result = minf(result, at.distance_to(entry.node.position))
	return result

func _signal_phase(yaw: float) -> int:
	var phase := fposmod(light_clock + (11.0 if absf(sin(yaw)) > 0.707 else 0.0), 22.0)
	return 2 if phase < 8.5 else (1 if phase < 10.0 else 0)

func _update_signals(at: Vector3) -> void:
	var player := Vector2(at.x, at.z)
	for index in active_signals.keys():
		var row: Array = signals[index]
		if player.distance_squared_to(Vector2(row[0], row[1])) > 370 * 370:
			active_signals[index][0].queue_free()
			active_signals.erase(index)
	for i in signals.size():
		var row: Array = signals[i]
		if not active_signals.has(i) and active_signals.size() < 32 and player.distance_squared_to(Vector2(row[0], row[1])) < 304 * 304:
			var pole := Node3D.new()
			var offset := Basis(Vector3.UP, row[2]).x * (float(row[3]) * 0.5 + 0.65)
			pole.position = Vector3(row[0], 0, row[1]) + offset
			pole.rotation.y = row[2]
			add_child(pole)
			A.cylinder(pole, Vector3(0, 2.25, 0), 4.5, 0.085, 0.063, signal_housing, 8)
			A.box(pole, Vector3(0.17, 4.15, 0), Vector3(0.48, 0.85, 0.29), signal_housing)
			var lamps: Array = []
			for j in 3:
				lamps.append(A.sphere(pole, Vector3(0.17, 4.42 - float(j) * 0.25, 0.16), Vector3(0.19, 0.19, 0.075), signal_dark, 8))
			active_signals[i] = [pole, lamps]
		if active_signals.has(i):
			var phase := _signal_phase(row[2])
			for j in 3:
				active_signals[i][1][j].material_override = signal_glow[j] if j == phase else signal_dark

func cull_for_altitude() -> void:
	for actors in [traffic, people, detectives]:
		for actor in actors:
			if is_instance_valid(actor.node):
				actor.node.queue_free()
		actors.clear()
