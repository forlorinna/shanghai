extends SceneTree

const Tunnel = preload("res://systems/yanan_tunnel.gd")
const Geometry = preload("res://systems/yanan_road_geometry.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(passes: bool, description: String) -> void:
	print("PASS " if passes else "FAIL ", description)
	if not passes:
		failures += 1

func _run() -> void:
	var model := Tunnel.new()
	model.discover()
	var site := Node3D.new()
	root.add_child(site)
	for direction in ["eastbound", "westbound"]:
		var alignment := Geometry.build(model.source, direction, site)
		await physics_frame
		await physics_frame
		var state := site.get_world_3d().direct_space_state
		var floor_hits := 0
		var probes := 0
		var distance_under_river := 0.0
		var maximum_grade := 0.0
		var last: Vector3 = alignment[0].center
		for i in range(1, alignment.size()-1):
			var point: Vector3 = alignment[i].center
			var plan := Vector2(last.x,last.z).distance_to(Vector2(point.x,point.z))
			maximum_grade = maxf(maximum_grade, absf(point.y - last.y) / maxf(.00001, plan))
			last = point
			if i%3 != 0:
				continue
			probes += 1
			if point.y < -16.0:
				distance_under_river += plan*3.0
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP*.60,point - Vector3.UP*.60,1)
			var collision := state.intersect_ray(query)
			if not collision.is_empty() and collision.collider.name == "FloorCollision" and absf(collision.position.y - point.y) < .14:
				floor_hits += 1
		_check(floor_hits == probes, "%s continuous collision at %s of %s stations" % [direction,floor_hits,probes])
		_check(maximum_grade < .086, "%s maximum vertical profile %.5f" % [direction,maximum_grade])
		_check(distance_under_river > 500.0, "%s more than 500m of developed profile below -16m" % direction)
		var start: Vector3 = alignment.front().center
		var finish: Vector3 = alignment.back().center
		_check(absf(start.y)<.08 and absf(finish.y)<.08 and start.distance_to(finish)>1000.0,
			"%s underground geometry connects its two estimated surface endpoints in isolation" % direction)
	print("YANAN_R24_GEOMETRY_RESULT ", failures)
	quit(failures)
