extends RefCounted

const OpenX = preload("res://assets/vehicles/openx_vehicle.gd")
const FONT = preload("res://assets/textures/city-font.otf")
static var finish: StandardMaterial3D

static func mount_ev(car, body: Node3D, plate_text: String) -> void:
	if finish == null:
		var colors := Gradient.new()
		colors.set_color(0,Color("#ecf5e5"))
		colors.set_color(1,Color("#67b77a"))
		var image := GradientTexture2D.new()
		image.gradient = colors
		image.width = 512
		image.height = 150
		image.fill_from = Vector2(0,0)
		image.fill_to = Vector2(0,1)
		finish = StandardMaterial3D.new()
		finish.albedo_texture = image
		finish.roughness = .54
	for index in 2:
		var original := body.find_child("License_Plate_"+str(index),true,false) as MeshInstance3D
		if original == null:
			continue
		var at := OpenX.position_in(original,car.shell)
		var facing := signf(at.z)
		original.hide()
		var plate := MeshInstance3D.new()
		plate.name = "ElectricLicense%d" % index
		var face := QuadMesh.new()
		face.size = Vector2(.48,.14)
		plate.mesh = face
		plate.material_override = finish
		plate.position = at+Vector3(0,0,.018*facing)
		plate.rotation.y = PI if facing < 0 else 0.0
		car.shell.add_child(plate)
		var letters := Label3D.new()
		letters.font = FONT
		letters.font_size = 40
		letters.pixel_size = .00180
		letters.modulate = Color("#20372a")
		letters.outline_size = 0
		letters.position.z = .002
		letters.text = plate_text
		plate.add_child(letters)
		car.plate_letters.append(letters)
