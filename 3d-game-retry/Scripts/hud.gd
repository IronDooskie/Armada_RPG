extends Control
# These look up the CURRENT player every time they're used,
# so they keep working after the level changes.
var player:
	get:
		return get_tree().get_first_node_in_group("player")
var inventory_manager:
	get:
		return player.get_node("InventoryManager")
@onready var inventory_grid = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/InventoryGrid
@onready var gear_panel = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/GearPanel

@onready var inventory_slots = inventory_grid.get_children().filter(
	func(child): return child.name.begins_with("InventorySlot"))
	
@onready var inventory_tab = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/TabButtons/InventoryTab
@onready var gear_tab = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/TabButtons/GearTab
@onready var item_context_menu: PopupMenu = $ItemContextMenu

@onready var main_hand_icon: TextureRect = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/GearPanel/GearGrid/MainHandSlot/ItemIcon
@onready var body_armor_icon: TextureRect = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/GearPanel/GearGrid/BodySlot/ItemIcon
@onready var main_hand_label: Control = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/GearPanel/GearGrid/MainHandSlot/SlotLabel
@onready var body_armor_label: Control = $Sidebar/SidebarContents/InventoryPanel/InventoryContents/CenterContainer/GearPanel/GearGrid/BodySlot/SlotLabel


var selected_inventory_index: int = -1

func _ready():
	print("Connected to player: ", player.name)
	item_context_menu.add_item("Equip", 0)
	inventory_tab.pressed.connect(show_inventory)
	gear_tab.pressed.connect(show_gear)
	GameState.inventory_changed.connect(refresh_inventory)
	GameState.inventory_changed.connect(refresh_equipment)

	refresh_inventory()
	refresh_equipment()
	for i in range(inventory_slots.size()):
		inventory_slots[i].gui_input.connect(_on_inventory_slot_gui_input.bind(i))
	item_context_menu.id_pressed.connect(_on_item_context_menu_id_pressed)


func show_inventory():
	for slot in inventory_slots:
		slot.visible = true
	gear_panel.visible = false


func show_gear():
	for slot in inventory_slots:
		slot.visible = false
	gear_panel.visible = true

func refresh_inventory():
	for i in range(inventory_slots.size()):
		var slot = inventory_slots[i]
		var icon = slot.get_node_or_null("ItemIcon") as TextureRect

		if icon == null:
			icon = TextureRect.new()
			icon.name = "ItemIcon"
			icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			slot.add_child(icon)

		var item = inventory_manager.inventory[i]

		if item != null:
			icon.texture = item.item_icon
			icon.visible = item.item_icon != null
		else:
			icon.texture = null
			icon.visible = false


func _on_inventory_slot_gui_input(event: InputEvent, slot_index: int):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if inventory_manager.inventory[slot_index] != null:
				selected_inventory_index = slot_index
				item_context_menu.position = get_global_mouse_position()
				item_context_menu.popup()

func _on_item_context_menu_id_pressed(id: int):
	if id == 0:
		var success = inventory_manager.equip_item(selected_inventory_index)

		if success:
			print("Item equipped successfully!")
		else:
			print("Could not equip item.")

func refresh_equipment():
	var main_hand_item = inventory_manager.equipment[ItemData.EquipmentSlot.MAIN_HAND]
	var body_armor_item = inventory_manager.equipment[ItemData.EquipmentSlot.BODY]

	if main_hand_item != null:
		main_hand_icon.texture = main_hand_item.item_icon
		main_hand_icon.visible = true
		main_hand_label.visible = false
	else:
		main_hand_icon.texture = null
		main_hand_icon.visible = false
		main_hand_label.visible = true

	if body_armor_item != null:
		body_armor_icon.texture = body_armor_item.item_icon
		body_armor_icon.visible = true
		body_armor_label.visible = false
	else:
		body_armor_icon.texture = null
		body_armor_icon.visible = false
		body_armor_label.visible = true
