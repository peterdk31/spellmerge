extends "res://tests/support/screenshot.gd"
## Throwaway: films today's weapon and the six mock moves in a real room.
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const MITE := preload("res://content/enemies/crypt_mite/crypt_mite.tres")
const Arms := preload("res://tests/screenshots/_mock_arms.gd")
const CELL := 32.0
const DT := 1.0 / 60.0
var wizard: Actor
var spells: Node
var combat: Node
var input: Node
var at: Vector2
var foes: Array[Actor] = []
var arms: Arms
var walk: float = 18.0
var step_every: int = 2
var held: Dictionary = {}
var hero: Vector2

func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	input = root.get_node("PlayerInput")
	spells = root.get_node("Spells")
	combat = root.get_node("Combat")
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	wizard = flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		if str(layer.get_path()).contains("Hud"):
			(layer as CanvasLayer).visible = false
	for node: Node in root.find_children("*", "Actor", true, false):
		var o := node as Actor
		if o != wizard and o.data is EnemyBase:
			o.set_place(wizard.place() + Vector2(-900, -900))
			var mind: Node = o.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
	arms = Arms.new()
	arms.hides = false
	arms.who = wizard
	root.add_child(arms)
	if OS.get_environment("PROBE") != "":
		await settle(30)
		save(await grab(), "mock_probe")
		print("wizard ", wizard.place(), " hand ", wizard.hand_offset if "hand_offset" in wizard else "?")
		return
	at = Vector2(float(OS.get_environment("AX")), float(OS.get_environment("AY")))
	step_every = int(OS.get_environment("EVERY")) if OS.get_environment("EVERY") != "" else 2
	for clip in OS.get_environment("CLIPS").split(","):
		await film(clip)

func clean() -> void:
	for f in foes:
		if is_instance_valid(f):
			f.queue_free()
	foes.clear()

func put(kind: Resource, off: Vector2) -> void:
	var f := kind.get("scene").instantiate() as Actor
	f.data = kind
	var mind: Node = f.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(f)
	f.set_place(at + off)
	foes.append(f)

func lay(weapon: String) -> void:
	var set_: Array = {
		"k": [[HUSK, 62, -4], [MITE, 74, 26], [HUSK, 84, -34], [MITE, 98, 4], [HUSK, 100, 38], [MITE, 118, -20]],
		"d": [[HUSK, 6, 18], [MITE, 34, 4], [HUSK, 66, 12], [HUSK, 104, 20], [MITE, 128, 6], [HUSK, 158, 14], [MITE, 186, 4], [HUSK, 208, 18]],
		"j": [[HUSK, 118, 2], [HUSK, 150, -12], [HUSK, 184, 8], [MITE, 160, 32], [MITE, 142, -40], [HUSK, 205, -26]],
		"w": [[HUSK, 116, -20], [MITE, 104, -3], [HUSK, 150, -30], [MITE, 172, -10], [HUSK, 130, 34], [HUSK, 160, 28]],
	}[weapon]
	for r: Array in set_:
		put(r[0], Vector2(r[1], r[2]))

func alive(f: Variant) -> bool:
	return is_instance_valid(f) and not (f as Actor).health.is_depleted()

func hurt(f: Actor, amount: float, dir: Vector2, push: float) -> void:
	combat.call("hit", wizard.id, f, amount, dir, push)

func body(f: Actor) -> Vector2:
	return f.place() + Vector2(0, -8)

func film(clip: String) -> void:
	clean()
	held.clear()
	var weapon: String = "d" if clip == "kb" else clip.substr(0, 1)
	_hit_at.clear()
	var today: bool = clip.ends_with("0")
	arms.kind = clip
	arms.s = {}
	arms.t = 0.0
	arms.hides = false
	hero = at + ({"d": Vector2(104, -38), "jb": Vector2(0, 20)}.get(clip if clip == "jb" else weapon, Vector2.ZERO) as Vector2)
	var aim: Vector2 = Vector2.DOWN if weapon == "d" else Vector2.RIGHT
	wizard.set_place(hero)
	input.call("send_virtual_aim", 0, aim)
	if today:
		var cards: Array[StringName] = [{"k": &"katana", "d": &"katana", "j": &"javelin", "w": &"whip"}[weapon]]
		spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	lay(weapon)
	await settle(75)
	lay_back(weapon)
	var dur: float = {"k": 2.4, "d": 2.4, "j": 2.8, "w": 2.6}[weapon]
	var n: int = roundi(dur * 60.0)
	var next_cast: float = 0.3
	var speed: float = {"k": 14.0, "d": 9.0, "j": 20.0, "w": 12.0}[weapon]
	for i in n:
		var t: float = i * DT
		arms.t = t
		for f in foes:
			if alive(f) and not held.has(f):
				var to: Vector2 = hero - f.place()
				if to.length() > 24.0 and (combat.call("knockback_of", f) as Vector2).length() < 5.0:
					f.set_place(f.place() + to.normalized() * speed * DT)
		if today:
			if clip == "j0":
				hero = at + Vector2(minf(t * 34.0, 60.0), 0)
			if clip == "k0":
				hero = at + Vector2(minf(t * 22.0, 30.0), 0)
			wizard.set_place(hero)
			if t >= next_cast:
				spells.call("cast_staff", wizard.id, 3, wizard.global_position, aim, 100.0)
				next_cast += {"k": 0.42, "d": 0.42, "j": 0.72, "w": 0.78}[weapon]
		else:
			call("_move_" + clip, t)
			wizard.set_place(hero)
		await physics_frame
		if i % step_every == 0:
			var img: Image = await grab()
			var crop: Image = crop_round(img, on_screen(at + Vector2(104, -10)), Vector2i(140, 62))
			crop.save_png("%s/mock_%s_%03d.png" % [SHOTS_DIR, clip, i / step_every])
			var flat_at: int = {"ka": 58, "ja": 60, "wa": 54, "kb": 30, "jb": 102, "wb": 82}.get(clip, -1)
			if flat_at == i:
				crop.save_png("%s/mock_full_%s.png" % [SHOTS_DIR, clip])
				arms.flat = true
				await process_frame
				img = await grab()
				crop_round(img, on_screen(at + Vector2(104, -10)), Vector2i(140, 62)).save_png("%s/mock_flat_%s.png" % [SHOTS_DIR, clip])
				arms.flat = false
	print("CLIP ", clip, " ", n)
	arms.hides = false
	(wizard.get_node(^"Sprite") as CanvasItem).visible = true

func lay_back(weapon: String) -> void:
	for f in foes:
		if is_instance_valid(f):
			f.queue_free()
	foes.clear()
	lay(weapon)
	await settle(0)
	for f in foes:
		f.spawn_left = 0.0

func hand() -> Vector2:
	return hero + Vector2(0, -10)

func face(p: Vector2) -> void:
	arms.s["face"] = p

var _hit_at: Dictionary = {}

func ready_to_hit(f: Actor, t: float, gap: float) -> bool:
	if t - float(_hit_at.get(f, -9.0)) < gap:
		return false
	_hit_at[f] = t
	return true

# --- Katana A: endless weave -------------------------------------------------
func _move_ka(t: float) -> void:
	arms.hides = true
	hero = at + Vector2(minf(t, 2.1) * 34.0, sin(t * 2.6) * 16.0)
	var c: Vector2 = hand() + Vector2(36, 0)
	var on: bool = t > 0.12 and t < 2.2
	var rate: float = 10.0
	var n: int = int((t - 0.12) * rate)
	var cuts: Array = []
	if t > 0.12:
		for k in range(maxi(0, n - 5), n + 1):
			var born: float = 0.12 + k / rate
			if born > 2.2:
				continue
			var age: float = t - born
			if age >= 0.0 and age < 0.44:
				cuts.append(_cut(k, c) + [age / 0.44])
	arms.s["cuts"] = cuts
	arms.s["hand"] = hand()
	if on and not cuts.is_empty():
		var last: Array = _cut(n, c)
		var u: float = clampf((t - 0.12 - n / rate) * rate * 1.6, 0.0, 1.0)
		var p: Vector2 = (last[0] as Vector2).lerp(last[1], u)
		arms.s["tip"] = p
		arms.s["seen"] = 1.0
		arms.s["dir"] = (p - hand()).normalized()
	else:
		arms.s["seen"] = 0.0
		arms.s["dir"] = Vector2.RIGHT.rotated(-0.5)
	face(hand() + Vector2(0, -1))
	if not on or n == int(_hit_at.get("ka", -1)):
		return
	_hit_at["ka"] = n
	var cut: Array = _cut(n, c)
	for f in foes:
		if alive(f):
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(body(f), cut[0], cut[1])
			if near.distance_to(body(f)) < 13.0:
				hurt(f, 1.0, ((cut[1] as Vector2) - (cut[0] as Vector2)).normalized(), 35.0)

## Cut number k through the patch round c: a straight line, each at another angle.
func _cut(k: int, c: Vector2) -> Array:
	var ang: float = fmod(k * 2.39996 + 0.7, TAU)
	var d: Vector2 = Vector2.from_angle(ang)
	var off: Vector2 = d.orthogonal() * (14.0 * sin(k * 5.1))
	return [c + off - d * 40.0, c + off + d * 40.0]

# --- Katana B: the drawn cut --------------------------------------------------
var _kb_cut: Array = []
func _move_kb(t: float) -> void:
	arms.hides = true
	var u: float = fmod(t, 1.2)
	var first: bool = t < 1.2
	var down := Vector2(0, 1)
	var aim := Vector2.DOWN
	arms.s["aim"] = aim
	arms.s["half"] = 112.0
	arms.s["ahead"] = 46.0
	arms.s["line"] = -1.0
	arms.s["out"] = 0.0
	arms.s["glint"] = 0.0
	arms.s["dir"] = Vector2(1, -0.2).normalized()
	var crouch: float = smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.42, 0.46, u))
	arms.s["hand"] = hand() + Vector2(10.0 - 6.0 * crouch, -4.0 * crouch)
	if u > 0.3 and u < 0.44:
		arms.s["glint"] = sin((u - 0.3) / 0.14 * PI)
	if u >= 0.44 and u < 0.86:
		arms.s["line"] = (u - 0.44) / 0.42
		var o: float = 1.0 - smoothstep(0.68, 0.86, u)
		arms.s["out"] = o
		arms.s["dir"] = Vector2(1, 0.25).normalized().rotated(-smoothstep(0.68, 0.86, u) * 0.45)
		arms.s["hand"] = hand() + Vector2(10, 0)
	if u >= 0.44 and _kb_cut.is_empty() and u < 0.7:
		for f in foes:
			if alive(f) and (body(f) - hand()).y < 68.0 and absf((body(f) - hand()).x) < 114.0:
				_kb_cut.append(f)
				held[f] = true
	var slits: Array = []
	if u > 0.47 and u < 0.86:
		for f: Variant in _kb_cut:
			if alive(f):
				slits.append([body(f)])
	arms.s["slits"] = slits
	if u >= 0.86 and not _kb_cut.is_empty():
		for f: Variant in _kb_cut:
			if alive(f):
				hurt(f, 6.0, aim, 130.0)
			held.erase(f)
		_kb_cut.clear()
	if u >= 0.86 and u < 0.94:
		arms.s["glint"] = sin((u - 0.86) / 0.08 * PI) * 0.7
	face(arms.s["hand"])

# --- Javelin A: the pike ------------------------------------------------------
var _ja_hit: float = -1.0
func _move_ja(t: float) -> void:
	arms.hides = true
	var out: float = smoothstep(0.15, 0.4, t) * (1.0 - smoothstep(2.5, 2.75, t))
	hero = at + Vector2(clampf(t - 0.5, 0.0, 1.9) * 17.0, 0)
	var ang: float = 0.0
	if t > 0.9:
		ang = -0.3 * smoothstep(0.9, 1.5, t) + 0.5 * smoothstep(1.6, 2.3, t)
	if t > 2.45:
		ang *= 1.0 - smoothstep(2.45, 2.75, t)
	var d: Vector2 = Vector2.from_angle(ang)
	var h: Vector2 = hand() + d * 2.0
	var long: float = lerpf(14.0, 122.0, out)
	arms.s["hand"] = h
	arms.s["dir"] = d
	arms.s["long"] = long
	arms.s["hit"] = maxf(0.0, 1.0 - (t - _ja_hit) / 0.12) if _ja_hit > 0.0 else 0.0
	var load_: int = 0
	var tip: Vector2 = h + d * (long + 22.0)
	for f in foes:
		if not alive(f):
			continue
		var r: Vector2 = body(f) - h
		var along: float = r.dot(d)
		var across: float = r.cross(d)
		var hit_long: float = long + 26.0
		if out > 0.5 and absf(across) < 13.0 and along > long - 6.0 and along < hit_long + 10.0:
			# at the point: stopped and shoved on
			load_ += 1
			var want: float = maxf(along, hit_long + 6.0)
			f.set_place(f.place() + d * minf(want - along, 5.0))
			if ready_to_hit(f, t, 0.3):
				hurt(f, 2.0, d, 90.0)
				_ja_hit = t
		elif out > 0.5 and absf(across) < 11.0 and along > 12.0 and along <= long - 6.0:
			# against the shaft: moved aside
			var side: Vector2 = -d.orthogonal() * signf(across) if across != 0.0 else d.orthogonal()
			f.set_place(f.place() - side * -1.6)
	arms.s["bend"] = lerpf(float(arms.s.get("bend", 0.0)), 3.5 * mini(load_, 1), 0.2)
	face(h + Vector2(0, -1))

# --- Javelin B: thrown, stands, called back ------------------------------------
var _jb_struck: Dictionary = {}
func _move_jb(t: float) -> void:
	arms.hides = false
	var stand: Vector2 = at + Vector2(212, 4)
	var throw_at: float = 0.3
	var land_at: float = 0.5
	var call_at: float = 1.55
	var home_at: float = 1.8
	arms.s["streak"] = 0.0
	arms.s["stuck"] = 0.0
	arms.s["hit"] = 0.0
	hero = at + Vector2(0, 20) + Vector2(24.0, -46.0) * (smoothstep(0.55, 1.35, t) - smoothstep(2.05, 2.75, t))
	if t < throw_at:
		var u: float = smoothstep(0.0, throw_at, t)
		var d := Vector2.RIGHT.rotated(-0.1 * u)
		arms.s["dir"] = d
		arms.s["at"] = hand() + d * (44.0 - 16.0 * u)
		arms.hides = true
		face(hand())
	elif t < land_at:
		var u: float = (t - throw_at) / (land_at - throw_at)
		var from: Vector2 = at + Vector2(44, 10)
		var p: Vector2 = from.lerp(stand, u) + Vector2(0, -16.0 * sin(PI * u))
		arms.s["dir"] = Vector2(1, lerpf(-0.25, 0.9, u)).normalized()
		arms.s["at"] = p
		arms.s["from"] = from
		arms.s["streak"] = 0.6
	elif t < call_at:
		var a: float = t - land_at
		var wob: float = 0.22 * exp(-a * 5.0) * sin(a * 42.0)
		if t > call_at - 0.15:
			wob += 0.09 * sin(t * 130.0)
		arms.s["dir"] = Vector2(0.22, 1).normalized().rotated(wob)
		arms.s["at"] = stand
		arms.s["stuck"] = 1.0
		arms.s["hit"] = maxf(0.0, 1.0 - a / 0.12)
		_jb_struck.clear()
	elif t < home_at:
		var u: float = (t - call_at) / (home_at - call_at)
		u = u * u
		var p: Vector2 = stand.lerp(hand() + (stand - hand()).normalized() * 44.0, u)
		var d: Vector2 = (hand() - stand).normalized()
		arms.s["dir"] = -d
		arms.s["at"] = p - d * 40.0
		arms.s["from"] = stand
		arms.s["at"] = p
		arms.s["streak"] = 0.75
		for f in foes:
			if alive(f) and not _jb_struck.has(f):
				var r: Vector2 = body(f) - stand
				if absf(r.cross(d)) < 16.0 and r.dot(d) < (p - stand).dot(d) + 44.0:
					_jb_struck[f] = true
					hurt(f, 7.0, d, 150.0)
	else:
		var u: float = smoothstep(home_at, home_at + 0.3, t)
		var d := Vector2.from_angle((stand - hand()).angle() * (1.0 - u))
		arms.s["dir"] = d
		arms.s["at"] = hand() + d * 44.0
		arms.hides = true
		face(hand())

# --- Whip A: the noose ----------------------------------------------------------
var _wa_in: Array = []
func _move_wa(t: float) -> void:
	arms.hides = true
	var c: Vector2 = at + Vector2(138, -9)
	var h: Vector2 = hand()
	arms.s["hand"] = h
	arms.s["dir"] = Vector2(1, -0.4).normalized()
	arms.s["snap"] = 0.0
	arms.s["fill"] = 0.0
	arms.s["slack"] = -10.0
	arms.s["wob"] = 1.0
	face(h)
	var big: float = 53.0
	if t < 0.4:
		# the loop is paid out over the head
		var u: float = smoothstep(0.0, 0.4, t)
		arms.s["c"] = h + Vector2(4, -20).rotated(-0.5 * u) + Vector2.from_angle(t * 22.0) * 3.0
		arms.s["r"] = lerpf(3.0, 13.0, u)
		arms.s["dir"] = Vector2(0.3, -1).normalized()
	elif t < 0.72:
		var u: float = (t - 0.4) / 0.32
		var e: float = 1.0 - (1.0 - u) * (1.0 - u)
		var from: Vector2 = h + Vector2(-6, -20)
		arms.s["c"] = from.lerp(c, e) + Vector2(0, -24.0 * sin(PI * u))
		arms.s["r"] = lerpf(13.0, big, e)
		arms.s["slack"] = lerpf(-4.0, -16.0, u)
	elif t < 1.05:
		arms.s["c"] = c
		arms.s["r"] = big
		arms.s["slack"] = -16.0 * (1.0 - smoothstep(0.92, 1.05, t))
		arms.s["fill"] = 1.0 - (t - 0.72) / 0.33
		arms.s["wob"] = 1.0 - smoothstep(0.92, 1.05, t)
		if _wa_in.is_empty():
			for f in foes:
				if alive(f) and body(f).distance_to(c) < big + 4.0:
					_wa_in.append(f)
	elif t < 1.75:
		var u: float = smoothstep(1.05, 1.24, t)
		var r: float = lerpf(big, 17.0, u)
		arms.s["c"] = c
		arms.s["r"] = r + (1.5 * sin(t * 60.0) if t > 1.24 and t < 1.4 else 0.0)
		arms.s["slack"] = 0.0
		arms.s["wob"] = 0.0
		arms.s["dir"] = (c - h).normalized()
		arms.s["hand"] = h - Vector2(6, 0) * u
		face(arms.s["hand"])
		var k: int = 0
		for f: Variant in _wa_in:
			if alive(f):
				held[f] = true
				var off: Vector2 = body(f) - c
				var room: float = maxf(r - 8.0, 4.0 + 6.0 * float(k % 2))
				if off.length() > room:
					(f as Actor).set_place((f as Actor).place() - off + off.normalized() * room)
				if t >= 1.22 and ready_to_hit(f, t, 5.0):
					hurt(f, 3.0, Vector2.ZERO, 0.0)
			k += 1
		arms.s["snap"] = maxf(0.0, 1.0 - absf(t - 1.25) / 0.1)
	else:
		held.clear()
		var u: float = smoothstep(1.75, 2.2, t)
		arms.s["c"] = c.lerp(h + Vector2(4, -20), u)
		arms.s["r"] = lerpf(17.0, 3.0, u)
		arms.s["slack"] = -14.0 * sin(PI * u)

# --- Whip B: waves down a rope ---------------------------------------------------
func _move_wb(t: float) -> void:
	arms.hides = true
	var h: Vector2 = hand()
	var out: float = smoothstep(0.05, 0.4, t) * (1.0 - smoothstep(2.3, 2.58, t))
	var ang: float = 0.16 * sin(t * 1.9)
	arms.s["hand"] = h + Vector2(0, 5.0 * sin(t * TAU * 1.6))
	arms.s["dir"] = Vector2.from_angle(ang + 0.5 * cos(t * TAU * 1.6))
	face(arms.s["hand"])
	var pts: PackedVector2Array = _wave(t, out, ang)
	arms.s["pts"] = pts
	arms.s["ghosts"] = [_wave(t - 0.035, out, ang), _wave(t - 0.07, out, ang)] if out > 0.6 else []
	arms.s["crack"] = maxf(0.0, 1.0 - absf(fmod(t * 3.2, 1.0) - 0.5) / 0.14) if out > 0.95 else 0.0
	if out < 0.8:
		return
	for f in foes:
		if not alive(f):
			continue
		var b: Vector2 = body(f)
		for i in range(8, pts.size() - 1):
			if b.distance_to(pts[i]) < 11.0:
				var was: Vector2 = _wave(t - 0.03, out, ang)[i]
				var way: Vector2 = (pts[i] - was).normalized()
				if ready_to_hit(f, t, 0.3):
					hurt(f, 2.0, way, 120.0)
				break

func _wave(t: float, out: float, ang: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var h: Vector2 = hand() + Vector2(0, 5.0 * sin(t * TAU * 1.6))
	var d: Vector2 = Vector2.from_angle(ang)
	var n: Vector2 = d.orthogonal()
	var long: float = 190.0 * out
	for i in 61:
		var u: float = i / 60.0
		var amp: float = 34.0 * smoothstep(0.0, 0.45, u) * out
		pts.append(h + d * (6.0 + u * long) + n * amp * sin(TAU * (1.35 * u - 1.6 * t)))
	return pts
