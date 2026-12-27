extends "res://tests/support/suite.gd"
## The wizard at the end of the real run (`crypt`, five places; docs/milestones/wizard-boss.md, "When he comes"), on the
## real autoloads: the four bosses outside down and the castle's first two, a wizard walks in on the Favourite, and it falls.
##
## - a party that never beat the Favourite gets the ending, won as it falls;
## - one that has, by the host's save or a guest's, wins nothing yet: he comes, whoever is down, and only his fall wins;
## - all down in his fight is the run lost, once.

# unit-test-shards: 4

const ProgressionScript := preload("res://gameplay/progression/progression.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const DT: float = 1.0 / 60.0
const RUN: StringName = &"crypt"
const PLACE: int = 4
const SEED: int = 0xca57
const FOE: StringName = &"wizard"
const DEED: StringName = &"favourite_downed"

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var decided: Array[bool] = []
var ended: Array[bool] = []
var told: Array[StringName] = []
var chests: Array[int] = []
## The door to the last fight as last told: whether its line is asked for, and where.
var door_stands: bool = false
var door_at: Vector2 = Vector2.ZERO


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.mode = FlowScript.MODE_RUN
	SessionRules.machine().boss_intros = 0
	decided.clear()
	ended.clear()
	told.clear()
	chests.clear()
	door_stands = false
	events.last_fight_door_shown.connect(_on_door)
	events.room_rewards_due.connect(_on_rewards_due)
	events.last_foe_told.connect(_on_told)
	events.run_outcome_decided.connect(_on_decided)
	events.run_ended.connect(_on_ended)


func after_each() -> void:
	events.last_fight_door_shown.disconnect(_on_door)
	events.run_outcome_decided.disconnect(_on_decided)
	events.run_ended.disconnect(_on_ended)
	events.last_foe_told.disconnect(_on_told)
	events.room_rewards_due.disconnect(_on_rewards_due)
	(root.get_node("Frames") as FramesScript).hold_meta(null)
	# A run won asks for the hub: it stands before it is stopped, as the run is.
	await commands_applied()
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 2:
		input.call(&"leave", seat)
	await commands_applied()
	tick.begin_run()


func _on_decided(victory: bool) -> void:
	decided.append(victory)


func _on_told(who: StringName) -> void:
	told.append(who)


func _on_door(standing: bool, at: Vector2) -> void:
	door_stands = standing
	door_at = at


func _on_rewards_due(room: int, _table: StringName, _spots: PackedVector2Array) -> void:
	chests.append(room)


func _on_ended(victory: bool) -> void:
	ended.append(victory)


## The run for a party with this meta, played up to the Favourite on its feet with a wizard in its room.
func _to_the_favourite(meta: RunMeta) -> Actor:
	(root.get_node("Frames") as FramesScript).hold_meta(meta)
	flow.run_id_to_play = RUN
	for seat in 2:
		input.call(&"add_virtual_device", seat)
	seed(SEED)
	check(flow.start_run(0), "the run starts")
	tick.run(DT)
	var bosses: WorldBosses = flow.world_joins.bosses
	var map: BiomeMap = flow.biome.map
	var last: int = map.room_templates.find(&"wizards_room")
	check(last >= map.first_room(PLACE), "his room is in the castle")
	for room: int in bosses.rooms:
		if room != last:
			flow.life.set_flag(room, RoomLife.CLEARED, true)
	flow.call(&"_follow_joins")
	var middle: Vector2 = flow.biome.room_rect(last).get_center() + Vector2(0, 90)
	for at in 900:
		for seat in 2:
			if flow.get_wizard(seat) != null and not flow.life.has(last, RoomLife.STARTED):
				(flow.get_wizard(seat) as Actor).set_local_place(middle + Vector2(40 * seat, 0))
				_wizard(seat).health.heal(1000.0)
		tick.run(DT)
		var boss: Actor = _boss_in(last)
		if boss != null and not boss.is_spawning() and flow.life.has(last, RoomLife.STARTED):
			return boss
	check(false, "the Favourite stands")
	return null


func _boss_in(room: int) -> Actor:
	for enemy: Variant in flow.get(&"_enemies"):
		if is_instance_valid(enemy) and enemy is Actor and (enemy as Actor).home_room == room and (enemy as Actor).data.id == &"favourite":
			return enemy as Actor
	return null


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _until(done: Callable, ticks: int) -> void:
	for at in ticks:
		if done.call():
			return
		tick.run(DT)


func _down(seat: int) -> void:
	var health: Health = _wizard(seat).health
	_until(func() -> bool: return health.take(health.health + 1000.0, -1), 300)
	check(_wizard(seat).is_down(), "P%d is down" % (seat + 1))


## Its body goes as a frame ends (asked for outside the tick's steps; in them it goes at the tick's close).
func _crumble(boss: Actor) -> void:
	events.crumble_requested.emit(boss.id)
	await tree.physics_frame
	await tree.process_frame


func _he_fights() -> bool:
	return flow.last_foe.stage == LastFoe.Stage.FIGHTS and not (flow.last_foe.body as Actor).is_spawning()


## How many times its own health for two a body has: what its room and the party make of it.
static func _strength(body: Actor) -> float:
	return body.health.max_health / (body.data.max_health * (1.0 + body.data.health_per_player))


static func _woken() -> RunMeta:
	var meta := RunMeta.everything()
	meta.add(RunMeta.DEEDS, DEED)
	return meta


func _downs(who: StringName) -> int:
	return (root.get_node("Progression").get(&"facts") as RunFacts).value(RunFacts.BOSSES_DOWN, who)


func test_a_party_without_a_win_gets_the_ending() -> void:
	var boss: Actor = _to_the_favourite(RunMeta.everything())
	if boss == null:
		return
	check_equal(flow.biome.map.last_foe, &"", "nobody comes after it")
	check_equal(told.back(), &"", "and the views know: the ending's pictures may load")
	await _crumble(boss)
	_until(func() -> bool: return flow.ending.opened, 900)
	check(flow.ending.opened, "the ending opens")
	check_equal(flow.last_foe.stage, LastFoe.Stage.NONE, "and he does not come")
	_until(func() -> bool: return not decided.is_empty(), 600)
	check_equal(decided, [true] as Array[bool], "won")
	check_equal(_downs(&"favourite"), 1, "which wakes him for the next run")


func test_after_a_win_only_his_fall_wins() -> void:
	var boss: Actor = _to_the_favourite(_woken())
	if boss == null:
		return
	check_equal(flow.biome.map.last_foe, FOE, "settled as the run starts")
	check_equal(told.back(), FOE, "and told the views: no ending's pictures are loaded")
	var strength: float = _strength(boss)
	check(strength > 2.5, "the Favourite is as strong as so deep a room makes it: %s" % strength)
	var trial := root.get_node("Registry").call(&"get_resource", &"runs", &"wizard_trial") as RunDefinition
	check(is_equal_approx(trial.scaling.room_scale(0, 0, 2), strength), "and his trial has the same: %s" % trial.scaling.room_scale(0, 0, 2))
	await _crumble(boss)
	_until(_he_fights, 1500)
	check(_he_fights(), "he comes")
	check(not flow.ending.opened and decided.is_empty() and ended.is_empty(), "no ending, nothing won")
	check_equal(_downs(&"favourite"), 1, "the Favourite counts all the same")
	var foe := flow.last_foe.body as Actor
	check_equal(foe.data.id, FOE, "it is he")
	check_equal(chests, [] as Array[int], "and no chest of the Favourite's lies in his fight")
	check(is_equal_approx(_strength(foe), strength), "as strong as the Favourite was there: %s, %s" % [_strength(foe), strength])
	for seat in 2:
		check(flow.biome.room_rect(flow.biome.map.room_templates.find(&"wizards_room")).has_point(_wizard(seat).place()), "P%d is in the room with him" % (seat + 1))
	await _crumble(foe)
	_until(func() -> bool: return flow.last_foe.is_beaten(), 600)
	check_equal(decided, [true] as Array[bool], "won as he falls")
	check_equal(_downs(FOE), 1, "and counted")
	_until(func() -> bool: return flow.ending.opened, 1500)
	check(flow.ending.farewell, "the farewell, not the ending that picks one of them up")
	events.apply_command(&"ending_skip_requested", [0])
	_until(func() -> bool: return not ended.is_empty(), 1500)
	check_equal(ended, [true] as Array[bool], "the party goes home, won")


## The run begun for a party of two with this meta. The doorway to the Favourite's gate, shut: the room before's.
func _his_gate(meta: RunMeta) -> Rect2:
	(root.get_node("Frames") as FramesScript).hold_meta(meta)
	flow.run_id_to_play = RUN
	for seat in 2:
		input.call(&"add_virtual_device", seat)
	seed(SEED)
	check(flow.start_run(0), "the run starts")
	tick.run(DT)
	var last: int = flow.biome.map.room_templates.find(&"wizards_room")
	var door: int = flow.gates.door_rooms.find(last)
	check(door >= 0 and not flow.gates.is_open(last), "his gate is shut")
	return flow.biome.mouth_rect(flow.gates.door_bridges[door], 1 - flow.gates.door_ends[door])


func test_no_line_for_a_party_that_did_not_wake_him() -> void:
	var mouth: Vector2 = _his_gate(RunMeta.everything()).get_center()
	var last: int = flow.biome.map.room_templates.find(&"wizards_room")
	for room: int in flow.world_joins.bosses.rooms:
		if room != last:
			flow.life.set_flag(room, RoomLife.CLEARED, true)
	_hold_at(mouth)
	check(not door_stands, "the run is won as the Favourite falls: nothing to say at its gate")


func test_the_line_stands_at_the_favourites_gate_alone() -> void:
	var area: Rect2 = _his_gate(_woken())
	var gates: GatherDoors = flow.gates
	var last: int = flow.biome.map.room_templates.find(&"wizards_room")
	var mouth: Vector2 = area.get_center()
	var others: Array[int] = []
	for room: int in flow.world_joins.bosses.rooms:
		if room != last:
			others.append(room)
	for room: int in others.slice(1):
		flow.life.set_flag(room, RoomLife.CLEARED, true)
	_hold_at(mouth)
	check(not door_stands, "not while another boss stands")
	flow.life.set_flag(others[0], RoomLife.CLEARED, true)
	_hold_at(mouth)
	check(door_stands and door_at.is_equal_approx(Vector2(mouth.x, area.end.y)), "it stands under the doorway to him: %s, %s" % [door_at, area])
	_hold_at(mouth + Vector2(0, LastFightDoor.NEAR + LastFightDoor.LEAVES + 20.0))
	check(not door_stands, "not once they are away from it")
	_hold_at(mouth)
	check(door_stands, "again as they come back")
	# The whole party, still in the room before: it is read while the gate is shut.
	var inside: Vector2 = mouth - flow.biome.socket_way(_room_before(last), flow.biome.map.end_socket(gates.door_bridges[gates.door_rooms.find(last)], 1 - gates.door_ends[gates.door_rooms.find(last)])) * 60.0
	for at in 60:
		for seat in 2:
			_wizard(seat).set_local_place(inside)
		tick.run(DT)
	check(_wizard(0).room == _room_before(last) and door_stands and not gates.is_open(last), "there for all of them before the gate opens")
	gates.open(last, null)
	_hold_at(mouth)
	check(not door_stands, "and gone as the gate opens")


## The room at the other end of the bridge to room `room`'s gate.
func _room_before(room: int) -> int:
	var door: int = flow.gates.door_rooms.find(room)
	return flow.biome.map.end_room(flow.gates.door_bridges[door], 1 - flow.gates.door_ends[door])


## One of the two at `at` for a tick (the gate waits for both).
func _hold_at(at: Vector2) -> void:
	_wizard(0).set_local_place(at)
	tick.run(DT)


func test_all_down_as_the_favourite_falls_meets_him_and_may_lose_to_him() -> void:
	# A guest's save woke him, the host's never did.
	var meta := RunMeta.everything()
	meta.waking = 0b0010
	var boss: Actor = _to_the_favourite(meta)
	if boss == null:
		return
	# The Favourite's end is under way as the last of them goes down.
	_down(0)
	await _crumble(boss)
	_down(1)
	_until(_he_fights, 1500)
	check(_he_fights(), "he comes")
	check_equal(decided, [] as Array[bool], "nothing lost")
	for seat in 2:
		check(not _wizard(seat).is_down(), "P%d is on their feet" % (seat + 1))
		check_equal(_wizard(seat).health.health, _wizard(seat).health.max_health, "whole")
	for seat in 2:
		_down(seat)
	_until(func() -> bool: return not ended.is_empty(), 1500)
	check_equal(decided, [false] as Array[bool], "lost to him, told once")
	check_equal(ended, [false] as Array[bool], "the party goes home, lost: one try")
	# What a first save has done by it, off the real run's own facts.
	var progression: Node = root.get_node("Progression")
	var done: Array[StringName] = ProgressionScript.deeds_done(progression.get(&"facts") as RunFacts, RunMeta.new(), progression.get(&"deeds") as Array[DeedRule])
	check(done.has(&"run_won"), "and Lean Purse's deed is done all the same: %s" % [done])
