extends "res://tests/support/card_rig.gd"
## The Orbit card (content/spells/modifiers/orbit/; owner, 2026-11-09; docs/milestones/
## carrier-modifiers.md Part 5): the next carrier circles its caster instead of going out. It changes
## only how the carrier moves: one of whatever it carries, starting the way it would have gone, at
## the card's radius, turning by the card's drift plus the carrier's own speed over the radius, for
## the card's 3 s (`lifetime_base`, which Slow and Reach still stretch). No special rules: room walls
## end a circling shot (ghost passes), the AI sees it, homing does nothing on it. A beam starts
## on the circle, points straight out and goes round by itself (the owner, 2026-12-22).
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const World := preload("res://tests/support/card_rules_world.gd")
## Where the caster stands in these tests.
const AT := Vector2(200.0, 200.0)


func _orbit() -> ModifierBase:
	return _modifier(&"orbit")


## Where `player` stands: each its own place, far apart.
func _at(player: int) -> Vector2:
	return AT + Vector2(0.0, 400.0 * player)


## Every player's anchor, for `_tick`.
func _all() -> Dictionary:
	return {0: _at(0), 1: _at(1), 2: _at(2), 3: _at(3)}


func _cast(modifiers: Array, carrier_card: StringName = &"bolt", direction: Vector2 = Vector2.RIGHT, player: int = 0) -> int:
	_mgr.set_anchor(player, _at(player))
	return _cast_with(carrier_card, modifiers, player, _at(player), direction)


## The way round its caster's place `centre` the shot in `slot` is (radians).
func _angle_of(slot: int, centre: Vector2 = AT) -> float:
	return DMath.angle(_mgr.get_position_of(slot) - centre)


## Radians the first shot of each of `tags` (player n's the n-th) turns over `steps` steps, summed
## step by step so a fast one is not wrapped away.
func _turned(tags: Array[int], steps: int) -> Array[float]:
	var slots: Array[int] = []
	var last: Array[float] = []
	var total: Array[float] = []
	for n in tags.size():
		slots.append(_slots(tags[n])[0])
		last.append(_angle_of(slots[n], _at(n)))
		total.append(0.0)
	for step in steps:
		_tick(1, _all())
		for n in tags.size():
			var now: float = _angle_of(slots[n], _at(n))
			total[n] += wrapf(now - last[n], -PI, PI)
			last[n] = now
	return total


func test_the_card_is_an_orbit_modifier() -> void:
	var card: ModifierBase = _check_card(&"orbit", 2) as ModifierBase
	check(card != null, "orbit is a modifier")
	if card == null:
		return
	check_equal(card.behaviour, ModifierBase.Behaviour.ORBIT, "it circles")
	check_equal(card.behaviour_reach, 36.0, "a 36 px circle")
	check(is_equal_approx(card.behaviour_strength, 1.0 / 3.0), "a drift of a third of a turn a second")
	check_equal(card.lifetime_base, 3.0, "it circles for 3 s, through the general field")
	check_equal(card.extra_pierce, 0, "no pierce of its own")
	check_equal(card.shot_mult, 1, "no count of its own")
	check_equal(card.cue, &"orbit", "its cue is the ring of motes")


func test_it_works_for_all_four_players_at_once() -> void:
	_four_players_cast([&"orbit", &"bolt"], false)
	for player in 4:
		check(_mgr.get_count_for(player) > 0, "player %d has a circling shot" % player)


func test_one_bolt_circles_its_caster_from_the_aim() -> void:
	var tag: int = _cast([&"orbit"], &"bolt", Vector2.DOWN)
	var slots: Array[int] = _slots(tag)
	check_equal(slots.size(), 1, "one of what it carries")
	if slots.is_empty():
		return
	var start: Vector2 = _mgr.get_position_of(slots[0])
	check(start.is_equal_approx(AT + Vector2.DOWN * 36.0), "it starts on the circle the way it would have gone (%s)" % start)
	_tick(30, {0: AT})
	check(absf(_mgr.get_position_of(slots[0]).distance_to(AT) - 36.0) < 0.01, "it stays on the circle")
	check(not _mgr.get_position_of(slots[0]).is_equal_approx(start), "and turns")
	_tick(30, {0: AT + Vector2(80.0, 0.0)})
	check(absf(_mgr.get_position_of(slots[0]).distance_to(AT + Vector2(80.0, 0.0)) - 36.0) < 0.01, "it follows its caster")


func test_it_turns_by_its_drift_plus_its_speed() -> void:
	var bolt: CompiledSpell = _compile_with(&"bolt", [&"orbit"])
	var atom: CompiledSpell = _compile_with(&"atom", [&"orbit"])
	check(atom.speed > bolt.speed, "an atom is faster than a bolt")
	var tags: Array[int] = [_cast([&"orbit"], &"bolt", Vector2.RIGHT, 0), _cast([&"orbit"], &"atom", Vector2.RIGHT, 1), _cast([&"orbit", &"slow"], &"bolt", Vector2.RIGHT, 2)]
	var turned: Array[float] = _turned(tags, 30)
	var bolt_turn: float = turned[0]
	var atom_turn: float = turned[1]
	var slow_turn: float = turned[2]
	check(bolt_turn > 0.0, "a bolt goes round (%.2f rad)" % bolt_turn)
	check(atom_turn > bolt_turn, "an atom outturns a bolt (%.2f > %.2f rad)" % [atom_turn, bolt_turn])
	check(slow_turn < bolt_turn, "slow turns it slower (%.2f < %.2f rad)" % [slow_turn, bolt_turn])


func test_it_lasts_the_cards_time_and_slow_or_reach_stretch_it() -> void:
	check(is_equal_approx(_compile_with(&"bolt", [&"orbit"]).lifetime, 3.0), "a bolt circles for 3 s")
	check(is_equal_approx(_compile_with(&"beam", [&"orbit"]).lifetime, 3.0), "and a beam goes round for 3 s, whatever its own life")
	var slowed: float = _compile_with(&"bolt", [&"orbit", &"slow"]).lifetime
	check(is_equal_approx(slowed, _compile_with(&"bolt", [&"slow", &"orbit"]).lifetime), "in any order")
	check(slowed > 3.0, "slow stretches it (%.2f s)" % slowed)
	check(is_equal_approx(_compile_with(&"beam", [&"orbit", &"slow", &"slow"]).lifetime, 27.0), "a beam with two goes on for 27 s")
	check(_compile_with(&"bolt", [&"reach", &"orbit"]).lifetime > 3.0, "reach on a flying shot stretches it too")
	var tag: int = _cast([&"orbit"])
	_tick(ceili(3.0 / DT) + 4, {0: AT})
	check_equal(_slots(tag).size(), 0, "it ends after its time")
	check_equal(_spells.live_shots(tag), 0, "and counts as ended")


func test_split_circles_as_a_cluster_and_nova_as_a_ring() -> void:
	var cluster: int = _cast([&"orbit", &"plus_two"])
	var slots: Array[int] = _slots(cluster)
	check(slots.size() > 1, "split makes more of it (%d)" % slots.size())
	for slot in slots:
		check(absf(_mgr.get_position_of(slot).distance_to(AT) - 36.0) < 0.01, "each on the circle")
	var ring: int = _cast([&"orbit", &"nova"], &"bolt", Vector2.RIGHT, 1)
	var angles: Array[float] = []
	for slot in _slots(ring):
		angles.append(_angle_of(slot, _at(1)))
	check_equal(angles.size(), 8, "a nova of it is eight")
	angles.sort()
	for n in range(1, angles.size()):
		check(absf(angles[n] - angles[n - 1] - TAU / 8.0) < 0.01, "spread evenly round (%.3f)" % (angles[n] - angles[n - 1]))


func test_it_hits_what_it_passes_again_each_time_round() -> void:
	var imp: Node2D = _target(AT + Vector2(0.0, 36.0), 6.0)
	_cast([&"orbit", &"pierce", &"pierce"])
	_tick(170, {0: AT})
	var times: int = 0
	for hit: Array in _hits:
		if hit[1] == imp:
			times += 1
	check(times >= 2, "an imp on the circle is hit each time round (%d)" % times)


func test_a_room_wall_ends_it_and_ghost_passes() -> void:
	# A wall across each caster's circle, below it.
	var walls: Array[Rect2] = []
	for player in 2:
		walls.append(Rect2(_at(player).x - 6.0, _at(player).y + 20.0, 12.0, 40.0))
	_mgr.set_walls(walls)
	var plain: int = _cast([&"orbit"], &"bolt", Vector2.RIGHT, 0)
	var ghost: int = _cast([&"orbit", &"ghost"], &"bolt", Vector2.RIGHT, 1)
	_tick(90, _all())
	check_equal(_slots(plain).size(), 0, "a wall across its circle ends it, as any shot")
	check_equal(_slots(ghost).size(), 1, "a ghost one passes through")


## Bounce follows its own rule on a circler (owner, 2026-11-09: "Build it"): at the wall across its
## circle it turns back round the way it came, so it swings to and fro on the open arc, never in the
## wall, until its bounces are spent; then the wall ends it, as it ends a plain one at once.
func test_bounce_swings_it_to_and_fro_on_the_open_arc() -> void:
	var walls: Array[Rect2] = []
	for player in 2:
		walls.append(Rect2(_at(player).x - 6.0, _at(player).y + 20.0, 12.0, 40.0))
	_mgr.set_walls(walls)
	var plain: int = _cast([&"orbit"], &"bolt", Vector2.RIGHT, 0)
	var bouncing: int = _cast([&"orbit", &"bounce"], &"bolt", Vector2.RIGHT, 1)
	var wall: Rect2 = walls[1]
	var lived: int = 0
	var inside: bool = false
	var way_changed: bool = false
	var last_way: float = 0.0
	for step in 120:
		_tick(1, _all())
		var slots: Array[int] = _slots(bouncing)
		if slots.is_empty():
			break
		lived = step + 1
		var at: Vector2 = _mgr.get_position_of(slots[0])
		inside = inside or wall.has_point(at)
		var way: float = signf((at - _at(1)).cross(_mgr.get_velocity_of(slots[0])))
		way_changed = way_changed or (last_way != 0.0 and way != last_way)
		last_way = way
	check_equal(_slots(plain).size(), 0, "a plain one ends on the wall")
	check(lived > 30, "a bouncing one lives on past the wall (%d steps)" % lived)
	check(way_changed, "it turned back round its circle")
	check(not inside, "never inside the wall")
	_tick(240, _all())
	check_equal(_slots(bouncing).size(), 0, "its bounces spent, the wall ends it too")


func test_the_ai_sees_a_circling_shot() -> void:
	# It starts below its caster going round to the left: the AI reads it along that tangent, as any shot.
	_cast([&"orbit"], &"bolt", Vector2.DOWN)
	var seen: float = _mgr.threat(AT + Vector2(-20.0, 36.0), 8.0, ActorSeats.ActorsScript.NONE, -1, 2.0)
	check(seen >= 0.0, "a point ahead of it on its tangent is threatened (%.2f s)" % seen)


func test_homing_does_nothing_on_it() -> void:
	check_equal(_compile_with(&"bolt", [&"orbit", &"homing"]).homing_range, 0.0, "a circling carrier has no heading to steer")
	check(_compile_with(&"bolt", [&"homing"]).homing_range > 0.0, "a bolt alone homes")


## The live beams' rows, in the order they were cast.
func _beams() -> Array[int]:
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	var rows: Array[int] = []
	for at in beams.beam_slots():
		if beams.beam_on(at):
			rows.append(at)
	return rows


## Which way live beam `at` points (radians).
func _way_of(at: int) -> float:
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	return DMath.angle(beams.beam_point(at, 1) - beams.beam_origin(at))


## Live beam `at` starts at `tip`.
func _check_starts_at(at: int, tip: Vector2, what: String) -> void:
	var from: Vector2 = CarrierBeam.of(_spells).beam_origin(at)
	check(from.distance_to(tip) < 0.01, "%s: it starts at the tip (%.2f px off)" % [what, from.distance_to(tip)])


## Stands `player` at `at` aiming along `aim`, their staff's tip 14 px out from the hand; the tip.
func _hold(player: int, at: Vector2, aim: Vector2) -> Vector2:
	_spells.set_aim(player, at + aim * 14.0, aim, at)
	return at + aim * 14.0


## The beam cast by `player` with `modifiers` turns this many degrees in a second.
func _degrees_a_second(modifiers: Array, player: int) -> float:
	_cast(modifiers, &"beam", Vector2.RIGHT, player)
	var at: int = _beams()[-1]
	var before: float = _way_of(at)
	_tick(30, _all())
	return rad_to_deg(wrapf(_way_of(at) - before, 0.0, TAU)) * 2.0


## The owner, 2026-12-22: "Currently it just turns the player, instead it should automatically rotate
## around the caster".
func test_a_beam_goes_round_its_caster_from_the_aim() -> void:
	_cast([&"orbit"], &"beam", Vector2.DOWN)
	check_equal(_beams().size(), 1, "one beam")
	check(absf(angle_difference(_way_of(0), PI / 2.0)) < 0.001, "it starts the way it was cast")
	_check_starts_at(0, AT, "at the cast")
	_tick(60, {0: AT})
	check_equal(_beams().size(), 1, "still on after a second (it lasts the card's 3 s)")
	check(absf(angle_difference(_way_of(0), PI / 2.0 + TAU / 3.0)) < 0.01, "a third of a turn on in a second")
	_check_starts_at(0, AT, "a second on")
	var tip: Vector2 = _hold(0, AT + Vector2(150.0, -80.0), Vector2.DOWN)
	_tick(1, {0: AT + Vector2(150.0, -80.0)})
	_check_starts_at(0, tip, "its caster teleported")
	check(absf(angle_difference(_way_of(0), PI / 2.0 + TAU / 3.0)) < 0.05, "and it turned on from where it was")


## The owner, 2026-12-22: "It should fire from the staff tip like everything else". It turns across its
## own caster's body then, and spares it, a wizard's and a totem's alike.
func test_a_circling_beam_leaves_the_staffs_tip_and_spares_its_caster() -> void:
	for cards: Array in [[&"beam"], [&"orbit", &"beam"], [&"totem", &"orbit", &"beam"]]:
		var world: World = _world()
		var row: Array[StringName] = []
		row.assign(cards)
		var wizard: Actor = world.add_wizard(row)
		var foe := world.add_enemy(&"E", Vector2(100.0, 0.0)) as Actor
		world.press()
		world.run(0.3, 0.3)
		var caster: Actor = world.entities.body_of_kind(&"totem", wizard.id) if cards[0] == &"totem" else wizard
		var beams: CarrierBeam = CarrierBeam.of(world.spells)
		check_equal(beams.beam_count(), 1, "%s: one beam" % [cards])
		for at in beams.beam_slots():
			if beams.beam_on(at):
				var off: float = beams.beam_origin(at).distance_to(caster.muzzle_position())
				check(off < 0.01, "%s: from its caster's staff tip (%.2f px off)" % [cards, off])
		world.run(3.5, 3.5)
		check(foe.health.health < foe.health.max_health or cards[0] == &"totem", "%s: its foe is hit" % [cards])
		check_equal(caster.health.health, caster.health.max_health, "%s: its caster is not" % [cards])
		world.free_all()


func _world() -> World:
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = _registry
	var staff := StaffBase.new()
	staff.id = &"orbit_test"
	staff.slots = 16
	staff.cooldown = 0.0
	return World.new(root, shelf, staff)


func test_the_aim_does_not_move_a_circling_beam_after_the_cast() -> void:
	for player in 2:
		_hold(player, _at(player), Vector2.RIGHT)
		_cast([&"orbit"], &"beam", Vector2.RIGHT, player)
	var tip: Vector2 = Vector2.ZERO
	for step in 60:
		# The second wizard aims all round the other way meanwhile.
		tip = _hold(1, _at(1), DMath.from_angle(-0.2 * step))
		_tick(1, _all())
	var beams: Array[int] = _beams()
	check(is_equal_approx(_way_of(beams[0]), _way_of(beams[1])), "both turned as far: %.3f and %.3f" % [_way_of(beams[0]), _way_of(beams[1])])
	_check_starts_at(beams[1], tip, "aiming elsewhere")


func test_a_circling_beam_leaves_its_casters_staff_alone() -> void:
	_spells.set_aim(0, AT + Vector2(14.0, 0.0), Vector2.RIGHT, AT)
	_cast([&"orbit"], &"beam")
	var turned: float = 0.0
	for step in 60:
		_tick(1, {0: AT})
		turned = maxf(turned, absf(_spells.poses().staff_pose(0).x))
	check(turned < 0.001, "the staff never turns (%.3f rad)" % turned)
	check(_spells.poses().staff_pose_dir(0).is_zero_approx(), "and is free of the cast while the beam goes on: it follows the aim")
	check_equal(_beams().size(), 1, "the beam is still on")
	check_equal(_spells.cooldown_left(0, 0), 0.0, "and the staff may cast again")


func test_speed_cards_turn_a_circling_beam() -> void:
	var plain: float = _degrees_a_second([&"orbit"], 0)
	var slow: float = _degrees_a_second([&"orbit", &"slow"], 1)
	var slower: float = _degrees_a_second([&"slow", &"orbit", &"slow"], 2)
	var faster: float = _degrees_a_second([&"orbit", &"faster"], 3)
	check(absf(plain - 120.0) < 0.5, "a plain one turns 120 degrees a second (%.1f)" % plain)
	check(absf(slow - 36.0) < 0.5, "a Slow one 36 (%.1f)" % slow)
	check(absf(slower - 10.8) < 0.5, "two Slow, in any order, 10.8 (%.1f)" % slower)
	check(absf(faster - 180.0) < 0.5, "a Faster one 180 (%.1f)" % faster)


func test_each_copy_of_a_circling_beam_keeps_its_place() -> void:
	for made: Array in [[&"nova", 8], [&"mirror", 2]]:
		_spells.clear()
		_cast([&"orbit", made[0]] if made[0] == &"nova" else [&"mirror", &"orbit"], &"beam")
		for seconds in 2:
			var ways: Array[float] = []
			for at: int in _beams():
				ways.append(wrapf(_way_of(at), 0.0, TAU))
				_check_starts_at(at, AT, "%s" % made[0])
			ways.sort()
			check_equal(ways.size(), made[1], "%s: its beams" % made[0])
			for n in range(1, ways.size()):
				check(absf(ways[n] - ways[n - 1] - TAU / float(made[1])) < 0.01, "%s: evenly round after %d s" % [made[0], seconds])
			_tick(60, {0: AT})
	_spells.clear()
	_cast([&"orbit", &"plus_two"], &"beam")
	var before: Array[float] = []
	for at: int in _beams():
		before.append(_way_of(at))
	check_equal(before.size(), 3, "split makes three")
	_tick(60, {0: AT})
	for n in before.size():
		check(absf(angle_difference(before[n] + TAU / 3.0, _way_of(_beams()[n]))) < 0.01, "each turned as far, its fan kept")


func test_a_circling_beam_ends_quietly_with_its_caster_and_stays_on_while_held() -> void:
	_hold(0, AT, Vector2.RIGHT)
	_cast([&"orbit"], &"beam")
	_spells.clear_aim(0)
	_tick(1)
	check_equal(_beams().size(), 0, "down, or gone: no beam")
	_cast([&"hold", &"orbit"], &"beam", Vector2.RIGHT, 1)
	_tick(240, {1: _at(1)})
	check_equal(_beams().size(), 1, "a held one goes on past its 3 s")
	_check_starts_at(_beams()[0], _at(1), "held")


func test_a_wall_near_the_caster_cuts_a_circling_beam_and_ghost_passes() -> void:
	# A wall to the right of each caster.
	var walls: Array[Rect2] = []
	for player in 2:
		walls.append(Rect2(_at(player).x + 16.0, _at(player).y - 32.0, 8.0, 64.0))
	_mgr.set_walls(walls)
	var beyond: Node2D = _target(_at(0) + Vector2(80.0, 0.0))
	var ghosted: Node2D = _target(_at(1) + Vector2(80.0, 0.0))
	_cast([&"orbit"], &"beam", Vector2.RIGHT, 0)
	_cast([&"orbit", &"ghost"], &"beam", Vector2.RIGHT, 1)
	check(not _hit_targets().has(beyond), "it does not pass the wall")
	check(_hit_targets().has(ghosted), "a ghost one does")


## As a payload it goes round what cast it: the shot as it flies, then where that ended.
func test_a_circling_beam_goes_round_the_shot_that_cast_it() -> void:
	_mgr.set_anchor(0, AT)
	StaffKit.build(_spells, 0, 0, [&"timer", &"bolt", &"orbit", &"beam"] as Array[StringName])
	check(_spells.cast_staff(0, 0, AT, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "a timer bolt that casts one")
	var bolt: int = -1
	for step in 60:
		_tick(1, {0: AT})
		if not _beams().is_empty():
			break
	for slot in _mgr.get_cap():
		if _mgr.is_alive(slot):
			bolt = slot
	check(bolt >= 0 and not _beams().is_empty(), "the bolt flies and has cast a beam")
	if bolt < 0 or _beams().is_empty():
		return
	_tick(5, {0: AT})
	# The runtime steps after the manager, so the beam is round where the bolt is now.
	_check_starts_at(_beams()[0], _mgr.get_position_of(bolt), "round the bolt")
	_mgr.clear()
	_tick(1, {0: AT})
	var left: Vector2 = CarrierBeam.of(_spells).beam_origin(_beams()[0])
	_tick(30, {0: AT})
	_check_starts_at(_beams()[0], left, "round where the bolt ended")


## A body that casts it (a totem) is what it goes round, not the wizard whose spell it is.
func test_a_totems_circling_beam_goes_round_the_totem() -> void:
	var world: World = _world()
	var wizard: Actor = world.add_wizard([&"totem", &"orbit", &"beam"] as Array[StringName])
	world.add_enemy(&"E", Vector2(150.0, 0.0))
	world.press()
	world.run(1.5, 1.5)
	var totem: Actor = world.entities.body_of_kind(&"totem", wizard.id)
	var beams: CarrierBeam = CarrierBeam.of(world.spells)
	check(totem != null and beams.beam_count() > 0, "a totem stands and has cast a beam")
	if totem != null:
		for at in beams.beam_slots():
			if beams.beam_on(at):
				var far: float = beams.beam_origin(at).distance_to(totem.muzzle_position())
				check(far < 1.0, "from the totem's own staff (%.1f px from it)" % far)
	world.free_all()


## The place it goes round once its shot is gone is state: restored over another cast's beam, it goes
## on round the same point, step for step.
func test_a_circling_beam_round_a_point_is_restored_by_a_snapshot() -> void:
	_mgr.set_anchor(0, AT)
	StaffKit.build(_spells, 0, 0, [&"timer", &"bolt", &"orbit", &"beam"] as Array[StringName])
	_spells.cast_staff(0, 0, AT, Vector2.RIGHT, 100.0)
	for step in 60:
		_tick(1, {0: AT})
		if not _beams().is_empty():
			break
	_mgr.clear()
	_tick(2, {0: AT})
	check(not _beams().is_empty(), "a beam goes round the point where its bolt was")
	var areas: Dictionary = {"projectiles": _mgr, "spells": _spells}
	var snapshot := Snapshot.take(areas)
	var played: Array[Vector2] = _ends_over(30)
	_spells.clear()
	_cast([&"orbit"], &"beam", Vector2.UP, 1)
	_tick(5, _all())
	check(snapshot.restore(areas).is_empty(), "restored without problems")
	check_equal(_ends_over(30), played, "it plays on the same")


## Where the first live beam starts and ends at each of the next `steps` steps.
func _ends_over(steps: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for step in steps:
		_tick(1, {0: AT})
		if not _beams().is_empty():
			out.append(CarrierBeam.of(_spells).beam_origin(_beams()[0]))
			out.append(CarrierBeam.of(_spells).beam_point(_beams()[0], 1))
	return out


## Each copy of a Penta goes round its own place on the turning ring, turning with it.
func test_a_pentas_circling_beams_go_round_their_places_on_the_ring() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["penta", "orbit", "beam"])
	check(arena.cast(0, 0), "cast")
	var beams: CarrierBeam = CarrierBeam.of(arena.spells)
	var before: Array[Vector2] = _centres(beams)
	arena.run(0.25)
	var after: Array[Vector2] = _centres(beams)
	check_equal(after.size(), 5, "five beams")
	for n in after.size():
		check(absf(after[n].length() - SpellLimits.PENTA_RING) < 0.1, "round a place on the ring (%s)" % after[n])
		check(absf(absf(before[n].angle_to(after[n])) - SpellLimits.PENTA_TURN * 0.25) < 0.06, "that turned with it (%s to %s)" % [before[n], after[n]])
	arena.free_all()


## What each live beam of `beams` goes round: where it starts.
func _centres(beams: CarrierBeam) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for at in beams.beam_slots():
		if beams.beam_on(at):
			out.append(beams.beam_origin(at))
	return out


## Into a portal's mouth it goes on from the exit as any beam, until it has turned off the mouth.
func test_a_circling_beam_goes_through_a_portal_while_it_points_at_it() -> void:
	var arena := ArenaScript.new(root)
	arena.place_caster(1, Vector2(70.0, 0.0))
	arena.install_cards(1, 0, ["portal"])
	arena.install_cards(0, 0, ["orbit", "beam"])
	check(arena.cast(1, 0), "a portal ahead of the wizard")
	check(arena.cast(0, 0), "the beam")
	var beams: CarrierBeam = CarrierBeam.of(arena.spells)
	arena.run(0.05)
	check_equal(beams.beam_count(), 2, "the beam and its leg out of the exit")
	arena.run(0.7)
	check_equal(beams.beam_count(), 1, "turned off the mouth, its leg is gone")
	arena.free_all()


## Under Skyfall it goes round its spot on the floor, none of it in the air.
func test_a_falling_beam_circles_on_the_floor() -> void:
	_cast([&"skyfall", &"orbit"], &"beam")
	_tick(ceili(SpellLimits.SKYFALL_SECONDS / DT) + 30, {0: AT})
	check_equal(_beams().size(), 1, "it has fallen")
	if _beams().is_empty():
		return
	_check_starts_at(_beams()[0], AT, "on the floor")
	check(is_equal_approx(CarrierBeam.of(_spells).beam_reach(_beams()[0]), 240.0), "as long as ever")


func test_wasted_on_what_never_leaves_the_body() -> void:
	for carrier_card: StringName in [&"dash", &"teleport", &"katana", &"hammer", &"portal"]:
		check(not Carriers.of(_carrier_card(carrier_card).carrier).works(ModifierBase.Behaviour.ORBIT), "nothing of a %s circles" % carrier_card)
	for carrier_card: StringName in [&"bolt", &"atom", &"swap", &"beam", &"rune", &"pool", &"wall"]:
		check(Carriers.of(_carrier_card(carrier_card).carrier).works(ModifierBase.Behaviour.ORBIT), "a %s circles" % carrier_card)


## The live slot of the first shot of `tag`, or -1.
func _first(tag: int) -> int:
	var slots: Array[int] = _slots(tag)
	return slots[0] if not slots.is_empty() else -1


## Part 5B: a still carrier circles as it is. A rune, a pool and a wall stay what they are (a rune's
## body, a pool's slow, a wall's stones), on the circle the way they would have stood, turning by the
## drift alone (they have no speed), 1/3 of a turn a second.
func test_a_rune_pool_and_wall_circle_as_they_are() -> void:
	var tags: Array[int] = [_cast([&"orbit"], &"rune", Vector2.RIGHT, 0), _cast([&"orbit"], &"pool", Vector2.RIGHT, 1), _cast([&"orbit"], &"wall", Vector2.RIGHT, 2)]
	var names: Array[String] = ["rune", "pool", "wall"]
	var before: Array[float] = []
	for n in 3:
		var slot: int = _first(tags[n])
		check(slot >= 0, "a %s is made" % names[n])
		if slot < 0:
			return
		check_equal(_mgr._motion[slot], ManagerScript.MOTION_ORBIT, "the %s circles" % names[n])
		check_equal(_mgr._kind_of(slot), ManagerScript.KIND_RUNE, "and keeps its still body")
		check(_mgr.get_position_of(slot).is_equal_approx(_at(n) + Vector2.RIGHT * 36.0), "starting on the circle the way it stood (%s)" % (_mgr.get_position_of(slot) - _at(n)))
		before.append(_angle_of(slot, _at(n)))
	# The rune arms first (held still), then all go round by their drift.
	_tick(roundi((SpellLimits.RUNE_ARM + 1.0) / DT), _all())
	# A pool is held while its liquid is in the air (`SpellLimits.POOL_LAND`), then goes round.
	var held: Array[float] = [SpellLimits.RUNE_ARM, SpellLimits.POOL_LAND, 0.0]
	for n in range(1, 3):
		var turned: float = wrapf(_angle_of(_first(tags[n]), _at(n)) - before[n], -PI, PI)
		check(absf(wrapf(turned - (SpellLimits.RUNE_ARM + 1.0 - held[n]) * TAU / 3.0, -PI, PI)) < 0.05, "the %s turned a third of a turn a second once it stood (%.2f rad)" % [names[n], turned])
	var rune_turned: float = wrapf(_angle_of(_first(tags[0]), _at(0)) - before[0], -PI, PI)
	check(absf(rune_turned - TAU / 3.0) < 0.05, "the rune turned once armed (%.2f rad)" % rune_turned)


func test_a_circling_wall_blocks_where_it_is_and_its_row_turns_with_it() -> void:
	var tag: int = _cast([&"orbit"], &"wall")
	var slot: int = _first(tag)
	if slot < 0:
		check(false, "a wall is made")
		return
	var start: Vector2 = _mgr.get_position_of(slot)
	var row: Vector2 = _mgr.get_solid_half_of(slot).normalized()
	check(_mgr.circle_blocked(start, 2.0), "it is a wall where it stands")
	_tick(roundi(0.75 / DT), _all())
	var now: Vector2 = _mgr.get_position_of(slot)
	check(now.distance_to(start) > 30.0, "it went round (%s to %s)" % [start, now])
	check(_mgr.circle_blocked(now, 2.0) and not _mgr.circle_blocked(start, 2.0), "its stones moved with it: a wall where it is now, none where it was")
	var turned: float = absf(DMath.angle_to(row, _mgr.get_solid_half_of(slot).normalized()))
	check(absf(turned - PI / 2.0) < 0.1, "its row turned a quarter turn with its quarter of the circle (%.2f rad)" % turned)


func test_a_circling_wall_stops_at_a_room_wall() -> void:
	# A room wall across the circle, a quarter turn round from where the wall stands.
	var room := Rect2(AT.x - 6.0, AT.y + 20.0, 12.0, 40.0)
	_mgr.set_walls([room] as Array[Rect2])
	var tag: int = _cast([&"orbit"], &"wall")
	var inside: bool = false
	for step in 150:
		_tick(1, _all())
		var slot: int = _first(tag)
		if slot < 0:
			break
		inside = inside or room.has_point(_mgr.get_position_of(slot))
	var slot: int = _first(tag)
	check(slot >= 0, "it is not ended by the wall: a wall stops at one, as it does when it creeps")
	if slot >= 0:
		var at: Vector2 = _mgr.get_position_of(slot)
		check(not inside, "never inside the room wall")
		check(at.x > room.end.x - 1.0 and at.y > AT.y, "it waits against the wall's near side (%s)" % at)


func test_its_cue_is_shown_round_the_caster() -> void:
	var shown: Array = []
	_bus.cue_shown.connect(func(_caster: int, cue: StringName, at: Vector2, _direction: Vector2, size: float, _tint: Color, _look: int) -> void:
		if cue == &"orbit":
			shown.append([at, size]))
	_cast([&"orbit"])
	check_equal(shown, [[AT, 36.0]], "once, at the caster, as big as the circle")
	check(ResourceLoader.exists("res://content/cues/orbit.tres"), "its cue is a file")
