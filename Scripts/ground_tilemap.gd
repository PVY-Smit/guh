extends TileMap

# Chunk-based ground with smoothed edges.
# 1) Noise assigns each tile a biome (green or yellow).
# 2) Multiple smoothing passes force each tile to match the majority
#    of its neighbors, eliminating isolated tiles that would create
#    visible seams between tilesets.

@export var map_half_size_tiles := Vector2i(90, 90)
@export var boundary_extension_tiles := Vector2i(72, 72)
@export var smooth_passes := 4
@export_range(0.0, 1.0) var zone_blend_strength := 0.25
@export var grass_variant_columns := 2
@export var grass_variant_rows := 2

const TILE_SIZE := Vector2i(32, 32)
const GREEN_TEXTURE := preload(
	"res://Tiles/Background_Dark-Green_TileSet.png"
)
const YELLOW_TEXTURE := preload(
	"res://Tiles/Background_Bleak-Yellow_TileSet.png"
)

const GREEN_SRC := 0
const YELLOW_SRC := 1

var _runtime_seed := 0
var _biome_noise := FastNoiseLite.new()
var _world_layout: Node = null
var _tile_variants: Array[Vector2i] = []

func _ready() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_runtime_seed = seed_mgr.get_sub_seed("ground")
	_world_layout = get_parent().get_node_or_null("WorldLayout")

	_setup_noise()
	_build_runtime_tileset()
	_fill_ground()

func _setup_noise() -> void:
	_biome_noise.seed = _runtime_seed
	_biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome_noise.frequency = 0.006
	_biome_noise.fractal_octaves = 2

func _build_runtime_tileset() -> void:
	_build_tile_variant_pool()

	var ts := TileSet.new()

	var green_atlas := TileSetAtlasSource.new()
	green_atlas.texture = GREEN_TEXTURE
	green_atlas.texture_region_size = TILE_SIZE
	for coord in _tile_variants:
		green_atlas.create_tile(coord)
	ts.add_source(green_atlas, GREEN_SRC)

	var yellow_atlas := TileSetAtlasSource.new()
	yellow_atlas.texture = YELLOW_TEXTURE
	yellow_atlas.texture_region_size = TILE_SIZE
	for coord in _tile_variants:
		yellow_atlas.create_tile(coord)
	ts.add_source(yellow_atlas, YELLOW_SRC)

	tile_set = ts

func _build_tile_variant_pool() -> void:
	_tile_variants.clear()

	var green_size := GREEN_TEXTURE.get_size()
	var yellow_size := YELLOW_TEXTURE.get_size()
	var atlas_cols := mini(
		int(floor(green_size.x / TILE_SIZE.x)),
		int(floor(yellow_size.x / TILE_SIZE.x))
	)
	var atlas_rows := mini(
		grass_variant_rows,
		mini(
			int(floor(green_size.y / TILE_SIZE.y)),
			int(floor(yellow_size.y / TILE_SIZE.y))
		)
	)
	var cols := mini(grass_variant_columns, atlas_cols)
	var rows := maxi(1, atlas_rows)

	# Restrict to known grass-only top-left region of the atlas.
	for y in range(rows):
		for x in range(cols):
			_tile_variants.append(Vector2i(x, y))

	# Guaranteed fallback if textures are unexpectedly tiny.
	if _tile_variants.is_empty():
		_tile_variants = [
			Vector2i(0, 0),
			Vector2i(1, 0),
			Vector2i(0, 1),
			Vector2i(1, 1),
		]

func _fill_ground() -> void:
	clear()

	var half := _effective_half_size_tiles()
	var min_x := -half.x
	var max_x := half.x
	var min_y := -half.y
	var max_y := half.y
	var width := max_x - min_x + 1
	var height := max_y - min_y + 1

	# Step 1: Initial biome assignment from noise.
	var biome_grid: Array[int] = []
	biome_grid.resize(width * height)

	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var world_x := float(x * TILE_SIZE.x)
			var world_y := float(y * TILE_SIZE.y)
			var world_pos := Vector2(world_x, world_y)
			var noise_val := _biome_noise.get_noise_2d(world_x, world_y)
			noise_val += _get_zone_bias(world_pos) * zone_blend_strength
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
			var atlas_coord := _tile_variants[_tile_hash(cell) % _tile_variants.size()]
			set_cell(0, cell, source_id, atlas_coord)

func get_generated_bounds() -> Rect2:
	var half := _effective_half_size_tiles()
	var min_cell := Vector2i(-half.x, -half.y)
	var size_tiles := Vector2i(half.x * 2 + 1, half.y * 2 + 1)
	return Rect2(
		Vector2(min_cell.x * TILE_SIZE.x, min_cell.y * TILE_SIZE.y),
		Vector2(size_tiles.x * TILE_SIZE.x, size_tiles.y * TILE_SIZE.y)
	)

func _effective_half_size_tiles() -> Vector2i:
	return Vector2i(
		maxi(1, map_half_size_tiles.x + boundary_extension_tiles.x),
		maxi(1, map_half_size_tiles.y + boundary_extension_tiles.y)
	)

func _tile_hash(cell: Vector2i) -> int:
	# String hash avoids arithmetic aliasing patterns that can appear
	# as vertical/horizontal bands in small tile variant sets.
	var key := "%d:%d:%d" % [cell.x, cell.y, _runtime_seed]
	return abs(key.hash())

func _get_zone_bias(world_pos: Vector2) -> float:
	if _world_layout == null or not _world_layout.has_method("get_zone_at_world_pos"):
		return 0.0

	var zone: String = _world_layout.get_zone_at_world_pos(world_pos)
	match zone:
		"nature":
			return 0.35
		"residential":
			return -0.05
		"ruin":
			return -0.25
		_:
			return 0.0
