
extends CharacterBody3D

enum PlayerMode {
	EXPLORING,
	TACTICAL_MOVING,
	IDLE
}

const SPEED = 3.0
const SPRINT_SPEED = 6.0
const DOUBLE_CLICK_TIME = 0.3
const ZOOM_SPEED = 0.5
const MIN_ZOOM = 2.0
const MAX_ZOOM = 4.0
const ROTATION_SPEED = 0.005

@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var movement_preview_agent: NavigationAgent3D = $MovementPreviewAgent
@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var character_model: Node3D = $op_sergeant_skin0
@onready var animation_player: AnimationPlayer = $op_sergeant_skin0/AnimationPlayer
@onready var inventory_manager = $InventoryManager
@onready var combat_manager = get_tree().get_first_node_in_group("combat_manager")
@onready var tactical_grid = get_tree().get_first_node_in_group("tactical_grid")
@onready var weapon_hip = $op_sergeant_skin0/op_sergeant_rig/Skeleton3D/PistolHipAttachment
@onready var weapon_hand = $op_sergeant_skin0/op_sergeant_rig/Skeleton3D/PistolHandAttachment

var rotating_camera := false
var last_click_time = 0.0
var is_sprinting = false
var current_weapon_model: Node3D = null
var is_in_combat := false
var combat_move_in_progress := false
var combat_move_started := false
var player_mode: PlayerMode = PlayerMode.EXPLORING
var tactical_path: Array[Vector2i] = []
var tactical_path_index: int = 0
var tactical_move_speed: float = 6.0
var is_in_low_cover: bool = false
@export var max_health: float = 100.0

var current_health: float:
	get:
		return GameState.current_health
	set(value):
		GameState.current_health = value

@export var combat_move_range: float = 8.0
var movement_marker_scene: PackedScene = preload("res://Scenes/Combat/movement_marker.tscn")
var movement_marker: Node3D
var preview_mesh := ImmediateMesh.new()
var preview_material := StandardMaterial3D.new()

func _ready():
	print("NEW PLAYER READY")
	$MovementPreview.mesh = preview_mesh
	GameState.inventory_changed.connect(update_weapon_model)
	update_weapon_model()

	movement_marker = movement_marker_scene.instantiate()
	get_parent().add_child.call_deferred(movement_marker)
	movement_marker.visible = false
	preview_material.albedo_color = Color("#168BFF")
	preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	set_process_input(true)
	set_process_unhandled_input(true)
	print("PLAYER INPUT ENABLED: ", is_processing_input())
	print("PLAYER UNHANDLED INPUT ENABLED: ", is_processing_unhandled_input())

func update_weapon_model():
	var equipped_weapon = inventory_manager.equipment[ItemData.EquipmentSlot.MAIN_HAND]

	# Remove the previous weapon model.
	if current_weapon_model != null:
		current_weapon_model.queue_free()
		current_weapon_model = null

	# Hide both attachment points if nothing is equipped.
	weapon_hip.visible = false
	weapon_hand.visible = false

	if equipped_weapon == null:
		return

	if equipped_weapon.world_model == null:
		print("No world model assigned to: ", equipped_weapon.item_name)
		return

	# Create the weapon model.
	current_weapon_model = equipped_weapon.world_model.instantiate()

	# Apply the weapon's scale.
	current_weapon_model.scale = equipped_weapon.weapon_scale

	# Choose the correct attachment point.
	if is_in_combat:
		weapon_hand.add_child(current_weapon_model)
		current_weapon_model.position = equipped_weapon.hand_position
		current_weapon_model.rotation_degrees = equipped_weapon.hand_rotation
		weapon_hand.visible = true
	else:
		weapon_hip.add_child(current_weapon_model)
		current_weapon_model.position = equipped_weapon.hip_position
		current_weapon_model.rotation_degrees = equipped_weapon.hip_rotation
		weapon_hip.visible = true


func _unhandled_input(event: InputEvent) -> void:
	# Left-click to move
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var camera = get_viewport().get_camera_3d()
			var mouse_position = get_viewport().get_mouse_position()

			var ray_origin = camera.project_ray_origin(mouse_position)
			var ray_direction = camera.project_ray_normal(mouse_position)
			var ray_end = ray_origin + ray_direction * 1000.0

			var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
			query.exclude = [self]
			var result = get_world_3d().direct_space_state.intersect_ray(query)
			

			if result:
				var clicked_node = result.collider as Node3D
				
				# Shooting during combat
				if is_in_combat and combat_manager.current_player_action == combat_manager.PlayerAction.SHOOT:
					if clicked_node and clicked_node.is_in_group("enemies"):
						combat_manager.shoot_enemy(clicked_node)
					return

	# Tactical movement during combat
				if is_in_combat:
					if combat_manager.current_player_action != combat_manager.PlayerAction.MOVE:
						return

					if tactical_grid == null:
						return

					var destination_cell = tactical_grid.world_to_cell(result.position)

					if not tactical_grid.is_tile_reachable(destination_cell):
						print("Destination is outside movement range or unreachable!")
						return

					var path = tactical_grid.get_tactical_path(destination_cell)

					if path.size() < 2:
						print("No valid tactical path!")
						return

					if combat_manager.spend_player_action():
						is_sprinting = true
						start_tactical_movement(path)

						movement_marker.visible = false

						combat_manager.has_moved_this_turn = true
						combat_manager.current_player_action = combat_manager.PlayerAction.NONE
					return

				# Only allow exploration interactions and movement in exploration mode.
				if player_mode != PlayerMode.EXPLORING:
					return

	# Interact with nearby objects during exploration
				if clicked_node and clicked_node.is_in_group("interactable"):
					var distance = global_position.distance_to(clicked_node.global_position)

					if distance <= 2.0:
						navigation_agent.target_position = global_position
						clicked_node.call("interact", self)
						return

	# Normal exploration movement
				var current_time = Time.get_ticks_msec() / 1000.0

				if last_click_time > 0 and current_time - last_click_time <= DOUBLE_CLICK_TIME:
					is_sprinting = true
					print("is running")

				last_click_time = current_time
				navigation_agent.target_position = result.position

		# Mouse wheel zoom
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			spring_arm.spring_length = max(
				MIN_ZOOM,
				spring_arm.spring_length - ZOOM_SPEED
			)

		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			spring_arm.spring_length = min(
				MAX_ZOOM,
				spring_arm.spring_length + ZOOM_SPEED
			)

		# Hold middle mouse button to rotate
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			rotating_camera = event.pressed

	# Rotate camera while holding middle mouse
	if event is InputEventMouseMotion and rotating_camera:
		spring_arm.rotation.y -= event.relative.x * ROTATION_SPEED
		spring_arm.rotation.x -= event.relative.y * ROTATION_SPEED
		spring_arm.rotation.x = clamp(
			spring_arm.rotation.x,
			deg_to_rad(-50),
			deg_to_rad(0)
		)

# Moves the player from tile to tile along the tactical path.
func process_tactical_movement(delta: float) -> void:
	if tactical_path_index >= tactical_path.size():
		combat_move_in_progress = false
		combat_move_started = false
		player_mode = PlayerMode.IDLE
		velocity = Vector3.ZERO
		var current_cell = tactical_grid.world_to_cell(global_position)
		is_in_low_cover = tactical_grid.is_in_cover_from_enemies(current_cell)

		tactical_grid.hide_grid()
		tactical_grid.hide_hover_tile()
		$MovementPreview.visible = false

		tactical_path.clear()
		return

	var target_cell = tactical_path[tactical_path_index]
	var target_position = tactical_grid.cell_to_world(target_cell)

	target_position.y = global_position.y

	var direction = target_position - global_position
	direction.y = 0

	if direction.length() < 0.05:
		tactical_path_index += 1
		return

	var target_rotation = atan2(direction.x, direction.z)
	character_model.rotation.y = lerp_angle(
		character_model.rotation.y,
		target_rotation,
		10.0 * delta
	)

	velocity.x = direction.normalized().x * tactical_move_speed
	velocity.z = direction.normalized().z * tactical_move_speed


func _physics_process(delta: float) -> void:
	#print("PLAYER PHYSICS RUNNING")
	if is_in_combat and combat_manager.current_player_action == combat_manager.PlayerAction.MOVE:
		var camera = get_viewport().get_camera_3d()
		var mouse_position = get_viewport().get_mouse_position()

		var ray_origin = camera.project_ray_origin(mouse_position)
		var ray_direction = camera.project_ray_normal(mouse_position)
		var ray_end = ray_origin + ray_direction * 1000.0

		var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
		query.exclude = [self]
		var result = get_world_3d().direct_space_state.intersect_ray(query)

		if result and result.normal.y > 0.7:
			var destination = result.position
			var destination_cell = tactical_grid.world_to_cell(destination)

			if tactical_grid.is_tile_reachable(destination_cell):
				tactical_grid.update_hover_tile(destination_cell)
				var preview_path = tactical_grid.get_tactical_path(destination_cell)
				update_movement_preview(preview_path)
			else:
				tactical_grid.hide_hover_tile()
				$MovementPreview.visible = false
		else:
			tactical_grid.hide_hover_tile()
			$MovementPreview.visible = false
	else:
		tactical_grid.hide_hover_tile()
		$MovementPreview.visible = false

		if player_mode == PlayerMode.TACTICAL_MOVING:
			process_tactical_movement(delta)

		elif not navigation_agent.is_navigation_finished():
			var next_position = navigation_agent.get_next_path_position()

			var direction = Vector3(
				next_position.x - global_position.x,
				0,
				next_position.z - global_position.z
			).normalized()

			var target_rotation = atan2(direction.x, direction.z)
			character_model.rotation.y = lerp_angle(
				character_model.rotation.y,
				target_rotation,
				10.0 * delta
			)

			var current_speed = SPRINT_SPEED if is_sprinting else SPEED
			velocity.x = direction.x * current_speed
			velocity.z = direction.z * current_speed

		else:
			velocity.x = 0
			velocity.z = 0
			is_sprinting = false
		
		
	# Choose animation based on movement
	if player_mode == PlayerMode.TACTICAL_MOVING or not navigation_agent.is_navigation_finished():
		if is_sprinting:
			if animation_player.current_animation != "Sprint":
				animation_player.play("Sprint")
		else:
			if animation_player.current_animation != "Walk":
				animation_player.play("Walk")
	elif is_in_low_cover:
		animation_player.play("Crouch_Idle")
	else:
		if animation_player.current_animation != "Idle":
			animation_player.play("Idle")
	move_and_slide()

func enter_combat():
	is_in_combat = true
	player_mode = PlayerMode.IDLE
	update_weapon_model()


func exit_combat():
	is_in_combat = false
	is_in_low_cover = false
	player_mode = PlayerMode.EXPLORING
	update_weapon_model()

# Starts movement along an AStar tactical path.
func start_tactical_movement(path: Array[Vector2i]) -> void:
	is_in_low_cover = false
	if path.size() < 2:
		return

	tactical_path = path
	tactical_path_index = 1

	combat_move_in_progress = true
	combat_move_started = true
	player_mode = PlayerMode.TACTICAL_MOVING

	$MovementPreview.visible = false

func update_movement_preview(path: Array[Vector2i]):
	# Remove the previous preview line.
	for child in $MovementPreview.get_children():
		child.queue_free()

	if path.size() < 2:
		$MovementPreview.visible = false
		return

	# Draw a thin line connecting the centers of the AStar tiles.
	for i in range(path.size() - 1):
		var start_point = tactical_grid.cell_to_floor_world(path[i])
		var end_point = tactical_grid.cell_to_floor_world(path[i + 1])

		var direction = end_point - start_point
		var distance = direction.length()

		if distance < 0.01:
			continue

		var segment = MeshInstance3D.new()
		var cylinder = CylinderMesh.new()

		cylinder.top_radius = 0.02
		cylinder.bottom_radius = 0.02
		cylinder.height = 1.0

		segment.mesh = cylinder
		segment.material_override = preview_material

		$MovementPreview.add_child(segment)

		segment.position = $MovementPreview.to_local(
			(start_point + end_point) / 2.0
		)

		segment.quaternion = Quaternion(
			Vector3.UP,
			direction.normalized()
		)

		segment.scale = Vector3(1, distance, 1)

	$MovementPreview.visible = true

func take_damage(amount: float) -> void:
	current_health -= amount
	current_health = maxf(current_health, 0.0)

	print("Player took ", amount, " damage!")
	print("Player health: ", current_health, "/", max_health)

	if current_health <= 0.0:
		print("Player defeated!")
