extends RefCounted
## A biome's split fight on the real game (connected biomes CB3; tests/core/test_content_determinism.gd):
## Flow starts the split test map (tests/support/biome_maps.gd: the nave the start room, a fight in
## the antechamber west of it and one in the ossuary court east), two seats stood at the nave's two
## mouths; seat 0 walks west and seat 1 east, each casting its bolt as it goes, so the party splits
## into two sealed fights at once, every room laid, sleeping and waking on the way. `play` records
## each tick's hashes (and a snapshot after one); `resume` starts the same biome, restores the snapshot
## and plays on from the next tick, as a player joining the run would.
## Connected biomes CB11 (`special`): the rooms west and east are a shop and a fountain (the crypt's
## own, with the start room between them); seat 0, its coin stack full, walks west over the shop's shelf
## pressing A (`shelf_buy_requested` for every shelf item, each tick: one in reach is bought, paid
## from its coin stack) and, after the snapshot, drinking its potions from the inventory
## (`bag_use_requested`: it holds a max health potion from the start; the owner, 2026-11-19), seat 1,
## hurt, walks east into the fountain and draws on it.
## Keys (`treasure`; the owner, 2026-11-19: a key is the taker's own item): the room west is a
## treasure room; a key lies on seat 0's way west, which it takes into its own currency bag and
## spends at the treasure room's door as it walks into it.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const SnapshotSame := preload("res://tests/support/snapshot_same.gd")

const DT: float = 1.0 / 60.0
## The run's seed (a biome's run takes no replay's: the same in every play).
const RUN_SEED: int = 0x5eed_b10e
## CB11: the coins each player starts with, and the shop's spots (its nine zones, every altar's of
## content/rewards/shelf.tres, run-loop RL4); seat 0 asks for the things numbered below ASKS each
## tick (the altars, their items and the sign share one count; an altar's number buys nothing), and
## buys what it passes: the sigil altar's item (number 10), on the room's middle line. Under
## `InputFrame.MAX_COMMANDS` with the potions it drinks.
const FUNDS: int = 60
const SHELF: int = 9
const ASKS: int = 12
## CB11: the potions seat 0 drinks, when, and the max health potion it holds from the start.
const POTIONS: Array[StringName] = [&"healing", &"max_health"]
const DRINK_FROM: int = 12
const DRINK_EVERY: int = 10
## The fights: the antechamber's and the court's.
const WEST: Array[StringName] = [&"ember_imp", &"ember_imp"]
const EAST: Array[StringName] = [&"spitter", &"ember_imp"]

## True once a tick had both fights sealed at once (the split the test is about).
var both_sealed: bool = false
## Connected biomes CB7: the court is the boss's room (`gate`), both seats stood at the nave's east
## mouth walk east onto its bridge, and the gate opens (`gate_opened`): the party comes in together.
var gate: bool = false
var gate_opened: bool = false
## The tick the gate opened at (-1: it did not).
var gate_opened_at: int = -1
## CB11: the shop and the fountain (`special`), and whether a shelf item was bought and the pool drawn on.
var special: bool = false
var bought: bool = false
var drawn: bool = false
var drunk: bool = false
## Keys (`treasure`), whether seat 0 took the key and whether its door opened.
var treasure: bool = false
var key_taken: bool = false
var door_opened: bool = false
var problems: PackedStringArray = PackedStringArray()

var _root: Window
var _flow: FlowScript
var _tick: TickScript
var _frames: Node
var _input: Node
var _walkers: Array[Walker] = []


## A seat that walks `way` from the first tick, aiming along it, its bolt (staff 1) tapped now and
## then. It reads nothing of the game.
class Walker:
	extends FrameSource
	var way: Vector2 = Vector2.ZERO
	var tick: int = 0
	## Shelf items asked for each tick (their numbers 0 to buys - 1; 0: none).
	var buys: int = 0
	## The key of its wizard (`Actor.key`), whose potions it drinks every DRINK_EVERY ticks from
	## DRINK_FROM on; -1: it drinks none.
	var drinker: int = -1

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(way)
		frame.aim = 0 if way.x > 0.0 else InputFrame.AIM_STEPS / 2
		if tick % 24 == 5:
			frame.press(1)
		for item in buys:
			frame.add_command(&"shelf_buy_requested", [item])
		if drinker >= 0 and tick >= DRINK_FROM and tick % DRINK_EVERY == 0:
			for potion: StringName in POTIONS:
				frame.add_command(&"bag_use_requested", [&"potions", potion, drinker])
		tick += 1


func _init(root: Window, at_the_gate: bool = false, shop_and_fountain: bool = false, with_treasure: bool = false) -> void:
	_root = root
	gate = at_the_gate
	special = shop_and_fountain
	treasure = with_treasure
	_flow = root.get_node("Flow") as FlowScript
	_tick = root.get_node("Tick") as TickScript
	_frames = root.get_node("Frames")
	_input = root.get_node("PlayerInput")


## `ticks` ticks of the fight from its start, each tick's hashes in `into`; the snapshot taken after
## tick `snapshot_at` (null when none).
func play(ticks: int, snapshot_at: int, into: Desync) -> Snapshot:
	var map: BiomeMap = _start()
	if map == null:
		return null
	var registry: Object = _root.get_node("Registry")
	# Stood at the nave's two mouths, each looking out at its fight.
	(_flow.get_wizard(0) as Actor).set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST) + Vector2(24.0, 0.0))
	if gate:
		# Both at the east mouth, a little apart, walking out onto the gate's bridge.
		(_flow.get_wizard(0) as Actor).set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) - Vector2(24.0, 12.0))
	(_flow.get_wizard(1) as Actor).set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) - Vector2(24.0, 0.0))
	var snapshot: Snapshot = null
	for i in ticks:
		_tick.run(DT)
		into.capture(_tick.state_areas())
		if _flow.life.has(1, RoomLife.SEALED) and _flow.life.has(2, RoomLife.SEALED):
			both_sealed = true
		if _flow.gates.is_open(2) and _flow.life.has(2, RoomLife.SEALED) and not gate_opened:
			gate_opened = true
			gate_opened_at = i
		if special:
			var rewards: Object = _root.get_node("Rewards")
			bought = bought or (rewards.call(&"shelf") as Array).size() < SHELF and int(rewards.call(&"coins_of", 0)) < FUNDS
			var left: float = float(rewards.call(&"pool_left", 2))
			drawn = drawn or (left >= 0.0 and left < RewardsScript.POOL_HEALTH)
			var buyer: Actor = _flow.get_wizard(0) as Actor
			drunk = drunk or (buyer != null and buyer.inventory.count_of(&"potions", &"max_health") == 0)
		if treasure:
			key_taken = key_taken or LockDoors.keys_of(_flow.get_wizard(0) as Actor) > 0
			door_opened = door_opened or _flow.locks.is_open(1)
		if i == snapshot_at:
			snapshot = SnapshotSame.take(_tick.state_areas(), _root)
	_stop()
	return snapshot


## The same fight started again, `from` restored over it (taken after tick `at`), played on to tick
## `ticks` less one, each tick's hashes in `into`.
func resume(from: Snapshot, at: int, ticks: int, into: Desync) -> void:
	if _start() == null:
		return
	for problem in from.restore(_tick.state_areas(), _root):
		problems.append("restored: %s" % problem)
	for walker in _walkers:
		walker.tick = at + 1
	for _i in range(at + 1, ticks):
		_tick.run(DT)
		into.capture(_tick.state_areas())
	_stop()


func _start() -> BiomeMap:
	_stop()
	_flow.set(&"loading_enabled", false)
	_flow.set(&"intro_enabled", false)
	_walkers.clear()
	for seat in 2:
		_input.call("add_virtual_device", seat)
		var walker := Walker.new()
		walker.way = Vector2.LEFT if seat == 0 and not gate else Vector2.RIGHT
		walker.buys = ASKS if special and seat == 0 else 0
		_walkers.append(walker)
		_frames.call("set_source", seat, walker)
	var map: BiomeMap = BiomeMaps.split(_root.get_node("Registry"))
	if gate:
		map.room_kinds[2] = &"boss"
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(WEST), RoomFight.of(EAST, 2, 0, 0.25)]
	if special:
		map = BiomeMaps.split(_root.get_node("Registry"), [0, 0, 0] as Array[int], [&"crypt_shop", &"crypt_start", &"crypt_fountain"] as Array[StringName])
		map.room_kinds[1] = &"shop"
		map.room_kinds[2] = &"fountain"
		fights = [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]
	if treasure:
		map.room_kinds[1] = &"treasure"
		map.room_kinds[2] = &"fight"
		fights = [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]
	_flow.world_parent = _root
	if not _flow.start_biome(0, map, fights):
		problems.append("the biome did not start")
		return null
	_tick.sim.run_seed = RUN_SEED
	if special:
		var events: Object = EventBus.of(_root)
		events.emit_signal(&"run_stats_ruled", [StatChange.make(&"start_coins", float(FUNDS))] as Array[StatChange])
		var hurt: Actor = _flow.get_wizard(1) as Actor
		hurt.health.take(60.0)
		var buyer: Actor = _flow.get_wizard(0) as Actor
		buyer.inventory.add(ItemStack.of(ItemKinds.POTION, &"max_health", 1))
		_walkers[0].drinker = buyer.key()
	if treasure:
		# One key, lying on seat 0's way west (wherever the run's chance put the biome's own).
		var on_way: Vector2 = BiomeMaps.socket_point(_root.get_node("Registry"), map, 0, RoomSocket.Facing.WEST) + Vector2(4.0, 0.0)
		_flow.locks.key_drops = PackedInt32Array([0])
		_flow.locks.key_states = PackedByteArray([LockDoors.KEY_LYING])
		_flow.locks.key_at = PackedVector2Array([on_way])
	return map


func _stop() -> void:
	_flow.stop_run()
	_flow.world_parent = null
	for seat in 4:
		_frames.call("set_source", seat, null)
		_input.call("leave", seat)
	_tick.begin_run()
