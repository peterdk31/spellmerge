extends "res://tests/support/suite.gd"
## The spell runtime's view (core/spells/spells_view.gd; perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md): attached it answers as the runtime does, at once; detached it
## answers as the runtime did at the last hand-over, whatever was cast, stepped or built since. The
## readers (Feel, the HUD, a look) are tested on a detached view in
## tests/gameplay/feel/test_feel_spells_view.gd.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0
## The actors and the mana asked about.
const ASKED: int = 6

var _arena: ArenaScript = null


func before_each() -> void:
	_arena = ArenaScript.new(root)


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


## Seat `player`'s wizard aims right from where it stands.
func _aim(player: int) -> void:
	_arena.spells.set_aim(player, _arena._casters[player] + Vector2(8.0, 0.0), Vector2.RIGHT, _arena._casters[player])


## A held beam and a growing one, a portal, a pulse, a Penta slam's stand-ins, a swing sweeping, a
## charged bolt winding up and a staff in its cycle.
func _play() -> void:
	_arena.place_caster(1, Vector2(0.0, 60.0))
	_arena.place_caster(2, Vector2(200.0, 100.0))
	_arena.place_caster(3, Vector2(300.0, -60.0))
	_arena.install_cards(0, 0, ["hold", "beam"])
	_arena.install_cards(0, 1, ["portal"])
	# (A foe's katana, the arc: a wizard's is a storm of cuts.)
	_arena.install_cards(1, 0, ["katana"], 0.0, true)
	_arena.install_cards(1, 1, ["bolt", "bolt", "bolt"])
	_arena.install_cards(2, 0, ["pulse"])
	_arena.install_cards(2, 2, ["charge", "bolt"])
	_arena.install_cards(3, 0, ["growth", "hold", "beam"])
	_arena.install_cards(3, 2, ["penta", "hammer"])
	for player in 4:
		_aim(player)
	check(_arena.cast(3, 2), "the Penta slam is pressed")
	var stand_ins := StandInView.new()
	var ready: bool = false
	for n in 120:
		if n == 10:
			for pair: Array in [[0, 0], [0, 1], [1, 0], [1, 1], [2, 0], [3, 0]]:
				check(_arena.cast(pair[0], pair[1]), "staff %d of seat %d is cast" % [pair[1], pair[0]])
		_arena.run(STEP)
		_arena.spells.read_stand_ins(stand_ins)
		if CarrierSwing.of(_arena.spells).swing_count() > 0 and stand_ins.count > 0:
			ready = true
			break
	check(ready, "a swing sweeps while the slams' stand-ins stand")
	check(_arena.cast(2, 2), "the charged bolt is pressed")
	_arena.run(STEP)


## The tag of each asked actor's staffs' first spell now.
func _tags() -> PackedInt64Array:
	var tags := PackedInt64Array()
	for actor in ASKED:
		for staff in SpellLimits.STAFFS:
			tags.append(_arena.spells.current_tag(actor, staff))
	return tags


## Everything the view answers now, as one comparable value; `tags` are the spell tags asked about
## (`_tags`, now when empty).
func _answers(view: SpellsView, tags: PackedInt64Array = PackedInt64Array()) -> Array:
	if tags.is_empty():
		tags = _tags()
	var out: Array = []
	var staffs: Array = []
	for actor in ASKED:
		for staff in SpellLimits.STAFFS:
			staffs.append([view.is_winding(actor, staff), view.cooldown_left(actor, staff), view.cast_index(actor, staff), view.firing_cast(actor, staff, 0.0), view.firing_cast(actor, staff, 100.0), view.staff_of(actor, staff)])
		staffs.append([view.aim_origin_of(actor), view.aim_of(actor)])
		for staff in SpellLimits.STAFFS:
			var tag: int = tags[actor * SpellLimits.STAFFS + staff]
			staffs.append([view.profile(tag), view.cards_of(tag), view.carrier_reach(tag), view.carrier_radius(tag), view.carrier_lane(tag), view.carrier_pass_length(tag), view.carrier_lands_on_target(tag)])
	out.append(staffs)
	var beams: BeamView = view.beams()
	var beam_rows: Array = []
	for at in beams.rows:
		if beams.on[at] != 0:
			beam_rows.append([at, beams.points.slice(at * beams.stride, at * beams.stride + beams.count[at]), beams.reach[at], beams.caster[at], beams.tag[at], beams.since_hit(at), beams.fade(at), beams.growth(at), beams.tint(at), beams.look(at), beams.carrier_card(at), beams.infusions(at), beams.elements(at)])
	out.append(beam_rows)
	var swings: SwingView = view.swings()
	var swing_rows: Array = []
	for at in swings.rows:
		if swings.on[at] != 0:
			swing_rows.append([at, swings.born[at], swings.actor[at], swings.tag[at], swings.origin[at], swings.dir[at], swings.side[at], swings.turned[at], swings.age[at], swings.wind[at], swings.arc(at), swings.reach(at), swings.sweep(at), swings.tint(at), swings.look(at), swings.carrier_card(at)])
	out.append(swing_rows)
	var pulses: PulseView = view.pulses()
	out.append([pulses.rings, pulses.id.slice(0, pulses.rings), pulses.radius.slice(0, pulses.rings), pulses.centre.slice(0, pulses.rings)])
	var portals: PortalView = view.portals()
	out.append([portals.portals, portals.gates, portals.centre.slice(0, portals.gates), portals.since.slice(0, portals.portals)])
	var ins: StandInView = view.stand_ins()
	out.append([ins.count, ins.id.slice(0, ins.count), ins.look.slice(0, ins.count * StandInView.SIZE)])
	var poses: Array = []
	var row := PackedFloat32Array()
	row.resize(StaffPoses.Look.SIZE)
	for actor in ASKED:
		var plays: bool = view.poses.read_look(actor, row)
		poses.append([plays, row.duplicate() if plays else null, view.poses.staff_form(actor), view.poses.staff_glow(actor), view.poses.staff_land(actor), view.poses.staff_grown(actor), view.poses.staff_land_point(actor)])
	out.append(poses)
	return out


## The same answers asked of the runtime, its carriers and its animations themselves.
func _runtime_answers(tags: PackedInt64Array = PackedInt64Array()) -> Array:
	var spells: SpellRuntime = _arena.spells
	if tags.is_empty():
		tags = _tags()
	var out: Array = []
	var staffs: Array = []
	for actor in ASKED:
		for staff in SpellLimits.STAFFS:
			staffs.append([spells.is_winding(actor, staff), spells.cooldown_left(actor, staff), spells.cast_index(actor, staff), spells.firing_cast(actor, staff, 0.0), spells.firing_cast(actor, staff, 100.0), spells.staff_of(actor, staff)])
		staffs.append([spells.aim_origin_of(actor), spells.aim_of(actor)])
		for staff in SpellLimits.STAFFS:
			var tag: int = tags[actor * SpellLimits.STAFFS + staff]
			staffs.append([spells.profile(tag), spells.cards_of(tag), spells.carrier_reach(tag), spells.carrier_radius(tag), spells.carrier_lane(tag), spells.carrier_pass_length(tag), spells.profile(tag) != null and spells._carrier_of(spells.profile(tag)).lands_on_target(spells.profile(tag))])
	out.append(staffs)
	var beams: CarrierBeam = CarrierBeam.of(spells)
	var beam_rows: Array = []
	for at in beams.beam_slots():
		if beams.beam_on(at):
			var points := PackedVector2Array()
			for n in beams.beam_point_count(at):
				points.append(beams.beam_point(at, n))
			beam_rows.append([at, points, beams.beam_reach(at), beams.beam_caster(at), beams.beam_tag(at), beams.beam_since_hit(at), beams.beam_fade(at), beams.beam_growth(at), beams.beam_tint(at), beams.beam_look(at), beams.beam_carrier_card(at), beams.beam_infusions(at), beams.beam_elements(at)])
	out.append(beam_rows)
	var swings: CarrierSwing = CarrierSwing.of(spells)
	var swing_rows: Array = []
	for at in swings.swing_slots():
		if swings.swing_on(at):
			swing_rows.append([at, swings.swing_born(at), swings.swing_actor(at), swings.swing_tag(at), swings.swing_origin(at), swings.swing_dir(at), swings.swing_side(at), swings.swing_turned(at), swings.swing_age(at), swings.swing_wind(at), swings.swing_arc(at), swings.swing_reach(at), swings.swing_sweep(at), swings.swing_tint(at), swings.swing_look(at), swings.swing_carrier_card(at)])
	out.append(swing_rows)
	var pulses := PulseView.new()
	CarrierPulse.of(spells).read_view(pulses)
	out.append([pulses.rings, pulses.id.slice(0, pulses.rings), pulses.radius.slice(0, pulses.rings), pulses.centre.slice(0, pulses.rings)])
	var portals := PortalView.new()
	CarrierPortal.of(spells).read_view(portals)
	out.append([portals.portals, portals.gates, portals.centre.slice(0, portals.gates), portals.since.slice(0, portals.portals)])
	var ins := StandInView.new()
	spells.read_stand_ins(ins)
	out.append([ins.count, ins.id.slice(0, ins.count), ins.look.slice(0, ins.count * StandInView.SIZE)])
	var poses: Array = []
	var row := PackedFloat32Array()
	row.resize(StaffPoses.Look.SIZE)
	for actor in ASKED:
		var plays: bool = spells.poses().read_look(actor, row)
		poses.append([plays, row.duplicate() if plays else null, spells.poses().staff_form(actor), spells.poses().staff_glow(actor), spells.poses().staff_land(actor), spells.poses().staff_grown(actor), spells.poses().staff_land_point(actor)])
	out.append(poses)
	return out


const PARTS: Array[String] = ["the staffs' numbers, the aims and the spells by tag", "the beams", "the swings", "the Pulse's rings", "the portals", "the stand-ins", "the staff animations"]


## Checks `got` against `want` part by part.
func _check_same(got: Array, want: Array, what: String) -> void:
	for at in PARTS.size():
		check(got[at] == want[at], "%s: %s are %s, not %s" % [what, PARTS[at], want[at], got[at]])


func test_attached_the_view_answers_as_the_runtime_does_at_once() -> void:
	var view: SpellsView = _arena.spells.view
	check(not view.detached, "a runtime's view starts attached")
	_play()
	_check_same(_answers(view), _runtime_answers(), "attached")
	check(not (_answers(view)[1] as Array).is_empty() and not (_answers(view)[2] as Array).is_empty(), "with a beam and a swing on")
	# A press outside a step (the hub, a test) shows with no hand-over.
	_arena.install_cards(3, 1, ["charge", "bolt"])
	check(_arena.cast(3, 1), "a charged bolt is pressed")
	check(view.is_winding(3, 1), "its wind-up shows at once")
	_check_same(_answers(view), _runtime_answers(), "attached, after a press outside a step")


func test_detached_the_view_answers_as_at_the_last_hand_over() -> void:
	var view: SpellsView = _arena.spells.view
	_play()
	var tags: PackedInt64Array = _tags()
	var before: Array = _runtime_answers(tags)
	for name in SpellsView.SIM:
		check(_arena.spells.get(name) != null, "the runtime has the array `%s` its view reads (SpellsView.SIM)" % name)
	_arena.spells.detach_view()
	check(view.detached, "detached")
	var first: Array = _runtime_answers(tags)
	_check_same(first, before, "the runtime itself, untouched by its view's copy")
	_check_same(_answers(view, tags), first, "detached, as it was handed the runtime")
	# The runtime goes on: time runs, a caster moves, a portal closes, a staff is built anew, a
	# cast is pressed.
	_arena.place_caster(0, Vector2(0.0, -40.0))
	_aim(0)
	CarrierPortal.of(_arena.spells).end_actor(0)
	_arena.install_cards(1, 1, ["bolt", "spray", "bolt"])
	_arena.install_cards(3, 1, ["charge", "bolt"])
	check(_arena.cast(3, 1), "a charged bolt is pressed")
	for n in 12:
		_arena.run(STEP)
	check(_arena.cast(1, 0), "the swing staff swings again")
	for n in 10:
		_arena.run(STEP)
	var later: Array = _runtime_answers(tags)
	for at in PARTS.size():
		check(later[at] != first[at], "the runtime moved on: %s changed" % PARTS[at])
	_check_same(_answers(view, tags), first, "with no hand-over")
	_arena.spells.hand_views()
	_check_same(_runtime_answers(tags), later, "the runtime itself, untouched by the hand-over")
	_check_same(_answers(view, tags), later, "after a hand-over")
	_arena.spells.attach_view()
	check(not view.detached, "attached again")
	_arena.run(STEP)
	_check_same(_answers(view), _runtime_answers(), "attached again, a step on")


## A slam's wind-up turns with the live aim and lands along it, which asks the walls and the hand's
## place, so a detached view's copy (no kit) answers where the runtime said at the hand-over, and
## follows a turned aim at the next one (found 2026-12-04: the copy asked its null kit, in the
## four-bot run once the bots bought and took cards, RL9b).
func test_detached_a_slams_landing_along_the_live_aim_is_the_hand_overs() -> void:
	var spells: SpellRuntime = _arena.spells
	_arena.place_caster(1, Vector2(0.0, 80.0))
	_arena.install_cards(1, 0, ["hammer"])
	_aim(1)
	check(_arena.cast(1, 0), "the slam is pressed")
	_arena.run(STEP)
	spells.detach_view()
	check(StaffPosesSeen._turns_to_land(spells.poses(), 1), "its wind-up turns with the live aim and lands")
	var right: Vector2 = spells.poses().staff_land_point(1)
	check(right.is_finite() and right.x > 0.0, "the runtime lands it ahead, to the right: %s" % right)
	check_equal(spells.view.poses.staff_land_point(1), right, "the detached view lands it where the runtime does")
	spells.set_aim(1, _arena._casters[1] + Vector2(0.0, 8.0), Vector2.DOWN, _arena._casters[1])
	var down: Vector2 = spells.poses().staff_land_point(1)
	check(down.is_finite() and down.y > 0.0, "the aim turned down: the runtime lands it below: %s" % down)
	check_equal(spells.view.poses.staff_land_point(1), right, "the view keeps the hand-over's until the next")
	spells.hand_views()
	check_equal(spells.view.poses.staff_land_point(1), down, "and follows it at the next")


## The copy asks only the actors an animation was begun for (`StaffPoses._begun`; all 1024 slots each
## tick took 0.75 ms on the web, 2026-12-29), and answers for every slot as asking each would: through
## casts, a caster closed and its id used again, a snapshot's restore and a clear.
func test_detached_the_landings_of_every_slot_are_the_runtimes_from_the_staffs_begun() -> void:
	var spells: SpellRuntime = _arena.spells
	var poses: StaffPoses = spells.poses()
	spells.detach_view()
	_check_every_landing(poses, [], "nobody cast")
	for actor: int in [1, 3]:
		_arena.place_caster(actor, Vector2(0.0, 40.0 * actor))
		_arena.install_cards(actor, 0, ["hammer"])
		_aim(actor)
	check(_arena.cast(3, 0), "one slam is pressed")
	_arena.run(STEP)
	_check_every_landing(poses, [3], "one staff winds up")
	check(_arena.cast(1, 0), "and another")
	_arena.run(STEP)
	check(poses.staff_land_point(1).is_finite() and poses.staff_land_point(3).is_finite(), "both land somewhere")
	_check_every_landing(poses, [3, 1], "two staffs wind up")
	poses._begun.clear()
	poses.rebuild_derived()
	_check_every_landing(poses, [1, 3], "after a restore")
	poses.reset_actor(1)
	_check_every_landing(poses, [3], "one closed")
	poses.reset_actor(1)
	_check_every_landing(poses, [3], "closed twice")
	poses.clear()
	_check_every_landing(poses, [], "all cleared")


## A staff whose caster's time stands still is held: its animation began as much later as time stood, for
## every one begun (`StaffPoses.stand` walks those alone).
func test_a_standing_casters_staff_animation_is_put_off() -> void:
	var spells: SpellRuntime = _arena.spells
	for actor: int in [1, 3]:
		_arena.place_caster(actor, Vector2(0.0, 40.0 * actor))
		_arena.install_cards(actor, 0, ["hammer"])
		_aim(actor)
		check(_arena.cast(actor, 0), "a slam is pressed")
	_arena.run(STEP)
	var began: Array[float] = [spells.poses().started_at(1), spells.poses().started_at(3)]
	var rows := StandingRows.new()
	rows.actors = spells._actor_table()
	rows.stopped = StoppedTime.new()
	rows.stopped.stop_all_but(9, 1.0)
	rows.stopped.step(0.0)
	rows.delta = 0.25
	check(rows.holds(1) and rows.holds(3), "both stand")
	spells.poses().stand(rows)
	check_equal([spells.poses().started_at(1), spells.poses().started_at(3)], [began[0] + 0.25, began[1] + 0.25], "both staffs are put off by the step")
	check(is_inf(spells.poses().started_at(2)), "who began none still has none")


## The view's answer for every slot after a hand-over is the runtime's, and `begun` are the actors it walks.
func _check_every_landing(poses: StaffPoses, begun: Array[int], when: String) -> void:
	_arena.spells.hand_views()
	check_equal(Array(poses._begun), begun, "the staffs begun: %s" % when)
	var off: int = 0
	for actor in SpellRuntime.ACTORS:
		if _arena.spells.view.poses.staff_land_point(actor) != poses.staff_land_point(actor):
			off += 1
	check_equal(off, 0, "slots the copy answers otherwise: %s" % when)


## What a telegraph's lane asks of its caster's body (perf plan T4-10g): a leap's landing through
## its wind-up and its flight, and a dash's pass while it winds up, are the runtime's
## answers as each hand-over found them, and stay so whatever the runtime does until the next.
func test_detached_a_lanes_landing_and_pass_are_the_last_hand_overs() -> void:
	var spells: SpellRuntime = _arena.spells
	var view: SpellsView = spells.view
	_arena.place_caster(1, Vector2(0.0, 80.0))
	_arena.install_cards(0, 0, ["charge", "leap"])
	_arena.install_cards(1, 0, ["charge", "dash"])
	_aim(0)
	_aim(1)
	var leap: int = spells.current_tag(0, 0)
	var dash: int = spells.current_tag(1, 0)
	check_equal(view.carrier_landing(leap, 0), Vector3.ZERO, "attached, a leap not pressed has no landing")
	spells.detach_view()
	check(_arena.cast(0, 0) and _arena.cast(1, 0), "the leap and the dash are pressed")
	check(spells.is_winding(0, 0) and spells.carrier_landing(leap, 0).z > 0.0 and spells.carrier_pass(dash, 1) > 0.0, "they wind up: the runtime has a landing and a pass")
	check_equal(view.carrier_landing(leap, 0), Vector3.ZERO, "with no hand-over the view has no landing yet")
	check_equal(view.carrier_pass(dash, 1), 0.0, "and no pass")
	var wound: int = 0
	var flown: int = 0
	for n in 240:
		_arena.run(STEP)
		spells.hand_views()
		var landing: Vector3 = spells.carrier_landing(leap, 0)
		check_equal(view.carrier_landing(leap, 0), landing, "step %d: the leap's landing is the runtime's at the hand-over" % n)
		check_equal(view.is_winding(0, 0), spells.is_winding(0, 0), "step %d: as its wind-up is" % n)
		if spells.is_winding(1, 0):
			check_equal(view.carrier_pass(dash, 1), spells.carrier_pass(dash, 1), "step %d: the dash's pass is the runtime's" % n)
		check_equal(view.carrier_pass(leap, 0), spells.carrier_pass(leap, 0), "step %d: a leap has no pass" % n)
		check_equal(view.carrier_landing(dash, 1), spells.carrier_landing(dash, 1), "step %d: a dash has no landing" % n)
		if landing.z > 0.0 and spells.is_winding(0, 0):
			wound += 1
			if wound == 3:
				# The caster turns between two hand-overs: the view holds the landing it was handed.
				spells.set_aim(0, _arena._casters[0] + Vector2(0.0, 8.0), Vector2.DOWN, _arena._casters[0])
				check(spells.carrier_landing(leap, 0) != landing, "the runtime's landing turned with its caster")
				check_equal(view.carrier_landing(leap, 0), landing, "the view's is the last hand-over's")
		elif landing.z > 0.0:
			flown += 1
			if flown > 5:
				break
	check(wound > 3 and flown > 5, "the leap wound up (%d steps) and left, its ring on its move's goal (%d)" % [wound, flown])
	spells.attach_view()
	check_equal(view.carrier_landing(leap, 0), spells.carrier_landing(leap, 0), "attached again, the runtime's as asked")


func test_a_cleared_runtime_hands_its_detached_view_over_at_once() -> void:
	var view: SpellsView = _arena.spells.view
	_play()
	_arena.spells.detach_view()
	check(not (_answers(view)[1] as Array).is_empty() and view.is_winding(2, 2), "a beam and a wind-up are held")
	_arena.spells.clear()
	_check_same(_answers(view), _runtime_answers(), "cleared")
	check((_answers(view)[1] as Array).is_empty() and not view.is_winding(2, 2), "nothing is on any more")


func test_a_view_follows_arrays_set_anew() -> void:
	# A snapshot restored, a run begun: the runtime's arrays and its dictionary may be other ones.
	var spells: SpellRuntime = _arena.spells
	var view: SpellsView = spells.view
	_play()
	spells._cooldown = spells._cooldown.duplicate()
	spells._cursor = spells._cursor.duplicate()
	spells._wind_due = spells._wind_due.duplicate()
	spells._aim_dir = spells._aim_dir.duplicate()
	spells._profiles = spells._profiles.duplicate()
	spells.rebuild_derived()
	spells.hold_staff(4, 3, 2.5)
	spells.set_aim(4, Vector2(3.0, 4.0), Vector2.DOWN)
	_arena.install_cards(3, 3, ["bolt"])
	_check_same(_answers(view), _runtime_answers(), "attached, after the arrays were set anew")
	check_equal(view.cooldown_left(4, 3), 2.5, "a delay written into the new array shows")
	check(view.profile(spells.current_tag(3, 3)) != null, "and a spell built into the new dictionary")
	spells.detach_view()
	spells._profiles = spells._profiles.duplicate()
	(spells._profiles as Dictionary).erase(spells.current_tag(3, 3))
	spells.rebuild_derived()
	check(view.profile(spells.current_tag(3, 3)) == null, "detached, a dictionary set anew is copied whatever the count of its writes says")


func test_the_spells_by_tag_are_copied_only_when_written() -> void:
	var spells: SpellRuntime = _arena.spells
	_play()
	spells.detach_view()
	var held: Dictionary = spells.view._profiles
	var at: int = spells.view._profiles_at
	for n in 30:
		_arena.run(STEP)
		spells.hand_views()
	check_equal(spells.view._profiles_at, at, "ticks that build nothing copy no spell")
	_arena.install_cards(3, 3, ["bolt"])
	var tag: int = spells.current_tag(3, 3)
	check(spells.view.profile(tag) == null, "a build is not seen before its hand-over")
	spells.hand_views()
	check(spells.view.profile(tag) == spells.profile(tag) and spells.profile(tag) != null, "and is after it")
	check(is_same(held, spells.view._profiles), "into the same dictionary")


func test_the_animations_copy_takes_every_state_member() -> void:
	var script: Script = StaffPoses
	var derived: PackedStringArray = StateWalk.listed(script, "DERIVED")
	for name: String in StateWalk.members(script):
		if derived.has(name) or name == "kit":
			continue
		check(StaffPosesSeen.PACKED.has(StringName(name)) or StaffPosesSeen.SHARED.has(StringName(name)), "StaffPoses.%s is state: `StaffPosesSeen.copy_from` must take it (PACKED or SHARED)" % name)


func test_a_view_with_no_runtime_answers_nothing() -> void:
	var view := SpellsView.new()
	check(view.detached and not view.is_winding(0, 0) and view.cooldown_left(0, 0) == 0.0 and view.firing_cast(0, 0, 10.0) == -1, "no staff winds or waits")
	check(view.aim_of(0) == Vector2.INF and view.profile(7) == null and view.staff_of(0, 0) == null, "no aim, no spell, no staff")
	check_equal(view.beams().rows + view.swings().rows + view.pulses().rings + view.portals().portals + view.stand_ins().count, 0, "and nothing is drawn")
	check_equal(view.shown_of_seat(0), SpellRuntime.ActorsScript.NONE, "no seat has a body")
	check(SpellsView.of(null) == null and SpellsView.seen_of(null) == null, "no Spells, no view")


## The back view (perf plan T4-11l, the Tick's threaded mode): filled by `hand_back` (the tick's
## thread at its steps' end) and traded in front by `trade` (the close), the view answers at every
## tick as a hand-over would have, the same object all along, through the runtime moving on and a
## spell built between two trades (each buffer's spells by tag kept by its own count).
func test_a_back_view_traded_in_answers_as_a_hand_over() -> void:
	var spells: SpellRuntime = _arena.spells
	var view: SpellsView = spells.view
	_play()
	spells.detach_view()
	var tags: PackedInt64Array = _tags()
	for tick in 24:
		if tick == 7:
			_arena.install_cards(3, 3, ["bolt"])
			tags.append(spells.current_tag(3, 3))
		if tick == 9:
			_arena.cast(1, 0)
		_arena.run(STEP)
		if tick == 12:
			# A close's second hand-over (a laying, an id born at the close): the front copied at once.
			spells.hand_views()
			_check_same(_answers(view, tags), _runtime_answers(tags), "handed over in front at tick %d" % tick)
		if tick == 16:
			# The runtime's arrays set anew (a run's start, a restore): both views told.
			spells.view.link()
		if tick == 19:
			# A close that never came (its steps given up): a back view filled and not traded.
			spells.hand_back_views()
			_arena.run(STEP)
		spells.hand_back_views()
		spells.trade_views()
		check(spells.view == view, "the same view object (tick %d)" % tick)
		_check_same(_answers(view, tags), _runtime_answers(tags), "traded in at tick %d" % tick)
	check(spells.view.profile(tags[tags.size() - 1]) != null, "the spell built between two trades is seen")


## A back view is told when the runtime's arrays are set anew (`link`), as the front one is.
func test_a_back_view_follows_arrays_set_anew() -> void:
	var spells: SpellRuntime = _arena.spells
	_play()
	spells.detach_view()
	spells.hand_back_views()
	spells.trade_views()
	spells.view.link()
	check_equal(spells.view._back._profiles_at, -1, "the back view copies the spells by tag again at its next hand")
