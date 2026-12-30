extends "res://tests/support/suite.gd"
## A machine comes into a run under way (docs/milestones/online-runs.md, step 4), on the real game
## (tests/support/into_run.gd): in a fight with players far apart, while a boss is introduced, while a run's world waits
## for its screens, and in a hub the party then leaves for a run. Whatever stands on the host stands there too, every
## tick after is the host's, and the HUD was told the same things.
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


## The run set off for is dealt by the host's game: its seed must come out the same there.
func test_into_a_hub_the_party_then_leaves() -> void:
	_run.seat(2)
	EventBus.of(root).hub_requested.emit(0)
	_run.play(60)
	var flow: Node = _run.node("Flow")
	var room: RoomBase = _run.node("Registry").call(&"get_resource", &"rooms", &"hub") as RoomBase
	var stone: Vector2 = HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 2:
		Actor.set_place_of(flow.call(&"get_wizard", seat) as Node2D, stone + Vector2(seat * 24.0 - 12.0, 0.0))
	_run.offer_run(20)
	EventBus.of(root).run_requested.emit(0)
	for i in 600:
		_run.more(1)
		if flow.get(&"mode") == &"run":
			break
	_run.more(120)
	check_equal(flow.get(&"mode"), &"run", "the party left for a run")
	await _comes_in(func() -> void: check_equal(_run.node("Flow").get(&"mode"), &"hub", "it came into the hub"))
	check_equal(_run.node("Flow").get(&"mode"), &"run", "and left with the party")


## A machine comes from a hub of its own: its HUD and its looks are told of the run, not of what stood there before.
func test_the_views_are_told_of_the_run() -> void:
	_run.seat(2)
	_run.listen()
	EventBus.of(root).play_requested.emit(0)
	_run.play(200)
	_run.offer_run(60)
	var host: Dictionary = _run.said
	await _comes_in()
	check(host.size() > 20, "the host's HUD was told much (%d)" % host.size())
	for of: Array in host:
		if of[0] not in [&"hub_changed", &"hub_dark_shown"]:
			check_equal(_run.said.get(of), host[of], "%s is as the host's" % [of])
	check_equal(_run.said.get([&"run_restored"]), [String(_run.node("Flow").get(&"run_id_to_play")), "crypt_start"], "which run, and its first room")
	# Its own hub was told first: said false again, or it would still be there.
	check_equal([_run.said.get([&"hub_changed"]), _run.said.get([&"hub_dark_shown"])], [["false"], ["false"]], "no hub, and none of its dark")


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
