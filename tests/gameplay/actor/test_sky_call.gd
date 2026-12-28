extends "res://tests/support/suite.gd"
## A body that calls the storm down (`SkyCall`; docs/milestones/boss-lightning-rod.md, "The one idea"), on a plain
## body with a Thunderbolt that winds up: it is charged by its own strike unhurt, a fallen rod takes the strike in
## its place, its ring moves there and stays from the lock on, and a cast that lets it all go takes every charge.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ROD: PropBase = preload("res://content/props/copper_rod/copper_rod.tres")
const CALL: StringName = &"test_call"
const SPEND: StringName = &"test_spend"
const WIND_UP: float = 2.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(Vector2(3000.0, 0.0))


func after_each() -> void:
	fx.free_all()


## A body at the origin: its first staff calls, its second lets it all go.
func _body() -> Actor:
	var data: EnemyBase = Fixture.staffed([["thunderbolt"], ["bolt"]])
	data.move_speed = 0.0
	data.max_health = 1000.0
	var cues: Array[StringName] = [CALL, SPEND]
	for at in 2:
		data.staffs[at].staff.wind_cue = cues[at]
		data.staffs[at].staff.wind_up = WIND_UP
	var call := SkyCall.new()
	call.name = "SkyCall"
	call.call_cue = CALL
	call.spend_cue = SPEND
	call.takes = ROD.id
	call.lying = [&"fallen", &"rocking"] as Array[StringName]
	call.struck = &"burnt"
	call.daze_takes = 1.5
	var body: Actor = data.scene.instantiate() as Actor
	body.add_child(call)
	for child in body.get_children():
		if child is AIController:
			# Only the test casts.
			body.remove_child(child)
			child.free()
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	body.aim = Vector2.RIGHT
	fx.run(body, 1)
	return body


func _rod(at: Vector2, state: StringName = &"standing") -> Actor:
	var rod: Actor = PropBody.make(ROD)
	fx.wire(rod)
	rod.set_local_place(at)
	root.add_child(rod)
	rod.ticking = false
	fx.enemies.append(rod)
	if state != &"standing":
		rod.state_triggers.enter(state)
	return rod


func _run(body: Actor, seconds: float) -> void:
	fx.run(body, roundi(seconds / Fixture.STEP))


## Calls once, to its end.
func _call(body: Actor) -> void:
	check(body.caster.cast(0), "it calls")
	_run(body, WIND_UP + 1.0)


func test_its_own_strike_charges_it_unhurt() -> void:
	var body: Actor = _body()
	var rod: Actor = _rod(Vector2(50.0, 0.0))
	for want in [1, 2, 3, 3] as Array[int]:
		_call(body)
		check_equal(body.sky_call.charges, want, "a charge more, three at most")
	check_equal(body.health.health, 1000.0, "never a wound")
	check_equal(rod.state_triggers.state_id(), &"standing", "a standing rod takes none")
	check(not fx.combat.own_dazed(body, body.id), "nor is it dazed")


func test_a_fallen_rod_takes_the_strike() -> void:
	var body: Actor = _body()
	body.sky_call.charges = 2
	var far: Actor = _rod(Vector2(90.0, 0.0), &"fallen")
	var near: Actor = _rod(Vector2(0.0, 70.0), &"rocking")
	check(body.caster.cast(0), "it calls")
	_run(body, 0.5)
	check_equal(body.sky_call.strikes_at(), near.place(), "the nearest one")
	var ring: Vector3 = fx.spells.carrier_landing(fx.spells._job_casts.winding_tag(body.id * SpellLimits.STAFFS), body.id)
	check(ring.z > 0.0 and Vector2(ring.x, ring.y) == near.place(), "its ring is there: %s" % ring)
	_run(body, WIND_UP - 0.25)
	check_equal(near.state_triggers.state_id(), &"burnt", "it burns")
	check_equal(far.state_triggers.state_id(), &"fallen", "the other stays")
	check_equal(body.sky_call.charges, 0, "every charge is gone")
	check(fx.combat.own_dazed(body, body.id), "and it is dazed")
	check_equal(body.health.health, 1000.0, "unhurt")


func test_the_strike_lands_where_it_says() -> void:
	var body: Actor = _body()
	var rod: Actor = _rod(Vector2(80.0, 0.0), &"fallen")
	fx.players[0].set_local_place(rod.place() + Vector2(6.0, 0.0))
	var full: float = fx.players[0].health.health
	_call(body)
	check(fx.players[0].health.health < full, "who stands by the rod is struck")


func test_too_late_from_the_lock_on() -> void:
	var body: Actor = _body()
	var rod: Actor = _rod(Vector2(50.0, 0.0))
	check(body.caster.cast(0), "it calls")
	while body.caster.wind_left(0) > body.sky_call.locks:
		_run(body, Fixture.STEP)
	_run(body, Fixture.STEP)
	check(body.sky_call.locked, "its place is settled")
	rod.state_triggers.enter(&"fallen")
	_run(body, 1.0)
	check_equal(rod.state_triggers.state_id(), &"fallen", "it is left alone")
	check_equal(body.sky_call.charges, 1, "the strike took the body")


func test_out_of_reach_a_rod_takes_none() -> void:
	var body: Actor = _body()
	_rod(Vector2(body.sky_call.reach + 10.0, 0.0), &"fallen")
	_call(body)
	check_equal(body.sky_call.charges, 1, "too far off")


func test_letting_go_takes_every_charge() -> void:
	var body: Actor = _body()
	body.sky_call.take_phase(2)
	check_equal(body.sky_call.charges, 2, "a phase starts with its own")
	body.sky_call.take_phase(-1)
	check_equal(body.sky_call.charges, 2, "or leaves them")
	check(body.caster.cast(1), "it lets go")
	_run(body, WIND_UP - 0.5)
	check_equal(body.sky_call.charges, 2, "not before it leaves")
	_run(body, 0.75)
	check_equal(body.sky_call.charges, 0, "then all at once")


## What it left standing is lightning too: a rod that lies near takes it, with an arc from the one to the other.
func test_what_it_planted_runs_off_into_a_fallen_rod() -> void:
	var body: Actor = _body()
	var arcs: Array[Vector2] = []
	body.events.discharge_arc.connect(func(_by: int, from: Vector2, to: Vector2) -> void: arcs.append_array([from, to]))
	var planted := Vector2(0.0, 60.0)
	var rod: Actor = _rod(Vector2(80.0, 60.0), &"fallen")
	check(not body.sky_call.runs_off(planted), "a body with no `drains` loses nothing")
	body.sky_call.drains = 60.0
	check(not body.sky_call.runs_off(planted), "one too far off takes none")
	body.sky_call.drains = 100.0
	check(body.sky_call.runs_off(planted), "one within reach does")
	body.sky_call.run_off(planted)
	check_equal(arcs, [planted, rod.place()] as Array[Vector2], "with an arc")
	rod.state_triggers.enter(&"standing")
	check(not body.sky_call.runs_off(planted), "a standing one takes none")


func test_an_attack_takes_its_charges() -> void:
	var body: Actor = _body()
	body.sky_call.charges = 2
	body.sky_call.spend(1)
	check_equal(body.sky_call.charges, 1, "one less")
	body.sky_call.spend(3)
	check_equal(body.sky_call.charges, 0, "never below none")
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.charge_costs = 1
	check(not plan.problems(1, false).is_empty(), "an attack costs no more than it asks for")
	plan.charge_least = 1
	check_equal(plan.problems(1, false), PackedStringArray(), "that much it may")
