extends Node2D

@onready var color_rect_2: ColorRect = $ColorRect2
@onready var start: Button = $Start
@onready var camera: Camera2D = $Camera2D

const MENU = preload("uid://cx5grlhnriksr")

func _ready() -> void:
	start.disabled = true
	color_rect_2.visible = true
	camera.zoom = Vector2(1, 1)
	color_rect_2.color = Color(0.0, 0.0, 0.0, 1.0)
	await get_tree().create_timer(0.25).timeout
	var tween = get_tree().create_tween()
	tween.parallel().tween_property(color_rect_2, "color", Color(0, 0, 0, 0), 1.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	tween.parallel().tween_property(camera, "zoom", Vector2(0.3, 0.3), 1.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	await tween.finished
	color_rect_2.visible = false
	start.disabled = false

func _on_start_pressed() -> void:
	start.disabled = true
	color_rect_2.visible = true
	var tween = get_tree().create_tween()
	tween.parallel().tween_property(color_rect_2, "color", Color(0, 0, 0, 1), 1.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	tween.parallel().tween_property(camera, "zoom", Vector2(2, 2), 1.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	await tween.finished
	get_tree().change_scene_to_packed(MENU)
