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
	lends.origin = CORNER
	lends.columns = SIDE
	lends.rows = SIDE
	lends.cells.resize(SIDE * SIDE)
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


## Everything else, and whatever carrier comes: in one bed from here to there, what it hits is chilled.
func test_every_carrier_takes_it() -> void:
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
			lost += 1 if _arena.lost(imp) > 0 else 0
			chilled += 1 if _arena.was_given(imp, CHILL) else 0
		check(lost == 0 or chilled == lost, "%s: all it hits is chilled (%d of %d)" % [id, chilled, lost])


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
	_cast(["bolt", "on_hit", "pulse"], 1.0)
	check(_arena.was_given(imp, CHILL), "the bolt chills")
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
