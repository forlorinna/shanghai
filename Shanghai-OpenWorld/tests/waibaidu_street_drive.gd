extends SceneTree
## Bring the ordinary player vehicle onto the bridge from the adjoining OSM roads.
const Game = preload("res://game/main.tscn")
var game: Node3D
var bridge: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.settings.quality = 1
	game.settings.traffic = false
	game.apply_settings()
	game.begin("free")
	bridge = game.world.landmarks.get_node("bridge")
	game.world.warm(bridge.position)
	await physics_frame
	var ways: Array = game.world.transport.bridge_ways
	var north: Array = ways[2].local_xz.back()
	var south: Array = ways[1].local_xz.front()
	var end: Array = ways[0].local_xz.back()
	var begin: Array = ways[0].local_xz.front()
	var full: Array[Vector3] = [
		Vector3(south[0],.04,south[1]),Vector3(begin[0],.04,begin[1]),
		Vector3(end[0],.04,end[1]),Vector3(north[0],.04,north[1])]
	var model_ids := [0,2,3,4,7,8]
	if "investigate" in OS.get_cmdline_user_args():
		model_ids = [0]
	if "rover-only" in OS.get_cmdline_user_args():
		model_ids = [9]
	var issues := 0
	var directions := [false] if "record-one" in OS.get_cmdline_user_args() else [false,true]
	var trials := 1 if DisplayServer.get_name() != "headless" or "investigate" in OS.get_cmdline_user_args() else 3
	for model in model_ids:
		for reverse in directions:
			for trial in trials:
				var points := full.duplicate()
				if reverse:
					points.reverse()
				if trial == 1:
					game.climate.apply_controls(game,{"hour":20.0,"weather":4,"clock_locked":true,"weather_locked":true})
				else:
					game.climate.apply_controls(game,{"hour":12.0,"weather":0,"clock_locked":true,"weather_locked":true})
				if not await _drive(points,model,reverse,trial):
					issues += 1
	print("WAIBAIDU_DRIVE_RESULT failures ",issues," attempts ",model_ids.size()*directions.size()*trials)
	quit(0 if issues==0 else 1)

func _drive(points: Array[Vector3], model: int, reverse: bool, trial: int) -> bool:
	var offset := 2.4
	var centerline: Array[Vector3] = points.duplicate()
	for i in points.size():
		var approach := centerline[maxi(0,i-1)].direction_to(centerline[mini(points.size()-1,i+1)])
		points[i] += Vector3(-approach.z,0,approach.x)*offset
	var turn := points[0].direction_to(points[1])
	var yaw := atan2(-turn.x,-turn.z)
	var car: CharacterBody3D = game.spawn_car(model,points[0]+Vector3.UP*.12,yaw)
	game.enter_vehicle(car)
	var target := 1
	var previous := car.position
	var slow_frames := 0
	var paused_on_ramp := false
	for frame in 3000:
		if trial==2 and not paused_on_ramp and car.position.y>1.20 and car.position.y<2.50:
			game.touch_flags.clear()
			game.touch_flags.handbrake = true
			for brake_frame in 45:
				await physics_frame
			if absf(car.get("speed"))>.20:
				break
			game.touch_flags.clear()
			paused_on_ramp = true
			print("PASS stopped on approach then resumed model ",model," reverse ",reverse)
		var next := points[target]
		var aim := Vector2(next.x-car.position.x,next.z-car.position.z)
		if aim.length() < (4.0 if target<points.size()-1 else 2.0):
			target += 1
			if target >= points.size():
				game.touch_flags.clear()
				game.leave_vehicle(true)
				game.cars.erase(car)
				car.queue_free()
				if trial==2 and not paused_on_ramp:
					print("FAIL did not exercise restart on the graded approach")
					return false
				print("PASS bridge road-to-road model ",model," reverse ",reverse," trial ",trial," frames ",frame)
				return true
			next = points[target]
			aim = Vector2(next.x-car.position.x,next.z-car.position.z)
		var heading := atan2(-aim.x,-aim.y)
		var turn_error := wrapf(heading-car.rotation.y,-PI,PI)
		game.touch_flags.steer_left = turn_error > .05
		game.touch_flags.steer_right = turn_error < -.05
		game.touch_flags.accelerate = car.get("speed") < 6.4
		await physics_frame
		slow_frames = slow_frames+1 if car.position.distance_to(previous)<.009 else 0
		previous = car.position
		if slow_frames>150 or car.position.y < -1.1 or absf(turn_error)>1.6:
			break
	game.touch_flags.clear()
	print("FAIL bridge model ",model," reverse ",reverse," last ",car.position," target ",target," speed ",car.get("speed"))
	for i in car.get_slide_collision_count():
		var impact := car.get_slide_collision(i)
		var node := impact.get_collider() as Node
		if node:
			print("BRIDGE_BLOCKER ",node.get_path()," at ",impact.get_position()," normal ",impact.get_normal())
	game.leave_vehicle(true)
	game.cars.erase(car)
	car.queue_free()
	return false
