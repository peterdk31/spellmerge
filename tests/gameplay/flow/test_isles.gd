extends "res://tests/support/suite.gd"
## The islands across a gap in play (docs/milestones/across-the-void.md; gameplay/flow/isles.gd,
## gameplay/rewards/isle_gifts.gd): on the real autoloads, in the split test map
## (tests/support/biome_maps.gd) with two rooms that have one. Warded till the room is cleared, open to
## whoever crosses, bridged for good by its plate, all of it back and forth through a snapshot; a chest a
## seat, seen from the start and opened only by one that is there until the bridge is up; the secret
## shop's few wares at its own prices; the pedestals' relic and staff as the ward goes. A chamber run's
## party that leaves without crossing leaves its chests; one that was bridged keeps them waiting.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const ItemsScript := preload("res://gameplay/items/items.gd")
const Snapshot := preload("res://core/sim/snapshot.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const DT: float = 1.0 / 60.0
const EAST: int = 2
const IMP: StringName = &"ember_imp"
const CHEST: StringName = &"chest"
const SHOP: StringName = &"shop"
const PEDESTAL: StringName = &"pedestal"

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var rewards: RewardsScript
var items: ItemsScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	rewards = root.get_node("Rewards") as RewardsScript
	items = root.get_node("Items") as ItemsScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


## The nave with an island's room west and east of it, `kind` on both, `foes` in each, `players` seats.
func _start(kind: StringName, foes: Array[StringName] = [], players: int = 1) -> void:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0], [&"arena_08", BiomeMaps.MIDDLE, &"arena_07"] as Array[StringName])
	for seat in players:
		input.add_virtual_device(seat)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(foes), RoomFight.of(foes)]
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.sim.run_seed = 7
	check_equal(flow.isles.isles(), 2, "an island in each of the two rooms")
	for isle in 2:
		check(flow.isles.kinds[isle] != &"", "each holds something")
		flow.isles.kinds[isle] = kind
	_ticks(1)


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int = 0) -> Actor:
	return flow.get_wizard(seat) as Actor


func _isle() -> int:
	return flow.isles.isle_of(EAST)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _stands(at: Vector2) -> bool:
	return not _grid().circle_blocked(at, 6.0, true)


## Seat `seat`'s wizard put in the east room's doorway side, in the room, away from the island.
func _enter(seat: int = 0) -> void:
	_wizard(seat).set_place(flow.biome.room_rect(EAST).position + Vector2(120.0, 256.0))
	_ticks(2)
	check(flow.life.has(EAST, RoomLife.ENTERED), "the room is entered")


func _beat() -> void:
	flow.stand_all_now()
	for enemy: Node in flow.get(&"_enemies").duplicate():
		if is_instance_valid(enemy):
			(enemy as Actor).die(-1)
	_ticks(3)
	check(flow.life.has(EAST, RoomLife.CLEARED), "the room is cleared")


func test_it_is_warded_till_the_room_is_cleared_then_open_and_its_plate_bridges_it_for_good() -> void:
	var told: Array = []
	var bridged: Array[int] = []
	var hear := func(isle: int, room: int, _kind: StringName, stage: int, _area: Rect2, _middle: Vector2, _plate: Vector2, _bridge: Rect2) -> void:
		if room == EAST:
			told.append([isle, stage])
	var hear_bridge := func(room: int) -> void: bridged.append(room)
	events.isle_shown.connect(hear)
	events.isle_bridged.connect(hear_bridge)
	_start(CHEST, [IMP] as Array[StringName])
	var plate: Vector2 = flow.isles.plate_of(_isle())
	var bridge: Vector2 = flow.isles.bridge_of(_isle()).get_center()
	_enter()
	_wizard().health.hold(true)
	check_equal(flow.isles.stages[_isle()], Isles.Stage.WARDED, "warded in the fight")
	check(not _stands(plate), "nobody stands on it")
	check(not _stands(bridge), "nor over the gap")
	var warded := Snapshot.take(tick.state_areas(), root)
	_beat()
	check_equal(flow.isles.stages[_isle()], Isles.Stage.OPEN, "open once the room is cleared")
	check(_stands(plate), "there is floor to come down on")
	check(not _stands(bridge), "and the gap is still there")
	_ticks(30)
	check_equal(flow.isles.stages[_isle()], Isles.Stage.OPEN, "nothing raises the bridge by itself")
	var open := Snapshot.take(tick.state_areas(), root)
	_wizard().set_place(plate + Vector2(4.0, 0.0))
	_ticks(2)
	check_equal(flow.isles.stages[_isle()], Isles.Stage.BRIDGED, "a wizard on its plate raises it")
	check(_stands(bridge), "the bridge is floor")
	check_equal(bridged, [EAST] as Array[int], "told once")
	var up := Snapshot.take(tick.state_areas(), root)
	# Home on foot.
	_wizard().set_place(plate)
	_ticks(2)
	check(not _wizard().is_falling(), "it stands")
	check(open.restore(tick.state_areas(), root).is_empty(), "the snapshot of it open restored")
	check(_stands(plate) and not _stands(bridge), "open, no bridge")
	check(warded.restore(tick.state_areas(), root).is_empty(), "the snapshot of it warded restored")
	check(not _stands(plate) and not _stands(bridge), "its ward laid again")
	check(up.restore(tick.state_areas(), root).is_empty(), "the snapshot of it bridged restored")
	check(_stands(plate) and _stands(bridge), "its bridge laid again")
	events.isle_shown.disconnect(hear)
	events.isle_bridged.disconnect(hear_bridge)
	for stage: int in [Isles.Stage.WARDED, Isles.Stage.OPEN, Isles.Stage.BRIDGED]:
		check(told.has([_isle(), stage]), "the view was told stage %d" % stage)


func test_each_seats_chest_lies_there_and_is_opened_only_by_one_that_crossed_until_the_bridge() -> void:
	_start(CHEST, [IMP] as Array[StringName], 2)
	_wizard(1).set_place(_wizard(0).place())
	_enter()
	for seat in 2:
		_wizard(seat).health.hold(true)
		check_equal(_across(seat, _isle()).size(), 1, "seat %d sees its chest from the start, on the island" % seat)
	_beat()
	var mine: Array[RewardOffer] = _across(0, _isle())
	var yours: Array[RewardOffer] = _across(1, _isle())
	check_equal(mine.size(), 1, "still one, the clear gives it no second")
	if mine.is_empty() or yours.is_empty():
		return
	events.reward_pick_requested.emit(0, mine[0].number, 0)
	events.reward_reroll_requested.emit(0, mine[0].number)
	_ticks(1)
	check(_has(0, mine[0].number), "not opened from across the gap")
	_wizard(0).set_place(mine[0].at)
	_ticks(1)
	events.reward_pick_requested.emit(0, mine[0].number, 0)
	_ticks(1)
	check(not _has(0, mine[0].number), "opened by the one that came to it")
	events.reward_pick_requested.emit(1, yours[0].number, 0)
	_ticks(1)
	check(_has(1, yours[0].number), "the other's is its own, and across for it")
	_wizard(0).set_place(flow.isles.plate_of(_isle()))
	_ticks(2)
	events.reward_pick_requested.emit(1, yours[0].number, 0)
	_ticks(1)
	check(not _has(1, yours[0].number), "an ordinary chest once the bridge is up")


## Seat `seat`'s chests lying on island `isle`.
func _across(seat: int, isle: int) -> Array[RewardOffer]:
	var out: Array[RewardOffer] = []
	for offer: RewardOffer in rewards.get(&"_offers"):
		if offer.seat == seat and offer.lying and flow.isles.area_of(isle).has_point(offer.at):
			out.append(offer)
	return out


func _has(seat: int, number: int) -> bool:
	return rewards.waiting_of(seat).any(func(offer: Dictionary) -> bool: return offer["offer"] == number)


func test_the_secret_shop_has_its_few_wares_at_its_own_prices() -> void:
	_start(SHOP)
	check(not rewards.altars.has_shop(EAST), "stocked as the room is entered")
	_enter()
	check(rewards.altars.has_shop(EAST), "the shop stands")
	var table := registry.call(&"get_resource", RewardsScript.TABLES, &"isle_shelf") as RewardTable
	var wares: int = 0
	for at in rewards.altars.item_numbers.size():
		if rewards.altars.item_rooms[at] != EAST:
			continue
		wares += 1
		check(flow.isles.area_of(_isle()).has_point(rewards.altars.item_at[at]), "a ware on the island: %s" % rewards.altars.item_at[at])
		check(rewards.altars.item_prices[at] > 0, "at a price")
	check_equal(wares, IsleKind.MOST_WARES, "three wares")
	check(table.price_share < 1.0, "cheaper than a shop's")
	check_equal(rewards.altars.item_kinds[0], &"curio", "what no other shop sells first")


func test_the_pedestals_hold_a_relic_and_a_staff_once_it_is_open() -> void:
	_start(PEDESTAL, [IMP] as Array[StringName])
	_enter()
	_wizard().health.hold(true)
	var placed: Array = []
	var hear := func(stack: ItemStack, place: Vector2) -> void: placed.append([stack.kind, place])
	events.item_place_requested.connect(hear)
	_ticks(5)
	check(placed.is_empty(), "no foe finds them: nothing lies there in the fight")
	_beat()
	events.item_place_requested.disconnect(hear)
	check_equal(placed.map(func(row: Array) -> StringName: return row[0]), [&"relic", &"staff"], "a relic and a staff")
	for row: Array in placed:
		check(flow.isles.area_of(_isle()).has_point(row[1]), "on the island: %s" % row[1])


## The same run rolls the same islands, whatever the party did before, and every kind turns up.
func test_the_kinds_are_rolled_from_the_runs_seed_by_weight() -> void:
	var among: Array[IsleKind] = []
	for id: StringName in registry.call(&"get_ids", IsleKind.FOLDER):
		among.append(registry.call(&"get_resource", IsleKind.FOLDER, id) as IsleKind)
	var picked: Dictionary[StringName, int] = {}
	var game: Sim = tick.sim
	for run in 700:
		game.run_seed = run + 1
		var kind: StringName = Isles.pick(among, game.chance(Isles.KIND_PURPOSE, 3, 0))
		check_equal(kind, Isles.pick(among, game.chance(Isles.KIND_PURPOSE, 3, 0)), "the same again")
		picked[kind] = picked.get(kind, 0) + 1
		check(Isles.pick(among, game.chance(Isles.KIND_PURPOSE, 3, 0), true) != SHOP, "no shop in a pocket world")
	for kind: IsleKind in among:
		check(absf(float(picked.get(kind.id, 0)) / 700.0 - kind.weight / 7.0) < 0.06, "%s by its weight: %s" % [kind.id, picked])


## A chamber run (docs/milestones/chamber-runs.md): what nobody crossed to stays, what was bridged waits.
func test_leaving_a_chamber_leaves_the_chests_nobody_could_reach() -> void:
	for bridged: bool in [false, true]:
		var map: ChamberMap = ChamberMaps.made(
			[&"crypt_start", &"arena_08", &"boss_broom"] as Array[StringName], [&"start", &"fight", &"boss"] as Array[StringName],
			[Vector2i(0, 1), Vector2i(1, 2)] as Array[Vector2i])
		if not bridged:
			input.add_virtual_device(0)
		check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.of([IMP] as Array[StringName])] as Array[RoomFight]), "the chamber run starts")
		tick.sim.run_seed = 7
		flow.isles.kinds[0] = CHEST
		_ticks(2)
		_wizard().set_place(flow.chamber_doors.zone_of(0).get_center())
		_until_in(1)
		# The dark between the rooms, then the room is entered.
		_ticks(60)
		var chests: Array[RewardOffer] = _across(0, 0)
		check_equal(chests.size(), 1, "(bridged %s) its chest lies across the gap" % bridged)
		if chests.is_empty():
			return
		if bridged:
			_wizard().set_place(flow.isles.plate_of(0))
			_ticks(2)
			check_equal(flow.isles.stages[0], Isles.Stage.BRIDGED, "bridged")
		_wizard().set_place(flow.chamber_doors.zone_of(1).get_center())
		_until_in(2)
		check_equal(_has(0, chests[0].number), bridged, "bridged %s: its chest waits only if it could be reached" % bridged)
		flow.stop_run()
		_ticks(1)


func _until_in(room: int) -> void:
	for _n in 600:
		if flow.chamber_doors.room == room:
			return
		tick.run(DT)
	check(false, "the party came to room %d" % room)
