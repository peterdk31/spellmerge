extends "res://tests/support/suite.gd"
## Perks in play (meta progression MP14, docs/milestones/meta-progression.md, "Perks: unlocks in
## groups"): in the hub any seat buys a perk or sets one at the perk satchel (the one place command), the
## perks set told to the view (`perks_changed`); one a group, two seats setting two of a group in one tick
## leave the later seat's (seat order, the last change wins); the run from the circle takes the perk set
## with the hub's meta: its `Sim.meta` has it, its ruling has its row, and its reader acts on it (the
## party's map shows the special rooms from the start under Cartographer, every Rune Hollow under
## Dowsing Rod; each wizard holds a key under Pocket Key); the perks set are told again after a restore.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `place_act_done` as [seat, why], and every `perks_changed`'s ids.
var done: Array[Array] = []
var told: Array[Array] = []
## Every `perk_turned` as [id, on] (MP14b: for the save keeper).
var turned: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	done.clear()
	told.clear()
	turned.clear()
	events.place_act_done.connect(_on_done)
	events.perks_changed.connect(_on_perks)
	events.perk_turned.connect(_on_turned)


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	events.perks_changed.disconnect(_on_perks)
	events.perk_turned.disconnect(_on_turned)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


func _on_turned(id: StringName, on: bool) -> void:
	turned.append([id, on])


func _on_perks(perks: Array[StringName]) -> void:
	told.append(perks.duplicate())


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


## A save's meta: `dust` Runedust, the Pathfinders `owned` bought.
func _meta(dust: int, owned: Array[StringName] = []) -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(dust)
	for id: StringName in owned:
		meta.set_rank(id, 1)
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


## Seat `seat` acts on the perk `id` at the perk satchel (the one place command, at a tick's start).
func _act(seat: int, id: StringName) -> void:
	events.call("apply_command", &"place_act_requested", [seat, PerkBase.PLACE, id, 0])


## Every wizard onto the stone, and seat 0's A there: the run starts after the departure.
func _run_from_stone() -> void:
	var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, centre + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		_tick()


func _hub_meta() -> RunMeta:
	return root.get_node("Progression").call("hub_meta") as RunMeta


## The rooms of the run's map whose kind is one of `kinds`, and the party's map's level of each.
func _levels_of(kinds: Array[StringName]) -> Array[int]:
	var out: Array[int] = []
	var map: BiomeMap = flow.biome.map if flow.biome != null else null
	if map == null:
		return out
	for room in map.rooms():
		if kinds.has(map.room_kinds[room]):
			out.append(flow.party_map.level_of(room))
	return out


func _keys_of(seat: int) -> int:
	var body := flow.get_wizard(seat) as Actor
	return body.inventory.count_of(ItemKinds.bag_of(ItemKinds.KEY), KeyBase.ID) if body != null else -1


func test_a_perk_bought_at_the_satchel_goes_into_the_run_from_the_circle() -> void:
	_land(_meta(100), 2)
	check_equal(told, [[]], "the landing tells no perk set")
	_act(0, &"pocket_key")
	_tick()
	check_equal([done.back(), _hub_meta().runedust, _hub_meta().rank_of(&"pocket_key")], [[0, ""], 90, 1], "Pocket Key bought for 10")
	check_equal(told.back(), [&"pocket_key"], "bought is set")
	_act(1, &"cartographer")
	_tick()
	check_equal([done.back(), _hub_meta().runedust], [[1, ""], 75], "Cartographer bought by seat 1 for 15: a second Pathfinder")
	check_equal(told.back(), [&"cartographer"], "it took Pocket Key's place: one a group")
	check_equal(turned, [[&"pocket_key", true], [&"cartographer", true], [&"pocket_key", false]], "each set and taken off told for the save keeper")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started from the circle")
	var sim: Sim = tick.sim
	check_equal(sim.meta.ids(RunMeta.PERKS_ON), [&"cartographer"] as Array[StringName], "the run's meta has the perk set")
	var changes: Array[StatChange] = StatsSection.changes_of(sim.meta_ruling)
	check_equal([RunStats.whole_of(&"special_reveal", changes), RunStats.whole_of(KeyBase.START_STAT, changes)], [1, 0], "its row in the ruling, Pocket Key's not")
	var special: Array[StringName] = [&"shop", &"fountain", &"treasure", &"challenge", &"puzzle", &"rest", &"spellmerger"]
	var levels: Array[int] = _levels_of(special)
	check(not levels.is_empty(), "the run's map holds special rooms")
	check(levels.all(func(level: int) -> bool: return level >= PartyMap.SHOWN), "every special room on the map from the start: %s" % [levels])
	_tick(3)
	check_equal([_keys_of(0), _keys_of(1)], [0, 0], "no key: Pocket Key is not set")


func test_dowsing_rod_shows_every_rune_hollow_and_pocket_key_gives_a_key() -> void:
	_land(_meta(0, [&"dowsing_rod", &"pocket_key"] as Array[StringName]), 2)
	_act(0, &"dowsing_rod")
	_tick()
	check_equal(told.back(), [&"dowsing_rod"], "set")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var hollows: Array[int] = _levels_of([&"rune_hollow"] as Array[StringName])
	check(not hollows.is_empty(), "the run's world holds Rune Hollows")
	check(hollows.all(func(level: int) -> bool: return level >= PartyMap.SHOWN), "every Rune Hollow on the map from the start: %s" % [hollows])
	var shops: Array[int] = _levels_of([&"shop", &"treasure"] as Array[StringName])
	check(shops.any(func(level: int) -> bool: return level == PartyMap.UNSEEN), "the special rooms are not (Cartographer is not set): %s" % [shops])
	flow.stop_run()
	_tick()
	told.clear()
	_land(_meta(0, [&"dowsing_rod", &"pocket_key"] as Array[StringName]), 2)
	_act(1, &"pocket_key")
	_tick()
	_run_from_stone()
	_tick(3)
	check_equal([_keys_of(0), _keys_of(1)], [1, 1], "every wizard starts with a key")


func test_two_seats_setting_two_of_a_group_in_one_tick_leave_the_later_seat_s() -> void:
	_land(_meta(0, [&"dowsing_rod", &"pocket_key", &"cartographer"] as Array[StringName]), 2)
	# Applied at the tick's start in seat order (as the frames bring them).
	_act(0, &"pocket_key")
	_act(1, &"dowsing_rod")
	_tick()
	check_equal(done, [[0, ""], [1, ""]], "both applied, in seat order")
	check_equal(_hub_meta().ids(RunMeta.PERKS_ON), [&"dowsing_rod"] as Array[StringName], "seat 1's, applied last, wins")
	check_equal(told.back(), [&"dowsing_rod"], "told once for the tick")
	_act(0, &"dowsing_rod")
	_tick()
	check_equal(told.back(), [], "taken off: the group has none")
	_act(0, &"cartographer")
	_act(1, &"cartographer")
	_tick()
	check(_hub_meta().ids(RunMeta.PERKS_ON).is_empty(), "set, then taken off again: the last change wins")


func test_the_perks_set_are_told_again_after_a_restore() -> void:
	_land(_meta(0, [&"pocket_key"] as Array[StringName]))
	_act(0, &"pocket_key")
	_tick()
	check_equal(told.back(), [&"pocket_key"], "set")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	_act(0, &"pocket_key")
	_tick()
	check_equal(told.back(), [], "off")
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored")
	_tick()
	check_equal(told.back(), [&"pocket_key"], "told set again after the restore")
	check(_hub_meta().has(RunMeta.PERKS_ON, &"pocket_key"), "the hub's meta has it set again")
