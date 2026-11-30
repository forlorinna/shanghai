extends RefCounted
## Collision and render share the same centerline ribbon. The vertical profile
## and section envelope are gameplay estimates; the node order is public OSM.

const Art = preload("res://scripts/art.gd")
const SURFACE_Y := 0.044
const PORTAL_Y := -7.4
const BORE_Y := -22.0
const CEILING := 5.15
const SHOULDER := .60
const LANE_WIDTH := 3.5

static func alignment(source: Dictionary, direction: String) -> Array[Dictionary]:
	var ways: Array = source.routes[direction]
	var raw: Array[Dictionary] = []
	var distance := 0.0
	var enter_bore := 0.0
	var leave_bore := 0.0
	for way: Dictionary in ways:
		var length_before := distance
		for i in range(1, way.points.size()):
			var current: Array = way.points[i-1].local_xz
			var next: Array = way.points[i].local_xz
			var a := Vector2(current[0], current[1])
			var b := Vector2(next[0], next[1])
			var length := a.distance_to(b)
			var count := maxi(1, ceili(length / 2.0))
			for step in count:
				var ratio := float(step) / count
				raw.append({
					"xz": a.lerp(b, ratio), "distance": distance + length * ratio,
					"covered": way.covered, "lanes": way.lanes,
				})
			distance += length
		if way.covered:
			if enter_bore == 0.0:
				enter_bore = length_before
			leave_bore = distance
	var end: Array = ways.back().points.back().local_xz
	raw.append({"xz": Vector2(end[0], end[1]), "distance": distance, "covered": false, "lanes": ways.back().lanes})
	var descent := minf(310.0, (leave_bore-enter_bore)*.33)
	var profile := [
		Vector2(0, SURFACE_Y), Vector2(enter_bore, PORTAL_Y),
		Vector2(enter_bore + descent, BORE_Y), Vector2(leave_bore - descent, BORE_Y),
		Vector2(leave_bore, PORTAL_Y), Vector2(distance, SURFACE_Y),
	]
	var width := float(raw.front().lanes)*LANE_WIDTH*.5 + SHOULDER
	for index in raw.size():
		var station := raw[index]
		var along: Vector2 = raw[mini(index+1,raw.size()-1)].xz - raw[maxi(index-1,0)].xz
		var forward := along.normalized()
		var xz: Vector2 = station.xz
		if index > 0:
			var target := float(station.lanes)*LANE_WIDTH*.5 + SHOULDER
			width = move_toward(width, target, float(station.distance - raw[index-1].distance) * .08)
		station.center = Vector3(xz.x, _height(station.distance, profile), xz.y)
		station.right = Vector3(-forward.y, 0.0, forward.x)
		station.half_width = width
	return raw

static func _height(distance: float, profile: Array) -> float:
	for index in range(1, profile.size()):
		var from: Vector2 = profile[index-1]
		var to: Vector2 = profile[index]
		if distance <= to.x:
			var position := clampf(inverse_lerp(from.x, to.x, distance),0.0,1.0)
			return lerpf(from.y, to.y, smoothstep(0.0,1.0,position))
	return SURFACE_Y

static func build(source: Dictionary, direction: String, parent: Node3D) -> Array[Dictionary]:
	var path := alignment(source, direction)
	var root := Node3D.new()
	root.name = "Yanan_" + direction
	parent.add_child(root)
	var floor := _surface()
	var shells := _surface()
	var strips := _surface()
	var lights := _surface()
	var floor_faces := PackedVector3Array()
	var shell_faces := PackedVector3Array()
	var next_light := 0.0
	var next_dash := 0.0
	for index in range(1, path.size()):
		var a: Dictionary = path[index-1]
		var b: Dictionary = path[index]
		var left_a: Vector3 = a.center - a.right * a.half_width
		var left_b: Vector3 = b.center - b.right * b.half_width
		var right_a: Vector3 = a.center + a.right * a.half_width
		var right_b: Vector3 = b.center + b.right * b.half_width
		_quad(floor, floor_faces, left_a, left_b, right_b, right_a, a.distance, b.distance)
		var rise := Vector3.UP * (CEILING if a.covered else maxf(.82, -float(a.center.y) + .82))
		var rise_b := Vector3.UP * (CEILING if b.covered else maxf(.82, -float(b.center.y) + .82))
		_quad(shells, shell_faces, left_a, left_a + rise, left_b + rise_b, left_b, a.distance, b.distance)
		_quad(shells, shell_faces, right_b, right_b + rise_b, right_a + rise, right_a, a.distance, b.distance)
		if a.covered:
			_quad(shells, shell_faces, right_a + rise, right_b + rise_b, left_b + rise_b, left_a + rise, a.distance, b.distance)
			if a.distance >= next_light:
				next_light = a.distance + 12.0
				var fixture: Vector3 = Vector3.UP * (CEILING - .035)
				var beam_start: Vector3 = a.center + fixture
				var beam_end: Vector3 = a.center.lerp(b.center, .48) + fixture
				_decor(lights, beam_end, beam_start, a.right, .92)
		if a.lanes == 2 and a.distance >= next_dash:
			next_dash = a.distance + 6.0
			_decor(strips, a.center + Vector3.UP*.018, b.center + Vector3.UP*.018, a.right, .07)
	var lane_mat := Art.textured("asphalt", Color("#595957"), .88, 4.0)
	var wall_mat := Art.textured("concrete", Color("#9a9990"), .88, 3.0)
	_mesh(root, "Road", floor, lane_mat)
	_mesh(root, "TunnelWalls", shells, wall_mat)
	_mesh(root, "WhiteLaneDashes", strips, Art.material(Color("#dedfd6")))
	_mesh(root, "CeilingFixtures", lights, Art.material(Color("#fff1d0"), 0.0, .6, true))
	_collider(root, "FloorCollision", floor_faces)
	_collider(root, "WallCollision", shell_faces)
	return path

static func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

static func _quad(surface: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		distance_from: float, distance_to: float) -> void:
	var corners := [a,b,c,d]
	var uvs := [Vector2(0,distance_from),Vector2(0,distance_to),Vector2(b.distance_to(c),distance_to),
		Vector2(a.distance_to(d),distance_from)]
	for index in [0,1,2,0,2,3]:
		surface.set_uv(uvs[index] / 4.0)
		surface.add_vertex(corners[index])
	faces.append_array(PackedVector3Array([a,b,c,a,c,d]))

static func _decor(surface: SurfaceTool, a: Vector3, b: Vector3, right: Vector3, half_width: float) -> void:
	var span := right * half_width
	_quad(surface, PackedVector3Array(), a-span,b-span,b+span,a+span,0.0,1.0)

static func _mesh(parent: Node3D, label: String, surface: SurfaceTool, material: Material) -> void:
	surface.generate_normals()
	surface.generate_tangents()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = surface.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func _collider(parent: Node3D, label: String, faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
