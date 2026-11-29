extends Node

@onready var combat_panel: Control = $CombatUI/CombatPanel
# These look up the CURRENT player and grid every time they're used,
# so they keep working after the level changes.
var tactical_grid:
	get:
		return get_tree().get_first_node_in_group("tactical_grid")
var player:
	get:
		return get_tree().get_first_node_in_group("player")
@onready var turn_label: Label = $CombatUI/CombatPanel/HBoxContainer/VBoxContainer/TurnLabel
@onready var action_points_label: Label = $CombatUI/CombatPanel/HBoxContainer/VBoxContainer/ActionPointsLabel
@onready var end_turn_button: Button = $CombatUI/CombatPanel/HBoxContainer/EndTurnButton
@onready var move_button: Button = $CombatUI/CombatPanel/HBoxContainer/MoveButton
@onready var shoot_button: Button = $CombatUI/CombatPanel/HBoxContainer/ShootButton
@onready var combat_alert: Control = $CombatUI/CombatAlert
@onready var combat_interference: Control = $CombatUI/CombatInterference



signal combat_started
signal player_turn_started(actions_remaining: int)
signal player_turn_ended
signal enemy_turn_started

enum CombatState {
	EXPLORATION,
	PLAYER_TURN,
	ENEMY_TURN
}

enum PlayerAction { 
	NONE, 
	MOVE, 
	SHOOT 
}

var current_player_action = PlayerAction.NONE
var has_moved_this_turn := false
const HALF_COVER_PENALTY: float = 20.0
const FULL_COVER_PENALTY: float = 50.0


@export var actions_per_turn: int = 2

var combat_state = CombatState.EXPLORATION
var player_actions_remaining: int = 0

func _ready():
	combat_panel.visible = false
	combat_alert.visible = false
	combat_interference.visible = false
	end_turn_button.pressed.connect(end_player_turn)
	move_button.pressed.connect(_on_move_button_pressed)
	shoot_button.pressed.connect(_on_shoot_button_pressed)
	spend_player_action()



func start_combat():
	if combat_state != CombatState.EXPLORATION:
		return

	combat_state = CombatState.PLAYER_TURN
	combat_interference.visible = true
	await show_combat_alert()
	player.enter_combat()
	player_actions_remaining = actions_per_turn

	combat_started.emit()
	player_turn_started.emit(player_actions_remaining)
	combat_panel.visible = true
	turn_label.text = "PLAYER TURN"
	action_points_label.text = "ACTION POINTS: " + str(player_actions_remaining)

	print("Combat started! Player turn.")


func spend_player_action(action_cost: int = 1) -> bool:
	if combat_state != CombatState.PLAYER_TURN:
		return false

	if player_actions_remaining < action_cost:
		print("Not enough action points!")
		return false

	player_actions_remaining -= action_cost

	print("Player actions remaining: ", player_actions_remaining)
	action_points_label.text = "ACTION POINTS: " + str(player_actions_remaining)

	return true


func end_player_turn():
	if combat_state != CombatState.PLAYER_TURN:
		return

	combat_state = CombatState.ENEMY_TURN
	current_player_action = PlayerAction.NONE
	turn_label.text = "ENEMY TURN"
	action_points_label.text = "ACTION POINTS: 0"

	player_turn_ended.emit()
	enemy_turn_started.emit()

	print("Enemy turn started.")

func end_enemy_turn():
	if combat_state != CombatState.ENEMY_TURN:
		return

	combat_state = CombatState.PLAYER_TURN
	player_actions_remaining = actions_per_turn
	current_player_action = PlayerAction.NONE
	has_moved_this_turn = false

	player_turn_started.emit(player_actions_remaining)
	turn_label.text = "PLAYER TURN"
	action_points_label.text = "ACTION POINTS: " + str(player_actions_remaining)

	print("Player turn started!")


#temp inputs to spend action points, and end enemy turns
func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			end_enemy_turn()
		if event.keycode == KEY_Q:
			spend_player_action()

func _on_move_button_pressed():
	if combat_state != CombatState.PLAYER_TURN:
		return

	if has_moved_this_turn:
		print("You've already moved this turn!")
		return

	if player_actions_remaining <= 0:
		return

	current_player_action = PlayerAction.MOVE

	if tactical_grid != null and player != null:
		var player_cell = tactical_grid.world_to_cell(player.global_position)
		tactical_grid.generate_grid(player_cell, 10)
		tactical_grid.show_grid()

	print("MOVE mode activated!")


func _on_shoot_button_pressed():
	if combat_state != CombatState.PLAYER_TURN:
		return

	if player_actions_remaining <= 0:
		return

	if player == null:
		return

	var inventory_manager = player.get_node("InventoryManager")

	var equipped_weapon = inventory_manager.equipment.get(
		ItemData.EquipmentSlot.MAIN_HAND
	)

	if equipped_weapon == null:
		print("You need a weapon equipped to shoot!")
		return

	current_player_action = PlayerAction.SHOOT
	print("SHOOT mode activated with: ", equipped_weapon.item_name)

func shoot_enemy(target: Node3D):
	if combat_state != CombatState.PLAYER_TURN:
		return

	if current_player_action != PlayerAction.SHOOT:
		return

	if not target.is_in_group("enemies"):
		print("That's not a valid enemy!")
		return

	var inventory_manager = player.get_node("InventoryManager")

	var weapon = inventory_manager.equipment.get(
		ItemData.EquipmentSlot.MAIN_HAND
	)

	if weapon == null:
		print("You don't have a weapon equipped!")
		current_player_action = PlayerAction.NONE
		return

	if not target.has_method("take_damage"):
		print("This enemy cannot receive damage!")
		return

	if not spend_player_action():
		return

	var target_cell = tactical_grid.world_to_cell(target.global_position)

	var cover_type = tactical_grid.get_cover_type_between(
		player,
		target,
		target_cell
	)

	var hit_chance = weapon.weapon_accuracy

	if cover_type == "low_cover":
		hit_chance -= HALF_COVER_PENALTY
	elif cover_type == "full_cover":
		hit_chance -= FULL_COVER_PENALTY

	hit_chance = clampf(hit_chance, 5.0, 95.0)

	print("Cover ray result: ", tactical_grid.get_cover_type_between(player, target, target_cell))
	print("Target cover: ", cover_type)
	print("Final hit chance: ", hit_chance, "%")

	var hit_roll = randf() * 100.0

	if hit_roll <= hit_chance:
		print("HIT! Dealing ", weapon.weapon_damage, " damage!")
		target.take_damage(weapon.weapon_damage)
	else:
		print("MISS! Your shot missed the target.")

	current_player_action = PlayerAction.NONE

func end_combat():
	if combat_state == CombatState.EXPLORATION:
		return

	print("Combat ended! Returning to exploration.")

	combat_state = CombatState.EXPLORATION
	current_player_action = PlayerAction.NONE
	player_actions_remaining = 0
	has_moved_this_turn = false

	combat_panel.visible = false
	combat_interference.visible = false
	if tactical_grid != null:
		tactical_grid.hide_grid()

	if player != null:
		player.exit_combat()

func show_combat_alert():
	combat_alert.modulate = Color(1, 1, 1, 1)
	combat_alert.visible = true
	# Initial system startup flicker
	var flicker = create_tween()
	flicker.tween_property(combat_alert, "modulate:a", 0.2, 0.06)
	flicker.tween_property(combat_alert, "modulate:a", 1.0, 0.08)
	flicker.tween_property(combat_alert, "modulate:a", 0.4, 0.05)
	flicker.tween_property(combat_alert, "modulate:a", 1.0, 0.1)

	await flicker.finished

	# Keep the alert visible for 2.0 seconds
	await get_tree().create_timer(2.0).timeout

	# Fade everything out over half a second
	var tween = create_tween()
	tween.tween_property(combat_alert, "modulate:a", 0.0, 0.5)

	await tween.finished

	combat_alert.visible = false
