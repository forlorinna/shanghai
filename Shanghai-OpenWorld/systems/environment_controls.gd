extends RefCounted

# Existing weather IDs are stable for older saves and scripted scenarios.
# Each row is cloud cover, rain, snow, fog density.
const WEATHER := [
	[.12,0.,0.,.00022],[.34,0.,0.,.00027],[.70,0.,0.,.00038],
	[.73,.35,0.,.00048],[.89,1.,0.,.00075],[.72,0.,0.,.0041],[.94,.93,0.,.0008],
	[.81,.63,0.,.00059],[.55,0.,0.,.0019],[.67,0.,.27,.00053],
	[.75,0.,.50,.00065],[.88,0.,.78,.00089],[.94,0.,1.,.0027],[.84,.42,.43,.0008],
]
const DEFAULTS := {
	"clock_locked":false, "weather_locked":false, "weather_auto":true, "rate":60.0,
	"light_mode":0, "day_type":0, "bund":1.0, "pudong":1.0, "crowd_bund":1.0,
	"crowd_pudong":1.0, "crowd_mode":0, "cloud":-1.0, "precip":-1.0, "fog":-1.0,
	"temperature":17.0, "wind_angle":235.0, "wind_speed":4.0,
}

static func sanitized(value: Variant) -> Dictionary:
	var config := DEFAULTS.duplicate()
	if not value is Dictionary:
		return config
	for key in DEFAULTS:
		var item: Variant = value.get(key)
		if DEFAULTS[key] is bool:
			if item is bool:
				config[key] = item
		elif (item is int or item is float) and is_finite(float(item)):
			config[key] = item
	for key in ["light_mode","day_type","crowd_mode"]:
		config[key] = clampi(int(config[key]),0,5 if key == "light_mode" else 2)
	for key in ["cloud","precip","fog"]:
		config[key] = clampf(float(config[key]),-1.0,1.0)
	for key in ["bund","pudong","crowd_bund","crowd_pudong"]:
		config[key] = clampf(float(config[key]),0.0,2.0)
	config.rate = clampf(float(config.rate),.1,600.0)
	config.temperature = clampf(float(config.temperature),-35.0,48.0)
	config.wind_angle = fposmod(float(config.wind_angle),360.0)
	config.wind_speed = clampf(float(config.wind_speed),0.,30.)
	return config

static func finite_number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(float(value)) else fallback

static func schedule(time: float, mode: int, festive: bool, month: int) -> float:
	match mode:
		1, 5: return 1.0
		2: return 0.0
		4: return .13
	var summer := month>=5 and month<=9
	var start := 19.0 if summer else 18.0
	var end := (23.0 if summer else 22.0)+(.4 if festive or mode==3 else 0.0)
	return smoothstep(start,start+.16,time)*(1.0-smoothstep(end-.15,end,time))

static func visitor_factor(time: float, zone: String, weather: int, day_type: int) -> float:
	var multiplier := 1.0
	if zone == "office":
		var commute := exp(-pow((time-8.2)/1.1,2.0))+exp(-pow((time-17.5)/1.2,2.0))
		multiplier = (.34+.48*smoothstep(6.5,10.,time)*(1.0-smoothstep(18.,22.,time))+commute*.85)
		if day_type > 0:
			multiplier *= .65
	else:
		multiplier = .10+.90*smoothstep(5.8,10.,time)
		multiplier += (1.2 if zone == "bund" else .95)*smoothstep(15.5,19.2,time)
		multiplier *= 1.0-.78*smoothstep(21.6,23.75,time)
		if day_type > 0:
			multiplier *= 1.35 if day_type == 1 else 1.55
	return multiplier*[1.,.95,.89,.76,.29,.50,.24,.53,.68,.76,.57,.40,.23,.48][weather]
