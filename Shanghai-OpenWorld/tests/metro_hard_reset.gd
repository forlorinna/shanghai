extends SceneTree
## Drives the normal touch movement and interaction paths in Godot. Pass 2 or 14 after --.
const Game = preload("res://game/main.tscn")
var game
var metro
var frames := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var line := "14" if "14" in args else "2"
	var destination := "yuyuan" if line == "14" else "nanjing"
	game = Game.instantiate()
	root.add_child(game)
	metro = game.metro
	game.settings.auto = false
	game.settings.quality = 1 if DisplayServer.get_name() != "headless" else 0
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	game.teleport(metro.surface_point("lujiazui"))
	game.camera_mode = 1
	game.yaw = -.4
	game.pitch = .14
	await _wait(12)
	_capture("surface-entry")
	game.interact()
	if not _check(metro.active(), "surface interaction enters the public station"):
		quit(1)
		return
	await _wait(6)
	_capture("lujiazui-line2-hall")
	var l2: Node3D = metro.stations.lujiazui2.root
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
	if line == "14":
		if not await _transfer(l2):
			quit(1)
			return
		hall = metro.stations.lujiazui14.root
		_capture("lujiazui-line14-hall")
	var waypoints := [Vector3(.67,4.03,17.75),Vector3(0,4.03,14.48),
		Vector3(0,0,5.65),Vector3(0,0,.18)]
	for point: Vector3 in waypoints:
		if not await _walk(hall.to_global(point),"to platform"):
			quit(1)
			return
	_capture("lujiazui-line"+line+"-platform")
	var service: Dictionary = metro.services[line]
	var initial_stop := "lujiazui"
	var wait_time := 0
	# The onboard path starts only after train and screen doors are open.
	while not (metro._stopped_at(service,initial_stop) and service.stops[service.subsequent]==destination) and wait_time<14700:
		await _wait(10)
		wait_time += 10
	if not _check(metro._stopped_at(service,initial_stop),"train physically reached Lujiazui and both doors opened"):
		quit(1)
		return
	var train: Node3D = service.train
	if not await _walk(train.to_global(Vector3(0,0,.05)),"walk through train doorway"):
		quit(1)
		return
	_check(metro.boarding() and not game.player.driven,"boarding by movement leaves ordinary character controls active")
	game.yaw = -PI/2.0
	game.pitch = -.06
	await _wait(4)
	_capture("line"+line+"-car")
	if service.remaining > 4.0:
		await _walk(train.to_global(Vector3(1.7,0,.03)),"move freely down the carriage aisle")
		await _walk(train.to_global(Vector3(0,0,.03)),"return to the boarding doorway")
	game.yaw = -PI/2.0
	game.pitch = -.06
	var start: Vector3 = train.position
	var midpoint := false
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
	for point: Vector3 in [Vector3(0,0,.48),Vector3(0,0,5.62),Vector3(0,4,14.5),
		Vector3(.67,4,17.7),Vector3(.67,4,21.3),Vector3(0,4,28.45)]:
		if not await _walk(destination_root.to_global(point),"walk out at "+destination):
			quit(1)
			return
	_check(not metro.boarding() and game.money==247,"walked off and no second charge")
	game.interact()
	_check(not metro.active() and game.player.global_position.distance_to(metro.surface_point(destination))<.24,
		"exit returns to mapped surface entrance")
	await _wait(40)
	_capture("line"+line+"-surface-exit")
	print("METRO_RESULT line ",line, " frames ",frames," failures ",failures)
	quit(1 if failures else 0)

func _transfer(initial: Node3D) -> bool:
	var target: Node3D = metro.stations.lujiazui14.root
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
			_capture("lujiazui-transfer-gallery")
	return _check(metro.paid and game.money==247,"arrived at independent L14 hall on foot inside paid area")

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
		await _wait(1)
	game.touch_vector = Vector2.ZERO
	return _check(false,"%s blocked at %s, target %s" % [title,game.player.global_position,target])

func _wait(ticks: int) -> void:
	for i in ticks:
		frames += 1
		await physics_frame

func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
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
