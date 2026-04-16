extends Node2D

# -------- World generation tuning --------
@export var level_bounds := Rect2(Vector2(32, 32), Vector2(576, 296))
@export var auto_bounds_from_world := true
@export var player_spawn := Vector2(320, 180)
@export var safe_radius_around_spawn := 110.0
@export var min_prop_spacing := 54.0
@export_range(0.1, 0.8) var open_space_ratio := 0.35
@export var roadside_inner_margin := 18.0
@export var roadside_outer_margin := 70.0
@export var zone_fallback_size := Vector2(96, 96)

@export var ruin_cluster_count := Vector2i(2, 4)
@export var loose_wreck_count := Vector2i(3, 6)
@export var overgrowth_tree_count := Vector2i(8, 14)
@export var overgrowth_bush_count := Vector2i(10, 18)
@export var rust_pole_count := Vector2i(6, 12)
@export var building_count := Vector2i(2, 4)
@export var rock_count := Vector2i(10, 20)
@export var grass_clump_count := Vector2i(18, 30)
@export var puddle_count := Vector2i(4, 8)

# Guardrails and diagnostics.
@export var max_solid_props := 110
@export var max_decor_props := 220
@export var max_attempts_per_zone := 48
@export var spatial_bucket_size := 64.0
@export var debug_print_generation_stats := true
@export var debug_draw_generation_overlay := false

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
var _runtime_seed := 0
var _road_renderer: Node = null
var _world_layout: Node = null

var _placed_positions: Array[Vector2] = []
var _cluster_centers: Array[Vector2] = []
var _zone_entries: Array[Dictionary] = []
var _zone_occupancy: Dictionary = {}
var _spatial_buckets: Dictionary = {}
var _failed_hotspots: Array[Vector2] = []
var _solid_count := 0
var _decor_count := 0
var _generation_ms := 0

@onready var _generated_root: Node2D = Node2D.new()

func _ready() -> void:
	_world_layout = get_parent().get_node_or_null("WorldLayout")
	_road_renderer = get_parent().get_node_or_null("Roads")
	_sync_level_bounds()
	_setup_rng()
	_setup_generated_root()
	_generate_level()
	if debug_draw_generation_overlay:
		queue_redraw()

func _sync_level_bounds() -> void:
	if not auto_bounds_from_world:
		return

	if _world_layout and _world_layout.get("level_bounds") != null:
		level_bounds = _world_layout.level_bounds
		return

	var ground := get_parent().get_node_or_null("GroundTileMap")
	if ground and ground.has_method("get_generated_bounds"):
		var generated_bounds: Rect2 = ground.get_generated_bounds()
		level_bounds = generated_bounds

func _setup_rng() -> void:
	var seed_mgr := get_node("/root/GameSeed")
	_runtime_seed = seed_mgr.get_sub_seed("environment")
	_rng.seed = _runtime_seed

func _setup_generated_root() -> void:
	_generated_root.name = "Generated"
	add_child(_generated_root)

func _clear_generated_root() -> void:
	for child in _generated_root.get_children():
		child.queue_free()

func _generate_level() -> void:
	var start_ms := Time.get_ticks_msec()
	_clear_generated_root()

	_placed_positions.clear()
	_cluster_centers.clear()
	_zone_occupancy.clear()
	_spatial_buckets.clear()
	_failed_hotspots.clear()
	_solid_count = 0
	_decor_count = 0
	_zone_entries = _build_zone_entries()

	_generate_ground_detail()
	_generate_buildings()
	_generate_ruin_clusters()
	_generate_loose_wrecks()
	_generate_overgrowth()
	_generate_rust_poles()

	_generation_ms = Time.get_ticks_msec() - start_ms
	if debug_print_generation_stats:
		print("[Environment] seed=%d, zones=%d, decor=%d, solid=%d, gen_ms=%d" % [
			_runtime_seed,
			_zone_entries.size(),
			_decor_count,
			_solid_count,
			_generation_ms,
		])

func _build_zone_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _world_layout and _world_layout.has_method("get_zone_cells"):
		entries = _world_layout.get_zone_cells()
	else:
		var cols := maxi(1, ceili(level_bounds.size.x / zone_fallback_size.x))
		var rows := maxi(1, ceili(level_bounds.size.y / zone_fallback_size.y))
		for col in range(cols):
			for row in range(rows):
				var pos := level_bounds.position + Vector2(col * zone_fallback_size.x, row * zone_fallback_size.y)
				var size := Vector2(
					minf(zone_fallback_size.x, level_bounds.end.x - pos.x),
					minf(zone_fallback_size.y, level_bounds.end.y - pos.y)
				)
				entries.append({
					"rect": Rect2(pos, size),
					"zone": "nature",
					"density": 1.0,
				})

	for idx in range(entries.size()):
		_zone_occupancy[idx] = 0
	return entries

func _generate_ground_detail() -> void:
	var clump_total := _rng.randi_range(grass_clump_count.x, grass_clump_count.y)
	_spawn_quota_category(clump_total, GRASS_CLUMP_TEXTURES, {
		"name": "GrassClump",
		"spacing": 16.0,
		"solid": false,
		"road_mode": "offroad",
		"zones": ["nature", "residential", "ruin"],
		"scale_min": 0.7,
		"scale_max": 1.1,
		"rotation_max": 0.2,
		"z_offset": -1,
		"collision_scale": 0.0,
	})

	var rock_total := _rng.randi_range(rock_count.x, rock_count.y)
	_spawn_quota_category(rock_total, ROCK_TEXTURES, {
		"name": "Rock",
		"spacing": 20.0,
		"solid": false,
		"road_mode": "offroad",
		"zones": ["nature", "ruin"],
		"scale_min": 0.6,
		"scale_max": 1.0,
		"rotation_max": TAU,
		"z_offset": -1,
		"collision_scale": 0.0,
	})

	var puddle_total := _rng.randi_range(puddle_count.x, puddle_count.y)
	_spawn_quota_category(puddle_total, PUDDLE_TEXTURES, {
		"name": "Puddle",
		"spacing": 30.0,
		"solid": false,
		"road_mode": "roadside",
		"zones": ["residential", "ruin"],
		"scale_min": 0.8,
		"scale_max": 1.2,
		"rotation_max": 0.0,
		"z_offset": -1,
		"collision_scale": 0.0,
	})

func _generate_buildings() -> void:
	var total := _rng.randi_range(building_count.x, building_count.y)
	var center_quotas := _build_zone_quotas(total, ["residential", "ruin"], 0.2, 80.0)

	for zone_idx in center_quotas.keys():
		var quota: int = center_quotas[zone_idx]
		for idx in range(quota):
			var center := _pick_position_in_zone(zone_idx, 80.0, "offroad")
			if center == Vector2.ZERO:
				continue

			_cluster_centers.append(center)
			_register_placement(center)

			var wall_count := _rng.randi_range(3, 5)
			for wall_idx in range(wall_count):
				if _solid_count >= max_solid_props:
					break
				var offset := Vector2(
					_rng.randf_range(-28.0, 28.0),
					_rng.randf_range(-20.0, 20.0)
				)
				var wall_pos := center + offset
				if not _is_position_valid(wall_pos, 42.0, "offroad"):
					continue
				var tex := BUILDING_TEXTURES[_rng.randi_range(0, BUILDING_TEXTURES.size() - 1)]
				_place_solid_sprite(tex, wall_pos, "Building%d_wall%d" % [idx, wall_idx])
				_register_placement(wall_pos)

			if _rng.randf() < 0.55 and _decor_count < max_decor_props:
				var awning_pos := center + Vector2(_rng.randf_range(-12.0, 12.0), -18.0)
				if _is_position_valid(awning_pos, 18.0, "offroad"):
					var awning_tex := BUILDING_AWNINGS[_rng.randi_range(0, BUILDING_AWNINGS.size() - 1)]
					var awning := _place_sprite(awning_tex, awning_pos, "Building%d_awning" % idx)
					if awning:
						awning.z_index = int(round(awning_pos.y)) + 1
						_register_placement(awning_pos)

func _generate_ruin_clusters() -> void:
	var cluster_total := _rng.randi_range(ruin_cluster_count.x, ruin_cluster_count.y)
	var center_quotas := _build_zone_quotas(cluster_total, ["ruin", "residential"], 0.35, 78.0)

	for zone_idx in center_quotas.keys():
		var quota: int = center_quotas[zone_idx]
		for cluster_idx in range(quota):
			var center := _pick_position_in_zone(zone_idx, 78.0, "offroad")
			if center == Vector2.ZERO:
				continue

			_cluster_centers.append(center)
			_register_placement(center)

			_place_cluster_objects(center, VEHICLE_TEXTURES, _rng.randi_range(1, 2), "ClusterVehicle%d_" % cluster_idx, 62.0)
			_place_cluster_objects(center, CONTAINER_TEXTURES, _rng.randi_range(2, 4), "ClusterContainer%d_" % cluster_idx, 54.0)
			_place_cluster_objects(center, BARRICADE_TEXTURES, _rng.randi_range(2, 4), "ClusterBarricade%d_" % cluster_idx, 68.0)

func _generate_loose_wrecks() -> void:
	var total := _rng.randi_range(loose_wreck_count.x, loose_wreck_count.y)
	_spawn_quota_category(total, VEHICLE_TEXTURES, {
		"name": "LooseWreck",
		"spacing": 40.0,
		"solid": true,
		"road_mode": "offroad",
		"zones": ["ruin", "residential"],
		"scale_min": 1.0,
		"scale_max": 1.0,
		"rotation_max": 0.0,
		"z_offset": 0,
		"collision_scale": 0.7,
	})

func _generate_overgrowth() -> void:
	var tree_total := _rng.randi_range(overgrowth_tree_count.x, overgrowth_tree_count.y)
	_spawn_quota_category(tree_total, TREE_TEXTURES, {
		"name": "Tree",
		"spacing": 50.0,
		"solid": true,
		"road_mode": "offroad",
		"zones": ["nature", "ruin"],
		"scale_min": 1.0,
		"scale_max": 1.0,
		"rotation_max": 0.0,
		"z_offset": 0,
		"collision_scale": 0.35,
	})

	var bush_total := _rng.randi_range(overgrowth_bush_count.x, overgrowth_bush_count.y)
	_spawn_quota_category(bush_total, BUSH_TEXTURES, {
		"name": "Bush",
		"spacing": 35.0,
		"solid": false,
		"road_mode": "offroad",
		"zones": ["nature", "residential"],
		"use_zone_quotas": false,
		"use_global_min": false,
		"scale_min": 0.85,
		"scale_max": 1.05,
		"rotation_max": 0.15,
		"z_offset": 0,
		"collision_scale": 0.0,
	})

func _generate_rust_poles() -> void:
	var total := _rng.randi_range(rust_pole_count.x, rust_pole_count.y)
	_spawn_quota_category(total, [POLE_TEXTURE], {
		"name": "RustPole",
		"spacing": 24.0,
		"solid": true,
		"road_mode": "roadside",
		"zones": ["residential", "ruin"],
		"scale_min": 1.0,
		"scale_max": 1.0,
		"rotation_max": 0.0,
		"z_offset": 0,
		"collision_scale": 0.5,
	})

func _spawn_quota_category(total: int, textures: Array, profile: Dictionary) -> void:
	if total <= 0 or textures.is_empty():
		return

	var allowed_zones: Array = profile.get("zones", [])
	var spacing: float = maxf(profile.get("spacing", min_prop_spacing), min_prop_spacing * 0.45)
	var road_mode: String = profile.get("road_mode", "offroad")
	var use_zone_quotas: bool = profile.get("use_zone_quotas", true)
	var use_global_min: bool = profile.get("use_global_min", true)
	var quotas := _build_zone_quotas(total, allowed_zones, _road_weight_for_mode(road_mode), spacing)

	if use_zone_quotas:
		for zone_idx in quotas.keys():
			var quota: int = quotas[zone_idx]
			for local_idx in range(quota):
				var pos := _pick_position_in_zone(zone_idx, spacing, road_mode, use_global_min)
				if pos == Vector2.ZERO:
					continue
				_spawn_profile_item(textures, profile, pos, local_idx)
	else:
		for local_idx in range(total):
			var pos := _pick_position_random(allowed_zones, spacing, road_mode, use_global_min)
			if pos == Vector2.ZERO:
				continue
			_spawn_profile_item(textures, profile, pos, local_idx)

func _spawn_profile_item(textures: Array, profile: Dictionary, pos: Vector2, local_idx: int) -> void:
	var tex: Texture2D = textures[_rng.randi_range(0, textures.size() - 1)]
	var item_name := "%s_%d" % [profile.get("name", "Item"), local_idx]
	var is_solid: bool = profile.get("solid", false)
	var rotation_max: float = profile.get("rotation_max", 0.0)
	var scale_min: float = profile.get("scale_min", 1.0)
	var scale_max: float = profile.get("scale_max", 1.0)
	var z_offset: int = profile.get("z_offset", 0)

	if is_solid:
		var solid := _place_solid_sprite(tex, pos, item_name, profile.get("collision_scale", 0.7))
		if solid:
			solid.rotation = _rng.randf_range(-rotation_max, rotation_max)
			solid.scale = Vector2.ONE * _rng.randf_range(scale_min, scale_max)
			solid.z_index += z_offset
			_register_placement(pos)
	else:
		var sprite := _place_sprite(tex, pos, item_name)
		if sprite:
			sprite.rotation = _rng.randf_range(-rotation_max, rotation_max)
			sprite.scale = Vector2.ONE * _rng.randf_range(scale_min, scale_max)
			sprite.z_index += z_offset
			_register_placement(pos)

func _build_zone_quotas(total: int, allowed_zones: Array, road_bias: float, spacing: float) -> Dictionary:
	var quotas: Dictionary = {}
	if _zone_entries.is_empty() or total <= 0:
		return quotas

	var weights: Array[float] = []
	var total_weight := 0.0
	for idx in range(_zone_entries.size()):
		var entry := _zone_entries[idx]
		var zone: String = entry.get("zone", "nature")
		var density: float = entry.get("density", 1.0)
		var rect: Rect2 = entry["rect"]
		var center := rect.position + rect.size * 0.5

		var allowed := allowed_zones.is_empty() or allowed_zones.has(zone)
		var weight := density if allowed else density * 0.12
		var near := _is_position_roadside(center)
		if road_bias > 0.01 and near:
			weight *= 1.0 + road_bias
		elif road_bias < -0.01 and near:
			weight *= maxf(0.15, 1.0 + road_bias)

		var cap := _zone_capacity_for_spacing(rect, spacing)
		var remaining := cap - int(_zone_occupancy.get(idx, 0))
		if remaining <= 0:
			weight = 0.0

		weights.append(weight)
		total_weight += weight

	if total_weight <= 0.0:
		return quotas

	var assigned := 0
	var remainders: Array[Dictionary] = []
	for idx in range(weights.size()):
		var raw := (weights[idx] / total_weight) * total
		var base := int(floor(raw))
		if base > 0:
			quotas[idx] = base
			assigned += base
		remainders.append({
			"idx": idx,
			"score": raw - floor(raw),
		})

	remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["score"] > b["score"]
	)

	var left := total - assigned
	for rem in remainders:
		if left <= 0:
			break
		if weights[rem["idx"]] <= 0.0:
			continue
		quotas[rem["idx"]] = int(quotas.get(rem["idx"], 0)) + 1
		left -= 1

	return quotas

func _road_weight_for_mode(road_mode: String) -> float:
	match road_mode:
		"roadside":
			return 0.45
		"offroad":
			return -0.35
		_:
			return 0.0

func _zone_capacity_for_spacing(rect: Rect2, spacing: float) -> int:
	var usable := maxf(0.08, 1.0 - open_space_ratio)
	var area_per_item := maxf(16.0, spacing * spacing)
	return maxi(1, int(floor((rect.size.x * rect.size.y * usable) / area_per_item)))

func _pick_position_in_zone(zone_idx: int, spacing: float, road_mode: String, use_global_min := true) -> Vector2:
	if zone_idx < 0 or zone_idx >= _zone_entries.size():
		return Vector2.ZERO
	var rect: Rect2 = _zone_entries[zone_idx]["rect"]
	var attempts := 0
	while attempts < max_attempts_per_zone:
		attempts += 1
		var pos := Vector2(
			_rng.randf_range(rect.position.x + 6.0, rect.end.x - 6.0),
			_rng.randf_range(rect.position.y + 6.0, rect.end.y - 6.0)
		)
		if _is_position_valid(pos, spacing, road_mode, use_global_min):
			var cap := _zone_capacity_for_spacing(rect, spacing)
			var occupancy := int(_zone_occupancy.get(zone_idx, 0))
			if occupancy >= cap:
				break
			_zone_occupancy[zone_idx] = occupancy + 1
			return pos
		if _failed_hotspots.size() < 180:
			_failed_hotspots.append(pos)
	return Vector2.ZERO

func _pick_position_across_zones(allowed_zones: Array, spacing: float, road_mode: String, use_global_min := true) -> Vector2:
	if _zone_entries.is_empty():
		return Vector2.ZERO

	var candidate_indices: Array[int] = []
	for idx in range(_zone_entries.size()):
		var zone_name: String = _zone_entries[idx].get("zone", "nature")
		if allowed_zones.is_empty() or allowed_zones.has(zone_name):
			candidate_indices.append(idx)

	if candidate_indices.is_empty():
		return Vector2.ZERO

	for _attempt_idx in range(max_attempts_per_zone * 2):
		var zone_idx := candidate_indices[_rng.randi_range(0, candidate_indices.size() - 1)]
		var pos := _pick_position_in_zone(zone_idx, spacing, road_mode, use_global_min)
		if pos != Vector2.ZERO:
			return pos
	return Vector2.ZERO

func _pick_position_random(allowed_zones: Array, spacing: float, road_mode: String, use_global_min := true) -> Vector2:
	for _attempt_idx in range(max_attempts_per_zone * 3):
		var pos := Vector2(
			_rng.randf_range(level_bounds.position.x + 6.0, level_bounds.end.x - 6.0),
			_rng.randf_range(level_bounds.position.y + 6.0, level_bounds.end.y - 6.0)
		)

		if not allowed_zones.is_empty():
			var zone := _get_zone_at_world_pos(pos)
			if not allowed_zones.has(zone):
				continue

		if _is_position_valid(pos, spacing, road_mode, use_global_min):
			return pos

		if _failed_hotspots.size() < 180:
			_failed_hotspots.append(pos)

	return Vector2.ZERO

func _get_zone_at_world_pos(world_pos: Vector2) -> String:
	if _world_layout and _world_layout.has_method("get_zone_at_world_pos"):
		return _world_layout.get_zone_at_world_pos(world_pos)

	for entry in _zone_entries:
		var rect: Rect2 = entry["rect"]
		if rect.has_point(world_pos):
			return entry.get("zone", "nature")
	return "nature"

func _is_position_valid(world_pos: Vector2, spacing: float, road_mode: String, use_global_min := true) -> bool:
	if not level_bounds.has_point(world_pos):
		return false
	if world_pos.distance_to(player_spawn) < safe_radius_around_spawn:
		return false
	var effective_spacing := maxf(spacing, min_prop_spacing) if use_global_min else spacing
	if _is_too_close_to_existing(world_pos, effective_spacing):
		return false

	match road_mode:
		"roadside":
			if _is_position_on_road(world_pos):
				return false
			if not _is_position_roadside(world_pos):
				return false
		"offroad":
			if _is_position_on_road(world_pos):
				return false
			if _is_position_too_near_road(world_pos):
				return false
		_:
			if _is_position_on_road(world_pos):
				return false

	return true

func _is_position_on_road(world_pos: Vector2) -> bool:
	return _road_renderer != null and _road_renderer.is_on_road(world_pos)

func _is_position_roadside(world_pos: Vector2) -> bool:
	return _road_renderer != null and _road_renderer.is_near_road(world_pos, roadside_outer_margin) and not _road_renderer.is_near_road(world_pos, roadside_inner_margin)

func _is_position_too_near_road(world_pos: Vector2) -> bool:
	return _road_renderer != null and _road_renderer.is_near_road(world_pos, roadside_inner_margin)

func _place_cluster_objects(
	center: Vector2,
	textures: Array[Texture2D],
	count: int,
	prefix: String,
	radius: float
) -> void:
	for obj_idx in range(count):
		if _solid_count >= max_solid_props:
			return
		var angle := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(radius * 0.45, radius)
		var pos := center + Vector2(cos(angle), sin(angle)) * dist
		if not _is_position_valid(pos, 40.0, "offroad"):
			continue
		var tex := textures[_rng.randi_range(0, textures.size() - 1)]
		var sprite := _place_solid_sprite(tex, pos, "%s%d" % [prefix, obj_idx])
		if sprite:
			_register_placement(pos)

func _register_placement(world_pos: Vector2) -> void:
	_placed_positions.append(world_pos)
	var key := _bucket_key(world_pos)
	if not _spatial_buckets.has(key):
		_spatial_buckets[key] = []
	_spatial_buckets[key].append(world_pos)

func _bucket_key(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		floori(world_pos.x / spatial_bucket_size),
		floori(world_pos.y / spatial_bucket_size)
	)

func _is_too_close_to_existing(world_pos: Vector2, spacing: float) -> bool:
	var bucket := _bucket_key(world_pos)
	var radius_cells := maxi(1, ceili(spacing / spatial_bucket_size))
	for dx in range(-radius_cells, radius_cells + 1):
		for dy in range(-radius_cells, radius_cells + 1):
			var key := Vector2i(bucket.x + dx, bucket.y + dy)
			if not _spatial_buckets.has(key):
				continue
			var pts: Array = _spatial_buckets[key]
			for existing in pts:
				if world_pos.distance_to(existing) < spacing:
					return true
	return false

func _place_sprite(texture: Texture2D, world_pos: Vector2, name_prefix: String) -> Sprite2D:
	if _decor_count >= max_decor_props:
		return null
	var sprite := Sprite2D.new()
	sprite.name = "%s_%d" % [name_prefix, _generated_root.get_child_count()]
	sprite.texture = texture
	sprite.position = world_pos
	sprite.z_index = int(round(world_pos.y))
	_generated_root.add_child(sprite)
	_decor_count += 1
	return sprite

func _place_solid_sprite(
	texture: Texture2D,
	world_pos: Vector2,
	name_prefix: String,
	collision_scale := 0.7
) -> Sprite2D:
	if _solid_count >= max_solid_props:
		return null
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
	col.position.y = tex_size.y * 0.15
	body.add_child(col)

	_generated_root.add_child(body)
	_solid_count += 1
	return sprite

func _draw() -> void:
	if not debug_draw_generation_overlay:
		return

	for entry in _zone_entries:
		var rect: Rect2 = entry["rect"]
		var zone: String = entry.get("zone", "nature")
		var color := Color(0.25, 0.7, 0.4, 0.45)
		if zone == "residential":
			color = Color(0.35, 0.55, 0.95, 0.45)
		elif zone == "ruin":
			color = Color(0.85, 0.45, 0.35, 0.45)
		draw_rect(rect, color, false, 1.2)

	for hotspot in _failed_hotspots:
		draw_circle(hotspot, 3.0, Color(0.95, 0.1, 0.15, 0.55))
