extends "res://tests/support/suite.gd"
## Active relics on the d-pad's arms in a chamber run (the owner's bug of 2026-12-29: "I could only use a health
## potion on the up arrow, but I could not trigger my active relics on right, down and left"; gameplay/actor/
## inventory.gd, "Quick-use slots"): more relics than relic slots are taken, and no arm ever holds one that is not
## worn, while every one that is on an arm works: at the start, past a door, after a possession, a down and a
## revive, and a snapshot. On the real autoloads with a hand-made map (tests/support/hand_made_chambers.gd).
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const DT: float = 1.0 / 60.0
const RELICS: StringName = &"relics"
const HOVER: StringName = &"thistledown"
const VANISH: StringName = &"glimmer_cape"
const GLASS: StringName = &"singing_glass"

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var refused: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	refused.clear()
	events.inventory_refused.connect(_on_refused)


func after_each() -> void:
	events.inventory_refused.disconnect(_on_refused)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_refused(player: int, reason: String) -> void:
	refused.append([player, reason])


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _start(players: int) -> void:
	var map: ChamberMap = ChamberMaps.forked()
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, ChamberMaps.fights(map, [&"ember_imp"] as Array[StringName])), "the chamber run starts")
	tick.sim.run_seed = 7
	_ticks(2)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _take(seat: int, kind: StringName, id: StringName) -> void:
	check(_wizard(seat).inventory.add(ItemStack.of(kind, id, 9 if kind == ItemKinds.POTION else 1)), "%s taken" % id)


func _through(players: int, door: int, room: int) -> void:
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _n in 180:
		if flow.chamber_doors.room == room:
			break
		_ticks(1)
	check_equal(flow.chamber_doors.room, room, "the party came to the room")
	_ticks(60)


## Every arm of seat `seat` pressed, one after another: each is `arms`' item and is used, nothing refused.
func _all_work(seat: int, arms: Array[StringName], when: String) -> void:
	var inventory: Inventory = _wizard(seat).inventory
	_wizard(seat).health.invincible = true
	for _n in 60 * 60:
		if not inventory.is_recharging():
			break
		_ticks(1)
	check(not inventory.is_recharging(), "%s: all recharged" % when)
	for slot in Inventory.QUICK_SLOTS:
		check_equal(inventory.quick_id(slot), arms[slot], "%s: arm %d" % [when, slot])
		if arms[slot] == &"":
			continue
		var bag: StringName = inventory.quick_bag(slot)
		check(inventory.in_use(bag, arms[slot]), "%s: %s is worn" % [when, arms[slot]])
		_wizard(seat).health.health = 20.0
		var held: int = inventory.count_of(bag, arms[slot])
		refused.clear()
		events.quick_use_requested.emit(seat, slot)
		_ticks(2)
		check_equal(refused, [], "%s: %s is not refused" % [when, arms[slot]])
		var used: bool = inventory.recharge_left(bag, arms[slot]) > 0.0 if bag == RELICS else inventory.count_of(bag, arms[slot]) == held - 1
		check(used, "%s: %s is used" % [when, arms[slot]])
		# A hover (4 s) or a vanish over, so the next is not refused for it.
		_ticks(5 * 60 if bag == RELICS else 2)


func _play(players: int) -> void:
	_start(players)
	var seat: int = players - 1
	_take(seat, ItemKinds.POTION, &"healing")
	for id: StringName in [&"ember_ward", HOVER, VANISH, GLASS]:
		_take(seat, ItemKinds.RELIC, id)
	var inventory: Inventory = _wizard(seat).inventory
	check_equal(inventory.worn_relics(), [&"ember_ward", HOVER] as Array[StringName], "both slots full with the first two")
	_all_work(seat, [&"healing", HOVER, &"", &""], "at the start")
	check_equal(inventory.wear_relic(0, VANISH), Inventory.Refusal.NONE, "the vanish worn in the ward's place")
	var arms: Array[StringName] = [&"healing", HOVER, VANISH, &""]
	_through(players, ChamberMaps.TO_SHOP, ChamberMaps.SHOP)
	_all_work(seat, arms, "past a door")
	_through(players, ChamberMaps.SHOP_ON, ChamberMaps.BOSS)
	flow.stand_all_now()
	var foe := (flow.get(&"_enemies") as Array)[0] as Actor
	foe.spawn(0.0, &"")
	var held: Possession = Possession.begin(_wizard(seat), foe, 1000.0)
	check(held != null, "a foe possessed")
	_ticks(5)
	held.end()
	_ticks(60)
	_all_work(seat, arms, "after a possession")
	if players > 1:
		_wizard(0).health.invincible = true
		_wizard(seat).health.invincible = false
		_wizard(seat).health.take(_wizard(seat).health.health + 100.0)
		_ticks(60)
		check(_wizard(seat).is_downed(), "downed")
		check(Downed.of(_wizard(seat)).revive(0), "revived")
		_ticks(60)
		_all_work(seat, arms, "after a revive")
	var kept := Snapshot.take(tick.state_areas(), root)
	inventory.take_off_relic(0)
	inventory.take_off_relic(1)
	check_equal([inventory.quick_id(1), inventory.quick_id(2)], [&"", &""], "taken off, both leave their arms")
	check_equal(kept.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	_all_work(seat, arms, "after a snapshot")


func test_every_relic_on_an_arm_works_alone() -> void:
	_play(1)


func test_every_relic_on_an_arm_works_in_a_party() -> void:
	_play(2)
