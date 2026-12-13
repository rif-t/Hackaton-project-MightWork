class_name ItemPickup
extends Area2D

@export var item: ItemData


func _ready() -> void:
	var inventory := get_node("/root/SessionInventory") as Inventory
	if inventory.was_pickup_collected(get_pickup_id()):
		queue_free()
		return
	add_to_group("item_pickup")
	if item != null:
		$Sprite2D.texture = item.icon


func get_pickup_id() -> String:
	return "%s:%s" % [get_tree().current_scene.scene_file_path, get_path()]
