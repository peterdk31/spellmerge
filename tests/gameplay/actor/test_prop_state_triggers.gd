extends "res://tests/support/suite.gd"
## A prop's states and their triggers (props W6, docs/milestones/props.md, "Triggers" and "The exploding barrel,
## written out"): the `PropStateTriggers` component on a body made by `PropBody.make`, with real Spells,
## Combat and cards. The exploding barrel (content/props/exploding_barrel: a fuse staff of
## `fire · blast · pulse` that winds up 1 s and a blast staff with none) in all its paths: lit and blown, shot
## while lit, shot apart, possessed and pressed; a chain of three; several triggers on one hit; a
## `gone` state; an invincible prop; the triggers one by one; its state in the hash and a snapshot.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const EXPLODING_BARREL: PropBase = preload("res://content/props/exploding_barrel/exploding_barrel.tres")

## The fuse (staff 1, by number 0) and the blast (staff 2, by number 1).
const FUSE: int = 0
const BLAST: int = 1
## Steps the fuse takes to burn (1 s), and a few more.
const FUSE_STEPS: int = 20

var _world: Fixture
## [actor id, state id] of every `prop_state_changed`.
var _changes: Array = []
## [caster, staff] of every `cast_left`.
var _left: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_cap(512)
	_changes.clear()
	_left.clear()
	_world.bus.prop_state_changed.connect(func(actor: int, state: StringName) -> void: _changes.append([actor, state]))
	_world.bus.cast_left.connect(func(caster: int, staff: int) -> void: _left.append([caster, staff]))


func after_each() -> void:
	_world.free_all()


## A body of `data` at `at`.
func _prop(data: PropBase, at: Vector2 = Vector2.ZERO) -> Actor:
	return _world.add(PropBody.make(data), at)


func _state(body: Actor) -> StringName:
	return body.state_triggers.state_id()


## A dummy of the enemies' team at `at` that only stands and is hurt (its health tells a blast's hit).
func _dummy(at: Vector2) -> Actor:
	var body: Actor = _world.actor(at, [&"health", &"hurtbox"], Fixture.Scripted.new())
	body.health.max_health = 1000.0
	body.health.reset(1000.0)
	return body


## Light `body` with a fire hit (a fire bolt from a shooter beside it, aimed at it), and run until
## it lands.
func _light(body: Actor) -> void:
	var aim: Vector2 = Vector2.RIGHT
	var shooter: Actor = _world.actor(body.global_position - aim * 40.0 + body.body_offset, [&"caster"], Fixture.Scripted.new(), [[&"fire", &"bolt"]])
	shooter.aim = aim
	var hits: Array[StringName] = []
	var heard := func(_by: int, _amount: float, element: StringName) -> void: hits.append(element)
	body.damaged.connect(heard)
	check(shooter.caster.cast(0), "the fire bolt leaves")
	for i in 30:
		_world.run(1)
		if not hits.is_empty():
			break
	check_equal(hits, [&"fire"] as Array[StringName], "a fire hit landed")
	body.damaged.disconnect(heard)
	# Its work done, the shooter leaves (its burn on the body stays).
	_world.actors.erase(shooter)
	shooter.free()


## The exploding barrel's casts of staff `staff` that left.
func _blasts(body: Actor, staff: int) -> int:
	var count: int = 0
	for entry: Array in _left:
		if entry[0] == body.caster_number() and entry[1] == staff:
			count += 1
	return count


func _known() -> Dictionary:
	return PropNames.known(_world.registry)


# --- The data -----------------------------------------------------------------

## `prop_state_requested` (props W8c): a prop asked by the bus enters the state, as a trigger's
## `then` would; a request for another body, a state it lacks or the one it is in changes nothing.
func test_a_prop_asked_by_the_bus_enters_the_state() -> void:
	var barrel: Actor = _prop(EXPLODING_BARREL)
	var other: Actor = _prop(EXPLODING_BARREL, Vector2(200, 0))
	_world.bus.prop_state_requested.emit(barrel.id, &"broken")
	check_equal(_state(barrel), &"broken", "asked, it entered")
	check_equal(_state(other), &"idle", "the other one not")
	check_equal(_changes, [[barrel.id, &"broken"]], "told once")
	_world.bus.prop_state_requested.emit(barrel.id, &"broken")
	_world.bus.prop_state_requested.emit(barrel.id, &"nowhere")
	check_equal(_changes.size(), 1, "the state it is in, and one it lacks, change nothing")


func test_the_exploding_barrel_is_sound() -> void:
	check_equal(EXPLODING_BARREL.problems(_known()), PackedStringArray(), "the exploding barrel's data is sound")


func test_a_body_is_made_from_its_data() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	check_equal(exploding_barrel.team(), ActorsScript.TEAM_WORLD, "the world's")
	check(exploding_barrel.is_still(), "still: no controller, no Mover")
	check_equal(exploding_barrel.health.max_health, 10.0, "its health")
	check_equal(exploding_barrel.hurtbox.size, Vector2(14.0, 20.0), "its hurt box")
	check_equal(exploding_barrel.footprint.size, Vector2(14.0, 10.0), "its ground: the box's base")
	check_equal(exploding_barrel.caster.staff_count, 2, "its two staffs")
	check_equal(_state(exploding_barrel), &"idle", "in its first state")
	check(exploding_barrel.downable, "its 0 health is its own")
	check(exploding_barrel.rest_leaf() != null, "a fresh prop rests (props W2)")


# --- The exploding barrel -----------------------------------------------------------------

func test_fire_lights_the_fuse_and_a_second_later_it_blows() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var near: Actor = _dummy(Vector2(24.0, 0.0))
	_light(exploding_barrel)
	check_equal(_state(exploding_barrel), &"fusing", "fire lights it")
	check(exploding_barrel.caster.is_winding(FUSE), "its fuse burns")
	check_equal(_changes, [[exploding_barrel.id, &"fusing"]], "the bus is told")
	_world.run(FUSE_STEPS)
	check_equal(_state(exploding_barrel), &"broken", "the fuse burnt out: it blew")
	check_equal(_blasts(exploding_barrel, FUSE), 1, "once")
	check(near.health.health < near.health.max_health, "the blast hurt what stood near")
	check(not exploding_barrel.hurtbox.registered, "rubble cannot be hit")
	check(not exploding_barrel.footprint.solid, "nor blocks")
	check(not exploding_barrel.is_dying(), "it stays, as rubble")


func test_a_lit_exploding_barrel_shot_blows_at_once_and_its_fuse_no_more() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var near: Actor = _dummy(Vector2(24.0, 0.0))
	_light(exploding_barrel)
	check_equal(_state(exploding_barrel), &"fusing", "lit")
	_world.combat.hit(ActorsScript.NONE, exploding_barrel, 100.0)
	check_equal(_state(exploding_barrel), &"broken", "shot while lit: it blows now")
	check_equal(_blasts(exploding_barrel, BLAST), 1, "with its blast")
	check(not exploding_barrel.caster.is_winding(FUSE), "its fuse is out")
	_world.run(2)
	check(near.health.health < near.health.max_health, "the blast hurt what stood near")
	_world.run(FUSE_STEPS)
	check_equal(_blasts(exploding_barrel, FUSE), 0, "the fuse never goes off")
	check_equal(_blasts(exploding_barrel, BLAST), 1, "nothing blows twice")


func test_an_exploding_barrel_shot_apart_blows_at_once() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var near: Actor = _dummy(Vector2(24.0, 0.0))
	_world.combat.hit(ActorsScript.NONE, exploding_barrel, 100.0)
	check_equal(_state(exploding_barrel), &"broken", "shot apart")
	check_equal(_blasts(exploding_barrel, BLAST), 1, "it blew")
	_world.run(2)
	check(near.health.health < near.health.max_health, "and hurt what stood near")
	check_equal(_changes, [[exploding_barrel.id, &"broken"]], "one change of state")


func test_a_possessed_exploding_barrel_pressing_two_blows_and_one_lights_its_fuse() -> void:
	var driver := Fixture.Scripted.new()
	var wizard: Actor = _world.actor(Vector2(-80.0, 0.0), [&"health", &"hurtbox"], driver)
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	check(Possession.begin(wizard, exploding_barrel, 30.0) != null, "possessed")
	driver.presses.append(BLAST)
	_world.run(1)
	check_equal(_state(exploding_barrel), &"broken", "pressing 2 blows it")
	var other: Actor = _prop(EXPLODING_BARREL, Vector2(0.0, 80.0))
	check(Possession.begin(wizard, other, 30.0) != null, "the next one possessed")
	driver.presses.append(FUSE)
	_world.run(1)
	check_equal(_state(other), &"idle", "pressing 1 lights its fuse the long way (its idle state hears the fuse leave)")
	check(other.caster.is_winding(FUSE), "the fuse burns")
	_world.run(FUSE_STEPS)
	check_equal(_state(other), &"broken", "and it blows")


func test_a_blown_exploding_barrel_ends_its_possession() -> void:
	var driver := Fixture.Scripted.new()
	var wizard: Actor = _world.actor(Vector2(-80.0, 0.0), [&"health", &"hurtbox"], driver)
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	check(Possession.begin(wizard, exploding_barrel, 30.0) != null, "possessed")
	_world.combat.hit(ActorsScript.NONE, exploding_barrel, 100.0)
	check(exploding_barrel.possessed_by == null, "its death ends the possession")
	check(wizard.controller == driver, "the driver is home")
	check_equal(_world.table.team_of(exploding_barrel.id), ActorsScript.TEAM_WORLD, "the rubble is the world's")


## Regression (review of W6): a change of driver ended every wind-up, so possessing a lit exploding barrel
## put its fuse out for good and it never blew.
func test_a_lit_exploding_barrel_possessed_still_blows() -> void:
	var driver := Fixture.Scripted.new()
	var wizard: Actor = _world.actor(Vector2(-80.0, 0.0), [&"health", &"hurtbox"], driver)
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	_light(exploding_barrel)
	check(exploding_barrel.caster.is_winding(FUSE), "lit")
	check(Possession.begin(wizard, exploding_barrel, 0.25) != null, "possessed")
	check(exploding_barrel.caster.is_winding(FUSE), "the fuse is the exploding barrel's own: a new driver does not put it out")
	_world.run(FUSE_STEPS)
	check(exploding_barrel.possessed_by == null, "the possession ran out")
	check_equal(_state(exploding_barrel), &"broken", "and the fuse blew")


func test_a_possessors_own_wind_up_ends_with_its_possession() -> void:
	var driver := Fixture.Scripted.new()
	var wizard: Actor = _world.actor(Vector2(-80.0, 0.0), [&"health", &"hurtbox"], driver)
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var possession: Possession = Possession.begin(wizard, exploding_barrel, 30.0)
	driver.presses.append(FUSE)
	_world.run(1)
	check(exploding_barrel.caster.is_winding(FUSE), "the driver lit the fuse")
	possession.end()
	check(not exploding_barrel.caster.is_winding(FUSE), "its cast was the driver's: it ends with the driver (cast timing)")


## Regression (review of W6): a `cast` row that casts the staff it hears cast it again before the
## first cast was counted, sixteen deep.
func test_a_cast_row_does_not_cast_the_staff_that_is_leaving() -> void:
	var again: PropTrigger = PropTrigger.make(PropTrigger.When.CAST, 2)
	again.staff = 2
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.DEATH, 2), again]
	var body: Actor = _prop(_made([PropState.make(&"idle", rows)]))
	_world.combat.hit(ActorsScript.NONE, body, 100.0)
	check_equal(_blasts(body, BLAST), 1, "one blast, not one a moment deep")


## Regression (review of W6): Combat told the body its reaction before the reaction's effect, so a
## prop that stops being hittable on it left the effect undone.
func test_a_prop_that_breaks_on_a_reaction_still_takes_it() -> void:
	var row: ReactionRow = null
	for candidate: ReactionRow in CombatScript.REACTIONS.rows:
		if candidate.effect == ReactionRow.Effect.CONSUME and candidate.damage > 0:
			row = candidate
			break
	check(row != null, "a reaction that deals damage")
	if row == null:
		return
	var breaks: PropTrigger = PropTrigger.make(PropTrigger.When.REACTION, 0, &"broken")
	breaks.reaction = row.reaction_id
	var data: PropBase = _made([PropState.make(&"idle", [breaks] as Array[PropTrigger]), PropState.make(&"broken", [] as Array[PropTrigger], false, false)], 1000.0)
	var body: Actor = _prop(data)
	check(_world.combat.apply_status(ActorsScript.NONE, body, row.status_id, 3.0, 50.0), "its status")
	var taken: Array[float] = []
	body.damaged.connect(func(_by: int, amount: float, _element: StringName) -> void: taken.append(amount))
	var shooter: Actor = _world.actor(body.global_position + Vector2(-40.0, -8.0), [&"caster"], Fixture.Scripted.new(), [[row.element_id, &"bolt"]])
	shooter.aim = Vector2.RIGHT
	check(shooter.caster.cast(0), "a bolt of the element that reacts with it")
	_world.run(20)
	check_equal(_state(body), &"broken", "it broke on %s" % row.reaction_id)
	check(taken.size() >= 2, "the bolt's hit and then the reaction's own damage: %s" % [taken])


func test_two_props_on_one_set_of_states_react_apart() -> void:
	# The states are a file of their own (`exploding_barrel_states.tres`), which a big exploding barrel may share.
	var big := EXPLODING_BARREL.duplicate() as PropBase
	big.max_health = 40.0
	check(big.states == EXPLODING_BARREL.states, "one set of states")
	var small: Actor = _prop(EXPLODING_BARREL)
	var other: Actor = _prop(big, Vector2(200.0, 0.0))
	_world.combat.hit(ActorsScript.NONE, small, 100.0)
	check_equal([_state(small), _state(other)], [&"broken", &"idle"], "each body keeps its own state")


func test_three_exploding_barrels_set_each_other_off() -> void:
	var first: Actor = _prop(EXPLODING_BARREL)
	var second: Actor = _prop(EXPLODING_BARREL, Vector2(20.0, 0.0))
	var third: Actor = _prop(EXPLODING_BARREL, Vector2(40.0, 0.0))
	var far: Actor = _prop(EXPLODING_BARREL, Vector2(300.0, 0.0))
	_world.combat.hit(ActorsScript.NONE, first, 100.0)
	_world.run(FUSE_STEPS * 2)
	check_equal([_state(first), _state(second), _state(third)], [&"broken", &"broken", &"broken"], "the blasts ran down the row")
	check_equal(_state(far), &"idle", "an exploding barrel out of reach stands")


# --- The rule ---------------------------------------------------------------------

## A prop of `states` (code-made) with the exploding barrel's staffs and `health`.
func _made(states: Array[PropState], health: float = 10.0, invincible: bool = false) -> PropBase:
	var data := PropBase.new()
	data.id = &"made"
	data.scene = EXPLODING_BARREL.scene
	data.max_health = health
	data.invincible = invincible
	data.staffs = EXPLODING_BARREL.staffs.duplicate()
	data.states = PropStates.make(states)
	return data


## A row heard on a fire hit of at least `at_least`.
func _on_fire(at_least: float, cast: int, then: StringName = &"") -> PropTrigger:
	var row: PropTrigger = PropTrigger.make(PropTrigger.When.ELEMENT_HIT, cast, then)
	row.element = &"fire"
	row.at_least = at_least
	return row


func test_one_hit_fires_every_trigger_that_hears_it_and_the_first_then_wins() -> void:
	var rows: Array[PropTrigger] = [_on_fire(0.0, 0, &"lit"), _on_fire(1.0, 1, &"cracked"), _on_fire(1000.0, 2, &"never")]
	var data: PropBase = _made([PropState.make(&"idle", rows), PropState.make(&"lit"), PropState.make(&"cracked"), PropState.make(&"never")], 1000.0)
	var body: Actor = _prop(data)
	_light(body)
	check_equal(_state(body), &"lit", "the first then sets the state")
	check(body.caster.is_winding(FUSE), "the second row cast its staff too, and entering the state keeps its wind-up")
	check_equal(_blasts(body, BLAST), 0, "a row the hit is too weak for fires not")
	check_equal(_changes.size(), 1, "the state changed once")


func test_leaving_a_state_ends_the_wind_ups_it_cast() -> void:
	var rows: Array[PropTrigger] = [_on_fire(0.0, 1), PropTrigger.make(PropTrigger.When.DEATH, 0, &"out")]
	var data: PropBase = _made([PropState.make(&"idle", rows), PropState.make(&"out")])
	var body: Actor = _prop(data)
	_light(body)
	check(body.caster.is_winding(FUSE), "its fire row lit the fuse")
	_world.combat.hit(ActorsScript.NONE, body, 100.0)
	check_equal(_state(body), &"out", "its death moved it on")
	check(not body.caster.is_winding(FUSE), "and the fuse of the state it left is out")


func test_a_gone_state_frees_the_body_after_its_entered_triggers() -> void:
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.DEATH, 0, &"gone")]
	var entered: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.ENTERED, 2)]
	var data: PropBase = _made([PropState.make(&"idle", rows), PropState.make(&"gone", entered, false, false, true)])
	var body: Actor = _prop(data)
	_world.combat.hit(ActorsScript.NONE, body, 100.0)
	check_equal(_blasts(body, BLAST), 1, "its entered trigger cast first")
	check(body.is_dying(), "then it is gone")


func test_death_with_no_death_trigger_leaves_it_standing() -> void:
	var data: PropBase = _made([PropState.make(&"idle")])
	var body: Actor = _prop(data)
	_world.combat.hit(ActorsScript.NONE, body, 100.0)
	check_equal(body.health.health, 0.0, "its health is empty")
	check(not body.is_dying(), "and it stands")
	check(body.is_inside_tree(), "in the room")


func test_an_invincible_prop_reacts_and_keeps_its_health() -> void:
	var rows: Array[PropTrigger] = [_on_fire(0.0, 0, &"lit")]
	var lit: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.DEATH, 0, &"idle")]
	var data: PropBase = _made([PropState.make(&"idle", rows), PropState.make(&"lit", lit)], 5.0, true)
	var body: Actor = _prop(data)
	_light(body)
	check_equal(_state(body), &"lit", "its hits still land: fire lights it")
	_world.combat.hit(ActorsScript.NONE, body, 100.0)
	check_equal(body.health.health, 5.0, "no hit takes its health")
	check_equal(_state(body), &"lit", "so it never dies")


func test_health_below_fires_on_the_hit_that_crosses_it() -> void:
	var row: PropTrigger = PropTrigger.make(PropTrigger.When.HEALTH_BELOW, 2)
	row.share = 0.5
	var data: PropBase = _made([PropState.make(&"idle", [row] as Array[PropTrigger])], 10.0)
	var body: Actor = _prop(data)
	_world.combat.hit(ActorsScript.NONE, body, 4.0)
	check_equal(_blasts(body, BLAST), 0, "above half: nothing")
	_world.combat.hit(ActorsScript.NONE, body, 2.0)
	check_equal(_blasts(body, BLAST), 1, "the hit that took it below half")
	_world.combat.hit(ActorsScript.NONE, body, 1.0)
	check_equal(_blasts(body, BLAST), 1, "only that one")


func test_a_status_put_on_it_is_a_moment() -> void:
	var burn: PropTrigger = PropTrigger.make(PropTrigger.When.STATUS, 0, &"burning")
	burn.status = &"burn"
	var data: PropBase = _made([PropState.make(&"idle", [burn] as Array[PropTrigger]), PropState.make(&"burning")], 1000.0)
	var body: Actor = _prop(data)
	check(_world.combat.apply_status(ActorsScript.NONE, body, &"chill", 3.0, 10.0), "chilled")
	check_equal(_state(body), &"idle", "another status: nothing")
	check(_world.combat.apply_status(ActorsScript.NONE, body, &"burn", 3.0, 1.0), "burnt")
	check_equal(_state(body), &"burning", "its status")


func test_a_reaction_between_statuses_on_it_is_a_moment() -> void:
	var row: ReactionRow = CombatScript.REACTIONS.rows[0]
	var reacted: PropTrigger = PropTrigger.make(PropTrigger.When.REACTION, 0, &"reacted")
	reacted.reaction = row.reaction_id
	var body: Actor = _prop(_made([PropState.make(&"idle", [reacted] as Array[PropTrigger]), PropState.make(&"reacted")], 1000.0))
	check(_world.combat.apply_status(ActorsScript.NONE, body, row.status_id, 3.0, 50.0), "its status")
	var shooter: Actor = _world.actor(body.global_position + Vector2(-40.0, -8.0), [&"caster"], Fixture.Scripted.new(), [[row.element_id, &"bolt"]])
	shooter.aim = Vector2.RIGHT
	check(shooter.caster.cast(0), "a bolt of the element that reacts with it")
	_world.run(20)
	check_equal(_state(body), &"reacted", "Combat's %s on it" % row.reaction_id)


## Props W9c: a trigger's cast that does not go is a moment, `refused`: `dry` when the staff's mana
## pays none of its casts (a prop's pool never refills), else whatever stopped it (here the delay
## after its last cast). An invincible prop whose plain hits cast its blast staff.
func _refusing() -> Actor:
	var dry: PropTrigger = PropTrigger.make(PropTrigger.When.REFUSED, 0, &"dry")
	dry.staff = 2
	dry.dry = true
	var busy: PropTrigger = PropTrigger.make(PropTrigger.When.REFUSED, 0, &"busy")
	busy.staff = 2
	var hit: PropTrigger = PropTrigger.make(PropTrigger.When.ELEMENT_HIT, 2)
	var rows: Array[PropTrigger] = [hit, dry, busy]
	return _prop(_made([PropState.make(&"idle", rows), PropState.make(&"dry"), PropState.make(&"busy")], 10.0, true))


func test_a_trigger_cast_its_staff_is_too_busy_for_is_refused() -> void:
	var body: Actor = _refusing()
	_world.combat.hit(ActorsScript.NONE, body, 1.0)
	check_equal(_blasts(body, BLAST), 1, "the first hit casts")
	check_equal(_state(body), &"idle", "and stays")
	_world.combat.hit(ActorsScript.NONE, body, 1.0)
	check_equal(_blasts(body, BLAST), 1, "the second comes in the delay after it: nothing leaves")
	check_equal(_state(body), &"busy", "refused, not dry: the row that waits for the mana fires not")


## A `refused` row that casts the refused staff again, or enters a state whose `entered` row does,
## would be refused again at once, round and round to MAX_DEPTH: while a staff's refused moment
## runs, its rows' casts of that staff do nothing.
func test_a_refused_row_never_goes_round_and_round() -> void:
	var again: PropTrigger = PropTrigger.make(PropTrigger.When.REFUSED, 2, &"retry")
	again.staff = 2
	var cast: PropTrigger = PropTrigger.make(PropTrigger.When.ENTERED, 2)
	var retry_again: PropTrigger = PropTrigger.make(PropTrigger.When.REFUSED, 0, &"retry")
	retry_again.staff = 2
	var hit: PropTrigger = PropTrigger.make(PropTrigger.When.ELEMENT_HIT, 2)
	var idle: Array[PropTrigger] = [hit, again]
	var retry: Array[PropTrigger] = [cast, retry_again]
	var body: Actor = _prop(_made([PropState.make(&"idle", idle), PropState.make(&"retry", retry)], 10.0, true))
	body.caster.set_mana(BLAST, 0.0)
	var tries: Array[int] = [0]
	_world.bus.cast_fizzled.connect(func(_caster: int, _staff: int) -> void: tries[0] += 1)
	_world.combat.hit(ActorsScript.NONE, body, 1.0)
	check_equal(tries[0], 1, "its staff was tried once (round and round, it was tried to MAX_DEPTH)")
	check_equal(_state(body), &"retry", "refused once, it went on")
	check_equal(_changes, [[body.id, &"retry"]], "once: its casts of the staff did nothing while its refusal ran")
	check_equal(_blasts(body, BLAST), 0, "nothing left")


func test_a_trigger_cast_its_mana_pays_not_is_refused_dry() -> void:
	var body: Actor = _refusing()
	body.caster.set_mana(BLAST, 0.0)
	_world.combat.hit(ActorsScript.NONE, body, 1.0)
	check_equal(_blasts(body, BLAST), 0, "nothing leaves")
	check_equal(_state(body), &"dry", "refused dry: the first then among both refused rows")


# --- Problems ---------------------------------------------------------------------

func test_problems_name_what_is_wrong() -> void:
	var data := PropBase.new()
	data.id = &"bad"
	var empty: String = "\n".join(data.problems())
	check(empty.contains("no scene") and empty.contains("no states"), "no scene, no states: %s" % empty)
	var stray: PropTrigger = _on_fire(0.0, 3, &"nowhere")
	stray.element = &"custard"
	var deaf: PropTrigger = PropTrigger.make(PropTrigger.When.REFUSED, 0, &"a")
	var loop_a: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.ENTERED, 0, &"b"), deaf]
	var loop_b: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.ENTERED, 0, &"a")]
	data.staffs = EXPLODING_BARREL.staffs.duplicate()
	data.states = PropStates.make([PropState.make(&"idle", [stray] as Array[PropTrigger]), PropState.make(&"a", loop_a), PropState.make(&"b", loop_b), PropState.make(&"idle")])
	var found: String = "\n".join(data.problems(_known()))
	check(found.contains("staff 3"), "a staff it does not hold: %s" % found)
	check(found.contains("'nowhere'"), "a state it does not have")
	check(found.contains("custard"), "an element nobody knows")
	check(found.contains("for ever"), "entered triggers that go round")
	check(found.contains("refused hears staff 0"), "a refused row that names no staff")
	check(found.contains("two states are named 'idle'"), "a name twice")


# --- Touched (boss plan OB5) ---------------------------------------------------------

## A prop at `at` that goes from `idle` to `walked` when a body walks into its area, a box 32 x 16 round
## its feet (its states block nothing, so a walker passes over it).
func _touchy(at: Vector2) -> Actor:
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.TOUCHED, 0, &"walked")]
	var data: PropBase = _made([PropState.make(&"idle", rows, false), PropState.make(&"walked", [], false)], 10.0, true)
	data.area_size = Vector2(32.0, 16.0)
	return _prop(data, at)


## A walker at `at` that walks along `way` (a body with a Mover), stepped and moved by hand.
func _walker(at: Vector2, way: Vector2) -> Actor:
	var controller := Fixture.Scripted.new()
	controller.move = way
	return _world.actor(at, [&"mover"], controller)


## `steps` steps of `body`, each followed by its move (the Tick's `tick_step`), so it touches.
func _walk(body: Actor, steps: int) -> void:
	for i in steps:
		body.step(Fixture.STEP)
		body.move(Fixture.STEP)


func test_a_body_walking_into_its_area_touches_it() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	var walker: Actor = _walker(Vector2(40.0, 0.0), Vector2.RIGHT)
	var heard: Array[int] = []
	prop.touched.connect(func(by: int) -> void: heard.append(by))
	_walk(walker, 1)
	check_equal(_state(prop), &"idle", "a body far off touches nothing")
	for i in 120:
		_walk(walker, 1)
		if _state(prop) != &"idle":
			break
	check_equal(_state(prop), &"walked", "walked into, it moved on")
	check_equal(heard, [walker.id] as Array[int], "told once, by the body that walked in")
	var edge: float = walker.global_position.x + walker.wall_radius()
	check(edge >= 84.0 and edge < 84.0 + walker.mover.speed * Fixture.STEP + 0.01, "as its circle first met the area's edge (x %s)" % edge)
	_walk(walker, 5)
	check_equal(heard.size(), 1, "its state hears no touch: told no more")


func test_only_a_state_that_hears_touches_lays_its_area() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 20.0))
	check_equal(_world.table.touch_area_of(prop.id), Rect2(84.0, 12.0, 32.0, 16.0), "listening, its area round its feet is in the table")
	check(prop.state_triggers.enter(&"walked"), "moved on")
	check_equal(_world.table.touch_area_of(prop.id), Rect2(), "a state with no touched row lays none")
	check(prop.state_triggers.enter(&"idle"), "back")
	check_equal(_world.table.touch_area_of(prop.id), Rect2(84.0, 12.0, 32.0, 16.0), "laid again")
	var id: int = prop.id
	_world.actors.erase(prop)
	prop.free()
	check_equal(_world.table.touch_area_of(id), Rect2(), "gone, it leaves none")
	check(_world.table.touch_ids.is_empty(), "and the walkers ask nobody")


func test_a_body_that_does_not_walk_touches_nothing() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	var stander: Actor = _dummy(Vector2(100.0, 0.0))
	_world.run(5)
	check_equal(_state(prop), &"idle", "a body with no Mover never touches")
	check(is_instance_valid(stander), "it stood there all along")


func test_a_downed_body_touches_nothing() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	var walker: Actor = _walker(Vector2(100.0, 0.0), Vector2.ZERO)
	walker.set_down(true)
	_walk(walker, 3)
	check_equal(_state(prop), &"idle", "down on it, it touches nothing")
	walker.set_down(false)
	_walk(walker, 1)
	check_equal(_state(prop), &"walked", "up again, it does")


func test_a_row_by_a_player_hears_no_other_body() -> void:
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.TOUCHED, 0, &"walked")]
	rows[0].by_player = true
	var data: PropBase = _made([PropState.make(&"idle", rows, false), PropState.make(&"walked", [], false)], 10.0, true)
	data.area_size = Vector2(32.0, 16.0)
	var prop: Actor = _prop(data, Vector2(100.0, 0.0))
	var walker: Actor = _walker(Vector2(100.0, 0.0), Vector2.ZERO)
	_walk(walker, 3)
	check_equal(_state(prop), &"idle", "a body nobody drives")
	_world.table.set_driver(walker.id, 0, 2)
	_walk(walker, 1)
	check_equal(_state(prop), &"walked", "the same body, driven by a seat")
	rows[0].when = PropTrigger.When.DEATH
	check("\n".join(data.problems(_known())).contains("by_player is a touch's"), "on any other row it is named")


func test_a_touched_row_needs_an_area() -> void:
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.TOUCHED, 0, &"walked")]
	var data: PropBase = _made([PropState.make(&"idle", rows), PropState.make(&"walked")])
	check("\n".join(data.problems(_known())).contains("no area"), "a touched row with nowhere to be touched")
	data.area_size = Vector2(16.0, 16.0)
	check(not "\n".join(data.problems(_known())).contains("no area"), "with an area it is sound")


func test_a_touched_row_that_casts_and_never_leaves_is_named() -> void:
	var rows: Array[PropTrigger] = [PropTrigger.make(PropTrigger.When.TOUCHED, 2)]
	var data: PropBase = _made([PropState.make(&"idle", rows)])
	data.area_size = Vector2(16.0, 16.0)
	check("\n".join(data.problems(_known())).contains("every tick"), "a cast every tick a body stands on it")
	rows.append(PropTrigger.make(PropTrigger.When.TOUCHED, 0, &"spent"))
	data.states = PropStates.make([PropState.make(&"idle", rows), PropState.make(&"spent")])
	check(not "\n".join(data.problems(_known())).contains("every tick"), "with a row that leaves, once")


func test_its_area_grows_with_the_body() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	prop.set_size(2.0)
	check(prop.state_triggers.enter(&"walked") and prop.state_triggers.enter(&"idle"), "laid again")
	check_equal(_world.table.touch_area_of(prop.id), Rect2(68.0, -16.0, 64.0, 32.0), "twice as big round its feet")


func test_the_ticks_own_step_touches() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	var walker: Actor = _walker(Vector2(100.0, 0.0), Vector2.ZERO)
	walker.tick_step(Fixture.STEP)
	check_equal(_state(prop), &"walked", "a body the Tick steps touches where its move left it")


func test_a_snapshot_rolls_its_touch_area_back() -> void:
	var prop: Actor = _touchy(Vector2(100.0, 0.0))
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var walker: Actor = _walker(Vector2(100.0, 0.0), Vector2.ZERO)
	_walk(walker, 1)
	_world.actors.erase(walker)
	walker.free()
	check_equal(_state(prop), &"walked", "walked into since")
	check(_world.table.touch_ids.is_empty(), "and listening no more")
	check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored without problems")
	check_equal(_state(prop), &"idle", "idle again")
	check_equal(_world.table.touch_area_of(prop.id), Rect2(84.0, -8.0, 32.0, 16.0), "its area laid again")


# --- State ------------------------------------------------------------------------

func test_its_state_is_state() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var triggers: PropStateTriggers = exploding_barrel.state_triggers
	check(triggers.at_rest(), "fresh, it rests")
	_light(exploding_barrel)
	check(not triggers.at_rest(), "lit, it is walked member by member")
	check(exploding_barrel.rest_leaf() == null, "and its body too")
	var walk := StateWalk.new()
	var paths: Dictionary = {}
	walk.walk("actor", exploding_barrel, func(path: String, value: Variant) -> void: paths[path] = value)
	check(walk.problems.is_empty(), "its body can be walked: %s" % [walk.problems])
	check_equal(paths.get("actor.state_triggers.state"), 1, "its state is in its body's walk (the hash, a snapshot): %s" % [paths.keys()])


func _areas() -> Dictionary:
	var areas: Dictionary = {"Actors": _world.table, "Projectiles": _world.projectiles, "Spells": _world.spells, "Combat": _world.combat}
	for body in _world.actors:
		if is_instance_valid(body) and body.is_inside_tree() and body.id != ActorsScript.NONE:
			areas["actor %d" % body.id] = body
	return areas


func test_a_snapshot_rolls_a_prop_back_to_its_state() -> void:
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	_light(exploding_barrel)
	check_equal(_state(exploding_barrel), &"fusing", "lit")
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	_world.combat.hit(ActorsScript.NONE, exploding_barrel, 100.0)
	check_equal(_state(exploding_barrel), &"broken", "blown since")
	check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored without problems")
	check(is_instance_valid(exploding_barrel), "restored in place")
	check_equal(_state(exploding_barrel), &"fusing", "lit again")
	check(exploding_barrel.hurtbox.registered and exploding_barrel.footprint.solid, "standing again: hit and blocking")
	check(exploding_barrel.caster.is_winding(FUSE), "its fuse burns again")
	_world.run(FUSE_STEPS)
	check_equal(_state(exploding_barrel), &"broken", "and it blows as it did")


# --- Timers -------------------------------------------------------------------------

## A row that goes to `then` every `seconds` it stays in its state.
func _timer(seconds: float, then: StringName = &"", cast: int = 0) -> PropTrigger:
	var row: PropTrigger = PropTrigger.make(PropTrigger.When.TIMER, cast, then)
	row.seconds = seconds
	return row


func test_a_timer_row_fires_every_its_seconds_on_the_tick() -> void:
	# Each tick goes to `tock` and back (a timer of 0.25 s, four steps of the fixture's 1/16 s).
	var data: PropBase = _made([PropState.make(&"tick", [_timer(0.25, &"tock")] as Array[PropTrigger]), PropState.make(&"tock", [_timer(0.25, &"tick")] as Array[PropTrigger])], 10.0, true)
	var body: Actor = _prop(data)
	check(body.state_triggers.keeps_time(), "a prop with a timer row keeps time")
	check(not body.is_still(), "so it is stepped, not still")
	body.step(Fixture.STEP)
	body.step(Fixture.STEP)
	body.step(Fixture.STEP)
	check_equal(_state(body), &"tick", "not yet at three steps")
	check_equal(body.state_triggers.clock, 3.0 * Fixture.STEP, "its clock counts")
	body.step(Fixture.STEP)
	check_equal(_state(body), &"tock", "at the fourth")
	check_equal(body.state_triggers.clock, 0.0, "a state entered starts its clock at 0")
	for i in 8:
		body.step(Fixture.STEP)
	check_equal(_changes.size(), 3, "tick, tock, tick: once each 0.25 s")


func test_a_timer_row_that_only_casts_casts_every_its_seconds() -> void:
	# (A second apart: the barrel's blast keeps its staff busy for over half a second after it.)
	var data: PropBase = _made([PropState.make(&"idle", [_timer(1.0, &"", 2)] as Array[PropTrigger])], 10.0, true)
	var body: Actor = _prop(data)
	_world.run(16 * 2 + 8)
	check_equal(_blasts(body, 1), 2, "two casts in two and a half seconds")
	check_equal(_state(body), &"idle", "with no state change")


func test_a_prop_with_no_timer_row_stays_still() -> void:
	var body: Actor = _prop(EXPLODING_BARREL)
	check(not body.state_triggers.keeps_time(), "the barrel keeps no time")
	check(body.is_still(), "so it is still")


func test_a_timer_row_needs_seconds() -> void:
	var row: PropTrigger = _timer(0.0, &"idle")
	var found: PackedStringArray = row.problems(1, PackedStringArray(["idle"]))
	check(found.size() == 1 and found[0].contains("seconds"), "a timer of no seconds is a problem: %s" % [found])
	check(_timer(1.0, &"idle").problems(1, PackedStringArray(["idle"])).is_empty(), "one of a second is fine")
	check(_timer(1.0).heard(PropTrigger.When.TIMER, &"", 2.0, 1.99), "it fires as its clock passes a whole second")
	check(not _timer(1.0).heard(PropTrigger.When.TIMER, &"", 1.5, 1.01), "not between")
	check(_timer(1.0).heard(PropTrigger.When.TIMER, &"", 1.0, 0.9375), "and at exactly the second")


func test_a_timer_row_fires_on_its_tick_at_the_games_step() -> void:
	# 144 steps of 1/60 s sum a hair under 2.4 in floats: the row still fires on the 144th.
	var data: PropBase = _made([PropState.make(&"idle", [_timer(2.4, &"rang")] as Array[PropTrigger]), PropState.make(&"rang")], 10.0, true)
	var body: Actor = _prop(data)
	for i in 143:
		body.step(1.0 / 60.0)
	check_equal(_state(body), &"idle", "not at 143 steps")
	body.step(1.0 / 60.0)
	check_equal(_state(body), &"rang", "at the 144th, 2.4 s")


func test_a_frozen_props_clock_stands_still() -> void:
	var data: PropBase = _made([PropState.make(&"idle", [_timer(1.0, &"rang")] as Array[PropTrigger]), PropState.make(&"rang")], 10.0, true)
	var body: Actor = _prop(data)
	_world.combat.apply_status(-1, body, &"chill", 3.0, 40.0)
	_world.combat.apply_status(-1, body, &"chill", 3.0, 40.0)
	_world.combat.apply_status(-1, body, &"chill", 3.0, 40.0)
	check(_world.combat.has_status(body, &"freeze"), "frozen")
	for i in 8:
		body.step(Fixture.STEP)
	check_equal(body.state_triggers.clock, 0.0, "its clock does not run while it is frozen")


# --- Swallowed by a black hole (docs/milestones/black-hole-carrier.md H8) -------------------------

const CRATE: PropBase = preload("res://content/props/crate/crate.tres")
const FOUNTAIN: PropBase = preload("res://content/props/fountain/fountain.tres")
const RUNE_CIRCLE: PropBase = preload("res://content/props/rune_circle/rune_circle.tres")


## [caster, prop, position, health, tag, shot] of every `prop_swallowed`.
func _swallows() -> Array:
	var told: Array = []
	_world.bus.prop_swallowed.connect(func(caster: int, prop: Node, position: Vector2, health: float, tag: int, shot: int) -> void: told.append([caster, prop, position, health, tag, shot]))
	return told


func test_only_breakable_props_are_swallowable() -> void:
	check(EXPLODING_BARREL.swallowable() and CRATE.swallowable(), "a barrel and a crate")
	check(not FOUNTAIN.swallowable(), "not an invincible prop")
	check(not RUNE_CIRCLE.swallowable(), "not a prop with a role")
	check(_prop(CRATE).state_triggers.swallowable, "its body is told")


func test_a_black_hole_swallows_a_breakable_prop_quietly() -> void:
	var told: Array = _swallows()
	var exploding_barrel: Actor = _prop(EXPLODING_BARREL)
	var middle: Vector2 = exploding_barrel.global_position + exploding_barrel.body_offset
	_world.bus.well_engulfed.emit(3, middle + Vector2(20.0, 0.0), 21.0, 77, 5)
	check(exploding_barrel.is_dying(), "it is gone")
	check_equal(told.size(), 1, "told once")
	if told.size() == 1:
		check_equal([told[0][0], told[0][2], told[0][3], told[0][4], told[0][5]], [3, middle + Vector2(20.0, 0.0), 10.0, 77, 5], "by whom, where it fell, its most health, the hole's tag and shot")
		check(told[0][1] == exploding_barrel, "this prop")
	check_equal(_state(exploding_barrel), &"idle", "no death trigger: no state change")
	check_equal(_blasts(exploding_barrel, BLAST), 0, "an exploding barrel does not blow inside it")
	_world.bus.well_engulfed.emit(3, middle, 21.0, 77, 5)
	check_equal(told.size(), 1, "a prop falls in once")


func test_what_a_black_hole_leaves_be() -> void:
	var told: Array = _swallows()
	var far: Actor = _prop(CRATE, Vector2(100.0, 0.0))
	var fountain: Actor = _prop(FOUNTAIN, Vector2(-100.0, 0.0))
	var circle: Actor = _prop(RUNE_CIRCLE, Vector2(0.0, 100.0))
	var rubble: Actor = _prop(EXPLODING_BARREL, Vector2(0.0, -100.0))
	_world.combat.hit(ActorsScript.NONE, rubble, 100.0)
	check_equal(_state(rubble), &"broken", "shot apart: rubble, not hittable")
	_world.bus.well_engulfed.emit(3, Vector2.ZERO, 40.0, 1, 1)
	for body: Actor in [fountain, circle, rubble]:
		_world.bus.well_engulfed.emit(3, body.global_position + body.body_offset, 40.0, 1, 1)
	check(told.is_empty(), "nothing out of reach, invincible, with a role or not hittable falls in (%d)" % told.size())
	for body: Actor in [far, fountain, circle, rubble]:
		check(not body.is_dying(), "%s stands" % body.name)


func test_a_real_black_hole_swallows_a_crate_on_its_way_and_keeps_it_in_its_tally() -> void:
	var told: Array = _swallows()
	var crate: Actor = _prop(CRATE, Vector2(90.0, 0.0))
	var mage: Actor = _world.actor(Vector2(0.0, -crate.body_offset.y), [&"caster"], Fixture.Scripted.new(), [[&"black_hole"]])
	mage.aim = Vector2.RIGHT
	check(mage.caster.cast(0), "the hole is cast")
	var holes: CarrierBlackHole = CarrierBlackHole.of(_world.spells)
	var eaten: int = 0
	var fed: float = 0.0
	for i in 300:
		_world.run(1)
		if holes.hole_count() > 0:
			eaten = holes.hole_eaten(0)
			fed = holes.hole_fed(0)
		if not told.is_empty():
			break
	check_equal(told.size(), 1, "the crate fell in")
	check(crate.is_dying(), "and is gone")
	check_equal(eaten, 1, "one thing in its tally")
	check(is_equal_approx(fed, CRATE.max_health * SpellLimits.HOLE_FEED_SHARE), "fed a share of its most health (%.2f)" % fed)
