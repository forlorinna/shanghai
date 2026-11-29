extends RefCounted

const SCENE = preload("res://assets/vehicles/models/ioniq5_v10.glb")
const DRIVER_EYE := Vector3(-.37,1.32,.02)
const SOURCE_AXLE := 3.0224009
const AXLE := 3.0

static func mount(car) -> bool:
	var body: Node3D = SCENE.instantiate()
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
	car.cabin_wheel_rest = car.cabin_wheel.basis
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		var tag := str(mesh.name).to_lower()
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if original == null:
				continue
			if original.resource_name.to_lower()=="body":
				car.paint_surfaces.append([mesh,i])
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
