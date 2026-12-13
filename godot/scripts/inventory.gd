class_name Inventory
extends Node

signal changed
signal item_used(item: ItemData)

var items: Array[ItemData] = []
var _collected_pickup_ids: Array[String] = []


func add_item(item: ItemData, pickup_id := "") -> bool:
	if item == null or (not pickup_id.is_empty() and _collected_pickup_ids.has(pickup_id)):
		return false
	items.append(item)
	if not pickup_id.is_empty():
		_collected_pickup_ids.append(pickup_id)
	changed.emit()
	return true


func was_pickup_collected(pickup_id: String) -> bool:
	return _collected_pickup_ids.has(pickup_id)


func reset() -> void:
	items.clear()
	_collected_pickup_ids.clear()
	changed.emit()


func consume_item(item: ItemData) -> bool:
	if item == null:
		return false
	var index := items.find(item)
	if index < 0:
		return false
	items.remove_at(index)
	changed.emit()
	return true


func use_item(item: ItemData) -> void:
	if items.has(item):
		item_used.emit(item)

