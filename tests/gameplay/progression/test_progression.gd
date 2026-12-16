extends "res://tests/support/suite.gd"
## The Progression area (gameplay/progression; meta progression MP5, docs/milestones/meta-progression.md,
## "Deeds", "Architecture"): the run's facts are counted from the events a run tells (rooms each once,
## bosses by id, seats downed, the seats the run began with, a win) and read by each deed's conditions
## at the run's end; a deed the run did is told once (`deed_done`), then the run's line (`meta_told`);
## one the run's meta has done, a dev run's, or a deed with a fact out of reach is never told; the
## facts and the dev mark are the run's, renewed at its start; the hub's ledger holds a change on the
## frames service at its step, and again after a restore; every deed of the content names facts the
## run counts. (Its state through snapshots and on two machines: tests/core/test_determinism.gd,
## test_snapshot.gd, test_snapshot_game.gd, which walk every area.)

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ProgressionScript := preload("res://gameplay/progression/progression.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

var _bus: EventsScript
var _progression: ProgressionScript
var _done: Array[StringName] = []
var _told: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_done.clear()
	_told.clear()
	_bus.deed_done.connect(func(id: StringName) -> void: _done.append(id))
	_bus.meta_told.connect(func(dust: int, deeds: Array[StringName], finds: Array[StringName]) -> void: _told.append([dust, deeds.duplicate(), finds.duplicate()]))
	_progression = ProgressionScript.new()
	_progression.events = _bus
	_progression.deeds = [_deed(&"broom", [_condition(RunFacts.BOSSES_DOWN, &"old_broom", 1, -1)]),
		_deed(&"full_party", [_condition(RunFacts.WON, &"", 1, -1), _condition(RunFacts.PLAYERS, &"", 2, -1)]),
		_deed(&"unscathed", [_condition(RunFacts.ROOMS, &"", 2, -1), _condition(RunFacts.SEATS_DOWNED, &"", -1, 0)])] as Array[DeedRule]
	root.add_child(own(_progression))


func _deed(id: StringName, conditions: Array[DeedCondition]) -> DeedRule:
	var deed := DeedRule.new()
	deed.id = id
	deed.description = "A test's deed."
	deed.conditions = conditions
	return deed


func _condition(fact: StringName, id: StringName, at_least: int, at_most: int) -> DeedCondition:
	var condition := DeedCondition.new()
	condition.fact = fact
	condition.id = id
	condition.at_least = at_least
	condition.at_most = at_most
	return condition


## A boss of enemy id `id` downed, as Combat tells it (the body freed after).
func _boss_down(id: StringName) -> void:
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.id = id
	body.data.boss = true
	_bus.enemy_died.emit(0, body, Vector2.ZERO, 0)
	body.free()


func test_the_facts_are_counted_from_the_run_s_events() -> void:
	_bus.run_begun.emit(&"crypt", 2)
	_bus.room_cleared.emit(&"a", 3)
	_bus.room_cleared.emit(&"a", 3)
	_bus.room_cleared.emit(&"b", 5)
	_boss_down(&"old_broom")
	_boss_down(&"old_broom")
	_bus.player_downed.emit(1)
	_bus.player_downed.emit(1)
	var facts: RunFacts = _progression.facts
	check_equal(facts.value(RunFacts.PLAYERS), 2, "the seats the run began with")
	check_equal(facts.value(RunFacts.ROOMS), 2, "each room once")
	check_equal(facts.value(RunFacts.BOSSES_DOWN, &"old_broom"), 2, "bosses by id")
	check_equal(facts.value(RunFacts.BOSSES_DOWN, &"bound_three"), 0, "none of another")
	check_equal(facts.value(RunFacts.SEATS_DOWNED), 1, "distinct seats downed")
	check_equal(facts.value(RunFacts.WON), 0, "not won before its end")
	var foe := Actor.new()
	foe.data = EnemyBase.new()
	foe.data.id = &"ember_imp"
	_bus.enemy_died.emit(0, foe, Vector2.ZERO, 0)
	foe.free()
	check_equal(facts.value(RunFacts.BOSSES_DOWN), 2, "a foe that is no boss counts as none")


func test_a_run_s_deeds_are_told_once_at_its_end_then_its_line() -> void:
	_bus.run_begun.emit(&"crypt", 2)
	_boss_down(&"old_broom")
	_bus.room_cleared.emit(&"a", 1)
	_bus.player_downed.emit(0)
	check(_done.is_empty(), "nothing told before the run's end")
	_bus.run_ended.emit(true)
	check_equal(_done, [&"broom", &"full_party"] as Array[StringName], "the deeds whose every condition holds, in id order (a seat downed and one room: not unscathed)")
	check_equal(_told.size(), 1, "the run's line told once")
	check_equal(_told[0], [0, [&"broom", &"full_party"], []], "its line: no Runedust before MP5b, the deeds, no finds")
	_bus.run_ended.emit(true)
	check_equal(_done.size(), 2, "a second end tells nothing")
	check_equal(_told.size(), 1, "nor the line again")


func test_no_deed_out_of_a_run_of_rooms() -> void:
	_boss_down(&"old_broom")
	_bus.run_ended.emit(true)
	check(_done.is_empty() and _told.is_empty(), "an end with no run begun (the hub) tells nothing")


func test_a_dev_command_marks_the_run_and_it_does_no_deeds() -> void:
	_bus.run_begun.emit(&"crypt", 2)
	_boss_down(&"old_broom")
	_bus.dev_spawn_requested.emit(0, &"ember_imp")
	check(_progression.facts.dev, "marked at the command's tick (heard as the command it is)")
	_bus.run_ended.emit(true)
	check(_done.is_empty(), "a dev run does no deeds")
	check_equal(_told, [[0, [], []]], "its line says nothing done")
	_progression.begin_run()
	check(not _progression.facts.dev, "the mark is the run's: the next run's start clears it")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	check(_progression.facts.dev, "a give marks it too")


func test_a_deed_the_meta_has_done_is_not_told_again() -> void:
	var facts := RunFacts.new()
	facts.begin(4, 0)
	facts.boss_down(&"old_broom")
	facts.finish(true)
	var meta := RunMeta.new()
	meta.add(RunMeta.DEEDS, &"broom")
	check_equal(ProgressionScript.deeds_done(facts, meta, _progression.deeds), [&"full_party"] as Array[StringName], "done already: kept, never told twice")
	check_equal(ProgressionScript.deeds_done(facts, RunMeta.everything(), _progression.deeds), [&"broom", &"full_party"] as Array[StringName], "every card unlocked is no deed done")


func test_the_conditions_read_the_facts() -> void:
	var facts := RunFacts.new()
	facts.begin(1, 2)
	facts.room_cleared(1)
	facts.room_cleared(2)
	facts.reaction_found(&"steam")
	facts.finish(false)
	check(facts.holds(_condition(RunFacts.ROOMS, &"", 2, 2)), "at least and at most, both held")
	check(not facts.holds(_condition(RunFacts.ROOMS, &"", 3, -1)), "a least not reached")
	check(not facts.holds(_condition(RunFacts.PACTS_ON, &"", -1, 1)), "a most passed")
	check(facts.holds(_condition(RunFacts.REACTIONS_FOUND, &"steam", 1, -1)), "a reaction by id")
	check(not facts.holds(_condition(&"distinct_hats", &"", 0, -1)), "a fact that is not one never holds")
	check(not facts.meets(_deed(&"none", [] as Array[DeedCondition])), "a deed with no condition is never done")
	facts.room_cleared(9)
	check_equal(facts.value(RunFacts.ROOMS), 2, "nothing is counted after the end")


func test_the_ledger_holds_a_change_at_its_step_and_after_a_restore() -> void:
	var frames := own(FramesScript.new()) as FramesScript
	_progression.frames = frames
	_progression.begin_run()
	var before: RunMeta = frames.next_run_meta()
	_progression.step(1.0 / 60.0)
	check(frames.next_run_meta().equals(before), "a ledger never changed holds nothing")
	check(_progression.ledger.now(before) == before, "unchanged, the hub's meta is the run's start's")
	_progression.ledger.changing(before).set_runedust(7)
	check_equal(before.runedust, frames.next_run_meta().runedust, "a change copies the run's meta, never writes it")
	_progression.step(1.0 / 60.0)
	check_equal(frames.next_run_meta().runedust, 7, "a change held at the step, for the next circle run")
	frames.hold_meta(null)
	_progression.rebuild_derived()
	check_equal(frames.next_run_meta().runedust, 7, "and held again after a restore")
	_progression.begin_run()
	check(not _progression.ledger.changed(), "a run's start renews the ledger: the run's meta, unchanged")


func test_every_deed_of_the_content_asks_facts_the_run_counts() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var found: Array[DeedRule] = ProgressionScript.deeds_of(registry)
	check(not found.is_empty(), "the content has deeds (content/meta/deeds)")
	for deed: DeedRule in found:
		var problems := deed.problems()
		problems.append_array(RunFacts.problems_of(deed))
		check(problems.is_empty(), "%s: %s" % [deed.id, "; ".join(problems)])
	var broom: DeedRule = registry.get_resource(RegistryScript.META_FOLDER, &"old_broom_downed") as DeedRule
	check(broom != null and broom.shown_name() == "Down the Old Broom", "Down the Old Broom is one")
	var bad := _deed(&"bad", [_condition(&"distinct_hats", &"", 1, -1), _condition(RunFacts.ROOMS, &"crypt", 1, -1)])
	check_equal(RunFacts.problems_of(bad).size(), 2, "a fact that is not one and an id on a fact not counted by id are named")
