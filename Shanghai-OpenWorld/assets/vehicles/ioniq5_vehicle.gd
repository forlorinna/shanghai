extends RefCounted

const SCENE = preload("res://assets/vehicles/models/ioniq5_v10.glb")
const TRAFFIC_SCENE = preload("res://assets/vehicles/models/ioniq5_v10_traffic.glb")
const Art = preload("res://scripts/art.gd")
const DRIVER_EYE := Vector3(-.37,1.25,.12)
const SOURCE_AXLE := 3.0224009
const AXLE := 3.0

static func mount(car, traffic: bool) -> bool:
	var scene: PackedScene = TRAFFIC_SCENE if traffic else SCENE
	var body: Node3D = scene.instantiate()
	body.name = "ImportedBody"
	car.shell.add_child(body)
	body.rotation.y = PI*.5
	body.scale.x = AXLE/SOURCE_AXLE
	for axle in 2:
		for side in 2:
			var tag := "%d_%d" % [axle,side]
			var spin := body.find_child("Grp_Wheel_Steering_Rotating_"+tag,true,false) as Node3D
			if spin == null:
				body.queue_free()
				car.wheels.clear()
				car.wheel_rest.clear()
				car.wheel_spinning.clear()
				return false
			var hub := spin.get_parent_node_3d()
			car.wheels.append(hub)
			car.wheel_rest.append(car.shell.to_local(hub.global_position) if hub.is_inside_tree() else body.transform*hub.position)
			car.wheel_spinning.append(spin)
	car.cabin_wheel = body.find_child("Grp_Steering",true,false)
	car.driver_door = body.find_child("Grp_Door_Left_0",true,false)
	car.door_closed = car.driver_door.basis
	if not traffic:
		car.cabin_wheel_rest = car.cabin_wheel.basis
		_install_displays(car)
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if traffic:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tag := str(mesh.name).to_lower()
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if original == null:
				continue
			if original.resource_name.to_lower()=="body":
				car.paint_surfaces.append([mesh,i])
			elif tag == "interior_static":
				_trim_interior(mesh,i,original)
			elif tag.begins_with("light_low_beam") or tag.begins_with("light_day") or tag.begins_with("light_brake") or tag.begins_with("light_tail"):
				var lamp := original.duplicate() as BaseMaterial3D
				mesh.set_surface_override_material(i,lamp)
				if tag.begins_with("light_low_beam") or tag.begins_with("light_day"):
					car.model_headlights.append(lamp)
				else:
					car.model_brakelights.append(lamp)
			elif tag.begins_with("light_indicator"):
				var signal_mat := original.duplicate() as BaseMaterial3D
				mesh.set_surface_override_material(i,signal_mat)
				car.indicator_materials.append([signal_mat,tag.contains("left")])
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
	car.ev_speed_display = _display(car.shell,Vector3(-.363,1.077,-.585),"0",.00116)
	car.ev_gear_display = _display(car.shell,Vector3(-.101,1.077,-.585),"P",.00068)
	_display(car.shell,Vector3(-.366,1.031,-.584),"km/h",.00045)
	_display(car.shell,Vector3(-.092,1.033,-.584),"ELECTRIC  DRIVE",.00039)

static func _display(parent: Node3D, at: Vector3, words: String, scale_m: float) -> Label3D:
	var display := Label3D.new()
	display.position = at
	display.font_size = 35
	display.pixel_size = scale_m
	display.modulate = Color("#cfeafd")
	display.outline_size = 0
	display.text = words
	parent.add_child(display)
	return display

static func movement(car, delta: float, speed: float) -> void:
	for i in car.wheel_spinning.size():
		if car.wheel_rest[i].z<0.0 and car.active:
			car.wheels[i].rotation.y = -car.steering*.46
		car.wheel_spinning[i].rotate_object_local(Vector3.BACK,speed*delta/.3756)
	if is_instance_valid(car.cabin_wheel):
		car.cabin_wheel.basis = car.cabin_wheel_rest*Basis(Vector3.RIGHT,-car.steering*2.1)
	if is_instance_valid(car.driver_door):
		var phase: float = car.door_timer/.7
		car.driver_door.basis = Basis(Vector3.UP,-sin(PI*phase)*.78)*car.door_closed
	if is_instance_valid(car.ev_speed_display):
		var speed_text := str(roundi(absf(speed)*3.6))
		if car.ev_speed_display.text != speed_text:
			car.ev_speed_display.text = speed_text
		var gear := "P" if not car.active else ("R" if speed < -.25 else "D")
		if car.ev_gear_display.text != gear:
			car.ev_gear_display.text = gear
