extends Node3D

const Climate = preload("res://systems/climate.gd")
const MATERIALS = preload("res://systems/pbr_materials.gd")
const PATCHES := ["dielectric","glass","stone","reference"]
var climate := Climate.new()
var eye := Camera3D.new()
var locations: Array[Vector3] = []

func _ready() -> void:
	add_child(climate)
	climate.start()
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color("#9a9a9a")
	plain.roughness = .75
	var glass := MATERIALS.make("metal",2,Color("#809eae"),.15,.5,1.5)
	MATERIALS.glazing(glass,"shanghai",false)
	var stone := MATERIALS.make("granite",0,Color("#b5afa0"),.8,0,2.25)
	var bar := plain.duplicate() as StandardMaterial3D
	bar.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in PATCHES.size():
		var card := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.65,1.6,.46)
		card.mesh = box
		card.material_override = [plain,glass,stone,bar][i]
		card.position = Vector3(i * 2.41-3.615,.91,0)
		locations.append(card.position+Vector3(0,0,.235))
		add_child(card)
	var ground := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(24,18)
	ground.mesh = floor_mesh
	ground.material_override = plain
	add_child(ground)
	add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 12
	eye.position = Vector3(0,3.6,10)
	eye.look_at(Vector3(0,.77,0))
	eye.attributes = CameraAttributesPractical.new()
	eye.current = true

func legacy(mode: String) -> void:
	climate.environment.fog_enabled = false
	climate.sun.rotation = Vector3(-deg_to_rad(58.77),0,0)
	climate.sun.shadow_enabled = false
	climate.sun.light_color = Color("#fff5e8")
	climate.sun.light_energy = 0.0 if mode == "ambient" else 1.9116
	climate.environment.ambient_light_color = Color("#bfcedf")
	climate.environment.ambient_light_energy = 0.0 if mode == "sun" else .7332
	climate.environment.tonemap_exposure = .94
	eye.attributes.exposure_multiplier = 1.60 if mode == "exposure" else 1.0
	climate.sky.set_shader_parameter("daylight",1.0)
	climate.sky.set_shader_parameter("coverage",.18)
	RenderingServer.global_shader_parameter_set("wetness",0.0)
	RenderingServer.global_shader_parameter_set("night",0.0)

func calibrated(mode: String) -> void:
	var hour: float = {"dawn":6.0,"morning":9.0,"noon":12.0,"afternoon":15.0,"golden":17.0,"twilight":18.0,"reported":17.0+53.0/60.0,"evening":19.0,"late":22.0,"night":20.0,"midnight":0.0}.get(mode,12.0)
	climate.light_at(hour,Climate.BASE_DATE,.12,false,false,false)
	climate.sun.shadow_enabled = false
	if mode == "sun":
		climate.environment.ambient_light_energy = 0.0
	if mode == "ambient":
		climate.sun.light_energy = 0.0
	eye.attributes.exposure_multiplier = 1.60 if mode == "exposure" else 1.0
	RenderingServer.global_shader_parameter_set("wetness",0.0)
	RenderingServer.global_shader_parameter_set("night",climate.night)

func values(img: Image) -> Dictionary:
	var samples := {}
	for i in locations.size():
		var projected := Vector2i(eye.unproject_position(locations[i]) * (Vector2(img.get_size()) / eye.get_viewport().get_visible_rect().size))
		var average := 0.0
		for y in range(-10,11):
			for x in range(-13,14):
				average += img.get_pixelv(projected+Vector2i(x,y)).get_luminance()
		samples[PATCHES[i]] = average/(21.0*27.0)
	return samples
