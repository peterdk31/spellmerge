extends "res://tests/support/suite.gd"
## The black hole carrier, its bodies part (docs/milestones/black-hole-carrier.md, step BH1): it opens
## `ray_length` ahead, short of a wall (H1); it pulls its caster's foes and no teammate, its caster
## or a prop, harder near its core (H2); its core crushes any body in it, its caster's too, again
## every tick (H3); it collapses where it was when its shot ends, three times its damage within half
## its pull reach, throwing what is there outward (H6), and not when it is ended quietly; Bigger
## widens its pull with its core; homing creeps it. Shots pass it by until BH2.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const HOLE: CarrierCard = preload("res://content/spells/carriers/black_hole/black_hole.tres")

const STEP: float = 1.0 / 60.0

var _arena: ArenaScript = null


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


func _holes() -> CarrierBlackHole:
	return CarrierBlackHole.of(_arena.spells)


## Casts `cards` from staff 0 along `dir` and runs on until the hole has opened (its wind-up).
func _open(cards: Array, dir: Vector2 = Vector2.RIGHT) -> int:
	_arena.install_cards(0, 0, cards)
	check(_arena.cast(0, 0, dir), "the hole is cast")
	var steps: int = 0
	while _holes().hole_count() == 0 and steps < 120:
		_arena.run(STEP)
		steps += 1
	check(_holes().hole_count() >= 1, "a hole opened")
	return _holes().hole_slot(0) if _holes().hole_count() > 0 else -1


func test_the_card() -> void:
	check_equal(HOLE.carrier, &"black_hole", "the card names the black hole carrier")
	check_equal(HOLE.rarity, 4, "fabled (the owner's answer 6 of 2026-12-03)")
	check(HOLE.description.length() <= 60, "its description fits the builder")
	check(HOLE.pull_reach > HOLE.radius and HOLE.pull_strength > 0.0, "its pull reaches past its core")
	var problems: Array[Dictionary] = SpellValidator.check_component(HOLE, SpellValidator.load_manifest())
	check(problems.is_empty(), "the validator takes it: %s" % [problems])
	var carrier: Carrier = Carriers.of(&"black_hole")
	var traits: int = CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE
	check_equal(carrier.traits(), traits, "a rune's traits but GUARD: it eats, it does not block")
	check(carrier.uses(CarrierNumbers.REACH) and carrier.uses(CarrierNumbers.SHOTS) and not carrier.uses(CarrierNumbers.SPEED) and not carrier.uses(CarrierNumbers.PIERCE), "reach and shots count, speed and pierce do not")
	for behaviour: int in [ModifierBase.Behaviour.SHIELD, ModifierBase.Behaviour.DEFLECT, ModifierBase.Behaviour.BOUNCE, ModifierBase.Behaviour.SPIRAL]:
		check(not carrier.works(behaviour), "behaviour %d does nothing on it" % behaviour)
	for behaviour: int in [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.MAGNET, ModifierBase.Behaviour.CHAIN, ModifierBase.Behaviour.ORBIT]:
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


func test_it_opens_ahead_short_of_a_wall() -> void:
	_arena = ArenaScript.new(root)
	var slot: int = _open(["black_hole"])
	var at: Vector2 = _arena.projectiles.get_position_of(slot)
	check(at.distance_to(Vector2(HOLE.ray_length, 0.0)) < 1.0, "ray_length ahead (%s)" % at)
	check_equal(_arena.projectiles.get_radius_of(slot), HOLE.radius, "its core as big as its card")
	_arena.free_all()
	_arena = ArenaScript.new(root)
	_arena.add_wall(Rect2(50.0, -40.0, 20.0, 80.0))
	slot = _open(["black_hole"])
	at = _arena.projectiles.get_position_of(slot)
	check(at.x <= 50.0, "short of the wall (%s)" % at)


func test_it_pulls_foes_and_not_its_caster_or_a_teammate() -> void:
	_arena = ArenaScript.new(root)
	_arena.pushable = true
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 50.0))
	var mate: Node2D = _arena.add_guard(1, Vector2(HOLE.ray_length, -50.0))
	var caster: Node2D = _arena.add_guard(0, Vector2.ZERO)
	_open(["black_hole"])
	_arena.run(STEP)
	check(_arena.combat.knockback_of(imp).y < 0.0, "the imp is pulled toward it (%s)" % _arena.combat.knockback_of(imp))
	check_equal(_arena.combat.knockback_of(mate), Vector2.ZERO, "the teammate is not")
	check_equal(_arena.combat.knockback_of(caster), Vector2.ZERO, "nor its caster")
	_arena.run(0.5)
	check(imp.global_position.y < 50.0, "the imp is drawn in (%s)" % imp.global_position)


func test_its_pull_is_stronger_near_its_core() -> void:
	_arena = ArenaScript.new(root)
	var near: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 24.0))
	var far: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, -68.0))
	var out: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 120.0))
	_open(["black_hole"])
	_arena.run(STEP)
	var strong: float = _arena.combat.knockback_of(near).length()
	var weak: float = _arena.combat.knockback_of(far).length()
	check(strong > weak and weak > 0.0, "near its core harder than near its edge (%.1f, %.1f)" % [strong, weak])
	check(strong <= HOLE.pull_strength and weak >= HOLE.pull_strength * SpellLimits.HOLE_EDGE_SHARE - 0.01, "between its core's and its edge's strength")
	check_equal(_arena.combat.knockback_of(out), Vector2.ZERO, "past its reach nothing")


func test_its_core_crushes_any_body_its_caster_too_every_tick() -> void:
	_arena = ArenaScript.new(root)
	var caster: Node2D = _arena.add_guard(0, Vector2(HOLE.ray_length, 0.0))
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length + 4.0, 0.0))
	_arena.install_cards(0, 0, ["black_hole"])
	check(_arena.cast(0, 0), "cast from beside it")
	_arena.run(HOLE.wind_up + 0.1)
	var first: int = _arena.lost(imp)
	check(first > 0, "the imp in its core is crushed (%d)" % first)
	check(_arena.lost(caster) > 0, "its caster in its core too (everything hurts everything)")
	_arena.run(SpellLimits.POOL_TICK * 2.0)
	check(_arena.lost(imp) >= first + 2 * int(HOLE.base_damage), "and again every tick (%d, %d)" % [first, _arena.lost(imp)])


func test_it_collapses_where_it_was() -> void:
	_arena = ArenaScript.new(root)
	# Half its pull reach out (36 px), clear of its core: only the collapse reaches it.
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 30.0))
	var away: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, -60.0))
	_open(["black_hole"])
	_arena.run(HOLE.lifetime - 0.2)
	check_equal(_arena.lost(imp), 0, "nothing while it is open, out of its core")
	_arena.run(0.4)
	check_equal(_holes().hole_count(), 0, "it has collapsed")
	check_equal(_arena.lost(imp), int(HOLE.base_damage * SpellLimits.HOLE_COLLAPSE), "three times its damage")
	check(_arena.combat.knockback_of(imp).y > 0.0, "thrown outward (%s)" % _arena.combat.knockback_of(imp))
	check_equal(_arena.lost(away), 0, "past half its reach, nothing")


func test_a_revoked_hole_ends_quietly() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 30.0))
	var slot: int = _open(["black_hole"])
	# As a revoked build ends its shots (`Spells.install_staff`): the manager's, then each carrier's.
	var tag: int = _arena.projectiles.get_tag_of(slot)
	_arena.projectiles.remove_by_tag(tag)
	_holes().end_of(tag)
	_arena.run(0.2)
	check_equal(_holes().hole_count(), 0, "its row is gone")
	check_equal(_arena.lost(imp), 0, "with no collapse")


func test_homing_creeps_it_toward_a_foe() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_imp(Vector2(HOLE.ray_length, 60.0))
	var slot: int = _open(["homing", "black_hole"])
	var was: Vector2 = _arena.projectiles.get_position_of(slot)
	_arena.run(1.0)
	check(_arena.projectiles.get_position_of(slot).y > was.y, "it creeps toward the imp (%s, %s)" % [was, _arena.projectiles.get_position_of(slot)])


func test_shots_pass_it_by_for_now() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_imp(Vector2(HOLE.ray_length * 2.0, 0.0))
	_open(["black_hole"])
	_arena.install_cards(0, 1, ["bolt"])
	check(_arena.cast(0, 1), "a bolt through it")
	_arena.run(0.6)
	check(_arena.lost(_arena.imps[0]) > 0, "the bolt flies on through and hits the imp beyond (BH2 bends and eats it)")


func test_growth_widens_its_pull_over_its_life() -> void:
	_arena = ArenaScript.new(root)
	# Past a plain hole's pull (its reach and the imp's radius), at first.
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, HOLE.pull_reach + 16.0))
	_open(["growth", "black_hole"])
	_arena.run(STEP)
	check_equal(_arena.combat.knockback_of(imp), Vector2.ZERO, "out of reach as it opens")
	_arena.run(HOLE.lifetime - 0.5)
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
	var imp: Node2D = _arena.add_imp(Vector2(HOLE.ray_length, 30.0))
	_open(["black_hole"])
	_holes().end_actor(0)
	check_equal(_holes().hole_count(), 0, "its caster gone: its row goes")
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_arena.lost(imp), 0, "with no collapse")
	_arena.free_all()
	_arena = ArenaScript.new(root)
	imp = _arena.add_imp(Vector2(HOLE.ray_length, 30.0))
	_open(["black_hole"])
	_arena.spells.clear()
	check_equal(_holes().hole_count(), 0, "cleared: its row goes")
	_arena.run(HOLE.lifetime + 0.5)
	check_equal(_arena.lost(imp), 0, "with no collapse")
