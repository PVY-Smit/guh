extends Node2D

# -------- Post-apocalyptic generation tuning --------
@export var level_bounds := Rect2(Vector2(32, 32), Vector2(576, 296))
@export var player_spawn := Vector2(320, 180)
@export var safe_radius_around_spawn := 110.0
@export var min_prop_spacing := 54.0

@export var ruin_cluster_count := Vector2i(2, 4)
@export var loose_wreck_count := Vector2i(3, 6)
@export var overgrowth_tree_count := Vector2i(8, 14)
@export var overgrowth_bush_count := Vector2i(10, 18)
@export var rust_pole_count := Vector2i(6, 12)
@export var building_count := Vector2i(2, 4)
@export var rock_count := Vector2i(10, 20)
@export var grass_clump_count := Vector2i(18, 30)
@export var puddle_count := Vector2i(4, 8)

const BARRICADE_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Buildable/Reinforced/Reinforced_wooden-wall_Horizontal.png"),
	preload("res://Objects/Buildable/Reinforced/Reinforced_wooden-wall_Gate_Vertical.png"),
]

const CONTAINER_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Container/Container_3_Gray_Horizontal.png"),
	preload("res://Objects/Container/Container_4_Gray_Horizontal_Overgrown_Dark-Green.png"),
	preload("res://Objects/Container/Container_11_Green_Horizontal.png"),
	preload("res://Objects/Container/Container_8_Red_Horizontal_Overgrown_Dark-Green.png"),
]

const VEHICLE_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Vehicles/Rust/Car_4_Rust/Car_4_Rust_Orange.png"),
	preload("res://Objects/Vehicles/Rust/Car_6_Rust_Scrap/Car_6_Rust_Red_Scrap.png"),
	preload("res://Objects/Vehicles/Rust/Car_6_Rust_Scrap/Car_6_Rust_Green_Scrap.png"),
	preload("res://Objects/Vehicles/Rust/Car_3_Rust_Van/Car_3_Rust_Blue_Van.png"),
	preload("res://Objects/Vehicles/Rust/Car_8_Rust_Bus/Car_8_Rust_Yellow_Bus.png"),
]

const TREE_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Nature/Dark-Green/Tree_1_Spruce_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Tree_2_Spruce-Sparse_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Tree_3_Normal_Dark-Green.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Tree_4_Dry_Green.png"),
]

const BUSH_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Nature/Dark-Green/Bush_1_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Bush_2_Dark-Green.png"),
]

const POLE_TEXTURE := preload("res://Objects/Buildings/Door_5_Rusty_Metal.png")

const BUILDING_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Buildings/Destroyed-wall_corner.png"),
	preload("res://Objects/Buildings/Destroyed-wall_not-corner.png"),
	preload("res://Objects/Buildings/Brick-wall_1_Lying.png"),
	preload("res://Objects/Buildings/Brick-wall_2_Lying.png"),
	preload("res://Objects/Buildings/Door_3_Boarded-up_Beige.png"),
	preload("res://Objects/Buildings/Door_6_Boarded-up_Metal.png"),
]

const BUILDING_AWNINGS: Array[Texture2D] = [
	preload("res://Objects/Buildings/Awning_blue_1.png"),
	preload("res://Objects/Buildings/Awning_orange_2.png"),
]

const ROCK_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_1.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_2.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_3.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_4.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_5.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_6.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Rocks/Rock_7.png"),
]

const GRASS_CLUMP_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Nature/Dark-Green/Grass_1_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Grass_2_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Grass_3_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Grass_4_Dark-Green.png"),
	preload("res://Objects/Nature/Dark-Green/Grass_5_Dark-Green.png"),
	preload("res://Objects/Nature/Bleak-Yellow/Grass_3_Bleak-Yellow.png"),
]

const PUDDLE_TEXTURES: Array[Texture2D] = [
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Puddles-And-Water-Anim/Puddle_On-Mud_3.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Puddles-And-Water-Anim/Puddle_On-Mud_4.png"),
	preload("res://Objects/Nature/Flowers_Mashrooms_Other-nature-stuff/Puddles-And-Water-Anim/Puddle_On-Mud_5.png"),
]

var _rng := RandomNumberGenerator.new()
var _placed_positions: Array[Vector2] = []
var _cluster_centers: Array[Vector2] = []
var _runtime_seed := 0
var _road_renderer: Node = null

@onready var _generated_root: Node2D = Node2D.new()

func _ready() -> void:
	_road_renderer = get_parent().get_node_or_null("Roads")
	_setup_rng()
	_setup_generated_root()
	_generate_level()

func _setup_rng() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_runtime_seed = seed_mgr.get_sub_seed("environment")
	_rng.seed = _runtime_seed

func _setup_generated_root() -> void:
	_generated_root.name = "Generated"
	add_child(_generated_root)

func _generate_level() -> void:
	_placed_positions.clear()
	_cluster_centers.clear()
	_generate_ground_detail()
	_generate_buildings()
	_generate_ruin_clusters()
	_generate_loose_wrecks()
	_generate_overgrowth()
	_generate_rust_poles()

func _generate_ground_detail() -> void:
	# Grass clumps break up the flat ground texture.
	var clump_total := _rng.randi_range(grass_clump_count.x, grass_clump_count.y)
	for idx in range(clump_total):
		var pos := _pick_ground_position(16.0)
		if pos == Vector2.ZERO:
			continue
		var tex := GRASS_CLUMP_TEXTURES[
			_rng.randi_range(0, GRASS_CLUMP_TEXTURES.size() - 1)
		]
		var sprite := _place_sprite(tex, pos, "GrassClump_%d" % idx)
		sprite.scale = Vector2.ONE * _rng.randf_range(0.7, 1.1)
		sprite.rotation = _rng.randf_range(-0.2, 0.2)
		sprite.z_index = -1

	# Rocks scattered everywhere for ground variety.
	var rock_total := _rng.randi_range(rock_count.x, rock_count.y)
	for idx in range(rock_total):
		var pos := _pick_ground_position(20.0)
		if pos == Vector2.ZERO:
			continue
		var tex := ROCK_TEXTURES[_rng.randi_range(0, ROCK_TEXTURES.size() - 1)]
		var sprite := _place_sprite(tex, pos, "Rock_%d" % idx)
		sprite.scale = Vector2.ONE * _rng.randf_range(0.6, 1.0)
		sprite.rotation = _rng.randf_range(0.0, TAU)
		sprite.z_index = -1

	# Mud puddles, biased toward road edges.
	var puddle_total := _rng.randi_range(puddle_count.x, puddle_count.y)
	for idx in range(puddle_total):
		var pos := _pick_roadside_position(30.0, 60.0)
		if pos == Vector2.ZERO:
			pos = _pick_ground_position(30.0)
		if pos == Vector2.ZERO:
			continue
		var tex := PUDDLE_TEXTURES[
			_rng.randi_range(0, PUDDLE_TEXTURES.size() - 1)
		]
		var sprite := _place_sprite(tex, pos, "Puddle_%d" % idx)
		sprite.scale = Vector2.ONE * _rng.randf_range(0.8, 1.2)
		sprite.z_index = -1

func _generate_buildings() -> void:
	var total := _rng.randi_range(building_count.x, building_count.y)
	for idx in range(total):
		var pos := _pick_spawn_safe_position(80.0)
		if pos == Vector2.ZERO:
			continue

		# Place a cluster of wall pieces + door to form a ruined building footprint.
		_placed_positions.append(pos)
		var wall_count := _rng.randi_range(3, 5)
		for wall_idx in range(wall_count):
			var offset := Vector2(
				_rng.randf_range(-28.0, 28.0),
				_rng.randf_range(-20.0, 20.0)
			)
			var wall_pos := pos + offset
			var tex := BUILDING_TEXTURES[_rng.randi_range(0, BUILDING_TEXTURES.size() - 1)]
			_place_solid_sprite(tex, wall_pos, "Building%d_wall%d" % [idx, wall_idx])
			_placed_positions.append(wall_pos)

		# Awning on top of some buildings.
		if _rng.randf() < 0.5:
			var awning_pos := pos + Vector2(_rng.randf_range(-12.0, 12.0), -18.0)
			var awning_tex := BUILDING_AWNINGS[_rng.randi_range(0, BUILDING_AWNINGS.size() - 1)]
			_place_sprite(awning_tex, awning_pos, "Building%d_awning" % idx)

func _generate_ruin_clusters() -> void:
	var cluster_total := _rng.randi_range(ruin_cluster_count.x, ruin_cluster_count.y)
	for cluster_idx in range(cluster_total):
		var center := _pick_spawn_safe_position(80.0)
		if center == Vector2.ZERO:
			continue

		_cluster_centers.append(center)
		_placed_positions.append(center)

		_place_cluster_objects(
			center,
			VEHICLE_TEXTURES,
			_rng.randi_range(1, 2),
			"ClusterVehicle%d_" % cluster_idx,
			62.0
		)
		_place_cluster_objects(
			center,
			CONTAINER_TEXTURES,
			_rng.randi_range(2, 4),
			"ClusterContainer%d_" % cluster_idx,
			54.0
		)
		_place_cluster_objects(
			center,
			BARRICADE_TEXTURES,
			_rng.randi_range(2, 4),
			"ClusterBarricade%d_" % cluster_idx,
			68.0
		)

func _generate_loose_wrecks() -> void:
	var wreck_total := _rng.randi_range(loose_wreck_count.x, loose_wreck_count.y)
	for idx in range(wreck_total):
		var pos := _pick_spawn_safe_position(40.0)
		if pos == Vector2.ZERO:
			continue

		var texture := VEHICLE_TEXTURES[_rng.randi_range(0, VEHICLE_TEXTURES.size() - 1)]
		_place_solid_sprite(texture, pos, "LooseWreck_%d" % idx)
		_placed_positions.append(pos)

func _generate_overgrowth() -> void:
	_scatter_solid_nature(
		TREE_TEXTURES,
		overgrowth_tree_count,
		"Tree",
		50.0
	)
	_scatter_nature(
		BUSH_TEXTURES,
		overgrowth_bush_count,
		"Bush",
		0.85,
		1.05,
		0.15,
		35.0
	)

func _generate_rust_poles() -> void:
	var pole_total := _rng.randi_range(rust_pole_count.x, rust_pole_count.y)
	for idx in range(pole_total):
		var pos := _pick_spawn_safe_position(24.0)
		if pos == Vector2.ZERO:
			continue

		_place_solid_sprite(POLE_TEXTURE, pos, "RustPole_%d" % idx, 0.5)
		_placed_positions.append(pos)

func _place_cluster_objects(
	center: Vector2,
	textures: Array[Texture2D],
	count: int,
	prefix: String,
	radius: float
) -> void:
	for obj_idx in range(count):
		var angle := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(radius * 0.45, radius)
		var pos := center + Vector2(cos(angle), sin(angle)) * dist
		if not _is_position_valid(pos, 40.0):
			continue

		var tex := textures[_rng.randi_range(0, textures.size() - 1)]
		_place_solid_sprite(tex, pos, "%s%d" % [prefix, obj_idx])
		_placed_positions.append(pos)

func _scatter_solid_nature(
	textures: Array[Texture2D],
	count_range: Vector2i,
	prefix: String,
	required_spacing: float
) -> void:
	var target_count := _rng.randi_range(count_range.x, count_range.y)
	for idx in range(target_count):
		var pos := _pick_spawn_safe_position(required_spacing)
		if pos == Vector2.ZERO:
			continue

		var tex := textures[_rng.randi_range(0, textures.size() - 1)]
		_place_solid_sprite(tex, pos, "%s_%d" % [prefix, idx], 0.35)
		_placed_positions.append(pos)

func _scatter_nature(
	textures: Array[Texture2D],
	count_range: Vector2i,
	prefix: String,
	min_scale: float,
	max_scale: float,
	max_rotation: float,
	required_spacing: float
) -> void:
	var target_count := _rng.randi_range(count_range.x, count_range.y)
	for idx in range(target_count):
		var pos := _pick_spawn_safe_position(required_spacing)
		if pos == Vector2.ZERO:
			continue

		var tex := textures[_rng.randi_range(0, textures.size() - 1)]
		var sprite := _place_sprite(tex, pos, "%s_%d" % [prefix, idx])
		sprite.scale = Vector2.ONE * _rng.randf_range(min_scale, max_scale)
		sprite.rotation = _rng.randf_range(-max_rotation, max_rotation)
		_placed_positions.append(pos)

# Picks a position anywhere on grass (not on roads, not too close to spawn).
func _pick_ground_position(spacing: float) -> Vector2:
	for _attempt_idx in range(40):
		var pos := Vector2(
			_rng.randf_range(
				level_bounds.position.x, level_bounds.end.x
			),
			_rng.randf_range(
				level_bounds.position.y, level_bounds.end.y
			)
		)
		if _road_renderer and _road_renderer.is_on_road(pos):
			continue
		if pos.distance_to(player_spawn) < safe_radius_around_spawn * 0.5:
			continue
		var too_close := false
		for placed in _placed_positions:
			if pos.distance_to(placed) < spacing:
				too_close = true
				break
		if not too_close:
			_placed_positions.append(pos)
			return pos
	return Vector2.ZERO

# Picks a position near (but not on) a road — for puddles and roadside litter.
func _pick_roadside_position(spacing: float, margin: float) -> Vector2:
	if not _road_renderer:
		return Vector2.ZERO
	for _attempt_idx in range(40):
		var pos := Vector2(
			_rng.randf_range(
				level_bounds.position.x, level_bounds.end.x
			),
			_rng.randf_range(
				level_bounds.position.y, level_bounds.end.y
			)
		)
		if _road_renderer.is_on_road(pos):
			continue
		if not _road_renderer.is_near_road(pos, margin):
			continue
		if pos.distance_to(player_spawn) < safe_radius_around_spawn * 0.5:
			continue
		var too_close := false
		for placed in _placed_positions:
			if pos.distance_to(placed) < spacing:
				too_close = true
				break
		if not too_close:
			_placed_positions.append(pos)
			return pos
	return Vector2.ZERO

func _pick_spawn_safe_position(required_spacing: float) -> Vector2:
	for _attempt_idx in range(60):
		var pos := Vector2(
			_rng.randf_range(level_bounds.position.x + 20.0, level_bounds.end.x - 20.0),
			_rng.randf_range(level_bounds.position.y + 20.0, level_bounds.end.y - 20.0)
		)
		if _is_position_valid(pos, required_spacing):
			return pos
	return Vector2.ZERO

func _is_position_valid(world_pos: Vector2, spacing: float) -> bool:
	if world_pos.distance_to(player_spawn) < safe_radius_around_spawn:
		return false

	if _road_renderer and _road_renderer.is_on_road(world_pos):
		return false

	for placed in _placed_positions:
		if world_pos.distance_to(placed) < max(spacing, min_prop_spacing):
			return false

	return true

func _place_sprite(texture: Texture2D, world_pos: Vector2, name_prefix: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = "%s_%d" % [name_prefix, _generated_root.get_child_count()]
	sprite.texture = texture
	sprite.position = world_pos
	sprite.z_index = int(round(world_pos.y))
	_generated_root.add_child(sprite)
	return sprite

# Same as _place_sprite but wraps in a StaticBody2D so the player
# can't walk through it. Collision box is ~70% of texture size.
func _place_solid_sprite(
	texture: Texture2D,
	world_pos: Vector2,
	name_prefix: String,
	collision_scale := 0.7
) -> Sprite2D:
	var body := StaticBody2D.new()
	body.name = "%s_%d" % [name_prefix, _generated_root.get_child_count()]
	body.position = world_pos
	body.z_index = int(round(world_pos.y))

	var sprite := Sprite2D.new()
	sprite.texture = texture
	body.add_child(sprite)

	var shape := RectangleShape2D.new()
	var tex_size := texture.get_size()
	shape.size = tex_size * collision_scale
	var col := CollisionShape2D.new()
	col.shape = shape
	# Offset collision toward bottom half (feet level).
	col.position.y = tex_size.y * 0.15
	body.add_child(col)

	_generated_root.add_child(body)
	return sprite
