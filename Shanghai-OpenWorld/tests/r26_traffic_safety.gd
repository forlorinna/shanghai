extends SceneTree

const GAME = preload("res://game/main.tscn")
const CAR = preload("res://assets/vehicles/vehicle.gd")
const ROVER = preload("res://assets/vehicles/rrs_l494_vehicle.gd")
var game: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	if not condition:
		print("R26 FAIL ",description)
		failures += 1

func _run() -> void:
	game = GAME.instantiate()
	root.add_child(game)
	game.settings.merge({"quality":0,"auto":false,"traffic":true,"traffic_density":1.0,"crowds":0.0},true)
	for attempt in range(30):
		seed(14260+attempt)
		game.settings.quality = attempt%3
		var selected: int = [CAR.RANGE_ROVER_SPORT,CAR.IONIQ_5,CAR.MODEL_3][attempt%3]
		game.begin("new",selected)
		var car: CharacterBody3D = game.cars[0]
		var start := car.position
		var max_traffic := 0
		var overlap_count := 0
		for frame in range(216):
			await physics_frame
			max_traffic = maxi(max_traffic,game.streets.traffic.size())
			for parked in game.cars:
				if _touches_traffic(parked):
					overlap_count += 1
		var found := _owners(game)
		check(not game.streets._on_travel_lane(Vector2(start.x,start.z),1.8,
			game.streets._roads_near(Vector2(start.x,start.z))),"startup bay outside AI lanes")
		check(max_traffic>0,"seed %d actually spawned traffic" % attempt)
		check(overlap_count==0 and car.integrity==100.0,"startup has no traffic impact")
		check(found.size()==1 and found[0].plate_text==ROVER.NUMBER,"world scene tree has one owner Rover")
		check(car.position.distance_to(start)<.25,"startup vehicle remains parked")
		print("R26 STARTUP ",attempt+1," seed=",14260+attempt," AI=",max_traffic,
			" collision=",overlap_count," rover=",found.size()," bay=",start)
	_queued_traffic()
	var original = game._owner_rover()
	game.summon(CAR.RANGE_ROVER_SPORT,true)
	game.summon(CAR.RANGE_ROVER_SPORT,true)
	check(game._owner_rover()==original and _owners(game).size()==1,"summon retains one physical instance")
	for district in [Vector3(-226,.1,-500),Vector3(-1360,.1,-600),Vector3(-1600,.1,-900),Vector3(-363,.1,96)]:
		game.teleport(district)
		for frame in range(36):
			await physics_frame
		check(_owners(game).size()==1 and game._owner_rover()==original,"district change retains unique instance")
		print("R26 DISTRICT ",district," rover=",_owners(game).size()," tiles=",game.world.loaded.size())
	print("R26_RESULT ",failures)
	quit(failures)

func _touches_traffic(parked: CharacterBody3D) -> bool:
	var shape := parked.get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = 8
	query.margin = .025
	if not parked.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return true
	for i in parked.get_slide_collision_count():
		var hit = parked.get_slide_collision(i).get_collider()
		if hit is CAR and hit.collision_layer==8:
			return true
	return false

func _owners(parent: Node) -> Array:
	var results := []
	for child in parent.get_children():
		if child is CAR and child.variant==CAR.RANGE_ROVER_SPORT:
			results.append(child)
		results.append_array(_owners(child))
	return results

func _queued_traffic() -> void:
	game.streets.reset_actors()
	# Bring the test to a straight mapped lane near the starter district.
	var feature: Dictionary = {}
	for candidate in game.streets._roads_near(Vector2(-226,-500)):
		var line: Curve2D = candidate.line
		var a := line.sample_baked(20.0)
		var b := line.sample_baked(50.0)
		if candidate.length>65.0 and a.distance_to(b)>29.8 and a.distance_to(Vector2(-226,-500))<175.0:
			feature = candidate
			break
	check(not feature.is_empty(),"mapped queue test lane found")
	if feature.is_empty():
		return
	var streets = game.streets
	var lead_pos: Vector2 = streets._lane_pose(feature,50.,1)[0]
	var taxi_pose: Array = streets._lane_pose(feature,20.,1)
	var origin: Vector2 = taxi_pose[0]
	var facing: Vector2 = taxi_pose[1]
	var yaw := atan2(-facing.x,-facing.y)
	var lead: CharacterBody3D = game.spawn_car(0,Vector3(lead_pos.x,.018,lead_pos.y),yaw)
	var taxi := CAR.new()
	taxi.create(game,3,Color.GOLD,true,true)
	taxi.position = Vector3(origin.x,.018,origin.y)
	taxi.rotation.y = yaw
	streets.add_child(taxi)
	var entry := {"feature":feature,"distance":20.,"heading":1,"pace":1.,"speed":12.,"node":taxi}
	var focus := Vector3(0,100,0)
	var impact := 0
	for i in range(480):
		streets._drive(entry,1./60.,focus,[taxi,lead])
		if taxi.position.distance_to(lead.position) <= (taxi.size.z+lead.size.z)*.5:
			impact += 1
	var gap: float = Vector2(taxi.position.x-lead.position.x,taxi.position.z-lead.position.z).length()-(taxi.size.z+lead.size.z)*.5
	check(taxi.speed < .2 and gap>=1.4 and gap<=3.8 and impact==0,"taxi brakes and holds behind stationary lead on a mapped road")
	var stopped := taxi.position
	lead.position += Vector3(0,30,0)
	for i in range(90):
		streets._drive(entry,1./60.,focus,[taxi])
	check(taxi.position.distance_to(stopped)>1.0,"taxi moves off when lane clears")
	print("R26 QUEUE standstill_gap=",gap," impact_frames=",impact," restart_m=",taxi.position.distance_to(stopped))
	var signaled := feature.duplicate()
	signaled.lights = [[40.0,0.0]]
	entry.feature = signaled
	entry.distance = 20.
	entry.speed = 12.
	entry.probe_time = 0.
	taxi.position = Vector3(origin.x,.018,origin.y)
	streets.light_clock = 13.0
	for i in range(480):
		streets._drive(entry,1./60.,focus,[taxi])
	check(taxi.speed<.20 and entry.distance<40.0-float(taxi.size.z)*.5,"red stops the taxi nose before the crossing")
	var red_distance: float = entry.distance
	streets.light_clock = 2.0
	for i in range(180):
		streets._drive(entry,1./60.,focus,[taxi])
	check(entry.distance>40.0,"taxi proceeds through the junction on green")
	print("R26 SIGNAL red_stop=",red_distance," green_progress=",entry.distance)
	taxi.queue_free()
