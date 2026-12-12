class_name ItemPickup
extends Area2D

@export var item: ItemData


func _ready() -> void:
	add_to_group("item_pickup")
	if item != null:
		$Sprite2D.texture = item.icon
		$NameLabel.text = item.display_name
