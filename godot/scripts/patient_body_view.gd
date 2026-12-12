class_name PatientBodyView
extends Control

signal scan_completed(injury_index: int)
signal injury_selected(index: int)
signal injury_targeted(index: int)
signal invalid_target_selected

const MIN_ZOOM := 1.0
const MAX_ZOOM := 2.8
const SCAN_DURATION := 0.75
const SCAN_FOCUS_ZOOM := 1.08

@export_range(8.0, 40.0, 1.0) var drag_threshold := 16.0
@export_range(0.1, 1.0, 0.05) var drag_sensitivity := 0.6

var body_texture: Texture2D
var injuries: Array[PatientInjury] = []
var discovered: Array[bool] = []
var treated: Array[bool] = []
var _selected_injury_index := -1
var _image_rect := Rect2()
var _zoom := MIN_ZOOM
var _pan := Vector2.ZERO
var _treatment_mode := false
var _pointer_down := false
var _pointer_dragging := false
var _pointer_touch_id := -1
var _pointer_start := Vector2.ZERO
var _touches: Dictionary = {}
var _pinching := false
var _last_pinch_distance := 0.0
var _last_pinch_center := Vector2.ZERO
var _scanning := false
var _holding_analysis := false
var _analysis_zoom := 1.0
var _scan_elapsed := 0.0
var _scan_center := Vector2.ZERO
var _scan_index := -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_pan = _clamp_pan(_pan, _zoom)
		queue_redraw()


func configure(texture: Texture2D, patient_injuries: Array[PatientInjury], found: Array[bool], completed: Array[bool]) -> void:
	body_texture = texture
	injuries = patient_injuries
	discovered = found
	treated = completed
	queue_redraw()


func reset_view() -> void:
	_zoom = MIN_ZOOM
	_pan = Vector2.ZERO
	_treatment_mode = false
	_selected_injury_index = -1
	_pointer_down = false
	_pointer_dragging = false
	_pointer_touch_id = -1
	_touches.clear()
	_pinching = false
	_scanning = false
	_holding_analysis = false
	_analysis_zoom = 1.0
	queue_redraw()


func set_treatment_mode(active: bool) -> void:
	_treatment_mode = active
	queue_redraw()


func set_selected_injury(index: int) -> void:
	_selected_injury_index = index
	queue_redraw()


func _process(delta: float) -> void:
	if not _scanning:
		if not _holding_analysis and _analysis_zoom > 1.0:
			_analysis_zoom = move_toward(_analysis_zoom, 1.0, delta * 0.45)
			queue_redraw()
		return
	_scan_elapsed = minf(_scan_elapsed + delta, SCAN_DURATION)
	var progress := _scan_elapsed / SCAN_DURATION
	var eased_progress := progress * progress * (3.0 - 2.0 * progress)
	_analysis_zoom = lerpf(1.0, SCAN_FOCUS_ZOOM, eased_progress)
	queue_redraw()
	if _scan_elapsed >= SCAN_DURATION:
		_scanning = false
		scan_completed.emit(_scan_index)
		queue_redraw()


func _draw() -> void:
	if body_texture == null:
		return
	_image_rect = _current_image_rect()
	if _image_rect.size.x <= 0.0 or _image_rect.size.y <= 0.0:
		return
	draw_texture_rect(body_texture, _image_rect, false)
	var radius_scale := minf(_image_rect.size.x, _image_rect.size.y)
	for index in range(mini(injuries.size(), discovered.size())):
		if not discovered[index] or injuries[index] == null:
			continue
		var selected := index == _selected_injury_index
		var marker_color := Color("a56857") if _treatment_mode else Color("a89c72")
		if not selected:
			marker_color = Color("7b7156") if _treatment_mode else Color("827d68")
		if index < treated.size() and treated[index]:
			marker_color = Color("77786d")
		var center := _hotspot_center(index)
		var radius := _hotspot_radius(index, radius_scale)
		draw_arc(center, radius, 0.0, TAU, 32, marker_color, 3.5 if selected else 2.0)
		draw_string(ThemeDB.fallback_font, center + Vector2(6.0, -6.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color("d4d0c3"))
	if _holding_analysis:
		var progress := clampf(_scan_elapsed / SCAN_DURATION, 0.0, 1.0)
		var radius := 12.0 + progress * 34.0
		var color := Color("98865a", 1.0 - progress * 0.35)
		draw_arc(_scan_center, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 40, color, 4.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down = true
				_pointer_dragging = false
				_pointer_touch_id = -1
				_pointer_start = event.position
				_start_hold_analysis(event.position)
			else:
				if _pointer_down and _holding_analysis:
					_finish_hold_analysis()
				elif _pointer_down and not _pointer_dragging:
					_activate(event.position)
				_pointer_down = false
				_pointer_dragging = false
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(event.position, 1.15)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(event.position, 1.0 / 1.15)
			accept_event()
	elif event is InputEventMouseMotion and _pointer_down and _pointer_touch_id < 0:
		_move_pointer(event.position, event.relative)
		accept_event()
	elif event is InputEventScreenTouch:
		var position := make_canvas_position_local(event.position)
		if event.pressed:
			_begin_touch(event.index, position)
		else:
			_end_touch(event.index, position)
		accept_event()
	elif event is InputEventScreenDrag:
		_move_touch(event.index, make_canvas_position_local(event.position))
		accept_event()


func _begin_touch(index: int, position: Vector2) -> void:
	_touches[index] = position
	if _touches.size() == 1:
		_pointer_down = true
		_pointer_dragging = false
		_pointer_touch_id = index
		_pointer_start = position
		_start_hold_analysis(position)
	elif _touches.size() >= 2:
		_cancel_hold_analysis()
		_pointer_down = false
		_pointer_dragging = false
		_pointer_touch_id = -1
		_pinching = true
		_sync_pinch_origin()


func _move_touch(index: int, position: Vector2) -> void:
	if not _touches.has(index):
		return
	var previous: Vector2 = _touches[index]
	_touches[index] = position
	if _pinching and _touches.size() >= 2:
		var points: Array = _touches.values()
		var center: Vector2 = (points[0] + points[1]) * 0.5
		var distance: float = points[0].distance_to(points[1])
		if _last_pinch_distance > 0.0 and distance > 0.0:
			_zoom_at(_last_pinch_center, distance / _last_pinch_distance)
			_pan = _clamp_pan(_pan + center - _last_pinch_center, _zoom)
		_last_pinch_center = center
		_last_pinch_distance = distance
		queue_redraw()
	elif _pointer_down and index == _pointer_touch_id:
		_move_pointer(position, position - previous)


func _end_touch(index: int, position: Vector2) -> void:
	if _pinching:
		_touches.erase(index)
		if _touches.size() < 2:
			_pinching = false
			_pointer_down = false
			_pointer_touch_id = -1
	elif _pointer_down and index == _pointer_touch_id:
		if _holding_analysis:
			_finish_hold_analysis()
		elif not _pointer_dragging:
			_activate(position)
		_pointer_down = false
		_pointer_dragging = false
		_pointer_touch_id = -1
		_touches.erase(index)
	else:
		_touches.erase(index)


func _sync_pinch_origin() -> void:
	if _touches.size() < 2:
		return
	var points: Array = _touches.values()
	_last_pinch_center = (points[0] + points[1]) * 0.5
	_last_pinch_distance = points[0].distance_to(points[1])


func _move_pointer(position: Vector2, relative: Vector2) -> void:
	if not _pointer_down:
		return
	if position.distance_to(_pointer_start) > drag_threshold:
		_pointer_dragging = true
		_cancel_hold_analysis()
	if _pointer_dragging:
		_pan = _clamp_pan(_pan + relative * drag_sensitivity, _zoom)
		queue_redraw()


func _activate(position: Vector2) -> void:
	_image_rect = _current_image_rect()
	var index := _find_injury_at(position)
	if _treatment_mode:
		if index >= 0 and index < discovered.size() and discovered[index]:
			injury_targeted.emit(index)
		else:
			invalid_target_selected.emit()
		return
	if index >= 0 and index < discovered.size() and discovered[index]:
		injury_selected.emit(index)


func _start_hold_analysis(position: Vector2) -> void:
	if _treatment_mode:
		return
	_image_rect = _current_image_rect()
	var index := _find_injury_at(position)
	if index >= 0 and index < discovered.size() and discovered[index]:
		return
	_scan_center = position
	_scan_index = index
	_scan_elapsed = 0.0
	_analysis_zoom = 1.0
	_holding_analysis = true
	_scanning = true
	queue_redraw()


func _finish_hold_analysis() -> void:
	_holding_analysis = false
	_scanning = false
	queue_redraw()


func _cancel_hold_analysis() -> void:
	if _holding_analysis:
		_finish_hold_analysis()


func _find_injury_at(position: Vector2) -> int:
	if body_texture == null or not _image_rect.has_point(position):
		return -1
	var radius_scale := minf(_image_rect.size.x, _image_rect.size.y)
	var selected_index := -1
	var closest_distance := INF
	for index in range(injuries.size()):
		if injuries[index] == null:
			continue
		var center := _hotspot_center(index)
		var distance := position.distance_to(center)
		var radius := _hotspot_radius(index, radius_scale)
		if distance <= radius and distance < closest_distance:
			selected_index = index
			closest_distance = distance
	return selected_index


func _hotspot_center(index: int) -> Vector2:
	return _image_rect.position + injuries[index].hotspot * _image_rect.size


func _hotspot_radius(index: int, radius_scale: float) -> float:
	return maxf(22.0, injuries[index].hotspot_radius * radius_scale)


func _zoom_at(position: Vector2, factor: float) -> void:
	var fitted_size := _fitted_size()
	if fitted_size.x <= 0.0 or fitted_size.y <= 0.0:
		return
	var old_rect := _current_image_rect()
	var point_in_image := Vector2(
		(position.x - old_rect.position.x) / old_rect.size.x,
		(position.y - old_rect.position.y) / old_rect.size.y
	)
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	var new_size := fitted_size * _zoom
	_pan = position - (size - new_size) * 0.5 - point_in_image * new_size
	_pan = _clamp_pan(_pan, _zoom)
	queue_redraw()


func _current_image_rect() -> Rect2:
	var drawn_size := _fitted_size() * _zoom
	var image_position := (size - drawn_size) * 0.5 + _pan
	var focus := _scan_center
	image_position = focus + (image_position - focus) * _analysis_zoom
	drawn_size *= _analysis_zoom
	return Rect2(image_position, drawn_size)


func _fitted_size() -> Vector2:
	if body_texture == null or size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var texture_size := Vector2(body_texture.get_size())
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Vector2.ZERO
	var scale_factor := minf(size.x / texture_size.x, size.y / texture_size.y)
	return texture_size * scale_factor


func _clamp_pan(value: Vector2, zoom_value: float) -> Vector2:
	var drawn_size := _fitted_size() * zoom_value
	var limit := Vector2(maxf(0.0, (drawn_size.x - size.x) * 0.5), maxf(0.0, (drawn_size.y - size.y) * 0.5))
	return Vector2(clampf(value.x, -limit.x, limit.x), clampf(value.y, -limit.y, limit.y))
