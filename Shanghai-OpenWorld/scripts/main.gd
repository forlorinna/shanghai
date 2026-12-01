extends Node3D

const OfflineRegions = preload("res://systems/offline_regions.gd")
const Metro = preload("res://systems/metro.gd")
const World = preload("res://systems/world.gd")
const Climate = preload("res://systems/climate.gd")
const Sound = preload("res://systems/sound.gd")
const Streets = preload("res://systems/streets.gd")
const Storage = preload("res://systems/save.gd")
const Jobs = preload("res://systems/missions.gd")
const Person = preload("res://scripts/player.gd")
const Car = preload("res://assets/vehicles/vehicle.gd")
const Interface = preload("res://ui/interface.gd")
const Reflection = preload("res://systems/river_reflection.gd")
const Photo = preload("res://systems/photo.gd")
const Quality = preload("res://systems/quality.gd")
const A = preload("res://scripts/art.gd")

const DEFAULTS := {
	"language":"zh", "quality":1, "fps":60, "auto":true, "power":false,
	"vibration":true, "intensity":0.8, "camera":1.0, "steering":1.0,
	"volume":0.74, "effects_volume":0.85, "ambience_volume":0.72, "music_volume":0.50,
	"lefty":false, "controls_scale":1.0, "controls_alpha":0.72, "controls_offset":0.0,
	"reality_world":true, "lock_noon":false, "gyro":false, "flight_assist":true, "traffic":true, "crowds":1.0, "wanted":true,
}
const VIBE := {
	"flight_lift":[31,.42], "flight_land":[56,.55], "flight_hit":[66,.60], "flight_fast":[89,.48],
	"ui":[17, 0.35], "land":[27, 0.54], "hurt":[75, 0.72], "crash":[36, 0.52],
	"crash_heavy":[140, 1.0], "brake":[44, 0.53], "drift":[75, 0.43], "bump":[25, 0.45],
	"thunder":[125, 0.70], "complete":[108, 0.52], "wanted":[81, 0.75],
}
var settings: Dictionary = DEFAULTS.duplicate(true)
var offline_regions := OfflineRegions.new()
var world
var metro := Metro.new()
var climate
var player
var audio
var streets
var missions
var ui
var camera := Camera3D.new()
var driving
var cars: Array[CharacterBody3D] = []
var save_cache := {}
var started := false
var quality := 1
var rendering := Quality.new()
var reflection: Node
var still_photo := false
var photography := Photo.new()
var yaw := -2.34
var pitch := -0.24
var camera_distance := 4.85
var camera_mode := 0
var money := 250
var owned := [0]
var electric_plate_serial := 0
var ordinary_plate_serial := 0
var unlocks := []
var outfit := 0
var wanted := 0
var heat_timer := 0.0
var arrest_timer := 0.0
var wanted_meter := 0.0
var free_explore := false
var sandbox := false
var infinite_health := false
var infinite_stamina := false
var infinite_money := false
var photo_mode := false
var free_camera := false
var flight_ghost := false
var free_position := Vector3.ZERO
var speed_scale := 1.0
var in_tunnel := false
var gate_delay := 0.0
var on_ferry := false
var departed_station := -1
var inside := false
var interior_return := Vector3.ZERO
var interior_root: Node3D
var apartment_root: Node3D
var touch_vector := Vector2.ZERO
var touch_flags: Dictionary = {}
var pressed: Dictionary = {}
var destination := Vector3.INF
var itinerary := PackedVector2Array()
var route_clock := 0.0
var save_clock := 0.0
var feedback_clock: Dictionary = {}
var notice_until := 0
var notice_text := ""

func _ready() -> void:
	_bind()
	settings.merge(Quality.PREFERENCES)
	save_cache = Storage.read()
	var config := ConfigFile.new()
	config.load("user://preferences.cfg")
	for key in settings:
		var candidate: Variant = config.get_value("settings", key, save_cache.get("settings", {}).get(key, settings[key]))
		if typeof(candidate) == typeof(settings[key]) or (settings[key] is int and candidate is float):
			settings[key] = candidate
	audio = Sound.new()
	add_child(audio)
	audio.start()
	add_child(offline_regions)
	world = World.new()
	world.offline_regions = offline_regions
	world.reality_world = settings.reality_world
	add_child(world)
	world.start()
	add_child(metro)
	metro.configure(self)
	climate = Climate.new()
	add_child(climate)
	climate.start()
	streets = Streets.new()
	add_child(streets)
	streets.build(self, world.data.roads, world.data.walkways)
	_add_entrance_signs()
	missions = Jobs.new()
	missions.game = self
	player = Person.new()
	player.create(self)
	add_child(player)
	var spawn := start_position()
	world.warm(spawn)
	player.position = spawn
	player.hero.visible = false
	add_child(camera)
	camera.current = true
	camera.fov = 64
	camera.near = 0.13
	rendering.start(self)
	reflection = Reflection.new()
	add_child(reflection)
	if DisplayServer.get_name() != "headless":
		reflection.start(get_world_3d())
	_title_view()
	ui = Interface.new()
	ui.game = self
	add_child(ui)
	ui.open("title")
	climate.bund_facades.configure(self)
	apply_settings()
	climate.tick(self, 0.12, spawn)

func _bind() -> void:
	var bindings := {
		"move_left":[KEY_A, KEY_LEFT], "move_right":[KEY_D, KEY_RIGHT],
		"move_up":[KEY_W, KEY_UP], "move_down":[KEY_S, KEY_DOWN], "jump":[KEY_SPACE],
		"sprint":[KEY_SHIFT], "crouch":[KEY_CTRL], "walk":[KEY_ALT], "handbrake":[KEY_SPACE],
		"interact":[KEY_E], "vehicle":[KEY_F], "horn":[KEY_H], "camera":[KEY_V],
		"map":[KEY_M], "phone":[KEY_TAB], "pause":[KEY_ESCAPE], "capture":[KEY_F9],
		"flight":[KEY_G], "flight_up":[KEY_SPACE], "flight_down":[KEY_CTRL],
		"flight_faster":[KEY_R], "flight_slower":[KEY_T], "flight_hover":[KEY_B], "flight_glide":[KEY_C],
		"debug":[KEY_F3], "turn_left":[KEY_Z], "turn_right":[KEY_X],
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var input := InputEventKey.new()
			input.physical_keycode = key
			InputMap.action_add_event(action, input)
	for row in [["move_left", JOY_AXIS_LEFT_X, -1], ["move_right", JOY_AXIS_LEFT_X, 1], ["move_up", JOY_AXIS_LEFT_Y, -1], ["move_down", JOY_AXIS_LEFT_Y, 1]]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = row[1]
		stick.axis_value = row[2]
		InputMap.action_add_event(row[0], stick)
	for row in [["jump", JOY_BUTTON_A], ["handbrake", JOY_BUTTON_A], ["vehicle", JOY_BUTTON_Y], ["interact", JOY_BUTTON_X], ["sprint", JOY_BUTTON_LEFT_SHOULDER], ["camera", JOY_BUTTON_RIGHT_SHOULDER], ["pause", JOY_BUTTON_START], ["horn", JOY_BUTTON_B], ["flight", JOY_BUTTON_BACK], ["flight_faster", JOY_BUTTON_DPAD_UP], ["flight_slower", JOY_BUTTON_DPAD_DOWN], ["flight_hover", JOY_BUTTON_DPAD_LEFT], ["flight_glide", JOY_BUTTON_DPAD_RIGHT]]:
		var button := InputEventJoypadButton.new()
		button.button_index = row[1]
		InputMap.action_add_event(row[0], button)

func is_playing() -> bool:
	return started and is_instance_valid(ui) and ui.screen == "game"

func bi(zh: String, en: String) -> String:
	return en if settings.get("language") == "en" else zh

func _title_view() -> void:
	camera.position = Vector3(-1142, 72, -615)
	camera.look_at(Vector3(-263, 161, -686))
	if world != null:
		world.warm(Vector3(-930, 0, -527))

func start_position() -> Vector3:
	var p: Array = world.data.spawn
	return Vector3(p[0], 0.14, p[1])

func begin(mode: String, starting_vehicle := Car.IONIQ_5) -> void:
	metro.reset()
	if started:
		leave_vehicle(true)
		for vehicle in cars:
			remove_child(vehicle)
			vehicle.queue_free()
		cars.clear()
	streets.reset_actors()
	inside = false
	in_tunnel = false
	on_ferry = false
	photo_mode = false
	free_camera = false
	apply_settings()
	money = 250
	wanted = 0
	owned = [0,Car.RANGE_ROVER_SPORT]
	unlocks = []
	outfit = 0
	clear_destination()
	missions.current.clear()
	missions.completed.clear()
	climate.restore({}, {})
	free_explore = mode == "free"
	electric_plate_serial = 0
	ordinary_plate_serial = 0
	sandbox = false
	flight_ghost = false
	var saved := save_cache if mode == "continue" else {}
	var pos := start_position()
	if not saved.is_empty():
		var p: Array = saved.position
		var restored := Vector3(p[0], clampf(p[1], 0.05, 2.0), p[2])
		if world.in_bounds(restored) and not world.is_water(restored):
			pos = restored
		money = maxi(0, int(saved.get("money", 250)))
		electric_plate_serial = maxi(0,int(saved.get("electric_plate_serial",0)))
		ordinary_plate_serial = maxi(0,int(saved.get("ordinary_plate_serial",0)))
		climate.restore(saved.get("environment"),saved)
		if saved.get("owned") is Array:
			owned = saved.owned.duplicate()
			if not owned.has(Car.RANGE_ROVER_SPORT):
				owned.append(Car.RANGE_ROVER_SPORT)
		if saved.get("unlocks") is Array:
			unlocks = saved.unlocks.duplicate()
		outfit = clampi(int(saved.get("outfit", 0)), 0, 2)
		if saved.get("completed") is Array:
			missions.completed = saved.completed.duplicate()
		var job: Dictionary = saved.get("mission", {})
		if job.has("id") and int(job.id) >= 0 and int(job.id) < Jobs.JOBS.size():
			missions.start(int(job.id))
			missions.current.merge(job, true)
			if int(job.get("leg", 0)) == 1:
				set_destination(place(Jobs.JOBS[int(job.id)][4], true))
	world.warm(pos)
	player.hero.visible = true
	player.reset_at(pos)
	player.set_driven(false)
	player.style_avatar(outfit)
	camera_mode = 0
	yaw = -2.34
	pitch = -0.24
	player.hero.rotation.y = yaw
	if saved.has("vehicle") and (saved.vehicle.has("model_id") or saved.vehicle.has("model")):
		var road := _parking_for(pos, Car.from_save(saved.vehicle))
		var color := Color.from_string(str(saved.vehicle.get("paint", "")), Color("#458b9d"))
		var vehicle := spawn_car(Car.from_save(saved.vehicle), road.pos, road.yaw, color)
		vehicle.integrity = clampf(float(saved.vehicle.get("integrity", 100)), 0, 100)
		vehicle.restore_plate(str(saved.vehicle.get("plate_text","")))
		enter_vehicle(vehicle)
	else:
		var parking := _parking_for(pos, starting_vehicle)
		var starter := spawn_car(starting_vehicle, parking.pos, parking.yaw, Color("#59636f"))
		if not owned.has(starting_vehicle):
			owned.append(starting_vehicle)
		if parking.has("walk"):
			player.reset_at(parking.walk)
		# The ordinary taxi remains available for taxi jobs, in its own bay.
		var taxi: Dictionary = streets.parking_space(starter.position + Vector3(19,0,14), 3)
		if not taxi.is_empty():
			spawn_car(3, taxi.pos, taxi.yaw, Color("#deb650"))
		if starting_vehicle != Car.MODEL_3:
			var electric_bay: Dictionary = streets.parking_space(starter.position + Vector3(-28,0,25),Car.MODEL_3)
			if not electric_bay.is_empty():
				spawn_car(Car.MODEL_3,electric_bay.pos,electric_bay.yaw,Color("#7f3334"))
	if not is_instance_valid(_owner_rover()):
		var rover_bay := _parking_for(pos, Car.RANGE_ROVER_SPORT)
		spawn_car(Car.RANGE_ROVER_SPORT, rover_bay.pos, rover_bay.yaw)
	started = true
	ui.open("game")
	_camera(1.0, true)
	climate.update_clock = 1.0
	climate.tick(self, 0.0, focus())
	notice(bi("浦东 · 陆家嘴", "Pudong · Lujiazui"))

func apply_settings() -> void:
	world.set_reality(settings.reality_world)
	rendering.apply(self, still_photo)
	audio.levels(settings)
	RenderingServer.global_shader_parameter_set("diagnostic_plain", not settings.custom_surface)

func next_electric_plate() -> String:
	electric_plate_serial += 1
	return "沪AD%05d" % (electric_plate_serial % 100000)

func next_ordinary_plate(model: int) -> String:
	ordinary_plate_serial += 1
	match model:
		4: return "沪D%05d" % (ordinary_plate_serial % 100000)
		5: return "沪M%05d" % (ordinary_plate_serial % 100000)
		6: return "沪A%04d警" % (ordinary_plate_serial % 10000)
	return "沪B%05d" % (ordinary_plate_serial % 100000)

func _parking_for(at: Vector3, model: int) -> Dictionary:
	var parking: Dictionary = streets.parking_space(at, model)
	if parking.is_empty():
		world.warm(start_position())
		parking = streets.parking_space(start_position(), model)
	assert(not parking.is_empty(), "Starting district must have a clear off-lane parking bay")
	return parking

func _owner_rover() -> CharacterBody3D:
	for parked in cars:
		if is_instance_valid(parked) and parked.variant == Car.RANGE_ROVER_SPORT and not parked.is_queued_for_deletion():
			return parked
	return null

func spawn_car(model: int, at: Vector3, direction: float, color := Color("#458b9d")) -> CharacterBody3D:
	if model == Car.RANGE_ROVER_SPORT:
		var existing := _owner_rover()
		if is_instance_valid(existing):
			return existing
	var car := Car.new()
	car.create(self, model, color)
	car.position = at
	car.rotation.y = direction
	add_child(car)
	cars.append(car)
	if cars.size() > 12:
		for old in cars.duplicate():
			if old != driving and old != car and old.variant != Car.RANGE_ROVER_SPORT:
				cars.erase(old)
				old.queue_free()
				break
	return car

func summon(model: int, regenerate := false) -> void:
	if in_tunnel or on_ferry or inside:
		notice(bi("请在地面道路旁召唤车辆", "Summon vehicles from a surface street"))
		return
	if not owned.has(model) and not sandbox and model != 3:
		return
	if model == Car.RANGE_ROVER_SPORT:
		var parked := _owner_rover()
		if is_instance_valid(parked):
			if regenerate and parked != driving:
				var parking: Dictionary = streets.parking_space(focus() + Vector3(6,0,7), model)
				if not parking.is_empty():
					parked.position = parking.pos
					parked.rotation.y = parking.yaw
					parked.velocity = Vector3.ZERO
					parked.speed = 0.0
			set_destination(parked.position)
			notice(bi("已标记现有路虎的位置", "Marked your parked Range Rover"))
			return
	var near: Dictionary = streets.parking_space(focus() + Vector3(6,0,7), model)
	if near.is_empty():
		notice(bi("附近没有空闲停车位", "No clear parking bay nearby"))
		return
	var car := spawn_car(model, near.pos, near.yaw, Color("#5d6671") if model != 3 else Color("#deb650"))
	notice(bi("车辆已停在附近道路", "Vehicle parked on a nearby street"))
	set_destination(car.position)

func enter_vehicle(car) -> void:
	player.flight.stop(player)
	driving = car
	car.use_driver(true)
	player.set_driven(true)
	yaw = car.rotation.y
	camera_mode = 0
	feedback("ui", car.position)

func leave_vehicle(force := false) -> void:
	if not is_instance_valid(driving):
		return
	if not force and absf(driving.speed) > 4.0:
		notice(bi("减速后下车", "Slow down before exiting"))
		return
	var car: CharacterBody3D = driving
	var side := car.global_basis.x * (float(driving.size.x) * 0.54 + 0.55)
	var exit: Vector3 = car.position - side + Vector3.UP * 0.16
	var params := PhysicsRayQueryParameters3D.create(car.position + Vector3.UP * 0.8, exit + Vector3.UP * 0.8, 1)
	if not get_world_3d().direct_space_state.intersect_ray(params).is_empty():
		exit = car.position + side + Vector3.UP * 0.16
	car.use_driver(false)
	driving = null
	player.set_driven(false)
	player.position = exit
	camera_mode = 0

func toggle_car() -> void:
	if metro.active():
		return
	if on_ferry or inside or player.flight.active:
		return
	if driving != null:
		leave_vehicle()
		return
	var nearest = null
	var distance := 5.8
	for car in cars:
		var dist := car.position.distance_to(player.position)
		if dist < distance:
			nearest = car
			distance = dist
	if nearest != null:
		enter_vehicle(nearest)
	else:
		notice(bi("靠近停放的车辆后上车", "Approach a parked vehicle to enter"))

func motion() -> Vector2:
	var value := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_vector.length_squared() > 0.01:
		value = touch_vector
	if driving != null:
		value.x += float(flag("steer_right")) - float(flag("steer_left"))
		value.y += float(flag("reverse")) - float(flag("accelerate"))
		var forward := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
		var reverse := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
		value.y += reverse - forward
		if settings.gyro and OS.has_feature("android"):
			var gyro := Input.get_accelerometer()
			if gyro.length_squared() > 1.0:
				value.x += clampf(gyro.x / 4.5, -0.88, 0.88)
	return value.limit_length(1.0) if driving == null else value.clamp(-Vector2.ONE, Vector2.ONE)

func flag(action: String) -> bool:
	return bool(touch_flags.get(action, false)) or (InputMap.has_action(action) and Input.is_action_pressed(action))

func consume(action: String) -> bool:
	if pressed.has(action):
		pressed.erase(action)
		return true
	return false

func press_action(action: String) -> void:
	if not is_playing() and action != "pause":
		return
	if action in ["jump", "horn"]:
		if not player.flight.active:
			pressed[action] = true
		return
	match action:
		"vehicle": toggle_car()
		"flight":
			if driving == null and not inside and not in_tunnel and not on_ferry and not metro.active() and not free_camera and player.down <= 0:
				pressed.erase("jump")
				player.flight.toggle(player)
		"flight_faster", "flight_slower":
			if player.flight.active:
				player.flight.adjust(player, 1 if action == "flight_faster" else -1)
		"flight_glide":
			if player.flight.active:
				player.flight.gliding = not player.flight.gliding
		"interact":
			if not player.flight.active:
				interact()
		"camera": camera_mode = (camera_mode + 1) % (3 if driving != null else 2)
		"map", "phone": ui.open(action)
		"pause":
			if ui.screen == "game":
				ui.open("pause")
			elif started:
				ui.open("game")
		"capture": capture()
		"debug": ui.debug = not ui.debug

func look(delta: Vector2) -> void:
	if is_playing():
		yaw -= delta.x * 0.0044 * float(settings.camera)
		pitch = clampf(pitch - delta.y * 0.0044 * float(settings.camera), -1.16, 1.03)

func _unhandled_input(event: InputEvent) -> void:
	if still_photo:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			ui.open("pause")
			return
		if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			photography.rotate(self,event.relative)
		elif event is InputEventScreenDrag:
			photography.rotate(self,event.relative)
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			photography.zoom(self,-.11 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .11)
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	if event is InputEventMouseButton and event.pressed and is_playing():
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			if not OS.has_feature("mobile"):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			camera_distance = clampf(camera_distance + (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0), 2.5, 12)
	if event is InputEventJoypadMotion and is_playing() and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		if absf(event.axis_value) > 0.17:
			get_viewport().set_input_as_handled()
	for action in ["jump", "vehicle", "interact", "camera", "map", "phone", "pause", "horn", "capture", "debug", "flight", "flight_faster", "flight_slower", "flight_glide"]:
		if event.is_action_pressed(action, false):
			press_action(action)

func focus() -> Vector3:
	if on_ferry:
		return world.boat.position
	if driving != null:
		return driving.position
	return player.position

func flight_region() -> String:
	var at: Vector3 = player.position
	if world.is_water(at):
		return bi("黄浦江", "Huangpu River")
	return bi("外滩 · 浦西", "The Bund · Puxi") if at.x < -800 else bi("陆家嘴 · 浦东", "Lujiazui · Pudong")

func _camera(delta: float, snap := false) -> void:
	if free_camera:
		var v := motion()
		free_position += Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(v.x, 0, v.y) * delta * 24.0 * speed_scale
		camera.position = free_position
		camera.rotation = Vector3(pitch, yaw, 0)
		camera.near = Quality.camera_near(camera.position.y, false, true)
		return
	var base := focus()
	var car_view: bool = driving != null
	if car_view and absf(driving.speed) > 5.0 and not flag("steer_left") and not flag("steer_right") and camera_mode == 0:
		yaw = lerp_angle(yaw, driving.rotation.y, 1.0 - exp(-delta * 0.52))
	var airborne: bool = player.flight.active
	var rush := smoothstep(18.0, 150.0, player.velocity.length()) if airborne else 0.0
	camera.fov = lerpf(camera.fov, 64.0 + rush * 18.0, 1.0 - exp(-delta*4.5))
	var target := base + Vector3.UP * (1.88 if car_view else 1.48)
	if on_ferry:
		target.y += 2.5
	var direction := Basis.from_euler(Vector3(pitch, yaw, 0))
	var desired := target + direction.z * (camera_distance + (2.3 if car_view else rush * 2.8))
	if camera_mode > 0:
		desired = target - direction.z * 0.12
		camera.rotation = Vector3(pitch, yaw, 0)
		if car_view:
			desired = driving.to_global(Vector3(0, driving.size.y * (0.87 if camera_mode == 1 else 0.65), -driving.size.z * (0.20 if camera_mode == 1 else 0.57)))
			if camera_mode == 1 and driving.imported:
				if driving.variant == Car.IONIQ_5:
					desired = driving.shell.to_global(Car.Ioniq.DRIVER_EYE)
				elif driving.variant == Car.MODEL_3:
					desired = driving.shell.to_global(Car.Model3.DRIVER_EYE)
				elif driving.variant == Car.RANGE_ROVER_SPORT:
					desired = driving.shell.to_global(Car.RangeRover.DRIVER_EYE)
	else:
		var params := PhysicsRayQueryParameters3D.create(target, desired, Metro.PUBLIC_COLLISION if metro.active() else (1 | 16))
		var ray := get_world_3d().direct_space_state.intersect_ray(params)
		if not ray.is_empty():
			desired = ray.position + ray.normal * 0.23
	var smoothing := 1.0 if snap or camera_mode > 0 else 1.0 - exp(-delta * 15.0)
	camera.position = camera.position.lerp(desired, smoothing)
	camera.near = Quality.camera_near(camera.position.y, camera_mode > 0, airborne)
	if camera_mode == 0 and camera.position.distance_squared_to(target) > 0.001:
		camera.look_at(target)
		if airborne:
			camera.rotation.z += player.flight.pose.y * .18
	player.hero.visible = not car_view and camera_mode == 0 and not on_ferry

func _physics_process(delta: float) -> void:
	if world == null:
		return
	var at := focus()
	var stream_origin := camera.global_position if still_photo else (metro.save_position() if metro.active() else (interior_return if inside else at))
	var lead: Vector3 = player.velocity if is_playing() and player.flight.active and not still_photo else Vector3.ZERO
	world.stream(Vector3(-645, 0, -521) if is_instance_valid(ui) and ui.screen == "title" else stream_origin, delta, lead)
	audio.flight_wind(lead.length())
	camera.far = maxf(rendering.draw_distance(), stream_origin.y + 3400.0) if stream_origin.y > 120.0 else rendering.draw_distance()
	climate.tick(self, delta, at)
	reflection.update_view(self, delta)
	world.set_tunnel_view(in_tunnel)
	if not is_playing():
		return
	metro.check_walk_in()
	if metro.active():
		metro.tick(delta)
		_camera(delta)
		return
	world.move_ferry(delta)
	if not inside and at.y < 160.0:
		streets.tick(delta, at)
	elif at.y >= 160.0:
		streets.cull_for_altitude()
	_camera(delta)
	if not world.in_bounds(at) and not inside:
		respawn()
		return
	gate_delay = maxf(0, gate_delay - delta)
	if on_ferry:
		player.position = world.boat.position + Vector3.UP * 1.50
		if world.ferry_pause > 0 and world.ferry_station != departed_station:
			var landing: Vector3 = world.ferry_path[0] if world.ferry_station == 0 else world.ferry_path[-1]
			on_ferry = false
			player.set_driven(false)
			teleport(landing + Vector3.UP * 0.83)
			missions.event("ferry", landing)
	elif in_tunnel and gate_delay == 0:
		for index in 2:
			if at.distance_to(world.last_end(index)) < 5.7:
				cross_gate(index)
				break
	if in_tunnel and at.y < -37:
		respawn()
	missions.tick(at, delta)
	_update_wanted(delta, at)
	save_clock += delta
	if save_clock >= 35.0:
		save_clock = 0.0
		save_game(false)
	route_clock += delta
	if destination.is_finite() and route_clock >= 2.8:
		route_clock = 0.0
		_update_route(at)

func _process(delta: float) -> void:
	if still_photo:
		photography.navigate(self,delta)
		return
	if not is_playing():
		return
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if joy.length_squared() > 0.035:
		look(joy * delta * 840.0)
	rendering.tick(self, delta)

func place(key: String, roadside := true) -> Vector3:
	for entry in world.data.landmarks:
		if entry[0] == key:
			var p := Vector3(entry[3][0], 0.08, entry[3][1])
			return streets.spawn_space(p).pos if roadside else p
	return start_position()

func set_destination(at: Vector3) -> void:
	destination = at
	_update_route(focus())
	route_clock = 0.0

func clear_destination() -> void:
	destination = Vector3.INF
	itinerary.clear()

func _update_route(at: Vector3) -> void:
	itinerary = streets.route(at, destination)

func teleport(at: Vector3) -> void:
	if metro.active() or not world.in_bounds(at):
		return
	world.warm(at)
	var actor: CharacterBody3D = driving if driving != null else player
	if actor == player:
		player.flight.stop(player)
	actor.position = at
	actor.velocity = Vector3.ZERO
	if driving != null:
		driving.speed = 0.0
	if camera.is_inside_tree():
		camera.position = actor.position + Vector3(0, 2.8, 4.5)

func interact() -> void:
	if metro.active():
		metro.interact()
		return
	var at := focus()
	if inside:
		inside = false
		teleport(interior_return)
		return
	if on_ferry:
		return
	if in_tunnel and gate_delay <= 0:
		for index in 2:
			if at.distance_to(world.last_end(index)) < 15.0:
				cross_gate(index)
				return
	if in_tunnel:
		return
	if driving == null:
		for index in 2:
			var dock: Vector3 = world.ferry_path[0] if index == 0 else world.ferry_path[-1]
			if at.distance_to(dock) < 30:
				if world.ferry_pause > 0 and world.ferry_station == index:
					on_ferry = true
					player.set_driven(true)
					departed_station = index
					world.ferry_pause = minf(2.4, world.ferry_pause)
					audio.play_spatial("ferry", world.boat.position, -4)
					return
				notice(bi("轮渡正在江上航行 · 请稍候", "The ferry is crossing · wait at the dock"))
				return
		if at.distance_to(cafe_entrance()) < 7.0:
			_open_cafe()
			return
		if at.distance_to(apartment_entrance()) < 7.0:
			if unlocks.has("apartment"):
				_open_apartment()
			else:
				notice(bi("在手机车库与收藏中解锁住所", "Unlock the apartment in Garage & collection"))
			return
		for entry in streets.people:
			if entry.node.position.distance_to(at) < 3.7:
				notice([bi("沿江走一走，晚上灯光很好看。", "Walk along the river after dark. The lights are worth it."), bi("过江可以搭轮渡，也可以走延安东路隧道。", "Take the ferry or the Yan’an Tunnel to cross."), bi("去陆家嘴中心绿地看看吧。", "Have you seen Lujiazui Central Green?")].pick_random())
				return
	notice(bi("这里没有可交互的对象", "Nothing to interact with here"))

func interaction_hint() -> String:
	if metro.active():
		return metro.hint()
	var at := focus()
	if inside:
		return bi("E  ·  返回街道", "E  ·  Return to the street")
	if on_ferry:
		return bi("黄浦江轮渡 · 正在航行", "Huangpu ferry · Crossing")
	if in_tunnel:
		return bi("旧版辅助过江", "Legacy assisted crossing")
	if legacy_tunnel_index() >= 0:
		return bi("旧版辅助过江 · 通过城市地图操作", "Legacy assisted crossing · open the city map")
	if driving == null:
		var metro_hint := metro.surface_hint(at)
		if not metro_hint.is_empty():
			return metro_hint
		if at.distance_to(cafe_entrance()) < 7:
			return bi("E  ·  进入滨江咖啡馆", "E  ·  Enter Riverside Café")
		if at.distance_to(apartment_entrance()) < 7:
			return bi("E  ·  城市公寓", "E  ·  City apartment")
		if at.distance_to(world.ferry_path[0]) < 30 or at.distance_to(world.ferry_path[-1]) < 30:
			return bi("E  ·  轮渡码头", "E  ·  Ferry dock")
		for car in cars:
			if at.distance_to(car.position) < 5.8:
				return bi("F  ·  上车", "F  ·  Enter vehicle")
	return ""

func cafe_entrance() -> Vector3:
	return start_position() + Vector3(4.5, 0, 6.6)

func apartment_entrance() -> Vector3:
	return place("green", true) + Vector3(3.4, 0, 8.2)

func _add_entrance_signs() -> void:
	for record in [[cafe_entrance(), "滨江咖啡馆  /  RIVERSIDE CAFÉ"], [apartment_entrance(), "城市公寓  /  CITY APARTMENT"]]:
		var post := Node3D.new()
		post.position = record[0]
		add_child(post)
		var sign := Label3D.new()
		sign.font = preload("res://assets/textures/city-font.otf")
		sign.text = record[1]
		sign.font_size = 48
		sign.outline_size = 12
		sign.pixel_size = 0.008
		sign.position.y = 2.50
		sign.modulate = Color("#ffe3bf")
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.visibility_range_end = 55.0
		post.add_child(sign)
		A.cylinder(post, Vector3(0, 0.71, 0), 1.42, 0.065, 0.050, A.material(Color("#698783")), 8)
		A.box(post, Vector3(0, 1.53, 0), Vector3(0.45, 0.49, 0.10), A.material(Color("#a7744b")))

func _open_apartment() -> void:
	if apartment_root == null:
		apartment_root = Node3D.new()
		apartment_root.name = "CityApartment"
		apartment_root.position = Vector3(22, 680, 0)
		add_child(apartment_root)
		var oak := A.material(Color("#a98360"))
		var plaster := A.material(Color("#e8d7bc"))
		var fabric := A.material(Color("#41686a"))
		A.box(apartment_root, Vector3(0, -0.18, 0), Vector3(9, 0.34, 10), oak)
		A.collider(apartment_root, Vector3(0, -0.18, 0), Vector3(9, 0.34, 10))
		A.box(apartment_root, Vector3(0, 3.6, 0), Vector3(9, 0.24, 10), plaster)
		for side in [-1, 1]:
			A.box(apartment_root, Vector3(side * 4.45, 1.7, 0), Vector3(0.24, 3.4, 10), plaster)
			A.collider(apartment_root, Vector3(side * 4.45, 1.7, 0), Vector3(0.24, 3.4, 10))
			A.box(apartment_root, Vector3(0, 1.7, side * 4.95), Vector3(9, 3.4, 0.23), plaster)
			A.collider(apartment_root, Vector3(0, 1.7, side * 4.95), Vector3(9, 3.4, 0.23))
		A.box(apartment_root, Vector3(-2.1, 0.30, -3.3), Vector3(2.3, 0.60, 2.9), fabric)
		A.box(apartment_root, Vector3(-2.1, 0.64, -4.24), Vector3(2.1, 0.15, 0.6), plaster)
		A.box(apartment_root, Vector3(3.4, 0.42, -0.85), Vector3(1.1, 0.84, 3.2), oak)
		A.box(apartment_root, Vector3(0, 0.035, 1), Vector3(3.3, 0.03, 5), fabric)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 3.1, 0)
		light.light_color = Color("#ffcb9d")
		light.omni_range = 12
		light.light_energy = 2.7
		apartment_root.add_child(light)
	interior_return = apartment_entrance()
	inside = true
	player.position = apartment_root.position + Vector3(0, 0.15, 3.2)
	player.velocity = Vector3.ZERO
	_camera(1.0, true)
	notice(bi("城市公寓", "City apartment"))

func buy_unlock(item: String, cost: int) -> bool:
	if unlocks.has(item):
		return true
	if money < cost and not infinite_money:
		notice(bi("余额不足", "Insufficient funds"))
		return false
	if not infinite_money:
		money -= cost
	unlocks.append(item)
	save_game(false)
	return true

func _open_cafe() -> void:
	if interior_root == null:
		interior_root = Node3D.new()
		add_child(interior_root)
		interior_root.position = Vector3(0, 680, 0)
		var oak := A.material(Color("#a47e63"))
		var tile := A.material(Color("#595c5c"))
		var wall := A.material(Color("#e1d1b4"))
		A.box(interior_root, Vector3.DOWN * 0.16, Vector3(12, 0.30, 16), tile)
		A.collider(interior_root, Vector3.DOWN * 0.17, Vector3(12, 0.35, 16))
		A.box(interior_root, Vector3(0, 3.75, 0), Vector3(12, 0.21, 16), wall)
		for side in [-1, 1]:
			A.box(interior_root, Vector3(side * 6, 1.8, 0), Vector3(0.25, 3.6, 16), wall)
			A.collider(interior_root, Vector3(side * 6, 1.8, 0), Vector3(0.26, 3.6, 16))
			A.box(interior_root, Vector3(0, 1.8, side * 8), Vector3(12, 3.6, 0.25), wall)
			A.collider(interior_root, Vector3(0, 1.8, side * 8), Vector3(12, 3.6, 0.26))
		A.box(interior_root, Vector3(0, 0.55, -5.4), Vector3(7.2, 1.1, 1.05), oak)
		A.collider(interior_root, Vector3(0, 0.55, -5.4), Vector3(7.2, 1.1, 1.05))
		for x in [-3.3, 3.3]:
			for z in [-2.5, 1.5, 5.0]:
				A.cylinder(interior_root, Vector3(x, 0.75, z), 0.10, 0.72, 0.72, oak, 18)
				A.cylinder(interior_root, Vector3(x, 0.34, z), 0.68, 0.10, 0.09, tile)
		for z in [-5, 0, 5]:
			var light := OmniLight3D.new()
			light.position = Vector3(0, 3.38, z)
			light.light_color = Color("#ffcb8d")
			light.light_energy = 1.9
			light.omni_range = 15
			interior_root.add_child(light)
	interior_return = cafe_entrance()
	inside = true
	player.position = interior_root.position + Vector3(0, 0.2, 5.8)
	player.velocity = Vector3.ZERO
	_camera(1.0, true)
	notice(bi("滨江咖啡馆", "Riverside Café"))

func legacy_tunnel_index() -> int:
	if not started or in_tunnel or inside or on_ferry or metro.active() or gate_delay > 0:
		return -1
	for index in 2:
		if focus().distance_to(world.gate(index)) < 15.0:
			return index
	return -1

func start_legacy_tunnel_transfer() -> bool:
	var index := legacy_tunnel_index()
	if index < 0:
		return false
	cross_gate(index)
	return true

func cross_gate(index: int) -> void:
	gate_delay = 3.0
	var end: Vector3 = world.last_end(index)
	var next: Vector3 = world.tunnel[1] if index == 0 else world.tunnel[-2]
	var direction := end.direction_to(next)
	var actor: CharacterBody3D = driving if driving != null else player
	if in_tunnel:
		in_tunnel = false
		teleport(world.gate(index) - direction * 3.0 + Vector3.UP * 0.12)
		direction = -direction
	else:
		in_tunnel = true
		teleport(end + direction * 8.5 + Vector3.UP * 0.11)
	actor.rotation.y = atan2(-direction.x, -direction.z)
	yaw = actor.rotation.y
	notice(bi("旧版辅助过江 · 传送进入", "Legacy assisted crossing · transferred") if in_tunnel else bi("已结束辅助过江", "Assisted crossing complete"))

func collision_offence(impact: float, collider: Object) -> void:
	if impact < 4.5 or collider == null:
		return
	if collider is CharacterBody3D and collider.collision_layer in [4, 8]:
		wanted_meter += impact
		if wanted_meter > 10.0:
			wanted_meter = 0
			set_wanted(wanted + 1)
	if impact > 13.5:
		player.damage(impact * 0.62)

func set_wanted(level: int) -> void:
	var enabled: bool = settings.wanted and not free_explore
	var n := clampi(level, 0, 5) if enabled else 0
	if wanted != n:
		wanted = n
		heat_timer = 22.0 + n * 5.0
		feedback("wanted", focus())

func _update_wanted(delta: float, at: Vector3) -> void:
	if not settings.wanted or free_explore:
		wanted = 0
		return
	if wanted <= 0:
		return
	var distance: float = streets.nearby_police(at)
	if distance > 52.0 or in_tunnel:
		heat_timer -= delta
		if heat_timer <= 0.0:
			set_wanted(wanted - 1)
	if distance < 13.0 and (driving == null or absf(driving.speed) < 2.2):
		arrest_timer += delta
		if arrest_timer > 5:
			money = maxi(0, money - 100)
			respawn()
			notice(bi("追捕结束 · 扣除 ¥100", "Pursuit ended · ¥100 deducted"))
	else:
		arrest_timer = 0.0

func respawn() -> void:
	metro.reset()
	leave_vehicle(true)
	in_tunnel = false
	on_ferry = false
	inside = false
	set_wanted(0)
	arrest_timer = 0.0
	world.warm(start_position())
	player.set_driven(false)
	player.reset_at(start_position())

func feedback(event: String, at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if int(feedback_clock.get(event, 0)) > now:
		return
	feedback_clock[event] = now + 190
	var sound_map := {"flight_land":"step", "flight_hit":"impact", "land":"step", "hurt":"impact", "crash":"impact", "crash_heavy":"impact", "brake":"skid", "drift":"skid", "bump":"step", "thunder":"thunder", "complete":"complete"}
	if sound_map.has(event):
		audio.play_spatial(sound_map[event], at, -3.0 if event in ["thunder", "crash_heavy"] else -7.0)
	if event == "hurt" and ui != null:
		ui.hurt()
	if settings.vibration and OS.has_feature("android") and VIBE.has(event):
		var pattern: Array = VIBE[event]
		var intensity: float = clampf(float(settings.intensity) * float(pattern[1]), 0, 1)
		if intensity > 0.01:
			Input.vibrate_handheld(int(pattern[0]), intensity)
			if event in ["complete", "wanted", "crash_heavy"]:
				var pause := 0.17 if event == "crash_heavy" else 0.13
				get_tree().create_timer(pause).timeout.connect(func():
					if is_inside_tree() and settings.vibration and float(settings.intensity) > 0.01:
						Input.vibrate_handheld(43 if event == "complete" else 27, intensity * 0.58)
				)

func notice(message: String) -> void:
	notice_text = message
	notice_until = Time.get_ticks_msec() + 4000
	if ui != null:
		ui.show_notice()

func save_game(show := true) -> void:
	if not started:
		return
	var p := start_position() if in_tunnel or inside or on_ferry or world.is_water(focus()) else focus()
	if metro.active():
		p = metro.save_position()
	# Existing saves restore to ground level. Keep that behavior for airborne saves.
	if player.flight.active:
		p.y = .15
	var saved := {
		"position":[p.x,p.y,p.z], "hour":climate.previous_weather.x if climate.noonday_theme else climate.hour,
		"weather":int(climate.previous_weather.y) if climate.noonday_theme else climate.weather, "solar_day":climate.day_index,
		"environment":climate.snapshot(), "settings":settings.duplicate(true), "money":money, "electric_plate_serial":electric_plate_serial,"ordinary_plate_serial":ordinary_plate_serial, "mission":missions.current.duplicate(true),
		"completed":missions.completed.duplicate(), "owned":owned.duplicate(), "unlocks":unlocks.duplicate(), "outfit":outfit,
	}
	if driving != null:
		saved.vehicle = {"model":driving.variant, "model_id":Car.TYPES[driving.variant], "paint":driving.paint.to_html(), "integrity":driving.integrity}
		if not driving.plate_text.is_empty():
			saved.vehicle.plate_text = driving.plate_text
	if Storage.write(saved) == OK:
		save_cache = saved
		if show:
			notice(bi("存档已写入本机", "Saved on this device"))
	elif show:
		notice(bi("无法保存 · 请检查可用空间", "Could not save · Check free storage"))

func capture() -> void:
	if not started or DisplayServer.get_name() == "headless":
		return
	ui.visible = false
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	ui.visible = true
	DirAccess.make_dir_recursive_absolute("user://photos")
	var path := "user://photos/Shanghai-%s.png" % int(Time.get_unix_time_from_system())
	if image.save_png(path) == OK:
		missions.event("photo", focus())
		notice(bi("照片已保存 · 应用本地目录", "Photo saved in local app storage"))

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and started:
		save_game(false)

func save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("settings", key, settings[key])
	config.save("user://preferences.cfg")
