extends "res://tests/support/suite.gd"
## The tick rate as a run's rule (`SessionRules.sim_rate`, the owner's trial of 2026-12-14): 60 by
## default, 30 allowed and nothing else; the Tick takes it at a run's start (`Tick.take_rate`: DT and
## the engine's physics steps) and reads every count of ticks tuned at 60 at the run's rate
## (`Tick.at_rate`); a replay's header carries it; `--sim-rate=N` and the saved switch choose it
## (`SimRateSetting`). The game played at 30 is checked by the determinism, snapshot and replay
## suites run with `SPELLMERGE_SIM_RATE=30` (tests/support/suite.gd).

const TickScript := preload("res://core/sim/tick.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const EventsScript := preload("res://core/events/events.gd")


func after_each() -> void:
	TickScript.take_rate(TickScript.TUNED_RATE)


func test_sixty_is_the_default_and_counts_stay_as_tuned() -> void:
	check_equal(SessionRules.defaults().sim_rate, 60, "60 ticks a second by default")
	check_equal(SessionRules.SIM_RATES[0], 60, "the default first")
	TickScript.take_rate(60)
	check_equal(TickScript.DT, 1.0 / 60.0, "DT 1/60")
	for ticks: int in [1, 2, 3, 6, 12, 60, 180]:
		check_equal(TickScript.at_rate(ticks), ticks, "%d ticks at 60 stay %d" % [ticks, ticks])


func test_at_thirty_a_count_is_the_same_seconds() -> void:
	TickScript.take_rate(60)
	check(TickScript.take_rate(30), "the rate changed")
	check_equal(TickScript.rate, 30, "30 ticks a second")
	check_equal(TickScript.DT, 1.0 / 30.0, "DT 1/30")
	check_equal(TickScript.at_rate(180), 90, "3 s")
	check_equal(TickScript.at_rate(60), 30, "1 s")
	check_equal(TickScript.at_rate(12), 6, "0.2 s")
	check_equal(TickScript.at_rate(6), 3, "0.1 s")
	check_equal(TickScript.at_rate(3), 2, "a half tick rounds up")
	check_equal(TickScript.at_rate(1), 1, "never below a tick")
	check_equal(SpellLimits.zap_every(), 1, "a zap shot looks every step, as often a second as at 60")
	check_equal(Departure.ticks_to(Departure.To.RUN), 36, "a departure to a run: 1.2 s")
	check_equal(PieceLaying.unlay_ticks(), 90, "a piece out of reach waits 3 s")
	check_equal(NetDelay.tick_ms(), 1000.0 / 30.0, "a tick's milliseconds")
	check(not TickScript.take_rate(30), "the same rate again changes nothing")


func test_a_rate_not_allowed_is_the_default() -> void:
	TickScript.take_rate(30)
	TickScript.take_rate(45)
	check_equal(TickScript.rate, 60, "45 is not a rate: 60")


## The engine's physics steps follow a run's rate by the same ratio, where the Tick paces the engine
## (the game's; the unit host's tests count frames and keep theirs).
func test_the_engine_follows_where_the_tick_paces_it() -> void:
	var engine_rate: int = Engine.physics_ticks_per_second
	TickScript.take_rate(60)
	TickScript.take_rate(30, true)
	check_equal(Engine.physics_ticks_per_second, engine_rate, "not paced under the unit host")
	TickScript.take_rate(60)
	TickScript.paces_engine = true
	TickScript.take_rate(30, true)
	check_equal(Engine.physics_ticks_per_second, maxi(1, roundi(engine_rate / 2.0)), "half the steps at 30")
	TickScript.take_rate(60, true)
	check_equal(Engine.physics_ticks_per_second, engine_rate, "and back")
	TickScript.paces_engine = false
	Engine.physics_ticks_per_second = engine_rate


func test_the_rule_is_carried_and_held_to_its_rates() -> void:
	var rules := SessionRules.new()
	rules.sim_rate = 30
	var bytes := PackedByteArray()
	rules.encode_into(bytes)
	var back := SessionRules.new()
	check_equal(back.decode_at(bytes, 0), "", "30 read back")
	check_equal(back.sim_rate, 30, "the rate carried")
	rules.sim_rate = 45
	bytes.clear()
	rules.encode_into(bytes)
	var refused := SessionRules.new()
	check_equal(refused.decode_at(bytes, 0), "sim rate 45", "a rate between is refused")
	check_equal(refused.sim_rate, 60, "and nothing changed")


func test_a_replay_carries_its_rate() -> void:
	var replay := Replay.new()
	replay.rules.sim_rate = 30
	var back := Replay.new()
	check_equal(back.decode(replay.to_bytes()), "", "the replay read back")
	check_equal(back.rules.sim_rate, 30, "at 30 ticks a second")


func test_the_argument_wins_over_the_saved_switch() -> void:
	check_equal(SimRateSetting.rate_of(false), 60, "off: 60")
	check_equal(SimRateSetting.rate_of(true), 30, "on: 30")
	check_equal(SimRateSetting.chosen(PackedStringArray(), 30), 30, "no argument: the saved")
	check_equal(SimRateSetting.chosen(PackedStringArray(["--sim-rate=30"]), 60), 30, "--sim-rate=30")
	check_equal(SimRateSetting.chosen(PackedStringArray(["--sim-rate=60"]), 30), 60, "--sim-rate=60")
	check_equal(SimRateSetting.chosen(PackedStringArray(["--sim-rate=30", "--sim-rate=60"]), 60), 60, "the last wins")
	check_equal(SimRateSetting.chosen(PackedStringArray(["--sim-rate=45"]), 60), 60, "a rate not allowed: none asked")


## The switch flipped in the menu (`sim_rate_changed`) is this machine's rule for the next runs.
func test_the_switch_is_the_next_runs_rule() -> void:
	var frames: FramesScript = FramesScript.new()
	frames.events = EventsScript.new()
	root.add_child(frames)
	frames.events.sim_rate_changed.emit(true)
	check_equal(SessionRules.machine().sim_rate, 30, "this machine's rule")
	check_equal(frames.next_run_rules().sim_rate, 30, "the next run takes it")
	frames.events.sim_rate_changed.emit(false)
	check_equal(frames.next_run_rules().sim_rate, 60, "and back")
	frames.free()


## A run started with the rule at 30 plays at 30 (the game's Tick), and the next at 60 again.
func test_a_run_takes_its_rate_at_its_start() -> void:
	var tick: TickScript = root.get_node(^"Tick") as TickScript
	SessionRules.machine().sim_rate = 30
	tick.begin_run()
	check_equal(TickScript.rate, 30, "the run plays at 30")
	check_equal(TickScript.DT, 1.0 / 30.0, "a tick 1/30 s")
	check_equal(tick.sim.rules.sim_rate, 30, "the run's rule")
	SessionRules.machine().sim_rate = 60
	tick.begin_run()
	check_equal(TickScript.rate, 60, "the next at 60")
	# A snapshot restored at another rate: its rules say, and the next physics step follows.
	tick.sim.rules.sim_rate = 30
	tick.step_physics()
	check_equal(TickScript.rate, 30, "the rate follows the run's rules")


## A step's budgets of work (zaps, pulls, shots fired, hit tests) keep the same work a second: at 30
## each step allows twice as much (`Tick.per_step`); 0 (none, or no limit) stays.
func test_a_steps_budgets_keep_their_work_a_second() -> void:
	TickScript.take_rate(60)
	check_equal(TickScript.per_step(32), 32, "at 60 as tuned")
	TickScript.take_rate(30)
	check_equal(TickScript.per_step(32), 64, "twice a step at 30")
	check_equal(TickScript.per_step(0), 0, "none stays none")
	check_equal(SpellLimits.max_zaps_per_step(), SpellLimits.MAX_ZAPS_PER_STEP * 2, "the zaps a step")
	check_equal(SpellLimits.max_pulls_per_step(), SpellLimits.MAX_PULLS_PER_STEP * 2, "the pulls a step")
	var tick: TickScript = root.get_node(^"Tick") as TickScript
	SessionRules.machine().sim_rate = 30
	tick.begin_run()
	check_equal(root.get_node(^"Spells").get(&"fire_shots_per_step"), SessionRules.machine().fire_shots * 2, "a trigger's shots a step")
	check_equal(root.get_node(^"Projectiles").get(&"work_per_step"), SessionRules.machine().hit_work * 2, "the hit tests a step")
	SessionRules.machine().sim_rate = 60
	tick.begin_run()
	check_equal(root.get_node(^"Spells").get(&"fire_shots_per_step"), SessionRules.machine().fire_shots, "and as tuned at 60")
