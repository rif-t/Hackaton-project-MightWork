@tool
extends Node2D

@export var patient_path: NodePath = ^"../.."

var _refresh_elapsed := 0.0


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	queue_redraw()


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.1:
		_refresh_elapsed = 0.0
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var patient := get_node_or_null(patient_path)
	if patient == null:
		return
	var texture := patient.get("body_texture") as Texture2D
	var injuries: Array = patient.get("injuries")
	if texture == null or injuries == null:
		return
	var texture_size := Vector2(texture.get_size())
	var radius_scale := minf(texture_size.x, texture_size.y)
	for index in range(injuries.size()):
		var injury := injuries[index] as PatientInjury
		if injury == null:
			continue
		var center := (injury.hotspot - Vector2(0.5, 0.5)) * texture_size
		var radius := maxf(11.0, injury.hotspot_radius * radius_scale)
		draw_circle(center, radius, Color("827d68", 0.12))
		draw_arc(center, radius, 0.0, TAU, 40, Color("827d68"), 2.0)
		draw_circle(center, 3.0, Color("d4d0c3"))
		draw_string(ThemeDB.fallback_font, center + Vector2(6.0, -6.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color("d4d0c3"))
