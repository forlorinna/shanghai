extends Node3D

signal state_changed(snapshot: Dictionary)
const Controls = preload("res://systems/environment_controls.gd")
const CityPalette = preload("res://systems/city_palette.gd")
const CITY_THEME_ZH = CityPalette.NAMES_ZH
const CITY_THEME_EN = CityPalette.NAMES_EN
var controls := Controls.DEFAULTS.duplicate()
var snow_depth := 0.0
var precipitation := Vector4(.12,0.0,0.0,.00022)
var snow: Array[GPUParticles3D] = []
var bund_light := 0.0
var pudong_light := 0.0
var tracks := preload("res://systems/snow_tracks.gd").new()
var bund_facades := preload("res://systems/bund_facade_lighting.gd").new()

const WEATHER_ZH := ["晴天", "多云", "阴天", "小雨", "暴雨", "大雾", "雷暴", "中雨", "薄雾", "小雪", "中雪", "大雪", "暴雪", "雨夹雪"]
const WEATHER_EN := ["Clear", "Partly cloudy", "Overcast", "Light rain", "Downpour", "Dense fog", "Thunderstorm", "Moderate rain", "Mist", "Light snow", "Snow", "Heavy snow", "Blizzard", "Sleet"]
const Solar = preload("res://systems/solar_position.gd")
const BASE_DATE := {"year":2026,"month":9,"day":23}
var hour := 16.25
var day_index := 0
var solar_elevation := 0.0
var noonday_theme := false
var previous_weather := Vector2.ZERO
var weather := 0
var night := 0.0
var wetness := 0.0
var flash := 0.0
var thunder_timer := 9.0
var weather_timer := 0.0
var sun: DirectionalLight3D
var environment: Environment
const SKY = preload("res://shaders/shanghai_sky.gdshader")
const HDR = preload("res://assets/hdri/cloud_layers_1k.exr")
const NIGHT_HDR = preload("res://assets/hdri/shanghai_bund_1k.exr")
const REALITY_SKIES := {
	"dawn":preload("res://assets/runtime/hdri/dawn.exr"),
	"day":preload("res://assets/runtime/hdri/day.exr"),
	"overcast":preload("res://assets/runtime/hdri/overcast.exr"),
	"sunset":preload("res://assets/runtime/hdri/sunset.exr"),
	"night":preload("res://assets/runtime/hdri/night.exr")
}
var sky_capture := ""
var sky: ShaderMaterial
var sky_key := Vector2i(-1, -1)
var sky_theme := -1
var visual_theme := 0
var light_probe: ReflectionProbe
var probe_area := -1
var probe_level := -1
var probe_cooldown := 0.0
var lamp_clock := 0.0
var lamps: Array[SpotLight3D] = []
var rain: GPUParticles3D
var update_clock := 0.0

func start() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	sun.shadow_bias = .10
	sun.shadow_normal_bias = 1.15
	sun.shadow_blur = 1.28
	add_child(sun)
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	sky = ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter("sky_hdr", HDR)
	sky.set_shader_parameter("night_hdr", NIGHT_HDR)
	sky.set_shader_parameter("capture_hdr", REALITY_SKIES.day)
	environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.28
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 4.0
	environment.tonemap_exposure = 1.06
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.90
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)
	light_probe = ReflectionProbe.new()
	light_probe.size = Vector3(82, 38, 82)
	light_probe.origin_offset = Vector3(0, -5, 0)
	light_probe.box_projection = true
	light_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	light_probe.max_distance = 115.0
	light_probe.enable_shadows = false
	light_probe.visible = false
	add_child(light_probe)
	for i in 8:
		var streetlamp := SpotLight3D.new()
		streetlamp.light_color = Color("#ffd9a6")
		streetlamp.light_energy = 4.6
		streetlamp.spot_angle = 54
		streetlamp.spot_range = 15.8
		streetlamp.spot_attenuation = 0.79
		streetlamp.shadow_enabled = false
		streetlamp.hide()
		add_child(streetlamp)
		lamps.append(streetlamp)
	rain = GPUParticles3D.new()
	rain.amount = 1900
	rain.lifetime = 0.82
	rain.visibility_aabb = AABB(Vector3(-18, -18, -18), Vector3(36, 36, 36))
	rain.emitting = false
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(13, 1.2, 13)
	process.direction = Vector3(0.1, -1, 0.055)
	process.spread = 5
	process.initial_velocity_min = 16
	process.initial_velocity_max = 20
	process.gravity = Vector3(0, -3.2, 0)
	rain.process_material = process
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.33, 0.012)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.54, 0.62, 0.67, 0.38)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = material
	rain.draw_pass_1 = drop
	add_child(rain)
	_make_snow()
	add_child(bund_facades)
	add_child(tracks)

func date_at() -> Dictionary:
	return Time.get_date_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(BASE_DATE)+day_index*86400)

func set_city_theme(game, index: int) -> void:
	game.settings.city_theme = clampi(index, 0, CityPalette.THEMES.size()-1)
	game.save_settings()
	update_clock = 1.0
	tick(game, 0.0, game.focus())

func display_hour() -> float:
	return float(CityPalette.THEMES[visual_theme].get("hour", hour))

func display_weather() -> int:
	return int(CityPalette.THEMES[visual_theme].get("weather", weather))

func snapshot() -> Dictionary:
	return {"version":1,"hour":previous_weather.x if noonday_theme else hour,
		"weather":int(previous_weather.y) if noonday_theme else weather,
		"day":day_index,"snow":snow_depth,"wetness":wetness,"controls":controls.duplicate()}

func restore(snapshot_data: Variant, fallback: Dictionary) -> void:
	var values: Dictionary = snapshot_data if snapshot_data is Dictionary and snapshot_data.get("version") == 1 else {}
	noonday_theme = false
	controls = Controls.sanitized(values.get("controls"))
	hour = fposmod(Controls.finite_number(values.get("hour",fallback.get("hour")),16.25),24.)
	weather = clampi(int(Controls.finite_number(values.get("weather",fallback.get("weather")),0)),0,WEATHER_ZH.size()-1)
	day_index = clampi(int(Controls.finite_number(values.get("day",fallback.get("solar_day")),0)),-1000,26700)
	snow_depth = clampf(Controls.finite_number(values.get("snow"),0.),0.,1.)
	wetness = clampf(Controls.finite_number(values.get("wetness"),0.),0.,1.)
	precipitation = _targets()
	weather_timer = 0.0
	flash = 0.0

func date_offset(year: int, month: int, day: int) -> int:
	var first := Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":1})
	var candidate := Time.get_date_dict_from_unix_time(first+(day-1)*86400)
	var valid := candidate if candidate.month == month else Time.get_date_dict_from_unix_time(first+(day-1-int(candidate.day))*86400)
	return roundi(float(Time.get_unix_time_from_datetime_dict(valid)-Time.get_unix_time_from_datetime_dict(BASE_DATE))/86400.)

func apply_controls(game, change: Dictionary, immediate := true) -> void:
	controls = Controls.sanitized(controls.merged(change,true))
	if change.has("hour") or change.has("weather"):
		game.settings.lock_noon = false
		noonday_theme = false
	if change.has("hour"):
		hour = fposmod(float(change.hour),24.)
	if change.has("weather"):
		weather = clampi(int(change.weather),0,WEATHER_ZH.size()-1)
		controls.weather_auto = false if not change.has("weather_auto") else controls.weather_auto
		weather_timer = 0.0
	if change.has("day"):
		day_index = int(change.day)
	if change.has("snow"):
		snow_depth = clampf(float(change.snow),0.,1.)
	if change.has("wetness"):
		wetness = clampf(float(change.wetness),0.,1.)
	if immediate:
		precipitation = _targets()
	update_clock = 1.0
	tick(game,0.0,game.focus())
	state_changed.emit(snapshot())

func preset(game, index: int) -> void:
	var choices := [
		{"hour":12.,"weather":0,"light_mode":0,"clock_locked":true,"weather_locked":true,"day_type":0,"snow":0.,"wetness":0.,"temperature":17.},
		{"hour":19.5,"weather":0,"light_mode":1,"clock_locked":true,"weather_locked":true,"day_type":1,"snow":0.,"wetness":0.,"temperature":16.},
		{"hour":19.5,"weather":11,"light_mode":1,"clock_locked":true,"weather_locked":true,"day_type":1,"snow":.5,"temperature":-3.},
		{"hour":18.08,"weather":1,"light_mode":1,"clock_locked":true,"weather_locked":true,"snow":0.,"temperature":16.},
		{"hour":18.+4./60.,"weather":1,"light_mode":0,"clock_locked":true,"weather_locked":true,"snow":0.,"wetness":0.,"temperature":16.},
		{"hour":21.,"weather":4,"light_mode":1,"clock_locked":true,"weather_locked":true,"snow":0.,"wetness":.82,"temperature":13.},
		{"hour":1.5,"weather":0,"light_mode":0,"clock_locked":true,"weather_locked":true,"snow":0.,"wetness":0.,"day_type":0,"temperature":13.,"crowd_mode":1},
	]
	var change: Dictionary = choices[index].merged({"cloud":-1.,"precip":-1.,"fog":-1.,"bund":1.0,"pudong":1.0},true)
	apply_controls(game,change)

func _targets() -> Vector4:
	var data: Array = Controls.WEATHER[weather]
	var amount: float = controls.precip if controls.precip >= 0.0 else maxf(data[1],data[2])
	return Vector4(controls.cloud if controls.cloud >= 0.0 else data[0],
		amount*float(data[1]>0.), amount*float(data[2]>0.),
		lerpf(.00015,.007,controls.fog) if controls.fog >= 0.0 else data[3])

func _make_snow() -> void:
	var flake := QuadMesh.new()
	flake.size = Vector2(.060,.060)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/snowflake.gdshader")
	flake.material = material
	for layer in 2:
		var emitter := GPUParticles3D.new()
		emitter.amount = [360,820][layer]
		emitter.lifetime = [4.,7.][layer]
		emitter.visibility_aabb = AABB(Vector3(-45,-24,-45),Vector3(90,44,90))
		emitter.emitting = false
		var motion := ParticleProcessMaterial.new()
		motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		var spread: float = [8.,24.][layer]
		motion.emission_box_extents = Vector3(spread,4.,spread)
		motion.direction = Vector3(0,-1,0)
		motion.spread = 21
		motion.initial_velocity_min = .7
		motion.initial_velocity_max = 1.48
		motion.gravity = Vector3(0,-.1,0)
		motion.scale_min = .48
		motion.scale_max = 1.7
		motion.angle_min = -180
		motion.angle_max = 180
		motion.angular_velocity_min = -40
		motion.angular_velocity_max = 52
		emitter.process_material = motion
		emitter.draw_pass_1 = flake
		add_child(emitter)
		snow.append(emitter)

func tick(game, dt: float, at: Vector3) -> void:
	var locked: bool = game.settings.lock_noon
	var released := noonday_theme and not locked
	if locked != noonday_theme:
		if locked:
			previous_weather = Vector2(hour,weather)
		else:
			hour = previous_weather.x
			weather = int(previous_weather.y)
		noonday_theme = locked
	if locked:
		hour = 12.0
		weather = 0
	elif game.is_playing() and not released:
		if not controls.clock_locked:
			hour += dt * float(controls.rate)/3600.0
			if hour >= 24.0:
				day_index += floori(hour/24.0)
				hour = fposmod(hour,24.0)
		if controls.weather_auto and not controls.weather_locked:
			weather_timer += dt
			if weather_timer > 245.0 and not game.sandbox:
				var seasonal := int(date_at().month) in [12,1,2]
				weather = 9 if seasonal and controls.temperature <= 1.0 and randf() < .045 else (weather+randi_range(1,3))%9
				weather_timer = 0.0
	precipitation = precipitation.lerp(_targets(),1.0-exp(-dt*.82))
	var thaw := (maxf(0.,controls.temperature)*.00065+.00015)*(1.0+.7*precipitation.y)
	var melt := minf(snow_depth,thaw*dt)
	snow_depth = clampf(snow_depth+dt*precipitation.z*.014-melt,0.,1.)
	var saturation := maxf(maxf(precipitation.y,_targets().y*.72),precipitation.z*.26)
	wetness = clampf(lerpf(wetness,saturation,1.0-exp(-dt*.84))+melt*12.0,0.,1.)
	flash = maxf(0, flash - dt * 3.8)
	if weather == 6 and game.is_playing():
		thunder_timer -= dt
		if thunder_timer < 0:
			thunder_timer = randf_range(12, 27)
			flash = 1.0
			game.feedback("thunder", at)
	var camera_anchor: Vector3 = game.camera.position if game.still_photo else at
	var outdoors: bool = not game.in_tunnel and not game.inside
	visual_theme = clampi(int(game.settings.get("city_theme", 0)), 0, CityPalette.THEMES.size()-1)
	if not outdoors or game.photo_mode or locked:
		visual_theme = 0
	var style: Dictionary = CityPalette.THEMES[visual_theme]
	var render_conditions := precipitation if visual_theme == 0 else Vector4(style.cloud, 0.0, 0.0, style.fog)
	var wind := Vector3(sin(deg_to_rad(controls.wind_angle)),0.,cos(deg_to_rad(controls.wind_angle)))*float(controls.wind_speed)
	rain.position = camera_anchor + Vector3.UP * 8.0
	rain.emitting = render_conditions.y > .025 and outdoors
	rain.amount_ratio = render_conditions.y * (0.37 + game.quality * 0.12)
	rain.process_material.direction = (Vector3.DOWN+wind*.034).normalized()
	for index in snow.size():
		var emitter := snow[index]
		emitter.position = camera_anchor+Vector3.UP*(5.0+index*3.5)
		emitter.emitting = render_conditions.z > .025 and outdoors
		emitter.amount_ratio = render_conditions.z * (0.38 + game.quality*.12)
		emitter.process_material.gravity = Vector3.DOWN*.11+wind*.065
	if dt > 0 and is_instance_valid(game.player):
		tracks.tick(game,dt)
	update_clock += dt
	if update_clock < 0.09 and sky_theme == visual_theme:
		return
	update_clock = 0
	var render_hour := display_hour()
	var daylight := light_at(render_hour,date_at(),render_conditions.x,game.inside,game.in_tunnel,game.settings.fog_enabled,render_conditions.w)
	var lighting := Controls.schedule(render_hour,int(controls.light_mode),int(controls.day_type)==2,int(date_at().month))
	bund_light = lighting*float(controls.bund)*float(style.get("bund",1.0))
	pudong_light = lighting*float(controls.pudong)*float(style.get("pudong",1.0))
	RenderingServer.global_shader_parameter_set("snow_amount",snow_depth if visual_theme == 0 else 0.0)
	RenderingServer.global_shader_parameter_set("bund_lighting",bund_light)
	RenderingServer.global_shader_parameter_set("pudong_lighting",pudong_light)
	var horizon: Color = sky.get_shader_parameter("horizon")
	var shadow_distance: float = game.rendering.SHADOW_DISTANCE[game.quality] * float(game.settings.shadow_detail)
	sun.shadow_enabled = shadow_distance > 0.0 and daylight > 0.14 and not game.in_tunnel
	sun.directional_shadow_max_distance = maxf(16, shadow_distance)
	RenderingServer.global_shader_parameter_set("night", night if game.settings.night_glow else 0.0)
	environment.glow_enabled = game.settings.bloom_enabled and game.rendering.method != &"gl_compatibility" and game.quality >= 3
	RenderingServer.global_shader_parameter_set("wetness", float(style.get("wetness", wetness)))
	RenderingServer.global_shader_parameter_set("water_detail", clampf((0.30 + game.quality * 0.15) * game.settings.water_detail, 0.0, 1.25))
	RenderingServer.global_shader_parameter_set("surface_detail", clampf((0.60 + game.quality * 0.13) * game.settings.texture_detail, 0.35, 1.15))
	var tint := horizon.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("city_sky_tint", Vector3(tint.r, tint.g, tint.b))
	game.world.skywalk.update_lighting(night if game.settings.night_glow else 0.0)
	game.world.landmarks.update_lod(game.camera.position, game.quality, game.settings.building_detail, 0.09)
	var view_origin: Vector3 = game.camera.position
	bund_facades.update_lamps(view_origin,bund_light,game.quality,game.inside or game.in_tunnel)
	_update_probe(game, view_origin, 0.09)
	_update_lamps(game, view_origin)
	game.audio.mix(render_conditions.y, night, game.on_ferry or game.world.is_water(at), game.wanted)

func light_at(time: float, date: Dictionary, cloud: float, indoors: bool, tunnel: bool, fog: bool, fog_amount := -1.0) -> float:
	var style: Dictionary = CityPalette.THEMES[visual_theme]
	var direction := Solar.direction(time,date)
	var elevation := asin(direction.y)
	solar_elevation = rad_to_deg(elevation)
	# Civil twilight still has scattered skylight after the sun drops below the horizon.
	# Its intensity and the artificial window schedule are independent of the solar beam.
	var daylight := smoothstep(-0.170,0.178,elevation)
	var direct := smoothstep(-0.014,0.34,elevation)
	night = 1.0-smoothstep(-0.126,0.006,elevation)
	var golden := (1.0-smoothstep(0.03,0.46,absf(elevation))) * (1.0-cloud*.65)
	var blue_hour := smoothstep(-0.135,-0.036,elevation)*(1.0-smoothstep(-0.031,0.16,elevation))
	var top := Color("#182444").lerp(Color("#397fbe"),daylight)
	top = top.lerp(Color("#496c9a"),blue_hour*.35)
	var horizon := Color("#435573").lerp(Color("#c0d5e5"),daylight)
	horizon = horizon.lerp(Color("#efb38a"),golden*smoothstep(-0.13,0.052,elevation)*.63)
	if style.has("sky_tint"):
		horizon = horizon.lerp(Color(style.sky_tint), float(style.sky_mix))
	var key := Vector2i(roundi(time*12.0),roundi(cloud*100.0)+1000*(int(date.day)+32*int(date.month)+384*int(date.year)))
	if sky_key != key or sky_theme != visual_theme:
		sky_key = key
		sky_theme = visual_theme
		sky.set_shader_parameter("zenith",top)
		sky.set_shader_parameter("horizon",horizon)
		sky.set_shader_parameter("daylight",daylight)
		sky.set_shader_parameter("coverage",cloud)
		sky.set_shader_parameter("sun_strength",direct*(1.0-cloud*.83))
		sky.set_shader_parameter("sun_vector",direction)
		var capture := "day"
		if solar_elevation < -11.0:
			capture = "night"
		elif cloud >= .58:
			capture = "overcast"
		elif solar_elevation < 13.0:
			capture = "dawn" if time < 12.0 else "sunset"
		if capture != sky_capture:
			sky_capture = capture
			sky.set_shader_parameter("capture_hdr",REALITY_SKIES[capture])
	sun.look_at_from_position(Vector3.ZERO,-direction,Vector3.UP)
	sun.light_color = Color("#fff7ec").lerp(Color("#ffbd87"),golden*.75)
	var sky_flash := flash if visual_theme == 0 else 0.0
	sun.light_energy = 0.0 if tunnel or indoors else direct*(2.28-cloud*1.40)*float(style.get("light",1.0))+sky_flash*2.75
	var diffuse_sky := Color("#a3b1cb").lerp(Color("#d7e3f4"),daylight)
	environment.ambient_light_color = diffuse_sky.lerp(Color("#cccad0"),blue_hour*.48)
	environment.ambient_light_energy = (0.51+daylight*.46+cloud*.20+blue_hour*.065+sky_flash*.65)*float(style.get("ambient",1.0)) if not indoors else .57
	environment.tonemap_exposure = 1.0 if indoors or tunnel else lerpf(1.02,.80,daylight)*float(style.get("exposure",1.0))
	environment.adjustment_saturation = float(style.get("saturation", .90))
	environment.fog_enabled = fog
	environment.fog_light_color = horizon.darkened(.38 if night > .6 else .13) if not tunnel else Color("#3a423f")
	environment.fog_density = (fog_amount if fog_amount >= 0.0 else precipitation.w) if not tunnel else .0022
	environment.fog_sky_affect = .13
	return daylight

func _update_probe(game, at: Vector3, delta: float) -> void:
	if game.rendering.method == &"gl_compatibility" or game.quality < 2 or game.settings.reflection_detail < 0.5 or game.in_tunnel or game.inside or DisplayServer.get_name() == "headless":
		light_probe.hide()
		probe_area = -1
		return
	probe_cooldown -= delta
	if probe_cooldown > 0.0:
		return
	probe_cooldown = 0.18
	var airborne := at.y > 82.0
	var level := mini(11,maxi(0,roundi(at.y/52.0))) if airborne else 0
	var vertical_center := float(level)*52.0 if airborne else 13.0
	var anchors := [Vector3(-245,13,-500),Vector3(-1180,13,-430),Vector3(312.62,13,49.97)]
	if airborne:
		anchors = [Vector3(312.62,vertical_center,49.97),Vector3(479.77,vertical_center,-64.21),Vector3(323.18,vertical_center,-139.35)]
		probe_cooldown = .54
	var closest := -1
	var best := 115.0 * 115.0
	if at.y > 620.0 or (airborne and game.player.velocity.length() > 100.0):
		best = 0.0
	for index in anchors.size():
		var score: float = anchors[index].distance_squared_to(at)
		if score < best:
			best = score
			closest = index
	if probe_area == closest and probe_level == level:
		return
	probe_area = closest
	probe_level = level
	if closest < 0:
		light_probe.hide()
	else:
		light_probe.position = anchors[closest]
		light_probe.size.y = 95.0 if airborne else 38.0
		light_probe.intensity = 0.72 * game.settings.reflection_detail
		light_probe.show()

func _update_lamps(game, at: Vector3) -> void:
	lamp_clock += .09
	if lamp_clock < .36:
		return
	lamp_clock = 0.0
	if night < .30 or game.in_tunnel or game.inside or DisplayServer.get_name() == "headless":
		for item in lamps:
			item.hide()
		return
	var budget: int = [2,4,6,8,8,8][game.quality]
	var positions: Array = game.world.near_lamps(at, budget)
	for index in lamps.size():
		var item := lamps[index]
		if index < positions.size():
			var anchor: Vector3 = positions[index]
			item.look_at_from_position(anchor, anchor + Vector3(.23,-5.0,.49),Vector3.UP)
			item.light_energy = (2.0 + night * 3.4) * (1.0-wetness*.16)
			item.show()
		else:
			item.hide()
