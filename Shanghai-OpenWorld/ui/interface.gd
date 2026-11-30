extends CanvasLayer

const Atlas = preload("res://ui/atlas.gd")
const TouchOverlay = preload("res://ui/touch.gd")
const Jobs = preload("res://systems/missions.gd")
const Weather = preload("res://systems/climate.gd")
const BuildDiagnostics = preload("res://systems/build_diagnostics.gd")
const Car = preload("res://assets/vehicles/vehicle.gd")
const CREAM := Color("#f2e9d9")
const MUTED := Color("#a6bdc3")
const HONEY := Color("#efba87")
const AQUA := Color("#a0dfd7")
const DARK := Color("#101923")
const MODEL_ZH := ["轿车", "SUV", "跑车", "出租车", "公交车", "摩托车", "警车", "IONIQ 5", "Model 3", "揽胜运动版 L494 · 沪B0F016"]
const MODEL_EN := ["Sedan", "SUV", "Sports car", "Taxi", "Bus", "Motorcycle", "Police", "IONIQ 5", "Model 3", "Range Rover Sport L494 · 沪B0F016"]
const PRICE := [0, 320, 740, 210, 650, 235, 999, 730, 950, 0]
var game
var screen := ""
var layer_root: Control
var safe: MarginContainer
var content: Control
var hud: Control
var touch: Control
var font: Font
var notice_label: Label
var notice_panel: PanelContainer
var clock: Label
var balance: Label
var stars: Label
var speed: Label
var flight_readout: Label
var mission: Label
var health: ProgressBar
var energy: ProgressBar
var guidance: Label
var debug_panel: Label
var photo_coordinates: Label
var environment_parent := "game"
var environment_status: Label
var damage_tint: ColorRect
var flash := 0.0
var debug := false
var parent_screen := "title"
var settings_tab := 0
var region_status := ""
var region_label: Label
var offline_parent := "title"
var diagnostics_parent := "title"
var start_mode := "new"
var map_control: Control
var force_touch := false
var refresh := 0.0

func _ready() -> void:
	layer = 7
	font = preload("res://assets/textures/city-font.otf")
	game.climate.state_changed.connect(func(_snapshot): _update_environment_status())
	game.offline_regions.import_finished.connect(_offline_finished)

func t(zh: String, en: String) -> String:
	return game.bi(zh, en)

func _style(color: Color, border := Color.TRANSPARENT, rounding := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(rounding)
	s.content_margin_left = 13
	s.content_margin_right = 13
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _label(text: String, size: int, color := CREAM) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_override("font", font)
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

func _button(text: String, call: Callable, highlight := false, height := 40) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = height
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.add_theme_font_override("font", font)
	result.add_theme_font_size_override("font_size", 15)
	result.add_theme_color_override("font_color", Color("#14282e") if highlight else CREAM)
	result.add_theme_color_override("font_hover_color", Color("#14282e") if highlight else AQUA)
	result.add_theme_color_override("font_pressed_color", Color("#14282e") if highlight else HONEY)
	result.add_theme_color_override("font_disabled_color", Color("#6f8490"))
	result.add_theme_stylebox_override("normal", _style(HONEY if highlight else Color("#1c2934"), Color("#b9dab94d") if highlight else Color("#55758365")))
	result.add_theme_stylebox_override("hover", _style(Color("#ffd7a5") if highlight else Color("#2b3c47"), Color("#a3d6ca80")))
	result.add_theme_stylebox_override("pressed", _style(Color("#79bfb4") if highlight else Color("#344a55"), AQUA))
	result.add_theme_stylebox_override("disabled", _style(Color("#15262d"), Color("#30434a")))
	result.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, HONEY))
	result.pressed.connect(func():
		game.feedback("ui", game.focus())
		call.call()
	)
	return result

func _box(vertical: bool, separation := 10) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

func _panel(parent: Node, bg := Color("#0d212de8"), border := Color("#55748166")) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(bg, border, 11))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _background(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_root.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.show_behind_parent = true

func _set_rect(node: Control, anchors: Vector4, offsets: Vector4) -> void:
	node.anchor_left = anchors.x
	node.anchor_top = anchors.y
	node.anchor_right = anchors.z
	node.anchor_bottom = anchors.w
	node.offset_left = offsets.x
	node.offset_top = offsets.y
	node.offset_right = offsets.z
	node.offset_bottom = offsets.w

func _insets() -> void:
	if not is_instance_valid(safe):
		return
	var margin := Vector4(24, 18, 24, 18)
	if OS.has_feature("android"):
		var physical := DisplayServer.window_get_size()
		if physical.x > 0 and physical.y > 0:
			var inset := DisplayServer.get_display_safe_area()
			if inset.size.x > 0 and inset.size.y > 0:
				var logical := get_viewport().get_visible_rect().size / Vector2(physical)
				margin += Vector4(inset.position.x * logical.x, inset.position.y * logical.y,
					maxi(0, physical.x - inset.end.x) * logical.x, maxi(0, physical.y - inset.end.y) * logical.y)
	for row in [["margin_left", margin.x], ["margin_top", margin.y], ["margin_right", margin.z], ["margin_bottom", margin.w]]:
		safe.add_theme_constant_override(row[0], int(row[1]))

func open(target: String) -> void:
	if target == "build_diagnostics" and screen != "build_diagnostics":
		diagnostics_parent = screen
	if target == "environment" and screen != "environment":
		environment_parent = screen
	elif screen == "environment" and target != "environment":
		game.save_settings()
		game.save_game(false)
	if target == "photo" and screen != "photo":
		game.photography.enter(game)
	elif screen == "photo" and target != "photo":
		game.photography.leave(game)
	if target == "map" and screen in ["title", "pause", "game"]:
		parent_screen = screen
	elif target in ["settings", "about"] and screen in ["title", "pause"]:
		parent_screen = screen
	if target == "pause" or target == "title":
		game.save_game(false)
		if target == "title":
			game._title_view()
	screen = target
	if is_instance_valid(touch):
		touch.reset()
	if is_instance_valid(layer_root):
		layer_root.hide()
		layer_root.queue_free()
	notice_panel = null
	damage_tint = null
	layer_root = Control.new()
	layer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer_root)
	layer_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe = MarginContainer.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_root.add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(content)
	_insets()
	safe.resized.connect(_insets)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if target == "game" and not DisplayServer.is_touchscreen_available() and not force_touch else Input.MOUSE_MODE_VISIBLE
	match target:
		"title": _title()
		"game": _game_hud()
		"pause": _pause()
		"map": _map()
		"settings": _settings()
		"phone": _phone()
		"jobs": _jobs()
		"garage": _garage()
		"sandbox": _sandbox()
		"about": _about()
		"photo": _photo()
		"environment": _environment_menu()
		"offline": _offline_menu()
		"start_vehicle": _start_vehicle_menu()
		"build_diagnostics": _build_diagnostics()
	show_notice()

func _title() -> void:
	_background(Color("#09121e58"))
	var pane := _panel(content,Color("#111a26f2"),Color("#7e7e8555"))
	var compact := get_viewport().get_visible_rect().size.y < 440
	var layout := func():
		var width := minf(content.size.x,clampf(content.size.x*.38,310.0,425.0))
		_set_rect(pane,Vector4(0,0,0,1),Vector4(0,5,width,-5))
	layout.call()
	content.resized.connect(layout)
	var col := _box(true,6 if compact else 12)
	pane.add_child(col)
	var title := _label(t("魔都天际线","Shanghai Skyline"),27 if compact else 38)
	col.add_child(title)
	var version := str(ProjectSettings.get_setting("application/config/version"))
	var build := BuildDiagnostics.identity()
	var build_label := " · " + t("构建 ", "Build ") + str(int(build.build_code)) if int(build.build_code) > 0 else ""
	col.add_child(_label("V"+version+build_label+"  ·  "+t("离线开放世界","Offline open world"),13,MUTED))
	col.add_child(HSeparator.new())
	var actions := _scroll(col)
	var main_height := 36 if compact else 49
	var continuing := _button(t("继续游戏","Continue"),func(): game.begin("continue"),not game.save_cache.is_empty(),main_height)
	continuing.disabled = game.save_cache.is_empty()
	if not continuing.disabled:
		actions.add_child(continuing)
	actions.add_child(_button(t("开始游戏","Start game"),func(): _choose_start("new"),game.save_cache.is_empty(),main_height))
	actions.add_child(_button(t("自由探索","Free exploration"),func(): _choose_start("free"),false,main_height))
	actions.add_child(_button(t("上海地图","Shanghai map"),func(): open("map"),false,main_height))
	actions.add_child(HSeparator.new())
	var options := _box(false,6)
	actions.add_child(options)
	for row in [[t("画质","Graphics"),0],[t("操作","Controls"),1],[t("音频","Audio"),2]]:
		var option := _button(row[0],func():
			settings_tab = row[1]
			open("settings")
		)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.add_child(option)
	actions.add_child(_button(t("离线高清区域","Offline regions"),func():
		offline_parent = "title"
		open("offline")
	))
	actions.add_child(_button(t("版本与资源诊断", "Build and asset diagnostics"), func(): open("build_diagnostics")))
	var utility := _box(false,6)
	(actions if compact else col).add_child(utility)
	var about := _button(t("关于游戏","About"),func(): open("about"))
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	utility.add_child(about)
	if not OS.has_feature("web"):
		utility.add_child(_button(t("退出","Quit"),func(): get_tree().quit()))
	col.add_child(_label("© OpenStreetMap contributors",12,MUTED))

func _choose_start(mode: String) -> void:
	start_mode = mode
	open("start_vehicle")

func _start_vehicle_menu() -> void:
	var list := _scroll(_card(t("选择开局车辆", "Choose your starting car"), func(): open("title"), 580))
	list.add_child(_label(t("车辆停在陆家嘴出生点附近。", "Your car is parked near the Lujiazui spawn."), 16, MUTED))
	for i in [Car.RANGE_ROVER_SPORT, Car.IONIQ_5, Car.MODEL_3]:
		list.add_child(_button(t(MODEL_ZH[i],MODEL_EN[i]), func(): game.begin(start_mode,i), i == Car.RANGE_ROVER_SPORT, 47))

func _build_diagnostics() -> void:
	var list := _scroll(_card(t("版本与资源诊断", "Build and asset diagnostics"), func(): open(diagnostics_parent)))
	var report := BuildDiagnostics.inspect(game)
	var build: Dictionary = report.build
	var current: Dictionary = report.current_vehicle
	var selected := t("步行或尚未进入游戏", "On foot or not in game")
	if not current.is_empty():
		selected = "%s / %s" % [t(MODEL_ZH[current.legacy_index],MODEL_EN[current.legacy_index]),current.id]
	var build_name := "V10 · %s" % (int(build.build_code) if int(build.build_code) else t("工作区", "Workspace"))
	for line in [build_name+" · "+str(build.commit).left(10),
		t("地图 ", "Map ")+report.map+" · "+str(build.map_revision),
		report.renderer+" / "+report.driver, selected,
		t("当前可见缺失绑定 ", "Missing bindings in current view ")+str(report.missing_resource_bindings),
		t("已挂载区域 ", "Mounted regions ")+str(report.region_revisions.size()),
		t("旧版区域包 · 已跳过 ", "Older packs skipped ")+str(report.incompatible_regions.size())]:
		list.add_child(_label(line,16,AQUA))
	var status := _label("",14)
	list.add_child(_button(t("导出诊断文本", "Export diagnostic text"),func():
		var path := BuildDiagnostics.write(report)
		status.text = t("无法写入本地诊断", "Could not save report") if path.is_empty() else t("已保存 ", "Saved ")+path
	))
	list.add_child(status)

func _card(title: String, back: Callable, width := 660, top := 37.0) -> VBoxContainer:
	_background(Color("#071620ba"))
	var pane := _panel(content)
	var layout := func():
		var half := minf(width,content.size.x)*.5
		var inset := minf(top,content.size.y*.08)
		_set_rect(pane,Vector4(.5,0,.5,1),Vector4(-half,inset,half,-inset))
	layout.call()
	content.resized.connect(layout)
	var col := _box(true, 11)
	pane.add_child(col)
	var header := _box(false, 10)
	col.add_child(header)
	var title_label := _label(title, 29)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	header.add_child(_button(t("返回", "Back"), back, false, 35))
	col.add_child(HSeparator.new())
	return col

func _scroll(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var col := _box(true)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	return col

func _pause() -> void:
	var column := _scroll(_card(t("游戏暂停", "Game paused"), func(): open("game"), 510, 65))
	column.add_child(_button(t("返回游戏", "Resume"), func(): open("game"), true))
	column.add_child(_button(t("地图与导航", "Map and GPS"), func(): open("map")))
	column.add_child(_button(t("城市手机", "City phone"), func(): open("phone")))
	column.add_child(_button(t("摄影模式", "Photo mode"), func(): open("photo")))
	column.add_child(_button(t("环境控制", "Environment"), func(): open("environment")))
	column.add_child(_button(t("手动存档", "Save game"), func(): game.save_game()))
	column.add_child(_button(t("游戏设置", "Settings"), func(): open("settings")))
	column.add_child(_button(t("沙盒与调试", "Sandbox & diagnostics"), func(): open("sandbox")))
	column.add_child(_button(t("返回主菜单", "Main menu"), func(): open("title")))

func _env_choices(list: VBoxContainer, values: Array, current: int, change: Callable) -> void:
	_options(list,values,current,change)

func _env_value(key: String, value: Variant, immediate := true) -> void:
	game.climate.apply_controls(game,{key:value},immediate)
	_update_environment_status()

func _env_step(parent: BoxContainer, value: int, low: int, high: int) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = 1
	box.value = value
	box.custom_minimum_size.x = 76
	parent.add_child(box)
	return box

func _update_environment_status() -> void:
	if is_instance_valid(environment_status):
		var date: Dictionary = game.climate.date_at()
		environment_status.text = "%04d-%02d-%02d  %s  ·  %s  ·  %s %.0f%%" % [
			date.year,date.month,date.day,_time(),_weather(),t("积雪","Snow cover"),game.climate.snow_depth*100.0]

func _environment_menu() -> void:
	var column := _card(t("城市环境", "City environment"), func(): open(environment_parent), 820, 22)
	environment_status = _label("",18,AQUA)
	column.add_child(environment_status)
	_update_environment_status()
	var list := _scroll(column)
	var climate = game.climate
	var setup: Dictionary = climate.controls
	_env_choices(list,[t("晴日","Workday"),t("经典夜游","Night tour"),t("沙盒雪夜","Sandbox snow"),t("蓝调时刻","Blue hour")],-1,func(index):
		climate.preset(game,index)
		open("environment")
	)
	_env_choices(list,[t("18:04 多云","18:04 overcast"),t("雨夜驾驶","Night rain"),t("凌晨街景","After midnight")],-1,func(index):
		climate.preset(game,index+4)
		open("environment")
	)
	list.add_child(_label(t("上海时间 UTC+8","Shanghai time UTC+8"),17,AQUA))
	var time_row := _box(false)
	list.add_child(time_row)
	var h := _env_step(time_row,floori(climate.hour),0,23)
	var m := _env_step(time_row,roundi(fposmod(climate.hour*60.0,60.0)),0,59)
	time_row.add_child(_button(t("应用时分","Set time"),func():
		_env_value("hour",h.value+m.value/60.0)
	))
	var dates: Dictionary = climate.date_at()
	var date_row := _box(false)
	list.add_child(date_row)
	var y := _env_step(date_row,dates.year,2024,2099)
	var mo := _env_step(date_row,dates.month,1,12)
	var d := _env_step(date_row,dates.day,1,31)
	date_row.add_child(_button(t("应用日期","Set date"), func(): _env_value("day",climate.date_offset(int(y.value),int(mo.value),int(d.value)))))
	_photo_slider(list,t("分钟","Minute"),0,1439,floori(climate.hour*60.0),func(value): _env_value("hour",value/60.0),1)
	_env_choices(list,["06:00","12:00","17:30","19:30","23:00"],-1,func(index): _env_value("hour",[6.,12.,17.5,19.5,23.][index]))
	_env_choices(list,["1×","10×","30×","60×"],[1.,10.,30.,60.].find(float(setup.rate)),func(index): _env_value("rate",[1.,10.,30.,60.][index]))
	_photo_slider(list,t("自定义倍率","Custom rate"),.1,600.,setup.rate,func(value): _env_value("rate",value),.1)
	_toggle(list,t("锁定时间","Lock clock"),setup.clock_locked,func():
		_env_value("clock_locked",not setup.clock_locked)
		open("environment")
	)
	list.add_child(_label(t("天气","Weather"),17,AQUA))
	var weather_names: Array = climate.WEATHER_EN if game.settings.language == "en" else climate.WEATHER_ZH
	for row in 4:
		var first := row*4
		var end := mini(weather_names.size(),first+4)
		_env_choices(list,weather_names.slice(first,end),climate.weather-first,func(index):
			var selected_weather: int = first+index
			var change := {"weather":selected_weather}
			if selected_weather>=9 and float(climate.controls.temperature)>2.0:
				change.temperature = -2.0
			climate.apply_controls(game,change,false)
		)
	_env_choices(list,[t("立即同步","Apply now"),t("自动天气","Auto weather"),t("手动天气","Manual weather")],-1,func(index):
		if index==0:
			climate.apply_controls(game,{})
		else:
			_env_value("weather_auto",index==1)
		open("environment")
	)
	_toggle(list,t("锁定天气","Lock weather"),setup.weather_locked,func():
		_env_value("weather_locked",not setup.weather_locked)
		open("environment")
	)
	for spec in [
		["cloud",t("云量","Cloud cover"),-1.,1.],["precip",t("降水强度","Precipitation"),-1.,1.],
		["fog",t("雾浓度","Fog"),-1.,1.],["temperature",t("温度 °C","Temperature °C"),-35.,48.],
		["wind_angle",t("风向 °","Wind direction"),0.,359.],["wind_speed",t("风速","Wind speed"),0.,30.],
		["snow",t("积雪","Snow cover"),0.,1.],["wetness",t("湿润度","Surface wetness"),0.,1.],
	]:
		var key: String = spec[0]
		var actual: float = setup.get(key,climate.snow_depth if key=="snow" else climate.wetness)
		_photo_slider(list,spec[1],spec[2],spec[3],actual,func(value): _env_value(key,value))
	list.add_child(_label(t("景观灯光","Scenic lighting"),17,AQUA))
	_env_choices(list,[t("外滩暖金","Golden Bund"),t("陆家嘴多彩","Pudong colors"),t("两岸亮灯","Both banks")],-1,func(index):
		climate.apply_controls(game,{"light_mode":1,"bund":0.0 if index==1 else 1.0,"pudong":0.0 if index==0 else 1.0})
		open("environment")
	)
	_env_choices(list,[t("真实自动","Automatic"),t("强制亮灯","Force on"),t("关灯","Off"),t("节日","Festive"),t("深夜","Late night"),t("沙盒","Sandbox")],setup.light_mode,func(index): _env_value("light_mode",index))
	for bank in [["bund",t("外滩亮度","Bund brightness")],["pudong",t("浦东亮度","Pudong brightness")],["crowd_bund",t("外滩游客","Bund visitors")],["crowd_pudong",t("浦东游客","Pudong visitors")]]:
		var key: String = bank[0]
		_photo_slider(list,bank[1],0.,2.,setup[key],func(value): _env_value(key,value))
	_env_choices(list,[t("工作日","Workday"),t("周末","Weekend"),t("节假日","Holiday")],setup.day_type,func(index): _env_value("day_type",index))
	_env_choices(list,[t("正常人流","Normal crowds"),t("稀疏","Quiet"),t("空城","Empty")],setup.crowd_mode,func(index): _env_value("crowd_mode",index))
	_photo_slider(list,t("交通密度","Traffic density"),0.,1.6,game.settings.traffic_density,func(value): game.settings.traffic_density=value)

func _photo() -> void:
	var panel := _panel(content)
	_set_rect(panel, Vector4(0,0,0,1), Vector4(8,9,361,-9))
	var column := _box(true)
	panel.add_child(column)
	column.add_child(_label(t("摄影模式", "Photo mode"), 23))
	var list := _scroll(column)
	photo_coordinates = _label("",14,AQUA)
	list.add_child(photo_coordinates)
	_options(list,[t("标准 16:9","Standard 16:9"),t("电影 2.39:1","Cinema 2.39:1")],
		int(game.photography.cinema),func(index): game.photography.set_cinema(game,index==1))
	var audit := _label("",13,AQUA)
	audit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(_button(t("审计镜头中心建筑","Inspect centered building"),func():
		var item: Dictionary = game.world.asset_in_center(game.camera)
		if item.is_empty():
			audit.text = t("中心未找到已载入建筑","No loaded building at frame center")
		else:
			audit.text = "%s / %s / %s\n%s\n%s\n%s  ·  %s\n%s FPS / %.0f MiB" % [
				item.building_id,item.tile,item.lod,item.source,item.material,item.mesh_extent,
				t("轮廓近似","Footprint approximation") if item.fallback else t("参考重建","Reference build"),
				Engine.get_frames_per_second(),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0]
			FileAccess.open("user://building-inspection.json",FileAccess.WRITE).store_string(JSON.stringify(item,"  "))
	))
	list.add_child(audit)
	list.add_child(_button(t("保存高清照片", "Capture high resolution"), func(): game.photography.save(game), true))
	list.add_child(_button(t("退出摄影模式", "Exit photo mode"), func(): open("pause")))
	_options(list,[t("垂直俯视","Top-down"),t("自由移动","Free camera")],-1,func(index):
		if index == 0:
			game.photography.vertical_view(game)
		else:
			game.photography.orbiting = false
	)
	_options(list,[t("东方明珠","Pearl"),t("上海中心","Shanghai Tower"),t("外滩","Bund")],-1,func(index):
		var keys := ["pearl","shanghai","customs"]
		var at: Vector3 = game.place(keys[index],false)
		at.y = [224.0,190.0,24.0][index]
		game.photography.orbit_site(game,at)
	)
	_options(list,["100 m","300 m","500 m","1 km","2 km"],-1,func(index):
		game.photography.set_altitude(game,[100,300,500,1000,2000][index])
	)
	_options(list,[t("拉近","Zoom in"),t("拉远","Zoom out")],-1,func(index):
		game.photography.zoom(game,-.18 if index == 0 else .18)
	)
	_photo_slider(list,t("镜头视角", "Field of view"),23,100,game.camera.fov,func(value): game.camera.fov=value)
	_photo_slider(list,t("曝光", "Exposure"),0.42,1.85,game.rendering.exposure.exposure_multiplier,func(value): game.rendering.exposure.exposure_multiplier=value)
	_photo_slider(list,t("时间", "Time"),0,23.99,game.climate.hour,func(value): game.climate.apply_controls(game,{"hour":value}))
	_photo_slider(list,t("天气", "Weather"),0,13,game.climate.weather,func(value): game.climate.apply_controls(game,{"weather":roundi(value)}),1)
	if game.rendering.method != &"gl_compatibility":
		_photo_slider(list,t("焦点距离", "Focus distance"),0,180,0,func(value):
			game.rendering.exposure.dof_blur_far_enabled = value >= 2
			game.rendering.exposure.dof_blur_far_distance = maxf(2,value)
			game.rendering.exposure.dof_blur_far_amount = .12
		)
	_options(list,["1920", "2560"] if not OS.has_feature("mobile") and not OS.has_feature("web") else ["1920"],0,func(index): game.photography.resolution=[1920,2560][index])
	_options(list,[t("自然", "Neutral"), t("胶片", "Film"), t("黑白", "Mono"), t("暖光", "Warm")],0,func(index): game.photography.filter(game,index))
	_options(list,[t("上升", "Rise"), t("下降", "Lower"), t("前进", "Forward"), t("后退", "Back")],-1,func(index):
		if index < 2:
			game.photography.lift(game,7.0 if index == 0 else -7.0)
		else:
			game.photography.pan(game,Vector2(0,-6.0 if index == 2 else 6.0))
	)
	list.add_child(_label(t("右键或触摸拖动 · WASD / Q / E", "Drag to look · WASD / Q / E"), 13, MUTED))

func _photo_slider(parent: VBoxContainer, text_label: String, low: float, high: float, initial: float, cb: Callable, step := .03) -> void:
	var r := _box(false)
	parent.add_child(r)
	var label := _label(text_label,13)
	label.custom_minimum_size.x = 90
	r.add_child(label)
	var slide := HSlider.new()
	slide.custom_minimum_size.y = 23
	slide.min_value = low
	slide.max_value = high
	slide.step = step
	slide.value = initial
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.value_changed.connect(cb)
	r.add_child(slide)

func _bar(slot: BoxContainer, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110, 7)
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _style(Color("#27414a"), Color.TRANSPARENT, 4))
	bar.add_theme_stylebox_override("fill", _style(color, Color.TRANSPARENT, 4))
	slot.add_child(bar)
	return bar

func _game_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mini := Atlas.new()
	mini.game = game
	mini.miniature = true
	hud.add_child(mini)
	_set_rect(mini, Vector4.ZERO, Vector4(13, 18, 177, 182))
	var meta := _panel(hud,Color("#111a26df"),Color("#7e7e8555"))
	_set_rect(meta, Vector4.ZERO, Vector4(196, 18, 404, 132))
	var details := _box(true, 4)
	meta.add_child(details)
	clock = _label("", 16, CREAM)
	details.add_child(clock)
	balance = _label("", 15, AQUA)
	details.add_child(balance)
	health = _bar(details, Color("#ed8d78"))
	energy = _bar(details, Color("#9cd6bf"))
	stars = _label("", 16, HONEY)
	details.add_child(stars)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation",6)
	top.add_theme_constant_override("v_separation",5)
	hud.add_child(top)
	top.alignment = FlowContainer.ALIGNMENT_END
	for row in [[t("环境", "Weather"), "environment"], [t("地图", "Map"), "map"], [t("手机", "Phone"), "phone"], [t("暂停", "Pause"), "pause"]]:
		top.add_child(_button(row[0], func(): open(row[1]), false, 36))
	var action_box := _box(true, 5)
	hud.add_child(action_box)
	_layout_game_hud(mini,meta,top,action_box)
	hud.resized.connect(_layout_game_hud.bind(mini,meta,top,action_box))
	mission = _label("", 17, HONEY)
	mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action_box.add_child(mission)
	guidance = _label("", 14, CREAM)
	guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_box.add_child(guidance)
	speed = _label("", 33, CREAM)
	speed.add_theme_color_override("font_outline_color", Color("#112430"))
	speed.add_theme_constant_override("outline_size", 7)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(speed)
	_set_rect(speed, Vector4(1, 0.52, 1, 0.52), Vector4(-241, -31, -28, 45))
	flight_readout = _label("", 15, AQUA)
	flight_readout.add_theme_color_override("font_outline_color", Color("#10232c"))
	flight_readout.add_theme_constant_override("outline_size", 6)
	flight_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(flight_readout)
	flight_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_set_rect(flight_readout, Vector4.ZERO, Vector4(200, 182, 480, 232))
	flight_readout.hide()
	debug_panel = _label("", 14, AQUA)
	debug_panel.add_theme_color_override("font_outline_color", Color("#081621"))
	debug_panel.add_theme_constant_override("outline_size", 6)
	hud.add_child(debug_panel)
	_set_rect(debug_panel, Vector4(0, 0, 0, 0), Vector4(17, 275, 490, 390))
	damage_tint = ColorRect.new()
	damage_tint.color = Color(0.67, 0.07, 0.08, 0)
	damage_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(damage_tint)
	damage_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch = TouchOverlay.new()
	touch.game = game
	touch.forced = force_touch
	content.add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _layout_game_hud(mini: Control, meta: Control, top: Control, action_box: Control) -> void:
	var narrow := hud.size.x < 820
	var right := Vector4(1,0,1,0)
	if hud.size.y < 350:
		_set_rect(mini,Vector4.ZERO,Vector4(4,5,74,75))
		_set_rect(meta,Vector4.ZERO,Vector4(81,5,195,100))
		_set_rect(top,right,Vector4(-minf(255.0,hud.size.x*.51),4,-4,77))
		_set_rect(action_box,right,Vector4(-minf(221.0,hud.size.x*.49),79,-4,126))
	elif narrow:
		_set_rect(mini,Vector4.ZERO,Vector4(6,7,112,113))
		_set_rect(meta,Vector4.ZERO,Vector4(6,119,168,217))
		_set_rect(top,right,Vector4(-minf(285.0,hud.size.x*.65),6,-6,87))
		_set_rect(action_box,right,Vector4(-minf(240.0,hud.size.x*.54),89,-6,173))
	else:
		_set_rect(mini,Vector4.ZERO,Vector4(12,14,176,178))
		_set_rect(meta,Vector4.ZERO,Vector4(188,14,392,127))
		_set_rect(top,right,Vector4(-370,14,-8,56))
		_set_rect(action_box,right,Vector4(-356,68,-8,159))

func _map_back() -> void:
	open("game" if game.started and parent_screen != "pause" else parent_screen)

func _map() -> void:
	var col := _card(t("上海 · 城市地图", "Shanghai · City map"), _map_back, 1050, 28)
	var block := _box(false)
	block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(block)
	map_control = Atlas.new()
	map_control.game = game
	map_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block.add_child(map_control)
	var side := _box(true, 7)
	side.custom_minimum_size.x = 208
	block.add_child(side)
	var links := _scroll(side)
	links.add_child(_label(t("地铁入口", "Metro entrances"), 17, AQUA))
	for key: String in game.metro.entrance_ids():
		links.add_child(_button(game.metro.entrance_label(key), func():
			map_control.select_station(key)
		, false, 31))
	links.add_child(_label(t("商业地标", "Shopping landmarks"),17,AQUA))
	for key: String in Atlas.Commerce.PLACES:
		links.add_child(_button(Atlas.Commerce.map_label(game,key),func():
			map_control.select_commerce(key)
		,false,31))
	links.add_child(_label(t("过江隧道 · 参考位置", "River tunnel · Reference points"),17,AQUA))
	var tunnel_search := LineEdit.new()
	tunnel_search.placeholder_text = t("搜索过江隧道或入口", "Search river tunnel or entrance")
	links.add_child(tunnel_search)
	tunnel_search.text_submitted.connect(func(query: String):
		var result: Array = game.world.yanan.search(query.strip_edges())
		if not result.is_empty():
			map_control.select_road_point(result[0].id)
	)
	for entry in game.world.yanan.points():
		links.add_child(_button(t(entry.zh,entry.en),func():
			map_control.select_road_point(entry.id)
		,false,31))
	links.add_child(_label(t("上海地标", "Landmarks"), 17, AQUA))
	for entry in game.world.data.landmarks:
		if entry[0] == "mall":
			continue
		links.add_child(_button(t(entry[1], entry[2]), func():
			map_control.selected_station = ""
			map_control.selected_commerce = ""
			map_control.selected_road_point = ""
			map_control.selected = game.place(entry[0], true)
			map_control.midpoint = map_control._meters_to_uv(map_control.selected)
			map_control.zoom = 2.3
		, false, 31))
	var commands := _box(false, 8)
	col.add_child(commands)
	commands.add_child(_label(t("拖动平移 · 滚轮或双指缩放", "Drag to pan · wheel or pinch to zoom"), 13, MUTED))
	if game.started:
		commands.add_child(_button(t("设为目的地", "Set destination"), func():
			if map_control.selected.is_finite():
				game.set_destination(map_control.selected)
				parent_screen = "game"
				open("game")
		, true, 35))
		commands.add_child(_button(t("快速传送", "Fast travel"), func():
			if map_control.selected.is_finite():
				if game.metro.active():
					game.notice(t("请先出站", "Exit the station first"))
					return
				if not map_control.selected_station.is_empty() or not map_control.selected_commerce.is_empty() or not map_control.selected_road_point.is_empty():
					game.notice(t("此地点只提供地面导航", "This point supports surface navigation only"))
					return
				var node: Dictionary = game.streets.spawn_space(map_control.selected)
				game.in_tunnel = false
				game.on_ferry = false
				game.inside = false
				game.player.set_driven(game.driving != null)
				game.teleport(node.pos)
				if game.driving != null:
					game.driving.rotation.y = node.yaw
				parent_screen = "game"
				open("game")
		, false, 35))
		commands.add_child(_button(t("清除导航", "Clear route"), func():
			game.clear_destination()
			map_control.selected = Vector3.INF
			map_control.selected_station = ""
			map_control.selected_commerce = ""
			map_control.selected_road_point = ""
		, false, 35))
		if game.legacy_tunnel_index() >= 0:
			links.add_child(_button(t("旧版辅助过江（含传送）","Legacy assisted crossing (teleport)"),func():
				if game.start_legacy_tunnel_transfer():
					parent_screen = "game"
					open("game")
			,false,31))
	col.add_child(_label("© OpenStreetMap contributors  ·  ODbL 1.0", 12, MUTED))

func _toggle(target: VBoxContainer, text: String, initial: bool, cb: Callable) -> void:
	var control := _button(text + "    " + t("开", "ON") if initial else text + "    " + t("关", "OFF"), func(): cb.call(), initial, 35)
	target.add_child(control)

func _setting_switch(target: VBoxContainer, text: String, key: String) -> void:
	_toggle(target, text, bool(game.settings[key]), func():
		game.settings[key] = not game.settings[key]
		if key == "wanted" and not game.settings[key]:
			game.set_wanted(0)
		game.apply_settings()
		game.save_settings()
		open(screen)
	)

func _slider(target: VBoxContainer, text: String, key: String, low: float, high: float) -> void:
	var row := _box(false)
	var label := _label(text, 15, CREAM)
	label.custom_minimum_size.x = 190
	row.add_child(label)
	var slide := HSlider.new()
	slide.min_value = low
	slide.max_value = high
	slide.step = 0.025
	slide.value = float(game.settings[key])
	slide.custom_minimum_size.y = 30
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.add_theme_stylebox_override("slider", _style(Color("#446571"), Color.TRANSPARENT, 3))
	slide.add_theme_stylebox_override("grabber_area", _style(Color("#a7d4c6"), Color.TRANSPARENT, 3))
	slide.value_changed.connect(func(value: float):
		game.settings[key] = value
		game.apply_settings()
		game.save_settings()
	)
	row.add_child(slide)
	target.add_child(row)

func _options(parent: VBoxContainer, names: Array, selected: int, callback: Callable) -> void:
	var row := _box(false, 7)
	for i in names.size():
		var item := _button(names[i], func(): callback.call(i), i == selected, 34)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
	parent.add_child(row)

func _settings() -> void:
	var col := _card(t("游戏设置", "Settings"), func(): open(parent_screen))
	_options(col, [t("画质", "Graphics"), t("操作", "Controls"), t("音频", "Audio")], settings_tab, func(index: int):
		settings_tab = index
		open("settings")
	)
	var fields := _scroll(col)
	fields.add_child(_button(t("版本与资源诊断", "Build and asset diagnostics"), func(): open("build_diagnostics")))
	match settings_tab:
		0:
			fields.add_child(_label(t("城市色彩主题","City color theme"),16,AQUA))
			var theme_options := OptionButton.new()
			theme_options.add_theme_font_override("font", font)
			var names: Array = game.climate.CITY_THEME_EN if game.settings.language=="en" else game.climate.CITY_THEME_ZH
			for name_text in names:
				theme_options.add_item(name_text)
			theme_options.select(int(game.settings.city_theme))
			theme_options.item_selected.connect(func(index: int): game.climate.set_city_theme(game,index))
			fields.add_child(theme_options)
			fields.add_child(_label(t("画质等级", "Visual preset"), 16, AQUA))
			var saved_quality := clampi(int(game.settings.quality),0,5)
			_options(fields, [t("性能", "Performance"), t("均衡", "Balanced"), t("高", "High"), t("极致", "Extreme")],
				[0,1,2,2,3,3][saved_quality],func(index: int):
				game.settings.quality = [0,1,3,5][index]
				_apply()
			)
			fields.add_child(_label(t("帧率上限", "Frame cap"), 16, AQUA))
			var caps := [30, 45, 60, 90]
			_options(fields, ["30 FPS", "45 FPS", "60 FPS", "90 FPS"], caps.find(int(game.settings.fps)), func(index: int):
				game.settings.fps = caps[index]
				_apply()
			)
			_setting_switch(fields, t("自动降低画质", "Automatic quality reduction"), "auto")
			_setting_switch(fields, t("省电模式", "Battery saving"), "power")
			_setting_switch(fields, t("通缉系统", "Wanted system"), "wanted")
			_setting_switch(fields, t("交通车辆", "City traffic"), "traffic")
			_slider(fields, t("行人密度", "Pedestrian density"), "crowds", 0, 2)
			_slider(fields, t("交通密度", "Traffic density"), "traffic_density", 0, 1.6)
			_slider(fields, t("渲染比例 · 低于 0.55 用预设", "Render scale · below 0.55 uses preset"), "render_ratio", 0, 1)
			_slider(fields, t("材质细节", "Texture detail"), "texture_detail", .4, 1.2)
			_slider(fields, t("阴影距离", "Shadow distance"), "shadow_detail", 0, 1.2)
			_slider(fields, t("环境反射", "Reflections"), "reflection_detail", 0, 1.2)
			_slider(fields, t("江面质量", "Water detail"), "water_detail", 0, 1.2)
			_slider(fields, t("建筑细节", "Building LOD"), "building_detail", .5, 1.2)
			_slider(fields, t("植被密度", "Vegetation density"), "vegetation", 0, 1)
			_setting_switch(fields, t("实景增强地图", "Reality World"), "reality_world")
			fields.add_child(_button(t("离线高清区域", "Offline regions"),func():
				offline_parent = "settings"
				open("offline")
			))
			_setting_switch(fields, t("距离雾", "Distance fog"), "fog_enabled")
			_setting_switch(fields, t("锁定晴天正午", "Lock clear noon"), "lock_noon")
			var antialias := ["OFF","MSAA 2×","MSAA + FXAA"]
			_options(fields, antialias, int(game.settings.aa), func(index: int):
				game.settings.aa = index
				_apply()
			)
		1:
			_options(fields, ["简体中文", "English"], 1 if game.settings.language == "en" else 0, func(index: int):
				game.settings.language = "en" if index == 1 else "zh"
				_apply()
			)
			_setting_switch(fields, t("左手触控模式", "Left-handed touch layout"), "lefty")
			_setting_switch(fields, t("倾斜驾驶", "Tilt steering"), "gyro")
			_setting_switch(fields, t("飞行防撞辅助", "Flight collision assist"), "flight_assist")
			_setting_switch(fields, t("Android 震动", "Android vibration"), "vibration")
			_slider(fields, t("震动强度", "Vibration strength"), "intensity", 0, 1)
			_slider(fields, t("镜头灵敏度", "Camera sensitivity"), "camera", 0.35, 2.2)
			_slider(fields, t("驾驶灵敏度", "Steering sensitivity"), "steering", 0.40, 1.6)
			_slider(fields, t("按钮大小", "Button size"), "controls_scale", 0.72, 1.32)
			_slider(fields, t("按钮透明度", "Button opacity"), "controls_alpha", 0.20, 1)
			_slider(fields, t("按钮位置", "Button position"), "controls_offset", -1, 0.45)
			_toggle(fields, t("显示触屏布局", "Show touch layout"), force_touch, func():
				force_touch = not force_touch
				open("settings")
			)
			fields.add_child(_label("WASD  ·  SPACE  ·  F  ·  E  ·  V  ·  M  ·  TAB  ·  ESC", 13, MUTED))
		2:
			_slider(fields, t("主音量", "Master volume"), "volume", 0, 1)
			_slider(fields, t("效果音量", "Effects volume"), "effects_volume", 0, 1)
			_slider(fields, t("环境音量", "City volume"), "ambience_volume", 0, 1)
			_slider(fields, t("音乐音量", "Music volume"), "music_volume", 0, 1)

func _offline_menu() -> void:
	var col := _scroll(_card(t("离线高清区域", "Offline regions"),func(): open(offline_parent),580,58))
	col.add_child(_label(t("导入已签名的区域资源。重新启动后启用。","Import a signed region. Restart to enable it."),15,MUTED))
	region_label = _label(region_status,15,CREAM)
	region_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(region_label)
	if not OS.has_feature("web"):
		var pick := _button(t("选择区域文件", "Choose region file"),_pick_region,true)
		pick.disabled = game.offline_regions.busy()
		col.add_child(pick)
	var regions := {}
	for scene: String in game.offline_regions.mounted.values():
		regions[scene.get_slice("/",3)] = true
	for region: String in regions:
		col.add_child(_button(t("回退区域 "+region,"Roll back "+region),func():
			if game.offline_regions.rollback(region):
				region_status = t("已记录回退。重新启动后生效。","Rollback saved. Restart to apply it.")
				region_label.text = region_status
		))

func _pick_region() -> void:
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.shpak; Shanghai offline region"])
	dialog.file_selected.connect(func(path: String):
		if game.offline_regions.install_from(path):
			region_status = t("正在验证并导入…","Verifying and importing…")
			region_label.text = region_status
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(760,500))

func _offline_finished(result: Dictionary) -> void:
	if result.get("error") == "wrong_build":
		region_status = t("该资源包属于其他构建。游戏继续使用内置地图。","This pack belongs to a different build. The built-in map remains active.")
	elif result.has("error"):
		region_status = t("导入失败。请检查签名、文件完整性和可用空间。","Import failed. Check the signature, file and available space.")
	else:
		region_status = t("已导入 %s。重新启动后启用。" % result.region,"Imported %s. Restart to enable." % result.region)
	if screen == "offline":
		open("offline")

func _apply() -> void:
	game.apply_settings()
	game.save_settings()
	open("settings")

func _phone() -> void:
	var col := _scroll(_card(t("城市手机", "City phone"), func(): open("game"), 550, 63))
	col.add_child(_label("%s    ·    %s" % [_time(), _weather()], 19, AQUA))
	col.add_child(_button(t("环境控制", "Environment"), func(): open("environment")))
	col.add_child(_button(t("上海地图与 GPS", "Shanghai map & GPS"), func():
		parent_screen = "game"
		open("map")
	, true))
	col.add_child(_button(t("相机 · 保存截图", "Camera · Save screenshot"), func():
		open("game")
		game.capture()
	))
	col.add_child(_button(t("任务列表与城市联系人", "Jobs & city contacts"), func(): open("jobs")))
	col.add_child(_button(t("我的车辆", "My vehicles"), func(): open("garage"),true))
	col.add_child(_button(t("出租车服务", "Request a taxi"), func():
		game.summon(3)
		open("game")
	))
	col.add_child(_button(t("游戏设置", "Settings"), func():
		parent_screen = "phone"
		open("settings")
	))
	col.add_child(_button(t("手动存档", "Save game"), func(): game.save_game()))

func _jobs() -> void:
	var col := _card(t("任务与联系人", "Jobs & contacts"), func(): open("phone"))
	var list := _scroll(col)
	if not game.missions.current.is_empty():
		list.add_child(_label(game.missions.job_name(), 18, HONEY))
		list.add_child(_button(t("取消任务", "Cancel current job"), func():
			game.missions.current.clear()
			game.clear_destination()
			open("jobs")
		))
	for i in Jobs.JOBS.size():
		var job: Array = Jobs.JOBS[i]
		var title := t(job[1], job[2]) + "    ¥%s" % job[5]
		if game.missions.completed.has(job[0]):
			title += "   ✓"
		list.add_child(_button(title, func():
			game.missions.start(i)
			open("game")
		, false, 37))

func _garage() -> void:
	var col := _card(t("我的车辆", "My vehicles"), func(): open("phone"))
	col.add_child(_label(t("余额  ", "Balance  ") + "¥%s" % game.money, 16, AQUA))
	var list := _scroll(col)
	for i: int in [Car.RANGE_ROVER_SPORT,0,1,2,3,4,5,Car.IONIQ_5,Car.MODEL_3]:
		var name := t(MODEL_ZH[i], MODEL_EN[i])
		var owned: bool = game.owned.has(i) or game.sandbox
		var text := name + t("   召唤", "   Summon") if owned else name + "   ¥%s" % PRICE[i]
		list.add_child(_button(text, func():
			if owned:
				game.summon(i)
				open("game")
			elif game.money >= PRICE[i] or game.infinite_money:
				if not game.infinite_money:
					game.money -= PRICE[i]
				game.owned.append(i)
				game.save_game(false)
				open("garage")
			else:
				game.notice(t("余额不足", "Insufficient funds"))
		, owned, 36))
	list.add_child(_button(t("在附近重新生成黑色路虎", "Respawn black Range Rover nearby"),func():
		game.summon(Car.RANGE_ROVER_SPORT,true)
		open("game")
	))
	var recolor := _button(t("为当前车辆换色", "Repaint current vehicle"), func():
		game.driving.repaint([Color("#437c87"), Color("#b5414e"), Color("#eeeecc"), Color("#566240"), Color("#283949")].pick_random())
		game.save_game(false)
	)
	recolor.disabled = game.driving == null or game.driving.variant == Car.RANGE_ROVER_SPORT
	list.add_child(recolor)

	list.add_child(HSeparator.new())
	for style in 3:
		var key := "outfit_%s" % style
		var unlocked: bool = style == 0 or game.unlocks.has(key)
		var color: String = [t("青灰夹克", "Teal jacket"), t("酒红夹克", "Burgundy jacket"), t("深灰夹克", "Graphite jacket")][style]
		var cost := 110 + style * 40
		list.add_child(_button(color + (t("   穿着", "   Wear") if unlocked else "   ¥%d" % cost), func():
			if unlocked or game.buy_unlock(key, cost):
				game.outfit = style
				game.player.style_avatar(style)
				game.save_game(false)
				open("garage")
		, game.outfit == style, 36))
	var has_home: bool = game.unlocks.has("apartment")
	list.add_child(_button(t("导航至城市公寓", "Route to apartment") if has_home else t("解锁城市公寓   ¥1200", "Unlock city apartment   ¥1200"), func():
		if has_home:
			game.set_destination(game.apartment_entrance())
			open("game")
		elif game.buy_unlock("apartment", 1200):
			open("garage")
	, false, 36))

func _sandbox() -> void:
	var col := _card(t("沙盒与调试", "Sandbox & diagnostics"), func(): open("pause"))
	var list := _scroll(col)
	_setting_switch(list, t("距离雾","Distance fog"), "fog_enabled")
	_setting_switch(list, t("泛光","Bloom"), "bloom_enabled")
	_setting_switch(list, t("夜景发光","Night emission"), "night_glow")
	_setting_switch(list, t("城市自定义材质","Custom city shading"), "custom_surface")
	_toggle(list, t("开发者遥测", "Performance overlay"), debug, func():
		debug = not debug
		open("sandbox")
	)
	_toggle(list, t("沙盒", "Sandbox"), game.sandbox, func():
		game.sandbox = not game.sandbox
		if not game.sandbox:
			game.infinite_health = false
			game.infinite_stamina = false
			game.infinite_money = false
			game.free_camera = false
			game.photo_mode = false
			game.speed_scale = 1.0
			game.flight_ghost = false
		open("sandbox")
	)
	if not game.sandbox:
		return
	_toggle(list, t("飞行无碰撞", "Disable flight collisions"), game.flight_ghost, func():
		game.flight_ghost = not game.flight_ghost
		open("sandbox")
	)
	for row in [["infinite_health", t("无限生命", "Infinite health")], ["infinite_stamina", t("无限体力", "Infinite stamina")], ["infinite_money", t("无限资金", "Infinite funds")], ["photo_mode", t("无 HUD 摄影模式", "Hide HUD")], ["free_camera", t("自由航拍相机", "Free aerial camera")]]:
		_toggle(list, row[1], bool(game.get(row[0])), func():
			game.set(row[0], not bool(game.get(row[0])))
			game.free_position = game.camera.position + Vector3.UP * 24.0
			open("sandbox")
		)
	_setting_switch(list, t("交通车辆", "City traffic"), "traffic")
	_setting_switch(list, t("通缉系统", "Wanted system"), "wanted")
	_slider(list, t("行人密度", "Pedestrian density"), "crowds", 0, 2)
	list.add_child(_button(t("移动速度   ×", "Movement speed   ×") + str(game.speed_scale), func():
		game.speed_scale = 0.75 if game.speed_scale >= 2.5 else game.speed_scale + 0.25
		open("sandbox")
	))
	list.add_child(_button(t("时间   ", "Time   ") + _time(), func():
		game.climate.apply_controls(game,{"hour":game.climate.hour+3.0})
		open("sandbox")
	))
	list.add_child(_button(t("天气   ", "Weather   ") + _weather(), func():
		game.climate.apply_controls(game,{"weather":(game.climate.weather+1)%game.climate.WEATHER_ZH.size()})
		open("sandbox")
	))
	list.add_child(_button(t("生成车辆", "Spawn vehicle"), func(): open("garage")))
	list.add_child(_button(t("删除附近停放的车辆", "Remove nearby parked cars"), func():
		for car in game.cars.duplicate():
			if car != game.driving and car.position.distance_to(game.focus()) < 35:
				game.cars.erase(car)
				car.queue_free()
	))
	list.add_child(_button(t("通缉星级   ", "Wanted level   ") + str(game.wanted), func():
		game.set_wanted((game.wanted + 1) % 6)
		open("sandbox")
	))

func _about() -> void:
	var col := _card(t("关于游戏", "About"), func(): open(parent_screen))
	for text in [
		"Shanghai Skyline   ·   V%s" % ProjectSettings.get_setting("application/config/version"),
		t("离线单机 · 上海陆家嘴、外滩与黄浦江", "Offline single-player · Lujiazui, the Bund and the Huangpu"),
		"© OpenStreetMap contributors · ODbL 1.0",
		"https://www.openstreetmap.org/copyright",
		t("原创程序化模型与合成音效", "Original procedural models and synthesized audio"),
		"Godot Engine · MIT  /  Noto Sans CJK SC · OFL 1.1",
	]:
		col.add_child(_label(text, 17, MUTED))

func _time() -> String:
	var minute := posmod(floori(game.climate.display_hour()*60.0+0.000001),1440)
	return "%02d:%02d" % [floori(minute/60.0), minute%60]

func _weather() -> String:
	var index: int = game.climate.display_weather()
	return t(Weather.WEATHER_ZH[index], Weather.WEATHER_EN[index])

func show_notice() -> void:
	if not is_instance_valid(content) or game.notice_text.is_empty() or Time.get_ticks_msec() > game.notice_until:
		return
	if not is_instance_valid(notice_panel):
		notice_panel = _panel(content, Color("#0c202ee8"), Color("#98c8bf86"))
		_set_rect(notice_panel, Vector4(0.5, 1, 0.5, 1), Vector4(-244, -80, 244, -32))
		notice_label = _label("", 15, CREAM)
		notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice_panel.add_child(notice_label)
	notice_panel.visible = true
	notice_label.text = game.notice_text

func hurt() -> void:
	flash = 0.45

func _process(delta: float) -> void:
	if is_instance_valid(notice_panel) and Time.get_ticks_msec() > game.notice_until:
		notice_panel.hide()
	if screen == "photo" and is_instance_valid(photo_coordinates):
		var position: Vector3 = game.camera.global_position
		var geo: Vector2 = game.photography.map_coordinates(position)
		photo_coordinates.text = "%.5f° N  %.5f° E  ·  %.0f m" % [geo.y,geo.x,position.y]
	if screen != "game" or not is_instance_valid(hud):
		return
	flash = maxf(0, flash - delta * 1.14)
	damage_tint.color.a = flash
	hud.visible = not game.photo_mode
	refresh += delta
	if refresh < 0.16:
		return
	refresh = 0
	clock.text = _time() + "  /  " + _weather()
	balance.text = "¥  %s" % game.money
	health.value = game.player.health
	energy.value = game.player.stamina
	stars.text = "★".repeat(game.wanted) + "☆".repeat(5 - game.wanted)
	stars.modulate.a = 1.0 if game.wanted > 0 else 0.45
	var flying: bool = game.player.flight.active
	speed.visible = game.driving != null
	flight_readout.visible = flying
	if flying:
		speed.text = "%03d km/h" % roundi(game.player.velocity.length()*3.6)
		var direction := posmod(roundi(rad_to_deg(-float(game.yaw))),360)
		var mode := t("降落", "Landing") if game.player.flight.landing else (t("滑翔", "Glide") if game.player.flight.gliding else t("档位", "Gear") + " %d" % (game.player.flight.gear+1))
		flight_readout.text = "%03d km/h  ·  %03d°  ·  %s\n%s %d m  /  %s %d m" % [
			roundi(game.player.velocity.length()*3.6), direction, mode, t("海拔", "Altitude"),
			roundi(game.player.position.y), t("离地", "AGL"), roundi(game.player.flight.ground_clearance(game.player))]
	elif speed.visible:
		speed.text = "%03d km/h" % int(absf(game.driving.speed) * 3.6)
	mission.text = game.missions.job_name()
	var hint: String = game.interaction_hint()
	guidance.text = hint if not hint.is_empty() else game.missions.detail()
	debug_panel.visible = debug
	if debug:
		var time: Vector2 = game.rendering.frame_times()
		debug_panel.text = "%s  ·  %s FPS  ·  %.1f MiB
CPU %.1f ms  GPU %.1f ms  TILE %.2f ms
DRAW %d   TRI %d   MAP %d / %d
SUN %+.1f°  KEY %.2f  AMB %.2f  EXP %.2f × %.2f
LOD %.2f  TEX %.2f  %s" % [
			game.rendering.method,Engine.get_frames_per_second(),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,
			time.x,time.y,game.world.mount_time_ms,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),game.world.loaded.size(),game.world.pending.size(),
			game.climate.solar_elevation,game.climate.sun.light_energy,game.climate.environment.ambient_light_energy,
			game.climate.environment.tonemap_exposure,game.rendering.exposure.exposure_multiplier,
			game.get_viewport().mesh_lod_threshold,game.settings.texture_detail,game.climate.WEATHER_EN[game.climate.weather],
		]
