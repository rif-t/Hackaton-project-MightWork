class_name ItemPickup
extends Area2D

@export var item: ItemData
@export var pickup_texture: Texture2D
@export var collected_texture: Texture2D
@export var collected_sprite_scale := Vector2.ONE


func _ready() -> void:
	var inventory := get_node("/root/SessionInventory") as Inventory
	if inventory.was_pickup_collected(get_pickup_id()):
		if collected_texture != null:
			_show_collected_sprite()
			monitoring = false
			monitorable = false
			$CollisionShape2D.set_deferred("disabled", true)
		else:
			queue_free()
		return
	add_to_group("item_pickup")
	if item != null:
		$Sprite2D.texture = pickup_texture if pickup_texture != null else item.icon


func collect() -> void:
	if collected_texture != null:
		_show_collected_sprite()
		monitoring = false
		monitorable = false
		$CollisionShape2D.set_deferred("disabled", true)
	else:
		queue_free()


func _show_collected_sprite() -> void:
	$Sprite2D.texture = collected_texture
	$Sprite2D.scale = collected_sprite_scale


func get_pickup_id() -> String:
	return "%s:%s" % [get_tree().current_scene.scene_file_path, get_path()]
