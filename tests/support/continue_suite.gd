extends "res://tests/support/suite.gd"
## What the tests of saved runs share (run saves, docs/milestones/run-saves.md): the game's services listened
## to, a fresh game, a run that goes on from its bytes, and two saves compared.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const FreshGame := preload("res://tests/support/fresh_game.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0
## What the clock alone changes: a continued run's counts from nothing again.
const CLOCKED: PackedStringArray = ["start.ticks", "run.tally.began_at"]

var flow: FlowScript
var events: EventBus
var tick: TickScript
var rewards: RewardsScript
## Every run told for a save, in order, as its bytes, and the room it was told in.
var _told: Array[PackedByteArray] = []
var _rooms: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	_told.clear()
	_rooms.clear()
	_find()


## The services as they are now, listened to.
func _find() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	rewards = root.get_node("Rewards") as RewardsScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.loading_enabled = false
	events.run_checkpoint_told.connect(_on_told)


func after_each() -> void:
	events.run_checkpoint_told.disconnect(_on_told)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		root.get_node("PlayerInput").call(&"leave", seat)
	tick.begin_run()


func _on_told(checkpoint: RunCheckpoint) -> void:
	_told.append(checkpoint.encode())
	check_equal(checkpoint.problem, "", "all of the run can be kept")
	_rooms.append(int(_records(_told.back())["party"]["room"]))


func _fresh() -> void:
	flow.stop_run()
	events.run_checkpoint_told.disconnect(_on_told)
	flow.world_parent = null
	FreshGame.restart(root)
	_find()


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## A run of `run_id` started by `players`.
func _start_run(run_id: StringName, players: int, run_seed: int) -> void:
	for seat in players:
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	root.get_node("Frames").set(&"_seed_ahead", run_seed)
	flow.run_id_to_play = run_id
	check(flow.start_run(0), "the run starts")
	_ticks(2)


## The saved run in `bytes` goes on in this game, `players` joined.
func _continue(bytes: PackedByteArray, players: int) -> void:
	for seat in players:
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	var read := RunCheckpoint.new()
	check_equal(read.decode(bytes), "", "the save is read")
	events.run_checkpoint_chosen.emit(read)
	events.run_continue_requested.emit(0)
	check(flow.state == FlowScript.State.RUNNING, "the run goes on")


## The wizards given something of every kind, hurt and half spent.
func _give_things() -> void:
	var registry: Object = root.get_node("Registry")
	var rules := registry.call(&"get_resource", StaffRoll.FOLDER, &"rare") as StaffRollRules
	var staff: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(tick.sim, &"test_continue", 0, 0))
	var held: Inventory = _wizard(0).inventory
	check(held.give_or_drop(staff), "a rolled staff")
	check(held.give_or_drop(ItemStack.card(&"bolt", 3, 2)), "cards of a higher level")
	held.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 41))
	for number: int in held.staff_mana():
		held.set_staff_mana(number, 12.5)
	_wizard(0).health.grow(25.0)
	_wizard(0).health.reset(33.25)


## A chamber run's map.
func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


## A chamber run started by `players`.
func _start(players: int, run_seed: int = 5) -> void:
	_start_run(ChamberMaps.RUN, players, run_seed)


## The party plays the room it is in to its end (every foe felled as it stands), then goes through its first
## door: each step on its own count of ticks, so two games do the same.
func _play_on(players: int) -> void:
	var here: int = flow.chamber_doors.room
	for seat in players:
		_wizard(seat).health.invincible = true
	for _at in 600:
		if flow.life.has(here, RoomLife.CLEARED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	check(flow.life.has(here, RoomLife.CLEARED), "room %d is won" % here)
	_ticks(30)
	var door: int = flow.chamber_doors.doors_here()[0]
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _at in 300:
		if flow.chamber_doors.room != here:
			break
		tick.run(DT)
	check_equal(flow.chamber_doors.room, _map().door_to(door), "the party went on")
	for seat in players:
		_wizard(seat).health.invincible = false
	for _at in 60:
		if flow.life.has(flow.chamber_doors.room, RoomLife.ENTERED):
			break
		tick.run(DT)


func _records(bytes: PackedByteArray) -> Dictionary:
	return (JSON.parse_string(bytes.get_string_from_ascii()) as Dictionary)["records"]


## A number as a save writes it.
func _number(value: Variant) -> float:
	return String(value).trim_prefix("x").hex_decode().decode_double(0) if typeof(value) == TYPE_STRING else float(value)


## Where `a` and `b` (a save's values) differ, one line each. A staff's mana may be a tick's more: a
## continued party stands a tick in its room before it is entered.
func _differences(a: Variant, b: Variant, path: String, out: PackedStringArray) -> void:
	if CLOCKED.has(path) or out.size() > 20:
		return
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for key: String in a:
			_differences(a[key], b.get(key), key if path == "" else "%s.%s" % [path, key], out)
	elif typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY and (a as Array).size() == (b as Array).size():
		for at in (a as Array).size():
			_differences(a[at], b[at], "%s[%d]" % [path, at], out)
	elif path.ends_with(".mana") and absf(_number(a) - _number(b)) < 1.0:
		return
	elif typeof(a) != typeof(b) or a != b:
		out.append("%s: %s, not %s" % [path, str(b).left(80), str(a).left(80)])


func _check_same(went_on: PackedByteArray, continued: PackedByteArray, what: String) -> void:
	var out := PackedStringArray()
	_differences(_records(went_on), _records(continued), "", out)
	check(out.is_empty(), "%s:\n%s" % [what, "\n".join(out)])


# --- A world walked --------------------------------------------------------------------------

## The rooms of the first place in the order a party may walk them: from the start room, the boss's last.
func _way() -> PackedInt32Array:
	var found := PackedInt32Array([0])
	var at: int = 0
	while at < found.size():
		for next: int in flow.biome.map.neighbours(found[at]):
			if next < flow.biome.map.first_room(1) and not found.has(next):
				found.append(next)
		at += 1
	var boss: int = flow.world_joins.bosses.rooms[0]
	found.remove_at(found.find(boss))
	found.append(boss)
	return found.slice(1)


## The whole party comes into `room`, whatever shuts it opened first; its fight, if it has one, is won.
func _visit(room: int, players: int, win: bool = true) -> void:
	var grid: RoomGrid = flow.projectiles.grid()
	if flow.locks.rule_of(room) != LockDoors.RULE_NONE:
		flow.locks.open(room, grid)
	if flow.gates.rule_of(room) != GatherDoors.RULE_NONE:
		flow.gates.open(room, grid)
	for seat in players:
		_wizard(seat).health.invincible = true
		events.map_teleport_requested.emit(seat, room)
	var spot: Vector2 = MapTeleport.spot_in(flow.biome.room_places(room), flow.biome.room_rect(room))
	for _at in 120:
		if flow.call(&"_ready_to_move", spot):
			break
		tick.run(DT)
	for seat in players:
		_wizard(seat).set_place(spot + Vector2(20.0 * seat, 0.0))
	for _at in 60:
		if flow.life.has(room, RoomLife.ENTERED):
			break
		tick.run(DT)
	check(flow.life.has(room, RoomLife.ENTERED), "room %d (%s) is entered" % [room, flow.biome.map.room_kinds[room]])
	if win:
		_win(room)


func _win(room: int) -> void:
	for _at in 900:
		if flow.life.has(room, RoomLife.CLEARED) or not flow.life.has(room, RoomLife.STARTED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	_ticks(30)
