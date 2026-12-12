@tool
class_name ItemData
extends Resource

@export var id: StringName
@export var display_name := "Item"
@export var icon: Texture2D
@export var tags: PackedStringArray = []
@export_range(1.0, 100.0, 0.5) var bandage_length := 18.0
@export var pressure_curve: Curve
@export var pressure_color := Color("c99b65")


func _init() -> void:
	if pressure_curve == null:
		pressure_curve = Curve.new()
		pressure_curve.clear_points()
		pressure_curve.add_point(Vector2(0.0, 0.0))
		pressure_curve.add_point(Vector2(1.0, 1.0))


func pressure_at(stretch: float) -> float:
	var normalized_stretch := clampf(stretch, 0.0, 1.0)
	if pressure_curve == null:
		return normalized_stretch
	return clampf(pressure_curve.sample_baked(normalized_stretch), 0.0, 1.0)
