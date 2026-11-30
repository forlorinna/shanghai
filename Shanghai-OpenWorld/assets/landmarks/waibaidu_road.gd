extends RefCounted
## A single matched visual and collision ribbon connects the two mapped roads.

static func build(root: Node3D, controls: Array[Vector3], width: float, material: Material) -> void:
	var stations: Array[Vector3] = []
	for leg in range(controls.size()-1):
		var a := controls[leg]
		var b := controls[leg+1]
		var count := maxi(1,ceili(Vector2(b.x-a.x,b.z-a.z).length()/1.75))
		for i in count:
			var t := float(i)/count
			var point := a.lerp(b,t)
			point.y = lerpf(a.y,b.y,smoothstep(0.0,1.0,t))
			stations.append(point)
	stations.append(controls.back())
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var distances := PackedFloat32Array([0.0])
	for i in stations.size():
		var along := stations[mini(i+1,stations.size()-1)] - stations[maxi(i-1,0)]
		var side := Vector3(along.z,0,-along.x).normalized()*width*.5
		left.append(stations[i]-side)
		right.append(stations[i]+side)
		if i > 0:
			distances.append(distances[i-1]+stations[i].distance_to(stations[i-1]))
	var collision := PackedVector3Array()
	for i in range(1,stations.size()):
		var uvs := [Vector2(0,distances[i-1]/13.0),Vector2(width/13.0,distances[i-1]/13.0),
			Vector2(width/13.0,distances[i]/13.0),Vector2(0,distances[i]/13.0)]
		var corners := [left[i-1],right[i-1],right[i],left[i]]
		for index in [0,1,2,0,2,3]:
			mesh.set_uv(uvs[index])
			mesh.add_vertex(corners[index])
			collision.append(corners[index])
	mesh.generate_normals()
	mesh.generate_tangents()
	var surface := MeshInstance3D.new()
	surface.name = "DriveDeckSurface"
	surface.mesh = mesh.commit()
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surface)
	var floor := StaticBody3D.new()
	floor.name = "ContinuousDeck"
	floor.collision_layer = 1
	floor.collision_mask = 0
	var data := ConcavePolygonShape3D.new()
	data.set_faces(collision)
	data.backface_collision = true
	var shape := CollisionShape3D.new()
	shape.shape = data
	floor.add_child(shape)
	root.add_child(floor)
