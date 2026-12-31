extends "res://tests/support/screenshot.gd"
## A bigger Hammer or Javelin is a longer weapon, its caster where a plain one's is (the owner,
## 2026-12-18: "the caster stays in the same location but the weapons get longer/bigger like the rest
## of the weapons"; docs/CARRIERS.md, "Size"). For each, player 1 casts it to the right with no size
## card (left) and with four Bigger (right), taken when its staff has fully landed, with where its
## staff stood before the cast marked (a cross) and what it hits outlined in white: a slam's footprint
## under its head's striking end (`CarrierHammer.face_reach`, the owner, 2026-12-18: no ring), with an
## enemy under it and one beside it, a thrust's narrow line, and the point it strikes a yellow plus. `reach_<card>` is
## each pair, `reach_<card>_morph` the four-Bigger cast's staff turning into its weapon and landing, a
## frame every few, and `reach_hammer_ways` a plain Hammer landed aiming right, down, left and up (the
## owner, 2026-12-18: it strikes with the middle of its head's bottom end), and `reach_hammer_smack`
## one plain Hammer aimed right, every third frame from the cast: its body hopping up, the drop and its
## head squashing against the floor and springing back.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const CARDS: Array[StringName] = [&"hammer", &"javelin"]
const SIZE_CARDS: int = 4
const OUTLINE: Color = Color(1.0, 1.0, 1.0, 0.9)
const START: Color = Color(1.0, 0.3, 0.3, 1.0)
const STRUCK: Color = Color(1.0, 0.9, 0.2, 1.0)
## The ways the plain Hammer is landed in `reach_hammer_ways`, and the picture round its strike point.
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const WAY_HALF: Vector2i = Vector2i(110, 110)
## The smack strip: its frames, every how many frames, and the picture round the hand.
const SMACK_FRAMES: int = 10
const SMACK_EVERY: int = 3
const SMACK_HALF: Vector2i = Vector2i(60, 50)
## Frames a cast is watched for at most, and the frames of its morph strip.
const WATCH: int = 120
const STRIP: int = 7
## The picture round the caster each pair keeps and each morph frame keeps (layout pixels each way),
## and how far right of the hand its middle is.
const PAIR_HALF: Vector2i = Vector2i(280, 120)
const STRIP_HALF: Vector2i = Vector2i(240, 100)
const AHEAD: float = 190.0


## Draws the marks, in the world, over everything.
class Marks:
	extends Node2D
	var circles: Array[Vector3] = []
	var lines: PackedVector2Array = PackedVector2Array()
	var start: Vector2 = Vector2.INF
	var struck: Vector2 = Vector2.INF

	func _draw() -> void:
		if struck.is_finite():
			draw_line(struck + Vector2(-4.0, 0.0), struck + Vector2(4.0, 0.0), STRUCK, 1.0, false)
			draw_line(struck + Vector2(0.0, -4.0), struck + Vector2(0.0, 4.0), STRUCK, 1.0, false)
		for c in circles:
			draw_arc(Vector2(c.x, c.y), c.z, 0.0, TAU, 96, OUTLINE, 1.0, false)
		for n in lines.size() / 2:
			draw_line(lines[n * 2], lines[n * 2 + 1], OUTLINE, 1.0, false)
		if start.is_finite():
			draw_line(start + Vector2(-5.0, -5.0), start + Vector2(5.0, 5.0), START, 1.0, false)
			draw_line(start + Vector2(-5.0, 5.0), start + Vector2(5.0, -5.0), START, 1.0, false)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	_calm()
	var at: Vector2 = wizard.place()
	var marks := Marks.new()
	marks.z_index = 4000
	root.add_child(marks)
	var poses: StaffPoses = (spells as SpellRuntime).poses()
	for card in CARDS:
		var pair: Array[Image] = []
		var strip: Array[Image] = []
		for sized: bool in [false, true]:
			var cards: Array[StringName] = []
			if sized:
				for n in SIZE_CARDS:
					cards.append(&"bigger")
			cards.append(card)
			var staff: CompiledStaff = spells.call("compile_staff", cards, STAFF)
			var spell: CompiledSpell = staff.nodes[0]
			spells.call("install_staff", wizard.id, 3, staff)
			marks.circles.clear()
			marks.lines.clear()
			marks.start = Vector2.INF
			marks.struck = Vector2.INF
			marks.queue_redraw()
			Actor.set_place_of(wizard, at)
			input.call("send_virtual_aim", 0, Vector2.RIGHT)
			await settle(40)
			Actor.set_place_of(wizard, at)
			var hand: Vector2 = wizard.aim_pivot()
			# Where its staff stood (its grip, on the hand) before the cast.
			marks.start = wizard.global_position + wizard.hand_offset
			marks.queue_redraw()
			var middle: Vector2 = hand + Vector2(AHEAD, 0.0)
			if card == &"hammer":
				_place_foes(hand + Vector2.RIGHT * spell.ray_length, CarrierHammer.face_reach(spell))
			else:
				_place_foes(hand + Vector2(0.0, 4000.0), 0.0)
			spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
			var landed: bool = false
			var frames: Array[Image] = []
			for frame in WATCH:
				await physics_frame
				if sized:
					frames.append(crop_round(await grab(), on_screen(middle), STRIP_HALF))
				if poses.staff_land(wizard.id) >= 0.999 and poses.staff_land_point(wizard.id).is_finite():
					landed = true
					break
			if not landed:
				fail("%s%s never landed its staff" % ["four Bigger " if sized else "", card])
				return
			_outline(marks, hand, poses.staff_land_point(wizard.id), spell)
			var image: Image = await grab()
			pair.append(crop_round(image, on_screen(middle), PAIR_HALF))
			if sized:
				frames.append(crop_round(image, on_screen(middle), STRIP_HALF))
				strip = _every(frames, STRIP)
			await settle(120)
		save(_side_by_side(pair), "reach_%s" % card)
		save(_side_by_side(strip, 0.5), "reach_%s_morph" % card)
	var ways: Array[Image] = []
	var hammer: CompiledStaff = spells.call("compile_staff", [&"hammer"] as Array[StringName], STAFF)
	spells.call("install_staff", wizard.id, 3, hammer)
	_place_foes(at + Vector2(0.0, 4000.0), 0.0)
	for way in WAYS:
		marks.circles.clear()
		marks.lines.clear()
		marks.start = Vector2.INF
		marks.struck = Vector2.INF
		marks.queue_redraw()
		Actor.set_place_of(wizard, at)
		input.call("send_virtual_aim", 0, way)
		await settle(40)
		Actor.set_place_of(wizard, at)
		var hand: Vector2 = wizard.aim_pivot()
		spells.call("cast_staff", wizard.id, 3, at, way, 100.0)
		var landed: bool = false
		for frame in WATCH:
			await physics_frame
			if poses.staff_land(wizard.id) >= 0.999 and poses.staff_land_point(wizard.id).is_finite():
				landed = true
				break
		if not landed:
			fail("the Hammer aimed %s never landed its staff" % way)
			return
		var point: Vector2 = poses.staff_land_point(wizard.id)
		_outline(marks, hand, point, hammer.nodes[0])
		ways.append(crop_round(await grab(), on_screen(hand + point), WAY_HALF))
		await settle(120)
	save(_side_by_side(ways), "reach_hammer_ways")
	marks.circles.clear()
	marks.lines.clear()
	marks.start = Vector2.INF
	marks.struck = Vector2.INF
	marks.queue_redraw()
	Actor.set_place_of(wizard, at)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(40)
	Actor.set_place_of(wizard, at)
	var held: Vector2 = wizard.aim_pivot()
	var smack: Array[Image] = []
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in SMACK_FRAMES * SMACK_EVERY:
		await physics_frame
		if frame % SMACK_EVERY == SMACK_EVERY - 1:
			smack.append(crop_round(await grab(), on_screen(held + Vector2(16.0, -8.0)), SMACK_HALF))
	save(_side_by_side(smack), "reach_hammer_smack")


## `count` of `frames`, evenly from the first to the last.
static func _every(frames: Array[Image], count: int) -> Array[Image]:
	var picked: Array[Image] = []
	for n in count:
		picked.append(frames[roundi(float(n) * (frames.size() - 1) / maxf(count - 1, 1.0))])
	return picked


## `images` in a row, each scaled by `scale`.
static func _side_by_side(images: Array[Image], scale: float = 1.0) -> Image:
	var size: Vector2i = Vector2i(Vector2(images[0].get_size()) * scale)
	var row := Image.create(size.x * images.size(), size.y, false, Image.FORMAT_RGBA8)
	for n in images.size():
		var each: Image = images[n].duplicate() as Image
		each.convert(Image.FORMAT_RGBA8)
		if scale != 1.0:
			each.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		row.blit_rect(each, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * n, 0))
	return row


## What `spell` hits, struck `point` from `hand`: a slam's footprint under its head's end, a wizard's
## thrust's lane (its card's `radius` either side all along, at least `CarrierJavelin.LINE_HALF_MIN`).
static func _outline(marks: Marks, hand: Vector2, point: Vector2, spell: CompiledSpell) -> void:
	var end: Vector2 = hand + point
	marks.struck = end
	if spell.carrier == &"hammer":
		var face: float = CarrierHammer.face_reach(spell)
		marks.circles.append(Vector3(end.x, end.y, face))
	else:
		var half: float = maxf(spell.radius, CarrierJavelin.LINE_HALF_MIN)
		var side: Vector2 = point.normalized().orthogonal() * half
		marks.lines.append_array([hand + side, end + side, hand - side, end - side])
	marks.queue_redraw()


## The room's enemies stand still, out of the way (their minds gone), so the shots show the casts.
func _calm() -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other.data is EnemyBase:
			var mind: Node = other.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
			other.set_place(other.place() + Vector2(0.0, 2000.0))
			_foes.append(other)


## The calmed enemies, the first two of which a slam's shots put by its impact.
var _foes: Array[Actor] = []


## One calmed enemy under the head's end that lands on `impact` (`face` its footprint), one just
## beside it, and the rest away again.
func _place_foes(impact: Vector2, face: float) -> void:
	for n in _foes.size():
		var foe: Actor = _foes[n]
		if not is_instance_valid(foe):
			continue
		match n:
			0:
				foe.set_place(impact + Vector2(2.0, 4.0))
			1:
				foe.set_place(impact + Vector2(-6.0, face + 26.0))
			_:
				foe.set_place(impact + Vector2(0.0, 2000.0))
