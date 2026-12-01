extends RefCounted

const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const Plates = preload("res://assets/vehicles/plates_cn.gd")
const NEAR := "res://assets/vehicles/models/rrs_l494_v10_near.glb"
const MID := "res://assets/vehicles/models/rrs_l494_v10_middle.glb"
const FAR := "res://assets/vehicles/models/rrs_l494_v10_traffic.glb"
const DRIVER_EYE := Vector3(-.445,1.46,.07)
const NUMBER := "沪B0F016"
const FINISH := Color("#1b1c20")

static func mount(car) -> bool:
	var scene := load(NEAR) as PackedScene
	if scene == null:
		return false
	var body := OpenX.mount_body(car,scene,false)
	if body == null:
		return false

	_install_middle(car, body)
	var far_scene := load(FAR) as PackedScene
	if far_scene:
		var far := far_scene.instantiate() as Node3D
		far.name = "DistantBody"
		car.shell.add_child(far)
		far.transform = body.transform
		far.hide()
		car.range_rover_far = far
		OpenX.bind_finishes(car,far,false)
	car.ev_speed_display = OpenX.display(car.shell,Vector3(-.447,1.139,-.412),"0",.00082)
	car.ev_gear_display = OpenX.display(car.shell,Vector3(-.447,1.104,-.412),"P",.00048)
	var lamp := OmniLight3D.new()
	lamp.name = "RearPlateLight"
	lamp.position = Vector3(0,1.043,2.429)
	lamp.light_color = Color("#fff4de")
	lamp.light_energy = .22
	lamp.omni_range = .32
	lamp.hide()
	car.shell.add_child(lamp)
	car.plate_light = lamp
	return true

static func _install_middle(car, body: Node3D) -> void:
	var packed := load(MID) as PackedScene
	if packed == null:
		push_warning("L494 middle LOD missing; high-detail body retained")
		return
	var middle := packed.instantiate() as Node3D
	middle.name = "DrivingBody"
	car.shell.add_child(middle)
	middle.transform = body.transform
	middle.hide()
	var hubs: Array[Node3D] = []
	var wheels: Array[Node3D] = []
	for axle in 2:
		for side in 2:
			var wheel := middle.find_child("Grp_Wheel_Steering_Rotating_%d_%d" % [axle,side],true,false) as Node3D
			if wheel == null:
				middle.queue_free()
				push_warning("L494 middle LOD is missing a wheel pivot")
				return
			hubs.append(wheel.get_parent_node_3d())
			wheels.append(wheel)
	car.range_rover_middle = middle
	car.range_rover_mid_hubs = hubs
	car.range_rover_mid_wheels = wheels
	car.range_rover_mid_door = middle.find_child("Grp_Door_Left_0",true,false)
	car.range_rover_mid_steering = middle.find_child("Grp_Steering",true,false)
	OpenX.bind_finishes(car,middle,false)

static func update_visible_lod(car) -> void:
	var middle: Node3D = car.range_rover_middle
	var game = car.game
	var body: Node3D = car.shell.get_node_or_null("ImportedBody")
	var camera: Camera3D = game.camera
	var external: bool = game.driving == car and game.camera_mode != 1
	var distant: bool = camera.global_position.distance_squared_to(car.global_position) > 64.0
	var use_mid: bool = not game.photo_mode and not game.still_photo and car.door_timer <= 0.0 and (
		external or (game.driving != car and distant))
	if use_mid:
		for index in car.wheels.size():
			car.range_rover_mid_hubs[index].transform = car.wheels[index].transform
			car.range_rover_mid_wheels[index].transform = car.wheel_spinning[index].transform
		if car.range_rover_mid_door and car.driver_door:
			car.range_rover_mid_door.basis = car.driver_door.basis
		if car.range_rover_mid_steering and car.cabin_wheel:
			car.range_rover_mid_steering.basis = car.cabin_wheel.basis
	var far: Node3D = car.range_rover_far
	var use_far: bool = use_mid and is_instance_valid(far) and game.driving!=car and not car.active and (
		camera.global_position.distance_squared_to(car.global_position)>82.0*82.0)
	body.visible = not use_mid
	middle.visible = use_mid and not use_far
	if is_instance_valid(far):
		far.visible = use_far

static func movement(car, delta: float, speed: float) -> void:
	OpenX.movement(car,delta,speed,.386)
