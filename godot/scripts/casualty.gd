@tool
class_name Casualty
extends Area2D

signal state_changed

@export var display_name := "Casualty"
@export var body_texture: Texture2D
@export var analysis_texture: Texture2D
@export var injuries: Array[PatientInjury] = []

var _discovered: Array[bool] = []
var _treated: Array[bool] = []


func _ready() -> void:
	add_to_group("casualty")
	$Sprite2D.texture = body_texture
	for _index in range(injuries.size()):
		_discovered.append(false)
		_treated.append(false)


func discover_injury(index: int) -> bool:
	if not _valid_injury_index(index) or _discovered[index]:
		return false
	_discovered[index] = true
	state_changed.emit()
	return true


func get_injury(index: int) -> PatientInjury:
	return injuries[index] if _valid_injury_index(index) else null


func get_analysis_texture() -> Texture2D:
	return analysis_texture if analysis_texture != null else body_texture


func get_discovered_flags() -> Array[bool]:
	return _discovered.duplicate()


func get_treated_flags() -> Array[bool]:
	return _treated.duplicate()


func is_injury_discovered(index: int) -> bool:
	return _valid_injury_index(index) and _discovered[index]


func is_injury_treated(index: int) -> bool:
	return _valid_injury_index(index) and _treated[index]


func complete_treatment(index: int) -> bool:
	if not _valid_injury_index(index) or not _discovered[index] or _treated[index]:
		return false
	_treated[index] = true
	state_changed.emit()
	return true


func _valid_injury_index(index: int) -> bool:
	return index >= 0 and index < injuries.size() and index < _discovered.size()
