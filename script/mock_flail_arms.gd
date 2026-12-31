extends "res://tests/screenshots/_mock_arms.gd"
## Throwaway: draws the mock ball and chain.
const IRON_D := Color("2b2a3f")
const IRON := Color("56546f")
const IRON_L := Color("8f8ca8")
const HOT := Color("ff8a3c")
const BALL := 9.5
const SPIKE := 5.0
const LINKS := 15
var under: bool = false
var trail: Array = []
var sparks: Array = []
var bangs: Array = []
var slams: Array = []
var air: Array = []
var rope_: PackedVector2Array = PackedVector2Array()
var rope_was: PackedVector2Array = PackedVector2Array()
var spin: float = 0.0
var dice := RandomNumberGenerator.new()

func mark(p: Vector2, v: Vector2, now: float) -> void:
	trail.append([p, now, v.normalized()])
	for i in 2:
		var d: Vector2 = -v.normalized().rotated(dice.randf_range(-0.9, 0.9))
		sparks.append([p + d * 7.0 + Vector2(0, 4), d * dice.randf_range(40, 130), now, dice.randf_range(0.12, 0.32)])

func bang(p: Vector2, now: float, r: float) -> void:
	bangs.append([p, now, r])

func slam(p: Vector2, now: float) -> void:
	slams.append([p, now])
	for i in 26:
		var d := Vector2.from_angle(dice.randf_range(0, TAU))
		sparks.append([p + d * 8.0, d * dice.randf_range(70, 190), now, dice.randf_range(0.15, 0.4)])

func streak(p: Vector2, now: float) -> void:
	air.append([p, now])

func _process(d: float) -> void:
	super(d)
	z_index = 60 if not under else -1

func _draw() -> void:
	if who == null:
		return
	if flat or under:
		draw_rect(Rect2(who.global_position - Vector2(900, 900), Vector2(1800, 1800)), Color(1, 0, 1))
	if kind == "" or not s.has("ball"):
		trail.clear(); sparks.clear(); bangs.clear(); slams.clear(); air.clear(); rope_.clear()
		return
	var p: Vector2 = s["ball"]
	var high: float = s["high"]
	var hot: float = s["hot"]
	var tip: Vector2 = (s["hand"] as Vector2) + (s["dir"] as Vector2) * 26.0
	if not flat:
		_floor_marks()
		draw_set_transform(p + Vector2(0, 7), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 11.0 - high * 0.05, Color(OUT, 0.6))
		draw_set_transform(Vector2.ZERO)
	var up: Vector2 = p - Vector2(0, high)
	if not flat and air.size() > 1:
		for i in range(1, air.size()):
			var a: float = 1.0 - (t - float(air[i][1])) / 0.22
			if a > 0.0 and float(air[i][1]) - float(air[i - 1][1]) < 0.05:
				quad(air[i - 1][0], air[i][0], BALL * a * 0.95, BALL * a, Color(HOT, 0.45 * a))
				quad(air[i - 1][0], air[i][0], BALL * a * 0.45, BALL * a * 0.5, Color(SPARK_L, 0.55 * a))
	_chain(tip, up)
	_haft()
	spin += (s["v"] as Vector2).x * 0.0012
	_ball(up, hot, 1.0 + high * 0.0035)
	if not flat:
		_over()

func _floor_marks() -> void:
	for i in range(1, trail.size()):
		var a: float = 1.0 - (t - float(trail[i][1])) / 1.3
		if a <= 0.0 or (trail[i][0] as Vector2).distance_to(trail[i - 1][0]) > 14.0:
			continue
		var o := Vector2(0, 5)
		quad(trail[i - 1][0] + o, trail[i][0] + o, 6.0, 6.0, Color(OUT, 0.5 * a))
		quad(trail[i - 1][0] + o, trail[i][0] + o, 2.5, 2.5, Color(OUT, 0.45 * a))
		var fresh: float = 1.0 - (t - float(trail[i][1])) / 0.35
		if fresh > 0.0:
			quad(trail[i - 1][0] + o * 0.6, trail[i][0] + o * 0.6, 7.0 * fresh, 7.0 * fresh, Color(HOT, 0.6 * fresh))
			quad(trail[i - 1][0] + o * 0.6, trail[i][0] + o * 0.6, 3.0 * fresh, 3.0 * fresh, Color(SPARK_L, 0.7 * fresh))
	for b: Array in slams:
		var u: float = (t - float(b[1])) / 1.3
		if u < 1.0:
			for i in 9:
				var d: Vector2 = Vector2.from_angle(i * TAU / 9.0 + 0.3)
				quad(b[0] + d * 4.0, b[0] + (d * (22.0 + 9.0 * float(i % 3))) * Vector2(1, 0.8), 2.0, 0.2, Color(OUT, 0.8 * (1.0 - u)))
		var r: float = (t - float(b[1])) / 0.28
		if r < 1.0:
			draw_arc(b[0], lerpf(12.0, 40.0, sqrt(r)), 0, TAU, 40, Color(BONE_L, 1.0 - r), 4.0 * (1.0 - r) + 0.5)

func _over() -> void:
	for k: Array in sparks:
		var u: float = (t - float(k[2])) / float(k[3])
		if u < 1.0 and u >= 0.0:
			var at: Vector2 = k[0] + (k[1] as Vector2) * (t - float(k[2]))
			quad(at, at + (k[1] as Vector2) * 0.035, 0.9 * (1.0 - u), 0.2, SPARK_L.lerp(HOT, u))
	for b: Array in bangs:
		var u: float = (t - float(b[1])) / 0.14
		if u < 1.0:
			star(b[0], float(b[2]) * (1.0 - u * 0.6), SPARK_L)
	for b: Array in slams:
		var u: float = (t - float(b[1])) / 0.16
		if u < 1.0:
			star(b[0], 40.0 * (1.0 - u * 0.5), SPARK_L)

func _haft() -> void:
	var h: Vector2 = s["hand"]
	var d: Vector2 = s["dir"]
	quad(h - d * 9.0, h + d * 27.0, 2.9, 2.9, OUT)
	quad(h - d * 8.0, h + d * 26.0, 2.0, 2.0, WOOD)
	quad(h - d * 8.0 + Vector2(0, -0.8), h + d * 26.0 + Vector2(0, -0.8), 0.6, 0.6, WOOD_L)
	for x: float in [-7.0, 4.0, 14.0]:
		quad(h + d * x, h + d * (x + 2.0), 2.3, 2.3, SPARK)
	quad(h + d * 22.0, h + d * 27.0, 3.4, 3.4, OUT)
	quad(h + d * 22.8, h + d * 26.2, 2.7, 2.7, BLUE)

func _chain(from: Vector2, to: Vector2) -> void:
	var pts := PackedVector2Array()
	var long: float = s["chain"]
	if long > 0.0:
		# A loose chain on the floor: points that keep their distance (for looks only).
		if rope_.size() != LINKS + 1:
			rope_.resize(LINKS + 1)
			for i in LINKS + 1:
				var u: float = float(i) / LINKS
				rope_[i] = from.lerp(to, u) + Vector2(0, 5.0 * sin(u * 9.0))
			rope_was = rope_.duplicate()
		if not flat:
			for i in LINKS + 1:
				var v: Vector2 = (rope_[i] - rope_was[i]) * 0.86
				rope_was[i] = rope_[i]
				rope_[i] += v
			for k in 24:
				rope_[0] = from
				rope_[LINKS] = to
				for i in LINKS:
					var e: Vector2 = rope_[i + 1] - rope_[i]
					var over: float = e.length() - long / LINKS
					if over > 0.0:
						rope_[i] += e.normalized() * over * 0.5
						rope_[i + 1] -= e.normalized() * over * 0.5
			rope_[0] = from
			rope_[LINKS] = to
		pts = rope_
	else:
		var bow: Vector2 = Vector2(0, -34.0) * float(s.get("arc", 0.0)) * minf(1.0, float(s["high"]) / 40.0)
		for i in LINKS + 1:
			var u: float = float(i) / LINKS
			pts.append(from.lerp(to, u) + bow * sin(PI * u))
	# even links along it
	var gone: float = 0.0
	var next: float = 1.5
	var n: int = 0
	for i in pts.size() - 1:
		var e: float = pts[i].distance_to(pts[i + 1])
		while next <= gone + e and e > 0.0:
			var c: Vector2 = pts[i].lerp(pts[i + 1], (next - gone) / e)
			var d: Vector2 = (pts[i + 1] - pts[i]).normalized()
			var w: float = 2.2 if n % 2 == 0 else 1.0
			quad(c - d * 3.1, c + d * 3.1, w + 0.9, w + 0.9, OUT)
			quad(c - d * 2.4, c + d * 2.4, w, w, IRON_L)
			if n % 2 == 0:
				quad(c - d * 1.1, c + d * 1.1, 0.8, 0.8, OUT)
			next += 5.0
			n += 1
		gone += e

func _ball(c: Vector2, hot: float, grown: float) -> void:
	var r: float = BALL * grown
	for k in 2:
		for i in 8:
			var d: Vector2 = Vector2.from_angle(spin * 8.0 + i * TAU / 8.0)
			var n: Vector2 = d.orthogonal()
			var g: float = 1.2 if k == 0 else 0.0
			var spike := PackedVector2Array([c + d * (r - 2.0) + n * (3.0 + g), c + d * (r + SPIKE * grown + g * 1.6), c + d * (r - 2.0) - n * (3.0 + g)])
			draw_colored_polygon(spike, OUT if k == 0 else BONE.lerp(SPARK_L, hot))
	draw_circle(c, r + 1.2, OUT)
	draw_circle(c, r, IRON_D.lerp(HOT, hot * 0.55))
	draw_circle(c + Vector2(-0.8, -1.0) * grown, r * 0.82, IRON.lerp(HOT, hot * 0.35))
	draw_circle(c + Vector2(-2.6, -3.0) * grown, r * 0.38, IRON_L.lerp(SPARK_L, hot * 0.6))
	for i in 5:
		var d: Vector2 = Vector2.from_angle(-spin * 8.0 + i * TAU / 5.0) * r * 0.55
		draw_circle(c + d, 1.3, OUT)
