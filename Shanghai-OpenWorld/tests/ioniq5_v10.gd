extends SceneTree

const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
var failed := 0

func _garage_button(game, name: String) -> Button:
	for button: Button in game.ui.layer_root.find_children("*","Button",true,false):
		if button.text.begins_with(name):
			return button
	return null

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failed += 1

func _shot(name: String) -> void:
	var dir := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
	if dir.is_empty() or DisplayServer.get_name()=="headless":
		return
	RenderingServer.force_draw(true)
	await process_frame
	RenderingServer.force_draw(true)
	var status := root.get_texture().get_image().save_png(dir.path_join(name+".png"))
	_check(status==OK,"Godot captured " + name)

func _run() -> void:
	seed(621052)
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 0
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	var car = game.cars[0]
	_check(not game.sandbox and car.variant==Car.IONIQ_5, "regular city start parks an IONIQ 5")
	game.money = 900
	game.ui.open("garage")
	var purchase := _garage_button(game,"IONIQ 5")
	_check(purchase!=null and purchase.text.contains("730"),"regular garage offers the IONIQ 5")
	if purchase != null:
		purchase.pressed.emit()
	_check(game.owned.has(Car.IONIQ_5) and game.money==170,"garage purchase stores the same vehicle index")
	game.ui.open("game")
	var asset: Node = car.shell.get_node_or_null("ImportedBody")
	_check(car.variant==7 and car.imported and asset!=null,"distinct IONIQ GLB instantiated by normal car spawning")
	_check(car.wheels.size()==4 and car.wheel_spinning.size()==4,"four steering and rotation bindings")
	if car.wheels.size()==4:
		_check(absf(car.wheel_rest[0].z-car.wheel_rest[2].z) > 2.99 and absf(car.wheel_rest[0].z-car.wheel_rest[2].z) < 3.01,
			"three-metre wheelbase in game space")
	if failed:
		quit(1)
		return
	game.teleport(car.position - car.basis.x*2.1 + Vector3.UP*.1)
	await physics_frame
	game.press_action("vehicle")
	_check(game.driving==car,"entry via normal vehicle action")
	for i in 18:
		await physics_frame
	_check(not car.driver_door.basis.is_equal_approx(car.door_closed),"driver door moves on its physical hinge")
	game.ui.hide()
	game.still_photo = true
	game.camera.global_position = car.to_global(Vector3(-4,1.85,3.9))
	game.camera.look_at(car.global_position + Vector3.UP*.8)
	await _shot("ioniq-open")
	game.still_photo = false
	car.steering = .5
	car.animate_wheels(.1,2)
	_check(absf(car.wheels[0].rotation.y) > .1 and not car.cabin_wheel.basis.is_equal_approx(car.cabin_wheel_rest),
		"front steering and interior wheel respond")
	Car.Imported.lighting(car,true,true,false,false)
	_check(car.model_headlights.size()>=2 and car.model_brakelights.size()>=2 and car.indicator_materials.size()>=4,
		"meshes bind independent headlights, brake lights and indicators")
	game.camera_mode = 1
	game.pitch = -.11
	game._camera(0.1,true)
	_check(game.camera.position.distance_to(car.shell.to_global(Car.Ioniq.DRIVER_EYE))<.15,
		"first person sits at the driver eye point")
	game.still_photo = true
	game.set_physics_process(false)
	await _shot("ioniq-cockpit")
	game.camera.global_position = car.to_global(Vector3(0,1.37,.94))
	game.camera.look_at(car.to_global(Vector3(0,1.01,-.72)))
	await _shot("ioniq-cabin-center")
	game.set_physics_process(true)
	game.still_photo = false
	game.ui.show()
	var start: Vector3 = car.position
	Input.action_press("move_up")
	for i in 55:
		await physics_frame
	Input.action_release("move_up")
	_check(car.position.distance_to(start)>1.3 and car.speed>2,"accelerates on the existing playable road")
	_check(int(car.ev_speed_display.text)>7 and car.ev_gear_display.text=="D","physical instrument panel displays speed and drive")
	Input.action_press("handbrake")
	for i in 42:
		await physics_frame
	Input.action_release("handbrake")
	_check(absf(car.speed)<1 and car.is_on_floor(),"brakes and remains on the road")
	_check(car.driver_door.basis.is_equal_approx(car.door_closed),"hinge returns to closed pose")
	Input.action_press("move_down")
	for i in 38:
		await physics_frame
	Input.action_release("move_down")
	_check(car.speed<-.25 and car.ev_gear_display.text=="R","physical selector responds to reversing")
	Input.action_press("handbrake")
	for i in 48:
		await physics_frame
	Input.action_release("handbrake")
	game.save_game(false)
	game.begin("continue")
	_check(game.driving!=null and game.driving.variant==Car.IONIQ_5 and game.owned.has(Car.IONIQ_5),
		"continue restores the purchased and currently driven city car")
	game.press_action("vehicle")
	_check(game.driving==null,"exits via normal vehicle action")
	# Drive the ordinary traffic generator on an authored city road until it selects
	# the licensed traffic variant and verify the actual mounted scene.
	game.settings.traffic = true
	var traffic_lod_found := false
	for sample in 60:
		game.streets._spawn(game.focus(),24,false)
		for entry: Dictionary in game.streets.traffic:
			var actor = entry.node
			if actor.variant == Car.IONIQ_5:
				var model: Node = actor.shell.get_node_or_null("ImportedBody")
				traffic_lod_found = model != null and model.scene_file_path.ends_with("ioniq5_v10_traffic.glb")
				break
		if traffic_lod_found:
			break
		for entry: Dictionary in game.streets.traffic:
			entry.node.queue_free()
		game.streets.traffic.clear()
	_check(traffic_lod_found,"normal city AI generation mounts the independent traffic GLB")
	print("IONIQ_RESULT ",failed)
	quit(1 if failed else 0)
