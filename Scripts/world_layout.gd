extends Node

@export var level_bounds := Rect2(Vector2(32, 32), Vector2(576, 296))
@export var auto_bounds_from_ground := true
@export var ground_bounds_padding_tiles := 2
@export var road_grid_step := 96.0
@export var target_intersection_count := 10
@export_range(0.0, 1.0) var extra_loop_chance := 0.3
@export var extra_loop_max_distance := 220.0
@export var edge_entry_count := Vector2i(3, 6)
@export var dead_end_spur_count := Vector2i(4, 8)
@export var dead_end_spur_steps := Vector2i(1, 3)
@export var interior_region_divisions := 3
@export var zone_cell_size := Vector2(96, 96)
@export var road_influence_distance := 84.0

const ZONE_RESIDENTIAL := "residential"
const ZONE_RUIN := "ruin"
const ZONE_NATURE := "nature"

var _rng := RandomNumberGenerator.new()
var _road_nodes: Array[Vector2] = []
var _road_edges: Array[Dictionary] = []
var _zone_cells: Array[Dictionary] = []
var _node_links: Dictionary = {}
var _node_degrees: Dictionary = {}

func _ready() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_rng.seed = seed_mgr.get_sub_seed("layout")
	_sync_level_bounds_from_ground()
	_generate_layout()

func _generate_layout() -> void:
	_generate_road_graph()
	_generate_zone_cells()

func _sync_level_bounds_from_ground() -> void:
	if not auto_bounds_from_ground:
		return

	var ground := get_parent().get_node_or_null("GroundTileMap")
	if ground == null:
		return

	if ground.has_method("get_generated_bounds"):
		var generated_bounds: Rect2 = ground.get_generated_bounds()
		level_bounds = generated_bounds
		return

	var half_tiles: Variant = ground.get("map_half_size_tiles")
	if typeof(half_tiles) != TYPE_VECTOR2I:
		return

	var h: Vector2i = half_tiles
	var pad := maxi(0, ground_bounds_padding_tiles)
	var min_cell := Vector2i(-h.x - pad, -h.y - pad)
	var max_cell := Vector2i(h.x + pad, h.y + pad)
	var tile_size := Vector2(32, 32)

	# Keep bounds centered on world origin so nodes can appear across map.
	var origin := Vector2(min_cell.x * tile_size.x, min_cell.y * tile_size.y)
	var size := Vector2(
		(max_cell.x - min_cell.x + 1) * tile_size.x,
		(max_cell.y - min_cell.y + 1) * tile_size.y
	)
	level_bounds = Rect2(origin, size)

func _generate_road_graph() -> void:
	_road_nodes.clear()
	_road_edges.clear()
	_node_links.clear()
	_node_degrees.clear()

	if target_intersection_count < 4:
		target_intersection_count = 4

	# Random edge starts/ends prevent a permanent middle-origin network.
	var edge_target := mini(target_intersection_count - 1, maxi(2, _rng.randi_range(edge_entry_count.x, edge_entry_count.y)))
	var edge_attempts := 0
	while _road_nodes.size() < edge_target and edge_attempts < edge_target * 10:
		edge_attempts += 1
		_add_node_if_valid(_random_edge_point())

	# Ensure interior nodes are not center-clustered by seeding quadrants.
	_add_quadrant_seed_nodes(target_intersection_count)
	_add_distributed_interior_nodes(target_intersection_count)

	if _road_nodes.size() < 2:
		return

	_build_mst()
	_add_extra_loops()
	_add_random_spurs()

func _add_quadrant_seed_nodes(target_total: int) -> void:
	if _road_nodes.size() >= target_total:
		return

	var center := level_bounds.position + level_bounds.size * 0.5
	var quadrants: Array[Rect2] = [
		Rect2(level_bounds.position, center - level_bounds.position),
		Rect2(Vector2(center.x, level_bounds.position.y), Vector2(level_bounds.end.x - center.x, center.y - level_bounds.position.y)),
		Rect2(Vector2(level_bounds.position.x, center.y), Vector2(center.x - level_bounds.position.x, level_bounds.end.y - center.y)),
		Rect2(center, level_bounds.end - center),
	]

	_shuffle_rect_array(quadrants)
	for quad in quadrants:
		if _road_nodes.size() >= target_total:
			break
		var p := Vector2(
			_rng.randf_range(quad.position.x, quad.end.x),
			_rng.randf_range(quad.position.y, quad.end.y)
		)
		_add_node_if_valid(_snap_to_grid(p))

func _add_distributed_interior_nodes(target_total: int) -> void:
	var divisions := maxi(2, interior_region_divisions)
	var region_indices: Array[int] = []
	for idx in range(divisions * divisions):
		region_indices.append(idx)
	_shuffle_int_array(region_indices)

	# First pass: one candidate per random region so nodes are map-wide.
	for region_idx in region_indices:
		if _road_nodes.size() >= target_total:
			return
		_add_node_if_valid(_random_point_in_region(region_idx, divisions))

	# Fallback pass in case spacing rejects too many candidates.
	var attempts := 0
	while _road_nodes.size() < target_total and attempts < target_total * 40:
		attempts += 1
		_add_node_if_valid(_random_grid_point())

func _add_node_if_valid(candidate: Vector2) -> bool:
	if not level_bounds.has_point(candidate):
		return false
	for node in _road_nodes:
		if node.distance_to(candidate) < road_grid_step * 0.8:
			return false
	_road_nodes.append(candidate)
	return true

func _build_mst() -> void:
	var start_idx := _rng.randi_range(0, _road_nodes.size() - 1)
	var visited: Array[int] = [start_idx]
	while visited.size() < _road_nodes.size():
		var best_from := -1
		var best_to := -1
		var best_dist := INF

		for from_idx in visited:
			for to_idx in range(_road_nodes.size()):
				if visited.has(to_idx):
					continue
				var dist := _road_nodes[from_idx].distance_to(_road_nodes[to_idx])
				dist *= 1.0 + _rng.randf_range(-0.06, 0.12)
				# Penalize hub-like roads so the network doesn't look like
				# everything originates from one central junction.
				var degree_penalty := float(int(_node_degrees.get(from_idx, 0))) * 0.18
				dist *= 1.0 + degree_penalty
				if dist < best_dist:
					best_dist = dist
					best_from = from_idx
					best_to = to_idx

		if best_from == -1 or best_to == -1:
			break

		_connect_nodes(best_from, best_to, true)
		visited.append(best_to)

func _add_extra_loops() -> void:
	for i in range(_road_nodes.size()):
		for j in range(i + 1, _road_nodes.size()):
			var a := _road_nodes[i]
			var b := _road_nodes[j]
			var dist := a.distance_to(b)
			if dist > extra_loop_max_distance:
				continue
			if _is_node_linked(i, j):
				continue
			if _rng.randf() <= extra_loop_chance:
				_connect_nodes(i, j, false)

func _add_random_spurs() -> void:
	if _road_nodes.is_empty():
		return

	var spur_count := _rng.randi_range(dead_end_spur_count.x, dead_end_spur_count.y)
	var attempts := 0
	var created := 0

	while created < spur_count and attempts < spur_count * 8:
		attempts += 1
		var from_node: Vector2 = _road_nodes[_rng.randi_range(0, _road_nodes.size() - 1)]
		var dir := _random_cardinal_direction()
		var steps := _rng.randi_range(dead_end_spur_steps.x, dead_end_spur_steps.y)
		var target := from_node + dir * (road_grid_step * steps)
		target = _snap_to_grid(target)
		target.x = clampf(target.x, level_bounds.position.x, level_bounds.end.x)
		target.y = clampf(target.y, level_bounds.position.y, level_bounds.end.y)
		if from_node.distance_to(target) < road_grid_step * 0.6:
			continue

		var edges_before := _road_edges.size()
		_append_orthogonal_path(from_node, target, false)
		if _road_edges.size() > edges_before:
			created += 1

func _connect_nodes(a_idx: int, b_idx: int, primary: bool) -> void:
	if a_idx == b_idx:
		return
	if _is_node_linked(a_idx, b_idx):
		return
	_node_links[_node_link_key(a_idx, b_idx)] = true
	_node_degrees[a_idx] = int(_node_degrees.get(a_idx, 0)) + 1
	_node_degrees[b_idx] = int(_node_degrees.get(b_idx, 0)) + 1
	var a := _road_nodes[a_idx]
	var b := _road_nodes[b_idx]
	_append_orthogonal_path(a, b, primary)

func _is_node_linked(a_idx: int, b_idx: int) -> bool:
	return _node_links.has(_node_link_key(a_idx, b_idx))

func _node_link_key(a_idx: int, b_idx: int) -> String:
	var low := mini(a_idx, b_idx)
	var high := maxi(a_idx, b_idx)
	return "%d:%d" % [low, high]

func _append_orthogonal_path(a: Vector2, b: Vector2, primary: bool) -> void:
	var start := _snap_to_grid(a)
	var finish := _snap_to_grid(b)

	if is_equal_approx(start.x, finish.x) or is_equal_approx(start.y, finish.y):
		_append_segment_unique(start, finish, primary)
		return

	var corner_h_first := _snap_to_grid(Vector2(finish.x, start.y))
	var corner_v_first := _snap_to_grid(Vector2(start.x, finish.y))
	var use_h_first := _rng.randf() < 0.5

	var corner := corner_h_first if use_h_first else corner_v_first
	if not level_bounds.has_point(corner):
		corner = corner_v_first if use_h_first else corner_h_first

	_append_segment_unique(start, corner, primary)
	_append_segment_unique(corner, finish, primary)

func _append_segment_unique(start: Vector2, finish: Vector2, primary: bool) -> void:
	if start.distance_to(finish) <= 0.01:
		return
	for seg in _road_edges:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		if (s.is_equal_approx(start) and e.is_equal_approx(finish)) or (s.is_equal_approx(finish) and e.is_equal_approx(start)):
			return
	_road_edges.append({
		"start": start,
		"end": finish,
		"primary": primary,
	})

func _random_grid_point() -> Vector2:
	var x := _rng.randf_range(level_bounds.position.x, level_bounds.end.x)
	var y := _rng.randf_range(level_bounds.position.y, level_bounds.end.y)
	return _snap_to_grid(Vector2(x, y))

func _random_point_in_region(region_index: int, divisions: int) -> Vector2:
	var col := region_index % divisions
	var row := int(floor(float(region_index) / float(divisions)))
	var region_w := level_bounds.size.x / float(divisions)
	var region_h := level_bounds.size.y / float(divisions)

	var x0 := level_bounds.position.x + col * region_w
	var y0 := level_bounds.position.y + row * region_h
	var x1 := x0 + region_w
	var y1 := y0 + region_h

	var x := _rng.randf_range(x0, x1)
	var y := _rng.randf_range(y0, y1)
	return _snap_to_grid(Vector2(x, y))

func _random_edge_point() -> Vector2:
	var side := _rng.randi_range(0, 3)
	var point := Vector2.ZERO
	match side:
		0:
			point = Vector2(
				level_bounds.position.x,
				_snap_axis_to_grid(_rng.randf_range(level_bounds.position.y, level_bounds.end.y), level_bounds.position.y)
			)
		1:
			point = Vector2(
				level_bounds.end.x,
				_snap_axis_to_grid(_rng.randf_range(level_bounds.position.y, level_bounds.end.y), level_bounds.position.y)
			)
		2:
			point = Vector2(
				_snap_axis_to_grid(_rng.randf_range(level_bounds.position.x, level_bounds.end.x), level_bounds.position.x),
				level_bounds.position.y
			)
		_:
			point = Vector2(
				_snap_axis_to_grid(_rng.randf_range(level_bounds.position.x, level_bounds.end.x), level_bounds.position.x),
				level_bounds.end.y
			)
	return point

func _random_cardinal_direction() -> Vector2:
	match _rng.randi_range(0, 3):
		0:
			return Vector2.LEFT
		1:
			return Vector2.RIGHT
		2:
			return Vector2.UP
		_:
			return Vector2.DOWN

func _shuffle_int_array(values: Array[int]) -> void:
	for idx in range(values.size() - 1, 0, -1):
		var swap_idx := _rng.randi_range(0, idx)
		var tmp := values[idx]
		values[idx] = values[swap_idx]
		values[swap_idx] = tmp

func _shuffle_rect_array(values: Array[Rect2]) -> void:
	for idx in range(values.size() - 1, 0, -1):
		var swap_idx := _rng.randi_range(0, idx)
		var tmp := values[idx]
		values[idx] = values[swap_idx]
		values[swap_idx] = tmp

func _snap_to_grid(point: Vector2) -> Vector2:
	var x := _snap_axis_to_grid(point.x, level_bounds.position.x)
	var y := _snap_axis_to_grid(point.y, level_bounds.position.y)
	x = clampf(x, level_bounds.position.x, level_bounds.end.x)
	y = clampf(y, level_bounds.position.y, level_bounds.end.y)
	return Vector2(x, y)

func _snap_axis_to_grid(value: float, origin: float) -> float:
	return origin + roundf((value - origin) / road_grid_step) * road_grid_step

func _generate_zone_cells() -> void:
	_zone_cells.clear()
	var cols := maxi(1, ceili(level_bounds.size.x / zone_cell_size.x))
	var rows := maxi(1, ceili(level_bounds.size.y / zone_cell_size.y))

	for col in range(cols):
		for row in range(rows):
			var cell_pos := level_bounds.position + Vector2(col * zone_cell_size.x, row * zone_cell_size.y)
			var cell_size := Vector2(
				minf(zone_cell_size.x, level_bounds.end.x - cell_pos.x),
				minf(zone_cell_size.y, level_bounds.end.y - cell_pos.y)
			)
			var rect := Rect2(cell_pos, cell_size)
			var center := rect.position + rect.size * 0.5
			var dist_to_road := _distance_to_nearest_road(center)
			var roll := _rng.randf()

			var zone := ZONE_NATURE
			if dist_to_road < road_influence_distance:
				zone = ZONE_RESIDENTIAL if roll < 0.7 else ZONE_RUIN
			elif roll < 0.35:
				zone = ZONE_RUIN

			_zone_cells.append({
				"rect": rect,
				"zone": zone,
				"density": get_zone_density_multiplier(zone),
			})

func _distance_to_nearest_road(point: Vector2) -> float:
	var best := INF
	for edge in _road_edges:
		var d := _distance_to_segment(point, edge["start"], edge["end"])
		if d < best:
			best = d
	return best

func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom := ab.length_squared()
	if denom <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	var closest := a + ab * t
	return p.distance_to(closest)

func get_road_segments() -> Array[Dictionary]:
	return _road_edges.duplicate(true)

func get_road_nodes() -> Array[Vector2]:
	return _road_nodes.duplicate()

func get_zone_cells() -> Array[Dictionary]:
	return _zone_cells.duplicate(true)

func get_zone_at_world_pos(world_pos: Vector2) -> String:
	for cell in _zone_cells:
		var rect: Rect2 = cell["rect"]
		if rect.has_point(world_pos):
			return cell["zone"]
	return ZONE_NATURE

func get_zone_density_multiplier(zone: String) -> float:
	match zone:
		ZONE_RESIDENTIAL:
			return 1.1
		ZONE_RUIN:
			return 1.3
		ZONE_NATURE:
			return 0.8
		_:
			return 1.0
