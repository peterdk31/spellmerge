extends Node2D
## Throwaway: draws the six mock weapons.
const OUT := Color("14121f")
const BONE_D := Color("a39fb8")
const BONE := Color("d4d0e0")
const BONE_L := Color("f4f1ea")
const WOOD_D := Color("3d2a2e")
const WOOD := Color("7a4a35")
const WOOD_L := Color("b27a4a")
const SPARK := Color("f2c230")
const SPARK_L := Color("fff3a6")
const SPARK_D := Color("b8801f")
const BLUE := Color("3b73c9")
const BLUE_L := Color("7fb8f0")
var who: Actor = null
var kind: String = ""
var t: float = 0.0
var hides: bool = true
var s: Dictionary = {}
var flat: bool = false
var back: ColorRect = null

func _init() -> void:
	z_index = 60
	process_priority = 1000
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(_d: float) -> void:
	if who == null:
		return
	var sprite := who.get_node(^"Sprite") as CanvasItem
	sprite.visible = not hides
	for c in who.get_children():
		if c is Face:
			(c as Face).z_index = 80
			if hides and s.has("face"):
				(c as Face).position = (s["face"] as Vector2) - who.global_position
	queue_redraw()

func px(p: Vector2) -> Vector2:
	return (p * 2.0).round() * 0.5

func quad(a: Vector2, b: Vector2, wa: float, wb: float, c: Color) -> void:
	var n: Vector2 = (b - a).normalized().orthogonal()
	if a.distance_to(b) < 0.3:
		return
	draw_colored_polygon(PackedVector2Array([a + n * wa, b + n * wb, b - n * wb, a - n * wa]), c)

## A round-jointed line.
func line(pts: PackedVector2Array, w: float, c: Color, taper: float = 1.0) -> void:
	var m: int = pts.size() - 1
	for i in m:
		var wa: float = lerpf(w, w * taper, float(i) / m)
		var wb: float = lerpf(w, w * taper, float(i + 1) / m)
		quad(pts[i], pts[i + 1], wa, wb, c)
		draw_circle(pts[i + 1], wb, c)

func rope(pts: PackedVector2Array, w: float, taper: float = 0.6) -> void:
	if pts.size() < 2:
		return
	line(pts, w + 0.75, OUT, taper)
	line(pts, w, WOOD, taper)
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(p + Vector2(-0.4, -0.5))
	line(hi, w * 0.45, WOOD_L, taper)
	# plaits
	for i in range(2, pts.size() - 1, 3):
		var n: Vector2 = (pts[i + 1] - pts[i - 1]).normalized().orthogonal()
		draw_line(pts[i] - n * w * 0.8, pts[i] + n * w * 0.8, WOOD_D, 0.5)

func handle(at: Vector2, d: Vector2, back_long: float = 7.0, front: float = 5.0) -> void:
	quad(at - d * (back_long + 1.0), at + d * (front + 1.0), 2.4, 2.4, OUT)
	quad(at - d * back_long, at + d * front, 1.6, 1.6, WOOD)
	quad(at - d * 3.5, at + d * 3.5, 1.7, 1.7, SPARK)
	quad(at - d * 1.0, at + d * 1.0, 1.7, 1.7, BLUE)

## A curved single-edged blade from a guard.
func blade(at: Vector2, d: Vector2, long: float, wide: float, curve: float) -> void:
	var n: Vector2 = d.orthogonal() * signf(curve if curve != 0.0 else 1.0)
	var c: float = absf(curve)
	var o := PackedVector2Array()
	var a := PackedVector2Array()
	var steps: int = 10
	for i in steps + 1:
		var u: float = float(i) / steps
		o.append(at + d * (6.0 + u * long) - n * (c * u * u - wide))
	for i in steps + 1:
		var u: float = 1.0 - float(i) / steps
		o.append(at + d * (6.0 + u * long * (0.96 if u > 0.95 else 1.0)) - n * (c * u * u + wide))
	draw_colored_polygon(o, BONE)
	var e := o.slice(0, steps + 1)
	var sp := o.slice(steps + 1)
	line(e, 0.5, BONE_L)
	line(sp, 0.5, OUT)
	var under := PackedVector2Array()
	for p in e:
		under.append(p + n * 0.8)
	line(under, 0.4, OUT)
	quad(at - d * 7.0, at + d * 6.0, 2.4, 2.4, OUT)
	quad(at - d * 6.0, at + d * 5.0, 1.5, 1.5, BLUE)
	for i in 4:
		draw_rect(Rect2(px(at + d * (-5.0 + i * 2.6)) - Vector2(0.5, 0.5), Vector2(1, 1)), BONE)
	quad(at + d * 5.0, at + d * 7.5, 5.0, 5.0, OUT)
	quad(at + d * 5.6, at + d * 6.9, 4.2, 4.2, SPARK)

func leaf(at: Vector2, d: Vector2, long: float, wide: float) -> void:
	var n: Vector2 = d.orthogonal()
	var shape: Array[Vector2] = [Vector2(0, 0.5), Vector2(0.3, 1.0), Vector2(0.62, 0.6), Vector2(1.0, 0.0), Vector2(0.62, -0.6), Vector2(0.3, -1.0), Vector2(0, -0.5)]
	var o := PackedVector2Array()
	var p := PackedVector2Array()
	for v in shape:
		o.append(at + d * (v.x * (long + 2.5) - 1.0) + n * v.y * (wide + 1.0))
		p.append(at + d * v.x * long + n * v.y * wide)
	draw_colored_polygon(o, OUT)
	draw_colored_polygon(p, BONE)
	var up: float = 1.0 if n.y < 0.0 else -1.0
	draw_colored_polygon(PackedVector2Array([at, at + d * long, at + d * long * 0.62 + n * up * wide * 0.6, at + d * long * 0.3 + n * up * wide]), BONE_L)
	quad(at, at + d * long * 0.9, 0.5, 0.1, BONE_D)

func shaft(from: Vector2, to: Vector2, bend: float, w: float) -> void:
	var pts := PackedVector2Array()
	var n: Vector2 = (to - from).normalized().orthogonal()
	for i in 17:
		var u: float = float(i) / 16
		pts.append(from.lerp(to, u) + n * bend * sin(PI * u))
	line(pts, w + 0.75, OUT)
	line(pts, w, WOOD)
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(p + Vector2(0.0, -w * 0.5))
	line(hi, w * 0.35, WOOD_L)
	for i in range(2, 16, 3):
		quad(pts[i], pts[i + 1].lerp(pts[i], 0.6), w + 0.2, w + 0.2, SPARK)

func _draw() -> void:
	if flat:
		draw_rect(Rect2(who.global_position - Vector2(900, 900), Vector2(1800, 1800)), Color(1, 0, 1))
	if not hides and kind != "jb":
		return
	match kind:
		"ka": _ka()
		"kb": _kb()
		"ja": _ja()
		"jb": _jb()
		"wa": _wa()
		"wb": _wb()

func star(at: Vector2, r: float, c: Color) -> void:
	for i in 8:
		var d: Vector2 = Vector2.from_angle(i * TAU / 8.0 + 0.2)
		quad(at + d * r * 0.25, at + d * r * (1.0 if i % 2 == 0 else 0.6), 1.0, 0.1, c)

## A storm of straight cuts: s.cuts ([from, to, age 0..1]), s.hand, s.dir, s.tip, s.seen
func _ka() -> void:
	for c: Array in s.get("cuts", []):
		var u: float = c[2]
		var a: Vector2 = c[0]
		var b: Vector2 = c[1]
		# opens from its start, then thins from its start on
		var head: Vector2 = a.lerp(b, minf(u * 5.0, 1.0))
		var tail: Vector2 = a.lerp(b, maxf(0.0, u - 0.45) * 0.9)
		var w: float = lerpf(2.6, 0.3, u)
		var mid: Vector2 = tail.lerp(head, 0.55)
		quad(tail, mid, 0.1, w + 2.6, Color(BLUE, 0.55 * (1.0 - u)))
		quad(mid, head, w + 2.6, 0.1, Color(BLUE, 0.55 * (1.0 - u)))
		quad(tail, mid, 0.1, w + 1.0, Color(BLUE_L, 1.0 - u * 0.6))
		quad(mid, head, w + 1.0, 0.1, Color(BLUE_L, 1.0 - u * 0.6))
		quad(tail, mid, 0.1, w, BONE_L)
		quad(mid, head, w, 0.1, BONE_L)
	blade(s["hand"], s["dir"], 21.0, 1.5, 2.5)

## Drawn cut: s.draw (0..1 sheathed→crouch), s.line (0..1 life, -1 none), s.hand, s.aim, s.half, s.ahead
func _kb() -> void:
	var hand: Vector2 = s["hand"]
	var aim: Vector2 = s["aim"]
	var n: Vector2 = aim.orthogonal()
	var l: float = s["line"]
	if l >= 0.0:
		var half: float = s["half"]
		var deep: float = lerpf(9.0, 0.6, minf(l * 1.6, 1.0))
		var o := PackedVector2Array()
		var q := PackedVector2Array()
		var grown: float = half
		for i in 25:
			var u: float = -1.0 + i / 12.0
			var f: float = 1.0 - u * u
			o.append(hand + aim * (float(s["ahead"]) + 12.0 * f - 6.0) + n * u * grown)
		for k in 2:
			var pts := PackedVector2Array()
			var w: float = deep + 1.5 if k == 0 else deep
			for i in 25:
				var u: float = -1.0 + i / 12.0
				pts.append(o[i] + aim * w * 0.5 * (1.0 - u * u) + aim * 0.2)
			for i in 25:
				var j: int = 24 - i
				var u: float = -1.0 + j / 12.0
				pts.append(o[j] - aim * w * 0.5 * (1.0 - u * u) - aim * 0.2)
			var c: Color = BLUE if k == 0 else BONE_L
			c.a = clampf(2.2 - l * 2.2, 0.0, 1.0)
			draw_colored_polygon(pts, c)
		q.clear()
	var out: float = s["out"]
	if out > 0.02:
		# the blade itself, out along the cut's end
		blade(hand, s["dir"], lerpf(20.0, 46.0, out), 1.5, 5.0)
	else:
		# sheathed: a long dark scabbard at the hip, across the aim
		var d: Vector2 = s["dir"]
		var from: Vector2 = hand - d * 40.0
		quad(from - d, hand + d * 9.0, 2.6, 2.6, OUT)
		quad(from, hand - d * 0.5, 1.8, 1.8, BLUE)
		quad(from, from + d * 4.0, 1.9, 1.9, SPARK)
		quad(hand - d * 3.0, hand - d * 1.0, 3.6, 3.6, SPARK)
		quad(hand, hand + d * 8.0, 1.5, 1.5, BONE)
		quad(hand + d * 2.0, hand + d * 3.0, 1.6, 1.6, WOOD_D)
		quad(hand + d * 5.0, hand + d * 6.0, 1.6, 1.6, WOOD_D)
	if float(s.get("glint", 0.0)) > 0.0:
		star(hand - (s["dir"] as Vector2) * 1.5, 9.0 * float(s["glint"]), SPARK_L)
	for sl: Array in s.get("slits", []):
		var at: Vector2 = sl[0]
		quad(at - n * 11.0, at + n * 11.0, 0.9, 0.9, BONE_L)

## Pike: s.hand, s.dir, s.long, s.bend, s.hit
func _ja() -> void:
	var hand: Vector2 = s["hand"]
	var d: Vector2 = s["dir"]
	var to: Vector2 = hand + d * float(s["long"])
	shaft(hand - d * 26.0, to, s["bend"], 1.9)
	quad(hand - d * 30.0, hand - d * 25.0, 2.6, 2.6, OUT)
	quad(hand - d * 29.0, hand - d * 25.5, 1.8, 1.8, SPARK_D)
	quad(to - d * 4.0, to + d * 1.0, 3.6, 3.6, OUT)
	quad(to - d * 3.2, to + d * 0.4, 2.8, 2.8, BLUE)
	leaf(to, d, 24.0, 5.5)
	var h: float = s["hit"]
	if h > 0.0:
		star(to + d * 22.0, 14.0 * h, SPARK_L)

## Thrown spear: s.mode "hand"/"fly"/"stand"/"back"; s.at (point), s.dir, s.lean, s.streak
func _jb() -> void:
	if not s.has("at"):
		return
	var at: Vector2 = s["at"]
	var d: Vector2 = s["dir"]
	var k: float = s.get("streak", 0.0)
	if k > 0.0:
		var from: Vector2 = s["from"]
		var c := BLUE_L
		c.a = k
		quad(from, at, 0.2, 5.0, Color(BLUE, k))
		quad(from, at, 0.1, 2.2, Color(BONE_L, k))
	if float(s.get("stuck", 0.0)) > 0.0:
		draw_circle(at, 5.0, Color(OUT, 0.5))
	var long: float = 58.0
	shaft(at - d * (long + 14.0), at - d * 14.0, 0.0, 1.7)
	quad(at - d * 17.0, at - d * 13.0, 3.2, 3.2, OUT)
	quad(at - d * 16.2, at - d * 13.6, 2.5, 2.5, BLUE)
	leaf(at - d * 15.0, d, 16.0 if float(s.get("stuck", 0.0)) <= 0.0 else 9.0, 5.0)
	var h: float = s.get("hit", 0.0)
	if h > 0.0:
		star(at, 18.0 * h, SPARK_L)

## Noose: s.hand, s.dir, s.c, s.r, s.turn, s.snap
func _wa() -> void:
	var hand: Vector2 = s["hand"]
	var c: Vector2 = s["c"]
	var r: float = s["r"]
	var knot: Vector2 = c + (hand - c).normalized() * r
	var pts := PackedVector2Array()
	var n: Vector2 = (knot - hand).normalized().orthogonal()
	for i in 21:
		var u: float = float(i) / 20
		pts.append(hand.lerp(knot, u) + n * float(s["slack"]) * sin(PI * u) + n * 2.5 * sin(u * 9.0 + t * 9.0) * u * (1.0 - u) * 4.0 * float(s.get("wob", 1.0)))
	rope(pts, 1.6, 0.8)
	var ring := PackedVector2Array()
	var a0: float = (knot - c).angle()
	for i in 41:
		var a: float = a0 + TAU * i / 40.0
		var rr: float = r * (1.0 + 0.05 * sin(a * 3.0 + t * 7.0))
		ring.append(c + Vector2.from_angle(a) * rr)
	ring[40] = ring[0]
	if float(s.get("fill", 0.0)) > 0.0:
		draw_circle(c, r, Color(BLUE, 0.22 * float(s["fill"])))
	rope(ring, 1.8, 1.0)
	draw_circle(knot, 4.0, OUT)
	draw_circle(knot, 3.0, SPARK)
	draw_circle(knot + Vector2(-0.8, -0.8), 1.2, SPARK_L)
	handle(hand, s["dir"])
	if float(s.get("snap", 0.0)) > 0.0:
		star(c, 34.0 * float(s["snap"]), SPARK_L)

## Wave rope: s.hand, s.pts, s.hit
func _wb() -> void:
	var pts: PackedVector2Array = s["pts"]
	for g: PackedVector2Array in s.get("ghosts", []):
		line(g, 1.0, Color(BLUE_L, 0.35), 0.8)
	rope(pts, 2.3, 0.7)
	draw_circle(pts[pts.size() - 1], 3.6, OUT)
	draw_circle(pts[pts.size() - 1], 2.6, BLUE_L)
	handle(s["hand"], s["dir"])
	if float(s.get("crack", 0.0)) > 0.0:
		star(pts[pts.size() - 1], 20.0 * float(s["crack"]), SPARK_L)
