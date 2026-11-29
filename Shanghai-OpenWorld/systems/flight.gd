extends RefCounted

const SPEED_KMH := [10.0, 50.0, 150.0, 350.0, 800.0, 1500.0]
const FLIGHT_MASK := 1 | 4 | 16
const HEIGHT := 2000.0
const SANDBOX_HEIGHT := 3500.0
var active := false
var gear := 2
var gliding := false
var landing := false
var takeoff := 0.0
var at_boundary := false
var sonic := false
var ghost := false
var last_clear := Vector3.ZERO
var pose := Vector3.ZERO

func toggle(body) -> void:
	var game = body.game
	if not active:
		active = true
		gear = 2
		last_clear = body.global_position
		takeoff = .66
		body.velocity.y = maxf(4.8, body.velocity.y)
		game.feedback("flight_lift", body.global_position)
		return
	if ghost:
		_set_ghost(body, false)
	if landing:
		landing = false
		return
	if _surface(body).is_empty():
		game.notice(game.bi("下方没有可降落表面", "No landing surface below"))
		return
	takeoff = 0
	gliding = false
	landing = true

func adjust(body, amount: int) -> void:
	gear = clampi(gear + amount, 0, 5 if body.game.sandbox else 4)

func stop(body) -> void:
	if ghost:
		_set_ghost(body, false)
	active = false
	gliding = false
	landing = false
	takeoff = 0
	at_boundary = false
	sonic = false
	pose = Vector3.ZERO
	if is_instance_valid(body.hero):
		body.hero.reset_flight_pose()

func ground_clearance(body) -> float:
	var datum := -.62 if body.game.world.is_water(body.global_position) else 0.0
	return maxf(0.0, body.global_position.y - datum)

func _surface(body) -> Dictionary:
	var point: Vector3 = body.global_position
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP*.15,
		Vector3(point.x, -8.0, point.z), 1 | 16, [body.get_rid()])
	var result: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(ray)
	if not result.is_empty() and (result.normal.y < .66 or result.position.y < -.3):
		result.clear()
	return result

func _set_ghost(body, enable: bool) -> void:
	ghost = enable
	if enable:
		last_clear = body.global_position
		body.collision_mask = 0
		return
	body.collision_mask = FLIGHT_MASK
	if not _clear(body):
		body.global_position = last_clear
		body.velocity = Vector3.ZERO

func _clear(body) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.capsule
	query.transform = body.collider.global_transform
	query.collision_mask = FLIGHT_MASK
	query.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func tick(body, delta: float) -> void:
	var game = body.game
	var use_ghost: bool = game.sandbox and bool(game.flight_ghost) and not landing
	if ghost != use_ghost:
		_set_ghost(body, use_ghost)
	if ghost and body.global_position.distance_squared_to(last_clear) > 9.0 and _clear(body):
		last_clear = body.global_position
	gear = mini(gear, 5 if game.sandbox else 4)
	var cap: float = SPEED_KMH[gear] / 3.6
	var move: Vector2 = game.motion()
	var vertical := float(game.flag("flight_up")) - float(game.flag("flight_down"))
	vertical += Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	vertical = clampf(vertical, -1.0, 1.0)
	var brake: bool = game.flag("flight_hover")
	var heading := Basis(Vector3.UP, game.yaw)
	var aim := Basis.from_euler(Vector3(clampf(game.pitch + .24, -.95, .95), game.yaw, 0))
	var forward := aim.z if absf(vertical) < .05 else heading.z
	var target := (heading.x * move.x + forward * move.y) * cap
	target.y += vertical * minf(50.0, maxf(2.5, cap * .42))
	target = target.limit_length(cap)
	if not brake and gliding and target.length_squared() < .1 and not landing:
		target = -heading.z * minf(cap * .52, maxf(2.0,body.velocity.length() * .93))
		target.y = -minf(cap * .13, 11.0)
	if takeoff > 0:
		takeoff = maxf(0.0, takeoff - delta)
		target.y = maxf(target.y, 7.0)
	if landing and (move.length_squared() > .13 or absf(vertical) > .18):
		landing = false
	if landing:
		var floor := _surface(body)
		if floor.is_empty():
			landing = false
		else:
			var gap: float = maxf(0.0, body.global_position.y - floor.position.y)
			if gap < .11 and body.velocity.length() < 4.0:
				land(body)
				return
			target = Vector3.DOWN * clampf(gap * .84, .6, 32.0)
	if brake:
		landing = false
		takeoff = 0
		target = Vector3.ZERO
	var velocity: Vector3 = body.velocity
	var acceleration := maxf(10.0, cap * .81) if not brake else maxf(37.0, velocity.length() * 3.8)
	velocity = velocity.move_toward(target, acceleration * delta)
	if not ghost and not landing and game.settings.flight_assist and velocity.length() > 22.0:
		var check := KinematicCollision3D.new()
		if body.test_move(body.global_transform, velocity.normalized() * minf(96.0, velocity.length() * .53), check):
			var closing: float = maxf(0.0, -velocity.dot(check.get_normal()))
			if closing > 7.0:
				velocity = velocity.move_toward(velocity.slide(check.get_normal()), (acceleration + closing * 4.2) * delta)
	var now: Vector3 = body.global_position
	var limit: float = SANDBOX_HEIGHT if game.sandbox else HEIGHT
	var predicted: Vector3 = now + velocity * delta
	var bounded: Vector3 = game.world.flight_boundary(predicted)
	bounded.y = move_toward(now.y,limit,maxf(35.0,cap*.3)*delta) if now.y > limit else minf(bounded.y,limit)
	if predicted.distance_squared_to(bounded) > .0001:
		velocity = (bounded - now) / delta
		if not at_boundary:
			game.notice(game.bi("已到达可飞行范围边界", "End of mapped flight area"))
		at_boundary = true
	else:
		at_boundary = false
	if not ghost and bounded.y < 735.0 and not game.world.flight_tile_ready(bounded):
		velocity = Vector3.ZERO
	var collision: KinematicCollision3D
	if ghost:
		body.global_position += velocity * delta
	else:
		# CharacterBody sweeps its capsule along the whole displacement, including at extreme speed.
		collision = body.move_and_collide(velocity * delta, false, .025)
	if collision:
		var normal := collision.get_normal()
		var impact: float = -velocity.dot(normal)
		if normal.y > .66 and (landing or (vertical < -.05 and impact < 9.0)):
			land(body)
			return
		if impact > 4.0:
			game.feedback("flight_hit", body.global_position)
		velocity = velocity.slide(normal) * .77
	body.velocity = velocity
	if body.global_position.y < -10.0:
		game.respawn()
		return
	var speed := velocity.length()
	if speed > 105.0 and not sonic:
		game.feedback("flight_fast", body.global_position)
		sonic = true
	elif speed < 82.0:
		sonic = false
	var horizontal := Vector2(velocity.x,velocity.z).length()
	if horizontal > 1.2:
		body.hero.rotation.y = lerp_angle(body.hero.rotation.y, atan2(-velocity.x,-velocity.z), 1.0-exp(-delta*7.0))
	var tilt := clampf(horizontal/26.0,0.0,1.0)
	var pitch := -tilt * 1.20 + clampf(velocity.y * .013, -.34, .28) * tilt
	var roll := -move.x * tilt * .36
	pose = pose.lerp(Vector3(pitch,roll,tilt), 1.0-exp(-delta*6.0))
	body.hero.fly_pose(pose, landing, brake, takeoff > 0)

func land(body) -> void:
	body.velocity = Vector3.ZERO
	stop(body)
	body.game.feedback("flight_land", body.global_position)
