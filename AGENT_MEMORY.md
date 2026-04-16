# Agent Memory

This file tracks your requests so I can keep work consistent across the project.

## User Preferences

- Keep explanations simple and practical.
- Structure/comment code so it is easy to edit later.
- Keep referring back to this file before making changes.

## What You Asked For (So Far)

1. Optimize game performance.
   - Done: `Scripts/grid_floor.gd` now draws only camera-visible tiles (plus margin), instead of a huge fixed area.
2. Make a small level from environment assets.
   - Done: `Scenes/Main.tscn` now has an `Environment` layout (walls, containers, trees, car) around spawn.
3. Improve background visuals.
   - Done: `Scripts/grid_floor.gd` now uses textured ground from `Tiles/Background_Dark-Green_TileSet.png`.
4. Comment and structure code for readability.
   - Done: `Scripts/grid_floor.gd` was refactored with clearer sections, helper methods, and comments.
5. Make level feel less generic with randomization.
   - Done: Added `Scripts/environment_generator.gd` and wired `Scenes/Main.tscn` to generate randomized walls/props each run.
6. Switch floor to a real tilemap.
   - Done: Added `Scripts/ground_tilemap.gd` and switched `Scenes/Main.tscn` to use a `TileMap` node (`GroundTileMap`) for randomized ground tiles.
7. Make world feel less generic/diagonal and more post-apocalyptic.
   - Done: Reworked `ground_tilemap.gd` to generate broken curved road bands + noisy terrain.
   - Done: Reworked `environment_generator.gd` into ruin clusters, wrecks, overgrowth, and rust poles.
8. Make tilemap "fit together" better.
   - Done: Switched to more coherent road tile coords and added neighborhood smoothing for contiguous road regions.
9. Make tilemap perfect.
   - Done: Full rewrite of `ground_tilemap.gd` with correct atlas tile picks (grass rows 0-1, dirt cols 2-3, edge transition tiles), distance-based road rendering with soft edges, wider roads, and rare worn patches in grass.

10. Roads don't look like roads — tileset doesn't have seamless road tiles.
   - Done: Removed all road generation from `ground_tilemap.gd`. Ground is now clean seamless grass. Post-apoc feel comes entirely from environment props (wrecks, barricades, overgrowth).
   - Lesson: `Background_Dark-Green_TileSet.png` tiles have individual grass borders and can't form continuous surfaces when placed together. Roads would need a separate road tileset with proper edge tiles.

11. Just draw actual roads that look like roads.
   - Done: Added `Scripts/road_renderer.gd` — draws dark asphalt rectangles with curb edges and dashed center lines directly on top of the grass. No more trying to abuse the background tileset for roads.

12. Prevent trees/props from overlapping roads, add buildings.
   - Done: `road_renderer.gd` now exposes `is_on_road()`. `environment_generator.gd` grabs the Roads node at startup and rejects any spawn position that lands on a road.
   - Done: Added building generation using destroyed walls, brick walls, boarded-up doors, and awnings from `Objects/Buildings/`. Buildings spawn as clusters of wall pieces with optional awnings on top.

13. Make grass/ground around roads look better.
   - Done: `environment_generator.gd` now scatters ground detail sprites: grass clumps (6 variants), rocks (7 variants), and mud puddles (3 variants, biased toward road edges).
   - Done: `road_renderer.gd` added `is_near_road()` so the environment generator can place puddles and detail near road edges.

14. Fix tile checkerboard — switch to chunk-based terrain.
   - Problem: Mixing tiles from different tilesets per-tile created a harsh grid because each tile has its own border that doesn't connect to the other tileset.
   - Done: `ground_tilemap.gd` now uses a chunk system (6x6 tile groups). Each chunk is entirely one tileset (green or yellow) decided by low-frequency noise. Tiles within a chunk tile seamlessly because they're all from the same atlas. Large organic biome patches instead of per-tile alternation.
   - Lesson: These tilesets only tile seamlessly with copies of themselves, never mix tilesets at the individual tile level.

15. Fix tile variant stripe pattern.
   - Problem: `_tile_hash` used multipliers that were both 1 mod 4, creating visible diagonal stripes.
   - Done: Replaced with XOR + bit-shift hash for truly random tile variant picks.

16. Add collision to environment props.
   - Done: Added `_place_solid_sprite()` — wraps sprite in a `StaticBody2D` + `CollisionShape2D` (RectangleShape2D at ~70% texture size, offset toward feet).
   - Solid (blocks player): vehicles, containers, barricades, buildings, trees, rust poles.
   - Walk-through (no collision): grass clumps, rocks, puddles, bushes.

17. Minecraft-style master seed system (roguelike, fully random).
   - Done: Created `Scripts/game_seed.gd` as a global autoload (`GameSeed`). Registered in `project.godot`.
   - Picks one random master seed per run via `randomize()` + `randi()`. Prints it to console.
   - Each system calls `get_sub_seed("name")` to derive a deterministic sub-seed unique to that system.
   - Removed all `@export var level_seed` from `ground_tilemap.gd`, `road_renderer.gd`, `environment_generator.gd`.
   - All three now read from GameSeed autoload — ground gets `"ground"`, roads get `"roads"`, environment gets `"environment"`.
   - Every run is fully random, fully deterministic from that one seed, no player input.

## Next Up (If Requested)

- Expand into a second connected area.
- Refactor/comment `Scripts/player.gd` in the same style.
- Tune random generation settings (spawn safety radius, prop counts, wall spacing).

