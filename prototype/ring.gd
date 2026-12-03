extends Node2D
## Throwaway prototype: one awakening ring, drawn in whole world pixels round its origin, banded in
## the coast's five colours; ring 3 throws a burst of motes off its front.
var radius: float = 100.0
var level: int = 1
var motes: int = 0
const BANDS := [Color8(255, 162, 60), Color8(255, 243, 166), Color8(238, 255, 166), Color8(196, 246, 242), Color8(224, 138, 216)]
const BASE := [Color8(224, 89, 47), Color8(242, 194, 48), Color8(180, 232, 42), Color8(79, 214, 220), Color8(160, 48, 154)]
const WHITE := Color8(244, 241, 234)

func _draw() -> void:
	var width: int = [0, 1, 2, 4][level]
	var steps: int = int(TAU * radius * 2.0)
	for k in steps:
		var a: float = k * TAU / steps
		var band: int = int((a / TAU) * 5.0) % 5
		for w in width + 1:
			var r: float = radius - w * 0.5
			var p := Vector2(cos(a), sin(a) * 0.9) * r
			var c: Color = BANDS[band] if w < width else BASE[band]
			if level == 3 and w == 0:
				c = WHITE
			draw_rect(Rect2(p.snapped(Vector2(0.5, 0.5)), Vector2(0.5, 0.5)), c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in motes:
		var a: float = rng.randf() * TAU
		var r: float = radius + rng.randf_range(-24.0, 18.0)
		var p := Vector2(cos(a), sin(a) * 0.9) * r
		var c: Color = BANDS[rng.randi() % 5] if rng.randf() < 0.8 else WHITE
		draw_rect(Rect2(p.snapped(Vector2(1, 1)), Vector2(1, 1)), c)
