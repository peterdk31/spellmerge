extends "res://tests/support/relic_rig.gd"
## The Big Bang (content/relics/big_bang/; the owner, 2026-12-03: "When a black hole dies, whatever it
## consumed explodes violently outwards", "One big blast"): a card change raising the black hole's
## `collapse_bang` by one a copy, which its collapse reads (core/spells/carriers/black_hole.gd, H9):
## harder with no most, wider and throwing harder the more it swallowed (held only by technical bounds),
## and a bigger look. A hole that ate nothing is still a bit stronger; no other card changes; copies
## stack, bounded.
const ID: StringName = &"big_bang"
## The radius of the rig's foe (`_foe`: Combat's row, 10 pixels).
const FOE_RADIUS: float = 10.0
const HOLE: CarrierCard = preload("res://content/spells/carriers/black_hole/black_hole.tres")


func test_it_is_valid_content() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.tier == LootTier.FABLED, "fabled")
	check(relic != null and relic.grafts.is_empty() and relic.card_changes.size() == 1, "one card change, no graft")
	var change: CardChange = relic.card_changes[0] if relic != null else null
	check(change != null and change.applies_to(HOLE), "it changes the black hole")
	check(change != null and not change.applies_to(load("res://content/spells/carriers/bolt/bolt.tres") as SpellComponent), "and no other carrier")


func test_it_raises_the_black_holes_bang_a_copy() -> void:
	var plain: CompiledStaff = _installed(_wizard([&"black_hole"]))
	check_equal(plain.casts[0].group.spells[0].collapse_bang, 0.0, "a plain hole has no bang")
	var body: Actor = _wizard([&"black_hole"], ID)
	check_equal(_installed(body).casts[0].group.spells[0].collapse_bang, 1.0, "one bang with the relic")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(_installed(body).casts[0].group.spells[0].collapse_bang, 2.0, "copies stack: two bangs")
	var bolt: CompiledStaff = _installed(_wizard([&"bolt"], ID))
	check_equal(bolt.casts[0].group.spells[0].collapse_bang, 0.0, "a bolt is as it was")
	check(is_equal_approx(_installed(body).casts[0].mana, plain.casts[0].mana), "free of mana")


func test_a_bang_with_nothing_eaten_is_still_a_bit_stronger() -> void:
	var damage: float = HOLE.base_damage
	var pull: float = HOLE.pull_reach
	var knock: float = HOLE.knockback
	check(CarrierBlackHole.collapse_share(damage, 0.0, 1.0) > CarrierBlackHole.collapse_share(damage, 0.0), "harder")
	var grow: float = CarrierBlackHole.bang_grow(1.0, 0)
	check(grow > 0.0, "it grows a little")
	check(CarrierBlackHole.collapse_reach(pull, grow) > pull * SpellLimits.HOLE_COLLAPSE_REACH, "wider")
	check(CarrierBlackHole.collapse_throw(grow, knock) > SpellLimits.HOLE_BURST_THROW, "throwing harder")
	check_equal(CarrierBlackHole.bang_grow(0.0, 30), 0.0, "no bang: a plain burst, however much it ate")
	check_equal(CarrierBlackHole.collapse_reach(pull, 0.0), pull * SpellLimits.HOLE_COLLAPSE_REACH, "a plain reach")
	check_equal(CarrierBlackHole.collapse_throw(0.0, knock), SpellLimits.HOLE_BURST_THROW, "a plain throw")


func test_it_grows_with_all_it_consumed_with_no_cap() -> void:
	# The owner, 2026-12-04: "Stronger, no cap".
	var damage: float = HOLE.base_damage
	var pull: float = HOLE.pull_reach
	var knock: float = HOLE.knockback
	check_equal(CarrierBlackHole.collapse_share(damage, 100.0), SpellLimits.HOLE_FEED_MOST, "a plain hole stops at its most")
	var fed: float = 1000.0
	var bang: float = CarrierBlackHole.collapse_share(damage, fed, 1.0)
	check(is_equal_approx(bang, SpellLimits.HOLE_COLLAPSE + SpellLimits.HOLE_BANG_BASE + fed / damage * (1.0 + SpellLimits.HOLE_BANG_FEED)), "a bang's has no most (%.0f)" % bang)
	check(CarrierBlackHole.collapse_share(damage, fed * 10.0, 1.0) > bang, "the more it ate, the harder")
	check(CarrierBlackHole.collapse_share(damage, 4.0, 1.0) > CarrierBlackHole.collapse_share(damage, 4.0) + SpellLimits.HOLE_BANG_BASE, "what it ate counts for more")
	var reaches: Array[float] = []
	var throws: Array[float] = []
	for eaten: int in [2, 15, 30]:
		reaches.append(CarrierBlackHole.collapse_reach(pull, CarrierBlackHole.bang_grow(1.0, eaten)))
		throws.append(CarrierBlackHole.collapse_throw(CarrierBlackHole.bang_grow(1.0, eaten), knock))
	check(reaches[0] < reaches[1] and reaches[1] < reaches[2], "its reach widens with all it swallowed, past 20 too (%s)" % [reaches])
	check(throws[0] < throws[1] and throws[1] < throws[2], "and its throw (%s)" % [throws])


func test_only_technical_bounds_hold_it() -> void:
	var most: float = float(SpellLimits.GRAFT_COPIES)
	var spell := CompiledSpell.new()
	spell.collapse_bang = 99.0
	check_equal(CarrierBlackHole.bang_of(spell), most, "copies past GRAFT_COPIES count for nothing")
	var grow: float = CarrierBlackHole.bang_grow(most, 100000)
	check_equal(CarrierBlackHole.collapse_reach(HOLE.pull_reach, grow), SpellLimits.HOLE_BANG_REACH_PX_MOST, "its reach no wider than a room's diagonal")
	check(is_equal_approx(CarrierBlackHole.collapse_throw(grow, HOLE.knockback) * HOLE.knockback, SpellLimits.HOLE_BANG_PUSH_MOST), "its push no faster than a body's walk takes")
	check(is_finite(CarrierBlackHole.collapse_share(HOLE.base_damage, 1.0e9, most)), "its damage a number")


func test_in_play_its_burst_is_wider_harder_and_shows_its_bang() -> void:
	# Where a plain hole bursts, and how wide; then a foe beside that point just past its reach (its body's
	# edge, FOE_RADIUS, a few pixels out of it).
	var probe: Dictionary = _burst_of(&"", Vector2.INF)
	var reach: float = float(probe["reach"])
	check(reach > 0.0, "a plain hole bursts (%.1f px)" % reach)
	var beside: Vector2 = (probe["at"] as Vector2) + Vector2(reach + FOE_RADIUS + 3.0, 0.0)
	var plain: Dictionary = _burst_of(&"", beside)
	var bang: Dictionary = _burst_of(ID, beside)
	check((bang["at"] as Vector2).is_equal_approx(probe["at"] as Vector2), "both holes burst at the same place")
	check(float(bang["reach"]) > reach + 3.0, "the Big Bang's is wider (%.1f px)" % float(bang["reach"]))
	check_equal(plain["bang_cues"], 0, "a plain burst plays no bang")
	check_equal(bang["bang_cues"], 1, "the Big Bang's plays its bang once")
	check_equal(float(plain["lost"]), 0.0, "a plain burst misses the foe beside it")
	check(is_equal_approx(float(bang["lost"]), roundf(HOLE.base_damage * CarrierBlackHole.collapse_share(HOLE.base_damage, 0.0, 1.0))), "the Big Bang's strikes it, harder (%.1f)" % float(bang["lost"]))


## A wizard holding a black hole (with `relic`, or none) casts it down, a foe at `foe_at` (INF: none);
## the hole runs its life out and bursts: {at: where, reach: how wide (its end's size), bang_cues: how
## many bang cues played, lost: the foe's health lost}.
func _burst_of(relic: StringName, foe_at: Vector2) -> Dictionary:
	_world.free_all()
	_world = Fixture.new(root)
	var out: Dictionary = {"at": Vector2.ZERO, "reach": 0.0, "bang_cues": 0, "lost": 0.0}
	var body: Actor = _wizard([&"black_hole"], relic)
	var foe: Node2D = _foe(foe_at) if foe_at.is_finite() else null
	var health: float = _health_of(foe) if foe != null else 0.0
	_world.bus.carrier_ended.connect(func(_by: int, card: StringName, at: Vector2, _dir: Vector2, size: float, _tint: Color, _look: int) -> void:
		if card == &"black_hole":
			out["at"] = at
			out["reach"] = size)
	_world.bus.cue_shown.connect(func(_by: int, cue: StringName, _at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == CarrierBlackHole.BANG_CUE:
			out["bang_cues"] = int(out["bang_cues"]) + 1)
	_cast_out(body, HOLE.lifetime + 1.5)
	if foe != null:
		out["lost"] = health - _health_of(foe)
	return out
