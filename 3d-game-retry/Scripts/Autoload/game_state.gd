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

var debug_frame_counter := 0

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
var debug_remove: Array[String] = []

var debug_disable_navigation := false
var debug_load_empty := false

# Swaps the 3D world (e.g. the Spaceship for an Earth map).
# The HUD, radar and combat UI stay where they are. Only the level changes.
func change_level(scene_path: String) -> void:
	print("F9 TEST 1: Starting reload")

	var viewport = get_tree().current_scene.get_node(LEVEL_VIEWPORT_PATH)
	print("F9 TEST 2: Found viewport")

	# 1. Take the old level out of the game and delete it.
	for old_level in viewport.get_children():
		print("F9 TEST 3: Removing old level: ", old_level.name)
		viewport.remove_child(old_level)
		old_level.queue_free()

	print("F9 TEST 4: Old level removed")

	# 2. Wait a few physics frames.
	for i in range(3):
		await get_tree().physics_frame
		print("F9 TEST 5: Physics frame ", i + 1)

	# 3. Load the new level.
	print("F9 TEST 6: Loading scene")
	var new_level = load(scene_path).instantiate()
	print("F9 TEST 7: Scene instantiated")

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
	var new_player = new_level.find_child("Player", true, false)

	if new_player:
		print("RELOAD TEST: Player found in new scene")
	else:
		print("RELOAD TEST: NO PLAYER FOUND IN NEW SCENE")

	new_level.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(new_level)
	print("TEST: New level added")
	await get_tree().process_frame
	print("TEST: First process frame completed")
	await get_tree().physics_frame
	print("TEST: First physics frame completed")
	print("VIEWPORT INPUT DISABLED: ", viewport.is_input_disabled())
	print("VIEWPORT HANDLE INPUT LOCALLY: ", viewport.handle_input_locally)

	if new_player:
		print("RELOAD TEST: Player inside tree: ", new_player.is_inside_tree())
		print("RELOAD TEST: Player processing: ", new_player.is_processing())
		print("RELOAD TEST: Player physics processing: ", new_player.is_physics_processing())

	print("Loaded level: ", scene_path)
	print("TREE PAUSED: ", get_tree().paused)
	print("LEVEL COUNT: ", viewport.get_child_count())

	for child in viewport.get_children():
		print("LEVEL CHILD: ", child.name)

	var players = get_tree().get_nodes_in_group("player")
	print("PLAYER GROUP COUNT: ", players.size())

	for player in players:
		print("PLAYER: ", player.name, " | Inside tree: ", player.is_inside_tree())


func _input(event: InputEvent) -> void:
	print("GAMESTATE INPUT: ", event.as_text())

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

func _process(_delta: float) -> void:
	debug_frame_counter += 1

	if debug_frame_counter >= 60:
		print("GAME LOOP RUNNING")
		debug_frame_counter = 0
