extends Area2D

@export var destination_scene: PackedScene
@export_file("*.tscn") var destination_scene_path := ""
@export var destination_spawn_position := Vector2.ZERO
@export var ends_mission := false

var _transition_started := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _transition_started:
		return
	if destination_scene == null and destination_scene_path.is_empty():
		return
	_transition_started = true
	body.set_physics_process(false)
	RoomTransition.change_scene(destination_scene, destination_scene_path, destination_spawn_position, ends_mission)
