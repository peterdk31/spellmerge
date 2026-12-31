extends "res://tests/support/suite.gd"
## A party of bots plays a chamber run through (docs/milestones/chamber-runs.md, CH1d; bench/bots/bot.gd,
## "Travel"): it votes at the doors, moves on, fights, and goes home by the portal of the last room. On the
## real autoloads with a hand-made map (tests/support/hand_made_chambers.gd).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const DT: float = 1.0 / 60.0
## The most ticks the party may take to the end: seventy seconds of play.
const MOST: int = 4200
## How long the bot may take to its teammate's door: less than the count runs (`ChamberDoors.VOTE_SECONDS`,
## 480 ticks), which would take it along from anywhere.
const VOTE: int = 420

var flow: FlowScript
var tick: TickScript
var events: EventBus
var input: Node
var bots: Array[BotScript] = []
var won: Array[bool] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	bots.clear()
	won.clear()
	events.run_outcome_decided.connect(_on_ended)


func after_each() -> void:
	events.run_outcome_decided.disconnect(_on_ended)
	for bot in bots:
		bot.leave()
	flow.stop_run()
	flow.world_parent = null
	await commands_applied()


func _on_ended(as_won: bool) -> void:
	won.append(as_won)


func _party(count: int, map: ChamberMap) -> void:
	for seat in count:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, input, flow), "bot %d joins" % seat)
		bots.append(bot)
	check(flow.start_biome(0, map, ChamberMaps.fights(map, [&"ember_imp", &"ember_imp"] as Array[StringName])), "the chamber run starts")
	tick.sim.run_seed = 7


## The rooms the party was in, in order, until the run ends or `most` ticks.
func _played(most: int) -> PackedInt32Array:
	var rooms := PackedInt32Array()
	for _i in most:
		if not won.is_empty():
			break
		if flow.chamber_doors.is_on() and (rooms.is_empty() or rooms[-1] != flow.chamber_doors.room):
			rooms.append(flow.chamber_doors.room)
		tick.run(DT)
	return rooms


func test_a_party_plays_from_the_start_room_to_the_portal_home() -> void:
	# The start room, one of two fights, a shop, the boss's room.
	_party(2, ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"arena_05", &"crypt_shop", &"boss_broom"] as Array[StringName],
		[&"start", &"fight", &"fight", &"shop", &"boss"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 4)] as Array[Vector2i]))
	var rooms: PackedInt32Array = _played(MOST)
	check_equal(won, [true] as Array[bool], "the run is won (rooms: %s)" % [rooms])
	check_equal(rooms.size(), 4, "a room of each row: %s" % [rooms])
	check_equal(rooms[-1], 4, "the last is the boss's")


## The start room, two fights in a row and the boss's room, one door each.
func _row() -> ChamberMap:
	return ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"arena_05", &"boss_broom"] as Array[StringName],
		[&"start", &"fight", &"fight", &"boss"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3)] as Array[Vector2i])


## A bot joins in the first fight, comes in at once (the owner, 2026-12-30) and plays the run to its end.
func test_a_bot_joining_midway_plays_the_run_to_its_end() -> void:
	_party(1, _row())
	_play_until(func() -> bool: return flow.life.has(1, RoomLife.STARTED))
	var late := BotScript.new()
	check(late.join(1, BotScript.Mode.FIGHTER, input, flow), "a second bot joins")
	bots.append(late)
	tick.run(DT)
	check(flow.get_wizard(1) != null and (flow.get_wizard(1) as Actor).room == 1, "it is in the fight")
	_play_until(func() -> bool: return flow.chamber_doors.room == 2)
	check(flow.get_wizard(1) != null and (flow.get_wizard(1) as Actor).room == 2, "it came with the party")
	_play_until(func() -> bool: return not won.is_empty())
	check_equal(won, [true] as Array[bool], "the run is won")
	check(flow.get_wizard(1) != null, "with both")


## CH1e: a bot goes down and is carried on (its teammate votes before it can revive), and the two still
## play the run to its end.
func test_a_bot_carried_along_downed_plays_the_run_to_its_end() -> void:
	_party(2, _row())
	_play_until(func() -> bool: return flow.chamber_doors.chosen != ChamberDoors.NONE)
	var wizard := flow.get_wizard(1) as Actor
	wizard.health.take(wizard.health.health + 100.0)
	_play_until(func() -> bool: return flow.chamber_doors.room == 1)
	check(wizard.is_downed() and wizard.room == 1, "carried into the next room downed")
	_play_until(func() -> bool: return not won.is_empty())
	check_equal(won, [true] as Array[bool], "the run is won")


## Ticks until `reached` says so, MOST at most.
func _play_until(reached: Callable) -> void:
	for _i in MOST:
		if reached.call():
			return
		tick.run(DT)
	check(false, "it came to that within %d ticks" % MOST)


func test_a_bot_follows_the_door_a_teammate_stands_at() -> void:
	for door: int in [ChamberMaps.TO_FIGHT, ChamberMaps.TO_SHOP]:
		_party(1, ChamberMaps.forked())
		input.add_virtual_device(1)
		tick.run(DT)
		var doors: ChamberDoors = flow.chamber_doors
		(flow.get_wizard(1) as Actor).set_place(doors.zone_of(door).get_center())
		for _i in VOTE:
			if doors.room != ChamberMaps.START:
				break
			tick.run(DT)
		check_equal(doors.room, doors_to(door), "it came to its teammate's door")
		bots[0].leave()
		bots.clear()
		input.leave(1)
		flow.stop_run()
		await commands_applied()


func doors_to(door: int) -> int:
	return ChamberMaps.FIGHT if door == ChamberMaps.TO_FIGHT else ChamberMaps.SHOP
