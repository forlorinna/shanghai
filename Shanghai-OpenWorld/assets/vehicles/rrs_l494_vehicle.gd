extends RefCounted

const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const DRIVER_EYE := Vector3(-.445,1.46,.07)
const NUMBER := "沪B0F016"
const FINISH := Color("#161719")

static func mount(car, traffic: bool) -> bool:
	var resource := "rrs_l494_v10_traffic" if traffic else "rrs_l494_v10_near"
	var scene := load("res://assets/vehicles/models/"+resource+".glb") as PackedScene
	if scene == null:
		return false
	var body := OpenX.mount_body(car,scene,traffic)
	if body == null:
		return false
	if not traffic:
		car.ev_speed_display = OpenX.display(car.shell,Vector3(-.447,1.139,-.412),"0",.00082)
		car.ev_gear_display = OpenX.display(car.shell,Vector3(-.447,1.104,-.412),"P",.00048)
			var rear_plate_lamp := OmniLight3D.new()
		rear_plate_lamp.name = "RearPlateLight"
		rear_plate_lamp.position = Vector3(0,.975,2.475)
		rear_plate_lamp.light_color = Color("#fff4de")
		rear_plate_lamp.light_energy = .22
		rear_plate_lamp.omni_range = .32
		rear_plate_lamp.hide()
		car.shell.add_child(rear_plate_lamp)
		car.plate_light = rear_plate_lamp
	return true

static func movement(car, delta: float, speed: float) -> void:
	OpenX.movement(car,delta,speed,.385)
