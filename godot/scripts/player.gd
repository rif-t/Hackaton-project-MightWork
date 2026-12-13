extends CharacterBody2D

@export var move_speed := 180.0

@onready var move_controller: VirtualJoystick = $CanvasLayer/MoveController
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D
@onready var inventory: Inventory = get_node("/root/SessionInventory")
@onready var inventory_ui: InventoryUI = $CanvasLayer/InventoryUI
@onready var patient_ui: PatientInteractionUI = $CanvasLayer/PatientInteractionUI
@onready var interaction_area: Area2D = $InteractionArea
@onready var camera: Camera2D = $Camera2D

var can_move := true
var _input_dir := Vector2.ZERO
var current_animation := ""
var _nearby_pickups: Array[ItemPickup] = []
var _nearby_casualties: Array[Casualty] = []
var _interaction_pickup: ItemPickup
var _interaction_casualty: Casualty


func _ready() -> void:
	var scene_tree := get_tree()
	if scene_tree.has_meta("room_spawn_position"):
		global_position = scene_tree.get_meta("room_spawn_position")
		scene_tree.remove_meta("room_spawn_position")
	if get_parent().has_meta("camera_bounds"):
		var camera_bounds: Rect2i = get_parent().get_meta("camera_bounds")
		camera.limit_left = camera_bounds.position.x
		camera.limit_top = camera_bounds.position.y
		camera.limit_right = camera_bounds.end.x
		camera.limit_bottom = camera_bounds.end.y
	add_to_group("player")
	inventory_ui.setup(inventory)
	patient_ui.setup(inventory)
	inventory_ui.interact_requested.connect(_interact_nearby)
	patient_ui.treatment_requested.connect(_attempt_treatment)
	interaction_area.area_entered.connect(_on_interactable_entered)
	interaction_area.area_exited.connect(_on_interactable_exited)

func _physics_process(_delta: float) -> void:
	handle_move()
	if not _nearby_pickups.is_empty() or not _nearby_casualties.is_empty():
		_update_nearby_interactions()

	handle_visual()
	move_and_slide()

func handle_move() -> void:
	if can_move and not inventory_ui.panel.visible and not patient_ui.modal_open:
		_input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	else:
		_input_dir = Vector2.ZERO
	
	velocity = _input_dir * move_speed


func _on_interactable_entered(area: Area2D) -> void:
	var pickup := area as ItemPickup
	if pickup != null and not _nearby_pickups.has(pickup):
		_nearby_pickups.append(pickup)
	var casualty := area as Casualty
	if casualty != null and not _nearby_casualties.has(casualty):
		_nearby_casualties.append(casualty)
	_update_nearby_interactions()


func _on_interactable_exited(area: Area2D) -> void:
	var pickup := area as ItemPickup
	if pickup != null:
		_nearby_pickups.erase(pickup)
	var casualty := area as Casualty
	if casualty != null:
		_nearby_casualties.erase(casualty)
	_update_nearby_interactions()


func _update_nearby_interactions() -> void:
	for index in range(_nearby_pickups.size() - 1, -1, -1):
		if not is_instance_valid(_nearby_pickups[index]):
			_nearby_pickups.remove_at(index)
	for index in range(_nearby_casualties.size() - 1, -1, -1):
		if not is_instance_valid(_nearby_casualties[index]):
			_nearby_casualties.remove_at(index)
	_interaction_pickup = _nearest_pickup()
	_interaction_casualty = _nearest_casualty()
	if _interaction_casualty != null and (_interaction_pickup == null or global_position.distance_squared_to(_interaction_casualty.global_position) <= global_position.distance_squared_to(_interaction_pickup.global_position)):
		inventory_ui.set_interaction_prompt("Оглянути\n" + _interaction_casualty.display_name)
	else:
		var prompt := ""
		if _interaction_pickup != null and _interaction_pickup.item != null:
			prompt = "Підняти\n" + _interaction_pickup.item.display_name
		inventory_ui.set_interaction_prompt(prompt)


func _nearest_pickup() -> ItemPickup:
	var nearest: ItemPickup
	var nearest_distance := INF
	for pickup in _nearby_pickups:
		var distance := global_position.distance_squared_to(pickup.global_position)
		if distance < nearest_distance:
			nearest = pickup
			nearest_distance = distance
	return nearest


func _nearest_casualty() -> Casualty:
	var nearest: Casualty
	var nearest_distance := INF
	for casualty in _nearby_casualties:
		var distance := global_position.distance_squared_to(casualty.global_position)
		if distance < nearest_distance:
			nearest = casualty
			nearest_distance = distance
	return nearest


func _interact_nearby() -> void:
	_update_nearby_interactions()
	if _interaction_casualty != null and (_interaction_pickup == null or global_position.distance_squared_to(_interaction_casualty.global_position) <= global_position.distance_squared_to(_interaction_pickup.global_position)):
		patient_ui.open_examination(_interaction_casualty)
		return
	if _interaction_pickup == null:
		return
	var pickup := _interaction_pickup
	var item: ItemData = pickup.item
	if inventory.add_item(item, pickup.get_pickup_id()):
		inventory_ui.show_message("Підібрано: " + item.display_name)
		_nearby_pickups.erase(pickup)
		pickup.queue_free()
	_update_nearby_interactions()


func _attempt_treatment(patient: Casualty, injury_index: int, item: ItemData) -> void:
	if not is_instance_valid(patient):
		return
	var injury := patient.get_injury(injury_index)
	if injury == null or not patient.is_injury_discovered(injury_index) or patient.is_injury_treated(injury_index):
		patient_ui.show_treatment_result(patient, injury_index, false, "Це ушкодження вже не можна обробити.")
		return
	if not injury.accepts_item(item):
		patient_ui.show_treatment_result(patient, injury_index, false, "Цей предмет не підходить до ушкодження.")
		return
	if not inventory.consume_item(item):
		patient_ui.show_treatment_result(patient, injury_index, false, "Цей предмет більше недоступний.")
		return
	if not patient.complete_treatment(injury_index):
		inventory.add_item(item)
		patient_ui.show_treatment_result(patient, injury_index, false, "Не вдалося завершити обробку. Спробуйте ще раз.")
		return
	patient_ui.show_treatment_result(patient, injury_index, true, "Обробку завершено успішно.")


func handle_visual() -> void:
	var new_animation := "Idle" if _input_dir == Vector2.ZERO else "Walk"

	if current_animation != new_animation:
		current_animation = new_animation
		animation_player.play(new_animation)
	
	if _input_dir.x > 0:
		sprite.flip_h = false
	elif _input_dir.x < 0:
		sprite.flip_h = true
