# unit-test-heavy
extends "res://tests/support/perk_run.gd"
## Every perk of content/perks does what its text says in a chamber run, begun from the hub's circle and walked through
## its first door: Warded Start's barrier (it was lost at that door, as the wizard materialized behind it), Second Wind's
## potion, Spare Rune's reroll, Merger's Thumb's and Fence's Eye's prices, Quick Revive's shorter hold, Pocket Key's
## key (given; no door of a chamber run takes one).
## A perk of the content named neither in DOES nor in NOTHING_TO_DO fails the first test: a new one is checked here too.
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const CoopScript := preload("res://gameplay/coop/coop.gd")

## The perks a test below plays.
const DOES: Array[StringName] = [&"warded_start", &"second_wind", &"spare_rune", &"mergers_thumb", &"fences_eye", &"quick_hands", &"pocket_key"]
## The perks a chamber run has nothing for: it has no treasure room (Lucky Start), and no map of rooms to come, the signs
## on the doors saying what waits behind each (Cartographer, Dowsing Rod).
const NOTHING_TO_DO: Array[StringName] = [&"lucky_start", &"cartographer", &"dowsing_rod"]
const DOOR_TICKS: int = 600


func after_each() -> void:
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	await super.after_each()


## A chamber run begun from the circle with the perks `ids` set, for `seats` seats.
func _chambers_with(ids: Array[StringName], seats: int = 1) -> void:
	_land(_meta(0, ids), seats)
	for id: StringName in ids:
		_act(0, id)
		_tick()
	check_equal(_hub_meta().ids(RunMeta.PERKS_ON).size(), ids.size(), "set at the satchel: %s" % [ids])
	flow.run_id_to_play = ChamberMaps.RUN
	_run_from_stone()
	check(flow.mode == FlowScript.MODE_RUN and flow.biome.map is ChamberMap, "a chamber run, begun from the circle")
	_tick(3)


## The party through the first door of the room it is in, every wizard standing behind it.
func _through_a_door() -> void:
	var doors: ChamberDoors = flow.chamber_doors
	var left: int = doors.room
	check(not doors.doors_here().is_empty(), "a door to go through")
	var mouth: Vector2 = doors.zone_of(doors.doors_here()[0]).get_center()
	for body: Actor in _bodies():
		body.set_place(mouth)
	for i in DOOR_TICKS:
		if doors.room != left and _bodies().all(func(body: Actor) -> bool: return not body.is_down()):
			break
		_tick()
	check(doors.room != left, "through the door")
	_tick(3)


func _bodies() -> Array[Actor]:
	var out: Array[Actor] = []
	for seat in 4:
		var body := flow.get_wizard(seat) as Actor
		if body != null:
			out.append(body)
	return out


func _rerolls() -> int:
	return _bodies()[0].inventory.count_of(ItemKinds.bag_of(ItemKinds.REROLL), RerollBase.REWARD)


func _shields() -> Array[int]:
	var out: Array[int] = []
	for body: Actor in _bodies():
		out.append((root.get_node("Combat") as CombatScript).shield(body))
	return out


func _rewards() -> RewardsScript:
	return root.get_node("Rewards") as RewardsScript


func test_every_perk_is_looked_at_here() -> void:
	for found: Resource in registry.call(&"get_all", PerkBase.FOLDER):
		var perk := found as PerkBase
		if perk == null:
			continue  # The satchel.
		check(DOES.has(perk.id) != NOTHING_TO_DO.has(perk.id), "the perk '%s' is checked in a chamber run, or said to have nothing to do there" % perk.id)


func test_warded_start_s_barrier_goes_through_the_doors() -> void:
	_chambers_with([&"warded_start"] as Array[StringName], 2)
	check_equal(_shields(), [2, 2], "two hits each at the run's start")
	_through_a_door()
	check_equal(_shields(), [2, 2], "still up in the first chamber behind a door, and given once a world")


## One run of a perk of each group, against one with none.
func test_prices_and_the_key() -> void:
	_chambers_with([] as Array[StringName])
	_through_a_door()
	var merge: int = _rewards().merge_price_for(0, CardLevels.FIRST)
	var sale: int = _rewards().sell_price_for(0, &"fire")
	check_equal(_keys_of(0), 0, "no key without Pocket Key")
	flow.stop_run()
	_tick()
	_chambers_with([&"mergers_thumb", &"pocket_key"] as Array[StringName])
	_through_a_door()
	check_equal(_rewards().merge_price_for(0, CardLevels.FIRST), Merger.price_for(CardLevels.FIRST, 0.75), "a merge costs a quarter less")
	check(_rewards().merge_price_for(0, CardLevels.FIRST) < merge, "less than %d" % merge)
	check_equal(_rewards().sell_price_for(0, &"fire"), sale, "a sale as without a perk")
	check_equal(_keys_of(0), 1, "Pocket Key's key")
	flow.stop_run()
	_tick()
	_chambers_with([&"fences_eye"] as Array[StringName])
	_through_a_door()
	check_equal(_rewards().sell_price_for(0, &"fire"), Altars.scaled(sale, 1.5), "a sale brings half again as much")


func test_second_wind_s_potion_spare_rune_s_reroll_and_quick_revive() -> void:
	var potions: Array[int] = []
	var heard := func(stack: ItemStack, _at: Vector2, room: int) -> void:
		if stack.kind == ItemKinds.POTION:
			potions.append(room)
	events.walk_over_drop_requested.connect(heard)
	_chambers_with([&"second_wind", &"spare_rune"] as Array[StringName])
	var rerolls: int = _rerolls()
	check_equal(potions, [0], "a potion in the room the run starts in")
	_through_a_door()
	check_equal(potions, [0], "one a world, none at a door")
	events.walk_over_drop_requested.disconnect(heard)
	flow.stop_run()
	_tick()
	_chambers_with([&"quick_hands"] as Array[StringName], 2)
	check(is_equal_approx(CoopScript.hold_time(tick.sim), CoopScript.REVIVE_HOLD_TIME * 0.7), "a revive takes 30% less time")
	check_equal(rerolls, _rerolls() + 1, "Spare Rune gives one more reward reroll than a run without it")


## Lucky Start leaves NOTHING_TO_DO once a chamber run has a table it adds to. (What the map shows is the view's, and is not checked.)
func test_a_chamber_run_has_nothing_for_lucky_start() -> void:
	var run: RunDefinition = ChamberMaps.definition(registry)
	for level: ChamberRules in run.chambers:
		for rule: KindRule in level.rules.kinds:
			var kind := registry.call(&"get_resource", &"room_kinds", rule.kind) as RoomKind
			var table := registry.call(&"get_resource", &"rewards", kind.rewards) as RewardTable if kind != null and kind.rewards != &"" else null
			check(table == null or table.first_bonus == &"", "%s has a bonus for the first of it: Lucky Start does something now" % rule.kind)
