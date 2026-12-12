extends CharacterBody2D

@export var move_speed := 120.0

@onready var move_controller: VirtualJoystick = $"CanvasLayer/Move Controller"
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var can_move := true
var _input_dir := Vector2.ZERO
var current_animation := ""

func _physics_process(_delta: float) -> void:
	handle_move()

	handle_anim()
	move_and_slide()

func handle_move() -> void:
	if can_move:
		_input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	else:
		_input_dir = Vector2.ZERO
	
	velocity = _input_dir * move_speed

func handle_anim() -> void:
	var new_animation := "Idle" if _input_dir == Vector2.ZERO else "Walk"

	if current_animation != new_animation:
		current_animation = new_animation
		animation_player.play(new_animation)
