extends "res://tests/support/suite.gd"
## The boss of a benchmark's row at one of its phases (bench/boss_stand.gd; the owner, 2026-12-28): it plays the phase
## at its full pace while it is measured, and a row that saw anything else says so.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const BossStandScript := preload("res://bench/boss_stand.gd")
const RunnerScript := preload("res://bench/play_frames_runner.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const CHANGE: float = 0.5

var fx: Fixture
var boss: Actor
var stand: BossStandScript


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(Vector2(150.0, 0.0))
	var data := ImpData.duplicate() as EnemyBase
	data.id = &"test_boss"
	data.boss = true
	var last := EnemyPhase.new()
	last.health_below = 0.5
	last.transition = CHANGE
	# (Stats of the phase's own, which would take the body's place if they came later.)
	last.stats = ActorStats.new()
	data.phases = [last] as Array[EnemyPhase]
	boss = fx.imp(Vector2.ZERO, data)
	stand = BossStandScript.new()


func after_each() -> void:
	fx.free_all()


func _watch(frames: int) -> void:
	for i in frames:
		fx.run(boss, 1)
		stand.watch()


func test_a_boss_stands_in_its_phase_and_no_ice_slows_it() -> void:
	check_equal(stand.stand([boss, fx.players[0]] as Array[Node], "row", 0), 1, "the one body with phases")
	check_equal(boss.phases.current, 0, "in the phase asked for")
	check_equal(stand.changes_for, CHANGE, "the change into it, which the row waits out")
	check(is_equal_approx(boss.health.health, boss.health.max_health * 0.5), "with the phase's share of its health")
	fx.run(boss, ceili(CHANGE / Fixture.STEP) + 1)
	fx.combat.apply_status(fx.players[0].id, boss, fx.combat.CHILL, 5.0, 0.5)
	fx.combat.hit(fx.players[0].id, boss, 500.0)
	_watch(10)
	check_equal(stand.pace(), 1.0, "at its full pace")
	fx.combat.daze(boss, 5.0, 1.0)
	_watch(10)
	check_equal(stand.pace(), 1.0, "a daze is its own attack's doing, not a slowing")
	check_equal(Array(stand.problems()), [], "the row measures what its name says")


func test_a_row_that_measured_less_says_so() -> void:
	check_equal(stand.stand([] as Array[Node], "row", 0), 0, "no boss")
	check_equal(stand.problems().size(), 1, "and none was seen")
	stand.stand([boss] as Array[Node], "row", 0)
	_watch(2)
	check(stand.problems()[0].contains("change of phase"), "measured in its change: %s" % [stand.problems()])
	stand = BossStandScript.new()
	fx.run(boss, ceili(CHANGE / Fixture.STEP) + 1)
	stand.stand([boss] as Array[Node], "row", 0)
	fx.run(boss, ceili(CHANGE / Fixture.STEP) + 1)
	boss.stats.resist[fx.combat.ST_CHILL] = 0.0
	fx.combat.apply_status(fx.players[0].id, boss, fx.combat.CHILL, 5.0, 0.5)
	_watch(2)
	check(stand.problems()[0].contains("slowed"), "held up: %s" % [stand.problems()])
	boss.phases.current = 1
	stand.watch()
	check(stand.problems()[0].contains("not in phase"), "out of its phase: %s" % [stand.problems()])


func test_every_row_at_a_boss_names_a_phase_it_has() -> void:
	var found: int = 0
	for row: Dictionary in RunnerScript.play_rows():
		if row.has("boss_phase"):
			found += 1
			check(int(row["boss_phase"]) >= 0, "%s" % row["label"])
	check(found == 12, "the bosses' rows: %d" % found)
