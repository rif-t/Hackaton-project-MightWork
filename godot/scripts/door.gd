extends Area2D

@export var destination_scene: PackedScene


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and destination_scene:
		get_tree().call_deferred("change_scene_to_packed", destination_scene)
