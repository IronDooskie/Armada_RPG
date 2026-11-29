extends Node
## GameState is an "autoload" (also called a singleton).
## Godot creates this node ONCE when the game starts and never deletes it,
## even when you change levels. It stores everything that should survive
## a trip from the ship down to Earth and back, and it handles level changes.

# Sent out whenever the inventory or equipment changes,
# so the HUD and the player's weapon model can update.
signal inventory_changed

const INVENTORY_SIZE = 20

# Where levels get loaded inside game_interface.tscn.
const LEVEL_VIEWPORT_PATH = "HBoxContainer/SubViewportContainer/SubViewport"

# Every level the game can travel to. Add Earth maps here later, e.g.
#   "ruined_city": "res://Scenes/Earth/ruined_city.tscn",
const LEVELS = {
	"ship": "res://Scenes/Enviroments/spaceship.tscn",
}

# The levels above, loaded into memory once when the game starts.
# Keeping them loaded means Godot never throws away the textures, models
# and shaders when a level is deleted, so it never has to rebuild them all
# (which can take a long time and makes the game look frozen).
var _loaded_levels: Dictionary = {}

# True while a level change is happening, so it can't be triggered twice.
var is_changing_level := false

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

	# Load every level once and keep it in memory.
	for level_name in LEVELS:
		_loaded_levels[level_name] = load(LEVELS[level_name])

	print("GameState loaded!")


# Swaps the 3D world, e.g. GameState.change_level("ship").
# The HUD, radar and combat UI stay where they are. Only the level changes.
func change_level(level_name: String) -> void:
	if is_changing_level:
		return

	if not _loaded_levels.has(level_name):
		push_error("change_level: there's no level called '" + level_name + "'. Add it to LEVELS in game_state.gd.")
		return

	is_changing_level = true
	var start_time := Time.get_ticks_msec()
	var viewport = get_tree().current_scene.get_node(LEVEL_VIEWPORT_PATH)

	# 1. Take the old level out of the game and delete it.
	for old_level in viewport.get_children():
		viewport.remove_child(old_level)
		old_level.queue_free()

	# 2. Give Godot a couple of frames to finish cleaning up.
	#    (Later, a loading screen or dropship animation can go here.)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 3. Create the new level from the copy we already have in memory.
	var new_level = _loaded_levels[level_name].instantiate()
	viewport.add_child(new_level)

	print("Loaded level '", level_name, "' in ", Time.get_ticks_msec() - start_time, " ms")
	is_changing_level = false


# Freeze detector: if a single frame takes longer than half a second,
# say so in the Output panel. Handy for spotting slow loading.
func _process(delta: float) -> void:
	if delta > 0.5:
		print("HITCH: the game was stuck for ", snappedf(delta, 0.1), " seconds")


# TEMPORARY TEST: press F9 to reload the ship.
# Your gear and health should still be there afterwards.
# We'll delete this once the dropship exists.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_L:
			print("Reloading the ship... your gear should still be there!")
			change_level.call_deferred("ship")
