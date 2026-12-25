extends "res://tests/support/card_rig.gd"
## A beam that turns by itself (Orbit) hits every body it sweeps over (the owner, 2026-12-22: "Hit all
## it sweeps": every enemy it passes over, at most once every 0.15 seconds each; `CarrierBeam`, "A beam
## that turns"): how often, at every distance and speed, what cover does, and that a body it stays on is
## hit as often as by any beam.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const AT := Vector2(400.0, 400.0)
## How big the bodies in the way are, and how wide the beam is either side.
const IMP: float = 6.0
const WIDE: float = 2.0
## Targets in a ring.
const AROUND: int = 24

## The steps run, and each body hit -> the step of each hit.
var _step: int = 0
var _times: Dictionary = {}


## Runs `steps` steps with the caster at AT, noting when each body is hit.
func _run(steps: int) -> void:
	for n in steps:
		_note()
		_tick(1, {0: AT})
		_step += 1
	_note()


func _note() -> void:
	for hit: Array in _hits:
		if hit[1] != null:
			(_times.get_or_add(hit[1], [] as Array[int]) as Array).append(_step)
	_hits.clear()


func _begin() -> void:
	_spells.clear()
	_hits.clear()
	_times.clear()
	_step = 0
	_mgr.set_anchor(0, AT)


func _hits_on(body: Node2D) -> Array:
	return _times.get(body, [])


func _out(degrees: float, far: float) -> Vector2:
	return AT + DMath.from_angle(deg_to_rad(degrees)) * far


## The fewest steps between two hits of one body.
func _closest() -> int:
	var least: int = 1 << 30
	for steps: Array in _times.values():
		for n in range(1, steps.size()):
			least = mini(least, int(steps[n]) - int(steps[n - 1]))
	return least


## Every body of a ring at every distance is hit once each time the beam comes past, whatever its speed.
func test_a_turn_hits_every_body_once_at_every_distance() -> void:
	for cards: Array in [[&"orbit"], [&"orbit", &"faster"], [&"orbit", &"faster", &"faster", &"faster"], [&"slow", &"orbit"]]:
		var spell: CompiledSpell = _compile_with(&"beam", cards)
		var speed: float = 120.0 * spell.speed_scale
		var turned: float = speed * spell.lifetime
		for far: float in [70.0, 100.0, 160.0, 235.0]:
			var ring: Array[Node2D] = []
			for n in AROUND:
				ring.append(_target(_out(360.0 * (n + 0.5) / AROUND, far), IMP))
			_begin()
			_cast_with(&"beam", cards, 0, AT)
			_run(ceili(spell.lifetime / DT) + 2)
			check_equal(CarrierBeam.of(_spells).beam_count(), 0, "%s: it is over" % [cards])
			# How long it is on a body it passes.
			var on: float = 2.0 * rad_to_deg(asin((IMP + WIDE) / far)) / speed
			for n in AROUND:
				var angle: float = 360.0 * (n + 0.5) / AROUND
				var passes: int = floori((turned - angle) / 360.0) + 1
				var got: int = _hits_on(ring[n]).size()
				var most: int = passes * (floori(on / SpellLimits.BEAM_TICK) + 1)
				check(got >= passes and got <= most and (on > SpellLimits.BEAM_TICK or got == passes), "%s: the body at %.0f px, %.1f degrees: %d hits in %d passes of %.2f s" % [cards, far, angle, got, passes, on])
			check(_closest() >= 9, "%s: never twice within 0.15 s (%d steps)" % [cards, _closest()])
			for body: Node2D in ring:
				_mgr.remove_target(body)


## The other way round, all the same.
func test_a_turn_back_hits_every_body_too() -> void:
	var ring: Array[Node2D] = []
	for n in AROUND:
		ring.append(_target(_out(360.0 * (n + 0.5) / AROUND, 200.0), IMP))
	var staff: StaffBase = StaffKit.plain_staff(4)
	staff.orbit_turns_back = true
	_spells.install_staff(0, 0, _spells.compile_staff([&"orbit", &"beam"] as Array[StringName], staff))
	_mgr.set_anchor(0, AT)
	for cast in 2:
		_times.clear()
		check(_spells.cast_staff(0, 0, AT, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "cast %d leaves" % cast)
		_run(60)
		check(_hits_on(ring[0 if cast == 0 else AROUND - 1]).size() == 1, "cast %d: it turned its way" % cast)
		_run(122)
		for n in AROUND:
			check_equal(_hits_on(ring[n]).size(), 1, "cast %d: body %d" % [cast, n])


## Its first step and its last are part of the turn: it hits what it starts on at once, and turns for
## the whole of its life.
func test_the_first_and_the_last_step_hit() -> void:
	var first: Node2D = _target(_out(0.0, 200.0), IMP)
	# Three Faster turn it by 6.75 degrees a step: a life that ends part way through one.
	var cards: Array = [&"orbit", &"faster", &"faster", &"faster"]
	var spell: CompiledSpell = _compile_with(&"beam", cards)
	var turned: float = 120.0 * spell.speed_scale * spell.lifetime
	var half: float = rad_to_deg(asin((3.0 + WIDE) / 235.0))
	var last: Node2D = _target(_out(turned + half * 0.8, 235.0), 3.0)
	_begin()
	_cast_with(&"beam", cards, 0, AT)
	_note()
	check_equal(_hits_on(first), [0], "at once")
	_run(ceili(spell.lifetime / DT) + 2)
	var ends: Array = _hits_on(last)
	check(not ends.is_empty() and int(ends[-1]) >= floori(spell.lifetime / DT) - 1, "what only its last step reaches (%s of %d)" % [ends, floori(spell.lifetime / DT)])


## It hits from where it starts, and what is behind it only once it comes round.
func test_a_body_beside_its_start_is_hit_as_it_comes_round() -> void:
	var ahead: Node2D = _target(_out(0.0, 12.0), IMP)
	var behind: Node2D = _target(_out(180.0, 12.0), IMP)
	_begin()
	_cast_with(&"beam", [&"orbit"], 0, AT)
	_run(20)
	check_equal(_hits_on(ahead).size(), 1 + floori(rad_to_deg(asin((IMP + WIDE) / 12.0)) / 18.0), "ahead: at once and while it is on it")
	check(_hits_on(behind).is_empty(), "behind: not yet")
	_run(70)
	check(not _hits_on(behind).is_empty(), "half a turn on: hit")


## However wide it has grown, every body it touches is found: beside where it starts, and far out.
func test_a_wide_one_finds_what_it_touches() -> void:
	for wide: float in [20.0, 70.0, 90.0, 200.0, 450.0]:
		_begin()
		_cast_with(&"beam", [&"orbit"], 0, AT)
		var beams: CarrierBeam = CarrierBeam.of(_spells)
		var spell: CompiledSpell = beams._bm_spell[0]
		var made: float = spell.radius
		spell.radius = wide * 2.0
		check_equal(beams._beam_width(0), wide, "that wide either side")
		var way: float = rad_to_deg(DMath.angle(beams._bm_dir[0]))
		for spot: Vector2 in [Vector2(0.0, wide * 0.9), Vector2(0.0, -wide * 0.9), Vector2(235.0, wide * 0.9), Vector2(120.0, 0.0)]:
			beams._bm_recent[0].forget()
			var body: Node2D = _target(AT + spot.rotated(deg_to_rad(way)), IMP)
			check(beams._meets_body(0, deg_to_rad(2.0)), "%.0f px wide: a body at %s" % [wide, spot])
			_mgr.remove_target(body)
		spell.radius = made


## A hit of its last step may end it and start another beam in its row: that one goes on.
func test_a_beam_its_last_hit_starts_goes_on() -> void:
	_begin()
	_cast_with(&"beam", [&"orbit", &"faster", &"faster", &"faster"], 0, AT)
	_run(20)
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	var first: int = beams._bm_born[0]
	_bus.projectile_hit.connect(func(_caster: int, _hit: Node, _at: Vector2, _tag: int, _slot: int) -> void:
		if beams._bm_life[0] <= 0.0 and beams._bm_born[0] == first:
			beams.end_actor(0)
			_cast_with(&"beam", [&"hold"], 0, AT, Vector2.UP))
	# It ends half a step on, with a body on the way.
	beams._bm_life[0] = DT * 0.5
	_target(AT + beams._bm_dir[0].rotated(deg_to_rad(3.0)) * 200.0, 3.0)
	_run(1)
	check(beams._bm_born[0] != first, "its last step's hit started another in its row")
	check(beams.beam_on(0), "which goes on")


## A body that stays on a slow one is hit as often as by a beam that stands.
func test_a_body_it_stays_on_takes_what_it_takes_from_any_beam() -> void:
	var body: Node2D = _target(_out(0.0, 80.0), 40.0)
	var counts: Array[int] = []
	for cards: Array in [[&"hold"], [&"hold", &"slow", &"slow", &"orbit"]]:
		_begin()
		_cast_with(&"beam", cards, 0, AT)
		_run(120)
		counts.append(_hits_on(body).size())
	check(counts[0] > 10, "a standing beam hits it over and over (%d)" % counts[0])
	check_equal(counts[1], counts[0], "and one that turns past it as often")


## Nothing in cover is hit, whatever the cover: a wall, or a body that spends the beam.
func test_what_is_in_cover_is_not_hit() -> void:
	var walls: Array[Rect2] = [Rect2(AT.x - 40.0, AT.y + 90.0, 80.0, 16.0)]
	_mgr.set_walls(walls)
	var walled: Node2D = _target(_out(90.0, 180.0), IMP)
	var shield: Node2D = _target(_out(180.0, 80.0), 14.0)
	var hidden: Node2D = _target(_out(180.0, 160.0), IMP)
	var open: Node2D = _target(_out(270.0, 160.0), IMP)
	_begin()
	_cast_with(&"beam", [&"orbit"], 0, AT)
	_run(182)
	check_equal(_hits_on(walled).size(), 0, "behind a wall: never")
	check(_hits_on(shield).size() > 0, "the body in front is hit")
	check_equal(_hits_on(hidden).size(), 0, "the one behind it: never, though the first is spared between its hits")
	check_equal(_hits_on(open).size(), 1, "in the open: once")
	_begin()
	_cast_with(&"beam", [&"orbit", &"pierce"], 0, AT)
	_run(182)
	check_equal(_hits_on(hidden).size(), 1, "with pierce, once")
	check_equal(_hits_on(walled).size(), 0, "never through the wall")


## Walls hear of it on its ticks alone, as of any beam.
func test_a_wall_meets_it_on_its_ticks() -> void:
	var walls: Array[Rect2] = [Rect2(AT.x + 100.0, AT.y - 300.0, 16.0, 600.0)]
	_mgr.set_walls(walls)
	# A body on the way, so that it casts rays between its ticks.
	_target(_out(10.0, 60.0), IMP)
	_target(_out(-60.0, 60.0), IMP)
	var met: Array[int] = [0]
	_mgr.wall_met.connect(func(_caster: int, _at: Vector2, _heading: Vector2, _tag: int, _slot: int) -> void: met[0] += 1)
	_begin()
	_cast_with(&"beam", [&"orbit"], 0, AT)
	_run(27)
	check(met[0] >= 2 and met[0] <= 4, "once a tick at most in 27 steps (%d)" % met[0])


## Bounces and waves: it still hits what it passes, never twice within 0.15 s.
func test_a_bouncing_or_waving_one_keeps_the_rule() -> void:
	for cards: Array in [[&"orbit", &"bounce"], [&"orbit", &"spiral"], [&"orbit", &"ghost"]]:
		var ring: Array[Node2D] = []
		for n in AROUND:
			ring.append(_target(_out(360.0 * (n + 0.5) / AROUND, 200.0), IMP))
		# A room round them, past the ring, for it to turn at.
		_mgr.set_walls([Rect2(AT + Vector2(-300.0, -260.0), Vector2(600.0, 20.0)), Rect2(AT + Vector2(-300.0, 240.0), Vector2(600.0, 20.0))] as Array[Rect2])
		_begin()
		_cast_with(&"beam", cards, 0, AT)
		_run(182)
		for n in AROUND:
			check(_hits_on(ring[n]).size() >= 1, "%s: body %d is hit" % [cards, n])
		check(_closest() >= 9, "%s: never twice within 0.15 s (%d steps)" % [cards, _closest()])
		for body: Node2D in ring:
			_mgr.remove_target(body)


## A leg of it out of a portal turns with it, and hits what it sweeps too: a body only its last way
## touches, between two ticks.
func test_a_leg_out_of_a_portal_hits_what_it_sweeps() -> void:
	const FAR: float = 100.0
	var ways: Array[float] = []
	var from: Vector2 = Vector2.INF
	for look in 2:
		var arena := ArenaScript.new(root)
		arena.place_caster(1, Vector2(70.0, 0.0))
		arena.install_cards(1, 0, ["portal"])
		arena.install_cards(0, 0, ["orbit", "beam"])
		arena.cast(1, 0)
		var body: Node2D = null
		var hits: Array[int] = [0]
		if look == 1:
			check(ways.size() > 2, "the leg turns (%d steps)" % ways.size())
			var round_by: float = angle_difference(ways[-2], ways[-1])
			body = arena.add_imp(from + DMath.from_angle(ways[-1]) * FAR)
			var wide: float = asin((arena.projectiles.target_round(body) + WIDE) / FAR)
			Actor.set_place_of(body, from + DMath.from_angle(ways[-1] + signf(round_by) * (wide - absf(round_by) * 0.5)) * FAR)
			arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _slot: int) -> void:
				if target == body:
					hits[0] += 1)
		arena.cast(0, 0)
		var beams: CarrierBeam = CarrierBeam.of(arena.spells)
		for step in 9:
			arena.run(DT)
			if look == 0:
				for at in beams.beam_slots():
					if beams.beam_on(at) and beams._bm_parent[at] >= 0:
						from = beams.beam_origin(at)
						ways.append(DMath.angle(beams.beam_point(at, 1) - from))
		if look == 1:
			check_equal(hits[0], 1, "the body its last way touches is hit")
		arena.free_all()


## Whom it spares for now is state: a snapshot brings it back.
func test_a_snapshot_keeps_whom_it_spares() -> void:
	for n in AROUND:
		_target(_out(360.0 * (n + 0.5) / AROUND, 60.0), 12.0)
	_begin()
	_cast_with(&"beam", [&"orbit", &"slow"], 0, AT)
	_run(20)
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	var spared: PackedInt64Array = beams._bm_recent[0]._keys.duplicate()
	var until: PackedFloat64Array = beams._bm_recent[0]._until.duplicate()
	check(not spared.is_empty(), "it spares what it just hit")
	var areas: Dictionary = {"projectiles": _mgr, "spells": _spells}
	var snapshot := Snapshot.take(areas)
	_run(30)
	check(beams._bm_recent[0]._until != until, "others later")
	check(snapshot.restore(areas).is_empty(), "restored without problems")
	beams = CarrierBeam.of(_spells)
	check_equal(beams._bm_recent[0]._keys, spared, "the same bodies")
	check_equal(beams._bm_recent[0]._until, until, "for as long")
	_spells.clear()
	check(beams._bm_recent[0].idle(), "and nobody once it is gone")
