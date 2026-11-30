extends RefCounted

const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const FONT = preload("res://assets/textures/city-font.otf")
const BLUE := Color("#185197")
const INK := Color("#182021")
const WHITE := Color("#f4f4eb")
const YELLOW := Color("#ecaf22")
static var finishes: Dictionary

static func display(value: String, height: float) -> String:
	return value.insert(2,"\n" if height > .20 or value.length()==7 and value.begins_with("沪M") else "·")

static func mount_ev(car, body: Node3D, plate_text: String) -> void:
	for index in 2:
		var original := body.find_child("License_Plate_"+str(index),true,false) as MeshInstance3D
		if original == null:
			continue
		var at := OpenX.position_in(original,car.shell)
		original.hide()
		_mount(car, at, Vector2(.48,.14), "ev", plate_text)

static func mount_ordinary(car) -> void:
	var size: Vector3 = car.size
	match car.variant:
		4:
			_mount(car,Vector3(0,.62,-size.z*.51),Vector2(.44,.14),"bus",car.plate_text)
			_mount(car,Vector3(0,.85,size.z*.51),Vector2(.44,.22),"bus",car.plate_text)
		5:
			_mount(car,Vector3(0,.57,size.z*.51),Vector2(.22,.14),"motorcycle",car.plate_text)
		_:
			var profile := "police" if car.variant == 6 else "small"
			_mount(car,Vector3(0,size.y*.31,-size.z*.51),Vector2(.44,.14),profile,car.plate_text)
			_mount(car,Vector3(0,size.y*.39,size.z*.51),Vector2(.44,.14),profile,car.plate_text)

static func _finish(profile: String) -> StandardMaterial3D:
	if finishes.has(profile):
		return finishes[profile]
	var mat := StandardMaterial3D.new()
	var image := Image.create(128,40,false,Image.FORMAT_RGB8)
	var border := WHITE if profile=="small" else INK
	var base := BLUE if profile=="small" else (YELLOW if profile in ["bus","motorcycle"] else WHITE)
	for y in image.get_height():
		for x in image.get_width():
			var inset := mini(mini(x,image.get_width()-1-x),mini(y,image.get_height()-1-y))
			var fill := base
			if profile == "ev":
				fill = Color("#e5efe0").lerp(Color("#6fb778"),float(y)/(image.get_height()-1))
			image.set_pixel(x,y,border if inset==1 else fill)
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.roughness = .65
	finishes[profile] = mat
	return mat

static func _mount(car, at: Vector3, size: Vector2, profile: String, text: String) -> void:
	var facing := signf(at.z)
	var plate := MeshInstance3D.new()
	plate.name = "ChinesePlate"
	var face := QuadMesh.new()
	face.size = size
	plate.mesh = face
	plate.material_override = _finish(profile)
	plate.position = at+Vector3(0,0,.008*facing)
	plate.rotation.y = PI if facing < 0 else 0.0
	plate.visibility_range_end = 30.0
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.shell.add_child(plate)
	var letters := Label3D.new()
	letters.font = FONT
	letters.font_size = 48
	letters.pixel_size = .00140 if profile == "motorcycle" else .00121
	letters.line_spacing = -10
	letters.modulate = WHITE if profile=="small" else INK
	letters.outline_size = 0
	letters.position.z = .002
	letters.visibility_range_end = 28.0
	letters.set_meta("plate_height",size.y)
	letters.text = display(text.trim_suffix("警") if profile=="police" else text,size.y)
	if profile == "police":
		letters.position.x = -.027
		var mark := letters.duplicate() as Label3D
		mark.text = "警"
		mark.position.x = .152
		mark.modulate = Color("#b3262c")
		plate.add_child(mark)
	plate.add_child(letters)
	car.plate_letters.append(letters)
