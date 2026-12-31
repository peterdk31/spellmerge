extends "res://tests/support/suite.gd"
## A Whip with Spiral (`CarrierWhipWaves`; the owner, 2026-12-31, of a moving mockup: "that is just how the whip should
## work with the spiral card"): waves run down its lash from the hand to its end, each striking everyone it passes once
## and throwing them to the side it moves to. Held, they come on one rope with no seam. What strikes is the rope as
## drawn (`RopeView`). A plain Whip and a foe's are what they were.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const FRAME: float = 1.0 / 60.0

var _view: RopeView = RopeView.new()


## Presses the staff each frame for `seconds`, `each` called after every one.
func _hold(arena: ArenaScript, seconds: float, each: Callable = Callable()) -> void:
	for n in roundi(seconds / FRAME):
		arena.cast(0, 0)
		arena.run(FRAME)
		if each.is_valid():
			each.call()


func _spell(arena: ArenaScript, cards: Array, foe: bool = false) -> CompiledSpell:
	var ids: Array[StringName] = []
	ids.assign(cards.map(func(id: String) -> StringName: return StringName(id)))
	var built: CompiledStaff = arena.spells.compile_staff(ids, ArenaScript.plain_staff(ids.size()), 1.0, -1, PackedInt32Array(), [], foe)
	return built.nodes[0] as CompiledSpell


func _wasted(arena: ArenaScript, cards: Array, foe: bool = false) -> Array:
	var ids: Array[StringName] = []
	ids.assign(cards.map(func(id: String) -> StringName: return StringName(id)))
	return arena.spells.compile_staff(ids, ArenaScript.plain_staff(ids.size()), 1.0, -1, PackedInt32Array(), [], foe).wasted.keys()


func _waves(arena: ArenaScript) -> CarrierWhipWaves:
	return CarrierWhipWaves.of(arena.spells)


func _read(arena: ArenaScript) -> RopeView:
	_waves(arena).read_view(_view)
	return _view


func test_a_card_works_on_it_by_what_the_waves_are() -> void:
	var arena := ArenaScript.new(root)
	check_equal(_wasted(arena, ["spiral", "whip"]), [], "Spiral works on a Whip")
	for card: String in ["reach", "bigger", "faster", "slow", "plus_two", "echo", "hold", "nova", "fire", "shield", "deflect", "blast", "heavy", "spiral"]:
		check_equal(_wasted(arena, [card, "spiral", "whip"]), [], "%s works on its waves" % card)
	check_equal(_wasted(arena, ["pierce", "spiral", "whip"]), [0], "a wave strikes everyone already")
	check_equal(_wasted(arena, ["hold", "whip"]), [0], "a plain Whip still does not hold")
	arena.free_all()


func test_a_foes_whip_is_the_plain_one_and_spiral_does_nothing_on_it() -> void:
	var arena := ArenaScript.new(root)
	check_equal(_wasted(arena, ["spiral", "reach", "whip"], true), [0], "wasted")
	var plain: CompiledSpell = _spell(arena, ["reach", "whip"], true)
	var with_it: CompiledSpell = _spell(arena, ["spiral", "reach", "whip"], true)
	for member: StringName in [&"carrier", &"ray_length", &"damage", &"lifetime", &"wind_up", &"staff_form", &"staff_pose", &"mana_cost", &"wind_down", &"radius"]:
		check_equal(with_it.get(member), plain.get(member), "a foe's %s is the same" % member)
	check_equal(with_it.hit.knockback, plain.hit.knockback, "and it pulls as hard")
	check(not with_it.hit.runs_through and _spell(arena, ["spiral", "whip"]).hit.runs_through, "only a wizard's waves do not stop their caster")
	check_equal(String(with_it.carrier), "whip", "it is the lash")
	arena.free_all()


func test_each_wave_strikes_everyone_it_passes_once_and_throws_them_to_its_side() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var above: Node2D = arena.add_imp(Vector2(110.0, -14.0))
	var below: Node2D = arena.add_imp(Vector2(110.0, 14.0))
	var far: Node2D = arena.add_imp(Vector2(110.0, 70.0))
	var behind: Node2D = arena.add_imp(Vector2(-30.0, 0.0))
	arena.install_cards(0, 0, ["spiral", "whip"])
	arena.cast(0, 0)
	arena.run(2.5)
	var one: int = roundi(_spell(arena, ["spiral", "whip"]).damage)
	check_equal(arena.lost(above), one, "struck once by one wave")
	check_equal(arena.lost(below), one, "and so is one on the other side")
	check(above.global_position.y < -24.0, "thrown up: %s" % above.global_position)
	check(below.global_position.y > 24.0, "thrown down: %s" % below.global_position)
	check(above.global_position.x > 100.0 and below.global_position.x > 100.0, "never pulled in")
	check_equal(arena.lost(far), 0, "not one its rope never comes to")
	check_equal(arena.lost(behind), 0, "nor one behind its caster")
	check_equal(_waves(arena).wave_count(), 0, "the wave is over")
	check_equal(_read(arena).ropes, 0, "and its rope is in")
	arena.free_all()


func test_a_body_is_struck_only_where_the_rope_is_drawn() -> void:
	# As a wave runs past, each imp is struck in the very step the drawn rope first touches it.
	var arena := ArenaScript.new(root)
	for at: Vector2 in [Vector2(50.0, 14.0), Vector2(90.0, -24.0), Vector2(120.0, 26.0), Vector2(150.0, -20.0)]:
		arena.add_imp(at)
	arena.install_cards(0, 0, ["spiral", "whip"])
	var reach: float = 3.0
	var struck: Dictionary = {}
	arena.cast(0, 0)
	for n in 150:
		arena.run(FRAME)
		_read(arena)
		for imp: Node2D in arena.imps:
			if struck.has(imp):
				continue
			var middle: Vector2 = arena.projectiles.target_centre(imp)
			var touch: float = arena.projectiles.target_round(imp) + reach
			var near: float = INF
			for p in (RopeView.POINTS - 1) * _view.ropes:
				near = minf(near, Geometry2D.get_closest_point_to_segment(middle, _view.points[p], _view.points[p + 1]).distance_to(middle))
			if arena.lost(imp) > 0:
				struck[imp] = true
				check(near <= touch + 6.0, "struck by the rope drawn: %.1f px off it, touching at %.1f" % [near, touch])
			else:
				check(near >= touch - 6.0, "not struck while the rope lies on it: %.1f px" % near)
	check_equal(struck.size(), 4, "each was reached")
	arena.free_all()


func test_held_its_waves_run_on_down_one_rope_with_no_seam() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["spiral", "whip"], 0.15)
	var high: float = CarrierWhipWaves.height(_spell(arena, ["spiral", "whip"]))
	_hold(arena, 2.5)
	var id: int = _read(arena).id[0]
	# At a place far down it: from one crest to the next, as high on either side, and no jump between two steps.
	var middle: int = roundi(RopeView.POINTS * 0.7)
	var seen: Array[float] = []
	_hold(arena, 2.4, func() -> void:
		_read(arena)
		check_equal(_view.ropes, 1, "one rope")
		check_equal(_view.id[0], id, "the same one")
		seen.append(_view.points[middle].y))
	var crests: Array[float] = []
	for n in range(1, seen.size() - 1):
		check(absf(seen[n] - seen[n - 1]) < 6.0, "no jump: %.1f to %.1f" % [seen[n - 1], seen[n]])
		if (seen[n] - seen[n - 1]) * (seen[n + 1] - seen[n]) < 0.0:
			crests.append(seen[n])
	check(crests.size() >= 5, "crest after crest: %s" % [crests])
	for n in crests.size():
		check(absf(crests[n]) > high * 0.8 and absf(crests[n]) < high * 1.1, "each whole: %.1f of %.1f" % [crests[n], high])
		check(n == 0 or crests[n] * crests[n - 1] < 0.0, "to either side in turn")
	arena.free_all()


func test_it_reaches_five_tiles_and_a_reach_card_makes_it_longer() -> void:
	var arena := ArenaScript.new(root)
	check_equal(roundi(_spell(arena, ["spiral", "whip"]).ray_length), 160, "five tiles")
	var far: Node2D = arena.add_imp(Vector2(220.0, 12.0))
	arena.install_cards(0, 0, ["spiral", "whip"])
	_hold(arena, 3.0)
	check_equal(arena.lost(far), 0, "out of reach")
	arena.install_cards(0, 0, ["reach", "spiral", "whip"])
	_hold(arena, 3.0)
	check(arena.lost(far) > 0, "reached with a Reach card")
	check(_read(arena).length[0] > 200.0, "and drawn out to there: %.0f" % _view.length[0])
	arena.free_all()


func test_cards_that_shape_the_waves() -> void:
	var arena := ArenaScript.new(root)
	var plain: CompiledSpell = _spell(arena, ["spiral", "whip"])
	var twice: CompiledSpell = _spell(arena, ["spiral", "spiral", "whip"])
	var big: CompiledSpell = _spell(arena, ["bigger", "spiral", "whip"])
	var fast: CompiledSpell = _spell(arena, ["faster", "spiral", "whip"])
	check(CarrierWhipWaves.height(twice) > CarrierWhipWaves.height(plain) * 1.5, "two Spirals: higher waves")
	check(CarrierWhipWaves.height(big) > CarrierWhipWaves.height(plain) and big.ray_length > plain.ray_length and big.radius > plain.radius, "Bigger: higher, longer and thicker")
	check(CarrierWhipWaves.speed_of(fast) > CarrierWhipWaves.speed_of(plain), "Faster: they run faster")
	arena.free_all()


func test_more_shots_are_more_ropes_and_an_echo_is_a_second_one() -> void:
	for row: Array in [[["plus_two", "spiral", "whip"], 3], [["nova", "spiral", "whip"], 8], [["mirror", "spiral", "whip"], 2]]:
		var arena := ArenaScript.new(root)
		arena.install_cards(0, 0, row[0], 0.15)
		_hold(arena, 2.0)
		check_equal(_read(arena).ropes, row[1], "%s: that many ropes, held on" % [row[0]])
		arena.free_all()
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(100.0, 0.0))
	arena.install_cards(0, 0, ["echo", "spiral", "whip"])
	arena.cast(0, 0)
	arena.run(0.9)
	check_equal(_read(arena).ropes, 2, "an echo's is its own, so it cannot cancel the first")
	arena.run(2.0)
	var spell: CompiledSpell = _spell(arena, ["echo", "spiral", "whip"])
	check_equal(arena.lost(imp), int(spell.hit.damage + spell.echo_hit.damage), "struck by both, the echo half as hard")
	arena.free_all()


func test_hold_keeps_the_waves_coming_by_itself() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hold", "spiral", "whip"])
	arena.cast(0, 0)
	arena.run(4.0)
	check_equal(_read(arena).ropes, 1, "one press, and its rope is still going")
	check(_view.length[0] > 150.0, "all out: %.0f" % _view.length[0])
	arena.free_all()


func test_on_hit_goes_off_once_an_enemy_a_wave() -> void:
	var arena := ArenaScript.new(root)
	for at: Vector2 in [Vector2(100.0, 10.0), Vector2(120.0, -10.0)]:
		arena.add_imp(at)

	arena.install_cards(0, 0, ["on_hit", "spiral", "whip", "rune"])
	arena.cast(0, 0)
	arena.run(1.6)
	check_equal(arena.projectiles.get_count(), 2, "one rune for each enemy it struck")
	arena.free_all()


func test_a_wall_ends_the_rope_and_shelters_who_is_behind_it() -> void:
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(80.0, -200.0, 8.0, 400.0))
	var hidden: Node2D = arena.add_imp(Vector2(110.0, 0.0))
	arena.install_cards(0, 0, ["spiral", "whip"], 0.15)
	_hold(arena, 2.0, func() -> void:
		_read(arena)
		for p in _view.ropes * RopeView.POINTS:
			check(_view.points[p].x <= 80.5, "drawn short of the wall: %s" % _view.points[p]))
	check_equal(arena.lost(hidden), 0, "nobody behind it is struck")
	arena.free_all()


func test_its_rope_ends_with_its_caster() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["spiral", "whip"])
	_hold(arena, 1.0)
	check(_waves(arena).wave_count() > 0, "waves are out")
	_waves(arena).end_actor(0)
	check_equal(_waves(arena).wave_count(), 0, "all gone")
	arena.free_all()


func test_waves_linked_in_a_ring_are_refused_from_the_wire() -> void:
	var state: Dictionary[StringName, Variant] = {
		&"kit": RefCounted.new(),
		&"_ww_on": PackedByteArray([1, 1]),
		&"_ww_born": PackedInt64Array([1, 2]),
		&"_ww_before": PackedInt32Array([-1, 0]),
		&"_ww_after": PackedInt32Array([1, -1]),
	}
	check_equal(CarrierWhipWaves.state_problem(state, null), "", "two waves on one rope")
	state[&"_ww_after"] = PackedInt32Array([1, 0])
	state[&"_ww_before"] = PackedInt32Array([1, 0])
	check(CarrierWhipWaves.state_problem(state, null) != "", "a ring")
	state[&"_ww_after"] = PackedInt32Array([5, -1])
	state[&"_ww_before"] = PackedInt32Array([-1, -1])
	check(CarrierWhipWaves.state_problem(state, null) != "", "a wave that is none")


func test_the_rope_is_drawn_through_the_points_it_strikes_at() -> void:
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(-200.0, 12.0, 400.0, 8.0))
	arena.install_cards(0, 0, ["plus_two", "spiral", "whip"], 0.15)
	var waves: CarrierWhipWaves = _waves(arena)
	_hold(arena, 2.0, func() -> void:
		_read(arena)
		for r in _view.ropes:
			var head: int = waves._ww_rope.rfind(_view.id[r])
			while waves._ww_on[head] == 0 or waves._ww_after[head] >= 0:
				head = waves._ww_rope.rfind(_view.id[r], head - 1)
			for n in RopeView.POINTS:
				check_equal(_view.points[r * RopeView.POINTS + n], waves._point(head, waves.length_of(head) * n / (RopeView.POINTS - 1)), "rope %d, point %d" % [r, n]))
	check_equal(_view.ropes, 3, "three ropes")
	arena.free_all()


func test_waves_piled_up_strike_as_far_out_as_they_are_drawn() -> void:
	# Casts closer together than a wave is long (a Burst's, a payload's) add up on one rope.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["spiral", "whip"])
	arena.cast(0, 0)
	arena.run(0.4)
	var waves: CarrierWhipWaves = _waves(arena)
	var spell: CompiledSpell = waves._ww_spell[0]
	var tag: int = waves._ww_tag[0]
	waves.end_actor(0)
	var off: float = CarrierWhipWaves.height(spell) * 2.2
	var imp: Node2D = arena.add_imp(Vector2(110.0, -off))
	for n in 4:
		waves.start(spell, tag, 0, Vector2.ZERO, Vector2.RIGHT, 0, -1, null, SpellRuntime.CASTER_POINT, 0, false)
		arena.run(0.08)
	check_equal(_read(arena).ropes, 1, "one rope")
	var highest: float = 0.0
	for n in 90:
		arena.run(FRAME)
		_read(arena)
		for p in _view.ropes * RopeView.POINTS:
			highest = minf(highest, _view.points[p].y)
	check(highest < -off, "drawn out to it: %.1f of %.1f" % [highest, -off])
	check(arena.lost(imp) > 0, "and it is struck")
	arena.free_all()


func test_rope_a_wave_has_run_off_strikes_nobody() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["spiral", "whip"])
	arena.cast(0, 0)
	arena.run(0.26 + CarrierWhipWaves.PACE * 1.5 + 0.35)
	check_equal(_read(arena).ropes, 1, "the wave is still on its way out")
	var late: Node2D = arena.add_imp(Vector2(30.0, 0.0))
	arena.run(1.5)
	check_equal(arena.lost(late), 0, "one who walks in behind it")
	arena.free_all()


func test_it_cracks_at_a_wall_as_the_wave_gets_there() -> void:
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(44.0, -200.0, 8.0, 400.0))
	arena.install_cards(0, 0, ["spiral", "whip"])
	arena.cast(0, 0)
	var waves: CarrierWhipWaves = _waves(arena)
	var took: float = 0.0
	while took < 3.0 and not (waves.on(0) and waves.cracked_at(0).is_finite()):
		arena.run(FRAME)
		took += FRAME
	check(took < 0.26 + CarrierWhipWaves.PACE_MOST * CarrierWhipWaves.CRACK_AT + 0.3, "after %.2f s" % took)
	arena.free_all()


func test_a_wave_lasts_from_one_cast_to_the_next_and_an_echos_as_long() -> void:
	var arena := ArenaScript.new(root)
	var staff: StaffBase = ArenaScript.plain_staff(3)
	staff.wind_up = 0.2
	staff.cooldown = 0.1
	var ids: Array[StringName] = [&"echo", &"spiral", &"whip"]
	var built: CompiledStaff = arena.spells.compile_staff(ids, staff)
	arena.spells.install_staff(0, 0, built)
	_hold(arena, 2.5)
	var waves: CarrierWhipWaves = _waves(arena)
	var echoes: int = 0
	for at in waves._ww_on.size():
		if waves._ww_on[at] != 0:
			var period: float = clampf(built.casts[0].delay + built.casts[0].wind_up, CarrierWhipWaves.PACE_LEAST, CarrierWhipWaves.PACE_MOST)
			check(absf(waves._ww_pace[at] - period) < 0.001, "wave %d takes %.3f s of %.3f" % [at, waves._ww_pace[at], period])
			echoes += waves._ww_echoed[at]
	check(echoes > 0, "echoes among them")
	arena.free_all()
