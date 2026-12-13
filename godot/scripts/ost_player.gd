extends AudioStreamPlayer

const HANDLE_THE_POINT = preload("uid://b6j4njxp4e1rv")
const LIFE_TRANSFER = preload("uid://dflc35t4j2my8")

func _ready() -> void:
	stream = HANDLE_THE_POINT

func switch_play(index: int):
	var tween = get_tree().create_tween()
	tween.tween_property(self, "volume_linear", 0, 0.2)
	await tween.finished
	match index:
		0:
			stream = HANDLE_THE_POINT
		1:
			stream = LIFE_TRANSFER
	play()
	var tween1 = get_tree().create_tween()
	tween1.tween_property(self, "volume_linear", 1, 0.2)

func switch_off():
	var tween = get_tree().create_tween()
	tween.tween_property(self, "volume_linear", 0, 0.2)
	await tween.finished
	stop()
