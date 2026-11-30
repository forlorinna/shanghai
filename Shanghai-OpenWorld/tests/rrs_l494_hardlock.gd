extends SceneTree

const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, step: String) -> void:
	print("PASS " if value else "FAIL ",step)
	if not value:
		fails += 1

func _run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.traffic = false
	game.settings.wanted = false
	game.settings.quality = 1
	game.begin("free")
	check(not game.sandbox and game.owned.has(Car.RANGE_ROVER_SPORT),"unlocked in the standard starting garage")
	game.summon(Car.RANGE_ROVER_SPORT)
	game.summon(Car.RANGE_ROVER_SPORT)
	var matches: Array = game.cars.filter(func(c): return c.variant==Car.RANGE_ROVER_SPORT)
	check(matches.size()==1,"fixed fictional plate has one car even after repeated garage requests")
	if matches.is_empty():
		quit(1)
		return
	var car = matches[0]
	check(car.imported and car.shell.get_node_or_null("ImportedBody")!=null,"normal garage references independent early L494 GLB")
	if not car.imported:
		quit(1)
		return
	check(car.wheels.size()==4 and absf(absf(car.wheel_rest[0].z-car.wheel_rest[2].z)-2.92354)<.02,"wheel pivots and measured wheelbase")
	var plates: Array[Node] = car.shell.get_node("ImportedBody").find_children("*0F016*","MeshInstance3D",true,false)
	check(plates.size()==2 and car.plate_text=="沪B0F016","both vehicle meshes bear the exact scripted fictional plate")
	for ev in game.cars:
		if ev.variant in [Car.IONIQ_5,Car.MODEL_3]:
			check(ev.plate_letters.size()==2 and ev.plate_text.begins_with("沪AD"),"two fictional green EV plates")
	game.teleport(car.position-car.global_basis.x*2.1+Vector3.UP*.10)
	await physics_frame
	game.press_action("vehicle")
	check(game.driving==car,"walk to door and enter with normal vehicle action")
	for tick in 18:
		await physics_frame
	check(not car.driver_door.basis.is_equal_approx(car.door_closed),"left driver door physical hinge")
	game.camera_mode = 1
	game.pitch = -.12
	game._camera(.1,true)
	check(game.camera.position.distance_to(car.shell.to_global(Car.RangeRover.DRIVER_EYE))<.15,"ordinary first-person driver camera")
	await _shots(game,car)
	Input.action_press("move_up")
	for tick in 55:
		await physics_frame
	Input.action_release("move_up")
	check(car.speed>2 and int(car.ev_speed_display.text)>5,"surface driving moves functional speed display")
	game.save_game(false)
	game.begin("continue")
	check(game.driving!=null and game.driving.variant==Car.RANGE_ROVER_SPORT and game.save_cache.vehicle.get("plate_text")=="沪B0F016","save and continue retain vehicle and exact plate string")
	print("L494_RESULT ",fails)
	quit(fails)

func _shots(game: Node3D, car: Node3D) -> void:
	var dir := OS.get_environment("SHANGHAI_EVIDENCE_DIR")
	if dir.is_empty() or DisplayServer.get_name()=="headless":
		return
	game.ui.hide()
	game.still_photo = true
	game.set_physics_process(false)
	var target: Vector3 = car.position+Vector3.UP*.60
	for shot in ["cockpit","front","rear","side"]:
		match shot:
			"front": game.camera.position = car.to_global(Vector3(.2,1.25,-5.8))
			"rear": game.camera.position = car.to_global(Vector3(-.3,1.18,5.8))
			"side": game.camera.position = car.to_global(Vector3(-5.8,1.9,3.5))
		if shot != "cockpit":
			game.camera.look_at(target)
		RenderingServer.force_draw(true)
		await process_frame
		RenderingServer.force_draw(true)
		check(root.get_texture().get_image().save_png(dir.path_join(shot+".png"))==OK,"actual Godot "+shot+" screenshot")
	game.set_physics_process(true)
	game.still_photo = false
	game.ui.show()
