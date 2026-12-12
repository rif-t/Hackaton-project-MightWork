extends Node2D

@onready var desc: Panel = $Desc
@onready var button: Button = $Button
@onready var starter: Button = $Desc/Starter

@export var level : PackedScene

func _ready() -> void:
	desc.scale = Vector2.ZERO
	desc.position = Vector2(-111, -71)
	desc.visible = false
	starter.disabled = true

func _on_button_pressed() -> void:
	var tween = get_tree().create_tween()
	tween.parallel().tween_property(desc, "scale", Vector2(1, 1), 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(desc, "position", Vector2(-111, -190), 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	desc.visible = true
	await tween.finished
	starter.disabled = false



func _on_starter_pressed() -> void:
	get_tree().change_scene_to_packed(level)
