@tool
class_name PatientInjury
extends Resource

@export var injury_type: StringName = &"wound"
@export var body_zone: StringName = &"torso"
@export var body_zone_label := "Тулуб"
@export var title := "Injury"
@export_multiline var description := ""
@export var hotspot := Vector2(0.52, 0.52)
@export_range(0.04, 0.4, 0.01) var hotspot_radius := 0.18
@export var required_item_tags: PackedStringArray = []
@export var required_item_name := "First aid item"
@export_range(0.0, 1.0, 0.01) var required_pressure := 0.88
@export_range(1.0, 4.0, 0.25) var required_wraps := 2.0


func accepts_item(item: ItemData) -> bool:
	if item == null:
		return false
	for tag in required_item_tags:
		if item.tags.has(tag):
			return true
	return false
