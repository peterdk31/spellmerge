extends "res://tests/support/suite.gd"
## A player who leaves and joins again mid-run keeps their whole inventory (the owner, 2026-11-19):
## cards, staffs and hands, potions, coins and keys come back with the new wizard exactly as the old
## one left with them (Flow's `LeftPlayers`), once, and no second `start_coins`; each staff's mana as
## it left (the owner, 2026-11-19), on a hand and in the bag. What was kept is state:
## hashed and saved by a snapshot. On the real autoloads.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DT: float = 1.0 / 60.0
const SEAT: int = 1

var flow: FlowScript
var tick: TickScript
var input: Node
var rewards: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	rewards = root.get_node("Rewards")
	input.add_virtual_device(0)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.mode = FlowScript.MODE_RUN


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)


## A run with seat 0 and seat SEAT, whose wizard then holds a little of everything: coins, a potion,
## a card more, a card moved onto a staff and a staff off its hand into the staff bag.
func _start_with_a_full_inventory() -> Actor:
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the run starts")
	flow._on_player_joined(SEAT)
	tick.run(DT)
	var wizard := flow.get_wizard(SEAT) as Actor
	check(wizard != null, "seat %d has a wizard" % SEAT)
	var inventory: Inventory = wizard.inventory
	check(inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 7)), "coins")
	check(inventory.add(ItemStack.of(ItemKinds.KEY, KeyBase.ID, 2)), "two keys")
	check(inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "two potions")
	check_equal(inventory.bind_quick(3, &"potions", &"healing"), Inventory.Refusal.NONE, "the potions on the d-pad's left (the owner, 2026-11-20)")
	check(inventory.add(ItemStack.of(ItemKinds.CARD, &"bolt", 3)), "three bolts more")
	check_equal(inventory.set_card(0, 1, &"bolt"), Inventory.Refusal.NONE, "a bolt onto the first staff")
	check_equal(inventory.set_hand(1, Inventory.NO_HAND), Inventory.Refusal.NONE, "the second staff off its hand")
	# Some mana spent: the first staff's pool on its hand, the second's kept in the bag.
	wizard.caster.set_mana(0, wizard.caster.max_mana_of(0) * 0.25)
	inventory.set_staff_mana(1, 3.0)
	return wizard


## Seat SEAT joins again and picks its own wizard.
func _come_back() -> void:
	flow._on_player_joined(SEAT)
	flow._on_wizard_pick_requested(SEAT, SEAT)


func test_a_rejoin_gets_back_exactly_what_it_left_with_once() -> void:
	var wizard: Actor = _start_with_a_full_inventory()
	var coins: int = rewards.coins_of(SEAT)
	check(coins >= 7, "its coins counted (%d)" % coins)
	var left_with: PlayerLoadout = PlayerController.loadout_of(wizard)
	var left_mana: Dictionary = wizard.inventory.staff_mana()
	check_equal(left_mana.size(), 2, "two staffs' mana: %s" % [left_mana])
	flow._on_player_left(SEAT)
	check(flow.get_wizard(SEAT) == null, "it left")
	check(flow.left_players.has(SEAT), "what it held is kept")
	check(not flow.left_players.has(0), "nothing for a seat still here")
	tick.run(DT)
	_come_back()
	var back := flow.get_wizard(SEAT) as Actor
	check(back != null and back != wizard, "a new wizard came")
	check(PlayerController.loadout_of(back).equals(left_with), "it holds exactly what it left with")
	check(not flow.left_players.has(SEAT), "given once: nothing is kept for it now")
	check_equal(back.inventory.hand_of(1), Inventory.NO_HAND, "the staff it took off is still in the bag")
	check_equal(back.inventory.cards_of(0)[1], &"bolt", "the card it put on is still on its staff")
	check_equal(back.inventory.count_of(&"currency", KeyBase.ID), 2, "its own keys back")
	check_equal([back.inventory.quick_bag(3), back.inventory.quick_id(3)], [&"potions", &"healing"], "its quick-use binding back")
	check_equal(back.inventory.staff_mana(), left_mana, "every staff's mana as it left, not full")
	check(back.caster.mana_of(0) < back.caster.max_mana_of(0), "the pool on its hand as low as it was")
	tick.run(DT)
	tick.run(DT)
	check_equal(rewards.coins_of(SEAT), coins, "its coins as they were: no second start_coins")
	_come_back()
	check(flow.get_wizard(SEAT) == back, "a second join while it is here changes nothing")


func test_a_seat_that_never_left_joins_fresh_and_a_run_forgets_what_was_kept() -> void:
	_start_with_a_full_inventory()
	flow._on_player_left(SEAT)
	check(flow.left_players.has(SEAT), "kept")
	flow.stop_run()
	check(not flow.left_players.has(SEAT), "a run's end forgets it")
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "a new run")
	flow._on_player_joined(SEAT)
	var fresh := flow.get_wizard(SEAT) as Actor
	check(fresh != null and fresh.inventory.count_of(ItemKinds.bag_of(ItemKinds.POTION), &"healing") == 0, "a fresh wizard: nothing of the last run")


func test_what_was_kept_is_hashed_and_saved_by_a_snapshot() -> void:
	var wizard: Actor = _start_with_a_full_inventory()
	var left_with: PlayerLoadout = PlayerController.loadout_of(wizard)
	var left_mana: Dictionary = wizard.inventory.staff_mana()
	var hash_here: int = SimHash.areas({"Flow": flow})["Flow"]
	flow._on_player_left(SEAT)
	tick.run(DT)
	check(SimHash.areas({"Flow": flow})["Flow"] != hash_here, "what was kept is in Flow's hash")
	var away := Snapshot.take(tick.state_areas(), root)
	var hash_away: int = SimHash.whole(SimHash.areas(tick.state_areas()))
	_come_back()
	check(not flow.left_players.has(SEAT), "given back")
	check(away.restore(tick.state_areas(), root).is_empty(), "restored to while it was away")
	check(flow.get_wizard(SEAT) == null, "away again")
	check(flow.left_players.has(SEAT), "and what it held kept again")
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas())), hash_away, "the same hash as when it was taken")
	_come_back()
	var back := flow.get_wizard(SEAT) as Actor
	check(back != null and PlayerController.loadout_of(back).equals(left_with), "after the restore it comes back with the same")
	check_equal(back.inventory.staff_mana(), left_mana, "and the same mana")


## The recharge travels with the relic (the owner, 2026-11-20): a player who leaves while an active
## relic recharges comes back holding it mid-recharge, as it left (the time away not counted), its
## HUD told; what was kept is hashed and saved by a snapshot.
func test_a_rejoin_keeps_a_relic_mid_recharge() -> void:
	var registry: Node = root.get_node("Registry")
	var relic := RelicBase.new()
	relic.id = &"test_rejoin_idol"
	relic.active_use = ItemUse.kept(10.0, 0.0, 5.0)
	check(registry.call("add", &"relics", relic), "a test-only active relic")
	var told: Array = []
	var hear := func(seat: int, _bag: StringName, id: StringName, left: float, _whole: float) -> void: told.append([seat, id, left])
	EventBus.of(root).item_recharging.connect(hear)
	var wizard: Actor = _start_with_a_full_inventory()
	var stack := ItemStack.new()
	stack.kind = ItemKinds.RELIC
	stack.id = relic.id
	check(wizard.inventory.add(stack), "it takes the relic")
	wizard.inventory.start_recharge(&"relics", relic.id, 5.0)
	tick.run(DT)
	var left: float = wizard.inventory.recharge_left(&"relics", relic.id)
	check(left > 4.9 and left < 5.0, "recharging (%s)" % left)
	var hash_here: int = SimHash.areas({"Flow": flow})["Flow"]
	flow._on_player_left(SEAT)
	check(SimHash.areas({"Flow": flow})["Flow"] != hash_here, "what was kept is in Flow's hash")
	var away := Snapshot.take(tick.state_areas(), root)
	for i in 30:
		tick.run(DT)
	_come_back()
	var back := flow.get_wizard(SEAT) as Actor
	check(back != null and back != wizard, "a new wizard came")
	check_equal(back.inventory.count_of(&"relics", relic.id), 1, "holding the relic")
	check_equal(back.inventory.recharge_left(&"relics", relic.id), left, "mid-recharge, as it left")
	check_equal(back.inventory.recharge_whole(&"relics", relic.id), 5.0, "of its whole cooldown")
	check(told.has([SEAT, relic.id, left]), "its HUD told it recharges (%s)" % [told])
	tick.run(DT)
	check(back.inventory.recharge_left(&"relics", relic.id) < left, "and it counts down again")
	check(away.restore(tick.state_areas(), root).is_empty(), "restored to while it was away")
	_come_back()
	back = flow.get_wizard(SEAT) as Actor
	check(back != null and back.inventory.recharge_left(&"relics", relic.id) == left, "after the restore it comes back as mid-recharge")
	EventBus.of(root).item_recharging.disconnect(hear)
	registry.call("remove", &"relics", relic.id)


# --- Joining a run that is going (the owner, 2026-12-30) ----------------------------------------

var _told: Dictionary[int, Array] = {}


func _hear_choices() -> void:
	_told.clear()
	EventBus.of(root).wizard_choice_told.connect(func(seat: int, wizards: Array[KeptWizard]) -> void:
		var there: Array = []
		for wizard in wizards.size():
			if wizards[wizard] != null:
				there.append(wizard)
		_told[seat] = there)


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _seated() -> Array:
	return range(4).filter(func(seat: int) -> bool: return flow.get_wizard(seat) != null)


## A run of `players` past its start room, everybody but seat 0 gone again.
func _start_and_leave(players: int) -> void:
	for seat in range(1, players):
		input.add_virtual_device(seat)
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the run starts")
	_ticks(2)
	flow.life.set_flag(1, RoomLife.ENTERED, true)
	for seat in range(1, players):
		(flow.get_wizard(seat) as Actor).inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 10 * seat))
		input.leave(seat)
	_ticks(2)
	_hear_choices()


func test_a_new_player_gets_a_new_wizard_at_once_with_none_waiting() -> void:
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the run starts")
	_ticks(2)
	flow.life.set_flag(1, RoomLife.ENTERED, true)
	_hear_choices()
	input.add_virtual_device(SEAT)
	_ticks(1)
	var joined := flow.get_wizard(SEAT) as Actor
	var first := flow.get_wizard(0) as Actor
	check(joined != null, "at once")
	check(joined.place().distance_to(first.place()) < 60.0 and joined.room == first.room, "beside the one who plays")
	check(flow.projectiles.grid().walk_clear(first.place(), joined.place()), "with nothing between them")
	check_equal(_told.get(SEAT, []), [], "and no choice was offered")


func test_a_player_picks_another_seat_s_wizard() -> void:
	_start_and_leave(4)
	input.add_virtual_device(1)
	_ticks(1)
	check_equal([_seated(), _told[1]], [[0], [1, 2, 3]], "it chooses among those nobody plays")
	EventBus.of(root).wizard_pick_requested.emit(1, 0)
	_ticks(2)
	check(flow.joins.is_choosing(1) and _seated() == [0], "never one that is played")
	EventBus.of(root).wizard_pick_requested.emit(1, 3)
	_ticks(2)
	check_equal(_seated(), [0, 3], "it plays that wizard, on its own seat")
	check(input.is_joined(3) and not input.is_joined(1), "its device moved there")
	check_equal(rewards.coins_of(3), 30, "with what it held")
	check_equal(_told[1], [], "the choice is over")
	check(flow.left_players.has(1) and flow.left_players.has(2) and not flow.left_players.has(3), "the others wait on, none twice")


func test_two_choose_at_once() -> void:
	_start_and_leave(3)
	input.add_virtual_device(1)
	input.add_virtual_device(2)
	_ticks(1)
	check_equal([_told[1], _told[2]], [[1, 2], [1, 2]], "both see both")
	# Both want the second: the first to pick has it, and the other sees it no more.
	EventBus.of(root).wizard_pick_requested.emit(1, 2)
	EventBus.of(root).wizard_pick_requested.emit(2, 2)
	_ticks(2)
	check_equal(_seated(), [0, 2], "one has it")
	check(flow.joins.is_choosing(1) and not flow.joins.is_choosing(2), "the other, in its place now, chooses on")
	check_equal([_told[1], _told[2]], [[1], []], "among those left")
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(1)
	check_equal(_seated(), [0, 1, 2], "and has the last")
	check(flow.left_players.bytes.is_empty(), "none waits now")


func test_the_last_choice_taken_leaves_a_new_wizard() -> void:
	_start_and_leave(2)
	input.add_virtual_device(1)
	input.add_virtual_device(2)
	_ticks(1)
	check_equal([_told[1], _told[2]], [[1], [1]], "one wizard, two who want it")
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(1)
	check_equal(_seated(), [0, 1, 2], "the other has a new one at once")
	check_equal(rewards.coins_of(1), 10, "the first the one that was there")


func test_a_player_who_leaves_while_choosing_leaves_it_there() -> void:
	_start_and_leave(2)
	input.add_virtual_device(1)
	_ticks(1)
	input.leave(1)
	_ticks(2)
	check(flow.joins.choosing == 0 and flow.left_players.has(1), "nobody chooses, the wizard waits")
	check_equal(_told[1], [], "its selector goes")


func test_a_device_that_cannot_move_gets_its_own_seat_s_wizard() -> void:
	_start_and_leave(4)
	input.add_virtual_device(1)
	_ticks(1)
	flow.joins.expect(3, 1)
	_ticks(WizardJoins.COMING_TICKS + 1)
	check_equal(_seated(), [0, 1], "its own")
	check(flow.left_players.has(3), "the one it picked waits on")


## Another player presses to join on the seat picked, before the picker's device is there: real devices change
## places, so the wizard is the picker's and the other chooses.
func test_a_join_on_the_seat_picked_strands_nobody() -> void:
	input.leave(0)
	input.join(InputManagerScript.KEYBOARD)
	_start_and_leave(4)
	input.join_as(11, 1)
	_ticks(1)
	EventBus.of(root).wizard_pick_requested.emit(1, 3)
	tick.run(DT)
	input.join_as(12, 3)
	_ticks(3)
	check_equal(_seated(), [0, 3], "the wizard picked is there")
	check_equal([input.device_of(3), input.device_of(1)], [11, 12], "played by who picked it")
	check(flow.joins.is_choosing(1) and _told[1] == [1, 2], "the other chooses among the rest")


## Two real devices that still choose, one picking the other's: they change places.
func test_two_devices_change_places() -> void:
	input.leave(0)
	input.join(InputManagerScript.KEYBOARD)
	_start_and_leave(3)
	input.join_as(11, 1)
	input.join_as(12, 2)
	_ticks(1)
	EventBus.of(root).wizard_pick_requested.emit(1, 2)
	_ticks(3)
	check_equal([_seated(), input.device_of(2), input.device_of(1)], [[0, 2], 11, 12], "who picked it plays it")
	check(flow.joins.is_choosing(1), "the other chooses on")


## Who joins a begun fight finds its enemies as they were laid; one who comes back gives them back what its
## leaving took.
func test_a_joiner_makes_no_enemy_stronger() -> void:
	input.add_virtual_device(1)
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the run starts")
	_ticks(2)
	var data := EnemyBase.new()
	data.max_health = 100.0
	data.health_per_player = 0.5
	var foe := own(Actor.new()) as Actor
	foe.data = data
	foe.health = Health.new()
	foe.add_child(foe.health)
	foe.lay_for(2)
	foe.health.rescale(data.health_for(2, 1.0))
	var most: float = foe.health.max_health
	flow._enemies.append(foe)
	input.leave(1)
	_ticks(2)
	check(foe.health.max_health < most, "one left: weaker")
	input.add_virtual_device(1)
	input.add_virtual_device(2)
	_ticks(1)
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(2)
	check_equal(flow._wizards.size(), 3, "three play now")
	check(is_equal_approx(foe.health.max_health, most), "the foe is one for two, as it was laid: %s, not %s" % [foe.health.max_health, most])
	flow._enemies.erase(foe)


## Hurt it comes back hurt, down it comes back down, and with everybody down the run is lost as ever.
func test_a_wizard_comes_back_as_it_left() -> void:
	input.add_virtual_device(1)
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "the run starts")
	_ticks(2)
	var body := flow.get_wizard(1) as Actor
	body.health.grow(20.0)
	body.health.reset(17.0)
	var most: float = body.health.max_health
	input.leave(1)
	_ticks(2)
	input.add_virtual_device(1)
	_ticks(1)
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(1)
	body = flow.get_wizard(1) as Actor
	check_equal([body.health.health, body.health.max_health], [17.0, most], "as hurt as it was")
	_ticks(200)
	body.health.take(1000.0)
	check(body.is_downed(), "down")
	input.leave(1)
	_ticks(2)
	input.add_virtual_device(1)
	_ticks(1)
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(1)
	body = flow.get_wizard(1) as Actor
	check(body.is_downed(), "down it comes back")
	check((flow.get_wizard(0) as Actor).is_present() and flow._restart_left < 0.0, "the other plays on")


func test_who_chooses_is_kept_by_a_snapshot() -> void:
	_start_and_leave(3)
	input.add_virtual_device(1)
	_ticks(1)
	var held := Snapshot.take(tick.state_areas(), root)
	var hash_then: int = SimHash.whole(SimHash.areas(tick.state_areas()))
	EventBus.of(root).wizard_pick_requested.emit(1, 1)
	_ticks(2)
	check(not flow.joins.is_choosing(1), "picked")
	check(held.restore(tick.state_areas(), root).is_empty(), "restored")
	check(flow.joins.is_choosing(1) and flow.get_wizard(1) == null, "it chooses again")
	check_equal(_told[1], [1, 2], "and is told so")
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas())), hash_then, "the same state")


## A pick that moves a device replays to the same state, tick by tick.
func test_a_joining_run_replays() -> void:
	var frames := root.get_node("Frames") as FramesScript
	for seat in [1, 2]:
		input.add_virtual_device(seat)
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	var replay: Replay = frames.record(&"play_requested", 0, 7)
	check(flow.state != FlowScript.State.IDLE, "the run starts")
	_ticks(3)
	input.leave(1)
	input.leave(2)
	_ticks(3)
	input.add_virtual_device(1)
	_ticks(3)
	EventBus.of(root).wizard_pick_requested.emit(1, 2)
	_ticks(5)
	check_equal(_seated(), [0, 2], "the pick moved the device")
	var ends: int = SimHash.whole(SimHash.areas(tick.state_areas()))
	var length: int = replay.tick_count()
	frames.stop_recording()
	flow.stop_run()
	for seat in 4:
		input.leave(seat)
	check(frames.play(Replay.from_bytes(replay.to_bytes())), "it plays")
	_ticks(length)
	check_equal(_seated(), [0, 2], "the same party")
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas())), ends, "the same state")
	frames.stop_playing()


## A machine lost online: its wizard waits for its own player for a while, and only then is anybody's.
func test_a_wizard_is_kept_for_its_lost_player() -> void:
	_start_and_leave(3)
	var bus: EventBus = EventBus.of(root)
	bus.wizard_keep_requested.emit(0, 2, 120)
	_ticks(1)
	input.add_virtual_device(1)
	_ticks(1)
	check_equal(_told[1], [1, 2], "both are shown")
	check(flow.joins.is_kept(2) and not flow.joins.is_kept(1), "one of them kept")
	bus.wizard_pick_requested.emit(1, 2)
	_ticks(2)
	check_equal(_seated(), [0], "nobody else gets it")
	_ticks(120)
	bus.wizard_pick_requested.emit(1, 2)
	_ticks(2)
	check_equal(_seated(), [0, 2], "after its time anybody may")


func test_a_player_back_in_time_has_its_wizard() -> void:
	_start_and_leave(2)
	var bus: EventBus = EventBus.of(root)
	bus.wizard_keep_requested.emit(0, 1, 3600)
	_ticks(2)
	bus.wizard_keep_requested.emit(0, 1, 0)
	_ticks(1)
	input.add_virtual_device(1)
	_ticks(1)
	bus.wizard_pick_requested.emit(1, 1)
	_ticks(2)
	check_equal(_seated(), [0, 1], "it plays on")


## Somebody new is never held up by a wizard kept for another: it gets a new one, on another seat when it must.
func test_a_new_player_does_not_wait_for_a_kept_wizard() -> void:
	_start_and_leave(2)
	EventBus.of(root).wizard_keep_requested.emit(0, 1, 3600)
	_ticks(1)
	input.add_virtual_device(1)
	_ticks(4)
	check_equal(_seated(), [0, 2], "a new wizard, on a seat of its own")
	check(input.is_joined(2) and not input.is_joined(1), "its device moved there")
	check(flow.left_players.has(1), "the kept one still waits")


## With every other seat played there is no seat for the lost player either: who came gets the wizard.
func test_with_the_party_full_a_kept_wizard_is_the_newcomers() -> void:
	_start_and_leave(4)
	var bus: EventBus = EventBus.of(root)
	for seat in [2, 3]:
		input.add_virtual_device(seat)
		_ticks(1)
		bus.wizard_pick_requested.emit(seat, seat)
		_ticks(3)
	check_equal(_seated(), [0, 2, 3], "three play")
	bus.wizard_keep_requested.emit(0, 1, 3600)
	_ticks(1)
	input.add_virtual_device(1)
	_ticks(2)
	check(not flow.joins.is_kept(1), "it is kept for nobody")
	bus.wizard_pick_requested.emit(1, 1)
	_ticks(3)
	check_equal(_seated(), [0, 1, 2, 3], "and it plays at once")
