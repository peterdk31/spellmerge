extends "res://tests/support/suite.gd"
## The hub's Armory (run loop RL8, docs/milestones/run-loop.md, "The start: the Armory";
## gameplay/flow/armory.gd): a stand a starter build in the hub, told to the view; a seat's A at a
## stand (the command `starter_pick_requested`) picks its build, which changes the party source; the
## run from the stone takes a picked seat's wizard as it stands in the hub (the build worn, changed and
## filled there, the cheat code's too), a seat with no pick the default build alone; a restart after a death keeps each pick and a new run
## starts in about 3 seconds (the departure's rise over it); a run played from a recording carries each build.
## Uses the real autoloads; time moves through Flow.step(), commands as a tick's start applies them.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const OwnedCards := preload("res://tests/support/owned_cards.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var registry: Node
## Every `armory_shown`, `armory_near_changed` and `starter_picked`, as told.
var shown: Array[Array] = []
var near: Array[Array] = []
var picked: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	shown.clear()
	near.clear()
	picked.clear()
	events.connect("armory_shown", _on_shown)
	events.connect("armory_near_changed", _on_near)
	events.connect("starter_picked", _on_picked)


func after_each() -> void:
	events.disconnect("armory_shown", _on_shown)
	events.disconnect("armory_near_changed", _on_near)
	events.disconnect("starter_picked", _on_picked)
	if frames.call(&"is_playing"):
		frames.call(&"stop_playing")
	frames.call(&"stop_recording")
	flow.stop_run()
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_shown(places: PackedVector2Array, builds: Array[StringName]) -> void:
	shown.append([places, builds])


func _on_near(player: int, build: StringName, at: Vector2) -> void:
	near.append([player, build, at])


func _on_picked(player: int, build: StringName) -> void:
	picked.append([player, build])


func _start(seats: Array) -> void:
	for seat: int in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", seats[0])


## The last stand seat `seat` was told it is at (`&"?"`: never told).
func _near_of(seat: int) -> StringName:
	for at in range(near.size() - 1, -1, -1):
		if int(near[at][0]) == seat:
			return near[at][1]
	return &"?"


func _builds() -> Array[StarterBuild]:
	return StarterBuild.all_of(registry)


## The stands as Flow told them last: [places, builds].
func _stands() -> Array:
	return shown.back() if not shown.is_empty() else [PackedVector2Array(), []]


## Put seat `seat`'s wizard at the stand of `build`.
func _to_stand(seat: int, build: StringName) -> void:
	var stands: Array = _stands()
	var at: int = (stands[1] as Array).find(build)
	Actor.set_local_place_of(flow.get_wizard(seat), (stands[0] as PackedVector2Array)[at] + Vector2(0.0, 12.0))
	_tick()


func _pick(seat: int, build: StringName) -> void:
	events.call("apply_command", &"starter_pick_requested", [seat, build])


func _tick() -> void:
	flow.step(DT)


## Every wizard onto the stone, and seat 0's A there: the run starts after the departure.
func _run_from_stone() -> void:
	var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, centre + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		_tick()


## Seat `seat`'s wizard holds `build`'s staffs on their hands, its bag's cards and nothing else.
func _holds_build(seat: int, build: StarterBuild, where: String) -> void:
	var wizard := flow.get_wizard(seat) as Actor
	check(wizard != null, "seat %d has a wizard %s" % [seat, where])
	if wizard == null:
		return
	for at in 4:
		var has: bool = at < build.staffs.size()
		check_equal(wizard.caster.holds(at), has, "seat %d's hand %d %s %s" % [seat, at, "holds a staff" if has else "is empty", where])
		if has:
			check_equal(wizard.caster.cards_of(at).slice(0, build.staffs[at].cards.size()), build.staffs[at].cards, "seat %d's hand %d holds %s's staff %s" % [seat, at, build.id, where])
			check_equal(wizard.caster.staff_of(at).slots, build.staffs[at].staff.slots, "with its slots %s" % where)
			check_equal(wizard.caster.sigils_of(at), build.staffs[at].sigil_ids(), "and its sigils %s" % where)
	var bag: Array[StringName] = OwnedCards.ids(wizard.inventory)
	check_equal(bag, build.bag, "seat %d's bag is %s's %s" % [seat, build.id, where])
	check(wizard.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.STAFF)).is_empty(), "seat %d carries no other staff %s" % [seat, where])


func test_the_stands_hold_the_builds_in_order_and_say_who_is_at_one() -> void:
	_start([0])
	_tick()
	var builds: Array[StarterBuild] = _builds()
	check_equal(builds.size(), 4, "four builds")
	check_equal([builds[0].id, builds[1].id, builds[2].id, builds[3].id], [&"brawler", &"marksman", &"stormcaller", &"warden"], "in the Armory's order, the Brawler first")
	var stands: Array = _stands()
	check_equal((stands[1] as Array).size(), builds.size(), "a stand for each build")
	for at in builds.size():
		check_equal((stands[1] as Array)[at], builds[at].id, "stand %d holds the %s" % [at, builds[at].id])
		if at > 0:
			var here: Vector2 = (stands[0] as PackedVector2Array)[at]
			var before: Vector2 = (stands[0] as PackedVector2Array)[at - 1]
			check(here.x > before.x or (here.x == before.x and here.y > before.y), "left to right, a tie top to bottom")
	near.clear()
	_to_stand(0, &"marksman")
	check_equal(_near_of(0), &"marksman", "the seat at a stand is told its build")
	Actor.set_local_place_of(flow.get_wizard(0), (stands[0] as PackedVector2Array)[0] + Vector2(0.0, 200.0))
	_tick()
	check_equal(_near_of(0), &"", "and told when it walks off")
	flow.stop_run()
	_tick()
	check_equal((shown.back()[1] as Array).size(), 0, "out of the hub no stands are told")


func test_a_pick_at_its_stand_changes_the_party_source() -> void:
	_start([0, 1])
	_tick()
	check_equal(flow.armory.picks, [&"", &"", &"", &""] as Array[StringName], "nobody has picked")
	check_equal((frames.call(&"next_run_party") as PartyLoadout).of(0).starter(), &"", "the party source has no pick")
	_pick(0, &"warden")
	check_equal(flow.armory.picks[0], &"", "a pick away from the stand is refused")
	_to_stand(0, &"warden")
	_pick(0, &"stormcaller")
	check_equal(flow.armory.picks[0], &"", "a pick of another stand's build is refused")
	_pick(0, &"no_such_build")
	check_equal(flow.armory.picks[0], &"", "a build that is none is refused")
	_pick(0, &"warden")
	check_equal(flow.armory.picks[0], &"warden", "a pick at its stand is kept")
	check(picked.has([0, &"warden"]), "and told")
	check_equal((frames.call(&"next_run_party") as PartyLoadout).of(0).starter(), &"warden", "the party source carries it")
	check_equal((frames.call(&"next_run_party") as PartyLoadout).of(1).starter(), &"", "seat 1's has none")
	_to_stand(0, &"marksman")
	_pick(0, &"marksman")
	check_equal(flow.armory.picks[0], &"marksman", "a pick changed any time in the hub")


## The owner, 2026-12-04: a pick is worn in the hub at once, so a player can try the build before a
## run; another pick swaps it again, and a seat with no pick wears the default.
func test_a_pick_is_worn_in_the_hub_at_once_and_another_swaps_it() -> void:
	_start([0, 1])
	_tick()
	var builds: Array[StarterBuild] = _builds()
	# Regression (the owner, 2026-12-04): with no pick, the default is worn from the hub's start.
	_holds_build(0, builds[0], "before a pick, the default")
	_to_stand(0, &"warden")
	_pick(0, &"warden")
	_holds_build(0, builds[3], "in the hub, as the pick is applied")
	var wizard := flow.get_wizard(0) as Actor
	for at in builds[3].staffs.size():
		check_equal(wizard.caster.mana_of(at), wizard.caster.max_mana_of(at), "hand %d's pool full" % at)
	check(wizard.caster.holds(wizard.caster.current), "a staff of the build on show")
	_holds_build(1, builds[0], "with no pick, the default")
	_to_stand(0, &"marksman")
	_pick(0, &"marksman")
	_holds_build(0, builds[1], "after another pick")
	_tick()
	_holds_build(0, builds[1], "a tick on")
	# A refused pick changes nothing.
	_pick(0, &"stormcaller")
	_holds_build(0, builds[1], "after a refused pick")


## The owner, 2026-12-04: what a player changed in the hub on a worn build follows it into the run, and
## "Carry everything": the cheat code's cards, relics and staffs too. Each pool starts full.
func test_a_worn_build_changed_in_the_hub_follows_into_the_run() -> void:
	_start([0])
	_tick()
	var builds: Array[StarterBuild] = _builds()
	_to_stand(0, &"stormcaller")
	_pick(0, &"stormcaller")
	var wizard := flow.get_wizard(0) as Actor
	wizard.caster.set_mana(0, 0.0)
	events.call("apply_command", &"all_cards_requested", [0])
	var cards: int = wizard.inventory.stacks_in(&"cards").size()
	check(cards > builds[2].bag.size(), "the cheat code adds every card")
	for at in builds[2].staffs.size():
		check_equal(wizard.caster.staff_of(at).id, builds[2].staffs[at].staff.id, "the build's staff %d still on its hand" % at)
	# An edit in the builder: hand 0's first slot holds another card.
	var other: StringName = &""
	for stack: ItemStack in wizard.inventory.stacks_in(&"cards"):
		if stack.id != builds[2].staffs[0].cards[0]:
			other = stack.id
			break
	var number: int = wizard.inventory.hands()[0]
	check_equal(wizard.inventory.set_card(number, 0, other), Inventory.Refusal.NONE, "hand 0's first card changed in the hub")
	var edited: Array[StringName] = wizard.inventory.cards_of(number)
	var bag_now: int = wizard.inventory.stacks_in(&"cards").size()
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	var relic_count: int = wizard.inventory.stacks_in(relics).size()
	var staff_count: int = wizard.inventory.numbers().size()
	check(relic_count > 0, "the cheat code gave relics")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var run := flow.get_wizard(0) as Actor
	check_equal(run.caster.cards_of(0), edited, "the edited staff came along as it was")
	check_equal(run.inventory.stacks_in(&"cards").size(), bag_now, "the cheat code's cards came along")
	check_equal(run.inventory.stacks_in(relics).size(), relic_count, "and its relics")
	check_equal(run.inventory.numbers().size(), staff_count, "and its staffs")
	check_equal(flow.armory.picks[0], &"stormcaller", "the pick rides along")
	for at in builds[2].staffs.size():
		check_equal(run.caster.mana_of(at), run.caster.max_mana_of(at), "the run's pool %d is full" % at)


## The owner, 2026-12-04: a seat with no pick wears the default in the hub, so it too takes into the run
## what it holds there, the cheat code's too; a seat joining the hub wears the default as well.
func test_a_seat_with_no_pick_wears_the_default_and_takes_what_it_holds() -> void:
	_start([0])
	_tick()
	var builds: Array[StarterBuild] = _builds()
	_holds_build(0, builds[0], "in the hub, no pick")
	var wizard := flow.get_wizard(0) as Actor
	events.call("apply_command", &"all_cards_requested", [0])
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	var relic_count: int = wizard.inventory.stacks_in(relics).size()
	var staff_count: int = wizard.inventory.numbers().size()
	check(relic_count > 0 and staff_count > builds[0].staffs.size(), "the cheat code gave relics and staffs")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	check(flow.get_wizard(1) != null, "seat 1 joined the hub")
	if flow.get_wizard(1) != null:
		_holds_build(1, builds[0], "joining the hub, the default")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var run := flow.get_wizard(0) as Actor
	check_equal(run.inventory.stacks_in(relics).size(), relic_count, "the cheat code's relics came along")
	check_equal(run.inventory.numbers().size(), staff_count, "and its staffs")
	check_equal(flow.armory.picks[0], &"", "no pick")
	_holds_build(1, builds[0], "seat 1 in the run, the default")


func test_the_run_takes_each_seats_build_and_the_default_for_none() -> void:
	for count: int in [1, 2, 4]:
		_start(range(count))
		_tick()
		var builds: Array[StarterBuild] = _builds()
		# Seat 0 the Warden, seat 2 the Stormcaller; the others pick nothing.
		_to_stand(0, &"warden")
		_pick(0, &"warden")
		if count > 2:
			_to_stand(2, &"stormcaller")
			_pick(2, &"stormcaller")
		_run_from_stone()
		check_equal(flow.mode, FlowScript.MODE_RUN, "%d players: the run started" % count)
		_holds_build(0, builds[3], "(%d players, picked the Warden)" % count)
		for seat in range(1, count):
			_holds_build(seat, builds[2] if seat == 2 else builds[0], "(%d players)" % count)
		flow.stop_run()
		for index in 4:
			input.leave(index)
		await commands_applied()


func test_leaving_the_hub_for_a_run_takes_the_stands_and_the_hint_away() -> void:
	_start([0])
	_tick()
	_to_stand(0, &"brawler")
	check_equal(_near_of(0), &"brawler", "at the Brawler's stand")
	shown.clear()
	near.clear()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	_tick()
	check(not shown.is_empty() and (shown.back()[1] as Array).is_empty(), "the stands are told gone in the run")
	check_equal(_near_of(0), &"", "and seat 0 at no stand")
	check_equal(flow.armory.picks[0], &"", "a seat that took the default has no pick")


## The owner, 2026-12-04: a seat leaving the hub keeps its pick, and back in the hub it holds what it
## left with, its edits too.
func test_a_seat_leaving_the_hub_keeps_its_pick_and_what_it_held() -> void:
	_start([0, 1])
	_tick()
	_to_stand(1, &"warden")
	_pick(1, &"warden")
	check_equal(flow.armory.picks[1], &"warden", "seat 1 picked")
	var wizard := flow.get_wizard(1) as Actor
	var number: int = wizard.inventory.hands()[0]
	check_equal(wizard.inventory.set_card(number, 0, &""), Inventory.Refusal.NONE, "hand 0's first card taken off in the hub")
	var edited: Array[StringName] = wizard.inventory.cards_of(number)
	input.leave(1)
	await commands_applied()
	check(flow.get_wizard(1) == null, "seat 1 left")
	check_equal(flow.armory.picks[1], &"warden", "its pick stays")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	var back := flow.get_wizard(1) as Actor
	check(back != null, "seat 1 is back")
	if back != null:
		check_equal(back.caster.cards_of(0), edited, "holding what it left with, its edit too")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	check_equal((flow.get_wizard(1) as Actor).caster.cards_of(0), edited, "and so into the run")


## Everyone down in the run: back in the hub (at most 10 s of ticks, the frames service stepping).
func _lose_run() -> void:
	for wizard in flow._wizards:
		if is_instance_valid(wizard):
			(wizard as Actor).health.take((wizard as Actor).health.max_health)
	for i in 600:
		_tick()
		frames.call(&"begin_step", DT)
		if flow.mode == FlowScript.MODE_HUB and flow.state == FlowScript.State.RUNNING:
			return


## Seat 1 picks the Warden and takes hand 0's first card off: what it holds then.
func _pick_and_edit() -> Array[StringName]:
	_to_stand(1, &"warden")
	_pick(1, &"warden")
	var wizard := flow.get_wizard(1) as Actor
	var number: int = wizard.inventory.hands()[0]
	check_equal(wizard.inventory.set_card(number, 0, &""), Inventory.Refusal.NONE, "hand 0's first card taken off in the hub")
	return wizard.inventory.cards_of(number)


## Regression (the review of 2026-12-04): a seat that left the hub keeps its pick and what it left
## with through a restart of the hub (a machine joining begins it anew from the party).
func test_a_left_seat_keeps_its_pick_and_loadout_through_a_hub_restart() -> void:
	_start([0, 1])
	_tick()
	var edited: Array[StringName] = _pick_and_edit()
	input.leave(1)
	await commands_applied()
	var parked: PlayerLoadout = (frames.call(&"next_run_party") as PartyLoadout).of(1)
	check(parked != null and parked.starter() == &"warden", "the party source carries the left seat, its pick in it")
	events.emit_signal("hub_requested", 0)
	_tick()
	check_equal(flow.armory.picks[1], &"warden", "the pick stays through the restart")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	var back := flow.get_wizard(1) as Actor
	check(back != null, "seat 1 is back")
	if back != null:
		check_equal(back.caster.cards_of(0), edited, "holding what it left with")


## Regression (the review of 2026-12-04): the same through a run the others lost, and the pick too.
func test_a_left_seat_keeps_its_pick_and_loadout_through_a_lost_run() -> void:
	_start([0, 1])
	_tick()
	var edited: Array[StringName] = _pick_and_edit()
	input.leave(1)
	await commands_applied()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "seat 0's run started")
	check_equal(flow.armory.picks[1], &"warden", "the left seat's pick rides in the run")
	_lose_run()
	check_equal(flow.mode, FlowScript.MODE_HUB, "back in the hub")
	check_equal(flow.armory.picks[1], &"warden", "and back")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	var back := flow.get_wizard(1) as Actor
	check(back != null, "seat 1 is back")
	if back != null:
		check_equal(back.caster.cards_of(0), edited, "holding what it left the hub with")


## Regression (the review of 2026-12-04): a picked seat that emptied all it holds is taken as it is by
## a restart of the hub and by the run, never dressed in its build again.
func test_a_picked_seat_that_emptied_all_it_holds_stays_empty() -> void:
	_start([0])
	_tick()
	_to_stand(0, &"warden")
	_pick(0, &"warden")
	var wizard := flow.get_wizard(0) as Actor
	wizard.inventory.wear_loadout(PlayerLoadout.new(), registry)
	check(wizard.inventory.numbers().is_empty(), "it holds no staff")
	events.emit_signal("hub_requested", 0)
	_tick()
	check(flow.get_wizard(0) != wizard, "the hub began anew")
	check((flow.get_wizard(0) as Actor).inventory.numbers().is_empty(), "still no staff in the hub begun anew")
	check_equal(flow.armory.picks[0], &"warden", "its pick kept")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	check((flow.get_wizard(0) as Actor).inventory.numbers().is_empty(), "nor in the run")


## Regression (the review of 2026-12-04): a run's end gives each picked seat its build whole (a fresh
## copy, `Armory.kept`), never a pick alone the hub must tell apart from a seat that emptied all it held;
## a seat with no pick takes nothing (the hub dresses it in the default).
func test_a_runs_end_keeps_each_pick_as_its_build_whole() -> void:
	var armory := Armory.new()
	armory.picks = [&"warden", &"", &"marksman", &""] as Array[StringName]
	var kept: PartyLoadout = armory.kept(registry)
	var builds: Array[StarterBuild] = _builds()
	check_equal(kept.seats(), 0b0101, "the picked seats alone")
	for pair: Array in [[0, builds[3]], [2, builds[1]]]:
		var loadout: PlayerLoadout = kept.of(int(pair[0]))
		var build: StarterBuild = pair[1]
		check(loadout != null and not loadout.only_starter(), "seat %d's is no pick alone" % pair[0])
		if loadout != null:
			check_equal(loadout.starter(), build.id, "with its pick")
			check(loadout.equals(armory.worn(int(pair[0]), registry)), "its build whole, as worn")


## About 3 seconds from the death to the new run, a little over with the departure's rise (the owner,
## 2026-12-03): at most 3 s and the rise.
func test_a_restart_after_a_death_keeps_each_pick_and_a_new_run_starts_in_about_3_s() -> void:
	var limit: float = 3.0 + float(Departure.RISE_TICKS) * DT
	_start([0, 1])
	_tick()
	_to_stand(0, &"stormcaller")
	_pick(0, &"stormcaller")
	_to_stand(1, &"warden")
	_pick(1, &"warden")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var builds: Array[StarterBuild] = _builds()
	# Everyone down: the clock runs from the death to the next run's start.
	for seat in 2:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.take(wizard.health.max_health)
	var seconds: float = 0.0
	var world: Node = flow.world
	var back: bool = false
	while seconds < limit and not (flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and flow.world != world and back):
		_tick()
		frames.call(&"begin_step", DT)
		seconds += DT
		if flow.mode == FlowScript.MODE_HUB and flow.state == FlowScript.State.RUNNING and not back:
			back = true
			check_equal(flow.armory.picks.slice(0, 2), [&"stormcaller", &"warden"], "back in the hub each pick stands")
			# Regression (the owner, 2026-12-04): the hub begun anew seats each wearing its build.
			_holds_build(0, builds[2], "back in the hub")
			_holds_build(1, builds[3], "back in the hub")
			# The teleporter at once: everyone onto the stone, A.
			var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
			for seat in 2:
				Actor.set_local_place_of(flow.get_wizard(seat), centre + Vector2(-8.0 + 16.0 * seat, 8.0))
			_tick()
			seconds += DT
			root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
			events.call("apply_command", &"run_requested", [0])
	check(back, "the party went back to the hub")
	check(flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and flow.world != world, "a new run started")
	check(seconds < limit, "about 3 seconds from the death to the new run, the rise over it (%.2f s, at most %.2f)" % [seconds, limit])
	_holds_build(0, builds[2], "in the new run")
	_holds_build(1, builds[3], "in the new run")


func test_a_run_started_from_a_recording_carries_each_build() -> void:
	_start([0, 1])
	_tick()
	_to_stand(1, &"warden")
	_pick(1, &"warden")
	var replay: Replay = frames.call(&"record", &"hub_requested", 0) as Replay
	check_equal(replay.party.of(1).starter(), &"warden", "the recording's header carries the pick")
	frames.call(&"begin_step", DT)
	_tick()
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the recorded run started")
	frames.call(&"stop_recording")
	var builds: Array[StarterBuild] = _builds()
	_holds_build(1, builds[3], "in the recorded run")
	# A machine that never had the pick plays the recording from its start.
	flow.stop_run()
	for index in 4:
		input.leave(index)
	await commands_applied()
	check(frames.call(&"play", replay), "the recording plays")
	check_equal(flow.armory.picks[1], &"warden", "the pick comes from the header")
	_holds_build(1, builds[3], "in the replayed hub, worn from the header")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the replayed run started")
	_holds_build(0, builds[0], "replayed, the default")
	_holds_build(1, builds[3], "replayed, the Warden")


func test_the_stands_and_picks_are_told_again_after_a_restore() -> void:
	_start([0])
	_tick()
	_to_stand(0, &"brawler")
	_pick(0, &"brawler")
	shown.clear()
	picked.clear()
	near.clear()
	flow.rebuild_derived()
	_tick()
	check_equal(shown.size(), 1, "the stands told again")
	check(picked.has([0, &"brawler"]), "the pick told again")
	_holds_build(0, _builds()[0], "worn after a restore")
	check_equal(_near_of(0), &"brawler", "the stand in reach told again")
