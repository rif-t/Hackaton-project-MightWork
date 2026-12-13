extends Camera2D

var dragging := false
var last_touch_pos := Vector2.ZERO

@export var sensivity : float = 2
@export_range(0, 1) var sensivity_pers : float = 0.5
@export var zoom_pers : Vector2 = Vector2(1, 1)

func _ready() -> void:
	zoom = Vector2(3, 3)
	await get_tree().create_timer(1).timeout
	var tween = get_tree().create_tween()
	tween.tween_property(self, "zoom", zoom_pers, 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			dragging = true
			last_touch_pos = event.position
		else:
			dragging = false

	if event is InputEventScreenDrag and dragging:
		var delta = event.position - last_touch_pos
		
		var _sensivity = sensivity * sensivity_pers
		
		global_position -= (delta / zoom)*_sensivity
		
		var half_screen = get_viewport_rect().size / zoom / 2.0
		
		global_position.x = clampf(global_position.x, limit_left + half_screen.x, limit_right - half_screen.x)
		
		global_position.y = clampf(global_position.y, limit_top + half_screen.y, limit_bottom - half_screen.y)
		
		last_touch_pos = event.position
