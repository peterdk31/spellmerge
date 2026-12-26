extends Node2D
## Sketch: what leaves the wizard as he dies. `stage` 1 to 5. In the game: one batch of eyes, one shader for the light.
const PALE := Color(0.80, 0.78, 0.91)
const WHITE := Color(0.957, 0.945, 0.965)
const VIOLET := Color(0.52, 0.42, 0.95)
const INK := Color(0.06, 0.05, 0.105)
var stage: int = 0
var light: bool = false
var rng := RandomNumberGenerator.new()

func _draw() -> void:
	rng.seed = 11
	if light: _light()
	else: _things()

func _ring(at: Vector2, r: float, wide: float, c: Color) -> void:
	var line := PackedVector2Array()
	for i in 97: line.append(at + Vector2.from_angle(TAU * i / 96.0) * Vector2(r, r * 0.56))
	draw_polyline(line, c, wide)

func _light() -> void:
	var heart := Vector2(0, -48)
	if stage == 5: return
	var many: int = [0, 7, 26, 44, 16][stage]
	var far: float = [0.0, 110.0, 260.0, 430.0, 420.0][stage]
	var strong: float = [0.0, 0.16, 0.16, 0.15, 0.07][stage]
	for i in many:
		var a: float = TAU * (i + rng.randf_range(-0.35, 0.35)) / many
		if stage == 1: a = -PI / 2 + rng.randf_range(-1.2, 1.2) + (PI if i % 2 == 0 else 0.0)
		var w: float = rng.randf_range(0.018, 0.075); var l: float = far * rng.randf_range(0.45, 1.0)
		var c := VIOLET.lerp(PALE, rng.randf()); var from := heart + Vector2.from_angle(a) * 10.0
		draw_polygon(PackedVector2Array([from, heart + Vector2.from_angle(a - w) * l * Vector2(1, 0.8), heart + Vector2.from_angle(a + w) * l * Vector2(1, 0.8)]), PackedColorArray([Color(c, strong * 2.6), Color(c, 0.0), Color(c, 0.0)]))
	var core: float = [0.0, 26.0, 62.0, 120.0, 90.0][stage]
	for k in 7: draw_colored_polygon(_oval(heart, Vector2(core * (1.0 - k / 8.0), core * 1.25 * (1.0 - k / 8.0))), Color(VIOLET.lerp(WHITE, k / 7.0), [0.0, 0.07, 0.10, 0.13, 0.05][stage]))
	if stage == 3:
		for r: Array in [[150.0, 9.0, 0.28], [156.0, 2.5, 0.95], [262.0, 14.0, 0.14], [270.0, 2.0, 0.6]]: _ring(Vector2(0, 0), r[0], r[1], Color(PALE, r[2]))
	if stage == 4: _ring(Vector2.ZERO, 330.0, 3.0, Color(PALE, 0.4)); _ring(Vector2.ZERO, 322.0, 16.0, Color(VIOLET, 0.12))

func _oval(at: Vector2, r: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 40: out.append(at + Vector2.from_angle(TAU * i / 40.0) * r)
	return out

func _eyes(at: Vector2, size: float, turn: float, a: float) -> void:
	var on := Vector2.from_angle(turn)
	for side: float in [-1.0, 1.0]:
		var e: Vector2 = (at + on * side * size * 1.15).snapped(Vector2(0.5, 0.5))
		draw_colored_polygon(_oval(e, Vector2(size + 0.8, size + 0.8)), Color(INK, a)); draw_colored_polygon(_oval(e, Vector2(size, size)), Color(WHITE, a))
		if size > 1.4: draw_colored_polygon(_oval(e + Vector2(0, -size * 0.35), Vector2(size, size) * 0.42), Color(INK, a))

func _things() -> void:
	var heart := Vector2(0, -44)
	var many: int = [0, 0, 26, 190, 150, 34][stage]
	var near: float = [0.0, 0.0, 16.0, 34.0, 120.0, 90.0][stage]; var far: float = [0.0, 0.0, 105.0, 330.0, 430.0, 420.0][stage]
	for i in many:
		var u: float = (i + 0.5) / many; var r: float = lerpf(near, far, pow(u, 0.75))
		var arm: int = i % 5
		var a: float = TAU * arm / 5.0 + 1.35 * log(r / 12.0) + rng.randf_range(-0.26, 0.26)
		var at := heart + Vector2.from_angle(a) * Vector2(r, r * 0.64) + Vector2(0, -r * 0.10)
		if stage == 5: at = Vector2(rng.randf_range(-330, 250), rng.randf_range(-190, 60))
		var size: float = [0.0, 0.0, 1.5, 2.1, 1.9, 1.1][stage] * rng.randf_range(0.6, 1.35)
		if stage < 5:
			var tail := PackedVector2Array(); var fade := PackedColorArray()
			for k in 9:
				var rr: float = maxf(r - k * (3.0 + r * 0.022), 6.0); var aa: float = a - 1.35 * log(r / rr)
				tail.append(heart + Vector2.from_angle(aa) * Vector2(rr, rr * 0.64) + Vector2(0, -rr * 0.10)); fade.append(Color(VIOLET.lerp(PALE, 0.5), 0.55 * (1.0 - k / 8.0)))
			draw_polyline_colors(tail, fade, size * 1.1)
		_eyes(at, size, rng.randf_range(-0.4, 0.4), 1.0 if stage < 5 else 0.75)
	for i: int in [0, 0, 9, 34, 22, 0][stage]:
		var a: float = rng.randf() * TAU; var r: float = rng.randf_range(24.0, [0.0, 0.0, 70.0, 190.0, 260.0][stage])
		var at := heart + Vector2.from_angle(a) * Vector2(r, r * 0.8); var big: float = rng.randf_range(4.0, 13.0) * (1.0 if stage == 3 else 0.7); var turn: float = rng.randf() * TAU
		var p := PackedVector2Array([at + Vector2.from_angle(turn) * big, at + Vector2.from_angle(turn + 2.0) * big * 0.7, at + Vector2.from_angle(turn + 3.4) * big * 0.9, at + Vector2.from_angle(turn + 4.6) * big * 0.5])
		draw_colored_polygon(p, Color(0.106, 0.086, 0.18)); draw_polyline(PackedVector2Array([p[0], p[1], p[2]]), Color(PALE, 0.8), 0.9)
