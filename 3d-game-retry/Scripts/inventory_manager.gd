extends Node

const INVENTORY_SIZE = 20

# The actual data now lives in GameState (so it survives scene changes).
# These "properties" just point to it, so the rest of this script
# (and the HUD, Quartermaster, etc.) can keep working exactly as before.
var inventory: Array[ItemData]:
	get:
		return GameState.inventory

var equipment: Dictionary:
	get:
		return GameState.equipment

var standard_kit_issued: bool:
	get:
		return GameState.standard_kit_issued
	set(value):
		GameState.standard_kit_issued = value


func add_item(item: ItemData) -> bool:
	for i in range(inventory.size()):
		if inventory[i] == null:
			inventory[i] = item
			GameState.inventory_changed.emit()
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

	GameState.inventory_changed.emit()
	return true
