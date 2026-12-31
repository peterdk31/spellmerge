extends "res://tests/support/screenshot.gd"
## Throwaway: films today's Flail and the two mock moves (A wrecking ball, B overhead smash) in a real
## room, and the Scythe, the Hammer and the Chakram at the same scale. After weapon-moves' mock.gd.
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const MITE := preload("res://content/enemies/crypt_mite/crypt_mite.tres")
const Arms := preload("res://tests/screenshots/_mock_flail_arms.gd")
const DT := 1.0 / 60.0
const HALF := Vector2i(140, 84)
const EVERY := 5
const RIM := 12.0
## The least speed at which the ball hits (it then throws sparks): under a walk's 90.
const BITES := 60.0
## A: arm, chain, floor friction, the staff's quickest turn.
const ARM := 26.0
const CHAIN := 76.0
const FLOOR_DRAG := 160.0
const TURN := 10.0

var wizard: Actor
var spells: Node
var combat: Node
var input: Node
var at := Vector2(380, 281)
var foes: Array[Actor] = []
var arms: Arms
var hero: Vector2
var ball: Vector2
var ball_v: Vector2
var ang: float
var _hit_at: Dictionary = {}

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
	for clip in OS.get_environment("CLIPS").split(","):
		if clip.begins_with("s_"):
			await still(clip.substr(2))
		else:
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

func lay(which: String) -> void:
	for r: Array in ({
		"a": [[HUSK, -96, -12], [MITE, -70, -28], [HUSK, 78, -34], [MITE, 108, -18], [HUSK, 100, 26], [MITE, 74, 62], [HUSK, 14, 74], [HUSK, -40, 52], [MITE, -66, 22]],
		"b": [[HUSK, 16, 26], [MITE, 2, -2], [HUSK, 44, 42], [HUSK, 50, 8], [HUSK, 36, -26], [MITE, 78, 26], [HUSK, 96, 0], [MITE, 4, 58], [MITE, 76, -34]],
	}[which] as Array):
		put(r[0], Vector2(r[1], r[2]))

func alive(f: Variant) -> bool:
	return is_instance_valid(f) and not (f as Actor).health.is_depleted()

func body(f: Actor) -> Vector2:
	return f.place() + Vector2(0, -8)

func hand() -> Vector2:
	return hero + Vector2(0, -10)

func start_of(which: String) -> Vector2:
	return at + (Vector2(-30, -41) if which == "a" else Vector2(-92, 26))

func film(clip: String) -> void:
	var which: String = clip.substr(0, 1)
	var today: bool = clip.ends_with("0")
	clean()
	_hit_at.clear()
	arms.kind = ""
	arms.s = {}
	arms.trail.clear()
	arms.rope_.clear()
	arms.hides = false
	hero = start_of(which)
	wizard.set_place(hero)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	if today:
		spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", [&"flail"] as Array[StringName], STAFF))
	await settle(70)
	lay(which)
	await settle(0)
	for f in foes:
		f.spawn_left = 0.0
	arms.kind = which if not today else ""
	arms.hides = not today
	ang = PI - 0.1
	ball = hero + Vector2(-ARM - CHAIN + 4.0, 12.0)
	ball_v = Vector2.ZERO
	var n: int = roundi({"a": 3.6, "b": 3.6}[which] * 60.0)
	var next_cast: float = 0.05
	var began: int = Engine.get_physics_frames()
	var i: int = -1
	var shot_n: int = 0
	while i < n - 1:
		while Engine.get_physics_frames() - began <= i:
			await physics_frame
		i += 1
		var t: float = i * DT
		arms.t = t
		hero = _hero_a(t) if which == "a" else _hero_b(t)
		wizard.set_place(hero)
		for f in foes:
			if alive(f):
				var to: Vector2 = hero - f.place()
				if to.length() > 26.0 and (combat.call("knockback_of", f) as Vector2).length() < 5.0:
					f.set_place(f.place() + to.normalized() * 13.0 * DT)
		if today:
			# Held, as a player holds it: cast anew as soon as the staff may.
			if t >= next_cast and float(spells.call("cast_staff", wizard.id, 3, wizard.global_position, Vector2.RIGHT, 100.0)) > 0.0:
				print("cast at ", t)
		else:
			call("_move_" + which, t)
		if i % EVERY == 0:
			var k: int = i / EVERY
			await _keep("mock_%s_%03d" % [clip, k])
			if not today and k in _shadows(which):
				await _shadow("mock_flat_%s_%03d" % [clip, k])
	print("CLIP ", clip, " late ", Engine.get_physics_frames() - began - n)
	arms.kind = ""
	arms.hides = false
	(wizard.get_node(^"Sprite") as CanvasItem).visible = true
	await settle(30)

func _shadows(which: String) -> Array:
	return [12, 18, 21, 24, 27, 30, 33, 38, 42] if which == "a" else [4, 5, 6, 7, 8, 9, 16, 20]

func _keep(name_: String) -> void:
	var img: Image = await grab()
	crop_round(img, on_screen(at), HALF).save_png("%s/%s.png" % [SHOTS_DIR, name_])

## The same moment with all but the weapon and the eyes over one flat colour.
func _shadow(name_: String) -> void:
	arms.flat = true
	await process_frame
	await _keep(name_)
	arms.flat = false

## Today's Scythe, Hammer or Chakram, cast at the same place among the same foes: frames to pick from.
func still(card: String) -> void:
	for flat: bool in [false, true]:
		clean()
		arms.kind = ""
		arms.hides = false
		hero = start_of("b")
		wizard.set_place(hero)
		input.call("send_virtual_aim", 0, Vector2.RIGHT)
		spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", [StringName(card)] as Array[StringName], STAFF))
		await settle(70)
		if not flat:
			lay("b")
			for f in foes:
				f.spawn_left = 0.0
		arms.under = flat
		spells.call("cast_staff", wizard.id, 3, wizard.global_position, Vector2.RIGHT, 100.0)
		var began: int = Engine.get_physics_frames()
		for i in 26:
			while Engine.get_physics_frames() - began < i * 4:
				await physics_frame
			await _keep("mock_%s_%s_%03d" % ["sf" if flat else "s", card, i])
			if i == 5:
				print("took ", Engine.get_physics_frames() - began)
		arms.under = false
	print("STILL ", card)

# --- A: the wrecking ball ----------------------------------------------------------
func _hero_a(t: float) -> Vector2:
	var walked: float = clampf(t - 0.4, 0.0, 0.69) * 90.0
	var turned: float = clampf(t - 1.09, 0.0, 0.598) * 90.0
	return start_of("a") + Vector2(walked, 0) + Vector2.from_angle(1.369) * turned

func _aim_a(t: float) -> float:
	return PI - 0.1 if t < 1.04 else (1.269 if t < 1.81 else -2.175)

func _move_a(t: float) -> void:
	ang += clampf(wrapf(_aim_a(t) - ang, -PI, PI), -TURN * DT, TURN * DT)
	var tip: Vector2 = hero + Vector2.from_angle(ang) * ARM
	var v: float = ball_v.length()
	ball_v *= maxf(0.0, v - FLOOR_DRAG * DT) / v if v > 0.0 else 0.0
	var to: Vector2 = ball + ball_v * DT
	if to.distance_to(tip) > CHAIN:
		to = tip + (to - tip).normalized() * CHAIN
		ball_v = (to - ball) / DT
	ball = to
	v = ball_v.length()
	arms.s = {"hand": hand(), "dir": Vector2.from_angle(ang), "ball": ball, "high": 0.0, "v": ball_v, "hot": smoothstep(BITES * 0.6, BITES, v), "face": hand() + Vector2(0, -3), "chain": CHAIN}
	_plough(t, v, 0.45)

## The ball strikes what it slides through, at one damage however fast, while it is fast enough to spark.
func _plough(t: float, v: float, gap: float) -> void:
	if v < BITES:
		return
	arms.mark(ball, ball_v, t)
	for f in foes:
		if alive(f) and body(f).distance_to(ball) < RIM + 10.0 and t - float(_hit_at.get(f, -9.0)) >= gap:
			_hit_at[f] = t
			var side: Vector2 = (body(f) - ball).normalized()
			combat.call("hit", wizard.id, f, 4.0, (side + ball_v.normalized() * 0.6).normalized(), 150.0)
			arms.bang(body(f), t, 13.0)

# --- B: the overhead smash -----------------------------------------------------------
const CAST := 1.8
const UP := 0.26
const DOWN := 0.56
const PULL := 0.78
const HOME := 1.5
const FAR := 118.0
var _land: Vector2
var _cast_n: int = -1

func _hero_b(t: float) -> Vector2:
	# Steps aside while the ball is hauled in, so its furrow bends; back again in the second cast.
	var u: float = smoothstep(0.5, 1.6, t) - smoothstep(2.3, 3.4, t)
	return start_of("b") + Vector2(0, -42.0 * u)

func _move_b(t: float) -> void:
	var n: int = int(t / CAST)
	var u: float = t - n * CAST
	var h: Vector2 = hand()
	var way := Vector2.RIGHT
	var high: float = 0.0
	var was: Vector2 = ball
	if n != _cast_n:
		_cast_n = n
		_hit_at.clear()
	var hot: float = 0.0
	var dir: Vector2 = way
	if u < UP:
		# hauled up behind
		var k: float = smoothstep(0.0, UP, u)
		dir = way.rotated(-PI * 0.86 * k)
		ball = hero + way * lerpf(34.0, -44.0, k)
		high = 40.0 * k
	elif u < DOWN:
		var k: float = (u - UP) / (DOWN - UP)
		_land = hero + way * FAR
		dir = way.rotated(-PI * 0.86 * (1.0 - smoothstep(0.05, 0.75, k)))
		ball = (hero + way * -44.0).lerp(_land, k)
		high = lerpf(40.0, 0.0, k * k) + 30.0 * sin(PI * k)
		hot = 1.0
		arms.streak(ball - Vector2(0, high), t)
	elif u < PULL:
		ball = _land
		if not _hit_at.has("slam"):
			_hit_at["slam"] = t
			arms.slam(ball, t)
			for f in foes:
				if alive(f) and body(f).distance_to(ball) < 40.0:
					_hit_at[f] = t
					combat.call("hit", wizard.id, f, 6.0, (body(f) - ball).normalized(), 190.0)
					arms.bang(body(f), t, 15.0)
		dir = (ball - hero).normalized().rotated(0.25 * (1.0 - (u - DOWN) / (PULL - DOWN)))
	elif u < HOME:
		# hauled in along the floor, heavy: a tug that starts slowly
		var k: float = (u - PULL) / (HOME - PULL)
		var left: float = maxf(34.0, ball.distance_to(hero) - lerpf(90.0, 190.0, smoothstep(0.0, 0.4, k)) * DT)
		ball = hero + (ball - hero).normalized() * left
		dir = (ball - hero).normalized()
		hot = 1.0
		ball_v = (ball - was) / DT
		_plough(t, maxf(ball_v.length(), BITES), 0.4)
	else:
		var k: float = smoothstep(HOME, CAST, u)
		dir = Vector2.from_angle(lerp_angle((ball - hero).angle(), 0.0, k))
		ball = hero + dir * 34.0
	if u < PULL or u >= HOME:
		ball_v = (ball - was) / DT
	arms.s = {"hand": h, "dir": dir, "ball": ball, "high": high, "v": ball_v, "hot": hot, "face": h + Vector2(0, -3), "chain": 0.0, "arc": 1.0 if u > UP and u < PULL else 0.0}
