extends MultiMeshInstance3D

const CAPACITY := 128
var points: Array[Dictionary] = []
var cursor := 0
var next_step := false
var last := Vector3.INF
var clock := 0.0

func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := QuadMesh.new()
	surface.size = Vector2(.245,.62)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/snow_tracks.gdshader")
	surface.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = surface
	multimesh.instance_count = CAPACITY
	for i in CAPACITY:
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0.,-70.,0.)))
		multimesh.set_instance_color(i,Color(0.,0.,0.,0.))

func tick(game, delta: float) -> void:
	clock += delta
	if clock<.10:
		return
	var elapsed := clock
	clock = .0
	for i in range(points.size()-1,-1,-1):
		var item := points[i]
		item.life -= elapsed
		if item.life<=0.0 or game.climate.snow_depth<.08:
			multimesh.set_instance_color(item.slot,Color(0.,0.,0.,0.))
			points.remove_at(i)
		else:
			multimesh.set_instance_color(item.slot,Color(0.,float(item.foot),0.,minf(.60,item.life/19.0*.6)))
	if not game.is_playing() or game.climate.snow_depth<.18 or game.player.flight.active or game.in_tunnel or game.inside or game.on_ferry:
		last = Vector3.INF
		return
	var car: CharacterBody3D = game.driving
	var at: Vector3 = game.focus()
	var moving: bool = absf(car.speed)>.7 if car else game.player.is_on_floor() and game.player.velocity.length()>.32
	if not moving or not last.is_finite() or last.distance_squared_to(at)>64.:
		last = at
		return
	if at.distance_to(last)<(.57 if car else .42):
		return
	var heading := atan2(at.x-last.x,at.z-last.z)
	if car:
		var lateral: Vector3 = car.global_basis.x * float(car.size.x)*.36
		var tail: Vector3 = car.global_basis.z * float(car.size.z)*.35
		for side in [-1.,1.]:
			_deposit(at+tail+lateral*side,heading,false)
	else:
		next_step = not next_step
		_deposit(at+Vector3(cos(heading),0.,-sin(heading))*(.13 if next_step else -.13),heading,true)
	last = at

func _deposit(at: Vector3, heading: float, foot: bool) -> void:
	var params := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.65,at-Vector3.UP*.85,17)
	var hit := get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty() or hit.normal.y<.92:
		return
	var frame := Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,-PI*.5)
	if foot:
		frame = frame.scaled_local(Vector3(.64,.60,1.0))
	multimesh.set_instance_transform(cursor,Transform3D(frame,hit.position+Vector3.UP*.022))
	multimesh.set_instance_color(cursor,Color(0.,float(foot),0.,.60))
	for i in range(points.size()-1,-1,-1):
		if points[i].slot==cursor:
			points.remove_at(i)
			break
	points.append({"slot":cursor,"foot":foot,"life":19.0})
	cursor = (cursor+1)%CAPACITY
