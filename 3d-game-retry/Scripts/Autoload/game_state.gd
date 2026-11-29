extends Node
## GameState is an "autoload" (also called a singleton).
## Godot creates this node ONCE when the game starts and never deletes it,
## even when you change scenes. That makes it the place to store anything
## that should survive a trip from the ship down to Earth and back.

# Sent out whenever the inventory or equipment changes,
# so the HUD and the player's weapon model can update.
signal inventory_changed

const INVENTORY_SIZE = 20

# Where levels (the ship, Earth maps...) get loaded inside game_interface.tscn.
const LEVEL_VIEWPORT_PATH = "HBoxContainer/SubViewportContainer/SubViewport"

# --- Player gear ---
var inventory: Array[ItemData] = []
var equipment: Dictionary = {}
var standard_kit_issued := false

# --- Player health ---
var max_health: float = 100.0
var current_health: float = 100.0


func _ready() -> void:
	# Create 20 empty inventory slots.
	inventory.resize(INVENTORY_SIZE)

	# Create an empty slot for every equipment type (except NONE).
	for slot in ItemData.EquipmentSlot.values():
		if slot != ItemData.EquipmentSlot.NONE:
			equipment[slot] = null

	print("GameState loaded!")



	# --- DEBUG: hunting down the F9 freeze. We'll delete this afterwards. ---
# Any node in this list gets removed from the level just before it loads.
# --- DEBUG: hunting down the F9 freeze. We'll delete this afterwards. ---
# Any node in this list gets removed from the level just before it loads.
var debug_remove: Array[String] = [
	"Player",
	"NPC_Engineer",
	"npc_commander",
	"npc_quartermaster",
	"Robot_dummy",
	"CommanderRoomTrigger",
	"TacticalGrid",
	"NavigationObstacle3D",
]

# DEBUG: switch off all navigation in the level before it loads.
var debug_disable_navigation := true
# DEBUG: load a completely EMPTY level instead of the ship.
var debug_load_empty := true


# Swaps the 3D world (e.g. the Spaceship for an Earth map).
# The HUD, radar and combat UI stay where they are. Only the level changes.
func change_level(scene_path: String) -> void:
	var viewport = get_tree().current_scene.get_node(LEVEL_VIEWPORT_PATH)

	# 1. Take the old level out of the game and delete it.
	for old_level in viewport.get_children():
		viewport.remove_child(old_level)
		old_level.queue_free()

	# 2. Wait a few physics frames so Godot can fully finish cleaning up
	#    the old level (its physics, navigation, etc.) before the new one
	#    arrives. Later, this is where a loading screen could go.
	for i in range(3):
		await get_tree().physics_frame

	# 3. Load the new level.
	var new_level = load(scene_path).instantiate()
		# DEBUG: throw the ship away and use an empty node instead.
	if debug_load_empty:
		new_level.free()
		new_level = Node3D.new()
		print("DEBUG: loading an EMPTY level")

	# DEBUG: strip out the nodes listed in debug_remove.
	for node_name in debug_remove:
		var node = new_level.find_child(node_name, true, false)
		if node:
			node.get_parent().remove_child(node)
			node.free()
			print("DEBUG removed: ", node_name)

		# DEBUG: switch off navigation.
	if debug_disable_navigation:
		for region in new_level.find_children("*", "NavigationRegion3D", true, false):
			region.enabled = false
			region.navigation_mesh = null
			print("DEBUG disabled navigation on: ", region.name)

	# 4. Put the new level in the viewport.
	viewport.add_child(new_level)

	print("Loaded level: ", scene_path)


# TEMPORARY TEST: press F9 to reload the Spaceship level.
# If everything works, your gear and health will still be there afterwards.
# We'll delete this once the dropship exists.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			print("Reloading the ship... your gear should still be there!")
			change_level.call_deferred("res://Scenes/Enviroments/spaceship.tscn")

		# DEBUG: F10 only REMOVES the current level and loads nothing.
		if event.keycode == KEY_F10:
			var viewport = get_tree().current_scene.get_node(LEVEL_VIEWPORT_PATH)
			for old_level in viewport.get_children():
				viewport.remove_child(old_level)
				old_level.queue_free()
			print("DEBUG: level removed, nothing loaded")
