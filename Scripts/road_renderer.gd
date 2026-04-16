extends Node2D

# -------- Road generation --------
@export var road_width := 48.0
@export var line_width := 2.0
@export var line_length := 12.0
@export var line_gap := 16.0

const ASPHALT := Color(0.22, 0.22, 0.24)
const ASPHALT_EDGE := Color(0.28, 0.27, 0.26)
const ROAD_LINE := Color(0.85, 0.82, 0.65, 0.6)
const CURB := Color(0.35, 0.34, 0.32)

var _rng := RandomNumberGenerator.new()
var _road_segments: Array[Dictionary] = []

# Call this from other scripts to check if a position is on a road.
func is_on_road(world_pos: Vector2) -> bool:
	var hw := road_width * 0.5 + 6.0
	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		if seg["horizontal"]:
			if abs(world_pos.y - s.y) < hw:
				return true
		else:
			if abs(world_pos.x - s.x) < hw:
				return true
	return false

func is_near_road(world_pos: Vector2, margin: float) -> bool:
	var hw := road_width * 0.5 + margin
	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		if seg["horizontal"]:
			if abs(world_pos.y - s.y) < hw:
				return true
		else:
			if abs(world_pos.x - s.x) < hw:
				return true
	return false

func _ready() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_rng.seed = seed_mgr.get_sub_seed("roads")

	_plan_roads()
	queue_redraw()

func _plan_roads() -> void:
	_road_segments.clear()

	# One main horizontal road.
	var h_y := _rng.randf_range(80.0, 280.0)
	_road_segments.append({
		"start": Vector2(-2000, h_y),
		"end": Vector2(3000, h_y),
		"horizontal": true,
	})

	# One main vertical road that crosses the horizontal one.
	var v_x := _rng.randf_range(120.0, 520.0)
	_road_segments.append({
		"start": Vector2(v_x, -2000),
		"end": Vector2(v_x, 3000),
		"horizontal": false,
	})

	# Optionally a second horizontal side road.
	if _rng.randf() < 0.6:
		var h2_y := h_y + _rng.randf_range(160.0, 280.0)
		_road_segments.append({
			"start": Vector2(-2000, h2_y),
			"end": Vector2(3000, h2_y),
			"horizontal": true,
		})

	# Optionally a second vertical side road.
	if _rng.randf() < 0.5:
		var v2_x := v_x + _rng.randf_range(180.0, 320.0)
		_road_segments.append({
			"start": Vector2(v2_x, -2000),
			"end": Vector2(v2_x, 3000),
			"horizontal": false,
		})

func _draw() -> void:
	var hw := road_width * 0.5
	var edge := 3.0

	for seg in _road_segments:
		var s: Vector2 = seg["start"]
		var e: Vector2 = seg["end"]
		var is_h: bool = seg["horizontal"]

		if is_h:
			# Curb edges.
			draw_rect(Rect2(s.x, s.y - hw - edge, e.x - s.x, road_width + edge * 2), CURB)
			# Asphalt fill.
			draw_rect(Rect2(s.x, s.y - hw, e.x - s.x, road_width), ASPHALT)
			# Worn edges.
			draw_rect(Rect2(s.x, s.y - hw, e.x - s.x, edge), ASPHALT_EDGE)
			draw_rect(Rect2(s.x, s.y + hw - edge, e.x - s.x, edge), ASPHALT_EDGE)
			# Dashed center line.
			_draw_dashed_line_h(s.y, s.x, e.x)
		else:
			draw_rect(Rect2(s.x - hw - edge, s.y, road_width + edge * 2, e.y - s.y), CURB)
			draw_rect(Rect2(s.x - hw, s.y, road_width, e.y - s.y), ASPHALT)
			draw_rect(Rect2(s.x - hw, s.y, edge, e.y - s.y), ASPHALT_EDGE)
			draw_rect(Rect2(s.x + hw - edge, s.y, edge, e.y - s.y), ASPHALT_EDGE)
			_draw_dashed_line_v(s.x, s.y, e.y)

func _draw_dashed_line_h(center_y: float, from_x: float, to_x: float) -> void:
	var x := from_x
	while x < to_x:
		draw_rect(
			Rect2(x, center_y - line_width * 0.5, line_length, line_width),
			ROAD_LINE
		)
		x += line_length + line_gap

func _draw_dashed_line_v(center_x: float, from_y: float, to_y: float) -> void:
	var y := from_y
	while y < to_y:
		draw_rect(
			Rect2(center_x - line_width * 0.5, y, line_width, line_length),
			ROAD_LINE
		)
		y += line_length + line_gap
