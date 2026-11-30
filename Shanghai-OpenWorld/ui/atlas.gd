extends Control

const MapShader = preload("res://shaders/atlas.gdshader")
const TEXTURE = preload("res://maps/atlas.png")
const Commerce = preload("res://systems/lujiazui_commerce.gd")
var game
var miniature := false
var map := TextureRect.new()
var mat := ShaderMaterial.new()
var midpoint := Vector2.ZERO
var span := Vector2.ONE
var zoom := 1.0
var selected := Vector3.INF
var selected_station := ""
var selected_road_point := ""
var selected_commerce := ""
var pointers: Dictionary = {}
var drag_anchor := Vector2(-1, -1)
var drag_moved := false
var font: Font
var last_center := Vector3.INF
var road_strokes: Array[Vector4] = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE if miniature else Control.MOUSE_FILTER_STOP
	mat.shader = MapShader
	mat.set_shader_parameter("round_map", miniature)
	map.texture = TEXTURE
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_SCALE
	map.material = mat
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.show_behind_parent = true
	font = load("res://assets/textures/city-font.otf")
	if not miniature:
		custom_minimum_size = Vector2(240, 230)

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or game == null or size.y < 2.0:
		return
	var bounds: Array = game.world.data.bounds
	if miniature:
		var position: Vector3 = game.focus()
		var scale_m := lerpf(240.0, 1150.0, smoothstep(20.0, 550.0, position.y))
		if game.world.is_water(position):
			scale_m = maxf(scale_m, 930.0)
		midpoint = _meters_to_uv(position)
		span = Vector2(scale_m / (bounds[2] - bounds[0]), scale_m / (bounds[3] - bounds[1]))
		if not last_center.is_finite() or position.distance_squared_to(last_center) > 144.0:
			last_center = position
			_update_road_strokes(position)
	else:
		if midpoint == Vector2.ZERO:
			midpoint = Vector2(0.50, 0.49)
		var aspect := float(bounds[2] - bounds[0]) / float(bounds[3] - bounds[1])
		var panel := size.x / size.y
		span = Vector2(maxf(1.0, panel / aspect), maxf(1.0, aspect / panel)) / zoom
	mat.set_shader_parameter("midpoint", midpoint)
	mat.set_shader_parameter("span", span)
	queue_redraw()

func _update_road_strokes(at: Vector3) -> void:
	road_strokes.clear()
	var window := Rect2(Vector2(at.x,at.z)-Vector2(620,620),Vector2(1240,1240))
	for route: Array in game.world.data.roads:
		var points: Array = route[3]
		for index in range(1, points.size()):
			var a := Vector2(points[index-1][0],points[index-1][1])
			var b := Vector2(points[index][0],points[index][1])
			if window.has_point(a) or window.has_point(b) or window.intersects(Rect2(a,b-a).abs()):
				road_strokes.append(Vector4(a.x,a.y,b.x,b.y))

func _draw_road_strokes(center: Vector2, radius: float) -> void:
	for stroke in road_strokes:
		var a := _screen(Vector3(stroke.x,0,stroke.y))-center
		var b := _screen(Vector3(stroke.z,0,stroke.w))-center
		var direction := b-a
		var length_squared := direction.length_squared()
		if length_squared < .001:
			continue
		var along := -a.dot(direction)/length_squared
		var perpendicular := a+direction*along
		var remainder := radius*radius-perpendicular.length_squared()
		if remainder <= 0.0:
			continue
		var reach := sqrt(remainder/length_squared)
		var start := maxf(0.0,along-reach)
		var finish := minf(1.0,along+reach)
		if start < finish:
			draw_line(center+a+direction*start,center+a+direction*finish,Color("#a4b9be"),1.20,true)

func _meters_to_uv(p: Vector3) -> Vector2:
	var b: Array = game.world.data.bounds
	return Vector2(inverse_lerp(b[0], b[2], p.x), inverse_lerp(b[1], b[3], p.z))

func _screen(p: Vector3) -> Vector2:
	return ((_meters_to_uv(p) - midpoint) / span + Vector2.ONE * 0.5) * size

func _screen_to_metres(at: Vector2) -> Vector3:
	var b: Array = game.world.data.bounds
	var uv := (at / size - Vector2.ONE * 0.5) * span + midpoint
	return Vector3(lerpf(b[0], b[2], clampf(uv.x, 0, 1)), 0.12, lerpf(b[1], b[3], clampf(uv.y, 0, 1)))

func select_station(key: String) -> void:
	selected_commerce = ""
	selected_station = key
	selected_road_point = ""
	selected = game.metro.surface_point(key)
	midpoint = _meters_to_uv(selected)
	zoom = 2.3

func select_road_point(key: String) -> void:
	var entry: Dictionary = game.world.yanan.point(key)
	if entry.is_empty():
		return
	selected_station = ""
	selected_commerce = ""
	selected_road_point = key
	selected = entry.position
	midpoint = _meters_to_uv(selected)
	zoom = 2.3

func select_commerce(key: String) -> void:
	selected_station = ""
	selected_road_point = ""
	selected_commerce = key
	selected = Commerce.arrival(key)
	midpoint = _meters_to_uv(selected)
	zoom = 3.6

func _choose_point(at: Vector2) -> void:
	for entry: Dictionary in game.world.yanan.points():
		if _screen(entry.position).distance_to(at) <= 10.0:
			select_road_point(entry.id)
			return
	var nearest_exit := ""
	var distance := 15.0
	for key: String in game.metro.entrance_ids():
		var point: Vector3 = game.metro.surface_point(key)
		var candidate := _screen(point).distance_to(at)
		if candidate < distance:
			distance = candidate
			nearest_exit = key
	if not nearest_exit.is_empty():
		select_station(nearest_exit)
		return
	for key: String in Commerce.PLACES:
		if _screen(Commerce.arrival(key)).distance_to(at) <= 12.0:
			select_commerce(key)
			return
	selected_station = ""
	selected_commerce = ""
	selected_road_point = ""
	selected = _screen_to_metres(at)

func _draw_commerce() -> void:
	for key: String in Commerce.PLACES:
		var at := _screen(Commerce.arrival(key))
		if not Rect2(Vector2.ZERO, size).grow(-8).has_point(at):
			continue
		var diamond := PackedVector2Array([at+Vector2(-7,0),at+Vector2(0,-7),at+Vector2(7,0),at+Vector2(0,7)])
		draw_colored_polygon(diamond,Color("#5ce4c5"))
		if zoom < 1.8 and selected_commerce != key:
			continue
		var title := Commerce.short_label(game,key)
		var x := 12.0
		var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		if at.x + x + width >= size.x:
			x = -width - 12.0
		var label_at := at + Vector2(x,-10)
		draw_string_outline(font,label_at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,Color("#182732"))
		draw_string(font,label_at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#d9fff3"))

func _draw() -> void:
	if game == null or not is_instance_valid(map) or size.y < 2.0:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.49
	if miniature:
		_draw_road_strokes(center, radius-3.0)
		draw_arc(center, radius, 0, TAU, 64, Color("#cedad8"), 1.7, true)
		draw_arc(center, radius - 4, 0, TAU, 64, Color("#aec3c64a"), 1, true)
		draw_string(font, Vector2(center.x - 4.5, 19), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f0d2a5"))
	var prev := Vector2.INF
	for point in game.itinerary:
		var this := _screen(Vector3(point.x, 0, point.y))
		if prev.is_finite():
			if not miniature or (center.distance_to(this) < radius - 3 and center.distance_to(prev) < radius - 3):
				draw_line(prev, this, Color("#f6b77b"), 2.5 if miniature else 3.2, true)
		prev = this
	if not miniature:
		for entry in game.world.data.landmarks:
			if entry[0] == "mall":
				continue
			var on_map := _screen(Vector3(entry[3][0], 0, entry[3][1]))
			if get_rect().size.x < on_map.x or get_rect().size.y < on_map.y or on_map.x < 0 or on_map.y < 0:
				continue
			draw_circle(on_map, 4, Color("#eaa76f"), true, -1, true)
			if zoom > 1.52 or entry[0] in ["pearl", "shanghai", "bund", "wharf", "bridge"]:
				var tag: String = game.bi(entry[1], entry[2])
				draw_string_outline(font, on_map + Vector2(8, -5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color("#122532"))
				draw_string(font, on_map + Vector2(8, -5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ece6dd"))
		_draw_commerce()
		_draw_road_points()
		var target: Vector3 = selected if selected.is_finite() else game.destination
		if target.is_finite():
			var p := _screen(target)
			draw_arc(p, 11, 0, TAU, 24, Color("#ffc18b"), 2.3, true)
			draw_circle(p, 3.2, Color("#ffc18b"), true, -1, true)
	for key: String in game.metro.entrance_ids():
		var entrance := _screen(game.metro.surface_point(key))
		if not Rect2(Vector2.ZERO, size).grow(-9).has_point(entrance):
			continue
		if miniature and center.distance_to(entrance) > radius - 11:
			continue
		var badge := Rect2(entrance - Vector2(9, 9), Vector2(18, 18))
		var line: String = game.metro.entrance_line(key)
		var label := "M" if miniature else line
		var line_color: Color = game.metro.LINE_COLOR[line]
		draw_rect(badge, line_color.darkened(.38))
		draw_rect(badge, Color("#f7dbe0"), false, 1.5)
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, entrance + Vector2(-label_width*.5, 4.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		if not miniature and key == selected_station:
			var title: String = game.metro.entrance_label(key)
			var offset := Vector2(12, -11)
			if entrance.x + font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14 > size.x:
				offset.x = -font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x - 12
			draw_string_outline(font, entrance + offset, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#182732"))
			draw_string(font, entrance + offset, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	var self_point := center if miniature else _screen(game.focus())
	var rotated := PackedVector2Array()
	for p in [Vector2(0, -10), Vector2(6, 6), Vector2(0, 3), Vector2(-6, 6)]:
		rotated.append(self_point + p.rotated(-game.yaw))
	draw_circle(self_point, 11.0, Color("#084b55"), true, -1, true)
	draw_colored_polygon(rotated, Color("#d5fff3"))

func _draw_road_points() -> void:
	for entry: Dictionary in game.world.yanan.points():
		var p := _screen(entry.position)
		if not Rect2(Vector2.ZERO, size).grow(-6.0).has_point(p):
			continue
		var color := Color("#b79d7c") if entry.role == "closed" else Color("#f9dca0")
		var badge := Rect2(p - Vector2(5, 5), Vector2(10, 10))
		draw_rect(badge, Color("#163743"))
		draw_rect(badge, color, false, 1.4)
		if entry.id != selected_road_point:
			continue
		var title: String = game.bi(entry.zh, entry.en)
		var extent := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var x := clampf(p.x + 13.0, 4.0, maxf(4.0, size.x - extent - 4.0))
		var baseline := Vector2(x, maxf(16.0, p.y - 14.0))
		draw_string_outline(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color("#132532"))
		draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)

func _pan(relative: Vector2) -> void:
	midpoint = (midpoint - relative / size * span).clamp(Vector2.ZERO, Vector2.ONE)

func _gui_input(event: InputEvent) -> void:
	if miniature:
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.19 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.84), 1.0, 7.0)
			accept_event()
		if event.button_index == MOUSE_BUTTON_LEFT and pointers.is_empty():
			if event.pressed:
				drag_anchor = event.position
				drag_moved = false
			elif drag_anchor.x >= 0:
				if not drag_moved:
					_choose_point(event.position)
				drag_anchor = Vector2(-1, -1)
			accept_event()
	elif event is InputEventMouseMotion and drag_anchor.x >= 0 and pointers.is_empty():
		drag_moved = drag_moved or drag_anchor.distance_to(event.position) > 5.0
		if drag_moved:
			_pan(event.relative)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			pointers[event.index] = event.position
			if pointers.size() == 1:
				drag_moved = false
			else:
				drag_moved = true
		elif pointers.has(event.index):
			if pointers.size() == 1 and not drag_moved:
				_choose_point(event.position)
			pointers.erase(event.index)
		accept_event()
	elif event is InputEventScreenDrag and pointers.has(event.index):
		if pointers.size() == 2:
			for index in pointers:
				if index != event.index:
					var old: Vector2 = pointers[event.index]
					var other: Vector2 = pointers[index]
					zoom = clampf(zoom * (event.position.distance_to(other) / maxf(5, old.distance_to(other))), 1.0, 7.0)
					break
		else:
			_pan(event.relative)
		drag_moved = true
		pointers[event.index] = event.position
		accept_event()
