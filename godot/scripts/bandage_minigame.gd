class_name BandageMinigame
extends Control

signal finished(succeeded: bool)
signal cancel_requested

const WRAP_RADIUS_FACTOR := 1.04
const MIN_POINTER_MOVE_FACTOR := 0.015
const SNAP_CAPTURE_FACTOR := 0.22
const SNAP_RELEASE_FACTOR := 0.3
const TENSION_PULL_DISTANCE_FACTOR := 0.25
const MIN_WRAP_ANGLE_STEP := 0.008
const MAX_WRAP_ANGLE_STEP := PI / 3.0
const MAX_UNAMBIGUOUS_ANGLE_STEP := PI - 0.01
const POINT_SAMPLE_INTERVAL := 1.0 / 30.0
const POINT_SPACING_UNITS := 0.1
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
var _snapped_to_surface := true
var _wrap_direction := 0
var _unwrapped_wrap_position := 0.0
var _pending_wrap_angle := 0.0
var _point_sample_accumulator := 0.0
var _last_sampled_progress := 0.0
var _key_progresses: Array[float] = []
var _knot_ready := false
var _retry_available := false
var _locked_pressure := 0.0
var _locked_tension := 0.0
var failure_reason := ""

@onready var _bandage_trail: Line2D = $BandageTrail
@onready var _bandage_marker: TextureRect = $BandageMarker


func _ready() -> void:
	_refresh_bandage_visuals()


func begin(item: ItemData, injury: PatientInjury) -> void:
	_item = item
	_injury = injury
	_reset_attempt()
	queue_redraw()


func _reset_attempt() -> void:
	_dragging = false
	_touch_index = -1
	_finished = false
	_used_length = 0.0
	_wrap_progress = 0.0
	_tension = 0.0
	_pressure = 0.0
	_wrap_direction = 0
	_unwrapped_wrap_position = 0.0
	_pending_wrap_angle = 0.0
	_snapped_to_surface = true
	_point_sample_accumulator = 0.0
	_last_sampled_progress = 0.0
	_knot_ready = false
	_retry_available = false
	_locked_pressure = 0.0
	_locked_tension = 0.0
	failure_reason = ""
	_key_progresses.clear()
	_marker_position = _start_marker()
	_last_pointer = _marker_position
	_last_angle = (_marker_position - _arm_center()).angle()
	_start_angle = _last_angle
	_last_position_on_wrap_path = true
	_key_progresses.append(0.0)
	_refresh_bandage_visuals()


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
	_unwrapped_wrap_position = 0.0
	_pending_wrap_angle = 0.0
	_point_sample_accumulator = 0.0
	_last_sampled_progress = 0.0
	_snapped_to_surface = true
	_knot_ready = false
	_retry_available = false
	_key_progresses.clear()
	if is_node_ready():
		_refresh_bandage_visuals()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if not _dragging:
			_marker_position = _start_marker()
		_refresh_bandage_visuals()
		queue_redraw()


func _process(delta: float) -> void:
	if not _dragging or _finished or _retry_available or _knot_ready:
		return
	_point_sample_accumulator += delta
	var changed := false
	while _point_sample_accumulator >= POINT_SAMPLE_INTERVAL:
		_point_sample_accumulator -= POINT_SAMPLE_INTERVAL
		changed = _sample_surface_points() or changed
	if changed:
		_refresh_bandage_visuals()
		queue_redraw()


func _sample_surface_points(force_endpoint := false) -> bool:
	var spacing_angle := POINT_SPACING_UNITS / WRAP_RADIUS_FACTOR
	var progress_delta := _wrap_progress - _last_sampled_progress
	if progress_delta <= 0.0 or (not force_endpoint and progress_delta <= COVERAGE_EPSILON):
		return false

	# Sample at the timer cadence, then interpolate between those samples so a
	# quick drag cannot leave visible gaps in the bandage trail.
	var start_progress := _last_sampled_progress
	var segment_count := maxi(1, ceili(progress_delta / spacing_angle))
	for index in range(1, segment_count + 1):
		var fraction := float(index) / float(segment_count)
		_key_progresses.append(lerpf(start_progress, _wrap_progress, fraction))
	_last_sampled_progress = _wrap_progress
	return true


func _refresh_bandage_visuals() -> void:
	if not is_node_ready():
		return

	_bandage_marker.position = _marker_position - Vector2(24.0, 24.0)
	_bandage_marker.texture = _item.icon if _item != null else null
	_bandage_marker.visible = _item != null and _item.icon != null

	var points := PackedVector2Array()
	if _item != null and _injury != null:
		for progress in _key_progresses:
			points.append(_surface_point(progress, _arm_center()))
		var pending_progress := maxf(0.0, _wrap_progress - _last_sampled_progress)
		var spacing_angle := POINT_SPACING_UNITS / WRAP_RADIUS_FACTOR
		var pending_segments := ceili(pending_progress / spacing_angle)
		for index in range(1, pending_segments + 1):
			var progress := _last_sampled_progress + pending_progress * float(index) / float(pending_segments)
			points.append(_surface_point(progress, _arm_center()))
		if (_dragging and not _snapped_to_surface) or (_knot_ready and _tension > 0.0):
			points.append(_marker_position)
		_bandage_trail.default_color = _item.pressure_color
	_bandage_trail.points = points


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

	if _item.icon == null:
		draw_circle(_marker_position, 14.0, item_color)

	var graph_width := minf(size.x - 40.0, 520.0)
	var graph_height := minf(96.0, size.y * 0.18)
	var graph_rect := Rect2(Vector2((size.x - graph_width) * 0.5, size.y - graph_height), Vector2(graph_width, graph_height))
	_draw_pressure_curve(graph_rect, item_color)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(20.0, center.y + wrap_radius + 28.0),
		"Обмотай рану на %.1f оберти." % _injury.required_wraps,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 40.0,
		14,
		Color("c3c0b3")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(20.0, center.y + wrap_radius + 46.0),
		"Потягни бинт від кола до 100% після обмотування." if _coverage_fraction() < 1.0 else "Потягни бинт від кола до 100% і зав'яжи вузол.",
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 40.0,
		14,
		Color("c3c0b3")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(graph_rect.position.x, graph_rect.position.y - 29.0),
		"Тиск %d%% / %d%%   ·   Покриття %d%%" % [
			roundi(_pressure * 100.0),
			roundi(_injury.required_pressure * 100.0),
			roundi(_coverage_fraction() * 100.0)
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		graph_width,
		14,
		Color("ddd8c9")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(graph_rect.position.x, graph_rect.position.y - 12.0),
		"Оберти %.1f / %.1f   ·   Бинт %.1f / %.1f од." % [
			_wrap_progress / TAU,
			_injury.required_wraps,
			maxf(0.0, _item.bandage_length - _used_length),
			_item.bandage_length
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		graph_width,
		14,
		Color("ddd8c9")
	)
	if _retry_available:
		draw_string(ThemeDB.fallback_font, Vector2(24.0, 96.0), "Спробу не завершено: бракувало %s." % failure_reason, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("d68b77"))
	elif _knot_ready:
		draw_string(ThemeDB.fallback_font, Vector2(24.0, 96.0), "Покриття 100% і тиск достатні. Зав'яжи вузол.", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("a4c18a"))
	if _retry_available or _knot_ready:
		var action_rect := _action_rect()
		var action_color := Color("63513a") if _retry_available else Color("496b4b")
		draw_rect(action_rect, action_color, true)
		draw_rect(action_rect, Color("d3c8a8"), false, 1.5)
		draw_string(
			ThemeDB.fallback_font,
			action_rect.position + Vector2(0.0, action_rect.size.y * 0.68),
			"СПРОБУВАТИ ЗНОВУ" if _retry_available else "ЗАВ'ЯЗАТИ ВУЗОЛ",
			HORIZONTAL_ALIGNMENT_CENTER,
			action_rect.size.x,
			14,
			Color("f2ead6")
		)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _handle_action_press(event.position):
				accept_event()
				return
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
			if _handle_action_press(position):
				accept_event()
				return
			_begin_drag(position, event.index)
		else:
			_end_drag(event.index)
		accept_event()
	elif event is InputEventScreenDrag and _dragging and event.index == _touch_index:
		_move_bandage(make_canvas_position_local(event.position))
		accept_event()


func _begin_drag(position: Vector2, touch_index: int) -> void:
	if _finished or _dragging or _knot_ready or _retry_available or _item == null or _injury == null:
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
	var snap_distance := absf(position.distance_to(_arm_center()) - _base_radius() * WRAP_RADIUS_FACTOR)
	_snapped_to_surface = snap_distance <= _base_radius() * SNAP_CAPTURE_FACTOR
	_last_position_on_wrap_path = _snapped_to_surface
	_refresh_bandage_visuals()
	queue_redraw()


func _move_bandage(position: Vector2) -> void:
	if not _dragging or _finished or _retry_available or _knot_ready:
		return
	var base_radius := _base_radius()
	if position.distance_to(_last_pointer) < base_radius * MIN_POINTER_MOVE_FACTOR:
		return

	var center := _arm_center()
	var current_angle := (position - center).angle()
	var radial_distance := position.distance_to(center)
	var wrap_radius := base_radius * WRAP_RADIUS_FACTOR
	var snap_distance := absf(radial_distance - wrap_radius)
	if _snapped_to_surface:
		if snap_distance > base_radius * SNAP_RELEASE_FACTOR:
			_snapped_to_surface = false
	elif snap_distance <= base_radius * SNAP_CAPTURE_FACTOR:
		_snapped_to_surface = true
	var on_wrap_path := _snapped_to_surface
	var angle_delta := wrapf(current_angle - _last_angle, -PI, PI)
	var tension_distance := radial_distance - wrap_radius - base_radius * SNAP_RELEASE_FACTOR
	var can_tighten := _coverage_fraction() >= 1.0
	_tension = clampf(tension_distance / (base_radius * TENSION_PULL_DISTANCE_FACTOR), 0.0, 1.0) if can_tighten and not _snapped_to_surface else 0.0
	_pressure = _item.pressure_at(_tension)

	if on_wrap_path and _last_position_on_wrap_path and not can_tighten:
		_process_wrap_angle(angle_delta)
	else:
		_pending_wrap_angle = 0.0

	_last_pointer = position
	_last_angle = current_angle
	_last_position_on_wrap_path = on_wrap_path
	_marker_position = center + (position - center).normalized() * wrap_radius if _snapped_to_surface else position
	_update_result()
	_refresh_bandage_visuals()
	queue_redraw()


func _process_wrap_angle(angle_delta: float) -> void:
	var absolute_angle_delta := absf(angle_delta)
	if absolute_angle_delta >= MAX_UNAMBIGUOUS_ANGLE_STEP:
		_pending_wrap_angle = 0.0
		return
	_pending_wrap_angle += angle_delta
	if absf(_pending_wrap_angle) < MIN_WRAP_ANGLE_STEP:
		return
	if _wrap_direction == 0:
		_wrap_direction = 1 if _pending_wrap_angle > 0.0 else -1

	# Subdivide large input gaps instead of dropping them and stalling coverage.
	var accepted_angle := _pending_wrap_angle
	_pending_wrap_angle = 0.0
	var segment_count := maxi(1, ceili(absf(accepted_angle) / MAX_WRAP_ANGLE_STEP))
	var angle_step := accepted_angle / float(segment_count)
	for _index in range(segment_count):
		_unwrapped_wrap_position += angle_step * _wrap_direction
		var new_progress := maxf(_wrap_progress, _unwrapped_wrap_position)
		if new_progress > _wrap_progress:
			_consume_wrap_angle(new_progress - _wrap_progress)
			if _retry_available or _knot_ready:
				return


func _consume_wrap_angle(angle: float) -> void:
	var remaining_length := maxf(0.0, _item.bandage_length - _used_length)
	var remaining_coverage := maxf(0.0, _injury.required_wraps * TAU - _wrap_progress)
	var accepted_angle := minf(angle, minf(remaining_length / WRAP_RADIUS_FACTOR, remaining_coverage))
	_wrap_progress += accepted_angle
	_used_length = minf(_used_length + accepted_angle * WRAP_RADIUS_FACTOR, _item.bandage_length)
	if _used_length >= _item.bandage_length - LENGTH_EPSILON:
		_used_length = _item.bandage_length
		_update_result()


func _update_result() -> void:
	if _item == null or _injury == null or _finished:
		return
	if _retry_available or _knot_ready:
		return
	var coverage_met := _coverage_fraction() >= 1.0
	if _used_length >= _item.bandage_length - LENGTH_EPSILON:
		_fail_attempt()
	elif coverage_met and _pressure >= _injury.required_pressure:
		_sample_surface_points(true)
		_knot_ready = true
		_locked_pressure = _pressure
		_locked_tension = _tension
		_dragging = false
		_touch_index = -1


func _fail_attempt() -> void:
	if _retry_available or _knot_ready or _finished:
		return
	_sample_surface_points(true)
	var coverage_missing := _coverage_fraction() < 1.0
	var pressure_missing := _pressure < _injury.required_pressure
	if coverage_missing and pressure_missing:
		failure_reason = "покриття й тиску"
	elif coverage_missing:
		failure_reason = "покриття"
	elif pressure_missing:
		failure_reason = "тиску"
	else:
		failure_reason = "матеріалу"
	_retry_available = true
	_dragging = false
	_touch_index = -1
	_tension = 0.0
	_pressure = 0.0
	queue_redraw()


func _handle_action_press(position: Vector2) -> bool:
	if _cancel_rect().has_point(position):
		cancel_requested.emit()
		return true
	if not (_retry_available or _knot_ready) or not _action_rect().has_point(position):
		return false
	if _retry_available:
		_retry_attempt()
	else:
		_finish(true)
	return true


func _retry_attempt() -> void:
	if not _retry_available or _item == null or _injury == null:
		return
	_reset_attempt()
	queue_redraw()


func _coverage_fraction() -> float:
	if _injury == null or _injury.required_wraps <= 0.0:
		return 0.0
	return clampf(_wrap_progress / (_injury.required_wraps * TAU), 0.0, 1.0)


func _finish(succeeded: bool) -> void:
	if _finished:
		return
	if succeeded and (not _knot_ready or _pressure < _injury.required_pressure):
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
	_sample_surface_points(true)
	if _knot_ready:
		_pressure = _locked_pressure
		_tension = _locked_tension
	else:
		_tension = 0.0
		_pressure = 0.0
	_marker_position = _arm_center() + Vector2.RIGHT.rotated(_last_angle) * _base_radius() * WRAP_RADIUS_FACTOR
	_last_pointer = _marker_position
	_last_position_on_wrap_path = true
	_snapped_to_surface = true
	_pending_wrap_angle = 0.0
	_refresh_bandage_visuals()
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


func _action_rect() -> Rect2:
	var graph_height := minf(96.0, size.y * 0.18)
	var graph_top := size.y - graph_height
	var width := minf(196.0, size.x - 40.0)
	var top_of_hand := _arm_center().y + _base_radius() * WRAP_RADIUS_FACTOR
	var top := minf(top_of_hand + 48.0, graph_top - 44.0)
	return Rect2(Vector2((size.x - width) * 0.5, top), Vector2(width, 36.0))


func _surface_point(progress: float, center: Vector2) -> Vector2:
	var direction := _wrap_direction if _wrap_direction != 0 else 1
	var angle := _start_angle + direction * progress
	var maximum_layer := maxi(0, ceili(_injury.required_wraps) - 1)
	var layer := mini(floori(progress / TAU), maximum_layer)
	var surface_radius := _base_radius() * (1.0 - _pressure * 0.28) * WRAP_RADIUS_FACTOR
	var layer_offset := layer * _base_radius() * 0.04
	return center + Vector2.RIGHT.rotated(angle) * (surface_radius + layer_offset)


func _base_radius() -> float:
	return maxf(42.0, minf(minf(size.x * 0.24, size.y * 0.22), 190.0))


func _start_marker() -> Vector2:
	return _arm_center() + Vector2(0.0, -_base_radius() * WRAP_RADIUS_FACTOR)


func _cancel_rect() -> Rect2:
	return Rect2(Vector2(size.x - 124.0, 14.0), Vector2(108.0, 44.0))
