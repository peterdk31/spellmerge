extends "res://tests/support/suite.gd"
## The boss that meets the party where the last one fell (`LastFoe`, `RunDefinition.last_foe`; docs/milestones/wizard-boss.md),
## by the wizard's trial on the real autoloads: the Favourite's fall wins nothing and opens no ending, everybody gets up
## and he stands; the run is lost with everybody down before he falls and won once he has, by way of the farewell (the ending
## from `EndingBeats.FAREWELL`), which a seat may skip; a snapshot restores it.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"wizard_trial"
const FOE: StringName = &"wizard"

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var decided: Array[bool] = []
var ended: Array[bool] = []
var called: Array[StringName] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	decided.clear()
	ended.clear()
	called.clear()
	events.last_foe_called.connect(_on_called)
	events.run_outcome_decided.connect(_on_decided)
	events.run_ended.connect(_on_ended)


func after_each() -> void:
	events.run_outcome_decided.disconnect(_on_decided)
	events.run_ended.disconnect(_on_ended)
	events.last_foe_called.disconnect(_on_called)
	# A run won asks for the hub: it stands before it is stopped, as the run is.
	await commands_applied()
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.call(&"leave", seat)
	await commands_applied()
	tick.begin_run()


func _on_decided(victory: bool) -> void:
	decided.append(victory)


func _on_called(who: StringName) -> void:
	called.append(who)


func _on_ended(victory: bool) -> void:
	ended.append(victory)


## The trial with `players` seats, the Favourite just fallen.
func _play(players: int) -> void:
	flow.run_id_to_play = TRIAL
	for seat in players:
		input.call(&"add_virtual_device", seat)
	events.play_requested.emit(0)
	_run_until(func() -> bool: return flow.get_wizard(players - 1) != null, 60)
	_run_until(func() -> bool: return flow.fallen_boss.stands, 600)
	events.crumble_requested.emit((flow.fallen_boss.boss as Actor).id)
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.COMES, 600)


func _run_until(done: Callable, ticks: int) -> void:
	for at in ticks:
		if done.call():
			return
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _down(seat: int) -> void:
	var health: Health = _wizard(seat).health
	# Just stood up, it is protected for a moment.
	_run_until(func() -> bool: return health.take(health.health + 1000.0, -1), 300)
	check(_wizard(seat).is_downed(), "P%d is down" % (seat + 1))


func _stands() -> bool:
	if flow.boss_intro.opened:
		flow.boss_intro.close(Sim.found(flow))
	return flow.last_foe.stage == LastFoe.Stage.FIGHTS and not (flow.last_foe.body as Actor).is_spawning()


func test_he_comes_where_the_last_one_fell_and_everybody_gets_up() -> void:
	_play(2)
	_down(0)
	check(_wizard(0).is_down(), "one is down as the Favourite falls")
	check(not flow.ending.opened, "no ending")
	var left: int = 0
	for slot in flow.projectiles.get(&"_high"):
		left += int(flow.projectiles.is_alive(slot))
	check_equal(left, 0, "what the other had in the air is gone with it")
	check_equal(decided, [] as Array[bool], "and nothing won")
	check_equal(called, [FOE] as Array[StringName], "he is called in, once, and the run's rows say so")
	check_equal((root.get_node("Run").get(&"tally") as RunTally).last_foe, FOE, "in its tally")
	_run_until(_stands, 600)
	var foe := flow.last_foe.body as Actor
	check(foe != null and foe.data.id == FOE, "he stands")
	check(foe.place().distance_to(flow.last_foe.at) < 48.0, "where the other fell (%s, %s)" % [foe.place(), flow.last_foe.at])
	check(not _wizard(0).is_down(), "everybody is on their feet")
	check_equal(_wizard(0).health.health, _wizard(0).health.max_health, "whole")
	var deep: float = (load("res://content/runs/wizard_trial.tres") as RunDefinition).scaling.room_scale(0, 0, 2)
	check(is_equal_approx(foe.health.max_health, foe.data.max_health * (1.0 + foe.data.health_per_player) * deep), "his health is for two, as deep in a run: %s" % foe.health.max_health)


## Everybody down while he is on his way: they get up for him, however long after the fall it was.
func test_nobody_loses_the_run_before_he_stands() -> void:
	_play(1)
	_down(0)
	_run_until(_stands, 900)
	check_equal(flow.last_foe.stage, LastFoe.Stage.FIGHTS, "he stands")
	check_equal(decided, [] as Array[bool], "nothing was lost")
	check(not _wizard(0).is_down(), "on their feet")
	_run_until(func() -> bool: return not decided.is_empty(), 240)
	check_equal(decided, [] as Array[bool], "nor is it lost afterwards")


## The trial's own bosses fall by themselves (`FallenBoss`), he does not: he came in by an entrance, as they do.
func test_he_is_there_to_be_fought() -> void:
	_play(1)
	_run_until(_stands, 900)
	var foe := flow.last_foe.body as Actor
	for i in 180:
		tick.run(DT)
	check(foe.health.health > foe.health.max_health * 0.95, "nothing brought him down: %s of %s" % [foe.health.health, foe.health.max_health])


## He takes his time to come in. Whoever goes down by their own spell meanwhile has lost nothing yet.
func test_nobody_loses_the_run_while_he_comes_in() -> void:
	_play(1)
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS, 600)
	var foe := flow.last_foe.body as Actor
	check(foe.is_spawning() and not foe.spawn_waits, "he comes in, and waits for nobody")
	check(flow.last_foe.is_safe(), "nobody can lose the run")
	var before: Vector2 = foe.place()
	for i in 60:
		tick.run(DT)
	check_equal(foe.place(), before, "he stays where he takes up the staff")
	_run_until(_stands, 600)
	check(not flow.last_foe.is_safe(), "now it can be lost")


func test_a_snapshot_as_he_comes_in_plays_on_the_same() -> void:
	_play(1)
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS, 600)
	for i in 60:
		tick.run(DT)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var first: Array[int] = _hashes(20)
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
	check((flow.last_foe.body as Actor).is_spawning(), "still coming in")
	check_equal(_hashes(20), first, "the same state at every tick")


func test_who_goes_down_as_he_comes_in_loses_once_he_stands() -> void:
	_play(1)
	_run_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS, 600)
	_down(0)
	check(flow.last_foe.is_safe() and not flow.is_restarting(), "not while he comes in")
	_run_until(_stands, 600)
	_run_until(func() -> bool: return not decided.is_empty(), 900)
	check_equal(decided, [false] as Array[bool], "lost, and nobody lies there for ever")


func test_the_run_is_lost_to_him() -> void:
	_play(1)
	_run_until(_stands, 600)
	_down(0)
	_run_until(func() -> bool: return not decided.is_empty(), 900)
	check(flow.last_foe.stage != LastFoe.Stage.FELL, "he did not fall")
	check_equal(decided, [false] as Array[bool], "lost")
	var foe := flow.last_foe.body as Actor
	foe.health.take(foe.health.health + 1000.0, 0)
	_run_until(func() -> bool: return not ended.is_empty(), 900)
	check_equal(decided, [false] as Array[bool], "and not won by what strikes him as they leave")
	check_equal(ended, [false] as Array[bool], "the party goes home, lost")


func test_the_run_is_won_as_he_falls_whoever_is_down() -> void:
	_play(1)
	_run_until(_stands, 600)
	var foe := flow.last_foe.body as Actor
	events.crumble_requested.emit(foe.id)
	_run_until(func() -> bool: return flow.last_foe.is_beaten(), 600)
	check(flow.last_foe.is_beaten(), "he fell")
	check(ended.is_empty(), "the run goes on")
	check(flow.last_foe.falls > foe_burial_seconds(), "until his end was seen: %s s" % flow.last_foe.falls)
	var facts := root.get_node("Progression").get(&"facts") as RunFacts
	check_equal(facts.value(RunFacts.BOSSES_DOWN, FOE), 1, "and it is counted before it ends, for the deed")
	check_equal(decided, [true] as Array[bool], "won")
	_down(0)
	check(not (flow.call(&"_can_be_lost") as bool), "lost no more")
	_run_until(func() -> bool: return flow.ending.opened, 900)
	check(flow.ending.opened and flow.ending.farewell, "the farewell")
	check_equal(EndingBeats.beat_at(flow.ending.seconds(TickScript.rate)), EndingBeats.FAREWELL, "from its own first beat")
	tick.run(DT)
	check(tick.sim.stopped_for(EndingHold.STOP), "the game stands at once")
	var left: float = EndingBeats.whole() - EndingBeats.start_of(EndingBeats.FAREWELL)
	_run_until(func() -> bool: return not flow.ending.opened, ceili(left / DT) + 5)
	check(not flow.ending.opened and flow.departure.won, "over by itself, on the way home")
	_run_until(func() -> bool: return not ended.is_empty(), 900)
	check_equal(ended, [true] as Array[bool], "the party goes home, won")
	check_equal(decided, [true] as Array[bool], "told once")


func foe_burial_seconds() -> float:
	return (load("res://content/bosses/wizard/wizard.tres") as EnemyBase).burial.seconds


func _to_the_farewell() -> void:
	_run_until(_stands, 600)
	events.crumble_requested.emit((flow.last_foe.body as Actor).id)
	_run_until(func() -> bool: return flow.ending.opened, 900)
	_run_until(func() -> bool: return tick.sim.stopped_for(EndingHold.STOP), 5)


func test_whoever_did_the_most_goes_last() -> void:
	_play(2)
	_run_until(_stands, 600)
	((root.get_node("Run") as Node).get(&"tally") as RunTally).add(1, RunTally.Stat.DEALT, 100000.0)
	events.crumble_requested.emit((flow.last_foe.body as Actor).id)
	_run_until(func() -> bool: return flow.ending.opened, 900)
	check_equal(flow.ending.best, PackedInt32Array([1, 0]), "asked of the run's tally")
	check_equal(flow.ending.seat, 1, "the second dealt more")


func test_a_seat_skips_the_farewell() -> void:
	_play(2)
	_to_the_farewell()
	events.apply_command(&"ending_skip_requested", [1])
	check(not flow.ending.opened and not flow.ending.farewell, "nothing of it is left")
	check(flow.departure.is_under_way() and flow.departure.won and not tick.sim.is_stopped(), "home, won")
	_run_until(func() -> bool: return not ended.is_empty(), 900)
	check_equal(ended, [true] as Array[bool], "once: it does not open again on the way")


func test_a_snapshot_in_the_farewell_goes_on_with_it() -> void:
	_play(2)
	_to_the_farewell()
	for i in 100:
		tick.run(DT)
	var at: int = flow.ending.ticks
	var shot := Snapshot.take(tick.state_areas(), root)
	check_equal(shot.problems, PackedStringArray(), "taken")
	events.apply_command(&"ending_skip_requested", [0])
	var told: Array[Array] = []
	var hear := func(_seat: int, _at: Vector2, ticks: int, fresh: bool, farewell: bool) -> void: told.append([ticks, fresh, farewell])
	events.ending_opened.connect(hear)
	check_equal(shot.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	events.ending_opened.disconnect(hear)
	check(told.has([at, false, true]), "told as it stands: %s" % [told])
	check(flow.ending.farewell and tick.sim.stopped_for(EndingHold.STOP), "the game standing for it")
	tick.run(DT)
	check_equal(flow.ending.ticks, at + 1, "and it goes on")


func test_leaving_for_the_menu_after_he_fell_keeps_the_win() -> void:
	_play(1)
	_run_until(_stands, 600)
	events.crumble_requested.emit((flow.last_foe.body as Actor).id)
	_run_until(func() -> bool: return flow.last_foe.is_beaten(), 600)
	var reached: Array[bool] = []
	var hear := func(victory: bool) -> void: reached.append(victory)
	events.run_outcome_reached.connect(hear)
	flow.call(&"_on_main_menu_requested", 0)
	events.run_outcome_reached.disconnect(hear)
	check_equal(reached, [true] as Array[bool], "won")


## In his first big pattern: his health waits, the staff is planted, the order stands still, nobody may be helped up.
func test_a_snapshot_in_a_big_pattern_plays_on_the_same() -> void:
	_play(2)
	_run_until(_stands, 600)
	var foe := flow.last_foe.body as Actor
	foe.health.take(foe.health.max_health * 0.5, 0)
	_run_until(func() -> bool: return foe.health.waiting, 600)
	check(foe.health.waiting, "his health waits")
	for i in 90:
		tick.run(DT)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var first: Array[int] = _hashes(40)
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
	check((flow.last_foe.body as Actor).health.waiting, "it waits still")
	check_equal(_hashes(40), first, "the same state at every tick")


func _hashes(ticks: int) -> Array[int]:
	var found: Array[int] = []
	for i in ticks:
		tick.run(DT)
		found.append(hash(SimHash.areas(tick.state_areas(), StateWalk.new())))
	return found


func test_a_snapshot_before_he_comes_brings_him_on_the_same_tick() -> void:
	_play(1)
	for i in 30:
		tick.run(DT)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var first: int = _ticks_until_he_stands()
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
	check_equal(flow.last_foe.stage, LastFoe.Stage.COMES, "he is still to come")
	check_equal(_ticks_until_he_stands(), first, "on the same tick")


func _ticks_until_he_stands() -> int:
	for at in 600:
		if flow.last_foe.stage == LastFoe.Stage.FIGHTS:
			return at
		tick.run(DT)
	return -1
