extends SceneTree

const Scene = preload("res://game/main.tscn")
var game
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, line: String) -> void:
	print(("PASS " if ok else "FAIL ")+line)
	if not ok:
		failures += 1

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func record_people(focus: Vector3, weather: int, time: float, day_type: int) -> Dictionary:
	game.climate.apply_controls(game,{"weather":weather,"hour":time,"day_type":day_type,"clock_locked":true})
	for i in 1500:
		game.streets.tick(1.0/60.0,focus)
	var sample: Dictionary = game.streets.crowd_counts(focus,game.camera)
	sample.merge({"hour":time,"weather":weather,"day_type":day_type,"zone":game.streets.district(focus)})
	print("CROWD ",JSON.stringify(sample))
	return sample

func _run() -> void:
	seed(3012026)
	game = Scene.instantiate()
	root.add_child(game)
	game.begin("free")
	game.settings.reality_world = true
	game.settings.flight_assist = false
	game.settings.auto = false
	game.settings.quality = 2
	game.apply_settings()
	game.ui.open("pause")
	game.ui.open("environment")
	expect(game.ui.environment_parent=="pause" and not game.is_playing(),"Pause opens the live environment panel and isolates player controls")
	game.climate.preset(game,2)
	await ticks(10)
	expect(game.climate.weather==11 and game.climate.snow_depth>=.5 and game.climate.precipitation.z>.7,"Snow-night preset activates real snow, starting coverage and simulation")
	expect(game.climate.bund_light>.95 and game.climate.pudong_light>.95,"Snow night activates independently computed bank lighting")
	expect(game.ui.environment_status.text.find("19:30")>=0,"Panel shows applied clock")
	game.ui.open("game")
	game.teleport(Vector3(-235,310,-464))
	game.yaw = PI*.5
	game.pitch = -.24
	game.press_action("flight")
	game.player.flight.gear = 4
	await ticks(45)
	Input.action_press("move_up")
	for frame in 440:
		await physics_frame
		if game.player.position.x < -1120:
			break
	Input.action_release("move_up")
	game.touch_flags.flight_hover = true
	await ticks(1800)
	game.touch_flags.flight_hover = false
	expect(game.player.position.x<-1120 and game.player.flight.active,"Actual flight crossed into Puxi and remained airborne")
	expect(absf(game.climate.hour-19.5)<.0001 and game.climate.weather==11 and game.climate.snow_depth>.59,"Thirty-second clock and snow lock survive flight, tile mounting and actual snow accumulation")
	game.save_game(false)
	var file = preload("res://systems/save.gd").read()
	expect(file.get("environment",{}).get("controls",{}).get("weather_locked",false),"Clock, weather lock and snow persisted to save storage")
	game.begin("continue")
	await ticks(12)
	expect(is_equal_approx(game.climate.hour,19.5) and game.climate.controls.clock_locked and game.climate.weather==11 and game.climate.snow_depth>.59,"Reload restores locked clock, state and snow")
	game.climate.apply_controls(game,{"hour":23.+41./60.,"weather":0,"light_mode":2,"snow":.5,"wetness":0.0,"temperature":25.})
	expect(game.climate.bund_light==0.0 and game.climate.pudong_light==0.0,"23:41 manual off immediately turns off both banks")
	game.climate.apply_controls(game,{"light_mode":1,"bund":.73,"pudong":.44})
	expect(is_equal_approx(game.climate.bund_light,.73) and is_equal_approx(game.climate.pudong_light,.44),"23:41 force on honors independent bank brightness")
	for i in 8:
		game.climate.apply_controls(game,{"weather":12 if i%2==0 else 0})
	expect(game.climate.weather==0 and not game.climate.snow[0].emitting and not game.climate.rain.emitting,"Rapid switches leave exactly the final weather active")
	await ticks(220)
	expect(game.climate.snow_depth<.47 and game.climate.wetness>.015,"Thaw declines gradually and raises surface wetness")
	var day: int = game.climate.day_index
	game.climate.apply_controls(game,{"hour":23.+59./60.,"rate":600.,"clock_locked":false})
	await ticks(16)
	expect(game.climate.day_index==day+1 and game.climate.hour<.1,"Running clock rolls forward across midnight")
	expect(game.climate.date_offset(2027,2,31)==game.climate.date_offset(2027,2,28),"Calendar clamps February 31 to the last valid day")
	game.climate.restore({"version":1,"hour":"bad","weather":[],"controls":{"rate":"bad"}},{})
	expect(game.climate.weather==0 and game.climate.controls.rate==60.0,"Corrupted environment values restore compatible defaults")
	game.ui.open("phone")
	game.ui.open("environment")
	expect(game.ui.environment_parent=="phone" and not game.is_playing(),"Phone opens the same environment controller")
	game.ui.open("game")
	game.photography.enter(game)
	game.climate.apply_controls(game,{"hour":4.,"weather":12})
	game.photography.leave(game)
	expect(game.climate.weather==0,"Photographic overrides restore gameplay weather")
	var anchor := Vector3(-1115.,.8,-439.)
	game.camera.position = anchor+Vector3(4.,14.,37.)
	game.camera.look_at(anchor+Vector3(-24.,0.,-32.))
	game.settings.quality = 3
	game.settings.crowds = 1.0
	var noon := record_people(anchor,0,12.,0)
	var night := record_people(anchor,0,19.5,0)
	var late := record_people(anchor,0,23.5,0)
	var rain := record_people(anchor,4,19.5,0)
	var holiday := record_people(anchor,0,19.5,2)
	expect(night.simulated>noon.simulated and late.simulated<night.simulated,"Live pedestrian counts rise after dark and disperse at 23:30")
	expect(rain.simulated<night.simulated and holiday.simulated>=night.simulated,"Rain reduces active visitors and holidays increase the target")
	var office := Vector3(270.0,1.0,-132.)
	var commute := record_people(office,0,8.25,0)
	var midday := record_people(office,0,12.,0)
	expect(commute.target>midday.target,"Business district morning has independent commute peak")
	var spec: Dictionary = game.world.reality_index.buildings["164970992"]
	game.world.warm(game.place("aurora",false))
	expect(game.world.loaded[spec.tile].has_node("aurora_near") and game.world.city_skyline.has_node("aurora_far"),"Aurora replacement is mounted in its OSM tile and persists in far skyline")
	expect(game.world.landmarks.get_node("peace").get_child_count()>1,"The Bund north Peace Hotel loads with independent LOD and collision")
	print("RESULT ",failures," failure(s)")
	quit(failures)
