extends RefCounted

const Quality = preload("res://systems/quality.gd")

var active := false
var entry: Dictionary
var look := Vector2.ZERO
var flight_height := 0.0
var taking := false
var cinema := false
var resolution := 1920
var orbiting := false
var center := Vector3.ZERO
var radius := 100.0
const MAX_ALTITUDE := 2000.0

func enter(game) -> void:
	if active:
		return
	entry = {
		"climate":game.climate.snapshot(), "noon_lock":game.settings.lock_noon, "camera":game.camera.global_transform, "fov":game.camera.fov,
		"clip_near":game.camera.near, "hour":game.climate.hour, "weather":game.climate.weather, "wet":game.climate.wetness,
		"night":game.climate.night, "sat":game.climate.environment.adjustment_saturation,
		"contrast":game.climate.environment.adjustment_contrast,
		"brightness":game.climate.environment.adjustment_brightness,
	}
	look = Vector2(game.camera.rotation.y, game.camera.rotation.x)
	flight_height = 0.0
	orbiting = false
	active = true
	cinema = false
	game.still_photo = true
	game.apply_settings()

func leave(game) -> void:
	if not active:
		return
	active = false
	cinema = false
	game.still_photo = false
	game.camera.global_transform = entry.camera
	game.camera.fov = entry.fov
	game.camera.near = entry.clip_near
	game.climate.restore(entry.climate,{})
	game.settings.lock_noon = entry.noon_lock
	game.climate.night = entry.night
	game.climate.environment.adjustment_saturation = entry.sat
	game.climate.environment.adjustment_contrast = entry.contrast
	game.climate.environment.adjustment_brightness = entry.brightness
	game.apply_settings()

func rotate(game, delta: Vector2) -> void:
	look.x -= delta.x*.0038
	look.y = clampf(look.y - delta.y*.0038, -1.568,1.48)
	if orbiting:
		_update_orbit(game)
	else:
		game.camera.rotation = Vector3(look.y,look.x,0)

func _update_orbit(game) -> void:
	var view := Basis.from_euler(Vector3(look.y,look.x,0))
	var camera_at := center+view.z*radius
	camera_at.y = clampf(camera_at.y,1.5,MAX_ALTITUDE)
	game.camera.position = game.world.flight_boundary(camera_at)
	if game.camera.position.distance_squared_to(center) > .01:
		game.camera.look_at(center if absf(view.z.y)<.9999 else center+Vector3(.001,0,0))

func orbit_site(game, at: Vector3, distance := 180.0) -> void:
	if game.metro.active():
		return
	orbiting = true
	center = at
	radius = distance
	look.y = -.39
	_update_orbit(game)

func zoom(game, amount: float) -> void:
	if orbiting:
		radius = clampf(radius*exp(amount),12,2250)
		_update_orbit(game)
	else:
		game.camera.fov = clampf(game.camera.fov*exp(amount),20,100)

func set_altitude(game, altitude: float) -> void:
	if game.metro.active():
		return
	orbiting = false
	game.camera.position.y = clampf(altitude,1.5,MAX_ALTITUDE)
	game.camera.near = Quality.camera_near(game.camera.position.y,false,true)

func vertical_view(game) -> void:
	orbiting = false
	look.y = -1.568
	game.camera.rotation = Vector3(look.y,look.x,0)

func map_coordinates(at: Vector3) -> Vector2:
	return Vector2(121.498+float(at.x)/(111319.0*cos(deg_to_rad(31.236))),31.236-float(at.z)/111312.0)

func navigate(game, delta: float) -> void:
	if game.metro.active():
		game.camera.near = .065
		return
	game.camera.near = Quality.camera_near(game.camera.position.y,false,true)
	var movement := Input.get_vector("move_left","move_right","move_up","move_down")
	var rise := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var altitude: float = game.camera.position.y
	var amount := (42.0 if game.flag("sprint") else 8.5)*clampf(1.0+altitude*.015,1.0,15.0)
	if orbiting:
		if movement.length_squared() > .001 or rise != 0.0:
			rotate(game,Vector2(-movement.x,rise)*640.0*delta)
			zoom(game,movement.y*delta)
		return
	pan(game,movement * amount * delta)
	game.camera.position.y = clampf(altitude + (rise*amount + flight_height)*delta, -24.0, MAX_ALTITUDE)

func pan(game, offset: Vector2) -> void:
	if game.metro.active():
		return
	if orbiting:
		rotate(game,Vector2(-offset.x,0)*16.0)
		zoom(game,offset.y*.026)
		return
	var flat := Basis(Vector3.UP, look.x)
	var candidate: Vector3 = game.camera.position + flat * Vector3(offset.x,0,offset.y)
	if game.world.in_bounds(candidate):
		game.camera.position = candidate

func lift(game, meters: float) -> void:
	set_altitude(game,game.camera.position.y+meters)

func filter(game, index: int) -> void:
	var env: Environment = game.climate.environment
	env.adjustment_saturation = [0.90, 0.76, 0.10, 1.0][index]
	env.adjustment_contrast = [1.0, 1.10, 1.18, 0.95][index]
	env.adjustment_brightness = [1.0,0.95,0.97,1.04][index]

func set_cinema(game, enabled: bool) -> void:
	if not active or taking:
		return
	cinema = enabled
	game.rendering.preset = 5 if cinema else maxi(4,clampi(int(game.settings.quality),0,5))
	game.rendering.apply_preset(game)

func frame_size(width: int) -> Vector2i:
	return Vector2i(width, roundi(width / (2.39 if cinema else 16.0/9.0)))

func save(game) -> void:
	if not active or taking or DisplayServer.get_name() == "headless":
		return
	taking = true
	var viewport := SubViewport.new()
	var width := mini(resolution,1920) if OS.has_feature("mobile") or OS.has_feature("web") else resolution
	viewport.size = frame_size(width)
	viewport.world_3d = game.get_world_3d()
	viewport.msaa_3d = Viewport.MSAA_4X if cinema and game.rendering.method==&"forward_plus" else Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	game.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.global_transform = game.camera.global_transform
	camera.keep_aspect = Camera3D.KEEP_WIDTH if cinema else game.camera.keep_aspect
	camera.fov = game.camera.fov
	camera.near = game.camera.near
	camera.far = game.camera.far
	camera.attributes = game.camera.attributes
	camera.environment = game.camera.environment
	camera.current = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	DirAccess.make_dir_recursive_absolute("user://photos")
	var tag := str(int(Time.get_unix_time_from_system())) + "-" + str(Time.get_ticks_msec() % 10000)
	var ok := image != null and image.save_png("user://photos/Shanghai-Photo-%s.png" % tag) == OK
	game.notice(game.bi("已保存高清照片", "High-resolution photo saved") if ok else game.bi("照片保存失败", "Could not save photo"))
	taking = false
