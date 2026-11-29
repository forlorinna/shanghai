extends SceneTree

const Scene = preload("res://game/main.tscn")
var game
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(result: bool, description: String) -> void:
	print("PASS " + description if result else "FAIL " + description)
	if not result:
		failures += 1

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.begin("new")
	game.settings.auto = false
	game.settings.flight_assist = false
	await _ticks(30)
	var start: Vector3 = game.player.position
	Input.action_press("move_up")
	game.press_action("flight")
	await _ticks(40)
	Input.action_release("move_up")
	game.touch_flags.flight_hover = true
	await _ticks(125)
	game.touch_flags.erase("flight_hover")
	_expect(game.player.flight.active and game.player.position.y > start.y+2.0 and game.player.position.distance_to(start) > 4.0, "Player takes off while moving")
	_expect(game.player.velocity.length() < .35 and game.player.stamina == 100.0, "Emergency brake settles into hover without stamina cost")
	game.press_action("camera")
	await _ticks(3)
	_expect(game.camera_mode == 1 and not game.player.hero.visible, "First-person flight camera")
	game.press_action("camera")
	await _ticks(2)
	_expect(game.camera_mode == 0 and game.player.hero.visible, "Third-person flight camera")
	var overlay = game.ui.touch
	overlay.forced = true
	overlay._process(0.0)
	var coordinates: Transform2D = overlay.get_global_transform_with_canvas()
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.pressed = true
	touch.position = coordinates * overlay.base
	overlay._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = coordinates * (overlay.base+Vector2(0,-48))
	overlay._input(drag)
	var ascend := InputEventScreenTouch.new()
	ascend.index = 3
	ascend.pressed = true
	ascend.position = coordinates * overlay.buttons["flight_up"][0]
	overlay._input(ascend)
	_expect(game.touch_vector.y < -.45 and game.touch_flags.get("flight_up", false), "Multitouch holds flight joystick and ascent")
	overlay.reset()
	overlay.forced = false
	game.ui.open("photo")
	var paused: Vector3 = game.player.position
	await _ticks(10)
	_expect(game.still_photo and game.player.position.is_equal_approx(paused), "Photo mode pauses flight")
	game.ui.open("game")

	game.teleport(Vector3(-235,310,-464))
	game.yaw = PI*.5
	game.pitch = -.24
	game.press_action("flight")
	game.player.flight.gear = 4
	await _ticks(45)
	Input.action_press("move_up")
	var reached := 0
	for step in 440:
		await physics_frame
		if game.player.position.x < -1120:
			reached = step
			break
	Input.action_release("move_up")
	game.touch_flags.flight_hover = true
	await _ticks(120)
	game.touch_flags.erase("flight_hover")
	print("CROSSING position=",game.player.position," time_ticks=",reached)
	_expect(reached > 0 and not game.world.is_water(game.player.position), "Continuous player-controlled flight crosses the Huangpu to the Bund")
	_expect(game.world.aerial and game.world.loaded.size() < 60, "Aerial streaming enables bounded near tiles")

	var landmark: Vector3 = game.place("swfc",false)
	game.teleport(Vector3(landmark.x+100.0,180,landmark.z))
	game.yaw = PI*.5
	game.press_action("flight")
	game.player.flight.gear = 4
	game.player.flight.takeoff = 0
	await _ticks(2)
	game.player.velocity = Vector3(-205.0,0,0)
	Input.action_press("move_up")
	await _ticks(65)
	Input.action_release("move_up")
	print("COLLISION x=",game.player.position.x," facade center=",landmark.x)
	_expect(game.player.position.x > landmark.x+21.0 and game.player.position.x < landmark.x+40.0, "High-speed sweep stops at the real SWFC facade with assist disabled")

	var roof_ray := PhysicsRayQueryParameters3D.create(Vector3(landmark.x,508,landmark.z),
		Vector3(landmark.x,487,landmark.z),16)
	var roof_hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(roof_ray)
	var roof_level: float = roof_hit.position.y if not roof_hit.is_empty() else -1.0
	_expect(roof_level >= 491.0 and roof_level <= 492.3, "SWFC rooftop concourse has flight collision")
	game.teleport(Vector3(landmark.x,508,landmark.z))
	game.press_action("flight")
	await _ticks(44)
	game.press_action("flight")
	await _ticks(330)
	print("ROOF point=",game.player.position," flying=",game.player.flight.active)
	_expect(not game.player.flight.active and game.player.is_on_floor() and absf(game.player.position.y-roof_level)<.20, "Controlled SWFC roof landing restores walk mode")
	var rooftop: Vector3 = game.player.position
	game.press_action("flight")
	await _ticks(38)
	_expect(game.player.flight.active and game.player.position.y > rooftop.y+2.0, "Takeoff from a skyscraper rooftop")

	game.teleport(Vector3(-112,265,-279))
	game.press_action("flight")
	await _ticks(40)
	game.press_action("flight")
	await _ticks(370)
	_expect(not game.player.flight.active and game.player.is_on_floor() and absf(game.player.position.y-249.9)<.25,
		"Player also lands on a streamed ordinary OSM building roof")

	game.teleport(Vector3(-235,1998,-464))
	game.press_action("flight")
	game.player.flight.gear = 4
	game.touch_flags.flight_up = true
	await _ticks(70)
	game.touch_flags.erase("flight_up")
	_expect(absf(game.player.position.y-2000)<.1, "Normal flight respects the 2000 m height ceiling")
	game.sandbox = true
	game.press_action("flight_faster")
	game.touch_flags.flight_up = true
	await _ticks(90)
	game.touch_flags.erase("flight_up")
	_expect(game.player.flight.gear == 5 and game.player.position.y > 2010.0, "Sandbox unlocks the extreme tier and higher flight ceiling")

	game.teleport(Vector3(landmark.x+100.0,180,landmark.z))
	game.press_action("flight")
	game.flight_ghost = true
	game.player.flight.gear = 5
	game.player.flight.takeoff = 0
	game.player.velocity = Vector3(-205.0,0,0)
	Input.action_press("move_up")
	await _ticks(37)
	Input.action_release("move_up")
	_expect(game.player.flight.ghost and game.player.position.x < landmark.x-29.0, "Sandbox ghost mode can cross the facade")
	game.flight_ghost = false
	await _ticks(2)
	_expect(game.player.collision_mask == 21, "Disabling ghost restores the swept collision mask")
	game.teleport(Vector3(1200,1250,850))
	game.yaw = .95
	game.press_action("flight")
	game.player.flight.gear = 5
	game.player.flight.takeoff = 0
	Input.action_press("move_up")
	await _ticks(109)
	Input.action_release("move_up")
	var maximum: float = game.player.velocity.length()*3.6
	print("SANDBOX speed_kmh=",maximum)
	_expect(maximum > 1499.0 and maximum < 1500.1, "Extreme tier reaches its 1500 km/h sandbox limit")
	print("RESULT ",failures," failure(s)")
	quit(1 if failures else 0)
