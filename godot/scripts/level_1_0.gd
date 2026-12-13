extends Node2D

func _ready() -> void:
	RescueClock.connect("start_that", Callable(self, "that_moment"))
	OstPlayer.play()

func that_moment():
	OstPlayer.switch_play(1)
