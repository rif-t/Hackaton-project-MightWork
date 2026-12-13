extends Node2D

@onready var at_the_beginning: ColorRect = $"At The Beginning"

func _ready() -> void:
	await get_tree().create_timer(0.25).timeout
	var tween = get_tree().create_tween()
	tween.tween_property(at_the_beginning, "color", Color(0, 0, 0, 0), 1.25).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_EXPO)
	await tween.finished
	at_the_beginning.visible = false
