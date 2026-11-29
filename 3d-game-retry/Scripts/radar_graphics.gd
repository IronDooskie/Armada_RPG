extends Control

const RADAR_RANGE = 30.0

var sweep_angle = 0.0
var contact_positions: Dictionary = {}
var contact_brightness: Dictionary = {}
var contact_colors: Dictionary = {}

func _process(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")

	if player == null:
		return

	var next_positions = {}
	var radius = min(size.x, size.y) / 2

	# Find radar targets and enemies
	var radar_targets = get_tree().get_nodes_in_group("radar_target")

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not radar_targets.has(enemy):
			radar_targets.append(enemy)

	for npc in radar_targets:
		var offset = Vector2(
			npc.global_position.x - player.global_position.x,
			npc.global_position.z - player.global_position.z
		)
		var camera = player.get_node("SpringArm3D/Camera3D")
		offset = offset.rotated(camera.global_rotation.y)

		if offset.length() <= RADAR_RANGE:
			var id = npc.get_instance_id()
			next_positions[id] = offset * (radius / RADAR_RANGE)
			if npc.is_in_group("enemies"):
				contact_colors[id] = Color("#ff3333")
			else:
				contact_colors[id] = Color("#fee6c8")

			if not contact_brightness.has(id):
				contact_brightness[id] = 0.0

	contact_positions = next_positions

	var previous_angle = fposmod(sweep_angle, TAU)
	sweep_angle += delta * 1.5
	var current_angle = fposmod(sweep_angle, TAU)

	for id in contact_positions:
		var contact = contact_positions[id]
		var contact_angle = fposmod(
			atan2(contact.y, contact.x),
			TAU
		)

		var detected = false

		if current_angle >= previous_angle:
			detected = contact_angle > previous_angle and contact_angle <= current_angle
		else:
			detected = contact_angle > previous_angle or contact_angle <= current_angle

		if detected:
			contact_brightness[id] = 1.0
		else:
			contact_brightness[id] = maxf(
				0.0,
				contact_brightness[id] - delta * 0.35
			)

	queue_redraw()

func _draw() -> void:
	var center = size / 2
	var radius = min(size.x, size.y) / 2

	# Radar outer rings
	for ring in range(1, 4):
		var ring_radius = radius * (ring / 3.0)
		draw_arc(
			center,
			ring_radius,
			0,
			TAU,
			64,
			Color("#356B49"),
			1.0
		)

	# Horizontal and vertical crosshairs
	draw_line(
		Vector2(center.x, 0),
		Vector2(center.x, size.y),
		Color("#356B49"),
		1.0
	)

	draw_line(
		Vector2(0, center.y),
		Vector2(size.x, center.y),
		Color("#356B49"),
		1.0
	)
	
	# Rotating radar sweep
	# Rotating radar sweep glow
	var sweep_end = center + Vector2(
		cos(sweep_angle),
		sin(sweep_angle)
	) * radius

# Wide, faint glow
	draw_line(
		center,
		sweep_end,
		Color(0.25, 1.0, 0.4, 0.12),
			12.0
)

# Narrow, brighter sweep line
	draw_line(
		center,
		sweep_end,
		Color("#70D58B"),
		2.0
	)

	# Player position marker
	# Draw radar contacts
# Draw radar contacts
	for id in contact_positions:
		var contact_color: Color = contact_colors.get(
			id,
			Color("#fee6c8")
		)
		contact_color.a = contact_brightness.get(id, 0.0)

		draw_circle(
			center + contact_positions[id],
			4,
			contact_color
		)
