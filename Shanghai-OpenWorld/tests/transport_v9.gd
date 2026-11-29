extends SceneTree

const Game := preload("res://game/main.tscn")
var game
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	game.settings.auto = false
	game.begin("free")
	await physics_frame
	await physics_frame
	var metro = game.metro
	var entrance: Vector3 = metro.surface_point("lujiazui")
	game.ui.open("map")
	for key: String in metro.STREET_STATIONS:
		var station_button := _button_text(metro.entrance_label(key))
		_expect(station_button != null, "City map lists entrance: %s" % key)
		if station_button:
			station_button.pressed.emit()
			_expect(game.ui.map_control.selected == metro.surface_point(key), "Station selects its street entrance: %s" % key)
	var lujiazui := _button_text(metro.entrance_label("lujiazui"))
	if lujiazui != null:
		lujiazui.pressed.emit()
	var travel := _button_text(game.bi("快速传送","Fast travel"))
	_expect(travel != null, "City map has fast travel")
	if travel != null:
		travel.pressed.emit()
	_expect(game.focus().distance_to(entrance) < .15 and game.ui.screen == "game", "Metro fast travel places the player at the entrance")
	for tick in 8:
		await physics_frame
	_expect(not metro.surface_hint(game.focus()).is_empty(), "Entry prompt stays within reach after landing")
	_expect(game.world.transport.stations.pudong.lines == ["2"] and game.world.transport.stations.pudong14.lines == ["14"], "South Pudong Road names resolve to distinct platforms with no invented interchange")
	var center: Node3D = game.world.landmarks.get_node("bridge")
	game.world.warm(center.position)
	await physics_frame
	await physics_frame
	_test_bridge(center)
	await _drive_bridge(center)
	await _walk_bridge(center)
	print("RESULT %s failure(s)" % failures)
	quit(1 if failures else 0)

func _button_text(title: String) -> Button:
	for button: Button in game.ui.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and button.text == title:
			return button
	return null

func _test_bridge(center: Node3D) -> void:
	var physics: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var missing := 0
	var inconsistent := 0
	var ways: Array = game.world.transport.bridge_ways
	var half: float = center.position.distance_to(Vector3(ways[0].local_xz[0][0],center.position.y,ways[0].local_xz[0][1]))
	var approaches: Array[Vector3] = []
	for index in 2:
		var way: Dictionary = ways[index+1]
		var xy: Array = way.local_xz[1] if way.node_ids[0] == ways[0].node_ids[index] else way.local_xz[0]
		approaches.append(center.to_local(Vector3(xy[0], .035, xy[1])))
	for lane_offset: float in [-7.4, -3.8, 0.0, 3.8, 7.4]:
		var previous := -1000.0
		var count := ceili(half*2.0)
		var samples: Array[Vector3] = []
		for metre in range(22,0,-1):
			samples.append(Vector3(0,0,-half).lerp(approaches[0], metre/23.0))
		for metre in range(count+1):
			samples.append(Vector3(0,0,lerpf(-half,half,metre/float(count))))
		for metre in range(1,23):
			samples.append(Vector3(0,0,half).lerp(approaches[1], metre/23.0))
		for sample in samples:
			var target := center.to_global(sample + Vector3(lane_offset,.15 if absf(lane_offset)>5.7 else 0,0))
			var ray := PhysicsRayQueryParameters3D.create(target+Vector3.UP*.65,target+Vector3.DOWN*.65,1)
			var hit := physics.intersect_ray(ray)
			if hit.is_empty():
				missing += 1
				previous = -1000.0
				continue
			var y: float = hit.position.y
			if previous > -1000.0 and absf(previous-y) > .42:
				inconsistent += 1
				print("GRADE ", lane_offset, " ", sample, " ", previous, " -> ", y, " ", hit.collider)
			previous = y
	_expect(missing == 0, "Bridge support sampled every metre across three lanes and both sidewalks, gaps %s" % missing)
	_expect(inconsistent == 0, "Bridge approach continuity, vertical discontinuities %s" % inconsistent)
	var bridge: Array = game.world.transport.bridge_ways[0].local_xz
	var points: Dictionary = game.streets.point_ids
	var a: int = points[Vector2(bridge[0][0],bridge[0][1])]
	var b: int = points[Vector2(bridge[1][0],bridge[1][1])]
	_expect(game.streets.graph.are_points_connected(a,b), "Road graph integrates the OSM bridge segment")

func _drive_bridge(center: Node3D) -> void:
	game.settings.traffic = false
	for direction in [-1.0,1.0]:
		var start := center.to_global(Vector3(2.4*direction,.04,-43.0*direction))
		var heading := center.rotation.y + (PI if direction > 0.0 else 0.0)
		var car: CharacterBody3D = game.spawn_car(0,start,heading)
		game.enter_vehicle(car)
		game.touch_flags.accelerate = true
		for frame in 720:
			await physics_frame
			if center.to_local(car.position).z * direction >= 43.0:
				break
		game.touch_flags.accelerate = false
		var local := center.to_local(car.position)
		_expect(local.z * direction >= 43.0 and absf(local.y) < .45,
			"Normal sedan physics crosses the deck in direction %s, endpoint %s" % [direction,local])
		game.leave_vehicle(true)
		game.cars.erase(car)
		car.queue_free()
		await physics_frame

func _walk_bridge(center: Node3D) -> void:
	for direction in [-1.0,1.0]:
		game.player.reset_at(center.to_global(Vector3(7.45*direction,.20,-31.0*direction)))
		game.yaw = center.rotation.y + (PI if direction > 0.0 else 0.0)
		game.touch_vector = Vector2(0,-1)
		game.touch_flags.sprint = true
		for frame in 850:
			await physics_frame
			if center.to_local(game.player.position).z*direction >= 25.0:
				break
		game.touch_vector = Vector2.ZERO
		game.touch_flags.sprint = false
		var local := center.to_local(game.player.position)
		_expect(local.z*direction >= 25.0 and absf(local.y-.15) < .45,
			"Normal walking physics crosses the deck on sidewalk %s, endpoint %s" % [direction,local])

func _expect(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ") + label)
	if not result:
		failures += 1
