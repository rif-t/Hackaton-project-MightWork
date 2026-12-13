extends Control

@onready var video: VideoStreamPlayer = $Video
@onready var skip_button: Button = $SkipButton

var level: PackedScene
var _leaving := false

func _ready() -> void:
	video.finished.connect(_continue_to_level)
	skip_button.pressed.connect(_continue_to_level)
	video.play()

func _continue_to_level() -> void:
	if _leaving:
		return
	_leaving = true
	RescueClock.start_new_run(level.resource_path)
	get_tree().change_scene_to_packed(level)
