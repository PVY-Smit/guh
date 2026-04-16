extends TileMap

# Chunk-based ground with smoothed edges.
# 1) Noise assigns each tile a biome (green or yellow).
# 2) Multiple smoothing passes force each tile to match the majority
#    of its neighbors, eliminating isolated tiles that would create
#    visible seams between tilesets.

@export var map_half_size_tiles := Vector2i(90, 90)
@export var smooth_passes := 4

const TILE_SIZE := Vector2i(32, 32)
const GREEN_TEXTURE := preload(
	"res://Tiles/Background_Dark-Green_TileSet.png"
)
const YELLOW_TEXTURE := preload(
	"res://Tiles/Background_Bleak-Yellow_TileSet.png"
)

const GREEN_SRC := 0
const YELLOW_SRC := 1

const GRASS_TILES: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(1, 1),
]

var _runtime_seed := 0
var _biome_noise := FastNoiseLite.new()

func _ready() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_runtime_seed = seed_mgr.get_sub_seed("ground")

	_setup_noise()
	_build_runtime_tileset()
	_fill_ground()

func _setup_noise() -> void:
	_biome_noise.seed = _runtime_seed
	_biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome_noise.frequency = 0.006
	_biome_noise.fractal_octaves = 2

func _build_runtime_tileset() -> void:
	var ts := TileSet.new()

	var green_atlas := TileSetAtlasSource.new()
	green_atlas.texture = GREEN_TEXTURE
	green_atlas.texture_region_size = TILE_SIZE
	for coord in GRASS_TILES:
		green_atlas.create_tile(coord)
	ts.add_source(green_atlas, GREEN_SRC)

	var yellow_atlas := TileSetAtlasSource.new()
	yellow_atlas.texture = YELLOW_TEXTURE
	yellow_atlas.texture_region_size = TILE_SIZE
	for coord in GRASS_TILES:
		yellow_atlas.create_tile(coord)
	ts.add_source(yellow_atlas, YELLOW_SRC)

	tile_set = ts

func _fill_ground() -> void:
	clear()

	var min_x := -map_half_size_tiles.x
	var max_x := map_half_size_tiles.x
	var min_y := -map_half_size_tiles.y
	var max_y := map_half_size_tiles.y
	var width := max_x - min_x + 1
	var height := max_y - min_y + 1

	# Step 1: Initial biome assignment from noise.
	var biome_grid: Array[int] = []
	biome_grid.resize(width * height)

	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var world_x := float(x * TILE_SIZE.x)
			var world_y := float(y * TILE_SIZE.y)
			var noise_val := _biome_noise.get_noise_2d(world_x, world_y)
			var idx := (x - min_x) * height + (y - min_y)
			biome_grid[idx] = GREEN_SRC if noise_val >= 0.0 else YELLOW_SRC

	# Step 2: Smooth — each tile adopts the majority of its 3x3 neighborhood.
	# This kills isolated tiles so biome borders are always clean clusters.
	for pass_idx in range(smooth_passes):
		var next_grid: Array[int] = []
		next_grid.resize(width * height)

		for x in range(min_x, max_x + 1):
			for y in range(min_y, max_y + 1):
				var green_count := 0
				var total := 0
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var nx := x + dx
						var ny := y + dy
						if nx < min_x or nx > max_x or ny < min_y or ny > max_y:
							continue
						var ni := (nx - min_x) * height + (ny - min_y)
						if biome_grid[ni] == GREEN_SRC:
							green_count += 1
						total += 1

				var idx := (x - min_x) * height + (y - min_y)
				# Majority wins. Tie goes to current value.
				if green_count * 2 > total:
					next_grid[idx] = GREEN_SRC
				elif green_count * 2 < total:
					next_grid[idx] = YELLOW_SRC
				else:
					next_grid[idx] = biome_grid[idx]

		biome_grid = next_grid

	# Step 3: Place tiles.
	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var cell := Vector2i(x, y)
			var idx := (x - min_x) * height + (y - min_y)
			var source_id: int = biome_grid[idx]
			var atlas_coord := GRASS_TILES[_tile_hash(cell) % GRASS_TILES.size()]
			set_cell(0, cell, source_id, atlas_coord)

func _tile_hash(cell: Vector2i) -> int:
	# Nonlinear mix so tile variants don't form visible stripes.
	var h: int = cell.x * 374761393 ^ cell.y * 668265263 ^ _runtime_seed
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return abs(h)
