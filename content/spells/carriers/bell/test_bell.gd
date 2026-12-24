extends "res://tests/support/suite.gd"
## The Bell card (content/spells/carriers/bell/; the owner, 2026-12-24): a round wall dropped over its
## caster, or with Homing over a foe, that rings when it is struck. Played through the arena (real registry, shots, spells, combat).
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const Flags := preload("res://core/actors/actors.gd")

## Where the arena's bell falls: on its caster. And where it is struck from outside from.
const SPOT: Vector2 = Vector2.ZERO
const FROM: Vector2 = Vector2(-44.0, 0.0)
const RADIUS: float = 26.0


func _arena(cards: Array = ["bell"]) -> ArenaScript:
	var arena := ArenaScript.new(root)
	arena.projectiles.set_bounds(Rect2(-320.0, -320.0, 640.0, 640.0))
	arena.install_cards(0, 0, cards)
	return arena


## Casts the bell and runs until it stands.
func _dropped(arena: ArenaScript) -> CarrierBell:
	arena.cast(0, 0)
	arena.run(1.0)
	return CarrierBell.of(arena.spells)


## A body as an actor of the table, with a footprint, standing at `at`.
func _body(arena: ArenaScript, at: Vector2, size: float, flags: int = 0) -> Node2D:
	var table: Flags = arena.projectiles.actors
	var id: int = table.open(Flags.TEAM_ENEMIES, Flags.RAMP_ENEMY)
	var body: Node2D = arena.add_guard(id, at)
	table.write_row(id, at, Vector2.ZERO, size, flags)
	return body


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = load("res://content/spells/carriers/bell/bell.tres") as CarrierCard
	check_equal(card.id, &"bell", "its id is its folder")
	check_equal(card.carrier, &"bell", "it is a bell")
	check(absf(card.lifetime - 3.0) <= 0.001, "it stands for the owner's three seconds")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_it_falls_first_and_hurts_nobody_by_landing() -> void:
	var arena := _arena()
	var imp: Node2D = arena.add_imp(SPOT)
	arena.cast(0, 0)
	arena.run(0.3)
	var bells: CarrierBell = CarrierBell.of(arena.spells)
	check_equal(bells.bell_count(), 1, "it is on its way")
	check(not bells.bell_stands(0), "in the air it stands nowhere yet: everyone has its shadow's warning")
	check(arena.projectiles.line_clear(Vector2.ZERO, Vector2(100.0, 0.0)), "and blocks nothing")
	arena.run(0.6)
	check(bells.bell_stands(0), "then it stands")
	check(bells.bell_at(0).distance_to(SPOT) <= 0.01, "on its caster, whatever the aim")
	check_equal(arena.lost(imp), 0, "whoever is under it is unhurt")
	arena.free_all()


func test_nothing_gets_in_or_out() -> void:
	var arena := _arena()
	var bells: CarrierBell = _dropped(arena)
	var grid: RoomGrid = arena.projectiles.grid()
	for n in 72:
		var way: Vector2 = DMath.from_angle(TAU * float(n) / 72.0)
		check(grid.shot_hit(SPOT, SPOT + way * 80.0, false) >= 0.0, "a shot from its middle is stopped, way %d" % n)
		check(grid.shot_hit(SPOT + way * 80.0, SPOT, false) >= 0.0, "and one from outside, way %d" % n)
	check(not arena.projectiles.circle_blocked(SPOT, 9.0), "a middle foe has room to stand in it")
	arena.run(3.5)
	check_equal(bells.bell_count(), 0, "after its three seconds it is gone")
	check(arena.projectiles.line_clear(SPOT, Vector2(200.0, 0.0)), "and blocks nothing")
	arena.free_all()


func test_struck_from_outside_it_hurts_the_foes_near_it() -> void:
	var arena := _arena()
	arena.install_cards(1, 1, ["atom"])
	arena.place_caster(1, FROM)
	var shut_in: Node2D = arena.add_imp(SPOT)
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	var far: Node2D = arena.add_imp(SPOT + Vector2(0.0, 110.0))
	var mate: Node2D = arena.add_guard(1, SPOT + Vector2(0.0, -48.0))
	_dropped(arena)
	arena.cast(1, 1)
	arena.run(1.0)
	check(arena.lost(shut_in) > 0, "a strike from outside hurts who is shut in")
	check(arena.lost(beside) > 0, "and a foe beside it")
	check_equal(arena.lost(far), 0, "not one out of the ring's reach")
	check(absf(arena.combat.health_of(mate) - ArenaScript.IMP_HEALTH) <= 0.001, "and never a friend")
	arena.free_all()


func test_an_enemys_strike_rings_it_for_its_caster() -> void:
	var arena := _arena()
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	var bells: CarrierBell = _dropped(arena)
	arena.shoot_at(Vector2(200.0, 0.0), SPOT)
	arena.run(1.5)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH - 1, "an enemy's shot strikes it")
	check(arena.lost(beside) > 0, "and its ring hurts the enemies all the same")
	arena.free_all()


func test_a_swing_and_a_blast_strike_it() -> void:
	for card: String in ["katana", "hammer", "beam", "pulse"]:
		var arena := _arena()
		arena.install_cards(0, 1, [card])
		var bells: CarrierBell = _dropped(arena)
		arena.place_caster(0, SPOT - Vector2(RADIUS + 14.0, 0.0))
		arena.cast(0, 1)
		arena.run(0.9)
		check(bells.bell_count() == 1 and bells.bell_strength(0) < SpellLimits.BELL_STRENGTH, "%s strikes it" % card)
		arena.free_all()


func test_it_rings_no_faster_than_its_gap() -> void:
	var arena := _arena()
	var bells: CarrierBell = _dropped(arena)
	for n in 12:
		arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.5, 0.5, 40.0)
		arena.run(1.0 / 60.0)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH - 1, "a strike a step for a fifth of a second is one ring")
	arena.free_all()


func test_three_strikes_from_inside_break_it_and_hurt_only_outside() -> void:
	var arena := _arena()
	var shut_in: Node2D = arena.add_imp(SPOT + Vector2(0.0, 6.0))
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	var bells: CarrierBell = _dropped(arena)
	var steps: int = 0
	while bells.bell_count() > 0 and bells.bell_stands(0) and steps < 180:
		if steps % 20 == 0:
			arena.projectiles.sweep(0, SPOT, Vector2.RIGHT, 1, -0.5, 0.5, 40.0)
		arena.run(1.0 / 60.0)
		steps += 1
	check(steps <= 60, "three strikes from inside break it within a second (%d steps)" % steps)
	arena.run(0.5)
	check_equal(arena.lost(shut_in), 0, "a strike from inside does not hurt who is in it")
	check(arena.lost(beside) > 0, "its rings go out")
	arena.free_all()


func test_no_bell_sets_off_another() -> void:
	var arena := _arena()
	arena.install_cards(1, 0, ["bell"])
	arena.place_caster(1, Vector2(0.0, 58.0))
	arena.cast(1, 0)
	var bells: CarrierBell = _dropped(arena)
	check_equal(bells.bell_count(), 2, "two stand near one another")
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.6)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH - 1, "the one struck rings")
	check_equal(bells.bell_strength(1), SpellLimits.BELL_STRENGTH, "the other does not")
	arena.free_all()


func test_a_body_under_its_rim_is_put_in_or_out() -> void:
	var arena := _arena()
	var moved: Dictionary = {}
	arena.bus.target_move_requested.connect(func(_caster: int, body: Node, to: Vector2) -> void: moved[body] = to)
	var inner: Node2D = _body(arena, SPOT + Vector2(0.0, RADIUS - 4.0), 6.0)
	var outer: Node2D = _body(arena, SPOT + Vector2(0.0, -RADIUS - 4.0), 6.0)
	var middle: Node2D = _body(arena, SPOT, 6.0)
	var bells: CarrierBell = _dropped(arena)
	check(bells.bell_stands(0), "it stands")
	check(moved.has(inner) and (moved[inner] as Vector2).distance_to(SPOT) < RADIUS - 6.0, "one more in than out is put in")
	check(moved.has(outer) and (moved[outer] as Vector2).distance_to(SPOT) > RADIUS + 6.0, "one more out is put out")
	check(not moved.has(middle), "one clear of the rim stays where it is")
	for body: Node2D in moved:
		check(not arena.projectiles.circle_blocked(moved[body], 6.0), "and each stands clear of it")
	arena.free_all()


func test_a_boss_or_a_body_too_big_lifts_it_off() -> void:
	for boss: bool in [true, false]:
		var arena := _arena()
		var body: Node2D = _body(arena, SPOT, 9.0 if boss else 18.0, Flags.FLAG_BOSS if boss else 0)
		var bells: CarrierBell = _dropped(arena)
		check(bells.bell_count() == 0 or not bells.bell_stands(0), "it does not stand (boss: %s)" % boss)
		check(arena.combat.health_of(body) < ArenaScript.IMP_HEALTH, "but rings once as it is thrown off")
		check(arena.projectiles.line_clear(SPOT, Vector2(200.0, 0.0)), "and holds nobody")
		arena.free_all()


func test_its_elements_and_triggers_go_with_its_ring() -> void:
	var arena := _arena(["frost", "bell"])
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	_dropped(arena)
	check(not arena.was_given(beside, &"chill"), "a frost bell chills nobody by standing there")
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.4)
	check(arena.was_given(beside, &"chill"), "its ring does")
	arena.free_all()


func test_a_zap_leaves_the_bell_and_does_not_strike_it() -> void:
	var arena := _arena(["zap", "bell"])
	var imp: Node2D = arena.add_imp(SPOT + Vector2(0.0, 44.0))
	var bells: CarrierBell = _dropped(arena)
	arena.run(1.0)
	check(arena.lost(imp) > 0, "its zaps reach a foe outside it")
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH, "and never strike it from inside")
	arena.free_all()


func test_a_wall_beside_it_struck_does_not_ring_it() -> void:
	var arena := _arena()
	# Just past where the bell stands: its rim is 26 out, the wall's face 32.
	arena.add_wall(Rect2(SPOT.x - 60.0, 32.0, 200.0, 16.0))
	var bells: CarrierBell = _dropped(arena)
	check(bells.bell_stands(0), "it stands by the wall")
	arena.shoot_at(SPOT + Vector2(36.0, 0.0), SPOT + Vector2(36.0, 60.0))
	arena.run(0.5)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH, "a shot into the wall is no strike")
	arena.shoot_at(SPOT + Vector2(80.0, 0.0), SPOT)
	arena.run(0.5)
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH - 1, "one into the bell is")
	arena.free_all()


func test_a_pulse_strikes_it_once_and_never_through_a_wall() -> void:
	for walled: bool in [false, true]:
		var arena := _arena()
		var bells: CarrierBell = _dropped(arena)
		if walled:
			arena.add_wall(Rect2(-40.0, -200.0, 8.0, 400.0))
		arena.install_cards(1, 0, ["pulse"])
		arena.place_caster(1, Vector2(-54.0, 0.0))
		check(arena.cast(1, 0), "a pulse goes out")
		arena.run(1.2)
		check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH - (0 if walled else 1), "through a wall it rings nothing" if walled else "its edge strikes the bell once")
		arena.free_all()


func test_it_reaches_a_foe_drawn_over_a_wall() -> void:
	var arena := _arena()
	# A body standing in front of a wall, its middle up over the wall's face.
	arena.add_wall(Rect2(-100.0, -80.0, 300.0, 24.0))
	var imp: Node2D = arena.add_imp(SPOT + Vector2(0.0, -50.0), 100.0, Vector2(0.0, -12.0))
	_dropped(arena)
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.4)
	check(arena.lost(imp) > 0, "its ring hits it, its feet in the open")
	arena.free_all()


func test_a_mend_bell_heals_the_casters_side() -> void:
	var arena := _arena(["mend", "bell"])
	var mate: Node2D = arena.add_guard(1, SPOT + Vector2(0.0, 48.0))
	_dropped(arena)
	arena.hurt(mate, 30)
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.4)
	check(arena.healed() > 0, "its ring heals a friend beside it")
	arena.free_all()


func test_cast_again_it_takes_the_old_ones_place() -> void:
	var arena := _arena()
	var bells: CarrierBell = _dropped(arena)
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.5)
	arena.cast(0, 0)
	arena.run(1.2)
	check_equal(bells.bell_count(), 1, "one stands there, not two")
	check(bells.bell_at(0).distance_to(SPOT) < 0.01, "on the same spot, not short of the old one")
	check_equal(bells.bell_strength(0), SpellLimits.BELL_STRENGTH, "the new one, whole")
	arena.free_all()


func test_held_it_stands_until_it_breaks() -> void:
	var arena := _arena(["hold", "bell"])
	var bells: CarrierBell = _dropped(arena)
	arena.run(4.0)
	check(bells.bell_stands(0), "a held bell stands past its three seconds")
	for n in SpellLimits.BELL_STRENGTH:
		arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
		arena.run(SpellLimits.BELL_GAP + 0.05)
	check(bells.bell_count() == 0 or not bells.bell_stands(0), "and breaks all the same")
	arena.free_all()


func test_homing_drops_it_on_the_nearest_foe_and_bigger_makes_it_wider() -> void:
	var reach: float = (load("res://content/spells/modifiers/homing/homing.tres") as ModifierBase).behaviour_reach
	for far: float in [0.9, 1.15]:
		var arena := _arena(["homing", "bell"])
		var foe: Vector2 = Vector2(0.0, reach * far)
		arena.add_imp(foe)
		var bells: CarrierBell = _dropped(arena)
		check(bells.bell_at(0).distance_to(foe if far < 1.0 else SPOT) < 1.0, "a foe at %.2f of its reach: on %s" % [far, "it" if far < 1.0 else "the caster"])
		arena.free_all()
	var arena := _arena(["homing", "reach", "bell"])
	arena.add_imp(Vector2(0.0, reach * 1.15))
	check(_dropped(arena).bell_at(0).distance_to(SPOT) > reach, "a reach card stretches that reach")
	arena.free_all()
	arena = _arena(["bigger", "bell"])
	_dropped(arena)
	var view := BellView.new()
	CarrierBell.of(arena.spells).read_view(view)
	check(view.radius[0] > RADIUS * 1.2, "a bigger bell is wider: %.1f" % view.radius[0])
	arena.free_all()


## Added shots and a Mirror's second fall on the same spot: one bell, whose ring hits once for each.
## The bell's look draws them all as one: the shots' own drawing has none of them.
func test_no_shot_of_a_stack_is_drawn() -> void:
	var arena: ArenaScript = _arena(["plus_two", "bell"])
	arena.cast(0, 0)
	for seconds: float in [0.2, 0.6]:
		arena.run(seconds)
		check_equal(arena.projectiles.get_count(), 3, "three bells' shots")
		arena.projectiles.update_draw()
		var drawn: int = 0
		for count: int in arena.projectiles._batch_counts:
			drawn += count
		check_equal(drawn, 0, "none drawn as a shot")
	arena.free_all()


func test_the_extra_bells_of_a_cast_stack() -> void:
	var one: float = _rung(["bell"], 1)
	check(one > 0.0, "one bell's ring hurts")
	check(is_equal_approx(_rung(["plus_two", "bell"], 3), one * 3.0), "three bells' ring three times as much")
	_rung(["mirror", "bell"], 2)


## What a foe beside the caster loses to one ring of `cards`, which stack to `bells`.
func _rung(cards: Array, bells: int) -> float:
	var arena := _arena(cards)
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	var it: CarrierBell = _dropped(arena)
	check_equal(it.bell_count(), 1, "%s: one stands" % [cards])
	check_equal(it.bell_stack(0), bells, "%s: of so many" % [cards])
	var view := BellView.new()
	it.read_view(view)
	check(view.bells == 1 and view.stack[0] == bells, "%s: drawn as one" % [cards])
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.4)
	var lost: float = arena.lost(beside)
	arena.run(4.0)
	check_equal(arena.projectiles.get_count(), 0, "%s: all gone with it" % [cards])
	arena.free_all()
	return lost


## Each of a cast's stacked bells goes off as it ends; broken early, all of them at once.
func test_stacked_bells_blast_together_as_they_end() -> void:
	var arena := _arena(["blast", "plus_two", "bell"])
	var bells: CarrierBell = _dropped(arena)
	var blasts: Array[int] = [0]
	arena.bus.cue_shown.connect(func(_c: int, _cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void: blasts[0] += 1)
	for n in 3:
		arena.projectiles.sweep(0, SPOT, Vector2.RIGHT, 1, -0.5, 0.5, 40.0)
		arena.run(SpellLimits.BELL_GAP + 0.05)
	check(bells.bell_count() == 0 or not bells.bell_stands(0), "broken from inside")
	check(blasts[0] >= 3, "each of the three went off (%d)" % blasts[0])
	arena.free_all()


## Two bells in one group land in one another; neither hides the foes round them from the other's ring.
func test_two_spells_bells_on_one_spot_both_ring() -> void:
	var arena := _arena(["double", "frost", "bell", "bell"])
	var beside: Node2D = arena.add_imp(SPOT + Vector2(0.0, 48.0))
	var bells: CarrierBell = _dropped(arena)
	check_equal(bells.bell_count(), 2, "both stand")
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(0.4)
	check(bells.bell_strength(0) < SpellLimits.BELL_STRENGTH and bells.bell_strength(1) < SpellLimits.BELL_STRENGTH, "one strike rings both")
	check(arena.lost(beside) >= 2.0 * _rung(["bell"], 1), "and both hurt")
	arena.free_all()


func test_nova_drops_them_in_a_ring_round_its_caster() -> void:
	var arena := _arena(["nova", "bell"])
	var bells: CarrierBell = _dropped(arena)
	check_equal(bells.bell_count(), 8, "eight")
	for i in bells.bell_count():
		check(absf(bells.bell_at(i).distance_to(SPOT) - RADIUS * CarrierSky.NOVA_OUT) < 0.5, "one bell's width out")
	arena.free_all()


## A body may have what it calls from the sky come down elsewhere (`Spells.set_strike_place`), a bell as a bolt.
func test_it_comes_down_where_its_caster_has_it() -> void:
	var arena := _arena()
	var there: Vector2 = SPOT + Vector2(90.0, 40.0)
	arena.spells.set_strike_place(0, there)
	var bells: CarrierBell = _dropped(arena)
	check(bells.bell_count() == 1 and bells.bell_at(0).distance_to(there) <= 0.01, "it stands where it was called to")
	arena.free_all()


## Landed on a foe, a chained one drops another on the next, never where a bell of its cast stands.
func test_chain_drops_another_on_the_next_foe() -> void:
	var arena := _arena(["chain", "homing", "bell"])
	var foes: Array[Vector2] = [Vector2(60.0, 0.0), Vector2(66.0, 8.0), Vector2(120.0, 0.0)]
	for at in foes:
		arena.add_imp(at)
	var bells: CarrierBell = _dropped(arena)
	arena.run(0.6)
	check(bells.bell_count() >= 2, "it went on")
	if bells.bell_count() >= 2:
		check(bells.bell_at(1).distance_to(foes[2]) < 1.0, "to the foe outside the first, not the one shut in with it")
	arena.free_all()
	arena = _arena(["chain", "bell"])
	arena.add_imp(Vector2(60.0, 0.0))
	bells = _dropped(arena)
	arena.run(0.6)
	check_equal(bells.bell_count(), 1, "one that lands on no foe goes nowhere")
	arena.free_all()


## Struck and ended, it leaves its cells and its spell's count behind it clean.
func test_it_leaves_nothing_behind() -> void:
	var arena := _arena()
	_dropped(arena)
	arena.projectiles.sweep(0, FROM, Vector2.RIGHT, 1, -0.2, 0.2, 40.0)
	arena.run(4.0)
	check_equal(CarrierBell.of(arena.spells).bell_count(), 0, "no bell is left")
	check_equal(arena.projectiles.get_count(), 0, "nor its shot")
	check(not arena.projectiles._any_solid, "nor a wall")
	arena.free_all()
