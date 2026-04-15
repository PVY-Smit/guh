extends Node2D

const TILE_SIZE := 32
const GRID_COLOR := Color(0.25, 0.25, 0.25)
const FILL_A := Color(0.12, 0.12, 0.14)
const FILL_B := Color(0.10, 0.10, 0.12)
const GRID_EXTENT := 100

func _draw() -> void:
	for x in range(-GRID_EXTENT, GRID_EXTENT):
		for y in range(-GRID_EXTENT, GRID_EXTENT):
			var rect := Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
			var fill := FILL_A if (x + y) % 2 == 0 else FILL_B
			draw_rect(rect, fill, true)
			draw_rect(rect, GRID_COLOR, false)
