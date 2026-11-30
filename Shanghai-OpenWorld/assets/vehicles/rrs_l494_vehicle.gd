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
		car.ev_speed_display = OpenX.display(car.shell,Vector3(-.363,1.118,-.452),"0",.00082)
		car.ev_gear_display = OpenX.display(car.shell,Vector3(-.196,1.082,-.452),"P",.00048)
	return true

static func movement(car, delta: float, speed: float) -> void:
	OpenX.movement(car,delta,speed,.385)
