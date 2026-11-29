extends Node3D

# Size of each tactical tile in meters.
@export var tile_size: float = 1.0
var hover_tile_mesh: MeshInstance3D
var astar_grid := AStarGrid2D.new()
var grid_bounds: Rect2i

# Converts a world position into a grid coordinate.
func world_to_cell(world_position: Vector3) -> Vector2i:
	var cell_x = floori(world_position.x / tile_size)
	var cell_z = floori(world_position.z / tile_size)

	return Vector2i(cell_x, cell_z)


# Converts a grid coordinate back into a world position.
func cell_to_world(cell: Vector2i) -> Vector3:
	var world_x = (cell.x + 0.5) * tile_size
	var world_z = (cell.y + 0.5) * tile_size

	return Vector3(world_x, 0.0, world_z)

# Gets the exact floor position beneath a grid cell.
func cell_to_floor_world(cell: Vector2i) -> Vector3:
	var center = cell_to_world(cell)

	var ray_start = center + Vector3.UP * 5.0
	var ray_end = center + Vector3.DOWN * 10.0

	var query = PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end
	)

	query.collision_mask = 1

	var player = get_tree().get_first_node_in_group("player")
	if player:
		query.exclude = [player]

	var result = get_world_3d().direct_space_state.intersect_ray(query)
	#if result.is_empty():
		#print("Cover ray: Nothing hit")
	#else:
		#print("Cover ray hit: ", result["collider"].name)
		#print("Hit position: ", result["position"])

	if result:
		return result.position + Vector3.UP * 0.04

	return center + Vector3.UP * 0.04

# Configures the AStarGrid2D for tactical movement.
func setup_astar_grid(center_cell: Vector2i, radius: int, ignored_body: Node3D = null) -> void:
	grid_bounds = Rect2i(
		center_cell - Vector2i(radius, radius),
		Vector2i(radius * 2 + 1, radius * 2 + 1)
	)

	astar_grid.region = grid_bounds
	astar_grid.cell_size = Vector2(tile_size, tile_size)
	astar_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar_grid.update()

	# Mark tiles without floor as blocked.
	for x in range(grid_bounds.position.x, grid_bounds.end.x):
		for z in range(grid_bounds.position.y, grid_bounds.end.y):
			var cell = Vector2i(x, z)

			if not has_floor(cell) or has_movement_blocker(cell, ignored_body):
				astar_grid.set_point_solid(cell, true)

# Checks whether a grid tile has floor beneath it.
func has_floor(cell: Vector2i) -> bool:
	var space_state = get_world_3d().direct_space_state

	var tile_position = cell_to_world(cell)

	var ray_start = tile_position + Vector3.UP * 5.0
	var ray_end = tile_position + Vector3.DOWN * 10.0

	var query = PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end
	)

	# Only check the Default physics layer.
	query.collision_mask = 1

	var result = space_state.intersect_ray(query)

	return not result.is_empty()

# Checks whether a tile is occupied by a physical obstacle.
func has_movement_blocker(cell: Vector2i, ignored_body: Node3D = null) -> bool:
	var space_state = get_world_3d().direct_space_state

	var box_shape = BoxShape3D.new()
	box_shape.size = Vector3(
		tile_size * 0.9,
		1.5,
		tile_size * 0.9
	)

	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = box_shape

	var center = cell_to_world(cell) + Vector3.UP * 0.8
	query.transform = Transform3D(Basis(), center)

	# Check the Default physics layer.
	query.collision_mask = 1

	var player = get_tree().get_first_node_in_group("player")

	if ignored_body == null and player:
		query.exclude.append(player.get_rid())

	if ignored_body:
		query.exclude.append(ignored_body.get_rid())

	var results = space_state.intersect_shape(query)

	return not results.is_empty()

func cell_has_low_cover(cell: Vector2i) -> bool:
	var space_state = get_world_3d().direct_space_state

	var box_shape = BoxShape3D.new()
	box_shape.size = Vector3(
		tile_size * 1.1,
		1.5,
		tile_size * 1.1
	)

	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = box_shape

	var center = cell_to_world(cell) + Vector3.UP * 0.8
	query.transform = Transform3D(Basis(), center)
	query.collision_mask = 1

	var player = get_tree().get_first_node_in_group("player")
	if player:
		query.exclude = [player.get_rid()]

	var results = space_state.intersect_shape(query)

	for result in results:
		var collider = result["collider"]
		print("Cover ray hit: ", collider.name, " Groups: ", collider.get_groups())
		if collider.is_in_group("low_cover"):
			return true

	return false

func is_adjacent_to_low_cover(cell: Vector2i) -> bool:
	var neighbors = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1)
	]

	for offset in neighbors:
		if cell_has_low_cover(cell + offset):
			return true

	return false


func has_cover_between_player_and_enemy(enemy: Node3D, player_cell: Vector2i) -> bool:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return false

	return get_cover_type_between(player, enemy, player_cell) != ""

func get_enemy_cover(enemy: Node3D, player: Node3D) -> String:
	if enemy == null or player == null:
		return ""

	var enemy_cell = world_to_cell(enemy.global_position)

	return get_cover_type_between(player, enemy, enemy_cell)

func get_cover_from_position(attacker: Node3D, target_position: Vector3, target_footprint: Vector2i) -> String:
	if attacker == null:
		return ""

	var from = attacker.global_position + Vector3.UP * 0.4
	var to = target_position + Vector3.UP * 0.4

	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 2
	query.exclude = [attacker.get_rid()]

	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return ""

	var collider = result["collider"]
	var cover_type = ""

	if collider.is_in_group("low_cover"):
		cover_type = "low_cover"
	elif collider.is_in_group("full_cover"):
		cover_type = "full_cover"
	else:
		return ""

	var hit_cell = world_to_cell(result["position"])
	var target_cell = world_to_cell(target_position)
	var closest_distance = INF

	for x in range(target_footprint.x):
		for z in range(target_footprint.y):
			var occupied_cell = target_cell + Vector2i(
				x - floori(target_footprint.x / 2.0),
				z - floori(target_footprint.y / 2.0)
			)

			var distance = hit_cell.distance_to(occupied_cell)
			closest_distance = min(closest_distance, distance)

	if closest_distance > 2.1:
		return ""

	return cover_type

func get_cover_type_between(attacker: Node3D, target: Node3D, target_cell: Vector2i) -> String:
	if attacker == null or target == null:
		return ""

	var from = attacker.global_position + Vector3.UP * 0.4
	var to = target.global_position + Vector3.UP * 0.4

	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 2
	query.exclude = [attacker.get_rid(), target.get_rid()]

	var result = get_world_3d().direct_space_state.intersect_ray(query)
	#if not result.is_empty():
		#print("Ray hit collider: ", result["collider"].name)
		#print("Ray hit group: ", result["collider"].get_groups())
	#else:
		#print("Ray hit nothing!")

	if result.is_empty():
		return ""

	var collider = result["collider"]
	var cover_type = ""

	if collider.is_in_group("low_cover"):
		cover_type = "low_cover"
	elif collider.is_in_group("full_cover"):
		cover_type = "full_cover"
	else:
		return ""

	var hit_cell = world_to_cell(result["position"])

	var footprint = Vector2i(1, 1)

	if target.is_in_group("enemies") and "grid_footprint" in target:
		footprint = target.grid_footprint

	var closest_distance = INF

	for x in range(footprint.x):
		for z in range(footprint.y):
			var occupied_cell = target_cell + Vector2i(
			x - floori(footprint.x / 2.0),
			z - floori(footprint.y / 2.0)
		)
			var distance = hit_cell.distance_to(occupied_cell)
			closest_distance = min(closest_distance, distance)

	#print("Cover cell: ", hit_cell)
	#print("Target center cell: ", target_cell)
	#print("Closest footprint distance: ", closest_distance)

	#print("Cover distance from target: ", closest_distance)
	if closest_distance > 2.1:
		return ""

	#print("Cover detected: ", cover_type)

	return cover_type



func is_in_cover_from_enemies(player_cell: Vector2i) -> bool:
	var enemies = get_tree().get_nodes_in_group("enemies")

	for enemy in enemies:
		if enemy is Node3D:
			if has_cover_between_player_and_enemy(enemy, player_cell):
				return true

	return false

func is_tile_reachable(cell: Vector2i) -> bool:
	var player = get_tree().get_first_node_in_group("player")

	if player == null:
		return false

	var start_cell = world_to_cell(player.global_position)

	if not astar_grid.is_in_boundsv(cell):
		return false

	if astar_grid.is_point_solid(cell):
		return false

	var path = astar_grid.get_id_path(start_cell, cell)

	if path.is_empty():
		return false

	var path_cost = 0.0

	for i in range(path.size() - 1):
		var step = path[i + 1] - path[i]

		if step.x != 0 and step.y != 0:
			path_cost += tile_size * 1.41421356
		else:
			path_cost += tile_size

	return path_cost * tile_size <= player.combat_move_range

func is_enemy_footprint_clear(center_cell: Vector2i, footprint: Vector2i, _enemy: Node3D) -> bool:
	for x in range(footprint.x):
		for z in range(footprint.y):
			var cell = center_cell + Vector2i(
				x - floori(footprint.x / 2.0),
				z - floori(footprint.y / 2.0)
			)

			if not astar_grid.is_in_boundsv(cell):
				return false

			if astar_grid.is_point_solid(cell):
				return false

	return true

func setup_enemy_astar_grid(center_cell: Vector2i, radius: int, footprint: Vector2i, enemy: Node3D) -> void:
	setup_astar_grid(center_cell, radius, enemy)

	var blocked_centers: Array[Vector2i] = []

	for x in range(grid_bounds.position.x, grid_bounds.end.x):
		for z in range(grid_bounds.position.y, grid_bounds.end.y):
			var cell = Vector2i(x, z)

			if not is_enemy_footprint_clear(cell, footprint, enemy):
				blocked_centers.append(cell)

	for cell in blocked_centers:
		astar_grid.set_point_solid(cell, true)

# Returns the AStar path between the player and a destination tile.
func get_tactical_path(cell: Vector2i) -> Array[Vector2i]:
	var player = get_tree().get_first_node_in_group("player")

	if player == null:
		return []

	var start_cell = world_to_cell(player.global_position)

	if not astar_grid.is_in_boundsv(cell):
		return []

	if astar_grid.is_point_solid(cell):
		return []

	return astar_grid.get_id_path(start_cell, cell)

# Draws a square outline around one grid tile.
func draw_tile(cell: Vector2i) -> void:
	var mesh = ImmediateMesh.new()

	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.2, 0.7, 1.0, 1.0)

	var center = cell_to_world(cell)
	var half_size = tile_size / 2.0
	var y = 0.03

	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)

	mesh.surface_add_vertex(center + Vector3(-half_size, y, -half_size))
	mesh.surface_add_vertex(center + Vector3(half_size, y, -half_size))
	mesh.surface_add_vertex(center + Vector3(half_size, y, half_size))
	mesh.surface_add_vertex(center + Vector3(-half_size, y, half_size))
	mesh.surface_add_vertex(center + Vector3(-half_size, y, -half_size))

	mesh.surface_end()

	var mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)


# Draws a grid around the player's current position.
func draw_grid(center_cell: Vector2i, radius: int) -> void:
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			var cell = center_cell + Vector2i(x, z)

			if has_floor(cell):
				if is_tile_reachable(cell):
					draw_tile(cell)

# Clears the old grid and generates a new one.
func generate_grid(center_cell: Vector2i, radius: int) -> void:
	# Remove previously generated tile outlines.
	for child in get_children():
		if child == hover_tile_mesh:
			continue

		child.queue_free()
	# Prepare AStarGrid2D before drawing reachable tiles.
	setup_astar_grid(center_cell, radius)

	# Generate the new grid.
	draw_grid(center_cell, radius)

	# Generate the new grid.
	draw_grid(center_cell, radius)

# Activates the tactical grid.
func show_grid() -> void:
	visible = true

# Hides the tactical grid.
func hide_grid() -> void:
	visible = false

# Highlights the tile currently under the mouse.
func update_hover_tile(cell: Vector2i) -> void:
	hover_tile_mesh.global_position = cell_to_world(cell) + Vector3(0, 0.04, 0)
	hover_tile_mesh.visible = true


# Hides the mouse-hover highlight.
func hide_hover_tile() -> void:
	hover_tile_mesh.visible = false

func _ready():
	visible = false
	# Create the blue mouse-hover tile.
	hover_tile_mesh = MeshInstance3D.new()

	# Create a thick blue hover-tile outline.
	var hover_root = Node3D.new()
	hover_tile_mesh.add_child(hover_root)

	var border_material = StandardMaterial3D.new()
	border_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border_material.albedo_color = Color("#168BFF")

	var border_thickness = tile_size * 0.05
	var half_size = tile_size / 2.0

# Top and bottom borders.
	for side in [-1, 1]:
		var bar = MeshInstance3D.new()
		var mesh = BoxMesh.new()
		mesh.size = Vector3(tile_size, 0.025, border_thickness)
		bar.mesh = mesh
		bar.material_override = border_material
		bar.position = Vector3(0, 0, side * half_size)
		hover_root.add_child(bar)

# Left and right borders.
	for side in [-1, 1]:
		var bar = MeshInstance3D.new()
		var mesh = BoxMesh.new()
		mesh.size = Vector3(border_thickness, 0.025, tile_size)
		bar.mesh = mesh
		bar.material_override = border_material
		bar.position = Vector3(side * half_size, 0, 0)
		hover_root.add_child(bar)

	var hover_material = StandardMaterial3D.new()
	hover_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hover_material.albedo_color = Color("#168BFF")


	add_child(hover_tile_mesh)
	hover_tile_mesh.visible = false
	
	var player = get_tree().get_first_node_in_group("player")

	if player:
		var cell = world_to_cell(player.global_position)
		print("Player Grid Position: ", cell)
		print("Player Tile Has Floor: ", has_floor(cell))
		print("Grid World Position: ", cell_to_world(cell))
		generate_grid(cell, 5)
	else:
		print("Could not find player!")
