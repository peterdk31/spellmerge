extends "res://tests/support/suite.gd"
## A machine comes into a run under way (docs/milestones/online-runs.md, step 4), on the real game
## (tests/support/into_run.gd): in a fight with players far apart, while a boss is introduced, while a run's world waits
## for its screens, and in a run that then ends and begins another. Whatever stands on the host stands there too, and
## every tick after is the host's.
# unit-test-heavy

const IntoRun := preload("res://tests/support/into_run.gd")

var _run: IntoRun


func before_each() -> void:
	_run = IntoRun.new(tree)
	await _run.fresh()


func after_each() -> void:
	SessionRules.machine().boss_intros = SessionRules.defaults().boss_intros
	SessionRules.machine().screen_waits = SessionRules.defaults().screen_waits
	await _run.fresh()
	_run.node("Tick").set_physics_process(true)


func _comes_in(at_there: Callable = Callable()) -> void:
	check_equal(_run.problems, PackedStringArray(), "the host's run")
	if _run.problems.is_empty():
		check_equal(await _run.come_in(at_there), "", "every tick is the host's")


func test_into_a_world_with_players_far_apart() -> void:
	_run.seat(3)
	var flow: Node = _run.node("Flow")
	EventBus.of(root).play_requested.emit(0)
	_run.play(30)
	var world: BiomeWorld = flow.get(&"biome") as BiomeWorld
	check(world != null, "a run in a world")
	if world == null:
		return
	# One stays, the others are elsewhere: three parts of the world in play.
	for seat: int in [1, 2]:
		(flow.call(&"get_wizard", seat) as Actor).set_local_place(world.room_rect(seat * 2).get_center())
	_run.play(180)
	_run.offer_run(300)
	await _comes_in()


func test_while_a_boss_is_introduced() -> void:
	SessionRules.machine().boss_intros = 1
	_run.seat(2)
	var flow: Node = _run.node("Flow")
	flow.set(&"run_id_to_play", &"wizard_trial")
	EventBus.of(root).play_requested.emit(0)
	if not _run.play_until(func() -> bool: return (flow.get(&"boss_intro") as BossIntroHold).opened, "the boss's intro"):
		check_equal(_run.problems, PackedStringArray(), "the host's run")
		return
	_run.offer_run(120)
	await _comes_in(func() -> void: check((_run.node("Flow").get(&"boss_intro") as BossIntroHold).opened, "the intro is open there too"))


func test_while_a_run_s_world_waits_for_its_screens() -> void:
	SessionRules.machine().screen_waits = 1
	_run.seat(2)
	var flow: Node = _run.node("Flow")
	EventBus.of(root).play_requested.emit(0)
	if not _run.play_until(func() -> bool: return (flow.get(&"screen_wait") as ScreenWait).waiting, "the wait"):
		check_equal(_run.problems, PackedStringArray(), "the host's run")
		return
	_run.offer_run(60)
	check((flow.get(&"screen_wait") as ScreenWait).waiting, "it still waits")
	EventBus.of(root).world_shown_requested.emit(0)
	_run.more(120)
	check(not (flow.get(&"screen_wait") as ScreenWait).waiting, "then goes")
	await _comes_in(func() -> void: check((_run.node("Flow").get(&"screen_wait") as ScreenWait).waiting, "it waits there too"))
