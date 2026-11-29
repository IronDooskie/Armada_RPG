extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $nb_patrol_skin0/AnimationPlayer
@onready var character_model: Node3D = $nb_patrol_skin0
@onready var speech_text: Label3D = $SpeechText
@onready var standard_kit_button: Button = $DialogueLayer/DialogueMenu/MenuPanel/MenuOptions/StandardKitButton
@onready var training_room_button: Button = $DialogueLayer/DialogueMenu/MenuPanel/MenuOptions/TrainingRoomButton
@onready var shop_button: Button = $DialogueLayer/DialogueMenu/MenuPanel/MenuOptions/ShopButton
@onready var leave_button: Button = $DialogueLayer/DialogueMenu/MenuPanel/MenuOptions/LeaveButton
@onready var dialogue_menu: Control = $DialogueLayer/DialogueMenu

const PISTOL_ITEM = preload("res://Assets/pistol.tres")
const BODY_ARMOR_ITEM = preload("res://Assets/body_armor.tres")


var interacting := false
var player: Node3D
var original_rotation: Vector3
var dialogue_timer := 0.0
var dialogue_waiting := false


func _ready() -> void:
	animation_player.play("Idle")
	original_rotation = character_model.global_rotation
	standard_kit_button.pressed.connect(_on_standard_kit_pressed)
	#training_room_button.pressed.connect(_on_training_room_pressed)
	#shop_button.pressed.connect(_on_shop_pressed)
	#leave_button.pressed.connect(_on_leave_pressed)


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
		speech_text.text = "Well, look who's finally ready for deployment.
		 Before you go getting yourself killed, let's get you properly equipped."
		speech_text.visible = true
		$AudioStreamPlayer.play()
		dialogue_timer = 7.0
		dialogue_waiting = true
		animation_player.play("Idle_Talking")

func _process(_delta: float) -> void:
	if interacting and player != null:
		if dialogue_waiting:
			dialogue_timer -= _delta

			if dialogue_timer <= 0.0:
				dialogue_waiting = false
				speech_text.visible = false
				dialogue_menu.visible = true
		var camera = get_viewport().get_camera_3d()

		if camera != null:
			var menu_world_position = global_position + Vector3(0, 2.0, 0)
			dialogue_menu.position = camera.unproject_position(menu_world_position) + Vector2(30, 45)
		var distance = global_position.distance_to(player.global_position)

		if distance > 3.0:
			interacting = false
			player = null
			speech_text.visible = false
			dialogue_menu.visible = false

			character_model.global_rotation = original_rotation
			animation_player.play("Idle")

func _on_standard_kit_pressed() -> void:
	dialogue_menu.visible = false

	var inventory_manager = player.get_node("InventoryManager")

	var success = inventory_manager.issue_standard_kit(
		PISTOL_ITEM,
		BODY_ARMOR_ITEM
	)

	if success:
		speech_text.text = "Good choice. Here's your standard-issue pistol and body armor. Don't lose them."
	else:
		if inventory_manager.standard_kit_issued:
			speech_text.text = "I've already issued your standard kit, soldier."
		else:
			speech_text.text = "Your inventory is full. Make some room first."

	speech_text.visible = true
	animation_player.play("Idle_Talking")

	dialogue_timer = 4.0
	dialogue_waiting = true
