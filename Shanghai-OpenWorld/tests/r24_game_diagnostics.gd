extends SceneTree

const Main = preload("res://game/main.tscn")
const Car = preload("res://assets/vehicles/vehicle.gd")
const BuildDiagnostics = preload("res://systems/build_diagnostics.gd")
const Storage = preload("res://systems/save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, detail: String) -> void:
	print("R24 ", "PASS " if ok else "FAIL ", detail)
	failures += int(not ok)

func _press(game, words: String) -> bool:
	for child: Button in game.ui.layer_root.find_children("*","Button",true,false):
		if child.text.begins_with(words) and not child.disabled:
			child.pressed.emit()
			return true
	return false

func _run() -> void:
	var game = Main.instantiate()
	root.add_child(game)
	game.settings.language = "zh"
	game.ui.open("title")
	require(_press(game,"版本与资源诊断") and game.ui.screen=="build_diagnostics","diagnostic page accessible before a save")
	game.ui.open("title")
	require(_press(game,"开始游戏") and game.ui.screen=="start_vehicle","title routes through normal starting vehicle selection")
	require(_press(game,"揽胜运动版 L494") and game.ui.screen=="game","normal new game selects the black L494")
	await process_frame
	require(game.cars[0].variant==Car.RANGE_ROVER_SPORT,"game parked the selected vehicle before driving")
	var report := BuildDiagnostics.inspect(game)
	var rover: Dictionary = report.city_vehicles[0]
	require(rover.id=="RRS_L494_2015_BLACK" and not rover.fallback and rover.scene==rover.expected_mesh and not rover.mesh_paths.is_empty(),
		"actual game vehicle scene and visible mesh paths correspond to the stable model ID")
	require(report.build.has("map_revision") and report.has("region_revisions"),"build, map and pack diagnostics surfaced")
	game.ui.open("phone")
	require(_press(game,"我的车辆") and game.ui.screen=="garage","normal phone opens My Vehicles")
	require(_press(game,"在附近重新生成黑色路虎") and game.ui.screen=="game","normal garage offers recovery without clearing save")
	await process_frame
	var current: Node3D
	var range_rovers := 0
	for car in game.cars:
		if car.variant==Car.RANGE_ROVER_SPORT and not car.is_queued_for_deletion():
			current = car
			range_rovers += 1
	require(range_rovers==1 and current!=null and current.plate_text=="沪B0F016","unique new local L494 keeps fixed number")
	if current==null:
		quit(1)
		return
	game.enter_vehicle(current)
	game.save_game(false)
	var actual := Storage.read()
	require(actual.vehicle.model_id=="RRS_L494_2015_BLACK" and actual.vehicle.model==9,"new save stores ID and compatible legacy numeric value")
	actual.vehicle.erase("model_id")
	require(Storage.write(actual)==OK,"writes isolated legacy save fixture")
	game.save_cache = Storage.read()
	game.begin("continue")
	await process_frame
	require(game.driving!=null and game.driving.variant==Car.RANGE_ROVER_SPORT,"Continue restores old numeric ID without deleting the save")
	game.ui.open("build_diagnostics")
	require(_press(game,"导出诊断文本"),"diagnostic export uses the ordinary settings screen action")
	var text := FileAccess.get_file_as_string("user://shanghai-build-diagnostics.txt")
	require(text.contains("RRS_L494_2015_BLACK") and text.contains("res://assets/vehicles/models/rrs_l494_v10_near.glb"),"export contains actual selected model, stable ID and path")
	for model in [0,4,5,6,Car.IONIQ_5,Car.MODEL_3]:
		var car := Car.new()
		car.create(game,model,Color.BLACK,true,true)
		game.add_child(car)
		var expected_plates := 1 if model==5 else 2
		require(car.plate_letters.size()==expected_plates,"class %d has its physical plate count" % model)
		if model == 4 and car.plate_letters.size()==2:
			require(car.plate_letters[1].get_parent().mesh.size.is_equal_approx(Vector2(.44,.22)),"bus uses larger rear plate")
		car.queue_free()
	print("R24_DIAGNOSTICS_RESULT ",failures)
	quit(failures)
