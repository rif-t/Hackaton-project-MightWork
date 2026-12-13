extends Node2D

@onready var ost_player: AudioStreamPlayer = $"OST Player"

func _ready() -> void:
	RescueClock.connect("start_that", Callable(self, "that_moment"))
	ost_player.play()

func that_moment():
	ost_player.switch_play(1)
