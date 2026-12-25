extends "res://tests/support/suite.gd"
## The hub's magic field, lit (hub awakening HA-R, gameplay/feel/hub_field.gd and its parts;
## docs/milestones/hub-awakening.md, "The magic field: motes and the places' runes", "Spells light them
## too", "How it is drawn, for cost"). The look through the CPU reference the shader mirrors
## (`field_look.gd`): the rings' levels, the shimmer, the jitter, the colours, a rune's dim the floor's
## painted one. The glow field (`field_glow.gd`): the stamps' rule, the climb and the fall, the lists.
## The spells (`field_spells.gd`): trails unbroken, a new seq a new trail, each ripple to its reach, a
## storm within its budgets. The low-effects list (`field_low.gd`). And in the real hub: the sprite at
## the floor's place and size, nothing lit before the awakening, walking after it, a restore at each
## level, the guide's pulses stamping nothing, no hash changed and no allocation over a minute of four
## wizards walking. A frame is a tick and Feel's step, at 60 a second.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
const FieldLook := preload("res://gameplay/feel/field_look.gd")
const FieldGlow := preload("res://gameplay/feel/field_glow.gd")
const FieldSpells := preload("res://gameplay/feel/field_spells.gd")
const HubShape := preload("res://content/rooms/hub/hub.shape.json")
const FieldLow := preload("res://gameplay/feel/field_low.gd")
const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")

const DT: float = 1.0 / 60.0
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
const REVEAL_FRAMES: int = 240
const ROOM := Rect2(0.0, 0.0, 1600.0, 1088.0)


## Shots the test sets (a ShotView of its own: no manager).
class FakeShots extends ShotView:
	var at: PackedVector2Array = PackedVector2Array()
	var seq: PackedInt64Array = PackedInt64Array()
	var actor: PackedInt32Array = PackedInt32Array()
	var core: PackedColorArray = PackedColorArray()
	var alive: PackedByteArray = PackedByteArray()

	func _init(slots: int) -> void:
		at.resize(slots)
		seq.resize(slots)
		actor.resize(slots)
		core.resize(slots)
		core.fill(Color.WHITE)
		alive.resize(slots)

	func slot_count() -> int:
		return alive.size()

	func slot_high() -> int:
		return alive.size()

	func is_alive(slot: int) -> bool:
		return alive[slot] != 0

	func get_position_of(slot: int) -> Vector2:
		return at[slot]

	func get_seq_of(slot: int) -> int:
		return seq[slot]

	func get_actor_of(slot: int) -> int:
		return actor[slot]

	func get_core_of(slot: int) -> Color:
		return core[slot]


var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var tick: TickScript
var feel: Node
var field: HubFieldScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	feel = root.get_node("Feel")
	field = (feel.call(&"hub_dark") as HubDarkScript).field()
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	for seat in 4:
		for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
			input.send_virtual(seat, action, 0.0)
	flow.stop_run()
	_frames(1)
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _start(seats: int = 1) -> Actor:
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_frames(2)
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null


func _frames(count: int) -> void:
	for i in count:
		tick.run(DT)
		feel.call(&"step", DT)


## A glow field over the hub's room, its texels at rest.
func _glow() -> FieldGlow:
	var glow := FieldGlow.new()
	glow.fit(ROOM)
	return glow


## A small mask (`width` by `height` at 2x from the origin), every pixel free floor, the glow field at rest.
func _mask(width: int, height: int) -> FieldLook.Mask:
	var mask := FieldLook.Mask.new()
	mask.width = width
	mask.height = height
	mask.grey_alpha.resize(width * height * 2)
	for i in width * height:
		mask.grey_alpha[i * 2] = FieldLook.KIND_FREE
		mask.grey_alpha[i * 2 + 1] = 255
	mask.glow_width = ceili(width / 8.0)
	mask.glow_height = ceili(height / 8.0)
	mask.glow.resize(mask.glow_width * mask.glow_height)
	return mask


func _put(mask: FieldLook.Mask, p: Vector2i, kind: int, family: int, alpha: int) -> void:
	mask.grey_alpha[(p.y * mask.width + p.x) * 2] = kind | (family << 2)
	mask.grey_alpha[(p.y * mask.width + p.x) * 2 + 1] = alpha


## A mote phase whose jitter side at clock 0 is `side`, that does not shimmer.
func _phase(side: int) -> int:
	for phase in range(8, 255):
		if phase & 3 == side and not FieldLook.shimmers(phase, 0.0):
			return phase
	return 0


# --- The look: field_look.gd, the shader's reference ---------------------------------------------

func test_the_rings_wake_the_field_by_levels() -> void:
	var near: float = 50.0
	var mid: float = 200.0
	var far: float = 400.0
	# Ring 1 live at 50, a shockwave (the owner, 2026-12-04): its front flares, lit and half bands
	# behind it, and behind those the ground as it was (dark); ahead nothing.
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, near - 30.0, 1, near, near), FieldLook.REST, "nothing behind ring 1's front")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, near + 10.0, 1, near, near), FieldLook.REST, "nothing ahead of it")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, near - 1.0, 1, near, near), FieldLook.FLARE, "flare at its front")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, near - 10.0, 1, near, near), FieldLook.LIT, "lit just behind")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, near - 20.0, 1, near, near), FieldLook.HALF, "half behind that")
	check_equal(FieldLook.ring_level(true, 0, 0.0, 0, near - 30.0, 1, near, near), FieldLook.REST, "nor a rune")
	# Ring 2 live at 240: a shockwave too, nothing behind it (ring 1's reach nor its own), nothing ahead.
	check_equal(FieldLook.ring_level(false, 9, 0.0, 1, near, 2, 240.0, 240.0), FieldLook.REST, "nothing of ring 1 behind ring 2")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 1, mid, 2, 240.0, 240.0), FieldLook.REST, "nor of its own")
	check_equal(FieldLook.ring_level(true, 0, 0.0, 1, mid, 2, 240.0, 240.0), FieldLook.REST, "nor a rune")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 1, 250.0, 2, 240.0, 240.0), FieldLook.REST, "ahead: dark")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 1, 239.0, 2, 240.0, 240.0), FieldLook.FLARE, "flare at ring 2's front")
	# Ring 3: flare at its front, the rest look behind (a rune at dim, a mote unseen unless it shimmers).
	check_equal(FieldLook.ring_level(false, 9, 0.0, 2, far - 2.0, 3, far, far), FieldLook.FLARE, "flare at ring 3's front")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 2, near, 3, far, far), FieldLook.REST, "rest after ring 3")
	check_equal(FieldLook.ring_level(true, 0, 0.0, 2, near, 3, far, far), FieldLook.DIM, "a rune at dim after it")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 2, mid + 50.0, 3, mid, mid), FieldLook.REST, "ahead of it dark")
	check_equal(FieldLook.ring_level(true, 0, 0.0, 2, mid + 50.0, 3, mid, mid), FieldLook.REST, "a rune ahead of it dark too")
	# A ring's tail: its front runs on past its end (96), stepping what it crossed down, drawing nothing past it.
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, 95.0, 1, 110.0, 96.0), FieldLook.LIT, "the tail steps what it crossed down")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, 80.0, 1, 110.0, 96.0), FieldLook.REST, "and out")
	check_equal(FieldLook.ring_level(false, 9, 0.0, 0, 100.0, 1, 110.0, 96.0), FieldLook.REST, "nothing past its end")
	# The glow field over the rings.
	check_equal(FieldLook.level_at(false, 9, 0.0, 3, near, 0, 0.0, 0.0, FieldLook.LIT), FieldLook.LIT, "the glow's level where higher")


func test_a_restore_at_each_level_is_that_rest_look() -> void:
	for level in 4:
		var mote: int = FieldLook.rest_level(false, 9, 0.0, level)
		var rune: int = FieldLook.rest_level(true, 0, 0.0, level)
		check_equal([mote, rune], [[0, 0], [0, 0], [0, 0], [0, 1]][level], "level %d's look, no ring" % level)


## Regression (the owner's playtest, 2026-12-04): after ring 1 and after ring 2 nothing stays lit or
## marked on the ground: every mote and rune of a small mask is drawn transparent, near the origin and
## far, as the rings have passed and before ring 3.
func test_nothing_is_left_lit_after_rings_1_and_2() -> void:
	var mask: FieldLook.Mask = _mask(120, 120)
	for y in range(0, 120, 3):
		for x in range(0, 120, 3):
			_put(mask, Vector2i(x, y), FieldLook.KIND_MOTE if (x + y) % 2 == 0 else FieldLook.KIND_RUNE, 3, _phase(0) if (x + y) % 2 == 0 else 1)
	var rings := FieldLook.Rings.new()
	rings.centre = mask.world_of(Vector2i(60, 60))
	for reached in [1, 2]:
		rings.reached = reached
		var lit: int = 0
		for y in 120:
			for x in 120:
				if FieldLook.pixel_colour(mask, rings, Vector2i(x, y)).a > 0.0:
					lit += 1
		check_equal(lit, 0, "nothing drawn after ring %d" % reached)
	# A ring 2 passing: only its front's bands, nothing behind them.
	rings.reached = 1
	rings.ring = 2
	rings.radius = 50.0
	rings.clip = 50.0
	var checked: int = 0
	for y in 120:
		for x in 120:
			var p := Vector2i(x, y)
			var behind: float = rings.radius - mask.world_of(p).distance_to(rings.centre)
			if behind > FieldLook.FRONT_HALF and FieldLook.kind_of(mask.grey(p)) in [FieldLook.KIND_MOTE, FieldLook.KIND_RUNE]:
				checked += 1
				if FieldLook.pixel_colour(mask, rings, p).a > 0.0:
					check(false, "dark behind ring 2's front at %s" % p)
	check(checked > 50, "motes and runes behind its front looked at (%d)" % checked)
	var front: int = 0
	for x in range(60, 120):
		if FieldLook.pixel_colour(mask, rings, Vector2i(x, 60)).a > 0.0:
			front += 1
	check(front > 0, "and its front itself lit (%d pixels on a line out)" % front)


func test_one_mote_in_about_60_shimmers_and_it_twinkles_on_feels_clock() -> void:
	for clock: float in [0.0, 3.7, 61.0]:
		var shimmering: int = 0
		for phase in range(1, 256):
			if FieldLook.shimmers(phase, clock):
				shimmering += 1
		check_equal(shimmering, FieldLook.SHIMMER_PHASES, "%d of 255 phases shimmer at %s s: about one in 64" % [FieldLook.SHIMMER_PHASES, clock])
	var at_0: Array[bool] = []
	var held: Array[bool] = []
	var later: Array[bool] = []
	for phase in range(1, 256):
		at_0.append(FieldLook.shimmers(phase, 1.0))
		held.append(FieldLook.shimmers(phase, 1.0 + FieldLook.TWINKLE_SECONDS * 0.5))
		later.append(FieldLook.shimmers(phase, 1.0 + FieldLook.TWINKLE_SECONDS * 3.0))
	check_equal(held, at_0, "within a twinkle step (or paused: the clock still) it holds")
	check(later != at_0, "a step later other motes shimmer")
	check_equal(FieldLook.rest_level(false, 1, 0.0, 3), FieldLook.DIM, "a shimmering mote at dim (its shadow)")
	check_equal(FieldLook.colour_of(FieldLook.DIM, false, 0, 0), Palette.shades_of(&"fire")[0], "dim is the family's shadow")


func test_an_excited_mote_lights_one_empty_neighbour_a_level_dimmer() -> void:
	var mask: FieldLook.Mask = _mask(16, 16)
	var rings := FieldLook.Rings.new()
	rings.reached = 3
	var mote := Vector2i(6, 6)
	var phase: int = _phase(0)
	_put(mask, mote, FieldLook.KIND_MOTE, 3, phase)
	mask.glow[0] = FieldLook.LIT
	var lit: Array[Vector2i] = []
	for y in 16:
		for x in 16:
			if Vector2i(x, y) != mote and FieldLook.pixel_colour(mask, rings, Vector2i(x, y)).a > 0.0:
				lit.append(Vector2i(x, y))
	check_equal(lit, [mote + Vector2i(1, 0)] as Array[Vector2i], "lit, it lights exactly the pixel on its side (right)")
	check_equal(FieldLook.pixel_colour(mask, rings, mote + Vector2i(1, 0)), Palette.shades_of(&"ice")[1], "a level dimmer: half, its family's base")
	# Its side turns a quarter every sixth of a second, and holds while the clock does.
	var sides: Array[Vector2i] = []
	for k in 4:
		rings.clock = (float(k) + 0.5) / FieldLook.JITTER_TURNS
		for side in 4:
			if FieldLook.pixel_colour(mask, rings, mote + FieldLook.SIDES[side]).a > 0.0:
				sides.append(FieldLook.SIDES[side])
	check_equal(sides, FieldLook.SIDES, "right, down, left, up, a sixth of a second each")
	# Below half it lights nothing; a rune never jitters; never onto a mote, a rune or off the island.
	rings.clock = 0.0
	mask.glow[0] = FieldLook.DIM
	check_equal(FieldLook.pixel_colour(mask, rings, mote + Vector2i(1, 0)).a, 0.0, "fallen below half: gone")
	mask.glow[0] = FieldLook.FLARE
	_put(mask, mote + Vector2i(1, 0), FieldLook.KIND_RUNE, 3, 1)
	rings.reached = 2
	check_equal(FieldLook.pixel_colour(mask, rings, mote + Vector2i(1, 0)), FieldLook.colour_of(FieldLook.FLARE, true, 3, 0), "a rune's pixel keeps its own look")
	_put(mask, mote + Vector2i(1, 0), FieldLook.KIND_NOTHING, 0, 0)
	check_equal(FieldLook.pixel_colour(mask, rings, mote + Vector2i(1, 0)).a, 0.0, "never off the island (not the free floor)")
	_put(mask, mote + Vector2i(1, 0), FieldLook.KIND_FREE, 0, 255)
	# Two lighting one pixel: the higher wins (the one on its right in a flared texel of its own).
	var other := mote + Vector2i(2, 0)
	_put(mask, other, FieldLook.KIND_MOTE, 0, _phase(2))
	var shared := mote + Vector2i(1, 0)
	mask.glow[0] = FieldLook.LIT
	mask.glow[1] = FieldLook.FLARE
	check_equal(FieldLook.pixel_colour(mask, rings, shared), Palette.shades_of(&"fire")[2], "the higher of two wins: the flared one's lit")
	# A rune lit never lights a neighbour.
	var runes: FieldLook.Mask = _mask(16, 16)
	_put(runes, mote, FieldLook.KIND_RUNE, 1, 1)
	runes.glow[0] = FieldLook.FLARE
	var around: int = 0
	for side in 4:
		if FieldLook.pixel_colour(runes, rings, mote + FieldLook.SIDES[side]).a > 0.0:
			around += 1
	check_equal(around, 0, "a rune never jitters")


func test_the_colours_of_the_levels_and_the_spells() -> void:
	check_equal(FieldLook.colour_of(FieldLook.FLARE, false, 2, 5), Palette.WHITE_HOT, "flare is Bone's light, whatever lit it")
	check_equal(FieldLook.colour_of(FieldLook.LIT, false, 2, 0), Palette.shades_of(&"arc")[2], "lit: its family's light")
	check_equal(FieldLook.colour_of(FieldLook.HALF, false, 2, 0), Palette.shades_of(&"arc")[1], "half: its base")
	var fire: int = FieldLook.spell_of(Palette.shades_of(&"fire")[1])
	check_equal(FieldLook.SPELL_RAMPS[fire - 1], &"fire", "a fire core matches Fire")
	check_equal(FieldLook.colour_of(FieldLook.LIT, false, 3, fire), Palette.shades_of(&"fire")[2], "a shot's mote at lit in its ramp's light")
	check_equal(FieldLook.colour_of(FieldLook.HALF, true, 3, fire), Palette.shades_of(&"fire")[1], "and at half its base, a rune too")
	check_equal(FieldLook.colour_of(FieldLook.DIM, false, 3, fire), Palette.shades_of(&"ice")[0], "from dim down its own family's shadow")
	check_equal(FieldLook.SPELL_RAMPS[FieldLook.spell_of(Color.WHITE) - 1], &"bone", "white matches Bone")
	var oil: int = FieldLook.SPELL_RAMPS.find(&"oil") + 1
	check_equal(FieldLook.spell_base(oil), Palette.shades_of(&"oil")[2], "a ramp too dark to read gives its light at half too")
	check(FieldLook.SPELL_RAMPS.size() < 31, "fewer than 31 ramps")
	check_equal(FieldLook.SPELL_RAMPS.size() + 1, 15, "the shader's spell arrays (15: index 0 unused) hold every ramp")
	for ramp: StringName in FieldLook.SPELL_RAMPS:
		check(not Palette.OWNED.has(ramp) or ramp == &"blight", "%s: no player's colour on the floor" % ramp)


func test_a_runes_dim_is_the_floors_painted_one() -> void:
	var mask: Image = (load("res://art/grounds/hub/hub_ground_field@2x.png") as Texture2D).get_image()
	var floor_image: Image = (load("res://art/grounds/hub/hub_ground_floor@2x.png") as Texture2D).get_image()
	floor_image.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = mask.get_data()
	var seen: Dictionary = {}
	var p: int = 0
	var step: int = 97
	while p < mask.get_width() * mask.get_height() and seen.size() < 5:
		if data[p * 2] & 3 == FieldLook.KIND_RUNE:
			var family: int = FieldLook.family_of(data[p * 2])
			var painted: Color = floor_image.get_pixel(p % mask.get_width(), p / mask.get_width())
			if not seen.has(family):
				seen[family] = true
				check_equal(FieldLook.colour_of(FieldLook.DIM, true, family, 0).to_html(false), painted.to_html(false), "family %d: the shader's dim for a rune is the floor's painted one" % family)
		p += step
	check(seen.size() >= 3, "runes of several families found (%d)" % seen.size())
	var ground: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/grounds/%s/ground.json" % HubShape.data["ground"]))
	check_equal("#" + FieldLook.FLOOR.to_html(false), ground["base"], "the floor's colour is the hub's ground material's")


func test_the_reach_table_matches_the_staffs() -> void:
	var spells: Node = root.get_node("Spells")
	for staff in 3:
		var held: StaffCards = KEEPER.staffs[staff]
		var compiled: CompiledStaff = spells.call(&"compile_staff", held.cards, held.staff, KEEPER.stats.spell_scale)
		var spell: CompiledSpell = compiled.nodes[0]
		check(absf(spell.speed * spell.lifetime - HubFieldScript.REACH[staff]) < 1.0, "ring %d reaches %s (the table %s)" % [staff + 1, spell.speed * spell.lifetime, HubFieldScript.REACH[staff]])


# --- The glow field --------------------------------------------------------------------------------

func test_a_stamp_climbs_a_level_a_frame_and_falls_every_0_15_s() -> void:
	var glow: FieldGlow = _glow()
	var t: int = glow.texel_at(Vector2(400, 400))
	check(glow.stamp(t, FieldLook.FLARE, 0, FieldGlow.Source.WALK), "stamped")
	var climb: Array[int] = []
	for i in 3:
		glow.step(DT)
		climb.append(glow.level_of(t))
	check_equal(climb, [FieldLook.HALF, FieldLook.LIT, FieldLook.FLARE], "rest, half, lit, flare: a frame each (Smooth)")
	var falls: Array[int] = []
	var frames: int = 0
	while glow.level_of(t) > FieldLook.REST and frames < 200:
		var was: int = glow.level_of(t)
		glow.step(DT)
		frames += 1
		if glow.level_of(t) != was:
			falls.append(frames)
	check_equal(falls.size(), 4, "flare, lit, half, dim, rest: a step at a time")
	check(falls.size() >= 2 and falls[1] - falls[0] >= 8 and falls[1] - falls[0] <= 10, "a step every 0.15 s (%s frames)" % [falls])
	check_equal(glow.walk_count, 0, "at rest it leaves its list")


func test_the_level_then_newer_rule_and_walking_winning_what_it_lights_higher() -> void:
	var glow: FieldGlow = _glow()
	var t: int = glow.texel_at(Vector2(500, 500))
	glow.stamp(t, FieldLook.LIT, 4, FieldGlow.Source.SHOT)
	check(not glow.stamp(t, FieldLook.HALF, 7, FieldGlow.Source.SHOT), "a lower stamp does not take it")
	check_equal(glow.colour_of(t), 4, "its colour kept")
	check(glow.stamp(t, FieldLook.LIT, 7, FieldGlow.Source.RIPPLE), "an equal one takes it")
	check_equal(glow.colour_of(t), 7, "its colour the newer")
	check(glow.stamp(t, FieldLook.FLARE, 0, FieldGlow.Source.WALK), "walking higher takes it")
	check_equal(glow.colour_of(t), 0, "in the field's own colour")
	check_equal([glow.walk_count, glow.spell_count], [0, 1], "refreshed in place on the spells' list")


func test_a_walking_disc_flares_under_the_feet_lit_and_half_by_distance() -> void:
	var glow: FieldGlow = _glow()
	var at := Vector2(402.0, 402.0)
	var used: int = glow.disc(at, HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, HubFieldScript.WALK_BUDGET)
	check(used > 20 and used <= 40, "a disc of about 30 texels (%d)" % used)
	check_equal(glow.target_of(glow.texel_at(at)), FieldLook.FLARE, "flare under the feet")
	check_equal(glow.target_of(glow.texel_at(at + Vector2(4.0, 0.0))), FieldLook.LIT, "lit within 6")
	check_equal(glow.target_of(glow.texel_at(at + Vector2(10.0, 0.0))), FieldLook.HALF, "half within 12")
	check_equal(glow.target_of(glow.texel_at(at + Vector2(16.0, 0.0))), FieldLook.REST, "nothing past it")
	glow.disc(at + Vector2(8.0, 0.0), HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, HubFieldScript.WALK_BUDGET)
	check_equal(glow.target_of(glow.texel_at(at + Vector2(8.0, 0.0))), FieldLook.FLARE, "where two overlap the highest wins")
	check_equal(glow.target_of(glow.texel_at(at)), FieldLook.FLARE, "and the first's flare stays")


# --- Spells ----------------------------------------------------------------------------------------

func test_a_shots_trail_is_unbroken_and_a_new_seq_starts_a_new_one() -> void:
	var glow: FieldGlow = _glow()
	var spells := FieldSpells.new()
	var shots := FakeShots.new(4)
	spells.fit_shots(4)
	shots.alive[1] = 1
	shots.seq[1] = 7
	shots.core[1] = Palette.shades_of(&"fire")[1]
	var gaps: int = 0
	for frame in 20:
		shots.at[1] = Vector2(300.0 + frame * 10.0, 300.0)
		spells.step(glow, DT, shots, 99)
	for x in range(300, 490, 4):
		if glow.target_of(glow.texel_at(Vector2(x, 300.0))) == FieldLook.REST:
			gaps += 1
	check_equal(gaps, 0, "a shot reached every frame leaves an unbroken trail")
	check_equal(FieldLook.SPELL_RAMPS[glow.colour_of(glow.texel_at(Vector2(400, 300))) - 1], &"fire", "in its core colour's ramp")
	shots.seq[1] = 8
	shots.at[1] = Vector2(300.0, 600.0)
	spells.step(glow, DT, shots, 99)
	check_equal(glow.target_of(glow.texel_at(Vector2(390.0, 450.0))), FieldLook.REST, "a reused slot does not draw a line from the old shot")
	check_equal(glow.target_of(glow.texel_at(Vector2(300.0, 600.0))), FieldLook.FLARE, "it starts where the new shot is")
	shots.actor[1] = 99
	shots.at[1] = Vector2(340.0, 600.0)
	spells.step(glow, DT, shots, 99)
	check_equal(glow.target_of(glow.texel_at(Vector2(340.0, 600.0))), FieldLook.REST, "the guide's shots stamp nothing")


func test_each_ripple_cue_ripples_to_its_reach() -> void:
	for cue: StringName in FieldSpells.RIPPLE_CUES:
		var hit: bool = FieldSpells.RIPPLE_CUES[cue] != FieldSpells.BLAST
		check_equal(FieldSpells.reach_of(cue, 40.0), 16.0 if hit else 60.0, "%s at size 40" % cue)
		if not hit:
			check_equal(FieldSpells.reach_of(cue, 0.0), 32.0, "%s of no size: 32" % cue)
			check_equal(FieldSpells.reach_of(cue, 200.0), 96.0, "%s: at most 96" % cue)
	check_equal(FieldSpells.reach_of(&"heal", 40.0), 0.0, "an unlisted cue ripples nothing")
	var glow: FieldGlow = _glow()
	var spells := FieldSpells.new()
	spells.hear(&"blast", Vector2(600, 600), 40.0, Palette.shades_of(&"void")[1])
	for frame in 30:
		spells.step(glow, DT, null, -1)
	check_equal(glow.target_of(glow.texel_at(Vector2(600, 600))), FieldLook.FLARE, "it flares from its centre")
	check(glow.target_of(glow.texel_at(Vector2(656, 600))) > FieldLook.REST or glow.level_of(glow.texel_at(Vector2(656, 600))) > FieldLook.REST, "out to 1.5 times its size")
	check_equal(glow.target_of(glow.texel_at(Vector2(680, 600))), FieldLook.REST, "and no further")
	check_equal(FieldLook.SPELL_RAMPS[glow.colour_of(glow.texel_at(Vector2(640, 600))) - 1], &"void", "in its tint's ramp")
	check_equal(spells.ripple_on.count(1), 0, "done at its reach")


func test_a_ripples_band_is_every_texel_between_its_radii() -> void:
	var glow: FieldGlow = _glow()
	var spells := FieldSpells.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wrong: int = 0
	for k in 60:
		var centre := Vector2(rng.randf_range(-20.0, 1620.0), rng.randf_range(-20.0, 1100.0))
		var inner: float = rng.randf_range(-1.0, 90.0)
		var outer: float = inner + rng.randf_range(0.1, 6.0)
		var want: int = 0
		for y in glow.height:
			for x in glow.width:
				var d: float = (glow.origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * FieldGlow.CELL).distance_to(centre)
				if d > inner and d <= outer:
					want += 1
		if spells._band(glow, centre, inner, outer, false, 0) != want:
			wrong += 1
		if want > FieldSpells.most_in_band(inner, outer):
			wrong += 1
	check_equal(wrong, 0, "the band walked by its strips holds every texel a whole scan finds, and no other, within its most")


func test_a_hit_and_a_blast_at_one_place_ripple_once_and_a_ninth_takes_the_nearest_end() -> void:
	var spells := FieldSpells.new()
	var glow: FieldGlow = _glow()
	spells.hear(&"hit", Vector2(500, 500), 0.0, Color.WHITE)
	spells.hear(&"blast", Vector2(504, 500), 20.0, Color.WHITE)
	spells.hear(&"hit", Vector2(800, 500), 0.0, Color.WHITE)
	spells.step(glow, DT, null, -1)
	check_equal(spells.ripples_begun, 2, "the blast and the far hit; the blast's own hit ripples once")
	var fresh := FieldSpells.new()
	for i in 8:
		fresh.hear(&"blast", Vector2(200 + i * 100, 300), 60.0, Color.WHITE)
	fresh.step(glow, DT, null, -1)
	for frame in 10:
		fresh.step(glow, DT, null, -1)
	fresh.hear(&"hit", Vector2(200, 800), 0.0, Color.WHITE)
	var nearest: int = 0
	for r in FieldSpells.RIPPLES:
		if fresh.ripple_reach[r] - fresh.ripple_done[r] < fresh.ripple_reach[nearest] - fresh.ripple_done[nearest]:
			nearest = r
	fresh.step(glow, 0.0, null, -1)
	check_equal(fresh.ripple_at[nearest], Vector2(200, 800), "a ninth takes the place of the one nearest its end")


func test_a_storm_stays_within_its_budgets_and_keeps_the_walking_trails_whole() -> void:
	var glow: FieldGlow = _glow()
	var spells := FieldSpells.new()
	var shots := FakeShots.new(1000)
	spells.fit_shots(1000)
	for s in 1000:
		shots.alive[s] = 1
		shots.seq[s] = s + 1
		shots.core[s] = Palette.shades_of(FieldLook.SPELL_RAMPS[s % FieldLook.SPELL_RAMPS.size()])[1]
	var walking: Array[int] = []
	var most_shot: int = 0
	var most_ripple: int = 0
	var put_out_early: bool = false
	var sampled_full: int = 0
	var feet_lit: bool = true
	for frame in 120:
		for s in 1000:
			shots.at[s] = Vector2(40.0 + (s % 40) * 38.0 + frame * 3.0, 40.0 + (s / 40) * 40.0)
		if frame % 15 == 0:
			for b in 8:
				spells.hear(&"nova", Vector2(200 + b * 150, 500), 90.0, Color.WHITE)
		var before: PackedByteArray = glow.bytes.duplicate() if frame % 20 == 0 else PackedByteArray()
		var listed: int = glow.spell_count
		glow.disc(Vector2(800.0 + frame, 1000.0), HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, HubFieldScript.WALK_BUDGET)
		spells.step(glow, DT, shots, -1)
		most_shot = maxi(most_shot, spells.shot_used)
		most_ripple = maxi(most_ripple, spells.ripple_used)
		glow.step(DT)
		walking.append(glow.walk_count)
		if glow.level_of(glow.texel_at(Vector2(800.0 + frame, 1000.0))) < FieldLook.HALF:
			feet_lit = false
		if listed >= FieldGlow.SPELL_ENTRIES and frame % 20 == 0:
			sampled_full += 1
			for i in glow.bytes.size():
				# A lit texel only steps down a level at a time: nothing put out at once.
				if (before[i] & 7) > (glow.bytes[i] & 7) + 1:
					put_out_early = true
					break
	check(most_shot <= FieldSpells.SHOT_BUDGET, "at most 1,024 shot texels a frame (%d)" % most_shot)
	check(most_ripple <= FieldSpells.RIPPLE_BUDGET, "at most 1,024 ripple texels a frame (%d)" % most_ripple)
	check(glow.dropped > 0, "the spells' list filled and new stamps were dropped (%d)" % glow.dropped)
	check(sampled_full > 0 and not put_out_early, "with the list full (%d frames sampled) never a lit texel put out early" % sampled_full)
	check(walking.min() > 0 and glow.walk_count <= FieldGlow.WALK_ENTRIES, "the walking trail kept on its own list")
	check(feet_lit, "and the field under the walker's feet lit every frame of the storm")


# --- The low-effects path --------------------------------------------------------------------------

func test_the_low_effects_list_draws_lit_and_flare_in_order_never_past_600() -> void:
	var image: Image = (load("res://art/grounds/hub/hub_ground_field@2x.png") as Texture2D).get_image()
	var glow: FieldGlow = _glow()
	var low: FieldLow = own(FieldLow.new()) as FieldLow
	low.use_mask(image.get_data(), image.get_width(), image.get_height(), 2, ROOM.position, glow.width, glow.height)
	# The places' runes round the circle (800, 560) lit by walking, then a storm of shots and ripples.
	for i in 6:
		glow.disc(Vector2(800.0 + 74.0, 560.0 + i * 4.0), HubFieldScript.WALK_LIT, HubFieldScript.WALK_HALF, 200)
	for k in 3:
		glow.step(DT)
	low.step(glow)
	check(low.items > 0 and low.items == low.walk_items, "walking's motes and runes drawn (%d)" % low.items)
	var runes: int = 0
	var only_lit: bool = true
	for i in low.items:
		if (low.item_entry[i] >> 26) & 1 != 0:
			runes += 1
		var c: Color = low.item_colour[i]
		if c != Palette.WHITE_HOT and not Palette.MATERIALS.values().any(func(s: Array) -> bool: return s[2] == c):
			only_lit = false
	check(runes > 0, "the circle's runes too (%d)" % runes)
	check(only_lit, "only lit and flare colours (a light shade or white): no half, dim, jitter or shimmer")
	for s in 2000:
		glow.stamp(glow.texel_at(Vector2(100.0 + (s % 50) * 24.0, 200.0 + (s / 50) * 16.0)), FieldLook.FLARE, 3, FieldGlow.Source.SHOT)
	for s in 300:
		glow.stamp(glow.texel_at(Vector2(110.0 + (s % 30) * 24.0, 210.0 + (s / 30) * 16.0)), FieldLook.FLARE, 5, FieldGlow.Source.RIPPLE)
	for k in 3:
		glow.step(DT)
	for frame in 20:
		low.step(glow)
	check(low.items <= FieldLow.MOST, "never past 600 (%d)" % low.items)
	check(low.walk_items <= FieldLow.WALK_MOST and low.ripple_items <= FieldLow.RIPPLE_MOST, "walking up to 300, ripples up to 150 (%d, %d)" % [low.walk_items, low.ripple_items])
	check(low.shot_items > 0 and low.walk_items + low.ripple_items + low.shot_items == low.items, "the shots with what is left, in that order")
	# A walking stamp refreshing a texel of the spells' list in place is drawn too (with the shots).
	var fresh_glow: FieldGlow = _glow()
	var at := Vector2(800.0 + 74.0, 560.0)
	fresh_glow.stamp(fresh_glow.texel_at(at), FieldLook.LIT, 3, FieldGlow.Source.SHOT)
	fresh_glow.stamp(fresh_glow.texel_at(at), FieldLook.FLARE, 0, FieldGlow.Source.WALK)
	for k in 3:
		fresh_glow.step(DT)
	low.step(fresh_glow)
	check(low.items > 0 and low.walk_items == 0, "a walked texel on the spells' list still drawn (%d)" % low.items)


# --- In the hub --------------------------------------------------------------------------------------

func test_the_sprite_lies_at_the_floors_place_and_size_at_each_detail() -> void:
	_start()
	_frames(2)
	check(field.in_hub, "the field is the hub's")
	var floor_node := flow.world_parent.find_child("Floor", true, false) as Sprite2D
	check(floor_node != null, "the hub's floor found")
	var floor_rect := Rect2(floor_node.global_position, floor_node.texture.get_size() * floor_node.global_scale)
	for detail: int in [1, 2]:
		field.fit_detail(detail)
		var sprite: Sprite2D = field.sprite()
		var rect := Rect2(sprite.global_position, sprite.texture.get_size() * sprite.scale)
		check_equal(rect, floor_rect, "at %dx: the floor's place and size" % detail)
		check_equal(ArtDetail.of(sprite.texture), detail, "the mask of that detail")
	field.fit_detail(HubFieldScript.DETAIL)


func test_nothing_is_lit_before_the_awakening_and_walking_lights_after_it() -> void:
	var keeper: Actor = _start()
	_frames(2)
	input.send_virtual(0, &"move_right", 1.0)
	_frames(20)
	check_equal(field.glow.walk_count, 0, "nothing lit by walking in the dark")
	check(not field.sprite().visible, "nothing of the field drawn before ring 1")
	for level: int in [1, 2]:
		events.awakening_level.emit(level)
		_frames(10)
		check_equal(field.glow.walk_count, 0, "nor after awakening_level(%d)" % level)
		check_equal(field.rings.reached, level, "level %d told" % level)
		check_equal(field.rings.ring, 0, "and no ring replayed")
		check(not field.sprite().visible, "and nothing drawn: rings 1 and 2 leave the ground dark")
	events.awakening_level.emit(3)
	_frames(10)
	check(field.glow.walk_count > 0, "walking on after awakening_level(3) (%d)" % field.glow.walk_count)
	check(field.sprite().visible, "the field drawn")
	events.awakening_level.emit(0)
	_frames(1)
	check_equal([field.glow.walk_count, field.glow.spell_count, field.rings.reached], [0, 0, 0], "a new landing clears every stamp")
	input.send_virtual(0, &"move_right", 0.0)
	check(keeper != null, "the Runekeeper stands in the hub")


func test_the_pulses_wake_it_and_stamp_nothing_and_change_no_hash() -> void:
	var keeper: Actor = _start()
	var levels: Array[int] = []
	var hashes: Array[int] = []
	var most_spells: int = 0
	var dropped_before: int = field.glow.dropped
	var begun_before: int = field.field_spells.ripples_begun
	for pulse in 3:
		combat.call("hit", ActorsScript.NONE, keeper, 1.0)
		var saw_ring: bool = false
		for i in [AFTER_PULSE_1, AFTER_PULSE_2, REVEAL_FRAMES][pulse]:
			tick.run(DT)
			var before: int = SimHash.whole(SimHash.areas(tick.state_areas()))
			feel.call(&"step", DT)
			hashes.append(SimHash.whole(SimHash.areas(tick.state_areas())) - before)
			if field.rings.ring == pulse + 1:
				saw_ring = true
			most_spells = maxi(most_spells, field.glow.spell_count)
		check(saw_ring, "ring %d drawn from the live pulse" % (pulse + 1))
		levels.append(field.rings.reached)
	check_equal(levels, [1, 2, 3], "each pulse's level reached as its ring ends")
	check_equal([most_spells, field.glow.dropped - dropped_before, field.field_spells.ripples_begun - begun_before], [0, 0, 0], "the guide's pulses (and their blasts) stamp nothing, at any frame")
	check(field.awake, "awake after pulse 3")
	check(hashes.all(func(h: int) -> bool: return h == 0), "the field changes nothing in the game's hash")


func test_no_allocation_a_frame_over_a_minute_of_four_wizards_walking() -> void:
	_start(4)
	events.awakening_level.emit(3)
	events.effects_changed.emit(EffectsSetting.LOW)
	_frames(30)
	events.effects_changed.emit(EffectsSetting.HIGH)
	var ways: Array[StringName] = [&"move_right", &"move_down", &"move_left", &"move_up"]
	# The game itself grows a little as four wizards walk (with the field off too): the field's share
	# is what the half with it on grows past the half with it off. (The engine's counts see objects and
	# memory kept; an array made and let go in a frame is caught by reading the step's code, which makes
	# none: the colours are tables, the lists and pools are made once.) The low path's mask is read in the
	# first low frame before the halves are measured.
	var grown_objects: Array[int] = []
	var grown_memory: Array[int] = []
	var most_walk: int = 0
	for half in 2:
		field.in_hub = half == 1
		var objects: int = 0
		var memory: int = 0
		for second in 30:
			for seat in 4:
				for way in ways:
					input.send_virtual(seat, way, 1.0 if way == ways[(second / 2 + seat) % 4] else 0.0)
			# The second half of each half at low effects; blasts every quarter second throughout.
			if second == 15 or second == 0:
				events.effects_changed.emit(EffectsSetting.LOW if second == 15 else EffectsSetting.HIGH)
			for frame in 60:
				if frame % 15 == 0:
					events.cue_shown.emit(-1, &"blast", Vector2(700.0 + frame * 4.0, 640.0), Vector2.RIGHT, 40.0, Color(1.0, 0.4, 0.1), 0)
				tick.run(DT)
				feel.call(&"step", DT)
				most_walk = maxi(most_walk, field.walk_used)
			if second == 2:
				objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
				memory = int(Performance.get_monitor(Performance.MEMORY_STATIC))
		grown_objects.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects)
		grown_memory.append(int(Performance.get_monitor(Performance.MEMORY_STATIC)) - memory)
	events.effects_changed.emit(EffectsSetting.HIGH)
	check(field.glow.walk_count > 0, "the wizards' trails lit")
	check(field.field_spells.ripples_begun > 0, "the blasts rippled")
	check(field.low_path().has_mask(), "the low-effects path drew")
	check(most_walk <= HubFieldScript.WALK_BUDGET, "at most 160 walking texels a frame (%d)" % most_walk)
	check(field.glow.walk_count <= FieldGlow.WALK_ENTRIES and field.glow.spell_count <= FieldGlow.SPELL_ENTRIES, "neither list past its size")
	check(grown_objects[1] <= grown_objects[0] + 4, "no object made a frame by the field (grown off %d, on %d)" % grown_objects)
	check(grown_memory[1] <= grown_memory[0] + 256 * 1024, "no memory taken a frame by the field (grown off %d, on %d)" % grown_memory)


func test_a_real_shot_leaves_a_trail_in_its_core_colour_in_the_hub() -> void:
	_start()
	events.awakening_level.emit(3)
	_frames(5)
	var pm: Node = root.get_node("Projectiles")
	var wizard: Actor = flow.call("get_wizard", 0)
	var slot: int = pm.call("spawn", wizard.id, Vector2(700.0, 600.0), Vector2(240.0, 0.0), 0.5, 4.0, 0)
	check(slot >= 0, "a shot flies")
	pm.call("set_core", slot, Palette.shades_of(&"fire")[1])
	var most: int = 0
	for i in 20:
		_frames(1)
		most = maxi(most, field.glow.spell_count)
	check(most > 0, "its motes lit behind it (%d texels)" % most)
	var gaps: int = 0
	for x in range(708, 760, 4):
		var t: int = field.glow.texel_at(Vector2(x, 600.0))
		if field.glow.level_of(t) == FieldLook.REST and field.glow.target_of(t) == FieldLook.REST:
			gaps += 1
		elif FieldLook.SPELL_RAMPS[field.glow.colour_of(t) - 1] != &"fire":
			gaps += 1
	check_equal(gaps, 0, "an unbroken trail in Fire's ramp")
