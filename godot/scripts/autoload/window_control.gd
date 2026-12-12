extends Node

var _fullscreen = true

func _ready() -> void:
	apply_fullscreen()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_fullscreen"):
		_fullscreen = !_fullscreen
		apply_fullscreen()
	
	if event.is_action_pressed("ui_exit"):
		get_tree().quit()

func apply_fullscreen():
	if _fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
