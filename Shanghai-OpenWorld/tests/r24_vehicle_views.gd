extends SceneTree
const Game = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
const Diagnostics = preload("res://systems/build_diagnostics.gd")
var game: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size()==1)
	var folder := args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game = Game.instantiate()
	root.add_child(game)
	game.settings.quality = 0
	game.settings.auto = false
	game.settings.traffic = false
	game.settings.crowds = 0
	game.settings.language = "zh"
	game.ui.open("title")
	for item: Button in game.ui.layer_root.find_children("*","Button",true,false):
		if item.text=="开始游戏":
			item.pressed.emit()
			break
	for item: Button in game.ui.layer_root.find_children("*","Button",true,false):
		if item.text.begins_with("揽胜运动版 L494"):
			item.pressed.emit()
			break
	assert(game.ui.screen=="game")
	var rover: Node3D = game.cars[0]
	assert(rover.variant==Car.RANGE_ROVER_SPORT and rover.imported)
	game.enter_vehicle(rover)
	rover.driver_door.basis = rover.door_closed
	rover.ev_speed_display.text = "0"
	rover.ev_gear_display.text = "P"
	game.ui.hide()
	game.still_photo = true
	game.set_physics_process(false)
	rover.set_physics_process(false)
	game.camera.position = rover.to_global(Vector3(-3.3,1.43,-5.5))
	game.camera.look_at(rover.position+Vector3.UP*.95)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join("front.png"))==OK)
	game.camera_mode = 1
	game._camera(.12,true)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join("cockpit.png"))==OK)
	var report := FileAccess.open(folder.path_join("diagnostics.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify(Diagnostics.inspect(game),"  "))
	print("R24_VEHICLE_VIEWS ",Diagnostics.identity().get("build_code"))
	quit()
