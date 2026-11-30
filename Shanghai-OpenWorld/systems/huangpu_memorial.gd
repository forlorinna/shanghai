extends Node3D

const PBR = preload("res://systems/pbr_materials.gd")
const CJK = preload("res://assets/textures/city-font.otf")
const ANCHOR := Vector3(-1050.710,0,-921.207)
const WEST := Vector3(-.99993,.0,.01190)
const NEAR_LIMIT_M := 220.0
const MESH_DIRECTORY := "res://assets/models/landmarks/"
const MATERIALS := {
	"MemorialGranite": ["granite_news", "#a6a197", .83, 0., .16],
	"MemorialInner": ["granite_news", "#837e71", .87, 0., .08],
	"MemorialWalk": ["bund_granite", "#a49b89", .83, 0., .04],
	"MemorialTreads": ["bund_granite", "#a49b89", .83, 0., .04],
	"MemorialWall": ["bund_granite", "#918475", .89, 0., .08],
	"MemorialJoints": ["granite_news", "#6e675a", .90, 0., .06],
	"MemorialRelief": ["ashlar", "#b2a48e", .84, 0., .20],
	"MemorialBronze": ["metal", "#5b5a50", .62, .22, .02],
	"MemorialLight": ["metal", "#bda479", .52, 0., .16],
	"MemorialLawn": ["concrete", "#566742", .97, 0., .00]
}

func _ready() -> void:
	name = "HuangpuMemorial"
	position = ANCHOR
	for detail in ["near", "far"]:
		var path := MESH_DIRECTORY + "huangpu_memorial_%s.glb" % detail
		var packed := load(path) as PackedScene
		var model := packed.instantiate() as Node3D
		model.name = detail
		model.set_meta("asset_id","huangpu_memorial")
		model.set_meta("source_mesh",path)
		model.set_meta("detail",detail)
		model.set_meta("tile","-5_-4")
		add_child(model)
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			var material_name := part.mesh.surface_get_material(0).resource_name
			if material_name == "MemorialRamp":
				part.hide()
				if detail == "near":
					_attach_collision(part)
				continue
			var recipe: Array = MATERIALS[material_name]
			var kind := 3 if material_name == "MemorialLight" else (1 if material_name == "MemorialBronze" else 0)
			var surface := PBR.make(recipe[0],kind,Color(recipe[1]),recipe[2],recipe[3],1.90)
			surface.set_shader_parameter("bund_wash",recipe[4])
			part.material_override = surface
			part.visibility_range_begin = 0.0 if detail == "near" else NEAR_LIMIT_M
			part.visibility_range_end = NEAR_LIMIT_M if detail == "near" else 0.0
			if detail == "near" and material_name in ["MemorialWalk","MemorialWall","MemorialGranite"]:
				_attach_collision(part)
	_add_inscription()

func _attach_collision(part: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.name = "PublicSurface"
	body.collision_layer = 1 | 16
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := part.mesh.create_trimesh_shape()
	shape.backface_collision = true
	collider.shape = shape
	part.add_child(body)
	body.add_child(collider)

func _add_inscription() -> void:
	var label := Label3D.new()
	label.name = "PublicIdentification"
	label.font = CJK
	label.font_size = 54
	label.pixel_size = .020
	label.rotation.y = atan2(WEST.x,WEST.z)
	label.position = WEST * 9.86 + Vector3.UP * 2.04
	label.text = "上海市人民英雄纪念塔"
	label.modulate = Color("#a8925a")
	label.outline_size = 0
	label.visibility_range_end = 105.0
	add_child(label)
