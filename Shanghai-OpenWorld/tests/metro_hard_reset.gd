extends SceneTree
## Drives the normal touch movement and interaction paths in Godot. Pass 2, 14 or 10 after --.
const Game = preload("res://game/main.tscn")
var game
var metro
var frames := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var line := "2"
	for candidate in ["14", "10"]:
		if candidate in args:
			line = candidate
	var initial_stop := "nanjing" if line == "10" else "lujiazui"
	var destination := "nanjing" if line == "2" else "yuyuan"
	game = Game.instantiate()
	root.add_child(game)
	metro = game.metro
	game.settings.auto = false
	game.settings.quality = 1 if DisplayServer.get_name() != "headless" else 0
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	var entry_id := initial_stop
	for candidate in ["lujiazui14","nanjing","yuyuan","pudong","tiantong","pudong14"]:
		if "return-approach" in args and candidate in args:
			entry_id = candidate
	var route: Dictionary = metro.public_access[entry_id]
	var access: Node3D = route.ramp
	var record_street := "street-recording" in args
	game.teleport(access.to_global(Vector3(0,0,-5.5)) if record_street else route.mouth)
	if not _check(game.world.in_bounds(route.mouth),"surveyed or referenced entrance is playable from the city"):
		quit(1)
		return
	game.camera_mode = 1
	var forward := access.global_basis.z
	game.yaw = atan2(-forward.x,-forward.z) if record_street else -.4
	game.pitch = .08 if record_street else .14
	if "street-seam" in args and entry_id=="tiantong":
		if not await _walk_tiantong_street(access):
			quit(1)
			return
	await _wait(12)
	await _capture("surface-entry")
	game.interact()
	if not _check(not metro.active(),"interact at surface keeps player outside"):
		quit(1)
		return
	var landing: Vector3 = route.landing
	var turn: Vector3 = route.turn
	var entry: Vector3 = route.doorway + Vector3.FORWARD*1.1
	var approach_start: Vector3 = access.to_global(Vector3(0,-4.5*float(route.drop)/float(route.ramp_length),4.5))
	if not await _walk(approach_start,"walk through street opening and descend") or not metro.active():
		quit(1)
		return
	await _capture("surface-stair")
	if not await _walk_approach(route,approach_start,false) \
			or not await _walk(turn,"take the physical connecting landing",.22) \
			or not await _walk(entry,"walk through physical concourse doorway"):
		quit(1)
		return
	if "return-approach" in args:
		await _capture(entry_id+"-concourse")
		var ok := await _walk_to_street(route)
		await _capture(entry_id+"-returned")
		print("METRO_ROUNDTRIP ",entry_id," frames ",frames," failures ",failures)
		quit(0 if ok else 1)
		return
	await _wait(6)
	await _capture(initial_stop+"-line2-hall")
	var l2: Node3D = metro.stations[initial_stop+"2"].root
	var hall: Node3D = l2
	if not await _walk(l2.to_global(Vector3(.67,4.03,20.65)),"security to L2 gate"):
		quit(1)
		return
	game.money = 1
	game.interact()
	_check(not metro.paid and game.money == 1,"insufficient fare leaves gate closed")
	game.money = 250
	game.interact()
	_check(metro.paid and game.money == 247,"fare unlocks physical gate and charges once")
	await _wait(5)
	if line != "2":
		var target_hall: Node3D = metro.stations[initial_stop+line].root
		if not await _transfer(l2,target_hall,initial_stop):
			quit(1)
			return
		hall = target_hall
		_capture(initial_stop+"-line"+line+"-hall")
	var waypoints := [Vector3(.67,4.03,17.75),Vector3(0,4.03,14.48),
		Vector3(0,0,5.65),Vector3(0,0,.18)]
	for point: Vector3 in waypoints:
		if not await _walk(hall.to_global(point),"to platform"):
			quit(1)
			return
	await _capture(initial_stop+"-line"+line+"-platform")
	if "approach" in args:
		print("METRO_RESULT approach-only frames ",frames," failures ",failures)
		quit(1 if failures else 0)
		return
	var service: Dictionary = metro.services[line]
	var wait_time := 0
	# The onboard path starts only after train and screen doors are open.
	while not (metro._stopped_at(service,initial_stop) and service.stops[service.subsequent]==destination) and wait_time<14700:
		await _wait(10)
		wait_time += 10
	if not _check(metro._stopped_at(service,initial_stop),"train physically reached %s and both doors opened" % initial_stop):
		quit(1)
		return
	var train: Node3D = service.train
	var cars := 0
	for model in train.get_children():
		if str(model.scene_file_path).ends_with("car"+line+".glb"):
			cars += 1
	_check(cars == (3 if line=="10" else 8),"rolling stock has %d rendered carriages" % cars)
	if not await _walk(train.to_global(Vector3(0,0,.05)),"walk through train doorway"):
		quit(1)
		return
	_check(metro.boarding() and not game.player.driven,"boarding by movement leaves ordinary character controls active")
	game.yaw = -PI/2.0
	game.pitch = -.06
	await _wait(4)
	_capture("line"+line+"-car")
	if line != "10":
		await _wait(240)
		_check(service.riders.any(func(rider): return rider.phase=="riding" and rider.node.get_parent()==train),
			"NPC walked through the doorway and is now a passenger of the train")
	if service.remaining > 4.0:
		await _walk(train.to_global(Vector3(1.7,0,.03)),"move freely down the carriage aisle")
		await _walk(train.to_global(Vector3(0,0,.03)),"return to the boarding doorway")
	game.yaw = -PI/2.0
	game.pitch = -.06
	var start: Vector3 = train.position
	var midpoint := false
	var check_aisle_in_motion := "motion" in args
	var elapsed := 0
	var last_position := start
	var largest_frame_step := 0.0
	while not metro._stopped_at(service,destination) and elapsed<9600:
		await _wait(1)
		if not is_instance_valid(train):
			print("TRAIN SESSION RESET ",elapsed," player ",game.player.position)
			quit(1)
			return
		largest_frame_step = maxf(largest_frame_step,train.position.distance_to(last_position))
		last_position = train.position
		if check_aisle_in_motion and service.velocity > 11.0:
			check_aisle_in_motion = false
			await _walk_moving_aisle(train,2.0)
			await _walk_moving_aisle(train,0.0)
			last_position = train.position
		if not midpoint and train.position.distance_to(start)>450.0:
			midpoint = true
			game.yaw = PI
			game.pitch = 0.0
			_capture("line"+line+"-tunnel")
		elapsed += 1
	if not _check(metro._stopped_at(service,destination) and midpoint and largest_frame_step<.55,
			"continuous train displacement to %s, largest tick %.3f m" % [destination,largest_frame_step]):
		quit(1)
		return
	var destination_root: Node3D = metro.stations[destination+line].root
	var local: Vector3 = train.to_local(game.player.global_position)
	_check(absf(local.z)<.50 and local.y>-.2,"passenger remains on the floor of the moving carriage")
	_capture("line"+line+"-arrived")
	if line != "10":
		await _wait(270)
		_check(service.riders.any(func(rider): return rider.phase=="waiting" and rider.station==destination),
			"NPC completed alighting and reached the destination platform")
	for point: Vector3 in [Vector3(0,0,.48),Vector3(0,0,5.62),Vector3(0,4,14.5),
		Vector3(.67,4,17.7),Vector3(.67,4,21.3),Vector3(0,4,28.45)]:
		if not await _walk(destination_root.to_global(point),"walk out at "+destination):
			quit(1)
			return
	_check(not metro.boarding() and game.money==247,"walked off and no second charge")
	if line!=metro.STREET_LINES[destination]:
		var main_hall: Node3D = metro.stations[destination+metro.STREET_LINES[destination]].root
		if not await _transfer(destination_root,main_hall,destination):
			quit(1)
			return
		if not await _walk(main_hall.to_global(Vector3(0,4,28.45)),"walk to the public exit"):
			quit(1)
			return
	if not await _walk_to_street(metro.public_access[destination]):
		quit(1)
		return
	await _wait(40)
	_capture("line"+line+"-surface-exit")
	print("METRO_RESULT line ",line, " frames ",frames," failures ",failures)
	quit(1 if failures else 0)

func _walk_tiantong_street(access: Node3D) -> bool:
	# Tiantong Road OSM centerline reaches across the original map edge.
	game.teleport(Vector3(-1700.3,.15,-1188.77))
	await _wait(12)
	var waypoints := [Vector2(-1709.68,-1182.29),Vector2(-1720.56,-1173.71),
		Vector2(-1730.37,-1165.23),Vector2(-1747.91,-1151.99),Vector2(-1770.56,-1133.21),
		Vector2(-1780.95,-1125.05),Vector2(-1792.29,-1119.02),Vector2(-1802.18,-1116.40),
		Vector2(-1822.43,-1115.84),Vector2(-1834.58,-1114.64),Vector2(-1845.64,-1111.96),
		Vector2(-1853.6,-1108.93)]
	for at: Vector2 in waypoints:
		if not await _walk(Vector3(at.x,.04,at.y),"continuous Tiantong street",.5):
			return false
	return await _walk(access.to_global(Vector3(0,0,-5.5)),"approach from the mapped street",.3)


func _walk_to_street(route: Dictionary) -> bool:
	var access: Node3D = route.ramp
	var outside := access.to_global(Vector3(0,0,-1.5))
	var ramp_bottom: Vector3 = access.to_global(Vector3(0,-route.drop,route.ramp_length))
	return await _walk(route.turn,"walk back through the concourse doorway",.22) \
		and await _walk(route.landing,"walk back through the connecting landing",.22) \
		and await _walk_approach(route,ramp_bottom,true) \
		and await _walk(outside,"walk up onto the street") \
		and _check(not metro.active(),"restored outdoor state on foot")

func _walk_approach(route: Dictionary, start: Vector3, leaving: bool) -> bool:
	var access: Node3D = route.ramp
	var landing: Vector3 = route.landing
	var ramp: float = route.ramp_length
	var ramp_bottom := access.to_global(Vector3(0,-route.drop,ramp))
	if not leaving and start.distance_to(ramp_bottom)>2 and not await _walk(ramp_bottom,"walk down the ramp",.26):
		return false
	var junction: Vector3 = route.junction
	if not leaving and junction.distance_to(ramp_bottom) > 1.0:
		if not await _walk(junction,"walk across the level ramp landing",.25):
			return false
	var a: Vector3 = landing if leaving else junction
	var b: Vector3 = junction if leaving else landing
	var sections := ceili(a.distance_to(b)/10.0)
	for i in range(1,sections+1):
		if not await _walk(a.lerp(b,float(i)/sections),"walk the gallery",.25):
			return false
	if leaving and junction.distance_to(ramp_bottom) > 1.0:
		return await _walk(ramp_bottom,"walk to the foot of the street stairs",.25)
	return true

func _transfer(initial: Node3D, target: Node3D, key: String) -> bool:
	var a := initial.to_global(Vector3(15.45,4.007,25.15))
	var d := target.to_global(Vector3(15.45,4.007,25.15))
	var x := maxf(a.x,d.x)+23.0
	var b := Vector3(x,a.y,a.z)
	var c := Vector3(x,d.y,d.z)
	var points := [initial.to_global(Vector3(.67,4.03,25.15)), a, b, b.lerp(c,.5), c,
		d, target.to_global(Vector3(.67,4.03,25.15))]
	for index in points.size():
		if not await _walk(points[index],"walking transfer %s" % index, .29):
			return false
		if index==3:
			_capture(key+"-transfer-gallery")
	return _check(metro.paid and game.money==247,"arrived at the other hall on foot inside the paid area")

func _walk(target: Vector3, title: String, threshold := .28) -> bool:
	var max_frames := ceili(game.player.global_position.distance_to(target) / 2.5 * 60.0)+180
	var last := Vector2.ZERO
	for count in max_frames:
		var movement: Vector3 = target-game.player.global_position
		var flat := Vector2(movement.x,movement.z)
		if flat.length()<threshold:
			game.touch_vector = Vector2.ZERO
			await _wait(2)
			return _check(absf(game.player.global_position.y-target.y)<.78, title)
		if flat.length()>.42 or last.length_squared()<.001:
			last = flat
			game.yaw = atan2(-last.x,-last.y)
		game.touch_vector = Vector2(0,-clampf(flat.length()*2.4,.25,1.0))
		var before: Vector3 = game.player.global_position
		await _wait(1)
		if game.player.global_position.distance_to(before)>1.0:
			game.touch_vector = Vector2.ZERO
			return _check(false,title+" contains a world-space jump")
	var probe := KinematicCollision3D.new()
	var expected: Vector3 = Basis(Vector3.UP,game.yaw)*Vector3(0,0,-1)
	var blocked: bool = game.player.test_move(game.player.global_transform,expected*.4,probe)
	print("WALK_MOTION ",game.motion()," actual ",game.player.get_real_velocity()," expected ",expected,
		" blocker ",probe.get_collider()," ",blocked," position ",game.player.global_position)
	var obstruction := probe.get_collider() as Node3D
	if obstruction:
		print("WALK_BLOCKER ",obstruction.get_path()," ",obstruction.global_position," normal ",probe.get_normal())
	game.touch_vector = Vector2.ZERO
	for i in game.player.get_slide_collision_count():
		var contact: KinematicCollision3D = game.player.get_slide_collision(i)
		var obstacle := contact.get_collider() as Node3D
		if obstacle:
			print("WALK_CONTACT ",obstacle.get_path()," ",obstacle.global_position," normal ",contact.get_normal())
	return _check(false,"%s blocked at %s, target %s" % [title,game.player.global_position,target])

func _walk_moving_aisle(train: Node3D, target_x: float) -> void:
	var start := train.position
	for frame in 100:
		var local := train.to_local(game.player.global_position)
		var dx := target_x-local.x
		if absf(dx)<.21:
			game.touch_vector = Vector2.ZERO
			await _wait(3)
			var traveled := train.position.distance_to(start)
			_check(traveled>2.0 and metro.boarding() and absf(local.y)<.18,
				"walked inside moving carriage to %.2f while train advanced %.2f m" % [local.x,traveled])
			return
		var forward := train.global_basis.x * signf(dx)
		game.yaw = atan2(-forward.x,-forward.z)
		game.touch_vector = Vector2(0,-clampf(absf(dx)*1.5,.25,1.0))
		await _wait(1)
	game.touch_vector = Vector2.ZERO
	_check(false,"moving carriage walking did not reach the target")

func _wait(ticks: int) -> void:
	for i in ticks:
		frames += 1
		await physics_frame

func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		if "manual-render" in OS.get_cmdline_user_args():
			RenderingServer.force_draw()
			await process_frame
		else:
			await RenderingServer.frame_post_draw
		var directory := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
		if directory.is_empty():
			directory = "/dev/shm/metro-evidence"
		root.get_texture().get_image().save_png(directory+"/"+name+".png")
	print("METRO_FRAME ",frames," ",name)

func _check(result: bool, detail: String) -> bool:
	print("PASS " if result else "FAIL ", detail)
	if not result:
		failures += 1
	return result
