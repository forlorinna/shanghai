extends RefCounted

static func mount_body(car, packed: PackedScene, traffic: bool, longitudinal_scale := 1.0) -> Node3D:
	var body := packed.instantiate() as Node3D
	body.name = "ImportedBody"
	car.shell.add_child(body)
	body.rotation.y = PI * .5
	body.scale.x = longitudinal_scale
	for axle in 2:
		for side in 2:
			var tag := "%d_%d" % [axle,side]
			var spin := body.find_child("Grp_Wheel_Steering_Rotating_"+tag,true,false) as Node3D
			if spin == null:
				body.queue_free()
				car.wheels.clear()
				car.wheel_rest.clear()
				car.wheel_spinning.clear()
				return null
			var hub := spin.get_parent_node_3d()
			car.wheels.append(hub)
			car.wheel_rest.append(position_in(hub,car.shell))
			car.wheel_spinning.append(spin)
	car.cabin_wheel = body.find_child("Grp_Steering",true,false)
	car.driver_door = body.find_child("Grp_Door_Left_0",true,false)
	if is_instance_valid(car.driver_door):
		car.door_closed = car.driver_door.basis
	if is_instance_valid(car.cabin_wheel):
		car.cabin_wheel_rest = car.cabin_wheel.basis
	bind_finishes(car,body,traffic)
	return body

static func bind_finishes(car, body: Node3D, traffic: bool) -> void:
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if traffic:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tag := str(mesh.name).to_lower()
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if original == null:
				continue
			if original.resource_name.to_lower() in ["body","body bonnet"]:
				car.paint_surfaces.append([mesh,i])
			elif tag.contains("license_plate_top_fixture"):
				continue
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

static func position_in(part: Node3D, container: Node3D) -> Vector3:
	var at := Vector3.ZERO
	var node := part
	while node != container:
		at = node.transform * at
		node = node.get_parent_node_3d()
	return at

static func display(parent: Node3D, at: Vector3, words: String, scale_m: float) -> Label3D:
	var display := Label3D.new()
	display.position = at
	display.font_size = 35
	display.pixel_size = scale_m
	display.modulate = Color("#cfeafd")
	display.outline_size = 0
	display.text = words
	parent.add_child(display)
	return display

static func movement(car, delta: float, speed: float, wheel_radius: float) -> void:
	for i in car.wheel_spinning.size():
		if car.wheel_rest[i].z<0.0 and car.active:
			car.wheels[i].rotation.y = -car.steering*.46
		car.wheel_spinning[i].rotate_object_local(Vector3.BACK,speed*delta/wheel_radius)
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
