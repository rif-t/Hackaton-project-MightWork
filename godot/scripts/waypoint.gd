extends Node2D

@onready var desc: PanelContainer = $Desc
@onready var label: Label = $Desc/Content/Label
@onready var mission_label: Label = $Desc/Content/MissionLabel
@onready var button: Button = $Button
@onready var starter: Button = $Desc/Content/Starter

@export_category("Scripts(Level)")
@export var level : PackedScene
@export_category("Description")
@export var mission : String = ""
@export var description : String = ""

func _ready() -> void:
	desc.scale = Vector2.ZERO
	desc.position = Vector2(-150, -140)
	desc.visible = false
	mission_label.text = mission
	label.text = description
	label.visible_characters = 0
	mission_label.visible_characters = 0
	starter.disabled = true

func _on_button_pressed() -> void:
	button.disabled = true
	var tween1 = get_tree().create_tween()
	tween1.parallel().tween_property(desc, "scale", Vector2(1, 1), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween1.parallel().tween_property(desc, "position", Vector2(-150, -240), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	desc.visible = true
	await tween1.finished
	starter.disabled = false
	var tween2 = get_tree().create_tween()
	tween2.parallel().tween_property(mission_label, "visible_characters", len(mission_label.text), 1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween2.parallel().tween_property(label, "visible_characters", len(label.text), 2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _on_starter_pressed() -> void:
	RescueClock.start_new_run()
	SessionInventory.reset()
	get_tree().change_scene_to_packed(level)
