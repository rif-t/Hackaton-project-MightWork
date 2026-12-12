extends CharacterBody2D

@export var move_speed := 120.0

@onready var move_controller: VirtualJoystick = $"CanvasLayer/Move Controller"
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D
@onready var inventory: Inventory = get_node("/root/SessionInventory")
@onready var inventory_ui: InventoryUI = $CanvasLayer/InventoryUI
@onready var interaction_area: Area2D = $InteractionArea

var can_move := true
var _input_dir := Vector2.ZERO
var current_animation := ""
var _nearby_pickups: Array[ItemPickup] = []


func _ready() -> void:
	add_to_group("player")
	inventory_ui.setup(inventory)
	inventory_ui.interact_requested.connect(_pick_up_nearby_item)
	interaction_area.area_entered.connect(_on_pickup_entered)
	interaction_area.area_exited.connect(_on_pickup_exited)

func _physics_process(_delta: float) -> void:
	handle_move()
	if not _nearby_pickups.is_empty():
		_update_nearby_item()

	handle_visual()
	move_and_slide()

func handle_move() -> void:
	if can_move and not inventory_ui.panel.visible:
		_input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	else:
		_input_dir = Vector2.ZERO
	
	velocity = _input_dir * move_speed


func _on_pickup_entered(area: Area2D) -> void:
	var pickup := area as ItemPickup
	if pickup != null and not _nearby_pickups.has(pickup):
		_nearby_pickups.append(pickup)
		_update_nearby_item()


func _on_pickup_exited(area: Area2D) -> void:
	var pickup := area as ItemPickup
	if pickup != null:
		_nearby_pickups.erase(pickup)
	_update_nearby_item()


func _update_nearby_item() -> void:
	for index in range(_nearby_pickups.size() - 1, -1, -1):
		if not is_instance_valid(_nearby_pickups[index]):
			_nearby_pickups.remove_at(index)
	_nearby_pickups.sort_custom(func(a, b):
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	var item: ItemData = _nearby_pickups[0].item if not _nearby_pickups.is_empty() else null
	inventory_ui.set_nearby_item(item)


func _pick_up_nearby_item() -> void:
	_update_nearby_item()
	if _nearby_pickups.is_empty():
		return
	var pickup: ItemPickup = _nearby_pickups.pop_front()
	var item: ItemData = pickup.item
	if inventory.add_item(item):
		inventory_ui.show_message("Picked up " + item.display_name)
		pickup.queue_free()
	_update_nearby_item()
func handle_visual() -> void:
	var new_animation := "Idle" if _input_dir == Vector2.ZERO else "Walk"

	if current_animation != new_animation:
		current_animation = new_animation
		animation_player.play(new_animation)
	
	if _input_dir.x > 0:
		sprite.flip_h = false
	elif _input_dir.x < 0:
		sprite.flip_h = true
