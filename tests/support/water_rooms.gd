extends RefCounted
## Still water and ice laid into a test's room grid (open-world OW5), for the kernels' byte-for-byte
## tests (`test_body_walk.gd`, `test_body_move.gd`, `test_grid_rays.gd`, `test_ai_ways_native.gd`):
## a few pools seeded by their own dice (so the rooms' other rolls stay as they were), half of them
## frozen from a touch and stepped so some cells are ice, some still freezing and some open water.


## Lay `pools` pools in `grid` over `area`, seeded by `seed`, and freeze some of them.
static func wet(grid: RoomGrid, area: Rect2, seed: int, pools: int = 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var touches: PackedVector2Array = PackedVector2Array()
	for pool in pools:
		var at := area.position + Vector2(rng.randf_range(0.0, area.size.x), rng.randf_range(0.0, area.size.y))
		grid.add_water(Rect2(at, Vector2(rng.randf_range(8.0, 80.0), rng.randf_range(8.0, 80.0))))
		if pool % 2 == 0:
			touches.append(at + Vector2(rng.randf_range(0.0, 24.0), rng.randf_range(0.0, 24.0)))
	for touch in touches:
		grid.freeze(touch, rng.randf_range(8.0, 32.0))
	for _i in rng.randi_range(0, 20):
		grid.step_ice(1.0 / 60.0)
