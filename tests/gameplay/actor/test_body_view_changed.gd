extends "res://tests/support/suite.gd"
## A body's view row taken only where it changed (perf plan T4-11i2, gameplay/actor/body_view.gd
## `take_changed`): the hand-over reads a body's hot part every time, its staff part when the staff
## on show is another, and its cold part when the body marked it (`Actor.view_due`) or one of its
## clocks runs. Here each writer that marks is used alone, between two hand-overs, on a row whose
## last hand-over left its cold part as it was: the next hand-over must show the change, every answer
## as an attached row of the same body answers it now. A writer whose mark is dropped fails here.

const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ViewsNow := preload("res://tests/support/views_now.gd")
const CRACKED_PILLAR: PropBase = preload("res://content/props/cracked_pillar/cracked_pillar.tres")
const HEADS: Array[StaffBase] = [
	preload("res://content/wizard/staffs/curl/curl.tres"),
	preload("res://content/wizard/staffs/star/star.tres"),
]
const BOLTS: Array = [[&"bolt"], [&"bolt"]]

var _world: ActorFixture
var _wizards: WizardFixture
var _ids: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	_world = ActorFixture.new(root)
	_wizards = null


func after_each() -> void:
	_world.free_all()
	if _wizards != null:
		_wizards.free_all()


## A creature: Health, Mover, a Caster of two staffs, a footprint, driven by a scripted controller.
func _creature(at: Vector2) -> Actor:
	return _world.actor(at, [&"health", &"hurtbox", &"mover", &"caster"], ActorFixture.Scripted.new(), [[&"bolt"], [&"bolt"]])


## The hand-over as the Tick makes it at a tick's end: the bodies' rows, then the table's.
func _hand_over(table: ActorsScript) -> void:
	Actor.write_views(table, _ids, table.open_ids(_ids))
	table.hand_view()


## Every answer of `body`'s row that is not what an attached row of it answers now (as the detached
## game's test compares them, tests/support/views_now.gd), as lines.
func _stale(body: Actor, table: ActorsScript) -> PackedStringArray:
	var out := PackedStringArray()
	var live := ActorsView.new(table)
	var now := BodyView.new(body)
	now.made()
	now.follow(live)
	for name: StringName in ViewsNow.BODY_ANSWERS:
		if body.seen.call(name) != now.call(name):
			out.append("%s: %s, now %s" % [name, body.seen.call(name), now.call(name)])
	for name: StringName in ViewsNow.BODY_MEMBERS:
		if body.seen.get(name) != now.get(name):
			out.append("%s: %s, now %s" % [name, body.seen.get(name), now.get(name)])
	var feet: Vector2 = table.places[body.id]
	if body.seen.foot_box_at(feet) != now.foot_box_at(feet):
		out.append("foot_box_at: %s, now %s" % [body.seen.foot_box_at(feet), now.foot_box_at(feet)])
	return out


## A hand-over, then the row is what the body is (`what`: the change just made).
func _shows(body: Actor, table: ActorsScript, what: String) -> void:
	_hand_over(table)
	var stale: PackedStringArray = _stale(body, table)
	check(stale.is_empty(), "after %s the next hand-over shows the body as it is (%s)" % [what, ", ".join(stale)])
	check(not body.view_due, "and its mark is taken (%s)" % what)


## A hand-over with nothing changed leaves the body's mark down: what comes next is a change made
## on a row whose cold part was last left as it was.
func _settled(body: Actor, table: ActorsScript) -> void:
	_hand_over(table)
	check(not body.view_due, "no mark after a hand-over")


func test_a_row_left_as_it_was_shows_each_marked_change_at_the_next_hand_over() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var possessor: Actor = _world.actor(Vector2(40.0, 40.0), [&"health"], ActorFixture.Scripted.new())
	(possessor.home_controller as ActorFixture.Scripted).seat = 0
	var table: ActorsScript = _world.table
	table.detach_view()
	_shows(body, table, "the first hand-over")
	_settled(body, table)
	_shows(body, table, "a hand-over with no change")
	# Its size (and with it its hand, its footprint and its hurt shape): `set_size`, through `write_row`.
	body.set_size(1.5)
	_shows(body, table, "a new size")
	check_equal(body.seen.size, 1.5, "the row's size is the new one")
	# Its shape changed by hand and asked for again (`retake_shape`, as a writer of a shape must).
	_settled(body, table)
	body.hurtbox.radius += 3.0
	body.retake_view_shape()
	_shows(body, table, "a shape asked for again")
	# A spawn: `spawn`, through `write_row`; then its clock alone (no mark), then its end alone.
	_settled(body, table)
	body.spawn(1.0, &"rise")
	_shows(body, table, "a spawn")
	check(body.seen.is_spawning() and body.seen.spawn_style == &"rise", "the row spawns in, in its style")
	body.spawn_left = 0.4
	_shows(body, table, "a spawn's clock run on with no mark")
	body.spawn_left = 0.0
	_shows(body, table, "a spawn's end with no mark")
	check(not body.seen.is_spawning(), "the row stands")
	# A down: `set_down`, through `write_row`.
	_settled(body, table)
	body.set_down(true)
	_shows(body, table, "a down")
	check(body.seen.is_downed(), "the row is down")
	body.set_down(false)
	_shows(body, table, "standing again")
	# A fall: `_fall`, through `write_row`; its clock alone; then placed anew (`placed`).
	_settled(body, table)
	body._fall()
	_shows(body, table, "a fall")
	check(body.seen.is_falling(), "the row falls")
	body.fall_left *= 0.5
	_shows(body, table, "a fall's clock run on with no mark")
	body.placed()
	_shows(body, table, "placed anew")
	check(not body.seen.is_falling(), "the row stands")
	# Its footprint solid or not: `Footprint.set_solid`.
	_settled(body, table)
	body.footprint.set_solid(not body.footprint.solid)
	_shows(body, table, "a footprint made solid or not")
	# A possession: `Possession.begin`; its clock alone; its end.
	_settled(body, table)
	var held: Possession = Possession.begin(possessor, body, 4.0)
	check(held != null, "the possession began")
	_shows(body, table, "a possession")
	check(body.seen.is_possessed(), "the row is possessed")
	held.left = 1.0
	_shows(body, table, "a possession's clock run on with no mark")
	held.end()
	_shows(body, table, "a possession's end (its clock's end: the row's own copy says it ran)")
	check(not body.seen.is_possessed(), "the row is free again")
	# Its own driver leaves it and comes home (`Actor.drive`).
	_settled(body, table)
	body.drive(null)
	_shows(body, table, "a body nobody drives")
	check(body.seen.is_empty(), "the row is empty")
	body.drive(body.home_controller)
	_shows(body, table, "its driver home")
	check(not body.seen.is_empty(), "the row is driven")
	# The staff part: the hand on show, then the staff in it, then an empty hand, then its own reach.
	_settled(body, table)
	body.caster.current = 1
	_shows(body, table, "another staff on show")
	var long := StaffBase.new()
	long.tip = 30.0
	long.max_mana = 77.0
	body.caster.staff = long
	_shows(body, table, "another staff")
	body.caster.empty_hands = 1 << 1
	_shows(body, table, "an empty hand")
	body.caster.empty_hands = 0
	body.caster.staff = null
	_shows(body, table, "the plain staff again")
	body.staff_reach = 21.0
	_shows(body, table, "the actor's own reach")
	check_equal(body.seen.reach(), 21.0, "the row reaches as far as the actor does")
	# Its death: `die`, through `write_row`.
	_settled(body, table)
	body.die(-1)
	_shows(body, table, "a death")
	check(body.seen.is_dying(), "the row is dying")


func test_a_bosss_phase_marks_its_row() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var phases := Phases.new()
	phases.name = "Phases"
	body.add_child(phases)
	phases.setup(body)
	body.phases = phases
	body.seen.made()
	var phase := EnemyPhase.new()
	phase.transition = 0.0
	phases.list = [phase] as Array[EnemyPhase]
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	check_equal(body.seen.phase, -1, "no phase yet")
	phases.begin(0)
	_shows(body, table, "a phase begun")
	check_equal(body.seen.phase, 0, "the row is in the phase")


func test_a_props_state_marks_its_row() -> void:
	var pillar: Actor = _world.add(PropBody.make(CRACKED_PILLAR), Vector2(200.0, 200.0))
	var table: ActorsScript = _world.table
	var rubble: PropState = pillar.state_triggers.states.list[pillar.state_triggers.states.state_at(&"rubble")]
	# Its footprint first as the next state wants it, so the state's own mark is all that tells.
	pillar.footprint.set_solid(rubble.blocks)
	table.detach_view()
	_settled(pillar, table)
	check(pillar.state_triggers.enter(&"rubble"), "the pillar falls to rubble")
	_shows(pillar, table, "a prop's new state")
	check_equal(pillar.seen.state_id(), &"rubble", "the row is in the new state")


func test_a_revive_marks_its_row() -> void:
	_wizards = WizardFixture.new(root, true)
	var staffs: Array[StaffBase] = []
	staffs.assign(HEADS)
	var body: Actor = _wizards.wizard(0, Vector2(100.0, 100.0), BOLTS, null, true, staffs)
	_wizards.run(1, false)
	var table: ActorsScript = _wizards.table
	table.detach_view()
	_settled(body, table)
	_wizards.bus.revive_progress.emit(0, 0.5)
	_shows(body, table, "a revive's progress")
	check_equal(body.seen.revive_progress(), 0.5, "the row holds it")


## A snapshot restored hands every row over whole: nothing is left as it was.
## A hover for a while (the owner, 2026-12-22): on a clock no writer marks, shown at every hand-over.
func test_a_hover_shows_with_no_mark() -> void:
	_wizards = WizardFixture.new(root, true)
	var body: Actor = _wizards.wizard(0, Vector2(100.0, 100.0))
	var table: ActorsScript = _wizards.table
	_wizards.run(1, false)
	table.detach_view()
	_settled(body, table)
	check(not body.seen.hovers() and body.seen.hover_left() == INF, "it stands")
	body.mover.hover_for(2.0)
	_shows(body, table, "a hover begun")
	check(body.seen.hovers() and body.seen.hover_left() == 2.0, "the row hovers")
	body.step(0.5)
	_shows(body, table, "its clock run on")
	check_equal([body.seen.hover_left(), body.seen.hover_age()], [1.5, 0.5], "the row's too")


func test_a_restore_takes_the_whole_row() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var table: ActorsScript = _world.table
	table.detach_view()
	_settled(body, table)
	# Written by hand with no mark: only a whole take shows it.
	body.size = 1.25
	body.rebuild_derived()
	check(_stale(body, table).is_empty(), "a restore's row is the body as it is (%s)" % ", ".join(_stale(body, table)))
	check_equal(body.seen.size, 1.25, "with what no writer marked")
