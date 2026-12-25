extends "res://tests/support/suite.gd"
## The black hole carrier, its bodies part (docs/milestones/black-hole-carrier.md, step BH1): it opens
## small at its origin, drifts on at its speed and grows to its full size, stopping short of a wall
## (H1, the owner's answer of 2026-12-03); it pulls its caster's foes and no teammate or its caster,
## harder near its core (H2); its core crushes any body in it, its caster's too once it has left it,
## again every tick (H3); it collapses where it was when its shot ends, three times its damage within
## half its pull reach, throwing what is there outward (H6), and not when it is ended quietly; Bigger
## widens its pull with its core; homing creeps it. Its shots part (step BH2): it is a well of the
## projectile manager that follows it; a flying shot of any team in its reach is bent toward it,
## keeping its speed, and slingshots past; one that comes into its core is eaten with no end point and
## feeds its collapse, up to HOLE_FEED_MOST times its damage; one born in its core is spared until it
## has left it; still, circling, held and falling shots are left be; past WELLS_MOST holes the oldest
## collapses early. Its ending (H6): a last suck HOLE_SUCK_PULL times as hard, a freeze that holds
## still and pulls nothing, then its burst; what it eats is in its tally (H8; the props it swallows are
## tested with the props, tests/gameplay/actor/test_prop_state_triggers.gd). Its beams part (step BH3): a beam ends at its core, drawn to its edge, hitting
## nothing beyond it, and feeds it every tick it stays (H5).
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const HOLE: CarrierCard = preload("res://content/spells/carriers/black_hole/black_hole.tres")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const STEP: float = 1.0 / 60.0

var _arena: ArenaScript = null


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


func _holes() -> CarrierBlackHole:
	return CarrierBlackHole.of(_arena.spells)


## Casts `cards` from staff 0 along `dir` and runs on until the hole has opened (its wind-up). With
## `full`, its hole opens at its full size and keeps it but for what it eats (`grow_from` 1: the rules
## of a full hole, apart from its growth over its life, H1).
func _open(cards: Array, dir: Vector2 = Vector2.RIGHT, full: bool = false) -> int:
	var staff: CompiledStaff = _arena.install_cards(0, 0, cards)
	if full:
		staff.casts[0].group.spells[0].grow_from = 1.0
	check(_arena.cast(0, 0, dir), "the hole is cast")
	var steps: int = 0
	while _holes().hole_count() == 0 and steps < 120:
		_arena.run(STEP)
		steps += 1
	check(_holes().hole_count() >= 1, "a hole opened")
	return _holes().hole_slot(0) if _holes().hole_count() > 0 else -1


## Casts `cards` as a full hole (`_open`) and runs on until it is born (`birth_time`); its slot.
func _open_fully(cards: Array) -> int:
	var slot: int = _open(cards, Vector2.RIGHT, true)
	_arena.run(HOLE.birth_time + STEP)
	return slot


## Where the hole in `slot` is now.
func _at(slot: int) -> Vector2:
	return _arena.projectiles.get_position_of(slot)


func test_the_card() -> void:
	check_equal(HOLE.carrier, &"black_hole", "the card names the black hole carrier")
	check_equal(HOLE.rarity, 4, "fabled (the owner's answer 6 of 2026-12-03)")
	check(HOLE.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its description fits the builder")
	check(HOLE.pull_reach > HOLE.radius and HOLE.pull_strength > 0.0, "its pull reaches past its core")
	var problems: Array[Dictionary] = SpellValidator.check_component(HOLE, SpellValidator.load_manifest())
	check(problems.is_empty(), "the validator takes it: %s" % [problems])
	var carrier: Carrier = Carriers.of(&"black_hole")
	var traits: int = CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.WELL | CarrierTraits.STAYS
	check_equal(carrier.traits(), traits, "a rune's traits but GUARD: it eats, it does not block; it flies once born (H1); it pulls (WELL, the AI's); and it stays (Taunt's)")
	check(carrier.uses(CarrierNumbers.SPEED) and carrier.uses(CarrierNumbers.SHOTS) and not carrier.uses(CarrierNumbers.REACH) and not carrier.uses(CarrierNumbers.PIERCE), "speed (its drift) and shots count, reach and pierce do not")
	check(HOLE.grow_from > 0.0 and HOLE.grow_from < 1.0 and HOLE.birth_time > 0.0 and is_zero_approx(HOLE.grow_time), "it is born small, then grows over its life (no grow_time)")
	# Chain flies on the thing that hit, and a black hole is a well that stays, not one that flies at
	# the next foe (the owner, 2026-12-18; CarrierTraits.FLIES).
	for behaviour: int in [ModifierBase.Behaviour.SHIELD, ModifierBase.Behaviour.DEFLECT, ModifierBase.Behaviour.CHAIN]:
		check(not carrier.works(behaviour), "behaviour %d does nothing on it" % behaviour)
	# What changes a flight changes its (the owner, 2026-12-04: "spiral and other projectile modifiers
	# should work for them").
	for behaviour: int in [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.MAGNET, ModifierBase.Behaviour.ORBIT,
			ModifierBase.Behaviour.SPIRAL, ModifierBase.Behaviour.RETURN, ModifierBase.Behaviour.BOUNCE, ModifierBase.Behaviour.LINGER, ModifierBase.Behaviour.GHOST]:
		check(carrier.works(behaviour), "behaviour %d works on it" % behaviour)


func test_a_card_without_a_pull_is_refused() -> void:
	var card: CarrierCard = HOLE.duplicate() as CarrierCard
	card.pull_reach = 0.0
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	var named: bool = false
	for problem: Dictionary in problems:
		named = named or str(problem.get("field", "")) == "pull_reach"
	check(named, "a hole with no pull_reach is a problem: %s" % [problems])


func test_bigger_widens_its_pull_with_its_core() -> void:
	_arena = ArenaScript.new(root)
	var plain: CompiledSpell = _arena.install_cards(0, 0, ["black_hole"]).casts[0].group.spells[0]
	var big: CompiledSpell = _arena.install_cards(0, 1, ["bigger", "black_hole"]).casts[0].group.spells[0]
	check_equal(plain.pull_reach, HOLE.pull_reach, "its card's reach")
	check_equal(plain.pull_strength, HOLE.pull_strength, "and strength")
	check(is_equal_approx(big.pull_reach / plain.pull_reach, big.radius / plain.radius), "Bigger widens both alike (%.1f, %.1f)" % [big.pull_reach, big.radius])
	check(big.pull_reach > plain.pull_reach, "wider")


func test_it_is_born_at_its_origin_then_drifts_and_grows() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open(["black_hole"])
	check(_at(slot).length() < 1.0, "it opens where it is cast from (%s)" % _at(slot))
	check(is_equal_approx(_arena.projectiles.get_radius_of(slot), HOLE.radius * HOLE.grow_from), "a point (%.2f)" % _arena.projectiles.get_radius_of(slot))
	_arena.run(HOLE.birth_time - 0.1)
	check(_at(slot).length() < 0.01, "still while it is born (%s)" % _at(slot))
	check(is_equal_approx(_arena.projectiles.get_radius_of(slot), HOLE.radius * HOLE.grow_from), "and as small (%.2f)" % _arena.projectiles.get_radius_of(slot))
	_arena.run(0.1 + 1.2)
	var early: float = _arena.projectiles.get_radius_of(slot)
	check(early > HOLE.radius * HOLE.grow_from and early < HOLE.radius * 0.5, "growing steadily, still small 1.2 s on (%.2f)" % early)
	var at: Vector2 = _at(slot)
	check(absf(at.y) < 0.01 and absf(at.x - HOLE.speed * 1.2) < HOLE.speed * 0.1, "drifted on along its aim at its speed once born (%s)" % at)
	# The owner, 2026-12-04: it reaches its full size (1x) only as its life ends, uneaten.
	var last: float = 0.0
	var later: float = early
	while _holes().hole_count() > 0:
		check(_arena.projectiles.get_radius_of(slot) >= later - 0.0001, "it never shrinks as it grows")
		later = _arena.projectiles.get_radius_of(slot)
		last = maxf(last, later)
		_arena.run(STEP)
	check(last < HOLE.radius + 0.01 and last > HOLE.radius * 0.97, "full only at its life's end (%.2f)" % last)


func test_it_stops_short_of_a_wall() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_wall(Rect2(30.0, -40.0, 20.0, 80.0))
	var slot: int = _open(["black_hole"])
	_arena.run(HOLE.lifetime - 0.5)
	check_equal(_holes().hole_count(), 1, "still open")
	check(_at(slot).x < 30.0 and _at(slot).x > 20.0, "it stopped short of the wall (%s)" % _at(slot))
	check_equal(_arena.projectiles.motion_of(slot), ManagerScript.MOTION_STILL, "and stands still there")


func test_on_wall_fires_once_as_it_halts() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_wall(Rect2(30.0, -40.0, 20.0, 80.0))
	var met: Array[int] = [0]
	_arena.projectiles.wall_met.connect(func(_caster: int, _at_wall: Vector2, _way: Vector2, _tag: int, _shot: int) -> void: met[0] += 1)
	var slot: int = _open(["on_wall", "black_hole", "atom"])
	var steps: int = 0
	while met[0] == 0 and steps < int(2.0 / STEP):
		_arena.run(STEP)
		steps += 1
	_arena.run(STEP * 2.0)
	var others: int = 0
	for n in _arena.projectiles._high:
		if _arena.projectiles.is_alive(n) and n != slot:
			others += 1
	check(others > 0, "and its payload fired from there (%d shots)" % others)
	_arena.run(1.0)
	check_equal(met[0], 1, "once, as it stays there")


func test_it_pulls_foes_and_not_its_caster_or_a_teammate() -> void:
	_arena = ArenaScript.new(root)
	var caster: Node2D = _arena.add_guard(0, Vector2.ZERO)
	var slot: int = _open_fully(["black_hole"])
	var imp: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, 50.0))
	var mate: Node2D = _arena.add_guard(1, _at(slot) + Vector2(0.0, -50.0))
	_arena.run(STEP)
	check(_arena.combat.knockback_of(imp).y < 0.0, "the imp is pulled toward it (%s)" % _arena.combat.knockback_of(imp))
	check_equal(_arena.combat.knockback_of(mate), Vector2.ZERO, "the teammate is not")
	check_equal(_arena.combat.knockback_of(caster), Vector2.ZERO, "nor its caster")
	_arena.pushable = true
	_arena.run(0.5)
	check(imp.global_position.y < _at(slot).y + 50.0, "the imp is drawn in (%s)" % imp.global_position)


func test_its_pull_is_stronger_near_its_core_and_grows_with_it() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open(["black_hole"])
	# Past its pull while it is small, within it once it is open.
	# Beside where it will have drifted to once open, near its edge.
	var late: Node2D = _arena.add_imp(_at(slot) + Vector2(HOLE.speed * 3.6, -HOLE.pull_reach * 0.9))
	_arena.run(STEP)
	check_equal(_arena.combat.knockback_of(late), Vector2.ZERO, "being born, it does not reach far")
	_arena.run(HOLE.birth_time + 3.6)
	var near: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, 24.0))
	var out: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, 120.0))
	_arena.run(STEP)
	var strong: float = _arena.combat.knockback_of(near).length()
	var weak: float = _arena.combat.knockback_of(late).length()
	check(strong > weak and weak > 0.0, "open, it reaches far, near its core harder than near its edge (%.1f, %.1f)" % [strong, weak])
	# Its pull is its card's by its size share (the owner, 2026-12-04), not yet full.
	var grown: float = _holes()._bh_grown[0]
	check(grown < 1.0, "not yet at its full size (%.2f)" % grown)
	var share: float = maxf(grown, SpellLimits.HOLE_PULL_FLOOR)
	check(strong <= HOLE.pull_strength * share and weak >= HOLE.pull_strength * share * SpellLimits.HOLE_EDGE_SHARE - 0.01, "between its core's and its edge's strength at its size")
	check_equal(_arena.combat.knockback_of(out), Vector2.ZERO, "past its reach nothing")



## The owner, 2026-12-04 ("Do gravity for a bh increase with its mass?" "Yes, with size"): its pull on
## foes and its bend of shots are its card's times its size share, times its ending's share; at its
## full size its card's, bounded by HOLE_BEND_MOST and HOLE_TUG_MOST.
func test_its_pull_and_bend_scale_with_its_size() -> void:
	var card: float = HOLE.pull_strength
	check_equal(CarrierBlackHole.well_pull(card, 1.0, CarrierBlackHole.ENDING_OPEN), card, "at its full size, its card's pull")
	check_equal(CarrierBlackHole.well_pull(card, 2.0, CarrierBlackHole.ENDING_OPEN), card * 2.0, "twice as big, twice as hard")
	# The owner's answer on #1170: never below HOLE_PULL_FLOOR (40%) of its card's, however small.
	check(is_equal_approx(CarrierBlackHole.well_pull(card, 0.15, CarrierBlackHole.ENDING_OPEN), card * SpellLimits.HOLE_PULL_FLOOR), "just born (15% of its size), at the floor, 40%")
	check(is_equal_approx(CarrierBlackHole.well_pull(card, SpellLimits.HOLE_PULL_FLOOR, CarrierBlackHole.ENDING_OPEN), card * SpellLimits.HOLE_PULL_FLOOR), "at the floor's size, the floor")
	check(is_equal_approx(CarrierBlackHole.well_pull(card, 0.7, CarrierBlackHole.ENDING_OPEN), card * 0.7), "above it, its size's share")
	check(is_equal_approx(CarrierBlackHole.well_pull(card, 0.15, CarrierBlackHole.ENDING_SUCK), card * SpellLimits.HOLE_PULL_FLOOR * SpellLimits.HOLE_SUCK_PULL), "the floor sucks harder too")
	check_equal(CarrierBlackHole.well_pull(card, 0.15, CarrierBlackHole.ENDING_FROZEN), 0.0, "and frozen, none")
	check(is_equal_approx(CarrierBlackHole.well_pull(card, 1.0, CarrierBlackHole.ENDING_SUCK), card * SpellLimits.HOLE_SUCK_PULL), "its suck as before")
	check_equal(CarrierBlackHole.well_pull(card, 3.0, CarrierBlackHole.ENDING_FROZEN), 0.0, "frozen, none")
	check_equal(CarrierBlackHole.bend_of(card), card / SpellLimits.HOLE_BEND_PER, "its bend at 1x is today's")
	check(CarrierBlackHole.bend_of(card * SpellLimits.HOLE_SUCK_PULL) < SpellLimits.HOLE_BEND_MOST, "a full hole's suck is under the bound")
	check_equal(CarrierBlackHole.bend_of(card * 17.0), SpellLimits.HOLE_BEND_MOST, "a well fed one is bounded")
	check_equal(CarrierBlackHole.tug_of(card * SpellLimits.HOLE_SUCK_PULL), card * SpellLimits.HOLE_SUCK_PULL, "a full hole's suck on foes is its own")
	check_equal(CarrierBlackHole.tug_of(card * 17.0), SpellLimits.HOLE_TUG_MOST, "a well fed one is bounded")


## A just-born hole bends and pulls at the floor (HOLE_PULL_FLOOR, its size being under it) while its
## reach is its size's; fed to twice its full size, twice its card's.
func test_a_small_hole_pulls_softly_and_a_big_one_hard() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open(["black_hole"])
	var holes := _holes()
	var well: int = holes.hole_well(0)
	var grown: float = holes._bh_grown[0]
	check(grown < 0.5, "it opens small (%.2f)" % grown)
	check(grown < SpellLimits.HOLE_PULL_FLOOR, "under the floor's size (%.2f)" % grown)
	check(is_equal_approx(_arena.projectiles._well_bend[well], HOLE.pull_strength * SpellLimits.HOLE_PULL_FLOOR / SpellLimits.HOLE_BEND_PER), "its bend is the floor's share of its card's (%.3f)" % _arena.projectiles._well_bend[well])
	check(is_equal_approx(_arena.projectiles._well_reach[well], HOLE.pull_reach * grown), "while its reach is its size's (%.1f)" % _arena.projectiles._well_reach[well])
	check(is_equal_approx(_arena.projectiles._well_edge[well], _arena.projectiles._well_bend[well] * SpellLimits.HOLE_EDGE_SHARE), "its edge as ever a share of it")
	# Born, then fed past its full size: twice it.
	_arena.run(HOLE.birth_time + STEP)
	holes._bh_gain[0] = 2.0
	var steps: int = 0
	while holes._bh_grown[0] < 2.0 and steps < 240:
		_arena.run(STEP)
		steps += 1
	grown = holes._bh_grown[0]
	check(grown >= 2.0, "fed, it grew past twice its full size (%.2f)" % grown)
	check(is_equal_approx(_arena.projectiles._well_bend[holes.hole_well(0)], HOLE.pull_strength * grown / SpellLimits.HOLE_BEND_PER), "and bends as much harder (%.2f)" % _arena.projectiles._well_bend[holes.hole_well(0)])
	check_equal(holes.hole_ending(0), CarrierBlackHole.ENDING_OPEN, "still open, before its suck")
	# Clear of its core (whose crush throws what touches it), well within its reach.
	var off: float = _arena.projectiles.get_radius_of(slot) * 2.5
	var imp: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, off))
	_arena.run(STEP)
	var reach: float = HOLE.pull_reach * holes._bh_grown[0]
	var core: float = HOLE.pull_strength * holes._bh_grown[0]
	var want: float = lerpf(core, core * SpellLimits.HOLE_EDGE_SHARE, off / reach)
	var pull: float = _arena.combat.knockback_of(imp).length() * _arena.combat._mass(_arena.combat._row_of_node(imp))
	check(absf(pull - want) < want * 0.05, "it pulls a foe at its size's share of its card's (%.1f, want %.1f)" % [pull, want])
	check(pull > HOLE.pull_strength, "harder than its card's pull at its core")


func test_its_core_crushes_any_body_its_caster_too_every_tick() -> void:
	_arena = ArenaScript.new(root)
	_arena.pushable = true
	var caster: Node2D = _arena.add_guard(0, Vector2(0.0, -60.0))
	var imp: Node2D = _arena.add_imp(Vector2(30.0, 0.0))
	var slot: int = _open(["black_hole"])
	_arena.run(1.5)
	var first: int = _arena.lost(imp)
	check(first > 0, "the imp it drifts into is crushed (%d)" % first)
	_arena.run(SpellLimits.POOL_TICK * 2.0)
	check(_arena.lost(imp) >= first + 2 * int(HOLE.base_damage), "and again every tick, held in its core by its pull (%d, %d)" % [first, _arena.lost(imp)])
	# Its caster is spared only while the hole has not yet left it (as any shot spares the body it was
	# cast from): stepping into it later, it is crushed too.
	Actor.set_place_of(caster, _at(slot))
	_arena.run(SpellLimits.POOL_TICK + STEP)
	check(_arena.lost(caster) > 0, "its caster too (everything hurts everything)")


func test_it_collapses_where_it_was() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["black_hole"])
	_arena.run(HOLE.lifetime - HOLE.birth_time - 0.2)
	# Where it will end (it drifts on 0.2 s more), half its pull reach out (36 px), clear of its core:
	# only the collapse reaches it.
	var end: Vector2 = _at(slot) + Vector2(HOLE.speed * 0.2, 0.0)
	var imp: Node2D = _arena.add_imp(end + Vector2(0.0, 30.0))
	var away: Node2D = _arena.add_imp(end + Vector2(0.0, -60.0))
	_arena.run(0.1)
	check_equal(_arena.lost(imp), 0, "nothing while it is open, out of its core")
	_arena.run(0.3)
	check_equal(_holes().hole_count(), 0, "it has collapsed")
	check_equal(_arena.lost(imp), int(HOLE.base_damage * SpellLimits.HOLE_COLLAPSE), "three times its damage")
	check(_arena.combat.knockback_of(imp).y > 0.0, "thrown outward (%s)" % _arena.combat.knockback_of(imp))
	check_equal(_arena.lost(away), 0, "past half its reach, nothing")


func test_it_sucks_harder_then_freezes_then_bursts() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["black_hole"])
	check_equal(_holes().hole_ending(0), CarrierBlackHole.ENDING_OPEN, "open")
	var open_imp: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, 30.0))
	_arena.run(STEP)
	var open_pull: float = _arena.combat.knockback_of(open_imp).length()
	# Into the middle of its last suck.
	_arena.run(_arena.projectiles.get_life_of(slot) - SpellLimits.HOLE_FREEZE - SpellLimits.HOLE_SUCK * 0.5)
	check_equal(_holes().hole_ending(0), CarrierBlackHole.ENDING_SUCK, "its last suck")
	var suck_imp: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, -30.0))
	_arena.run(STEP)
	var suck_pull: float = _arena.combat.knockback_of(suck_imp).length()
	check(suck_pull > open_pull * (SpellLimits.HOLE_SUCK_PULL - 0.1), "it pulls %sx as hard (%.1f, open %.1f)" % [SpellLimits.HOLE_SUCK_PULL, suck_pull, open_pull])
	check(is_equal_approx(_arena.projectiles._well_bend[_holes().hole_well(0)], HOLE.pull_strength * SpellLimits.HOLE_SUCK_PULL / SpellLimits.HOLE_BEND_PER), "and bends shots as much harder")
	# Into its freeze.
	_arena.run(_arena.projectiles.get_life_of(slot) - SpellLimits.HOLE_FREEZE * 0.5)
	check_equal(_holes().hole_ending(0), CarrierBlackHole.ENDING_FROZEN, "frozen")
	var held: Vector2 = _at(slot)
	var still_imp: Node2D = _arena.add_imp(held + Vector2(0.0, 40.0))
	_arena.run(STEP * 2.0)
	check(_at(slot).is_equal_approx(held), "it holds still")
	check_equal(_arena.combat.knockback_of(still_imp), Vector2.ZERO, "and pulls nothing")
	_arena.run(SpellLimits.HOLE_FREEZE)
	check_equal(_holes().hole_count(), 0, "then it bursts")
	check_equal(_arena.lost(still_imp), int(HOLE.base_damage * SpellLimits.HOLE_COLLAPSE), "striking what is near")


## A short-lived hole (a payload's, Point Blank's) sucks and freezes over a share of its life, not
## from its birth.
func test_a_short_lived_hole_ends_in_the_same_proportion() -> void:
	check_equal(CarrierBlackHole.ending_of(4.0, 5.0), CarrierBlackHole.ENDING_OPEN, "a full hole open")
	check_equal(CarrierBlackHole.ending_of(0.4, 5.0), CarrierBlackHole.ENDING_SUCK, "its suck")
	check_equal(CarrierBlackHole.ending_of(0.1, 5.0), CarrierBlackHole.ENDING_FROZEN, "its freeze")
	var both: float = SpellLimits.HOLE_END_SHARE
	check_equal(CarrierBlackHole.ending_of(both + 0.01, 1.0), CarrierBlackHole.ENDING_OPEN, "a 1 s hole open until its last quarter")
	check_equal(CarrierBlackHole.ending_of(both - 0.01, 1.0), CarrierBlackHole.ENDING_SUCK, "then sucks")
	check_equal(CarrierBlackHole.ending_of(0.01, 1.0), CarrierBlackHole.ENDING_FROZEN, "and freezes at the very end")


func test_a_collapse_tells_its_hum_only_with_its_spells_last_hole() -> void:
	_arena = ArenaScript.new(root)
	_open_fully(["black_hole"])
	var told: Array = []
	_arena.bus.carrier_spell_ended.connect(func(_c: int, t: int) -> void: told.append(t))
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_holes().hole_count(), 0, "it collapsed")
	check_equal(told.size(), 1, "its spell's end is told once, as the hole goes")


func test_a_ring_of_holes_tells_its_hum_once_with_the_last_one() -> void:
	_arena = ArenaScript.new(root)
	_open_fully(["penta", "black_hole"])
	var holes: int = _holes().hole_count()
	check(holes > 1, "a ring of holes (%d)" % holes)
	var told: Array = []
	_arena.bus.carrier_spell_ended.connect(func(_c: int, t: int) -> void: told.append(t))
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_holes().hole_count(), 0, "all collapsed")
	check_equal(told.size(), 1, "told once, not once a hole")
	_arena.free_all()
	_arena = ArenaScript.new(root)
	_open_fully(["penta", "black_hole"])
	told.clear()
	_arena.bus.carrier_spell_ended.connect(func(_c: int, t: int) -> void: told.append(t))
	_arena.spells.clear()
	check_equal(told.size(), 1, "cleared: once for the spell, not once a hole")


func test_a_revoked_hole_ends_quietly() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(20.0, 30.0))
	var slot: int = _open(["black_hole"])
	# As a revoked build ends its shots (`Spells.install_staff`): the manager's, then each carrier's.
	var tag: int = _arena.projectiles.get_tag_of(slot)
	_arena.projectiles.remove_by_tag(tag)
	var ended: Array = []
	_arena.bus.carrier_spell_ended.connect(func(_c: int, t: int) -> void: ended.append(t))
	_holes().end_of(tag)
	check_equal(ended, [tag], "its hum is told its spell has no hole left")
	check_equal(_arena.projectiles.well_count(), 0, "its well closes")
	_arena.run(0.2)
	check_equal(_holes().hole_count(), 0, "its row is gone")
	check_equal(_arena.lost(imp), 0, "with no collapse")


func test_homing_creeps_it_toward_a_foe() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_imp(Vector2(30.0, 60.0))
	var slot: int = _open(["homing", "black_hole"])
	var was: Vector2 = _arena.projectiles.get_position_of(slot)
	_arena.run(1.0)
	check(_arena.projectiles.get_position_of(slot).y > was.y, "it creeps toward the imp (%s, %s)" % [was, _arena.projectiles.get_position_of(slot)])


func test_a_bolt_into_it_is_eaten_with_no_end_point_and_feeds_it() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(150.0, 0.0))
	var hole_slot: int = _open_fully(["black_hole"])
	var expired: Array = []
	_arena.bus.projectile_expired.connect(func(_c: int, _at: Vector2, tag: int, _shot: int) -> void: expired.append(tag))
	var bolt: CompiledSpell = _arena.install_cards(0, 1, ["bolt"]).casts[0].group.spells[0]
	check(_arena.cast(0, 1), "a bolt into it")
	_arena.run(0.6)
	check_equal(_arena.lost(imp), 0, "the bolt never comes out the far side")
	check_equal(_arena.projectiles.get_count(), 1, "only the hole's own shot is left")
	check(expired.is_empty(), "no end point: no expiry (no blast, no on expire)")
	check(is_equal_approx(_holes().hole_fed(0), bolt.hit.damage * SpellLimits.HOLE_FEED_SHARE), "it fed the hole a fifth of its damage (%.2f)" % _holes().hole_fed(0))
	check_equal(_holes().hole_eaten(0), 1, "one thing in its tally")
	check(_arena.projectiles.well_open(_holes().hole_well(0)), "its well is open")
	check(_arena.projectiles.well_position(_holes().hole_well(0)).is_equal_approx(_at(hole_slot)), "where the hole is")


func test_a_beam_ends_at_its_core_and_feeds_it() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(150.0, 0.0))
	var hole_slot: int = _open_fully(["black_hole"])
	# Drifted clear of its caster.
	_arena.run(1.2)
	var beam: CompiledSpell = _arena.install_cards(0, 1, ["beam"]).casts[0].group.spells[0]
	check(_arena.cast(0, 1), "a beam into it")
	_arena.run(STEP * 2.0)
	var beams: CarrierBeam = CarrierBeam.of(_arena.spells)
	var row: int = -1
	for at in beams.beam_slots():
		if beams.beam_on(at):
			row = at
	check(row >= 0, "the beam is on")
	if row < 0:
		return
	var edge: float = _at(hole_slot).x - _arena.projectiles.get_radius_of(hole_slot)
	var tip: float = beams.beam_origin(row).x + beams.beam_reach(row)
	check(absf(tip - edge) < 1.0, "it is drawn to the core's edge (%.2f, the edge at %.2f)" % [tip, edge])
	check(beams.beam_reach(row) < beam.ray_length, "short of its length")
	_arena.run(beam.lifetime)
	check_equal(_arena.lost(imp), 0, "nothing beyond the hole is hit")
	var ticks: int = ceili(beam.lifetime / SpellLimits.BEAM_TICK)
	var fed: float = _holes().hole_fed(0)
	check(fed > 0.0, "it fed the hole (%.3f)" % fed)
	var share: float = beam.hit.damage * SpellLimits.HOLE_BEAM_FEED
	check(fed >= (ticks - 1) * share - 0.001 and fed <= ticks * share + 0.001, "a share of its damage every tick it stayed (%.3f, about %d ticks of %.3f)" % [fed, ticks, share])
	# The owner, 2026-12-04: a beam feeding it grows it too, as many meals as its feed is worth.
	_arena.run(0.5)
	var grown: float = _arena.projectiles.get_radius_of(hole_slot) / HOLE.radius
	var want: float = 1.0 + CarrierBlackHole.beam_growth(fed, HOLE.base_damage)
	check(grown > 1.0 and absf(grown - want) < 0.01, "and grows it by its feed (%.3f, %.3f)" % [grown, want])


func test_a_beam_spent_on_a_foe_before_its_core_does_not_feed_it() -> void:
	_arena = ArenaScript.new(root)
	_open_fully(["black_hole"])
	_arena.run(1.2)
	var imp: Node2D = _arena.add_imp(_arena.projectiles.get_position_of(_holes().hole_slot(0)) - Vector2(16.0 + 12.0, 0.0))
	_arena.install_cards(0, 1, ["beam"])
	check(_arena.cast(0, 1), "a beam into the imp before it")
	# Its first tick, before the pull drags the imp into the core.
	_arena.run(STEP * 3.0)
	check(_arena.lost(imp) > 0, "the imp before the hole is hit")
	check_equal(_holes().hole_fed(0), 0.0, "the beam spent on it never fed the hole")


func test_eating_plays_its_cue_once_a_step_a_hole() -> void:
	_arena = ArenaScript.new(root)
	_open_fully(["black_hole"])
	var steps: Array = []
	var manager := _arena.projectiles
	_arena.bus.cue_shown.connect(func(_c: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void:
		if cue == &"black_hole_eat":
			steps.append(manager.step_count()))
	_arena.install_cards(0, 1, ["split", "bolt"])
	check(_arena.cast(0, 1), "a split bolt into it")
	_arena.run(0.6)
	check(_holes().hole_fed(0) > 0.0, "it ate")
	check(not steps.is_empty(), "its eat cue played")
	var seen: Dictionary = {}
	var twice: bool = false
	for step in steps:
		twice = twice or seen.has(step)
		seen[step] = true
	check(not twice, "never twice in one step")


func test_a_beam_feeding_it_plays_its_eat_cue_once_a_step() -> void:
	_arena = ArenaScript.new(root)
	_open_fully(["black_hole"])
	var steps: Array = []
	var manager := _arena.projectiles
	_arena.bus.cue_shown.connect(func(_c: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void:
		if cue == &"black_hole_eat":
			steps.append(manager.step_count()))
	# Three beams at once, each feeding it on the same ticks.
	var beam: CompiledSpell = _arena.install_cards(0, 1, ["split", "beam"]).casts[0].group.spells[0]
	check(_arena.cast(0, 1), "a split beam into it")
	_arena.run(beam.lifetime)
	check(_holes().hole_fed(0) > 0.0, "the beams fed it")
	check(not steps.is_empty(), "its eat cue played")
	check(steps.size() <= ceili(beam.lifetime / SpellLimits.BEAM_TICK), "once a tick at most, however many beams (%d)" % steps.size())
	var seen: Dictionary = {}
	for step in steps:
		check(not seen.has(step), "never twice in step %d" % step)
		seen[step] = true


func test_a_shot_passing_by_is_bent_keeps_its_speed_and_slingshots_on() -> void:
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var centre: Vector2 = _at(hole_slot)
	var manager := _arena.projectiles
	# Any team's (the owner's answer 3): a very fast shot of no actor flies past near its edge (its
	# bend is nearly a trap: only a fast one skimming its edge gets by, 2026-12-04).
	var shot: int = manager.spawn(9, centre + Vector2(-90.0, -66.0), Vector2(1100.0, 0.0), 2.0, 2.0, 0)
	_arena.run(0.08)
	var going: Vector2 = manager.get_velocity_of(shot)
	check(manager.is_alive(shot), "it is not eaten")
	check(going.y > 0.0, "turned toward the hole (%s)" % going)
	check(absf(going.length() - 1100.0) < 1.0, "keeping its speed (%.2f)" % going.length())
	_arena.run(0.12)
	check(manager.is_alive(shot) and manager.get_position_of(shot).x > centre.x + 72.0, "it slingshots on past (%s)" % manager.get_position_of(shot))
	var later: Vector2 = manager.get_velocity_of(shot)
	_arena.run(0.1)
	check_equal(manager.get_velocity_of(shot), later, "out of its reach it flies straight")


func test_bolts_at_their_speed_swing_round_into_it() -> void:
	# The owner, 2026-12-04: "A black hole should curve shot waaay more": nearly a trap. A bolt (220 px/s)
	# coming in anywhere across its reach curves round, over several steps, and is eaten.
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var centre: Vector2 = _at(hole_slot)
	var manager := _arena.projectiles
	var shots: Array[int] = []
	for off: float in [-60.0, -40.0, -20.0, 20.0, 40.0, 60.0]:
		shots.append(manager.spawn(9, centre + Vector2(-80.0, off), Vector2(220.0, 0.0), 3.0, 2.0, 0))
	_arena.run(0.1)
	for shot in shots:
		check(manager.is_alive(shot), "a curve, not a snap: still flying after 0.1 s")
	_arena.run(0.6)
	for shot in shots:
		check(not manager.is_alive(shot), "then eaten (%d)" % shot)
	check_equal(_holes().hole_eaten(0), shots.size(), "all of them, by its core")


func test_two_holes_bend_round_each_other_never_merging() -> void:
	# The owner, 2026-12-04: other holes are bent too; two that meet "just orbit/pass".
	_arena = ArenaScript.new(root)
	_arena.place_caster(0, Vector2(-110.0, -14.0))
	_open(["black_hole"])
	_arena.place_caster(0, Vector2(110.0, 14.0))
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.LEFT), "a second hole, coming the other way")
	var steps: int = 0
	while _holes().hole_count() < 2 and steps < 120:
		_arena.run(STEP)
		steps += 1
	check_equal(_holes().hole_count(), 2, "two open")
	var a: int = _holes().hole_slot(0)
	var b: int = _holes().hole_slot(1)
	var closest: float = INF
	var turned: float = 0.0
	for n in int(3.5 / STEP):
		_arena.run(STEP)
		check_equal(_holes().hole_count(), 2, "neither swallows nor sets off the other")
		if _holes().hole_count() < 2:
			return
		closest = minf(closest, _at(a).distance_to(_at(b)))
		turned = maxf(turned, absf((_at(a) - _arena.projectiles.get_prev_of(a)).angle()))
	check(turned > 0.5, "their paths bent round each other (%.2f rad)" % turned)
	check(closest > HOLE.radius, "never merging (closest %.1f px)" % closest)


func test_eating_grows_it_past_its_full_size() -> void:
	# The owner, 2026-12-04: "it can grow bigger": each thing it swallows grows it a little, past 1x.
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var manager := _arena.projectiles
	var before: float = manager.get_radius_of(hole_slot)
	check(is_equal_approx(before, HOLE.radius), "a full hole (%.2f)" % before)
	for n in 4:
		manager.spawn(9, _at(hole_slot) + Vector2(-40.0, 0.0), Vector2(220.0, 0.0), 2.0, 2.0, 0)
		_arena.run(0.3)
	check_equal(_holes().hole_eaten(0), 4, "it ate four")
	var grown: float = manager.get_radius_of(hole_slot)
	check(is_equal_approx(grown, HOLE.radius * (1.0 + 4.0 * SpellLimits.HOLE_MEAL_GROW)), "each grew it by HOLE_MEAL_GROW of its full size (%.2f)" % grown)
	check(is_equal_approx(manager.well_reach(_holes().hole_well(0)), HOLE.pull_reach * grown / HOLE.radius), "its pull reach with it")


func test_a_meal_swells_it_smoothly_and_its_size_is_bounded_by_the_room() -> void:
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var manager := _arena.projectiles
	manager.set_room_size(200.0)
	_holes()._bh_gain[0] = 40.0
	var was: float = manager.get_radius_of(hole_slot)
	_arena.run(STEP)
	var now: float = manager.get_radius_of(hole_slot)
	check(now > was and now <= was + HOLE.radius * SpellLimits.HOLE_GROW_RATE * STEP + 0.001, "a step's growth at most (%.3f to %.3f)" % [was, now])
	_arena.run(3.0)
	var reach: float = manager.well_reach(_holes().hole_well(0))
	check(reach <= 200.0 + 0.01 and reach > 190.0, "its pull no wider than the room's longer side (%.1f)" % reach)


func test_a_quick_recast_from_the_same_spot_does_not_merge() -> void:
	# A hole is not swallowed while it is born: the older drifts on out of reach meanwhile.
	_arena = ArenaScript.new(root)
	_open(["black_hole"])
	_arena.run(0.25)
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1), "a second hole from the same spot")
	_arena.run(HOLE.birth_time + 1.0)
	check_equal(_holes().hole_count(), 2, "both still open")


func test_a_dying_hole_is_not_swallowed() -> void:
	_arena = ArenaScript.new(root)
	var big: int = _open_fully(["black_hole"])
	_arena.place_caster(0, _at(big) + Vector2(0.0, 150.0))
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.DOWN), "a second hole, away")
	var steps: int = 0
	while _holes().hole_count() < 2 and steps < 120:
		_arena.run(STEP)
		steps += 1
	# Run on until the first is in its last suck, then put the second in its core.
	while _holes().hole_ending(0) == CarrierBlackHole.ENDING_OPEN and steps < 600:
		_arena.run(STEP)
		steps += 1
	var small: int = _holes().hole_slot(0)
	_arena.projectiles.pass_shot(small, _at(_holes().hole_slot(1)) + Vector2(1.0, 0.0), Vector2.ZERO)
	_arena.run(STEP)
	check(_holes().hole_well(0) >= 0 or _holes().hole_ending(0) == CarrierBlackHole.ENDING_FROZEN, "in its suck it is not swallowed: its well stays open")
	check_equal(_holes()._bh_into[0], -1, "nor falling in")


func test_a_merge_carries_its_tally_and_grows_the_bigger_by_area() -> void:
	_arena = ArenaScript.new(root)
	var big: int = _open_fully(["black_hole"])
	_arena.run(0.5)
	# The second hole opens well away, eats, then is put right in the first's core.
	_arena.place_caster(0, _at(big) + Vector2(0.0, 150.0))
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.DOWN), "a second hole, away")
	var steps: int = 0
	while _holes().hole_count() < 2 and steps < 120:
		_arena.run(STEP)
		steps += 1
	check_equal(_holes().hole_count(), 2, "two open")
	_arena.run(HOLE.birth_time + STEP)
	var small: int = _holes().hole_slot(1)
	_holes()._bh_fed[0] = 1.0
	_holes()._bh_fed[1] = 5.0
	_holes()._bh_eaten[1] = 2
	var big_radius: float = _arena.projectiles.get_radius_of(big)
	var small_radius: float = _arena.projectiles.get_radius_of(small)
	var life: float = _arena.projectiles.get_life_of(big)
	_arena.projectiles.pass_shot(small, _at(big) + Vector2(3.0, 0.0), Vector2.ZERO)
	_arena.run(STEP)
	check(is_equal_approx(_holes().hole_fed(0), 6.0) and _holes().hole_eaten(0) == 2, "the bigger took its tally (%.1f, %d)" % [_holes().hole_fed(0), _holes().hole_eaten(0)])
	check(is_equal_approx(_holes().hole_fed(1), 0.0), "the smaller keeps none of it")
	check(_holes().hole_well(1) < 0, "it is falling in: its well is closed")
	var ended: Array = []
	_arena.bus.carrier_ended.connect(func(_a: int, _c: StringName, at: Vector2, _d: Vector2, _l: float, _t: Color, _k: int) -> void: ended.append(at))
	_arena.run(0.5)
	check_equal(_holes().hole_count(), 1, "merged")
	check(ended.is_empty(), "quietly: no burst of its own")
	var want: float = sqrt(big_radius * big_radius + small_radius * small_radius)
	check(absf(_arena.projectiles.get_radius_of(big) - want) < 0.05, "the bigger grew to hold both by area (%.2f, %.2f)" % [_arena.projectiles.get_radius_of(big), want])
	check(absf(_arena.projectiles.get_life_of(big) - (life - 0.5 - STEP)) < 0.05, "keeping its own life (%.2f)" % _arena.projectiles.get_life_of(big))


## A Penta's ring, aimed all round, is no pack (H11): each hole keeps its own aim and none merge.
func test_a_ring_aimed_all_round_is_no_pack() -> void:
	_arena = ArenaScript.new(root)
	_open(["penta", "black_hole"])
	var holes: int = _holes().hole_count()
	check(holes > 1, "a ring of holes (%d)" % holes)
	check(_holes()._bh_way[0].dot(_holes()._bh_way[1]) < SpellLimits.HOLE_BIRTH_AIM, "each its own aim (%s, %s)" % [_holes()._bh_way[0], _holes()._bh_way[1]])
	check(_holes()._bh_pull[0] == Vector2.ZERO, "no push round a ring")
	_arena.run(HOLE.birth_time + 1.0)
	check_equal(_holes().hole_count(), holes, "none merged")


## H10: holes that opened together (one cast's, a portal's copy and its hole) do not merge until they
## have once been apart, then merge as any two.
func test_kin_do_not_merge_until_once_apart() -> void:
	_arena = ArenaScript.new(root)
	var first: int = _open_fully(["black_hole"])
	_arena.place_caster(0, _at(first) + Vector2(0.0, 150.0))
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.DOWN), "a second hole, away")
	var steps: int = 0
	while _holes().hole_count() < 2 and steps < 120:
		_arena.run(STEP)
		steps += 1
	_arena.run(HOLE.birth_time + STEP)
	var second: int = _holes().hole_slot(1)
	_holes()._bh_kin[1] = _holes()._bh_seq[0]
	_arena.projectiles.pass_shot(second, _at(first) + Vector2(1.0, 0.0), Vector2.ZERO)
	_arena.run(STEP)
	check_equal(_holes()._bh_into[1], -1, "kin in its core: not falling in")
	check_equal(_holes()._bh_kin[1], _holes()._bh_seq[0], "still kin: never yet apart")
	_arena.projectiles.pass_shot(second, _at(first) + Vector2(0.0, 80.0), Vector2.ZERO)
	_arena.run(STEP)
	check_equal(_holes()._bh_kin[1], -1, "once apart, kin no more")
	_arena.projectiles.pass_shot(second, _at(first) + Vector2(1.0, 0.0), Vector2.ZERO)
	_arena.run(STEP)
	check(_holes()._bh_into[1] >= 0 or _holes().hole_count() == 1, "then it merges as any hole")


func test_a_stuck_hole_stays_stuck_beside_another() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_wall(Rect2(30.0, -40.0, 20.0, 80.0))
	var stuck: int = _open(["black_hole"], Vector2.RIGHT, true)
	_arena.run(2.0)
	var at: Vector2 = _at(stuck)
	check(at.x > 20.0 and at.x < 30.0, "stopped short of the wall (%s)" % at)
	_arena.place_caster(0, at + Vector2(-20.0, 40.0))
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.UP), "another hole drifting by")
	_arena.run(2.0)
	check(_at(stuck).is_equal_approx(at), "the stuck one stays where it is (%s)" % _at(stuck))


func test_gravity_pulls_toward_the_other_harder_near_it_and_by_its_size() -> void:
	var near: Vector2 = CarrierBlackHole.gravity_pull(Vector2(30.0, 0.0), 1.0)
	var far: Vector2 = CarrierBlackHole.gravity_pull(Vector2(60.0, 0.0), 1.0)
	check(near.x > 0.0 and is_zero_approx(near.y), "toward the other (%s)" % near)
	check(near.x > far.x, "harder nearer (%.1f, %.1f)" % [near.x, far.x])
	check(CarrierBlackHole.gravity_pull(Vector2(30.0, 0.0), 2.0).is_equal_approx(near * 2.0), "twice the size, twice the pull")
	check_equal(CarrierBlackHole.gravity_pull(Vector2(30.0, 0.0), 0.0), Vector2.ZERO, "a frozen one pulls nothing")
	check(CarrierBlackHole.gravity_pull(Vector2.ZERO, 1.0).is_finite(), "softened: finite on one spot")


func test_a_beams_growth_is_its_feed_in_meals() -> void:
	var damage: float = 10.0
	check(is_equal_approx(CarrierBlackHole.beam_growth(damage * SpellLimits.HOLE_FEED_SHARE, damage), SpellLimits.HOLE_MEAL_GROW), "feeding as much as one shot of the hole's damage is one meal")
	check(is_equal_approx(CarrierBlackHole.beam_growth(damage * SpellLimits.HOLE_FEED_SHARE * 3.0, damage), SpellLimits.HOLE_MEAL_GROW * 3.0), "three times as much, three")
	check_equal(CarrierBlackHole.beam_growth(5.0, 0.0), 0.0, "none for a hole of no damage")


## The speed that holds a ring of holes in a circle (H11): the root of its radius times the others'
## pull toward its middle.
func test_circle_speed_holds_a_ring_by_its_gravity() -> void:
	var two: float = CarrierBlackHole.circle_speed(2, 15.0, 0.5)
	var pull: float = CarrierBlackHole.gravity_pull(Vector2(30.0, 0.0), 0.5).x
	check(is_equal_approx(two, sqrt(15.0 * pull)), "two: the other's pull across the middle (%.2f)" % two)
	check(CarrierBlackHole.circle_speed(3, 15.0, 0.5) > two, "three pull harder than two")
	check(CarrierBlackHole.circle_speed(2, 15.0, 1.0) > two, "bigger, faster")
	check_equal(CarrierBlackHole.circle_speed(1, 15.0, 0.5), 0.0, "one alone circles nothing")
	check_equal(CarrierBlackHole.circle_speed(2, 15.0, 0.0), 0.0, "nor holes of no size")


func test_a_weaker_bend_at_its_edge() -> void:
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var centre: Vector2 = _at(hole_slot)
	var manager := _arena.projectiles
	var near: int = manager.spawn(9, centre + Vector2(0.0, -20.0), Vector2(300.0, 0.0), 2.0, 2.0, 0)
	var edge: int = manager.spawn(9, centre + Vector2(0.0, -66.0), Vector2(300.0, 0.0), 2.0, 2.0, 0)
	_arena.run(STEP)
	var near_turn: float = absf(manager.get_velocity_of(near).angle())
	var edge_turn: float = absf(manager.get_velocity_of(edge).angle())
	var most: float = HOLE.pull_strength / SpellLimits.HOLE_BEND_PER * STEP
	check(near_turn > edge_turn and edge_turn > 0.0, "turned harder near its core than at its edge (%.4f, %.4f)" % [near_turn, edge_turn])
	check(near_turn <= most + 0.0001 and edge_turn >= most * SpellLimits.HOLE_EDGE_SHARE - 0.0001, "between its bend at the core and at its edge")


func test_a_shot_born_in_its_core_is_spared_until_it_has_left() -> void:
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var manager := _arena.projectiles
	var shot: int = manager.spawn(9, _at(hole_slot), Vector2(0.0, 200.0), 3.0, 2.0, 0)
	_arena.run(0.2)
	check(manager.is_alive(shot), "born in its middle, it leaves (as its own payloads do)")
	# Turned back in once out, it is eaten.
	manager.pass_shot(shot, manager.get_position_of(shot), (_at(hole_slot) - manager.get_position_of(shot)).normalized() * 200.0)
	_arena.run(0.4)
	check(not manager.is_alive(shot), "coming back into its core, it is eaten")


func test_still_circling_held_and_falling_shots_are_left_be() -> void:
	_arena = ArenaScript.new(root)
	var hole_slot: int = _open_fully(["black_hole"])
	var centre: Vector2 = _at(hole_slot)
	var manager := _arena.projectiles
	var still: int = manager.spawn(9, centre + Vector2(0.0, 30.0), Vector2.ZERO, 3.0, 4.0, 0, 0, 0, ManagerScript.MOTION_STILL)
	var circling: int = manager.spawn(9, centre, Vector2(200.0, 0.0), 3.0, 2.0, 0)
	manager.set_orbit(circling, 40.0, 0.0, 2.0, centre)
	var held: int = manager.spawn(9, centre + Vector2(-30.0, 0.0), Vector2(200.0, 0.0), 3.0, 2.0, 0)
	manager.freeze_shot(held, 1.0)
	var falling: int = manager.spawn(9, centre + Vector2(0.0, -40.0), Vector2(0.0, 300.0), 3.0, 2.0, 0)
	manager.set_floor(falling, centre.y + 200.0)
	_arena.run(0.5)
	check(manager.is_alive(still) and manager.get_position_of(still).is_equal_approx(centre + Vector2(0.0, 30.0)), "a still shot stays")
	check(manager.is_alive(circling), "a circling shot circles on through")
	check(manager.is_alive(held) and manager.get_velocity_of(held) == Vector2(200.0, 0.0), "a held shot is not turned")
	check(manager.is_alive(falling) and manager.get_velocity_of(falling) == Vector2(0.0, 300.0), "a falling shot falls through, not turned nor eaten")


func test_its_collapse_is_fed_up_to_its_most() -> void:
	check_equal(CarrierBlackHole.collapse_share(2.0, 0.0), SpellLimits.HOLE_COLLAPSE, "fed nothing: three times its damage")
	check_equal(CarrierBlackHole.collapse_share(2.0, 1.0), SpellLimits.HOLE_COLLAPSE + 0.5, "plus what it ate")
	check_equal(CarrierBlackHole.collapse_share(2.0, 100.0), SpellLimits.HOLE_FEED_MOST, "at most ten times")
	_arena = ArenaScript.new(root)
	var slot: int = _open(["black_hole"])
	_arena.install_cards(0, 1, ["bolt"])
	for n in 2:
		check(_arena.cast(0, 1), "bolt %d into it" % n)
		_arena.run(0.6)
	var fed: float = _holes().hole_fed(0)
	check(fed > 0.0, "it ate the bolts (%.2f)" % fed)
	_arena.run(_arena.projectiles.get_life_of(slot) - 0.25)
	var end: Vector2 = _at(slot) + Vector2(HOLE.speed * 0.25, 0.0)
	var imp: Node2D = _arena.add_imp(end + Vector2(0.0, 30.0))
	_arena.run(0.5)
	check_equal(_holes().hole_count(), 0, "it has collapsed")
	check_equal(_arena.lost(imp), int(HOLE.base_damage * CarrierBlackHole.collapse_share(HOLE.base_damage, fed)), "harder for what it ate (%d)" % _arena.lost(imp))
	check(_arena.lost(imp) > int(HOLE.base_damage * SpellLimits.HOLE_COLLAPSE), "than a plain collapse")


func test_past_its_most_wells_the_oldest_hole_collapses_early() -> void:
	_arena = ArenaScript.new(root)
	var collapsed: Array = []
	_arena.bus.carrier_ended.connect(func(_actor: int, card: StringName, _at: Vector2, _way: Vector2, _reach: float, _tint: Color, _look: int) -> void: collapsed.append(card))
	for staff in 4:
		_arena.install_cards(0, staff, ["penta", "black_hole"])
		check(_arena.cast(0, staff), "five holes from staff %d" % staff)
		_arena.run(HOLE.wind_up + STEP * 2.0)
		check(_arena.projectiles.well_count() <= SpellLimits.WELLS_MOST, "never past the most wells (%d)" % _arena.projectiles.well_count())
	check_equal(_arena.projectiles.well_count(), SpellLimits.WELLS_MOST, "the most wells open")
	check_equal(collapsed.size(), 20 - SpellLimits.WELLS_MOST, "the oldest four collapsed early, with their collapse")
	check_equal(_holes().hole_count(), SpellLimits.WELLS_MOST, "and are gone")
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_arena.projectiles.well_count(), 0, "every well closes with its hole")


func test_growth_widens_its_pull_over_its_life() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["growth", "black_hole"])
	_arena.run(HOLE.lifetime - HOLE.birth_time - 0.5)
	check(_arena.projectiles.get_radius_of(slot) > HOLE.radius, "Growth widens its core past its full size (%.1f)" % _arena.projectiles.get_radius_of(slot))
	# Past a plain hole's full pull (its reach and the imp's radius).
	var imp: Node2D = _arena.add_imp(_at(slot) + Vector2(0.0, HOLE.pull_reach + 16.0))
	_arena.run(STEP)
	check(_arena.combat.knockback_of(imp).y < 0.0, "grown, it reaches the imp (%s)" % _arena.combat.knockback_of(imp))


func test_two_holes_each_pull_and_collapse_in_turn() -> void:
	_arena = ArenaScript.new(root)
	_open(["black_hole"])
	_arena.run(1.0)
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 1, Vector2.DOWN), "a second hole")
	_arena.run(HOLE.wind_up + 0.1)
	check_equal(_holes().hole_count(), 2, "two open")
	_arena.run(HOLE.lifetime - 1.0)
	check_equal(_holes().hole_count(), 1, "the older collapsed, the younger stays")
	_arena.run(1.5)
	check_equal(_holes().hole_count(), 0, "then it too")


func test_a_hole_whose_caster_goes_or_cleared_ends_quietly() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(40.0, 30.0))
	_open(["black_hole"])
	var ended: Array = []
	_arena.bus.carrier_spell_ended.connect(func(c: int, _t: int) -> void: ended.append(c))
	_holes().end_actor(0)
	check_equal(ended, [0], "its caster gone: its hum is told")
	check_equal(_holes().hole_count(), 0, "its caster gone: its row goes")
	check_equal(_arena.projectiles.well_count(), 0, "and its well closes")
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_arena.lost(imp), 0, "with no collapse")
	_arena.free_all()
	_arena = ArenaScript.new(root)
	imp = _arena.add_imp(Vector2(40.0, 30.0))
	_open(["black_hole"])
	var told: Array = []
	_arena.bus.carrier_spell_ended.connect(func(c: int, _t: int) -> void: told.append(c))
	_arena.spells.clear()
	check_equal(told, [0], "cleared: its hum is told")
	check_equal(_holes().hole_count(), 0, "cleared: its row goes")
	check_equal(_arena.projectiles.well_count(), 0, "and its well closes")
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_arena.lost(imp), 0, "with no collapse")


## H11 (the owner, 2026-12-04: "Plain gravity + birth push", "orbiting planets moving forwards"): holes
## cast together along one aim open on a ring HOLE_BIRTH_GAP apart round the cast's point, each pushed
## round it; their middle flies on along the aim at the card's speed while gravity turns them round
## each other for most of their life, and none merges on its own.
func test_holes_cast_together_orbit_as_their_pack_flies_on() -> void:
	var packs: Dictionary = {2: ["double", "black_hole", "black_hole"], 3: ["plus_two", "black_hole"], 4: ["plus_three", "black_hole"]}
	for want: int in packs:
		var cards: Array = packs[want]
		after_each()
		_arena = ArenaScript.new(root)
		_open(cards)
		var count: int = _holes().hole_count()
		check_equal(count, want, "the holes of %s" % [cards])
		if count != want:
			continue
		var middle: Vector2 = _pack_middle()
		var first: Vector2 = _at(_holes().hole_slot(0))
		var second: Vector2 = _at(_holes().hole_slot(1))
		check(absf(first.distance_to(second) - SpellLimits.HOLE_BIRTH_GAP) < 0.1, "neighbours HOLE_BIRTH_GAP apart (%.1f)" % first.distance_to(second))
		check(first.y < middle.y - 1.0, "the first on the left of the aim (%s round %s)" % [first, middle])
		var push: Vector2 = Vector2.ZERO
		for i in count:
			push += _holes()._bh_pull[i]
			check(_holes()._bh_way[i].is_equal_approx(_holes()._bh_way[0]) and _holes()._bh_way[i].dot(Vector2.RIGHT) > 0.99, "each aimed along the pack's aim (%s)" % _holes()._bh_way[i])
		check(push.length() < 0.01 and _holes()._bh_pull[0].length() > 1.0, "pushed round the ring, the pushes adding up to nothing (%s)" % push)
		_arena.run(HOLE.birth_time + STEP)
		var from: Vector2 = _pack_middle()
		var turned: float = 0.0
		var was: float = (_at(_holes().hole_slot(1)) - _at(_holes().hole_slot(0))).angle()
		var flown: float = 3.5
		for n in int(flown / STEP):
			_arena.run(STEP)
			if _holes().hole_count() < count:
				break
			var now: float = (_at(_holes().hole_slot(1)) - _at(_holes().hole_slot(0))).angle()
			turned += angle_difference(was, now)
			was = now
		check_equal(_holes().hole_count(), count, "none merged nor ended")
		var on: Vector2 = _pack_middle() - from
		check(absf(on.x - HOLE.speed * flown) < HOLE.speed * flown * 0.05 and absf(on.y) < 2.0, "the pack's middle flew on along the aim at the card's speed (%s in %.1f s)" % [on, flown])
		check(absf(turned) > TAU, "its holes turned round each other more than once (%.2f rad)" % turned)


## H11: one gravity for every pair, holes of one cast as of two (no pack's own pull).
func test_every_pair_pulls_by_the_one_gravity() -> void:
	_arena = ArenaScript.new(root)
	_open(["plus_two", "black_hole"])
	_arena.run(HOLE.birth_time + 0.5)
	var holes: CarrierBlackHole = _holes()
	var count: int = holes.hole_count()
	var before: PackedVector2Array = holes._bh_pull.duplicate()
	holes._read_rows()
	holes._attract(STEP)
	for i in count:
		var want: Vector2 = before[i]
		for j in count:
			if j != i:
				var apart: Vector2 = _at(holes.hole_slot(j)) - _at(holes.hole_slot(i))
				want += CarrierBlackHole.gravity_pull(apart, holes._bh_grown[j]).limit_length(SpellLimits.HOLE_PULL_MOST) * STEP
		check(holes._bh_pull[i].is_equal_approx(want), "hole %d pulled by plain gravity (%s, %s)" % [i, holes._bh_pull[i], want])


func _pack_middle() -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for i in _holes().hole_count():
		sum += _at(_holes().hole_slot(i))
	return sum / maxf(_holes().hole_count(), 1.0)


## A lone hole flies straight on at its card's speed: no pack, no pull, no curve of its own (every
## shot's burst is not a hole's, `speed_curve`).
func test_a_lone_hole_flies_steady() -> void:
	var carrier: Carrier = Carriers.of(&"black_hole")
	var spell := CompiledSpell.new()
	check(carrier.speed_curve(spell).is_equal_approx(Vector3.ONE), "no curve but its cards' (%s)" % carrier.speed_curve(spell))
	spell.speed_end *= 0.5
	check(is_equal_approx(carrier.speed_curve(spell).y, 0.5), "a card's curve curves it")
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["black_hole"])
	_arena.run(0.5)
	var from: Vector2 = _at(slot)
	_arena.run(1.0)
	var flown: Vector2 = _at(slot) - from
	check(absf(flown.x - HOLE.speed) < 1.0 and absf(flown.y) < 0.01, "%.1f px a second along its aim (%s)" % [HOLE.speed, flown])


## Spiral (the owner, 2026-12-04: "spiral and other projectile modifiers should work for them"): it
## weaves round its line as a shot does.
func test_spiral_weaves_its_flight() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["spiral", "black_hole"])
	check(_arena.projectiles.has_flags(slot, ManagerScript.F_WAVE), "it weaves once born")
	var most: float = 0.0
	for n in int(1.0 / STEP):
		_arena.run(STEP)
		most = maxf(most, absf(_at(slot).y))
	check(most > 4.0, "off its line and back (%.1f px)" % most)
	check(_at(slot).x > HOLE.speed * 0.8, "still going on along its aim (%s)" % _at(slot))


## Return: it flies back home in the second half of its life, as a shot does.
func test_return_brings_it_back() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open_fully(["return", "black_hole"])
	_arena.run(HOLE.lifetime * 0.45)
	var out: float = _at(slot).x
	_arena.run(HOLE.lifetime * 0.3)
	check(_at(slot).x < out - 10.0, "on its way back (%.1f from %.1f)" % [_at(slot).x, out])


## H12: a hole that drifts into a portal's mouth comes out of every exit, the first way out keeping it
## and each other a full copy, as big, with its tally, kin to it (none of them merge at once).
func test_a_hole_through_a_portal_comes_out_of_every_exit() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["plus_two", "portal"])
	_arena.install_cards(0, 1, ["black_hole"])
	check(_arena.cast(0, 0), "the portal is cast")
	check(_arena.cast(0, 1), "the hole is cast")
	var steps: int = 0
	while _holes().hole_count() < 3 and steps < int(3.0 / STEP):
		_arena.run(STEP)
		steps += 1
	check_equal(_holes().hole_count(), 3, "the hole and two copies")
	_arena.run(0.2)
	check_equal(_holes().hole_count(), 3, "none merged")
	var size: float = _arena.projectiles.get_radius_of(_holes().hole_slot(0))
	var span: float = _arena.projectiles.get_span_of(_holes().hole_slot(0))
	for i in _holes().hole_count():
		var slot: int = _holes().hole_slot(i)
		check(_at(slot).length() > 150.0, "each out past its exit (%s)" % _at(slot))
		check(_holes().hole_well(i) >= 0, "each with a well of its own")
		check(absf(_arena.projectiles.get_radius_of(slot) - size) < 0.5, "each as big as the hole (%.1f, %.1f)" % [_arena.projectiles.get_radius_of(slot), size])
		check(is_equal_approx(_arena.projectiles.get_span_of(slot), span), "each with its whole life")
		check(_arena.projectiles.has_flags(slot, ManagerScript.F_HOLE), "each a hole's shot")
		check(_arena.projectiles.get_velocity_of(slot).length() > HOLE.speed * 0.9, "each flying on")


## Only a flying hole halts at a wall (`F_HOLE`): one circling a point ends there as any shot does,
## never halting nor meeting the wall step after step.
func test_a_circling_hole_shot_ends_at_a_wall() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_wall(Rect2(30.0, -40.0, 20.0, 80.0))
	var manager := _arena.projectiles
	var met: Array[int] = [0]
	manager.wall_met.connect(func(_caster: int, _at_wall: Vector2, _way: Vector2, _tag: int, _shot: int) -> void: met[0] += 1)
	var flying: int = manager.spawn(9, Vector2(0.0, -20.0), Vector2(60.0, 0.0), 5.0, 3.0, 0)
	manager.set_hole(flying)
	var circling: int = manager.spawn(9, Vector2(0.0, 20.0), Vector2(60.0, 0.0), 5.0, 3.0, 0)
	manager.set_hole(circling)
	check(manager.set_orbit(circling, 40.0, 0.0, 3.0, Vector2(0.0, 20.0)), "set circling")
	var seq: int = manager.get_seq_of(circling)
	_arena.run(1.5)
	check(manager.is_alive(flying) and manager.motion_of(flying) == ManagerScript.MOTION_STILL, "the flying one halted")
	check(not manager.is_alive(circling) or manager.get_seq_of(circling) != seq, "the circling one ended at the wall")
	check_equal(met[0], 1, "only the halt met the wall without ending")


## H7's pacing (the owner, 2026-12-17: "Spread over ticks"): a hole a trigger fires counts as
## the pacing's budget over WELLS_MOST shots, so a Penta of holes is weighed as five holes', at any tick
## rate's budget (`Tick.per_step`).
func test_a_triggers_hole_weighs_more_in_the_fire_pacing() -> void:
	_arena = ArenaScript.new(root)
	var holes: CompiledStaff = _arena.install_cards(0, 0, [&"on_hit", &"bolt", &"penta", &"black_hole"])
	var bolts: CompiledStaff = _arena.install_cards(0, 1, [&"on_hit", &"bolt", &"penta", &"bolt"])
	var hole_payload: CompiledGroup = holes.casts[0].group.spells[0].triggers[0].payload
	var bolt_payload: CompiledGroup = bolts.casts[0].group.spells[0].triggers[0].payload
	var weight: int = SpellLimits.FIRE_SHOTS_PER_STEP / SpellLimits.WELLS_MOST
	check_equal(_arena.spells._job_launches._shots_of(hole_payload), 5 * weight, "five holes, each weighed")
	check_equal(_arena.spells._job_launches._shots_of(bolt_payload), 5, "five bolts, one each")
	for per_step: int in [SpellLimits.FIRE_SHOTS_PER_STEP / 2, SpellLimits.FIRE_SHOTS_PER_STEP * 2]:
		_arena.spells.fire_shots_per_step = per_step
		check_equal(_arena.spells._job_launches._shots_of(hole_payload), 5 * (per_step / SpellLimits.WELLS_MOST), "a budget of %d: WELLS_MOST holes a step" % per_step)
	_arena.spells.fire_shots_per_step = 1
	check_equal(_arena.spells._job_launches._shots_of(hole_payload), 5, "never less than a shot each")


## The cascade paced (the owner, 2026-12-17: "Spread over ticks"): three +3s on an on-hit Penta of holes
## cast into a crowd; every step after the cast opens no more payload holes than the pacing lets one
## budget fire (whole Pentas within FIRE_SHOTS_PER_STEP), the rest wait, and none is dropped: every
## Penta waited for is fired by the end.
func test_an_on_hit_penta_of_holes_opens_over_a_few_steps() -> void:
	_arena = ArenaScript.new(root)
	for i in 40:
		_arena.add_imp(Vector2(140.0 + (i % 8) * 24.0, 60.0 + (i / 8) * 40.0), 1.0e9)
	_arena.place_caster(0, Vector2(100.0, 140.0))
	_arena.install_cards(0, 0, [&"plus_three", &"plus_three", &"plus_three", &"on_hit", &"black_hole", &"penta", &"black_hole"])
	var opened: Array[int] = [0]
	_arena.bus.carrier_shown.connect(func(_caster: int, card: StringName, _at: Vector2, _way: Vector2, _length: float, _tint: Color, _look: int) -> void:
		if card == &"black_hole":
			opened[0] += 1)
	_arena.projectiles.set_anchor(0, _arena._casters[0])
	check(_arena.spells.press_staff(0, 0, _arena._casters[0], Vector2.RIGHT, 1.0e9) != SpellRuntime.REFUSED, "cast")
	var most: int = (SpellLimits.FIRE_SHOTS_PER_STEP / (5 * (SpellLimits.FIRE_SHOTS_PER_STEP / SpellLimits.WELLS_MOST))) * 5
	var busiest: int = 0
	var made: int = _arena.spells.fires_made
	for step in 240:
		var before: int = opened[0]
		_arena.run(STEP)
		if step > 0:
			busiest = maxi(busiest, opened[0] - before)
			check(opened[0] - before <= most, "step %d opened %d holes, at most %d" % [step, opened[0] - before, most])
	check(_arena.spells.fires_waited > 0, "the cascade waited for room (%d fires)" % _arena.spells.fires_waited)
	check(busiest > 0, "payload holes opened")
	check_equal(opened[0], 10 + 5 * (_arena.spells.fires_made - made), "every Penta fired: the cast's 10 holes, then each fire's five")
