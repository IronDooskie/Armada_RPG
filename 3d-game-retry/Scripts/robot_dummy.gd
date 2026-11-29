extends CharacterBody3D

@export var max_health: float = 100.0
@export var grid_footprint: Vector2i = Vector2i(2, 2)
@export var weapon_damage: float = 10.0
@export var weapon_accuracy: float = 65.0
@export var weapon_range: float = 10.0

@onready var animation_player: AnimationPlayer = $Enemy_QuadShell/AnimationPlayer
@onready var detection_area: Area3D = $DetectionArea
@onready var combat_manager = get_tree().get_first_node_in_group("combat_manager")
@onready var tactical_grid = get_tree().get_first_node_in_group("tactical_grid")
@onready var enemy_model: Node3D = $Enemy_QuadShell

var current_health: float = 100.0
var is_dead := false
var enemy_actions_remaining: int = 2
var enemy_path: Array[Vector2i] = []
var enemy_path_index: int = 0


func _ready():
	current_health = max_health
	detection_area.body_entered.connect(_on_detection_area_body_entered)

	if combat_manager != null:
		combat_manager.enemy_turn_started.connect(_on_enemy_turn_started)

func take_damage(amount: float):
	if is_dead:
		return

	current_health -= amount
	current_health = max(current_health, 0)

	print("Robot health: ", current_health)

	if current_health <= 0:
		die()
	else:
		play_hit_animation()

func play_hit_animation():
	animation_player.play("Hit")


func die():
	is_dead = true
	animation_player.play("TurnOff")
	print("Training robot defeated!")

	if combat_manager != null:
		combat_manager.end_combat()

func _on_detection_area_body_entered(body: Node3D):
	if body.is_in_group("player"):
		print("Training robot detected the player!")
		
		if combat_manager != null:
			combat_manager.start_combat()

func _on_enemy_turn_started():
	if is_dead:
		return

	enemy_actions_remaining = 2
	var has_attacked_this_turn := false
	print("Mack is taking his turn!")

	find_better_position()
	print("Mack's suggested cover path: ", enemy_path)


	if enemy_path.size() > 1:
		animation_player.play("Walk")

		while enemy_path_index < enemy_path.size():
			process_enemy_movement(get_physics_process_delta_time())
			await get_tree().physics_frame
		enemy_actions_remaining -= 1

	velocity = Vector3.ZERO
	animation_player.play("Idle")

	print("Mack finished moving.")
	face_player()
	var player_node = get_tree().get_first_node_in_group("player")
	var mack_cover = tactical_grid.get_enemy_cover(self, player_node)
	print("Mack's cover: ", mack_cover)
	var shot_chance = evaluate_shot()

	if shot_chance > 0.0:
		if enemy_actions_remaining > 0 and not has_attacked_this_turn:
			animation_player.play("Attack")
			await animation_player.animation_finished

			var roll = randf() * 100.0

			if roll <= shot_chance:
				print("Mack's shot hit!")

				var player = get_tree().get_first_node_in_group("player")
				if player:
					player.take_damage(weapon_damage)
			else:
				print("Mack's shot missed!")

			enemy_actions_remaining -= 1
			has_attacked_this_turn = true

	print("Mack's final shooting chance: ", shot_chance, "%")



	if is_dead:
		return

	combat_manager.end_enemy_turn()

func move_toward_player() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or tactical_grid == null:
		return
	var enemy_cell = tactical_grid.world_to_cell(global_position)
	var player_cell = tactical_grid.world_to_cell(player.global_position)
	var search_radius = ceili(enemy_cell.distance_to(player_cell)) + 8

	tactical_grid.setup_enemy_astar_grid(
		enemy_cell,
		search_radius,
		grid_footprint,
		self
	)
	var best_path: Array[Vector2i] = []

	for x in range(-8, 9):
		for z in range(-8, 9):
			var goal_cell = player_cell + Vector2i(x, z)
			var distance_to_player = goal_cell.distance_to(player_cell)

			if distance_to_player < 4.0 or distance_to_player > 8.0:
				continue

			if goal_cell == enemy_cell:
				continue

			if not tactical_grid.astar_grid.is_in_boundsv(goal_cell):
				continue

			if tactical_grid.astar_grid.is_point_solid(goal_cell):
				continue

			var candidate_path = tactical_grid.astar_grid.get_id_path(
				enemy_cell,
				goal_cell
			)

			if candidate_path.is_empty():
				continue

			if best_path.is_empty() or candidate_path.size() < best_path.size():
				best_path = candidate_path

	enemy_path = best_path
	enemy_path_index = 1

	print("Mack's path: ", enemy_path)

func find_better_position() -> void:
	var player = get_tree().get_first_node_in_group("player")

	if player == null or tactical_grid == null:
		return

	var enemy_cell = tactical_grid.world_to_cell(global_position)
	var player_cell = tactical_grid.world_to_cell(player.global_position)

	tactical_grid.setup_enemy_astar_grid(
		enemy_cell,
		10,
		grid_footprint,
		self
	)


	var best_path: Array[Vector2i] = []
	var best_score = -INF

	for x in range(-8, 9):
		for z in range(-8, 9):
			var goal_cell = player_cell + Vector2i(x, z)

			if goal_cell == enemy_cell:
				continue

			if not tactical_grid.astar_grid.is_in_boundsv(goal_cell):
				continue

			if tactical_grid.astar_grid.is_point_solid(goal_cell):
				continue

			var candidate_path = tactical_grid.astar_grid.get_id_path(
				enemy_cell,
				goal_cell
			)

			if candidate_path.is_empty():
				continue

			var candidate_position = tactical_grid.cell_to_world(goal_cell)
			var cover_type = tactical_grid.get_cover_from_position(
				player,
				candidate_position,
				grid_footprint
			)

			var distance = candidate_position.distance_to(player.global_position)
			var score = 0.0

			if cover_type == "full_cover":
				score += 100.0
			elif cover_type == "low_cover":
				score += 50.0

			if distance < 3.0:
				score -= 40.0

			score -= candidate_path.size() * 2.0

			if score > best_score:
				best_score = score
				best_path = candidate_path

	if best_score == -INF:
		print("Mack found no valid positions.")
	else:
		print("Mack's best positioning score: ", best_score)

	enemy_path = best_path
	enemy_path_index = 1

func process_enemy_movement(delta: float) -> void:
	if enemy_path_index >= enemy_path.size():
		velocity = Vector3.ZERO
		return

	var target_cell = enemy_path[enemy_path_index]
	var target_position = tactical_grid.cell_to_world(target_cell)

	target_position.y = global_position.y

	var direction = target_position - global_position
	direction.y = 0

	if direction.length() < 0.05:
		enemy_path_index += 1
		return

	var target_rotation = atan2(direction.x, direction.z)
	enemy_model.rotation.y = lerp_angle(
		enemy_model.rotation.y,
		target_rotation,
		10.0 * delta
	)

	velocity.x = direction.normalized().x * 3.0
	velocity.z = direction.normalized().z * 3.0

	move_and_slide()

func evaluate_shot() -> float:
	var player = get_tree().get_first_node_in_group("player")

	if player == null or tactical_grid == null:
		return 0.0

	var distance = global_position.distance_to(player.global_position)

	if distance > weapon_range:
		print("Player is out of weapon range.")
		return 0.0

	var player_cell = tactical_grid.world_to_cell(player.global_position)
	var cover_type = tactical_grid.get_cover_type_between(self, player, player_cell)

	var hit_chance = weapon_accuracy

	if cover_type == "low_cover":
		hit_chance -= 20.0
	elif cover_type == "full_cover":
		hit_chance -= 50.0

	hit_chance = clampf(hit_chance, 5.0, 95.0)

	print("Mack's shooting evaluation:")
	print("Distance: ", distance)
	print("Player cover: ", cover_type)
	print("Hit chance: ", hit_chance, "%")

	return hit_chance

func has_good_shot() -> bool:
	var shot_chance = evaluate_shot()
	return shot_chance >= 40.0

func get_my_cover() -> String:
	var player = get_tree().get_first_node_in_group("player")

	if player == null or tactical_grid == null:
		return ""

	return tactical_grid.get_enemy_cover(self, player)

func should_reposition() -> bool:
	var my_cover = get_my_cover()
	var good_shot = has_good_shot()

	# If Mack has a good shot and is already protected, stay put.
	if good_shot and my_cover != "":
		return false

	# If Mack is exposed, reposition even if he has a good shot.
	if my_cover == "":
		return true

	# If his shot is poor, look for a better position.
	if not good_shot:
		return true

	return false

func attack_player() -> bool:
	if enemy_actions_remaining <= 0:
		return false

	var shot_chance = evaluate_shot()

	if shot_chance <= 0.0:
		return false

	animation_player.play("Attack")
	await animation_player.animation_finished

	var roll = randf() * 100.0

	if roll <= shot_chance:
		print("Mack's shot hit!")
		var player = get_tree().get_first_node_in_group("player")
		if player:
			player.take_damage(weapon_damage)
	else:
		print("Mack's shot missed!")

	enemy_actions_remaining -= 1
	return true

func face_player() -> void:
	var player = get_tree().get_first_node_in_group("player")

	if player == null:
		return

	var direction = player.global_position - global_position
	direction.y = 0.0

	var target_rotation = atan2(direction.x, direction.z)
	enemy_model.rotation.y = target_rotation
