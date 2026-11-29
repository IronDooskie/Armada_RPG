extends Resource
class_name ItemData

enum EquipmentSlot {
	NONE,
	HEAD,
	BODY,
	MAIN_HAND,
	SIDEARM,
	LEGS,
	FEET
}

@export var item_name: String = ""
@export var item_icon: Texture2D
@export var equipment_slot: EquipmentSlot = EquipmentSlot.NONE
@export var world_model: PackedScene

@export_group("Weapon Model Positioning")
@export var weapon_scale: Vector3 = Vector3.ONE
@export var hip_position: Vector3 = Vector3.ZERO
@export var hip_rotation: Vector3 = Vector3.ZERO
@export var hand_position: Vector3 = Vector3.ZERO
@export var hand_rotation: Vector3 = Vector3.ZERO

@export_group("Weapon Stats")
@export var weapon_damage: float = 25.0
@export_range(0.0, 100.0) var weapon_accuracy: float = 75.0
