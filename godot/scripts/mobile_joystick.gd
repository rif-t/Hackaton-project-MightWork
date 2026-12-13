class_name MobileJoystick
extends Control

@export_range(40.0, 100.0, 1.0) var radius := 80.0
@export_range(0.0, 0.4, 0.01) var deadzone_ratio := 0.16

var output_vector := Vector2.ZERO
var _touch_index := -1
var _mouse_active := false
var _stick_center := Vector2.ZERO


func _ready() -> void:
	_stick_center = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_set_stick_center(make_canvas_position_local(event.position))
			_update_output(make_canvas_position_local(event.position))
		elif not event.pressed and event.index == _touch_index:
			_release_stick()
		accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_output(make_canvas_position_local(event.position))
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_active = event.pressed
		if _mouse_active:
			_set_stick_center(event.position)
			_update_output(event.position)
		else:
			_release_stick()
		accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_output(event.position)
		accept_event()


func _update_output(pointer_position: Vector2) -> void:
	var offset := (pointer_position - _stick_center).limit_length(radius)
	var distance := offset.length()
	var deadzone := radius * deadzone_ratio
	if distance <= deadzone:
		output_vector = Vector2.ZERO
	else:
		output_vector = offset.normalized() * clampf((distance - deadzone) / (radius - deadzone), 0.0, 1.0)
	queue_redraw()


func _set_stick_center(pointer_position: Vector2) -> void:
	var margin := minf(size.x, size.y) * 0.4
	_stick_center = pointer_position.clamp(Vector2.ONE * margin, size - Vector2.ONE * margin)
	queue_redraw()


func _release_stick() -> void:
	_touch_index = -1
	_mouse_active = false
	output_vector = Vector2.ZERO
	_stick_center = size * 0.5
	queue_redraw()


func _draw() -> void:
	var center := _stick_center
	var travel := minf(size.x, size.y) * 0.38
	draw_circle(center + Vector2(4, 4), travel, Color(0.02, 0.025, 0.02, 0.26))
	draw_circle(center, travel, Color(0.52, 0.53, 0.42, 0.34))
	draw_circle(center, travel - 8.0, Color(0.14, 0.16, 0.13, 0.34))
	draw_circle(center, travel - 16.0, Color(0.20, 0.22, 0.18, 0.36))
	var marker_color := Color(0.72, 0.73, 0.58, 0.5)
	draw_rect(Rect2(center + Vector2(-4, -52), Vector2(8, 8)), marker_color)
	draw_rect(Rect2(center + Vector2(-4, 44), Vector2(8, 8)), marker_color)
	draw_rect(Rect2(center + Vector2(-52, -4), Vector2(8, 8)), marker_color)
	draw_rect(Rect2(center + Vector2(44, -4), Vector2(8, 8)), marker_color)
	var offset := output_vector * travel * 0.76
	var knob := center + Vector2(round(offset.x / 8.0) * 8.0, round(offset.y / 8.0) * 8.0)
	draw_circle(knob + Vector2(4, 4), 24.0, Color(0.02, 0.025, 0.02, 0.3))
	draw_circle(knob, 24.0, Color(0.67, 0.66, 0.53, 0.68))
	draw_circle(knob, 16.0, Color(0.30, 0.32, 0.26, 0.76))
	draw_circle(knob, 8.0, Color(0.42, 0.44, 0.35, 0.82))
