extends Node2D

# --- Grid and visual tuning ---
const TILE_SIZE := 32
const GRID_COLOR := Color(0.25, 0.25, 0.25)
const FILL_A := Color(0.12, 0.12, 0.14)
const FILL_B := Color(0.10, 0.10, 0.12)
const EXTRA_TILE_MARGIN := 2

# Swap this path if you want a different ground theme.
const GROUND_TILESET := preload("res://Tiles/Background_Dark-Green_TileSet.png")

# Each region is one 32x32 tile inside the background tileset.
const GROUND_REGIONS: Array[Rect2] = [
	Rect2(0, 0, TILE_SIZE, TILE_SIZE),
	Rect2(32, 0, TILE_SIZE, TILE_SIZE),
	Rect2(64, 0, TILE_SIZE, TILE_SIZE),
	Rect2(96, 0, TILE_SIZE, TILE_SIZE),
]

# Cached tile bounds to avoid redrawing when the camera has not moved to a new tile.
var _last_drawn_tile_bounds: Rect2i = Rect2i(Vector2i(999999, 999999), Vector2i.ZERO)

# Called once: force an initial draw.
func _ready() -> void:
	_queue_redraw_if_view_changed(true)

# Called every frame: redraw only if visible tile bounds changed.
func _process(_delta: float) -> void:
	_queue_redraw_if_view_changed(false)

# Draw only tiles currently visible in camera space (+ margin).
func _draw() -> void:
	var visible_tile_bounds := _get_visible_tile_bounds()

	for x in range(visible_tile_bounds.position.x, visible_tile_bounds.end.x):
		for y in range(visible_tile_bounds.position.y, visible_tile_bounds.end.y):
			var rect := Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
			if GROUND_TILESET:
				var region := _pick_ground_region(x, y)
				draw_texture_rect_region(GROUND_TILESET, rect, region)
			else:
				# Fallback if tileset is missing.
				var fill := FILL_A if (x + y) % 2 == 0 else FILL_B
				draw_rect(rect, fill, true)
			draw_rect(rect, GRID_COLOR, false)

func _queue_redraw_if_view_changed(force: bool) -> void:
	var visible_tile_bounds := _get_visible_tile_bounds()

	if force or visible_tile_bounds != _last_drawn_tile_bounds:
		_last_drawn_tile_bounds = visible_tile_bounds
		queue_redraw()

# Returns the camera-visible world rectangle in world coordinates.
func _get_visible_world_rect() -> Rect2:
	var viewport_rect := get_viewport_rect()
	var canvas_to_world := get_viewport().get_canvas_transform().affine_inverse()
	var world_top_left := canvas_to_world * viewport_rect.position
	var world_bottom_right := canvas_to_world * viewport_rect.end
	return Rect2(world_top_left, world_bottom_right - world_top_left).abs()

# Converts world position to integer tile coordinate.
func _world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / TILE_SIZE)),
		int(floor(world_pos.y / TILE_SIZE))
	)

# Computes tile bounds to draw.
# Rect2i size is set as +1 so `end` can be used as exclusive range bound.
func _get_visible_tile_bounds() -> Rect2i:
	var world_rect := _get_visible_world_rect()
	var min_tile := _world_to_tile(world_rect.position) - Vector2i(EXTRA_TILE_MARGIN, EXTRA_TILE_MARGIN)
	var max_tile := _world_to_tile(world_rect.end) + Vector2i(EXTRA_TILE_MARGIN, EXTRA_TILE_MARGIN)
	return Rect2i(min_tile, (max_tile - min_tile) + Vector2i.ONE)

# Picks a stable pseudo-random atlas tile based on tile coordinates.
func _pick_ground_region(tile_x: int, tile_y: int) -> Rect2:
	var tile_hash: int = tile_x * 92821 + tile_y * 68917
	var idx: int = abs(tile_hash % GROUND_REGIONS.size())
	return GROUND_REGIONS[idx]
