extends CanvasLayer

const FADE_DURATION := 0.18
const CLEAR_BLACK := Color(0, 0, 0, 0)

var _overlay: ColorRect
var _transitioning := false


func _ready() -> void:
	layer = 100
	_overlay = ColorRect.new()
	_overlay.color = CLEAR_BLACK
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)


func change_scene(destination_scene: PackedScene, destination_scene_path: String, spawn_position: Vector2, ends_mission: bool) -> void:
	if _transitioning:
		return
	if destination_scene == null and destination_scene_path.is_empty():
		return
	_transitioning = true
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var scene_tree := get_tree()
	if ends_mission:
		RescueClock.abandon_mission()
		destination_scene = null
		destination_scene_path = "res://scenes/ending.tscn"
	else:
		scene_tree.set_meta("room_spawn_position", spawn_position)
	var fade_out := scene_tree.create_tween()
	fade_out.tween_property(_overlay, "color", Color.BLACK, FADE_DURATION)
	await fade_out.finished
	if destination_scene_path.is_empty():
		scene_tree.change_scene_to_packed(destination_scene)
	else:
		scene_tree.change_scene_to_file(destination_scene_path)
	await scene_tree.process_frame
	var fade_in := scene_tree.create_tween()
	fade_in.tween_property(_overlay, "color", CLEAR_BLACK, FADE_DURATION)
	await fade_in.finished
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false
