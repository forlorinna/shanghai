extends SceneTree

const Game = preload("res://game/main.tscn")
const Solar = preload("res://systems/solar_position.gd")
const AUTUMN := {"year":2026,"month":9,"day":23}
const SUMMER := {"year":2026,"month":6,"day":21}
const WINTER := {"year":2026,"month":12,"day":21}
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ")+description)
	if not condition:
		failures += 1

func _run() -> void:
	verify(Solar.direction(9.0,AUTUMN).x > .60,"Morning light is from the east")
	verify(Solar.direction(15.0,AUTUMN).x < -.65,"Afternoon light is from the west")
	verify(Solar.direction(12.0,SUMMER).y > .98 and Solar.direction(12.0,WINTER).y < .61,
		"Shanghai solar height follows the seasons")
	verify(Solar.direction(18.0,AUTUMN).y < 0.0 and Solar.direction(18.0,SUMMER).y > 0.0,
		"18:00 may be sunset or daylight depending on date")
	var game := Game.instantiate()
	root.add_child(game)
	game.begin("new")
	var climate = game.climate
	climate.hour = 19.21
	climate.weather = 4
	game.settings.lock_noon = true
	climate.tick(game,.15,Vector3.ZERO)
	verify(climate.hour == 12.0 and climate.weather == 0 and climate.solar_elevation > 55.0,
		"Noon lock sets the actual sun and weather")
	game.save_game(false)
	var state: Dictionary = game.save_cache
	verify(absf(float(state.hour)-19.21)<.002 and state.weather==4,
		"Saving in noon lock retains the pre-lock world clock and weather")
	game.settings.lock_noon = false
	climate.tick(game,.15,Vector3.ZERO)
	verify(absf(climate.hour-19.21)<.002 and climate.weather==4,"Unlock restores the prior clock and weather")
	verify(climate.sun.light_energy == 0.0,"The direct solar light fades by 19:13 in September")
	verify(climate.environment.ambient_light_energy > .5,"Ambient lighting remains active at night")
	game.settings.fog_enabled = false
	game.settings.bloom_enabled = false
	game.settings.night_glow = false
	game.settings.custom_surface = false
	game.apply_settings()
	climate.tick(game,.15,Vector3.ZERO)
	verify(not climate.environment.fog_enabled and not climate.environment.glow_enabled
		and climate.night > .50
		and not game.settings.custom_surface,
		"Fog, glow, and custom city surfaces can be isolated")
	var count := 0
	for landmark in game.world.landmarks.models:
		if landmark.key == "hsbc":
			count += 1
	verify(count == 1,"Former HSBC has one imported near/far landmark instance")
	quit(failures)
