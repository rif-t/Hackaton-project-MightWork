class_name BandageMinigame
extends Control

signal finished(succeeded: bool)
signal cancel_requested

const KEY_ANGLE_STEP := PI / 4.0
const MIN_WRAP_ANGLE := TAU
const MIN_USED_FRACTION := 0.96

var _item: ItemData
var _injury: PatientInjury
var _dragging := false
var _touch_index := -1
var _finished := false
var _used_length := 0.0
var _wrap_progress := 0.0
var _pressure := 0.0
var _last_pointer := Vector2.ZERO
var _marker_position := Vector2.ZERO
var _last_angle := 0.0
var _last_key_position := Vector2.ZERO
var _last_key_progress := 0.0
var _key_positions: Array[Vector2] = []
var _stretch_samples: Array[float] = []


func begin(item: ItemData, injury: PatientInjury) -> void:
	_item = item
	_injury = injury
	_dragging = false
	_touch_index = -1
	_finished = false
	_used_length = 0.0
	_wrap_progress = 0.0
	_pressure = 0.0
	_key_positions.clear()
	_stretch_samples.clear()
	_marker_position = _start_marker()
	_last_pointer = _marker_position
	_last_key_position = _marker_position
	_last_key_progress = 0.0
	queue_redraw()


func cancel() -> void:
	_dragging = false
	_touch_index = -1
	_item = null
	_injury = null
	_key_positions.clear()
	_stretch_samples.clear()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if not _dragging:
			_marker_position = _start_marker()
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("111512"))
	if _item == null or _injury == null:
		return

	var center := _arm_center()
	var base_radius := _base_radius()
	var arm_radius := base_radius * (1.0 - _pressure * 0.28)
	var item_color := _item.pressure_color

	draw_string(ThemeDB.fallback_font, Vector2(24.0, 38.0), "ЗУПИНКА КРОВОТЕЧІ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color("d9d4c5"))
	draw_string(ThemeDB.fallback_font, Vector2(24.0, 64.0), _item.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, item_color)
	draw_rect(_cancel_rect(), Color("292d28"), true)
	draw_rect(_cancel_rect(), Color("585a4c"), false, 1.0)
	draw_string(ThemeDB.fallback_font, _cancel_rect().position + Vector2(16.0, 29.0), "НАЗАД", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color("ddd8c9"))

	draw_circle(center, base_radius * 1.25, Color("322b25"))
	draw_circle(center, arm_radius, Color("c58f6e"))
	draw_circle(center + Vector2(0.0, arm_radius * 0.2), arm_radius * 0.14, Color("9f594d"))
	draw_arc(center, base_radius * 1.35, 0.0, TAU, 96, item_color * Color(1.0, 1.0, 1.0, 0.28), 2.0, true)
	draw_arc(center, arm_radius, 0.0, TAU, 96, Color("e2b291"), 3.0, true)

	if _key_positions.size() > 0:
		var trail := PackedVector2Array()
		for point in _key_positions:
			trail.append(point)
		if _dragging:
			trail.append(_marker_position)
		if trail.size() > 1:
			draw_polyline(trail, item_color, 7.0, true)
		for point in _key_positions:
			draw_circle(point, 5.0, Color("eee4cc"))

	if _item.icon != null:
		draw_texture_rect(_item.icon, Rect2(_marker_position - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), false)
	else:
		draw_circle(_marker_position, 14.0, item_color)

	var graph_width := minf(size.x - 40.0, 520.0)
	var graph_height := minf(96.0, size.y * 0.18)
	var graph_rect := Rect2(Vector2((size.x - graph_width) * 0.5, size.y - graph_height - 28.0), Vector2(graph_width, graph_height))
	_draw_pressure_curve(graph_rect, item_color)

	var used_fraction := _used_fraction()
	var instruction := "Веди бинт по колу й сильніше розтягуй між позиціями, щоб підняти тиск."
	draw_string(ThemeDB.fallback_font, Vector2(20.0, center.y + base_radius * 1.35 + 20.0), instruction, HORIZONTAL_ALIGNMENT_CENTER, size.x - 40.0, 14, Color("c3c0b3"))
	draw_string(
		ThemeDB.fallback_font,
		Vector2(graph_rect.position.x, graph_rect.position.y - 10.0),
		"Тиск %d%%   ·   Використано бинта %d%%   ·   Поріг %d%%" % [
			roundi(_pressure * 100.0),
			roundi(used_fraction * 100.0),
			roundi(_injury.required_pressure * 100.0)
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		graph_width,
		14,
		Color("ddd8c9")
	)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag(event.position, -1)
		else:
			_end_drag(-1)
		accept_event()
	elif event is InputEventMouseMotion and _dragging and _touch_index < 0:
		_move_bandage(event.position)
		accept_event()
	elif event is InputEventScreenTouch:
		var position := make_canvas_position_local(event.position)
		if event.pressed:
			_begin_drag(position, event.index)
		else:
			_end_drag(event.index)
		accept_event()
	elif event is InputEventScreenDrag and _dragging and event.index == _touch_index:
		_move_bandage(make_canvas_position_local(event.position))
		accept_event()


func _begin_drag(position: Vector2, touch_index: int) -> void:
	if _finished or _dragging or _item == null or _injury == null:
		return
	if _cancel_rect().has_point(position):
		cancel_requested.emit()
		return
	if position.distance_to(_marker_position) > maxf(52.0, _base_radius() * 0.45):
		return
	_dragging = true
	_touch_index = touch_index
	_marker_position = position
	_last_pointer = position
	_last_angle = (position - _arm_center()).angle()
	_last_key_position = position
	_last_key_progress = _wrap_progress
	queue_redraw()


func _move_bandage(position: Vector2) -> void:
	if not _dragging or _finished:
		return
	var base_radius := _base_radius()
	var distance := position.distance_to(_last_pointer)
	if distance <= 0.1:
		return
	var current_angle := (position - _arm_center()).angle()
	var angle_delta := wrapf(current_angle - _last_angle, -PI, PI)
	_wrap_progress += angle_delta
	_used_length = minf(_used_length + distance / base_radius, _item.bandage_length)

	var key_progress := _wrap_progress - _last_key_progress
	if absf(key_progress) >= KEY_ANGLE_STEP:
		var segment_angle := minf(absf(key_progress), PI)
		var expected_chord := 2.0 * base_radius * 1.35 * sin(segment_angle * 0.5)
		var actual_chord := _last_key_position.distance_to(position)
		var stretch := clampf(actual_chord / maxf(expected_chord, base_radius * 0.12), 0.0, 1.0)
		_stretch_samples.append(stretch)
		_key_positions.append(position)
		_last_key_position = position
		_last_key_progress = _wrap_progress

	_last_pointer = position
	_last_angle = current_angle
	_marker_position = position
	_update_pressure()


func _update_pressure() -> void:
	var average_stretch := 0.0
	if not _stretch_samples.is_empty():
		var total_stretch := 0.0
		for stretch in _stretch_samples:
			total_stretch += stretch
		average_stretch = total_stretch / _stretch_samples.size()
	_pressure = _item.pressure_at(_used_fraction() * average_stretch)
	queue_redraw()

	if (
		absf(_wrap_progress) >= MIN_WRAP_ANGLE
		and _used_fraction() >= MIN_USED_FRACTION
		and _pressure >= _injury.required_pressure
	):
		_finish(true)
	elif _used_fraction() >= 1.0:
		_finish(false)


func _finish(succeeded: bool) -> void:
	if _finished:
		return
	_finished = true
	_dragging = false
	finished.emit(succeeded)


func _end_drag(touch_index: int) -> void:
	if not _dragging or (touch_index >= 0 and touch_index != _touch_index):
		return
	_dragging = false
	_touch_index = -1
	queue_redraw()


func _draw_pressure_curve(rect: Rect2, color: Color) -> void:
	draw_rect(rect, Color("1b201c"), true)
	draw_rect(rect, Color("45493d"), false, 1.0)
	var threshold_y := rect.position.y + (1.0 - _injury.required_pressure) * rect.size.y
	draw_line(Vector2(rect.position.x, threshold_y), Vector2(rect.end.x, threshold_y), Color("b96d5f"), 1.5, true)

	var graph := PackedVector2Array()
	for index in range(33):
		var amount := float(index) / 32.0
		var force := _item.pressure_at(amount * _average_stretch())
		graph.append(Vector2(rect.position.x + amount * rect.size.x, rect.end.y - force * rect.size.y))
	if graph.size() > 1:
		draw_polyline(graph, color, 3.0, true)

	var used_fraction := _used_fraction()
	var marker := Vector2(rect.position.x + used_fraction * rect.size.x, rect.end.y - _pressure * rect.size.y)
	draw_circle(marker, 5.0, Color("f1e6cf"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, rect.size.y - 7.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color("aaa899"))
	draw_string(ThemeDB.fallback_font, rect.end + Vector2(-18.0, -7.0), "100", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color("aaa899"))


func _average_stretch() -> float:
	if _stretch_samples.is_empty():
		return 0.0
	var total_stretch := 0.0
	for stretch in _stretch_samples:
		total_stretch += stretch
	return total_stretch / _stretch_samples.size()


func _used_fraction() -> float:
	if _item == null or _item.bandage_length <= 0.0:
		return 0.0
	return clampf(_used_length / _item.bandage_length, 0.0, 1.0)


func _arm_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.36)


func _base_radius() -> float:
	return maxf(42.0, minf(minf(size.x * 0.24, size.y * 0.22), 190.0))


func _start_marker() -> Vector2:
	return _arm_center() + Vector2(0.0, -_base_radius() * 1.35)


func _cancel_rect() -> Rect2:
	return Rect2(Vector2(size.x - 124.0, 14.0), Vector2(108.0, 44.0))
