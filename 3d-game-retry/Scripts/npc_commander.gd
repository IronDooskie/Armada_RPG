extends CharacterBody3D

var interacting := false
var player: Node3D
var room_routine_started := false

@onready var animation_player: AnimationPlayer = $fv_rifleman_skin0/AnimationPlayer
@onready var chair_position: Marker3D = $"../NavigationRegion3D/MainHallway/Furniture/office_chair_black2/ChairPosition"
@onready var stand_point: Marker3D = $"../NavigationRegion3D/MainHallway/commander_stand_position"
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var character_model: Node3D =$"."

func _ready():
	animation_player.play("Sitting_Enter")
	await animation_player.animation_finished
	animation_player.play("Sitting_Idle")


func leave_chair():
	animation_player.play("Sitting_Exit")
	await animation_player.animation_finished

func walk_to_stand_point():
	nav_agent.target_position = stand_point.global_position

	# Give navigation a moment to calculate the route.
	await get_tree().physics_frame

	while not nav_agent.is_navigation_finished():
		var next_position = nav_agent.get_next_path_position()
		var direction = (next_position - global_position).normalized()
		direction.y = 0
		direction = direction.normalized()

		var target_rotation = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(
			rotation.y,
			target_rotation,
			10.0 * get_physics_process_delta_time()
		)

		velocity = direction * 2.0

		animation_player.play("Walk")
		move_and_slide()

		await get_tree().physics_frame

	velocity = Vector3.ZERO
	rotation.y = stand_point.global_rotation.y
	animation_player.play("Idle")

func return_to_chair():
	nav_agent.target_position = chair_position.global_position

	await get_tree().physics_frame

	while not nav_agent.is_navigation_finished():
		var next_position = nav_agent.get_next_path_position()
		var direction = (next_position - global_position).normalized()
		direction.y = 0
		direction = direction.normalized()

		var target_rotation = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(
			rotation.y,
			target_rotation,
			10.0 * get_physics_process_delta_time()
		)

		velocity = direction * 2.0

		animation_player.play("Walk")
		move_and_slide()

		await get_tree().physics_frame

	global_position.x = chair_position.global_position.x
	global_position.z = chair_position.global_position.z
	global_rotation.y = chair_position.global_rotation.y

	await get_tree().create_timer(0.3).timeout
	animation_player.play("Sitting_Enter")
	await animation_player.animation_finished

	animation_player.play("Sitting_Idle")
	room_routine_started = false

func interact(player_node: Node3D) -> void:
	interacting = true
	player = player_node

	animation_player.play("Idle")

	var direction = player.global_position - global_position
	direction.y = 0

	if direction.length_squared() > 0.001:
		character_model.look_at(
			character_model.global_position - direction,
			Vector3.UP
		)
	animation_player.play("Idle_Talking")

func _process(_delta: float) -> void:
	if interacting and player != null:
		var distance = global_position.distance_to(player.global_position)

		if distance > 3.0:
			interacting = false
			player = null
			animation_player.play("Idle")
			return_to_chair()

func _on_commander_room_trigger_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not room_routine_started:
		room_routine_started = true
		await leave_chair()
		await walk_to_stand_point()
