extends SceneTree

const GAME = preload("res://game/main.tscn")
const CAR = preload("res://assets/vehicles/vehicle.gd")
var game: Node3D

func _initialize() -> void:
	call_deferred("_record")

func _record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["startup","queue"]:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	seed(14260)
	game = GAME.instantiate()
	root.add_child(game)
	game.settings.merge({"quality":0,"traffic":true,"traffic_density":1.0,"crowds":0.0,"aa":0,"auto":false},true)
	game.begin("new",CAR.RANGE_ROVER_SPORT)
	game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
	if args[0]=="startup":
		var car: CharacterBody3D = game.cars[0]
		# Rotate the initial player camera to include the parked car and live lane.
		var toward_car: Vector3 = car.position-game.player.position
		game.yaw = atan2(-toward_car.x,-toward_car.z) + .20
		game.pitch = -.29
		for tick in range(360):
			await physics_frame
			if tick%6==0:
				await _frame(args[1],int(tick/6.0))
		print("R26 VIDEO startup vehicles=",game.streets.traffic.size())
	else:
		game.set_physics_process(false)
		game.streets.reset_actors()
		game.ui.hide()
		var streets = game.streets
		var feature: Dictionary = {}
		for candidate in streets._roads_near(Vector2(-226,-500)):
			var line: Curve2D = candidate.line
			var a := line.sample_baked(20.0)
			if candidate.length>65.0 and a.distance_to(line.sample_baked(50.0))>29.8 and a.distance_to(Vector2(-226,-500))<175.0:
				feature = candidate
				break
		if feature.is_empty():
			quit(3)
			return
		var start: Array = streets._lane_pose(feature,20.,1)
		var forward: Vector2 = start[1]
		var yaw := atan2(-forward.x,-forward.y)
		var origin: Vector2 = start[0]
		var destination: Vector2 = streets._lane_pose(feature,50.,1)[0]
		var lead: CharacterBody3D = game.spawn_car(0,Vector3(destination.x,.018,destination.y),yaw)
		var taxi := CAR.new()
		taxi.create(game,3,Color("#e4ab32"),true,true)
		taxi.position = Vector3(origin.x,.018,origin.y)
		taxi.rotation.y = yaw
		streets.add_child(taxi)
		var entry := {"feature":feature,"distance":20.,"heading":1,"pace":1.,"speed":12.,"node":taxi}
		var relative := Vector3(-forward.y*6.0,3.8,forward.x*6.0)
		for tick in range(480):
			await physics_frame
			streets._drive(entry,1./60.,Vector3(0,100,0),[taxi,lead])
			game.camera.global_position = taxi.global_position+relative-Vector3(forward.x,0,forward.y)*4.0
			game.camera.look_at((taxi.global_position+lead.global_position)*.5+Vector3.UP*.72)
			if tick%6==0:
				await _frame(args[1],int(tick/6.0))
		print("R26 VIDEO queue final_speed=",taxi.speed)
	quit()

func _frame(out: String, number: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(out.path_join("%04d.jpg" % number),.82)==OK)
