extends Node2D

# -------- Road generation --------
@export var road_width := 48.0
@export var line_width := 2.0
@export var line_length := 12.0
@export var line_gap := 16.0
@export var debug_draw_graph := false

const ASPHALT := Color(0.22, 0.22, 0.24)
const ASPHALT_EDGE := Color(0.28, 0.27, 0.26)
const ROAD_LINE := Color(0.85, 0.82, 0.65, 0.6)
const CURB := Color(0.35, 0.34, 0.32)
const DEBUG_NODE_COLOR := Color(0.95, 0.4, 0.25, 0.85)
const DEBUG_EDGE_COLOR := Color(0.95, 0.6, 0.15, 0.4)

var _rng := RandomNumberGenerator.new()
var _road_segments: Array[Dictionary] = []
var _road_nodes: Array[Vector2] = []
var _world_layout: Node = null

# Call this from other scripts to check if a position is on a road.
func is_on_road(world_pos: Vector2) -> bool:
	var hw := road_width * 0.5 + 6.0
	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		if _distance_to_segment(world_pos, s, e) <= hw:
			return true
	return false

func is_near_road(world_pos: Vector2, margin: float) -> bool:
	var hw := road_width * 0.5 + margin
	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		if _distance_to_segment(world_pos, s, e) <= hw:
			return true
	return false

func _ready() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_rng.seed = seed_mgr.get_sub_seed("roads")
	_world_layout = get_parent().get_node_or_null("WorldLayout")
	_plan_roads()
	queue_redraw()

func _plan_roads() -> void:
	_road_segments.clear()
	_road_nodes.clear()

	if _world_layout and _world_layout.has_method("get_road_segments"):
		_road_segments = _world_layout.get_road_segments()
		if _world_layout.has_method("get_road_nodes"):
			_road_nodes = _world_layout.get_road_nodes()
		_road_segments = _normalize_and_merge_segments(_road_segments)
		return

	# Fallback generation if WorldLayout is unavailable.
	var h_y := _rng.randf_range(80.0, 280.0)
	var v_x := _rng.randf_range(120.0, 520.0)
	_road_segments.append({
		"start": Vector2(-2000, h_y),
		"end": Vector2(3000, h_y),
		"primary": true,
	})
	_road_segments.append({
		"start": Vector2(v_x, -2000),
		"end": Vector2(v_x, 3000),
		"primary": true,
	})
	_road_nodes = [Vector2(v_x, h_y)]
	_road_segments = _normalize_and_merge_segments(_road_segments)

func _draw() -> void:
	var hw := road_width * 0.5
	var edge := 3.0

	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		var direction := e - s
		var length := direction.length()
		if length <= 0.01:
			continue

		var tangent := direction / length
		var normal := Vector2(-tangent.y, tangent.x)
		var curb_a := s + normal * (hw + edge)
		var curb_b := e + normal * (hw + edge)
		var curb_c := e - normal * (hw + edge)
		var curb_d := s - normal * (hw + edge)
		draw_polygon(PackedVector2Array([curb_a, curb_b, curb_c, curb_d]), PackedColorArray([CURB]))

		var asphalt_a := s + normal * hw
		var asphalt_b := e + normal * hw
		var asphalt_c := e - normal * hw
		var asphalt_d := s - normal * hw
		draw_polygon(PackedVector2Array([asphalt_a, asphalt_b, asphalt_c, asphalt_d]), PackedColorArray([ASPHALT]))

		var edge_a1 := s + normal * hw
		var edge_a2 := e + normal * hw
		var edge_b1 := s - normal * hw
		var edge_b2 := e - normal * hw
		draw_line(edge_a1, edge_a2, ASPHALT_EDGE, edge)
		draw_line(edge_b1, edge_b2, ASPHALT_EDGE, edge)

		_draw_dashed_center_line(s, e, tangent)

	_draw_intersection_caps(hw, edge)

	if debug_draw_graph:
		_draw_debug_graph()

func _draw_dashed_center_line(start: Vector2, finish: Vector2, tangent: Vector2) -> void:
	var total_len := start.distance_to(finish)
	var step := line_length + line_gap
	var dist := 0.0
	while dist < total_len:
		var from := start + tangent * dist
		var to := start + tangent * minf(dist + line_length, total_len)
		draw_line(from, to, ROAD_LINE, line_width)
		dist += step

func _draw_debug_graph() -> void:
	for seg in _road_segments:
		draw_line(seg["start"], seg["end"], DEBUG_EDGE_COLOR, 2.0)
	for node in _road_nodes:
		draw_circle(node, 5.0, DEBUG_NODE_COLOR)

func _draw_intersection_caps(half_width: float, edge_width: float) -> void:
	for point in _get_junction_points():
		draw_circle(point, half_width + edge_width, CURB)
		draw_circle(point, half_width, ASPHALT)

func _get_junction_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var seen: Dictionary = {}
	var horizontal: Array[Dictionary] = []
	var vertical: Array[Dictionary] = []

	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		_add_unique_point(points, seen, s)
		_add_unique_point(points, seen, e)

		if abs(s.y - e.y) <= 0.1:
			horizontal.append(seg)
		elif abs(s.x - e.x) <= 0.1:
			vertical.append(seg)

	for h in horizontal:
		var hy: float = h["start"].y
		var hx0 := minf(h["start"].x, h["end"].x)
		var hx1 := maxf(h["start"].x, h["end"].x)
		for v in vertical:
			var vx: float = v["start"].x
			var vy0 := minf(v["start"].y, v["end"].y)
			var vy1 := maxf(v["start"].y, v["end"].y)
			if vx >= hx0 and vx <= hx1 and hy >= vy0 and hy <= vy1:
				_add_unique_point(points, seen, Vector2(vx, hy))

	return points

func _add_unique_point(points: Array[Vector2], seen: Dictionary, point: Vector2) -> void:
	var key := _point_key(point)
	if seen.has(key):
		return
	seen[key] = true
	points.append(point)

func _point_key(point: Vector2) -> String:
	return "%d:%d" % [int(round(point.x)), int(round(point.y))]

func _normalize_and_merge_segments(segments: Array[Dictionary]) -> Array[Dictionary]:
	var horizontals: Dictionary = {}
	var verticals: Dictionary = {}

	for seg in segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		var primary: bool = seg.get("primary", true)
		var dx: float = abs(s.x - e.x)
		var dy: float = abs(s.y - e.y)

		if dx >= dy:
			var y := (s.y + e.y) * 0.5
			var key := int(round(y))
			if not horizontals.has(key):
				horizontals[key] = []
			horizontals[key].append({
				"from": minf(s.x, e.x),
				"to": maxf(s.x, e.x),
				"primary": primary,
			})
		else:
			var x := (s.x + e.x) * 0.5
			var key := int(round(x))
			if not verticals.has(key):
				verticals[key] = []
			verticals[key].append({
				"from": minf(s.y, e.y),
				"to": maxf(s.y, e.y),
				"primary": primary,
			})

	var merged: Array[Dictionary] = []
	_append_merged_axis_segments(merged, horizontals, true)
	_append_merged_axis_segments(merged, verticals, false)
	return merged

func _append_merged_axis_segments(target: Array[Dictionary], axis_groups: Dictionary, horizontal: bool) -> void:
	for key in axis_groups.keys():
		var intervals: Array = axis_groups[key]
		intervals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["from"] < b["from"]
		)

		var start_pos: float = intervals[0]["from"]
		var end_pos: float = intervals[0]["to"]
		var primary: bool = intervals[0]["primary"]

		for i in range(1, intervals.size()):
			var interval: Dictionary = intervals[i]
			if interval["from"] <= end_pos + 1.0:
				end_pos = maxf(end_pos, interval["to"])
				primary = primary or interval["primary"]
			else:
				_append_axis_segment(target, int(key), start_pos, end_pos, horizontal, primary)
				start_pos = interval["from"]
				end_pos = interval["to"]
				primary = interval["primary"]

		_append_axis_segment(target, int(key), start_pos, end_pos, horizontal, primary)

func _append_axis_segment(target: Array[Dictionary], fixed_axis: int, from_pos: float, to_pos: float, horizontal: bool, primary: bool) -> void:
	if horizontal:
		target.append({
			"start": Vector2(from_pos, fixed_axis),
			"end": Vector2(to_pos, fixed_axis),
			"primary": primary,
		})
	else:
		target.append({
			"start": Vector2(fixed_axis, from_pos),
			"end": Vector2(fixed_axis, to_pos),
			"primary": primary,
		})

func _distance_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var seg := finish - start
	var seg_len_sq := seg.length_squared()
	if seg_len_sq <= 0.0001:
		return point.distance_to(start)
	var t := clampf((point - start).dot(seg) / seg_len_sq, 0.0, 1.0)
	var closest := start + seg * t
	return point.distance_to(closest)
