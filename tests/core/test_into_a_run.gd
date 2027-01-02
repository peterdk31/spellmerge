extends "res://tests/support/suite.gd"
## A machine comes into a run under way (docs/milestones/online-runs.md, step 4), on the real game
## (tests/support/into_run.gd): in a fight with players far apart, in a passage, while a boss is introduced and fought, while the game is paused, as the run is lost
## and as it is won, while a run's world waits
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


func _comes_in(at_there: Callable = Callable(), least: int = 11, before: Callable = Callable()) -> void:
	check_equal(_run.problems, PackedStringArray(), "the host's run")
	if _run.problems.is_empty():
		check_equal(await _run.come_in(at_there, least, before), "", "every tick is the host's")


func test_into_a_world_with_players_far_apart() -> void:
	_run.seat(3)
	var flow: Node = _run.node("Flow")
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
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


## One that was in a run itself and left it in the very frame it comes in (its link lost, and back): its old world is
## still to be freed then, and the map laid into that one went with it, so no room was laid there ever again.
func test_as_its_own_world_goes() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	_run.play(60)
	_run.offer_run(120)
	await _comes_in(_check_laid_here, 11, _leave_an_own_run)


func _leave_an_own_run() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	for i in 30:
		_run.step()
	EventBus.of(root).main_menu_requested.emit(0)


func _check_laid_here() -> void:
	var flow: Node = _run.node("Flow")
	var layout: Node = (flow.get(&"biome") as BiomeWorld).room_layout((flow.call(&"get_wizard", 0) as Actor).room)
	check(layout != null, "the room the party stands in is laid")
	check(layout == null or layout.get_parent() == flow.get(&"world"), "in the world shown")


## The run set off for is dealt by the host's game: its seed must come out the same there.
func test_into_a_hub_the_party_then_leaves() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).hub_requested.emit(0)
	_run.play(60)
	var flow: Node = _run.node("Flow")
	var room: RoomBase = _run.node("Registry").call(&"get_resource", &"rooms", &"hub") as RoomBase
	var stone: Vector2 = HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).get_center()
	# Each on the far side of the way it walks: they walk and cast meanwhile, and how far they come before the run is asked
	# for is their weapon's (how long its blow holds them) and the machine's (the copy's budget is real time).
	for seat in 2:
		Actor.set_place_of(flow.call(&"get_wizard", seat) as Node2D, stone + Vector2(12.0 - seat * 24.0, 0.0))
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
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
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


## A boss fought, its foes and shots about.
func test_in_a_bosss_fight() -> void:
	SessionRules.machine().boss_intros = 0
	_run.seat(2)
	var flow: Node = _run.node("Flow")
	flow.set(&"run_id_to_play", &"wizard_trial")
	EventBus.of(root).play_requested.emit(0)
	if not _run.play_until(func() -> bool: return _boss_is_here(), "the boss"):
		check_equal(_run.problems, PackedStringArray(), "the host's run")
		return
	_run.play(240)
	_run.offer_run(180)
	await _comes_in(func() -> void: check(_boss_is_here(), "the boss stands there too"))


func _boss_is_here() -> bool:
	return root.find_children("*", "Node2D", true, false).any(func(node: Node) -> bool: return node is Actor and (node as Actor).phases != null and not (node as Actor).is_down())


## A wizard on a bridge between two rooms, one still behind.
func test_in_a_passage() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	_run.play(30)
	var flow: Node = _run.node("Flow")
	var world: BiomeWorld = flow.get(&"biome") as BiomeWorld
	(flow.call(&"get_wizard", 1) as Actor).set_local_place(world.bridge_rect(0).get_center())
	_run.play(10)
	_run.offer_run(180)
	await _comes_in()


## The pause menu's Online is where the code is: the game stands paused as the friend comes, and goes on after.
func test_while_the_game_is_paused() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	_run.play(120)
	EventBus.of(root).pause_requested.emit(0, 1)
	_run.play(5)
	check((_run.node("Tick") as IntoRun.TickScript).sim.is_stopped(), "paused")
	_run.offer_run(60)
	EventBus.of(root).pause_requested.emit(0, 0)
	_run.more(60)
	check(not (_run.node("Tick") as IntoRun.TickScript).sim.is_stopped(), "and let go")
	await _comes_in(func() -> void: check((_run.node("Tick") as IntoRun.TickScript).sim.is_stopped(), "it stands paused there too"))
	check(not (_run.node("Tick") as IntoRun.TickScript).sim.is_stopped(), "and goes on with the party")


## Everybody falls just as the state is copied: every tick is the host's up to the party's return to its hub, which is
## a recording of its own (tests/net/test_net_play.gd and tools/online_room.sh go on from there).
func test_as_the_run_is_lost() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	_run.play(120)
	var flow: Node = _run.node("Flow")
	for seat in 2:
		(flow.call(&"get_wizard", seat) as Actor).health.lose(1.0e6)
	_run.play(2)
	_run.offer_run(60)
	for i in 1200:
		_run.more(1)
		if flow.get(&"mode") == &"hub":
			break
	_run.more(60)
	check_equal(flow.get(&"mode"), &"hub", "lost, and back in the hub")
	await _comes_in(func() -> void: check_equal(_run.node("Flow").get(&"mode"), &"run", "it came into the run as it was lost"))


## The party leaves through the portal home, its run won.
func test_as_the_run_is_won() -> void:
	_run.seat(2)
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	EventBus.of(root).play_requested.emit(0)
	_run.play(120)
	var flow: Node = _run.node("Flow")
	flow.call(&"_depart_for_hub", true)
	_run.play(2)
	# The party is gone in a moment: the state is copied before.
	_run.offer_run(1, 1000000)
	for i in 1200:
		_run.more(1)
		if flow.get(&"mode") == &"hub":
			break
	_run.more(60)
	check_equal(flow.get(&"mode"), &"hub", "won, and back in the hub")
	await _comes_in(func() -> void: check_equal(_run.node("Flow").get(&"mode"), &"run", "it came in as the party left"), 1)


func test_while_a_run_s_world_waits_for_its_screens() -> void:
	SessionRules.machine().screen_waits = 1
	_run.seat(2)
	var flow: Node = _run.node("Flow")
	_run.node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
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


## A chamber run with its first place won, the party of two standing at its last door (they press nothing).
func _to_a_places_end() -> bool:
	SessionRules.machine().screen_waits = 1
	SessionRules.machine().boss_intros = 0
	_run.seat(2)
	var flow: Node = _run.node("Flow")
	flow.set(&"run_id_to_play", &"chambers")
	# The HUD would say at once that it has shown the way: nobody looks here.
	for screen: Node in root.find_children("Journey", "Control", true, false):
		screen.set(&"seats_here", func() -> int: return 0)
	for seat in 2:
		_run.node("Frames").call(&"set_source", seat, null)
	# The run's seed is the engine's next roll: the same run every time.
	seed(4)
	EventBus.of(root).play_requested.emit(0)
	_run.play(30)
	EventBus.of(root).world_shown_requested.emit(0)
	_run.play(30)
	var map: BiomeMap = (flow.get(&"biome") as BiomeWorld).map
	var last: int = map.first_room(1) - 1
	var doors: ChamberDoors = flow.get(&"chamber_doors")
	var life: RoomLife = flow.get(&"life")
	for at in 6000:
		for seat in 2:
			(flow.call(&"get_wizard", seat) as Actor).health.invincible = true
		if life.has(doors.room, RoomLife.CLEARED):
			for seat in 2:
				(flow.call(&"get_wizard", seat) as Actor).set_place(doors.zone_of(doors.doors_here()[0]).get_center())
			if doors.room == last:
				return true
		else:
			flow.call(&"stand_all_now")
			for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
				if is_instance_valid(foe):
					(foe as Actor).die(-1)
		_run.step()
	check(false, "the party came to the last door of its first place")
	return false


func _journey() -> JourneyHold:
	return _run.node("Flow").get(&"journey") as JourneyHold


## The party through the last door and on its way to the next place as the friend comes in, just out of a run of its own:
## it stands there too, and goes on with them.
func test_while_the_party_is_on_its_way_to_the_next_place() -> void:
	if not _to_a_places_end() or not _run.play_until(func() -> bool: return _journey().opened, "the journey"):
		return
	_run.play(5)
	_run.offer_run(30)
	check(_journey().opened, "it is still on its way")
	EventBus.of(root).journey_walked_requested.emit(0, 1)
	_run.more(60)
	check(not _journey().opened, "then there")
	await _comes_in(func() -> void:
		_check_laid_here()
		check(_journey().opened, "on its way there too"), 11, _leave_an_own_run)
	check(not _journey().opened, "and there with the party")


## A whole journey in what was played since the state was copied: caught up on tick by tick, waited for by nobody.
func test_a_journey_since_the_state_was_copied_is_caught_up_on() -> void:
	if not _to_a_places_end():
		return
	_run.offer_run(1, 1000000)
	check(not _journey().opened, "the state is of before it")
	for at in 600:
		if _journey().opened:
			break
		_run.more(1)
	check(_journey().opened, "the journey comes")
	_run.more(200)
	EventBus.of(root).journey_walked_requested.emit(1, 1)
	_run.more(60)
	check(not _journey().opened, "and is over")
	await _comes_in(func() -> void: check(not _journey().opened, "not yet, there"))
	check(not _journey().opened, "and over there as well")
