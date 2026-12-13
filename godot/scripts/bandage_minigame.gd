class_name BandageMinigame
extends Control

signal finished(succeeded: bool)
signal cancel_requested

const KEY_ANGLE_STEP := PI / 4.0
const WRAP_RADIUS_FACTOR := 1.04
const MIN_POINTER_MOVE_FACTOR := 0.015
const WRAP_PATH_TOLERANCE_FACTOR := 0.16
const TENSION_PULL_DISTANCE_FACTOR := 0.7
const MIN_WRAP_ANGLE_STEP := 0.008
const MAX_WRAP_ANGLE_STEP := PI / 3.0
const LENGTH_EPSILON := 0.0001
const COVERAGE_EPSILON := 0.001

var _item: ItemData
var _injury: PatientInjury
var _dragging := false
var _touch_index := -1
var _finished := false
var _used_length := 0.0
var _wrap_progress := 0.0
var _tension := 0.0
var _pressure := 0.0
var _last_pointer := Vector2.ZERO
var _marker_position := Vector2.ZERO
var _last_angle := 0.0
var _start_angle := 0.0
var _last_position_on_wrap_path := true
var _wrap_direction := 0
var _last_key_progress := 0.0
var _key_progresses: Array[float] = []
var failure_reason := ""


func begin(item: ItemData, injury: PatientInjury) -> void:
	_item = item
	_injury = injury
	_dragging = false
	_touch_index = -1
	_finished = false
	_used_length = 0.0
	_wrap_progress = 0.0
	_tension = 0.0
	_pressure = 0.0
	_wrap_direction = 0
	_last_key_progress = 0.0
	failure_reason = ""
	_key_progresses.clear()
	_marker_position = _start_marker()
	_last_pointer = _marker_position
	_last_angle = (_marker_position - _arm_center()).angle()
	_start_angle = _last_angle
	_last_position_on_wrap_path = true
	_key_progresses.append(0.0)
	queue_redraw()


func cancel() -> void:
	_dragging = false
	_touch_index = -1
	_item = null
	_injury = null
	_used_length = 0.0
	_wrap_progress = 0.0
	_tension = 0.0
	_pressure = 0.0
	_wrap_direction = 0
	_last_key_progress = 0.0
	_key_progresses.clear()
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
	var wrap_radius := base_radius * WRAP_RADIUS_FACTOR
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
	draw_arc(center, wrap_radius, 0.0, TAU, 96, item_color * Color(1.0, 1.0, 1.0, 0.28), 2.0, true)
	draw_arc(center, arm_radius, 0.0, TAU, 96, Color("e2b291"), 3.0, true)
	if _tension > 0.0:
		var wrap_point := center + Vector2.RIGHT.rotated(_last_angle) * wrap_radius
		draw_line(wrap_point, _marker_position, item_color, 4.0, true)

	if not _key_progresses.is_empty():
		var trail := PackedVector2Array()
		for progress in _key_progresses:
			trail.append(_surface_point(progress, center))
		if _dragging:
			trail.append(_surface_point(_wrap_progress, center) if _tension <= 0.0 else _marker_position)
		if trail.size() > 1:
			draw_polyline(trail, item_color, 7.0, true)
		for point in trail:
			draw_circle(point, 5.0, Color("eee4cc"))

	if _item.icon != null:
		draw_texture_rect(_item.icon, Rect2(_marker_position - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), false)
	else:
		draw_circle(_marker_position, 14.0, item_color)

	var graph_width := minf(size.x - 40.0, 520.0)
	var graph_height := minf(96.0, size.y * 0.18)
	var graph_rect := Rect2(Vector2((size.x - graph_width) * 0.5, size.y - graph_height - 28.0), Vector2(graph_width, graph_height))
	_draw_pressure_curve(graph_rect, item_color)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(20.0, center.y + wrap_radius + 12.0),
		"Обмотай рану на %.1f оберти." % _injury.required_wraps,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 40.0,
		14,
		Color("c3c0b3")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(20.0, center.y + wrap_radius + 30.0),
		"Потягни бинт від кола, щоб підняти тиск.",
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 40.0,
		14,
		Color("c3c0b3")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(graph_rect.position.x, graph_rect.position.y - 29.0),
		"Тиск %d%% / %d%%   ·   Покриття %.1f / %.1f" % [
			roundi(_pressure * 100.0),
			roundi(_injury.required_pressure * 100.0),
			_wrap_progress / TAU,
			_injury.required_wraps
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		graph_width,
		14,
		Color("ddd8c9")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(graph_rect.position.x, graph_rect.position.y - 12.0),
		"Залишок бинта %.1f / %.1f од." % [maxf(0.0, _item.bandage_length - _used_length), _item.bandage_length],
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
	_last_position_on_wrap_path = absf(position.distance_to(_arm_center()) - _base_radius() * WRAP_RADIUS_FACTOR) <= _base_radius() * WRAP_PATH_TOLERANCE_FACTOR
	queue_redraw()


func _move_bandage(position: Vector2) -> void:
	if not _dragging or _finished:
		return
	var base_radius := _base_radius()
	if position.distance_to(_last_pointer) < base_radius * MIN_POINTER_MOVE_FACTOR:
		return

	var center := _arm_center()
	var current_angle := (position - center).angle()
	var radial_distance := position.distance_to(center)
	var wrap_radius := base_radius * WRAP_RADIUS_FACTOR
	var on_wrap_path := absf(radial_distance - wrap_radius) <= base_radius * WRAP_PATH_TOLERANCE_FACTOR
	var angle_delta := wrapf(current_angle - _last_angle, -PI, PI)
	var tension_distance := radial_distance - wrap_radius - base_radius * WRAP_PATH_TOLERANCE_FACTOR
	_tension = clampf(tension_distance / (base_radius * TENSION_PULL_DISTANCE_FACTOR), 0.0, 1.0) if not on_wrap_path else 0.0
	_pressure = _item.pressure_at(_tension)

	if on_wrap_path and _last_position_on_wrap_path:
		var absolute_angle_delta := absf(angle_delta)
		if absolute_angle_delta >= MIN_WRAP_ANGLE_STEP and absolute_angle_delta <= MAX_WRAP_ANGLE_STEP:
			var movement_direction := 1 if angle_delta > 0.0 else -1
			if _wrap_direction == 0:
				_wrap_direction = movement_direction
			if movement_direction == _wrap_direction:
				_consume_wrap_angle(absolute_angle_delta)

	_last_pointer = position
	_last_angle = current_angle
	_last_position_on_wrap_path = on_wrap_path
	_marker_position = position
	_update_result()
	queue_redraw()


func _consume_wrap_angle(angle: float) -> void:
	var remaining_length := maxf(0.0, _item.bandage_length - _used_length)
	var accepted_angle := minf(angle, remaining_length / WRAP_RADIUS_FACTOR)
	_wrap_progress += accepted_angle
	_used_length = minf(_used_length + accepted_angle * WRAP_RADIUS_FACTOR, _item.bandage_length)
	while _wrap_progress - _last_key_progress >= KEY_ANGLE_STEP:
		_last_key_progress += KEY_ANGLE_STEP
		_key_progresses.append(_last_key_progress)
	if _used_length >= _item.bandage_length - LENGTH_EPSILON:
		_used_length = _item.bandage_length
		_update_result()


func _update_result() -> void:
	if _item == null or _injury == null or _finished:
		return
	var coverage_met := _wrap_progress + COVERAGE_EPSILON >= _injury.required_wraps * TAU
	if _used_length >= _item.bandage_length - LENGTH_EPSILON:
		_finish(false)
	elif coverage_met and _pressure >= _injury.required_pressure:
		_finish(true)


func _finish(succeeded: bool) -> void:
	if _finished:
		return
	_finished = true
	_dragging = false
	if not succeeded:
		var coverage_missing := _wrap_progress + COVERAGE_EPSILON < _injury.required_wraps * TAU
		var pressure_missing := _pressure < _injury.required_pressure
		if coverage_missing and pressure_missing:
			failure_reason = "покриття й тиску"
		elif coverage_missing:
			failure_reason = "покриття"
		elif pressure_missing:
			failure_reason = "тиску"
		else:
			failure_reason = "матеріалу"
	finished.emit(succeeded)


func _end_drag(touch_index: int) -> void:
	if not _dragging or (touch_index >= 0 and touch_index != _touch_index):
		return
	_dragging = false
	_touch_index = -1
	_tension = 0.0
	_pressure = 0.0
	_marker_position = _arm_center() + Vector2.RIGHT.rotated(_last_angle) * _base_radius() * WRAP_RADIUS_FACTOR
	_last_pointer = _marker_position
	_last_position_on_wrap_path = true
	queue_redraw()


func _draw_pressure_curve(rect: Rect2, color: Color) -> void:
	draw_rect(rect, Color("1b201c"), true)
	draw_rect(rect, Color("45493d"), false, 1.0)
	var threshold_y := rect.position.y + (1.0 - _injury.required_pressure) * rect.size.y
	draw_line(Vector2(rect.position.x, threshold_y), Vector2(rect.end.x, threshold_y), Color("b96d5f"), 1.5, true)

	var graph := PackedVector2Array()
	for index in range(33):
		var tension := float(index) / 32.0
		var pressure := _item.pressure_at(tension)
		graph.append(Vector2(rect.position.x + tension * rect.size.x, rect.end.y - pressure * rect.size.y))
	if graph.size() > 1:
		draw_polyline(graph, color, 3.0, true)

	var marker := Vector2(rect.position.x + _tension * rect.size.x, rect.end.y - _pressure * rect.size.y)
	draw_circle(marker, 5.0, Color("f1e6cf"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, rect.size.y - 7.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color("aaa899"))
	draw_string(ThemeDB.fallback_font, rect.end + Vector2(-58.0, -7.0), "НАТЯГ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color("aaa899"))


func _arm_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.36)


func _surface_point(progress: float, center: Vector2) -> Vector2:
	var direction := _wrap_direction if _wrap_direction != 0 else 1
	var angle := _start_angle + direction * progress
	var layer := floori(progress / TAU)
	var surface_radius := _base_radius() * (1.0 - _pressure * 0.28) * WRAP_RADIUS_FACTOR
	var layer_offset := layer * _base_radius() * 0.04
	return center + Vector2.RIGHT.rotated(angle) * (surface_radius + layer_offset)


func _base_radius() -> float:
	return maxf(42.0, minf(minf(size.x * 0.24, size.y * 0.22), 190.0))


func _start_marker() -> Vector2:
	return _arm_center() + Vector2(0.0, -_base_radius() * WRAP_RADIUS_FACTOR)


func _cancel_rect() -> Rect2:
	return Rect2(Vector2(size.x - 124.0, 14.0), Vector2(108.0, 44.0))
