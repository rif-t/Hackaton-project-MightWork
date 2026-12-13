extends ColorRect

@onready var summary_label: Label = $VictoryCard/VictoryContent/Summary


func _ready() -> void:
	var seconds_left := ceili(RescueClock.saved_time_remaining)
	var saved_time := "%02d:%02d" % [seconds_left / 60, seconds_left % 60]
	summary_label.text = "Постраждалий: %s\nОброблено ушкоджень: %d / %d\nЧасу до критичного стану залишалося: %s" % [
		RescueClock.patient_name,
		RescueClock.treated_injury_count,
		RescueClock.injury_total,
		saved_time
	]
	await get_tree().create_timer(5).timeout
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
