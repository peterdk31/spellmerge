extends "res://tests/support/suite.gd"
## The Progression area (gameplay/progression; meta progression MP5, docs/milestones/meta-progression.md,
## "Deeds", "Architecture"): the run's facts are counted from the events a run tells (rooms each once,
## bosses by id, seats downed, the seats the run began with, a win) and read by each deed's conditions
## at the run's end; a deed the run did is told once (`deed_done`), then the run's line (`meta_told`);
## one the run's meta has done, a dev run's, or a deed with a fact out of reach is never told; the
## facts are the run's, renewed at its start; a dev command since the hub's landing (the hub's cheat
## code too, never the Y map's teleport) marks the next run, told to the run (`dev_run_marked`), and a
## run's start event (the landing) ends it; Runedust taken (`dust_taken`) is the save's at once
## (`run_runedust_taken`), counted for the run's line, never in a dev run; a run left unended (a quit)
## tells its line as the next start renews it; the hub's ledger holds a change on the frames service at
## its step, and again after a restore; every deed of the content names facts the run counts. (Its state through snapshots and on two machines: tests/core/test_determinism.gd,
## test_snapshot.gd, test_snapshot_game.gd, which walk every area.)

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ProgressionScript := preload("res://gameplay/progression/progression.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

var _bus: EventsScript
var _progression: ProgressionScript
var _done: Array[StringName] = []
var _told: Array = []
## Every currency_changed [id, amount], every run_runedust_taken [&"run", total], and how many dev_run_marked.
var _paid: Array = []
var _marked: int = 0


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_done.clear()
	_told.clear()
	_paid.clear()
	_marked = 0
	_bus.currency_changed.connect(func(id: StringName, amount: int) -> void: _paid.append([id, amount]))
	_bus.run_runedust_taken.connect(func(_run_seed: int, total: int) -> void: _paid.append([&"run", total]))
	_bus.dev_run_marked.connect(func() -> void: _marked += 1)
	_bus.deed_done.connect(func(id: StringName) -> void: _done.append(id))
	_bus.meta_told.connect(func(dust: int, deeds: Array[StringName], finds: Array[StringName], _heartwood: int) -> void: _told.append([dust, deeds.duplicate(), finds.duplicate()]))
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


## A boss that falls while its pieces or its partners fight on is downed as the last of them falls (a deed
## asked for the two of a pair was done with one of them standing).
func test_a_boss_whose_line_fights_on_is_downed_with_the_last_of_it() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	var facts: RunFacts = _progression.facts
	var beaten: Array = []
	_bus.boss_beaten.connect(func(_run_seed: int, boss: StringName, _before: int, _heartwood: int, at: Vector2) -> void: beaten.append([boss, at]))
	_bus.room_fight_begun.emit(4, PackedInt32Array([0]))
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.id = &"bound_three"
	body.data.boss = true
	body.id = 7
	body.home_room = 4
	body.bursting = true
	_bus.enemy_died.emit(0, body, Vector2.ZERO, 0)
	check_equal(facts.value(RunFacts.BOSSES_DOWN), 0, "not yet")
	facts.seat_hurt()
	check_equal(beaten, [], "nor told beaten")
	_bus.burst_paid.emit(7, body.data, 0, Vector2(3.0, 4.0))
	check_equal(facts.value(RunFacts.BOSSES_DOWN, &"bound_three"), 1, "with the last of its line")
	check_equal(facts.value(RunFacts.BOSSES_UNHURT), 0, "a hit taken from its line is taken in its fight")
	_bus.burst_paid.emit(7, body.data, 0, Vector2.ZERO)
	check_equal(facts.value(RunFacts.BOSSES_DOWN), 1, "once")
	check_equal(beaten, [[&"bound_three", Vector2(3.0, 4.0)]], "told beaten once, where the last fell")
	body.free()


func test_a_run_s_deeds_are_told_once_at_its_end_then_its_line() -> void:
	_bus.run_begun.emit(&"crypt", 2)
	_boss_down(&"old_broom")
	_bus.room_cleared.emit(&"a", 1)
	_bus.player_downed.emit(0)
	check(_done.is_empty(), "nothing told before the run's end")
	_bus.run_ended.emit(true)
	check_equal(_done, [&"broom", &"full_party"] as Array[StringName], "the deeds whose every condition holds, in id order (a seat downed and one room: not unscathed)")
	check_equal(_told.size(), 1, "the run's line told once")
	check_equal(_told[0], [0, [&"broom", &"full_party"], []], "its line: no Runedust taken, the deeds, no finds")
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
	check_equal(_marked, 1, "the run told it is a dev run, once")
	_bus.hub_requested.emit(0)
	_progression.begin_run()
	check(not _progression.facts.dev, "the mark is the run's: the hub's landing and the next run's start clear it")
	_bus.run_begun.emit(&"crypt", 1)
	check(not _progression.facts.dev, "the next run is no dev run")
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	check(_progression.facts.dev, "a give marks it too")


## The orchestrator's decision of 2026-12-16: any dev command since the hub's landing (the hub's cheat
## code, the developer menu's) marks the next run, which is told as it begins.
func test_a_dev_command_in_the_hub_marks_the_next_run() -> void:
	for command: Array in [[&"all_cards_requested", [0]], [&"dev_spawn_requested", [0, &"ember_imp"]], [&"dev_run_requested", [0, &"shore_trial"]]]:
		_bus.hub_requested.emit(0)
		_progression.begin_run()
		_marked = 0
		_bus.apply_command(command[0], command[1])
		check(_progression.dev_landing and not _progression.facts.dev, "%s in the hub: marked since the landing, no run yet" % command[0])
		_progression.begin_run()
		check(_progression.dev_landing, "kept through the run's start from the circle")
		_bus.run_begun.emit(&"crypt", 2)
		check(_progression.facts.dev and _marked == 1, "%s: the run is a dev run, told as it begins" % command[0])
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	_bus.play_requested.emit(0)
	check(not _progression.dev_landing, "a run's start event (a new recording) ends the mark")


## The Y map's teleport is every player's (the owner, 2026-11-19), no dev command: it marks no run, neither the one
## it is made in nor, from the hub, the next.
func test_a_teleport_from_the_map_marks_no_run() -> void:
	_bus.apply_command(&"map_teleport_requested", [0, 1])
	check(not _progression.dev_landing, "none in the hub")
	_bus.run_begun.emit(&"crypt", 2)
	_bus.apply_command(&"map_teleport_requested", [1, 3])
	_boss_down(&"old_broom")
	_bus.dust_taken.emit(0, 15)
	_bus.run_ended.emit(true)
	check_equal(_marked, 0, "nobody is told of a dev run")
	check(_done.has(&"broom"), "its deeds are done: %s" % [_done])
	check_equal(_paid, [[&"run", 15]], "and its Runedust kept")


## A saved run with the mark goes on with it, whatever gave it: one saved before 2026-12-30 may have it from a teleport.
func test_a_saved_run_keeps_its_mark() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	var checkpoint := RunCheckpoint.new()
	_bus.run_checkpoint_asked.emit(checkpoint)
	_bus.hub_requested.emit(0)
	_progression.begin_run()
	_marked = 0
	_bus.run_checkpoint_given.emit(checkpoint)
	check(_progression.facts.dev and _marked == 1, "a dev run still, and the run is told")


## Runedust taken (meta progression MP5b): the save's at once, a change for the save keeper, counted
## for the run's line; kept whatever the run does (a loss's line says it).
func test_runedust_taken_is_the_save_s_at_once_and_in_the_run_s_line() -> void:
	_bus.dust_taken.emit(0, 15)
	check(_paid.is_empty(), "nothing out of a run of rooms (the hub)")
	_bus.run_begun.emit(&"crypt", 2)
	_bus.dust_taken.emit(0, 15)
	_bus.dust_taken.emit(1, 5)
	_bus.dust_taken.emit(1, 0)
	check_equal(_paid, [[&"run", 15], [&"run", 20]], "each pile told as it is taken: the run's total, so none is paid twice")
	_bus.run_ended.emit(false)
	check_equal(_told, [[20, [], []]], "a lost run's line says the Runedust it kept")


func test_a_dev_run_counts_no_runedust() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dust_taken.emit(0, 15)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	_bus.dust_taken.emit(0, 8)
	check_equal(_paid, [[&"run", 15]], "taken before the command it was the save's; after, nothing")
	_bus.run_ended.emit(true)
	check_equal(_told, [[0, [], []]], "a dev run's line says no Runedust")


## A folk freed from its cage in a run (meta progression MP8, `folk_freed`, Run's) is the save's at once
## (`folk_rescued`, for the save keeper), whatever the run then does; never out of a run of rooms, never
## in a dev run (the cage still opens: nothing is kept).
func test_a_folk_freed_is_rescued_at_once_never_in_a_dev_run() -> void:
	var rescued: Array[Array] = []
	_bus.folk_rescued.connect(func(seat: int, folk: StringName) -> void: rescued.append([seat, folk]))
	_bus.folk_freed.emit(0, &"wright", Vector2.ZERO)
	check(rescued.is_empty(), "nothing out of a run of rooms (the hub)")
	_bus.run_begun.emit(&"crypt", 2)
	_bus.folk_freed.emit(1, &"wright", Vector2(4, 5))
	check_equal(rescued, [[1, &"wright"]], "kept at once, by the seat that freed it")
	_bus.run_ended.emit(false)
	check_equal(rescued.size(), 1, "a lost run keeps it: nothing taken back")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	_bus.folk_freed.emit(0, &"scribe", Vector2.ZERO)
	check_equal(rescued.size(), 1, "a dev run rescues nobody")


## The owner's answer 17: a quit run pays what it earned (taken, it is the save's already) and its line
## is told too, with no deeds (checked at a run's end only).
func test_a_quit_run_tells_its_line_as_the_next_start_renews_it() -> void:
	_bus.run_begun.emit(&"crypt", 2)
	_boss_down(&"old_broom")
	_bus.dust_taken.emit(0, 15)
	_progression.begin_run()
	check_equal(_told, [[15, [], []]], "its Runedust, no deeds")
	check(_done.is_empty(), "a quit run does no deeds")
	_progression.begin_run()
	check_equal(_told.size(), 1, "told once: a start with no run unended tells nothing")
	_bus.run_begun.emit(&"crypt", 2)
	_progression.begin_run()
	check_equal(_told.size(), 1, "a quit run that took no Runedust tells nothing")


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
	check(broom != null and broom.shown_name() == "Beat the Old Broom", "Beat the Old Broom is one")
	var bad := _deed(&"bad", [_condition(&"distinct_hats", &"", 1, -1), _condition(RunFacts.ROOMS, &"crypt", 1, -1)])
	check_equal(RunFacts.problems_of(bad).size(), 2, "a fact that is not one and an id on a fact not counted by id are named")


# --- The hub's places (MP6) --------------------------------------------------------------------

## The hub's meta with `runedust` and Full Purse built to `rank`, the ledger's from now; the game's
## registry (content/meta: the Runekeeper's boons) finds the rows.
func _hub(runedust: int, rank: int = 0) -> void:
	_progression.registry = root.get_node("Registry") as RegistryScript
	var meta := RunMeta.new()
	meta.set_runedust(runedust)
	if rank > 0:
		meta.set_rank(&"full_purse", rank)
	_progression.ledger.take(meta)
	_progression.ledger.due = false


## Seat `seat` buys `row` at the Runekeeper (the one place command, applied as at its tick's start).
func _buy(seat: int, row: StringName) -> void:
	_bus.apply_command(&"place_act_requested", [seat, &"runekeeper", row, 0])


func test_a_boon_is_bought_with_the_hub_s_runedust_and_told_for_the_save() -> void:
	var built: Array = []
	var done: Array = []
	_bus.meta_built.connect(func(id: StringName, rank: int) -> void: built.append([id, rank]))
	_bus.place_act_done.connect(func(seat: int, place: StringName, row: StringName, why: String) -> void: done.append([seat, place, row, why]))
	var frames := own(FramesScript.new()) as FramesScript
	_progression.frames = frames
	_hub(25)
	_buy(1, &"full_purse")
	check_equal(built, [[&"full_purse", 1]], "built to rank 1 (meta_built)")
	check_equal(_paid, [[&"runedust", -10]], "its cost paid, a change (currency_changed)")
	check_equal(done, [[1, &"runekeeper", &"full_purse", ""]], "the seat told it was done")
	check_equal([_progression.hub_meta().rank_of(&"full_purse"), _progression.hub_meta().runedust], [1, 15], "the hub's meta has it")
	_progression.step(1.0 / 60.0)
	check_equal(frames.next_run_meta().rank_of(&"full_purse"), 1, "held at the step for the next circle run")


func test_a_purchase_is_refused_when_short_and_nothing_changes() -> void:
	var done: Array = []
	_bus.place_act_done.connect(func(_seat: int, _place: StringName, _row: StringName, why: String) -> void: done.append(why))
	_bus.meta_built.connect(func(_id: StringName, _rank: int) -> void: done.append("built"))
	_hub(9)
	_buy(0, &"full_purse")
	check_equal(done, ["Not enough Runedust"], "refused, and why")
	check(_paid.is_empty(), "nothing paid")
	check_equal([_progression.hub_meta().rank_of(&"full_purse"), _progression.hub_meta().runedust], [0, 9], "the hub's meta as it was")
	check(not _progression.ledger.due, "no change to hold")
	_buy(0, &"no_such_boon")
	check_equal(done.back(), "Nothing to do here", "a row the place has not: refused")


func test_two_seats_buying_the_last_rank_in_one_tick_the_lower_seat_s_first() -> void:
	var done: Array = []
	_bus.place_act_done.connect(func(seat: int, _place: StringName, _row: StringName, why: String) -> void: done.append([seat, why]))
	_hub(100, 2)
	# The frames service applies a tick's commands seat by seat.
	_buy(0, &"full_purse")
	_buy(2, &"full_purse")
	check_equal(done, [[0, ""], [2, "Fully built"]], "seat 0's buys the last rank; seat 2's is refused")
	check_equal(_paid, [[&"runedust", -30]], "paid once")
	check_equal(_progression.hub_meta().runedust, 70, "70 left")


func test_nothing_is_bought_in_a_run_of_rooms() -> void:
	var done: Array = []
	_bus.place_act_done.connect(func(_seat: int, _place: StringName, _row: StringName, why: String) -> void: done.append(why))
	_hub(100)
	_bus.run_begun.emit(&"crypt", 1)
	_buy(0, &"full_purse")
	check_equal(done, ["Only in the hub"], "refused in a run")
	check(_paid.is_empty(), "nothing paid")


func test_the_hub_s_meta_is_told_to_the_view_at_the_start_after_a_change_and_a_restore() -> void:
	var told: Array = []
	_bus.hub_meta_told.connect(func(meta: RunMeta) -> void: told.append(meta.runedust))
	_progression.begin_run()
	_hub(40)
	_progression.step(1.0 / 60.0)
	check_equal(told, [40], "told at the run's first step")
	_progression.step(1.0 / 60.0)
	check_equal(told, [40], "not again while unchanged")
	_buy(0, &"full_purse")
	_progression.step(1.0 / 60.0)
	check_equal(told, [40, 30], "told again after a change")
	_progression.rebuild_derived()
	_progression.step(1.0 / 60.0)
	check_equal(told, [40, 30, 30], "and after a restore")


## A staff behind a deed that lay in a chest is kept at once (`find_kept`); never in a dev run nor out of a run of rooms.
func test_a_find_laid_is_kept_at_once_never_in_a_dev_run() -> void:
	var kept: Array[StringName] = []
	_bus.find_kept.connect(func(id: StringName) -> void: kept.append(id))
	_bus.find_laid.emit(&"favourite_staff")
	check(kept.is_empty(), "nothing out of a run of rooms (the hub)")
	_bus.run_begun.emit(&"crypt", 2)
	_bus.find_laid.emit(&"favourite_staff")
	check_equal(kept, [&"favourite_staff"] as Array[StringName], "kept at once")
	_progression.begin_run()
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	_bus.find_laid.emit(&"favourite_staff")
	check_equal(kept.size(), 1, "a dev run keeps none")


## MP9: a blueprint taken in a run is kept at once (`blueprint_kept`), in the run's line (its finds),
## run won, lost or quit; never in a dev run nor out of a run of rooms.
func test_a_blueprint_taken_is_kept_at_once_never_in_a_dev_run() -> void:
	var kept: Array[Array] = []
	_bus.blueprint_kept.connect(func(seat: int, id: StringName) -> void: kept.append([seat, id]))
	_bus.blueprint_taken.emit(0, &"frost")
	check(kept.is_empty(), "nothing out of a run of rooms (the hub)")
	_bus.run_begun.emit(&"crypt", 2)
	_bus.blueprint_taken.emit(1, &"frost")
	_bus.blueprint_taken.emit(0, &"penta")
	check_equal(kept, [[1, &"frost"], [0, &"penta"]], "kept at once, by the seat that took it")
	_bus.run_ended.emit(false)
	check_equal(_told.back(), [0, [], [&"frost", &"penta"]], "a lost run keeps them: its line's finds")
	_progression.begin_run()
	_bus.run_begun.emit(&"crypt", 1)
	_bus.blueprint_taken.emit(0, &"spray")
	_progression.begin_run()
	check_equal(_told.back(), [0, [], [&"spray"]], "a quit run tells its finds too")
	_progression.begin_run()
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	_bus.blueprint_taken.emit(0, &"beam")
	check_equal(kept.size(), 3, "a dev run keeps none")


## MP9: the deed fact `distinct_builds` (the plan's "every seat on a different starter build"): 1 when
## two or more seats began, each on its own build; the seats' picks heard in the hub are kept through
## the run's start from the circle.
func test_the_seats_builds_are_counted_once_a_run() -> void:
	var facts := RunFacts.new()
	facts.begin(2, 0)
	facts.builds_began([&"warden", &"striker"] as Array[StringName])
	check_equal(facts.value(RunFacts.DISTINCT_BUILDS), 1, "two seats, two builds")
	facts.builds_began([&"warden", &"warden"] as Array[StringName])
	check_equal(facts.value(RunFacts.DISTINCT_BUILDS), 1, "counted once a run")
	for list: Array in [[&"warden", &"warden"], [&"warden"], [], [&"warden", &""]]:
		var builds: Array[StringName] = []
		builds.assign(list)
		var other := RunFacts.new()
		other.begin(builds.size(), 0)
		other.builds_began(builds)
		check_equal(other.value(RunFacts.DISTINCT_BUILDS), 0, "%s: not each its own" % [builds])
	var idle := RunFacts.new()
	idle.builds_began([&"a", &"b"] as Array[StringName])
	check(not idle.builds_counted, "nothing out of a run")
	_bus.starter_picked.emit(1, &"striker")
	check_equal(_progression.picks, [&"", &"striker", &"", &""] as Array[StringName], "a seat's pick heard in the hub")
	check(ProgressionScript.RUN_KEEPS.has(&"picks"), "kept through the run's start from the circle")


## An actor table in which seat `seat`'s wizard is actor `100 + seat`, for the hits a seat takes.
class SeatActors extends "res://core/actors/actors.gd":
	func home_of_seat(seat: int) -> int:
		return 100 + seat if seat >= 0 and seat < 4 else NONE


## A boss of enemy id `id` downed in room `room`'s fight, as Combat tells it.
func _boss_down_in(id: StringName, room: int) -> void:
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.id = id
	body.data.boss = true
	body.home_room = room
	_bus.enemy_died.emit(0, body, Vector2.ZERO, 0)
	body.free()


## MP13b (the owner's "No damage vs boss"): `bosses_unhurt` counts a boss downed in a fight in which no
## seat's wizard took a hit (from its room's fight begun to its clear); a hit in another fight, a body
## a seat does not own or a hit before the fight began leaves it unhurt; the deed Brittle Staff names
## reads it.
func test_a_boss_downed_with_no_wizard_hit_in_its_fight_is_unhurt() -> void:
	_progression.actors = own(SeatActors.new()) as Node
	_bus.run_begun.emit(&"crypt", 2)
	_bus.actor_hurt.emit(101, 5.0, Vector2.ZERO, 0, &"shot")
	_bus.room_fight_begun.emit(3, PackedInt32Array([0, 1]))
	_bus.actor_hurt.emit(7, 5.0, Vector2.ZERO, 0, &"shot")
	_bus.room_fight_begun.emit(4, PackedInt32Array([0]))
	_bus.room_cleared.emit(&"r4", 4)
	_boss_down_in(&"old_broom", 3)
	check_equal(_progression.facts.value(RunFacts.BOSSES_UNHURT, &"old_broom"), 1, "a wizard's hit before its fight, a foe's hit in it, another room's fight: unhurt")
	_bus.room_fight_begun.emit(5, PackedInt32Array([0]))
	_bus.actor_hurt.emit(100, 2.0, Vector2.ZERO, 0, &"swing")
	_boss_down_in(&"old_broom", 5)
	check_equal(_progression.facts.value(RunFacts.BOSSES_DOWN, &"old_broom"), 2, "both downed")
	check_equal(_progression.facts.value(RunFacts.BOSSES_UNHURT, &"old_broom"), 1, "the second's fight hurt a wizard: not unhurt")
	_boss_down_in(&"old_broom", -1)
	check_equal(_progression.facts.value(RunFacts.BOSSES_UNHURT, &"old_broom"), 1, "a boss of no room's fight: never unhurt")
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var deed: DeedRule = registry.get_resource(RegistryScript.META_FOLDER, &"old_broom_flawless") as DeedRule
	var facts := RunFacts.new()
	facts.begin(1, 0)
	facts.fight_begun(2)
	facts.seat_hurt()
	facts.boss_down(&"old_broom", 2)
	facts.finish(true)
	check(deed != null and not facts.meets(deed), "hurt in its fight: Brittle Staff's deed not done")
	facts = RunFacts.new()
	facts.begin(1, 0)
	facts.seat_hurt()
	facts.fight_begun(2)
	facts.boss_down(&"old_broom", 2)
	facts.finish(false)
	check(deed != null and facts.meets(deed), "unhurt in its fight, the run lost after: done")


## A guest whose own save has woken the run's last foe says so in the hub (`waking_told_requested`).
func test_a_guest_wakes_the_last_foe_for_the_party_while_it_is_there() -> void:
	var frames := own(FramesScript.new()) as FramesScript
	_progression.frames = frames
	_hub(0)
	_bus.apply_command(&"waking_told_requested", [2])
	_bus.apply_command(&"waking_told_requested", [2])
	check_equal(_progression.hub_meta().waking, 0b0100, "its seat")
	_progression.step(1.0 / 60.0)
	check_equal(frames.next_run_meta().waking, 0b0100, "held for the run from the circle")
	_bus.seat_left.emit(2)
	_progression.step(1.0 / 60.0)
	check_equal(frames.next_run_meta().waking, 0, "gone with it")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.apply_command(&"waking_told_requested", [1])
	check_equal(_progression.hub_meta().waking, 0, "a run keeps what it began with")
	_progression.ledger.changing(null).waking = 0b0110
	_bus.seat_left.emit(2)
	_progression.step(1.0 / 60.0)
	check_equal(frames.next_run_meta().waking, 0b0010, "who leaves in the middle of a run does not wake him for the next party")


## A foe of enemy id `id` that leaves `heartwood`, downed at `at`.
func _heartwood_boss(id: StringName, heartwood: int, at: Vector2 = Vector2.ZERO) -> void:
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.id = id
	body.data.boss = true
	body.data.heartwood = heartwood
	_bus.enemy_died.emit(0, body, at, 0)
	body.free()


## Kept staffs KS5: a boss the save had beaten before leaves its Heartwood, once a run; the first time it leaves none; a
## dev run tells nothing; the run's line says what it left.
func test_a_boss_beaten_before_leaves_heartwood_once_a_run() -> void:
	var beaten: Array = []
	var line: Array = []
	_bus.boss_beaten.connect(func(_run_seed: int, boss: StringName, before: int, heartwood: int, at: Vector2) -> void: beaten.append([boss, before, heartwood, at]))
	_bus.meta_told.connect(func(_dust: int, _deeds: Array[StringName], _finds: Array[StringName], heartwood: int) -> void: line.append(heartwood))
	var sim: Sim = Sim.found(_progression)
	var was: RunMeta = sim.meta
	sim.meta = RunMeta.new()
	sim.meta.set_beaten(&"old_broom", 2)
	_heartwood_boss(&"old_broom", 10)
	check_equal(beaten, [], "nothing out of a run of rooms")
	_bus.run_begun.emit(&"chambers", 2)
	_heartwood_boss(&"old_broom", 10, Vector2(40.0, 20.0))
	_heartwood_boss(&"old_broom", 10)
	_heartwood_boss(&"castaway", 20)
	var facts := RunFacts.new()
	var made := RunCheckpoint.new()
	check_equal([made.keep(&"facts", _progression.facts), made.give_back(&"facts", facts), facts.heartwood], ["", "", 10], "a saved run keeps what was left")
	check_equal(beaten, [[&"old_broom", 2, 10, Vector2(40.0, 20.0)], [&"castaway", 0, 0, Vector2.ZERO]], "the one beaten before pays, once; the other from the next run on")
	_bus.run_ended.emit(false)
	check_equal(line, [10], "a lost run's line too")
	_progression.begin_run()
	beaten.clear()
	_bus.run_begun.emit(&"chambers", 1)
	_bus.dev_give_requested.emit(0, &"card", &"fire", 1)
	_heartwood_boss(&"old_broom", 10)
	check_equal(beaten, [], "a dev run keeps nothing")
	sim.meta = was


## What the bosses of a whole won run leave is the plan's (docs/milestones/kept-staffs.md).
func test_the_content_s_heartwood() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var total: int = 0
	for folder: StringName in EnemyBase.FOLDERS:
		for data: Resource in registry.get_all(folder):
			if data is EnemyBase and (data as EnemyBase).heartwood > 0:
				check((data as EnemyBase).boss, "%s is a boss" % (data as EnemyBase).id)
				total += (data as EnemyBase).heartwood
	check_equal(total, 250, "a whole run")
