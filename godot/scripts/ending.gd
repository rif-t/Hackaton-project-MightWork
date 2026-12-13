extends Control

@onready var video: VideoStreamPlayer = $Video


func _ready() -> void:
	OstPlayer.switch_off()
	video.finished.connect(_return_to_menu)
	if not FileAccess.file_exists(RescueClock.ending_video_path):
		_return_to_menu()
		return
	video.stream = load(RescueClock.ending_video_path)
	video.play()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
