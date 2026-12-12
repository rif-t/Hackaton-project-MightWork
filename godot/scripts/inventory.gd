class_name Inventory
extends Node

signal changed
signal item_used(item: ItemData)

var items: Array[ItemData] = []


func add_item(item: ItemData) -> bool:
	if item == null:
		return false
	items.append(item)
	changed.emit()
	return true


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

