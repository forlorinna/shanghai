extends RefCounted

const SCENE = preload("res://assets/vehicles/models/ioniq5_v10.glb")
const TRAFFIC_SCENE = preload("res://assets/vehicles/models/ioniq5_v10_traffic.glb")
const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const Art = preload("res://scripts/art.gd")
const DRIVER_EYE := Vector3(-.37,1.25,.12)
const SOURCE_AXLE := 3.0224009
const AXLE := 3.0

static func mount(car, traffic: bool) -> bool:
	var scene: PackedScene = TRAFFIC_SCENE if traffic else SCENE
	var body := OpenX.mount_body(car,scene,traffic,AXLE/SOURCE_AXLE)
	if body == null:
		return false
	if not traffic:
		var cabin := body.find_child("Interior_Static",true,false) as MeshInstance3D
		if cabin != null:
			for surface in cabin.mesh.get_surface_count():
				var original := cabin.mesh.surface_get_material(surface) as BaseMaterial3D
				if original != null:
					_trim_interior(cabin,surface,original)
		_install_displays(car)
	return true

static func _trim_interior(mesh: MeshInstance3D, surface: int, original: BaseMaterial3D) -> void:
	var name := original.resource_name
	if name != "Seat_Fabric" and name != "Grey_Plastic":
		return
	var finish := original.duplicate() as BaseMaterial3D
	finish.albedo_color = Color("#b9b4a7") if name == "Seat_Fabric" else Color("#4b4c4c")
	finish.roughness = .86 if name == "Seat_Fabric" else .61
	finish.metallic = 0
	mesh.set_surface_override_material(surface,finish)

# Two hoodless 12-inch display areas based on Hyundai's published 2021
# cockpit layout. The game instruments use original typography and controls.
static func _install_displays(car) -> void:
	var surround := Art.material(Color("#a0a7ac"),.18,.56)
	var screen := Art.material(Color("#111821"),.05,.30)
	Art.box(car.shell, Vector3(-.225,1.065,-.618),Vector3(.56,.139,.038),surround)
	for center in [-.361,-.089]:
		Art.box(car.shell, Vector3(center,1.066,-.595),Vector3(.262,.125,.013),screen)
	car.ev_speed_display = OpenX.display(car.shell,Vector3(-.363,1.077,-.585),"0",.00116)
	car.ev_gear_display = OpenX.display(car.shell,Vector3(-.101,1.077,-.585),"P",.00068)
	OpenX.display(car.shell,Vector3(-.366,1.031,-.584),"km/h",.00045)
	OpenX.display(car.shell,Vector3(-.092,1.033,-.584),"ELECTRIC  DRIVE",.00039)

static func movement(car, delta: float, speed: float) -> void:
	OpenX.movement(car,delta,speed,.3756)
