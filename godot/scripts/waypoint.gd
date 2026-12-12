extends Node2D

@onready var desc: Panel = $Desc
@onready var label: Label = $Desc/Label
@onready var button: Button = $Button
@onready var starter: Button = $Desc/Starter

@export_category("Scripts(Level)")
@export var level : PackedScene
@export_category("Description")
@export var description : String = ""

func _ready() -> void:
	desc.scale = Vector2.ZERO
	desc.position = Vector2(-111, -71)
	desc.visible = false
	label.text = description
	label.visible_characters = 0
	starter.disabled = true

func _on_button_pressed() -> void:
	var tween1 = get_tree().create_tween()
	tween1.parallel().tween_property(desc, "scale", Vector2(1, 1), 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween1.parallel().tween_property(desc, "position", Vector2(-111, -190), 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	desc.visible = true
	await tween1.finished
	starter.disabled = false
	var tween2 = get_tree().create_tween()
	tween2.parallel().tween_property(label, "visible_characters", len(description), 2).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _on_starter_pressed() -> void:
	get_tree().change_scene_to_packed(level)
