extends "res://tests/support/screenshot.gd"
## A size card grows what a carrier hits as it grows how it is drawn (the owner, 2026-12-18:
## "bigger, bigger, bigger, bigger, (melee carrier)" does seem to increase the size of the carriers,
## but not the hit boxes ... Like wisp swarm"; docs/CARRIERS.md, "Size"). For each carrier, player 1
## casts it to the right with no size card (left) and with four Bigger (right), taken mid-blow, with
## what it hits outlined in white over it: a melee carrier's reach round the hand (a slam's footprint under its head's end round
## its impact), each wisp's hit circle, a lob's burst where it lands, each saw disc, a beam's edges,
## each flying shot's hit circle (a rocket's).
## `size_<card>` is each pair, the picture at half its size; `size_growth_beam` a beam with Growth
## (plain and with four Bigger), taken once it has grown, its hit edges where its hits are then.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## The carriers shown, and the frames after their wind-up each is taken (mid-blow).
const CARDS: Array[StringName] = [&"katana", &"scythe", &"hammer", &"claws", &"javelin", &"wisps", &"lob", &"saw", &"beam", &"growth_beam", &"rocket"]
const AFTER: Dictionary = {&"katana": 2, &"scythe": 5, &"hammer": 4, &"claws": 6, &"javelin": 3, &"wisps": 40, &"lob": 30, &"saw": 30, &"beam": 10, &"growth_beam": 15, &"rocket": 24}
## The cards cast before the carrier, by entry (a beam with Growth).
const BEFORE: Dictionary = {&"growth_beam": [&"growth"]}
## The carrier card of an entry that is not one itself.
const CARRIER: Dictionary = {&"growth_beam": &"beam"}
const SIZE_CARDS: int = 4
const OUTLINE: Color = Color(1.0, 1.0, 1.0, 0.9)


## Draws what a cast hits, in the world, over everything.
class HitOutline:
	extends Node2D
	var circles: Array[Vector3] = []
	var lines: PackedVector2Array = PackedVector2Array()

	func _draw() -> void:
		for c in circles:
			draw_arc(Vector2(c.x, c.y), c.z, 0.0, TAU, 96, OUTLINE, 1.0, false)
		for n in lines.size() / 2:
			draw_line(lines[n * 2], lines[n * 2 + 1], OUTLINE, 1.0, false)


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
	var outline := HitOutline.new()
	outline.z_index = 4000
	root.add_child(outline)
	for card in CARDS:
		var pair: Array[Image] = []
		for sized: bool in [false, true]:
			var cards: Array[StringName] = []
			if sized:
				for n in SIZE_CARDS:
					cards.append(&"bigger")
			for extra: StringName in BEFORE.get(card, []):
				cards.append(extra)
			cards.append(CARRIER.get(card, card))
			var staff: CompiledStaff = spells.call("compile_staff", cards, STAFF)
			var spell: CompiledSpell = staff.nodes[0]
			spells.call("install_staff", wizard.id, 3, staff)
			outline.circles.clear()
			outline.lines.clear()
			outline.queue_redraw()
			Actor.set_place_of(wizard, at)
			input.call("send_virtual_aim", 0, Vector2.RIGHT)
			await settle(40)
			Actor.set_place_of(wizard, at)
			spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
			var frames: int = int(ceilf(spell.wind_up * 60.0)) + int(AFTER[card])
			for frame in frames:
				await physics_frame
			_outline(outline, spells, wizard, spell)
			var image: Image = await grab()
			image.convert(Image.FORMAT_RGBA8)
			image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			pair.append(image)
			# Long enough for a big saw or lob of the last shot to be gone.
			await settle(300)
		var strip := Image.create(pair[0].get_width() * 2, pair[0].get_height(), false, Image.FORMAT_RGBA8)
		strip.blit_rect(pair[0], Rect2i(Vector2i.ZERO, pair[0].get_size()), Vector2i.ZERO)
		strip.blit_rect(pair[1], Rect2i(Vector2i.ZERO, pair[1].get_size()), Vector2i(pair[0].get_width(), 0))
		save(strip, "size_%s" % card)


## What `spell` hits now, outlined: its reach round the hand, a slam's footprint round its impact, each
## wisp's hit circle.
func _outline(outline: HitOutline, spells: Node, wizard: Actor, spell: CompiledSpell) -> void:
	var hand: Vector2 = wizard.aim_pivot()
	match spell.carrier:
		&"hammer":
			outline.circles.append(Vector3(hand.x + spell.ray_length, hand.y, CarrierHammer.face_reach(spell)))
		&"claws":
			outline.circles.append(Vector3(hand.x, hand.y, CarrierClaws.rake_reach(spell.ray_length, CarrierClaws.RAKES - 1)))
		&"wisps":
			var wisps: CarrierWisps = CarrierWisps.of(spells as SpellRuntime)
			for row in wisps.wisp_rows():
				if wisps.wisp_on(row):
					var w: Vector2 = wisps.wisp_at(row)
					outline.circles.append(Vector3(w.x, w.y, spell.radius))
		&"lob":
			var lobs := LobView.new()
			((spells as SpellRuntime).carrier(&"lob") as CarrierLob).read_view(lobs)
			for r in lobs.lobs:
				outline.circles.append(Vector3(lobs.to[r].x, lobs.to[r].y, lobs.radius[r]))
		&"saw":
			var saws := SawView.new()
			((spells as SpellRuntime).carrier(&"saw") as CarrierSaw).read_view(saws)
			for r in saws.discs:
				outline.circles.append(Vector3(saws.at[r].x, saws.at[r].y, saws.radius[r]))
		&"beam":
			# Its hit edges either side of its line along the aim, as far out as it hits now (half its
			# radius, and more as it grows: `BeamView.growth`).
			var beams := BeamView.new()
			((spells as SpellRuntime).carrier(&"beam") as CarrierBeam).read_view(beams, false)
			var grown: float = 1.0
			for r in beams.rows:
				if beams.on[r] != 0:
					grown = beams.growth(r)
			var half: float = spell.radius * 0.5 * grown
			var end: Vector2 = hand + Vector2(spell.ray_length, 0.0)
			outline.lines.append_array([hand + Vector2(0.0, -half), end + Vector2(0.0, -half), hand + Vector2(0.0, half), end + Vector2(0.0, half)])
		&"rocket":
			var shots: Node = root.get_node("Projectiles")
			for slot: int in int(shots.get("_cap")):
				if shots.call("is_alive", slot):
					var p: Vector2 = shots.call("get_position_of", slot)
					outline.circles.append(Vector3(p.x, p.y, float(shots.call("get_radius_of", slot))))
		_:
			outline.circles.append(Vector3(hand.x, hand.y, spell.ray_length))
	outline.queue_redraw()


## The room's enemies stand still, out of the way (their minds gone), so the shots show the casts.
func _calm() -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other.data is EnemyBase:
			var mind: Node = other.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
			other.set_place(other.place() + Vector2(0.0, 2000.0))
