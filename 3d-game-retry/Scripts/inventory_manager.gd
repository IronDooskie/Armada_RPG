extends Node

signal inventory_changed

const INVENTORY_SIZE = 20

var standard_kit_issued := false
var inventory: Array[ItemData] = []
var equipment: Dictionary = {}


func _ready() -> void:
	# Create 20 empty inventory slots
	inventory.resize(INVENTORY_SIZE)

	# Create empty equipment slots
	for slot in ItemData.EquipmentSlot.values():
		if slot != ItemData.EquipmentSlot.NONE:
			equipment[slot] = null


func add_item(item: ItemData) -> bool:
	for i in range(inventory.size()):
		if inventory[i] == null:
			inventory[i] = item
			inventory_changed.emit()
			return true

	return false

func issue_standard_kit(pistol: ItemData, armor: ItemData) -> bool:
	if standard_kit_issued:
		return false

	var empty_slots = inventory.count(null)

	if empty_slots < 2:
		return false

	add_item(pistol)
	add_item(armor)

	standard_kit_issued = true
	return true

func equip_item(inventory_index: int) -> bool:
	if inventory_index < 0 or inventory_index >= inventory.size():
		return false

	var item = inventory[inventory_index]

	if item == null:
		return false

	if item.equipment_slot == ItemData.EquipmentSlot.NONE:
		return false

	if equipment[item.equipment_slot] != null:
		return false

	equipment[item.equipment_slot] = item
	inventory[inventory_index] = null

	inventory_changed.emit()
	return true
