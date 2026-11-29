extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $ds_engineer_skin0/AnimationPlayer
@onready var character_model: Node3D = $ds_engineer_skin0

var interacting := false
var player: Node3D
var original_rotation: Vector3


func _ready() -> void:
	animation_player.play("Idle")
	original_rotation = character_model.global_rotation
	start_work_cycle()


func start_work_cycle() -> void:
	await get_tree().create_timer(6.0).timeout
	if not is_inside_tree(): return

	while true:
		# Wait until the player leaves
		while interacting:
			await get_tree().process_frame
			if not is_inside_tree(): return

		# Start working
		animation_player.play("Fixing_Kneeling")

		# Watch for the animation to finish or an interaction
		while animation_player.current_animation == "Fixing_Kneeling" and animation_player.is_playing() and not interacting:
			await get_tree().process_frame
			if not is_inside_tree(): return

		# If interrupted, wait for the player to leave
		if interacting:
			continue

		# Return to standing idle
		animation_player.play("Idle")

		await get_tree().create_timer(6.0).timeout
		if not is_inside_tree(): return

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


func _process(_delta: float) -> void:
	if interacting and player != null:
		var distance = global_position.distance_to(player.global_position)

		if distance > 3.0:
			interacting = false
			player = null

			character_model.global_rotation = original_rotation
			animation_player.play("Idle")
