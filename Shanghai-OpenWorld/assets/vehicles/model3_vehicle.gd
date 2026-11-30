extends RefCounted

const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const Art = preload("res://scripts/art.gd")
const NEAR = preload("res://assets/vehicles/models/model3_v10_near.glb")
const TRAFFIC = preload("res://assets/vehicles/models/model3_v10_traffic.glb")
const DRIVER_EYE := Vector3(-.462,1.16,.055)

static func mount(car, traffic: bool) -> bool:
	var body := OpenX.mount_body(car,TRAFFIC if traffic else NEAR,traffic)
	if body == null:
		return false
	if not traffic:
		# Match the plane of the imported dashboard display and keep its bezel.
		var panel := Node3D.new()
		panel.position = Vector3(0,.867,-.695)
		panel.rotation.x = -.36
		car.shell.add_child(panel)
		var glass := Art.material(Color("#17222f"),.0,.38)
		Art.box(panel,Vector3.ZERO,Vector3(.378,.174,.004),glass)
		car.ev_speed_display = OpenX.display(panel,Vector3(-.094,.023,.004),"0",.00125)
		car.ev_gear_display = OpenX.display(panel,Vector3(.115,.023,.004),"P",.0008)
		OpenX.display(panel,Vector3(-.094,-.027,.004),"km/h",.00047)
		OpenX.display(panel,Vector3(.026,-.055,.004),"SHANGHAI   DRIVE",.00043)
	return true

static func movement(car, delta: float, speed: float) -> void:
	OpenX.movement(car,delta,speed,.3659)
