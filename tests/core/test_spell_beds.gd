extends "res://tests/support/suite.gd"
## Flower beds lend their element to every spell that crosses them (CG1,
## docs/milestones/castle-gardens.md; `SpellBeds`, docs/CARRIERS.md, "Flower beds"): when each kind of
## carrier takes it, that a spell with an element then has both, the same for a foe's shot, and that
## a world with no bed costs nothing. The beds here are hand-made maps; the cover that fills them is
## tests/gameplay/cover/test_flower_beds.gd's.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")
const DT: float = 1.0 / 60.0
## The map's room: its corner and size in cells.
const CORNER: Vector2 = Vector2(-320.0, -320.0)
const SIDE: int = 60
## A bed in the way of a cast along +x, and the one the caster stands in.
const AHEAD: Rect2 = Rect2(48.0, -64.0, 32.0, 128.0)
const UNDER: Rect2 = Rect2(-32.0, -32.0, 48.0, 64.0)
const EVERYWHERE: Rect2 = Rect2(-320.0, -320.0, 960.0, 960.0)
## The carriers that hurt nothing in this row: a Bell's hits come only once it is struck, the rest move their caster or stand for others (each has a test of its own here).
const NO_HARM: Array[String] = ["bell", "burrow", "dash", "field", "leap", "portal", "teleport"]
const CHILL: StringName = &"chill"
const BURN: StringName = &"burn"

var _arena: ArenaScript


func before_each() -> void:
	_arena = ArenaScript.new(root)


func after_each() -> void:
	_arena.free_all()


## A new arena, with beds: each [rect, element].
func _beds(beds: Array) -> FloorLends:
	_arena.free_all()
	_arena = ArenaScript.new(root)
	return _lay(beds)


func _lay(beds: Array) -> FloorLends:
	var lends := FloorLends.new()
	lends.lay(CORNER, SIDE, SIDE)
	for bed: Array in beds:
		var rect: Rect2 = bed[0]
		lends.bounds = rect if lends.bounds.size == Vector2.ZERO else lends.bounds.merge(rect)
		if not lends.elements.has(bed[1]):
			lends.elements.append(bed[1])
		for cell in lends.cells.size():
			var middle: Vector2 = CORNER + Vector2(float(cell % SIDE) + 0.5, float(cell / SIDE) + 0.5) * float(CoverLayout.CELL)
			if rect.has_point(middle):
				lends.put(cell, lends.elements.find(bed[1]) + 1)
	_arena.bus.floor_lends_told.emit(0, lends)
	return lends


func _cast(cards: Array, seconds: float = 1.5) -> void:
	_arena.install_cards(0, 0, cards)
	check(_arena.run_until_ready(0, 0) and _arena.cast(0, 0), "%s: cast" % [cards])
	_arena.run(seconds)


## The statuses of the elements asked that `imp` was given.
func _given(imp: Node2D) -> Array[StringName]:
	var given: Array[StringName] = []
	for status: StringName in [BURN, CHILL]:
		if _arena.was_given(imp, status):
			given.append(status)
	return given


## `cards` cast along +x over `beds` at an imp at `at`: what it was given.
func _hits_with(cards: Array, beds: Array, at: Vector2, seconds: float = 1.5) -> Array[StringName]:
	_beds(beds)
	var imp: Node2D = _arena.add_imp(at)
	_cast(cards, seconds)
	check(_arena.lost(imp) > 0, "%s: it hits" % [cards])
	return _given(imp)


# --- When each kind takes it ---------------------------------------------------


func test_what_flies_takes_it_as_it_crosses() -> void:
	for carrier: String in ["bolt", "swap", "rocket", "chakram", "saw", "wisps"]:
		var at: Vector2 = Vector2(64.0 if carrier == "chakram" else 110.0, 0.0)
		var bed: Rect2 = Rect2(16.0, -64.0, 32.0, 128.0) if carrier == "chakram" else AHEAD
		check_equal(_hits_with([carrier], [[bed, &"frost"]], at, 2.5), [CHILL] as Array[StringName], "%s: across the bed it chills" % carrier)
		check_equal(_hits_with([carrier], [[Rect2(48.0, 100.0, 32.0, 32.0), &"frost"]], at, 2.5), [] as Array[StringName], "%s: past a bed beside its way it does not" % carrier)
	_beds([[AHEAD, &"frost"]])
	var imp: Node2D = _arena.add_imp(Vector2(110.0, 0.0))
	_cast(["atom"])
	check_equal(_given(imp), [CHILL] as Array[StringName], "atom: its hits, each under a point, chill")
	check_equal(_hits_with(["bolt"], [[AHEAD, &"frost"]], Vector2(30.0, 0.0)), [] as Array[StringName], "what it hits before the bed gets nothing")


func test_a_beam_takes_it_from_where_it_crosses() -> void:
	_beds([[AHEAD, &"frost"]])
	var before: Node2D = _arena.add_imp(Vector2(28.0, 0.0))
	var after: Node2D = _arena.add_imp(Vector2(120.0, 0.0))
	_cast(["pierce", "beam"], 0.6)
	check(_arena.lost(before) > 0 and _arena.lost(after) > 0, "it hits both")
	check_equal(_given(before), [] as Array[StringName], "before the bed: plain")
	check_equal(_given(after), [CHILL] as Array[StringName], "past it: chilled")


func test_a_beam_has_a_part_for_each_bed_it_crosses() -> void:
	_beds([[Rect2(48.0, -32.0, 16.0, 64.0), &"frost"], [Rect2(96.0, -32.0, 16.0, 64.0), &"fire"]])
	_cast(["beam"], 0.1)
	var beams: CarrierBeam = CarrierBeam.of(_arena.spells)
	check_equal(beams.beam_parts(0), 2, "two parts past its own")
	check(absf(beams.beam_part_from(0, 0) - (48.0 - beams.beam_origin(0).x)) < 0.5, "the first from the bed's edge (%s)" % beams.beam_part_from(0, 0))
	check_equal([beams.beam_part_spell(0, 0).element_ids, beams.beam_part_spell(0, 1).element_ids.size()], [[&"frost"] as Array[StringName], 2], "frost, then both")
	check_equal(beams.beam_elements(0), [] as Array[StringName], "it is itself before them")


func test_a_strike_takes_it_from_the_bed_its_caster_stands_in() -> void:
	for carrier: String in ["katana", "claws", "flail", "hammer", "javelin", "scythe", "whip", "spray", "pulse", "thunderbolt"]:
		var at: Vector2 = Vector2(28.0, 0.0)
		if carrier == "thunderbolt":
			at = Vector2(14.0, 0.0)
		check_equal(_hits_with([carrier], [[UNDER, &"frost"]], at), [CHILL] as Array[StringName], "%s: from in the bed it chills" % carrier)
		check_equal(_hits_with([carrier], [[Rect2(-64.0, 64.0, 32.0, 32.0), &"frost"]], at), [] as Array[StringName], "%s: from beside it, not" % carrier)


func test_what_lands_takes_it_only_where_it_lands() -> void:
	_beds([])
	var landed := PackedVector2Array()
	_arena.bus.carrier_ended.connect(func(_c: int, _card: StringName, at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void: landed.append(at))
	_cast(["lob"], 2.0)
	check(landed.size() > 0, "a lob lands")
	var spot: Vector2 = landed[0]
	var on: Rect2 = Rect2(spot - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
	check_equal(_hits_with(["lob"], [[on, &"frost"]], spot, 2.0), [CHILL] as Array[StringName], "it lands in the bed")
	check_equal(_hits_with(["lob"], [[Rect2(24.0, -32.0, spot.x - 56.0, 64.0), &"frost"]], spot, 2.0), [] as Array[StringName], "flying over one it takes nothing")


## A bell takes it from the bed it lands in, and rings with it: here struck by a plain sweep.
## Every bell of a stack has it at its end too: each one's blast.
func test_stacked_bells_blast_with_what_they_landed_in() -> void:
	_beds([[Rect2(-16.0, -16.0, 32.0, 32.0), &"frost"]])
	var chilled: int = 0
	_cast(["blast", "plus_two", "bell"], 1.0)
	var spells: SpellRuntime = _arena.spells
	var bells: CarrierBell = CarrierBell.of(spells)
	check_equal(bells.bell_stack(0), 3, "three on one spot")
	for i in 3:
		var hit: HitProfile = spells.hit_profile(bells._bl_tag[i], bells._bl_slot[i])
		if hit.element_ids.has(&"frost"):
			chilled += 1
	check_equal(chilled, 3, "each has the bed's frost for its end")


func test_a_bell_rings_with_what_it_landed_in() -> void:
	for beside: bool in [false, true]:
		var spot := Vector2.ZERO
		_beds([[Rect2(spot.x - 16.0, 96.0 if beside else -16.0, 32.0, 32.0), &"frost"]])
		var imp: Node2D = _arena.add_imp(spot + Vector2(0.0, 48.0))
		_cast(["bell"], 1.0)
		_arena.projectiles.sweep(0, Vector2(-44.0, 0.0), Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
		_arena.run(0.5)
		check(_arena.lost(imp) > 0, "it rings")
		check_equal(_given(imp), ([] if beside else [CHILL]) as Array[StringName], "%s the bed" % ("beside" if beside else "in"))


## Everything else, and whatever carrier comes: in one bed from here to there, what it hits is chilled.
func test_every_carrier_takes_it() -> void:
	var idle: Array[String] = []
	for card: Resource in _arena.registry.call(&"get_all", &"spells"):
		if not card is CarrierCard:
			continue
		var id: String = String((card as CarrierCard).id)
		_beds([[EVERYWHERE, &"frost"]])
		var imps: Array[Node2D] = []
		for x in 8:
			imps.append(_arena.add_imp(Vector2(26.0 + 24.0 * float(x), 0.0)))
		_cast([id], 4.0)
		var lost: int = 0
		var chilled: int = 0
		for imp in imps:
			# (By its health itself: one cut of a storm takes less than a whole point.)
			lost += 1 if _arena.combat.health_of(imp) < ArenaScript.IMP_HEALTH else 0
			chilled += 1 if _arena.was_given(imp, CHILL) else 0
		if lost == 0:
			idle.append(id)
		check(lost == 0 or chilled == lost, "%s: all it hits is chilled (%d of %d)" % [id, chilled, lost])
	check_equal(idle, NO_HARM, "the carriers that harm nobody here")


## A dash takes what it crosses, a leap and a teleport what they land in: here two beds, one on the way
## and one round where the caster comes down, and what it is shown ending as.
func test_what_moves_its_caster_takes_it() -> void:
	for carrier: String in ["dash", "leap", "teleport"]:
		var end: Vector2 = _moved(carrier, [])[0]
		check(end.x > 40.0, "%s: it goes somewhere (%s)" % [carrier, end])
		var way: Rect2 = Rect2(16.0, -32.0, 16.0, 64.0)
		var there: Rect2 = Rect2(end - Vector2(8.0, 32.0), Vector2(32.0, 64.0))
		var crossed: Array[StringName] = []
		if carrier == "dash":
			crossed.append(&"frost")
		check_equal(_moved(carrier, [[way, &"frost"]])[1], crossed, "%s: over a bed on its way" % carrier)
		check_equal(_moved(carrier, [[there, &"frost"]])[1], [&"frost"] as Array[StringName], "%s: into a bed" % carrier)


## [where `carrier` left its caster, the element its end is drawn with].
func _moved(carrier: String, beds: Array) -> Array:
	_beds(beds)
	var asked: Array = []
	if carrier == "dash":
		_arena.bus.caster_move_requested.connect(func(_player: int, _mode: StringName, move: Vector2, seconds: float, tag: int) -> void: asked.append_array([move, seconds, tag]))
	else:
		_arena.answer_moves()
	var ended := PackedVector2Array()
	var shown: Array[StringName] = []
	var frost := _arena.registry.call(&"get_resource", &"spells", &"frost") as ElementBase
	_arena.bus.carrier_ended.connect(func(_caster: int, _card: StringName, at: Vector2, _way: Vector2, _size: float, tint: Color, _look: int) -> void:
		ended.append(at)
		if tint == frost.tint and not shown.has(&"frost"):
			shown.append(&"frost"))
	_cast([carrier], 0.0 if carrier == "dash" else 0.8)
	if carrier == "dash":
		# It goes its way over its time, as a wizard's Mover takes it.
		for i in 60:
			if not asked.is_empty():
				break
			_arena.run(DT)
		var steps: int = ceili(float(asked[1]) / DT)
		for i in steps:
			_arena.move_caster(0, (asked[0] as Vector2) * float(i + 1) / float(steps))
			_arena.run(DT)
		_arena.bus.caster_move_finished.emit(0, &"dash", asked[0], asked[2], false)
	return [ended[-1] if not ended.is_empty() else Vector2.ZERO, shown]


## A field and a portal opened in a bed hand its element on with their cards.
func test_what_is_opened_in_a_bed_hands_it_on() -> void:
	_beds([[EVERYWHERE, &"frost"]])
	_cast(["field"], 0.1)
	_arena.install_cards(0, 1, ["portal"])
	check(_arena.cast(0, 1), "the portal is cast")
	var field: CompiledSpell = (_arena.spells.carrier(&"field").get("_fd_spell") as Array)[0]
	check_equal(field.element_ids, [&"frost"] as Array[StringName], "the field's")
	var portals := _arena.spells.carrier(&"portal") as CarrierPortal
	check_equal((portals.get("_pt_spell") as Array)[0].element_ids, [&"frost"] as Array[StringName], "the portal's")


## Every shot out of a portal has what the bed gave the one that went in (a copy of it, as itself).
func test_a_portals_copies_keep_it() -> void:
	for carrier: String in ["bolt", "black_hole"]:
		_beds([[Rect2(-16.0, -32.0, 32.0, 64.0), &"frost"]])
		_arena.install_cards(0, 0, ["plus_two", "portal"])
		_arena.install_cards(0, 1, [carrier])
		var portals := _arena.spells.carrier(&"portal") as CarrierPortal
		check(_arena.cast(0, 0), "the portal is cast")
		check(_arena.cast(0, 1), "the %s is cast" % carrier)
		_arena.run(0.25 if carrier == "bolt" else 1.5)
		check(portals != null, "there is a portal")
		var cold: int = 0
		var out: int = 0
		for slot in 64:
			if _arena.projectiles.is_alive(slot) and _arena.projectiles.get_position_of(slot).length() > 120.0:
				out += 1
				cold += 1 if _arena.spells.hit_profile(_arena.projectiles.get_tag_of(slot), slot).element_ids.has(&"frost") else 0
		check_equal([out, cold], [3, 3], "%s: out of each exit, each cold" % carrier)


## A bed lends an element, never time: a swing whose pose began this tick as its staff compiled it is still that
## swing once a bed has changed its spell (`StaffPoses.leave_rates`), and goes as fast.
func test_a_swing_from_a_bed_is_as_fast_as_without() -> void:
	_beds([[UNDER, &"frost"]])
	_arena.install_cards(0, 0, ["katana"])
	_arena.run(DT)
	var spells := _arena.spells
	var spell: CompiledSpell = spells.profile(spells.current_tag(0, 0))
	var given: CompiledSpell = spells._beds.lent_at(spell, Vector2.ZERO)
	check(given != spell, "the bed changes it")
	var poses: StaffPoses = spells.poses()
	poses.start(0, spell, spells.current_tag(0, 0), 0.0, 0.3, Vector2.RIGHT, 1.0)
	poses._leaving_actor = 0
	poses._leaving_gap = 0.1
	var plain: Vector2 = poses.leave_rates(0, spell, 0.3, true)
	check(plain != Vector2.ONE, "a staff ready again so soon hurries it: %s" % plain)
	check_equal(poses.leave_rates(0, given, 0.3, true), plain, "from the bed as much")


# --- The one rule --------------------------------------------------------------


## As a bolt built with both would (a chill on what burns may react, so what a body ends with is compared).
func test_a_shot_with_an_element_has_both() -> void:
	var built: Array[StringName] = _hits_with(["fire", "frost", "bolt"], [], Vector2(110.0, 0.0))
	var reacted: Array = _arena.reaction_ids()
	check_equal(_hits_with(["fire", "bolt"], [[AHEAD, &"frost"]], Vector2(110.0, 0.0)), built, "fire across frost is a fire and frost bolt")
	check_equal(_arena.reaction_ids(), reacted, "with its reactions")
	check_equal(_hits_with(["bolt"], [[Rect2(32.0, -32.0, 16.0, 64.0), &"fire"], [Rect2(64.0, -32.0, 16.0, 64.0), &"frost"]], Vector2(110.0, 0.0)), built, "a plain one across two beds has both")


func test_its_own_element_adds_nothing() -> void:
	_beds([[AHEAD, &"fire"]])
	var plain: float = _harm(["fire", "bolt"])
	_beds([])
	check_equal(plain, _harm(["fire", "bolt"]), "fire across fire is the same fire")


func _harm(cards: Array) -> float:
	var imp: Node2D = _arena.add_imp(Vector2(110.0, 0.0))
	_cast(cards, 0.6)
	return float(_arena.lost(imp))


func test_every_element_over_every_bed() -> void:
	for of: StringName in [&"fire", &"frost", &"lightning", &"storm", &"water", &"oil", &"void", &"mend"]:
		for bed: StringName in [&"fire", &"frost", &"lightning"]:
			_beds([[AHEAD, bed]])
			var spells := _arena.spells
			_arena.install_cards(0, 0, [of, "slow", "bolt"])
			check(_arena.run_until_ready(0, 0) and _arena.cast(0, 0), "cast")
			var tag: int = spells.current_tag(0, 0)
			var best: Array[StringName] = []
			for i in 90:
				_arena.run(DT)
				for slot in 64:
					if _arena.projectiles.is_alive(slot) and _arena.projectiles.get_tag_of(slot) == tag and spells.hit_profile(tag, slot).element_ids.size() >= best.size():
						best.assign(spells.hit_profile(tag, slot).element_ids)
			check_equal([best.size(), best.has(of), best.has(bed)], [1 if of == bed else 2, true, true], "%s over %s: %s" % [of, bed, best])


## What a trigger lets go is its own spell: it has what it crosses itself.
func test_a_payload_takes_only_what_it_crosses() -> void:
	_beds([[Rect2(32.0, -32.0, 32.0, 64.0), &"frost"]])
	var imp: Node2D = _arena.add_imp(Vector2(110.0, 0.0))
	var beside: Node2D = _arena.add_imp(Vector2(110.0, 18.0))
	_cast(["on_hit", "bolt", "pulse"], 1.0)
	check(_arena.was_given(imp, CHILL), "the bolt chills")
	check(_arena.lost(beside) > 0 and not _arena.was_given(beside, CHILL), "its pulse, past the bed, hits with no chill")
	var profile: CompiledSpell = _arena.spells.profile(_arena.spells.current_tag(0, 0))
	check_equal([profile.element_ids, profile.hit.element_ids], [[] as Array[StringName], [] as Array[StringName]], "the build itself is as it was")


# --- Foes, and no beds ---------------------------------------------------------


func test_a_foes_shot_takes_it_too() -> void:
	_beds([[AHEAD, &"frost"]])
	_arena.add_guard(0, Vector2.ZERO)
	_arena.shoot_at(Vector2(140.0, 0.0), Vector2.ZERO)
	var had: bool = false
	for i in 90:
		_arena.run(DT)
		for slot in 64:
			if _arena.projectiles.is_alive(slot):
				had = had or _arena.spells.hit_profile(_arena.projectiles.get_tag_of(slot), slot).element_ids.has(&"frost")
	check(had, "a foe's bolt across the daisies is cold")


## A leaf and a fish are an orb's shape alone, no element: one that is lent some is an orb of it, not a look with both.
func test_a_leaf_or_a_fish_that_takes_one_is_an_orb_of_it() -> void:
	const Shots := preload("res://core/projectiles/projectile_manager.gd")
	for fish in 3:
		_beds([[AHEAD, &"frost"]])
		var staff: StaffBase = _arena.plain_staff(1)
		staff.throws_orbs = true
		staff.throws_leaves = fish == 0
		staff.throws_fish = fish
		var ids: Array[StringName] = [&"bolt"]
		_arena.spells.install_staff(0, 0, _arena.spells.compile_staff(ids, staff))
		check(_arena.run_until_ready(0, 0) and _arena.cast(0, 0), "cast")
		var looks: Array[int] = []
		for i in 60:
			_arena.run(DT)
			if _arena.projectiles.is_alive(0) and not looks.has(_arena.projectiles.get_look_of(0)):
				looks.append(_arena.projectiles.get_look_of(0))
		check_equal(looks.size(), 2, "its own look, then another")
		check_equal(looks[0], [Shots.LOOK_LEAF, Shots.LOOK_FISH, Shots.LOOK_FISH_CORAL][fish], "its own")
		check(looks[-1] & (Shots.LOOK_FISH_CORAL & ~Shots.LOOK_ORB) == 0 and looks[-1] & ~Shots.LOOK_ORB != 0, "an orb of frost: %s" % [looks])
		after_each()
		before_each()


func test_a_closed_bed_lends_nothing_and_a_world_without_asks_nothing() -> void:
	var lends: FloorLends = _beds([[AHEAD, &"frost"]])
	for cell in lends.cells.size():
		if lends.cells[cell] != 0:
			lends.put(cell, 0)
	var imp: Node2D = _arena.add_imp(Vector2(110.0, 0.0))
	_cast(["bolt"])
	check_equal(_given(imp), [] as Array[StringName], "burnt, frozen or budding: nothing")
	_beds([])
	_arena.bus.floor_lends_told.emit(0, null)
	check(not _arena.spells._beds.live, "with no bed nothing is asked")


func test_the_way_is_read_square_by_square() -> void:
	var lends: FloorLends = _lay([[Rect2(48.0, 0.0, 16.0, 16.0), &"frost"], [Rect2(96.0, 0.0, 16.0, 16.0), &"fire"]])
	var shares := PackedFloat64Array()
	var numbers := PackedByteArray()
	check_equal(lends.crossed(Vector2(0.0, 8.0), Vector2(200.0, 8.0), shares, numbers), 2, "a fast shot jumps over none")
	check(absf(shares[0] - 0.24) < 0.001 and absf(shares[1] - 0.48) < 0.001, "each at its edge: %s" % [shares])
	check_equal(lends.crossed(Vector2(200.0, 8.0), Vector2(0.0, 8.0), shares, numbers), 2, "the other way too")
	check_equal(lends.elements[numbers[0] - 1], &"fire", "the nearer first")
	check_equal(lends.crossed(Vector2(0.0, 40.0), Vector2(200.0, 40.0), shares, numbers), 0, "beside them: none")


## The first shot of a tick to take an element is told of, where it did; a shot that has the element already
## takes nothing.
func test_taking_an_element_is_told_once_a_tick() -> void:
	# [the bed, the cards, how often it is told]: three shots let go in the bed at once are one.
	for row: Array in [[AHEAD, [&"bolt"], 1], [UNDER, [&"bolt"], 1], [UNDER, [&"plus_two", &"bolt"], 1], [AHEAD, [&"fire", &"bolt"], 0]]:
		var told: Array = []
		_beds([[row[0], &"fire"]])
		_arena.bus.element_lent.connect(func(element: StringName, at: Vector2) -> void: told.append([element, at]))
		_cast(row[1])
		check_equal(told.size(), row[2], "%s over %s" % [row[1], row[0]])
		for one: Array in told:
			check(one[0] == &"fire" and (row[0] as Rect2).grow(1.0).has_point(one[1]), "fire, in the bed: %s" % [one])
