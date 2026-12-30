extends "res://tests/support/suite.gd"
## The wizard at the end of the chamber run (`chambers`; docs/milestones/wizard-boss.md, "When he comes"), on the real
## autoloads: the whole run walked from its first room, every foe felled as it stands, for a party that has beaten the
## Favourite before. The Favourite's fall wins nothing, he comes as strong as it was, and his fall wins the run.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const DT: float = 1.0 / 60.0
const RUNS: Array[StringName] = [&"chambers", &"chambers_long"]

var flow: FlowScript
var tick: TickScript
var events: EventBus
var decided: Array[bool] = []
var ended: Array[bool] = []
var door_told_in: Array[int] = []
## The bosses with a bar now, by actor id, and how many had one in all.
var bars: Array[int] = []
var bars_shown: int = 0
var intros: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	intros = SessionRules.machine().boss_intros
	SessionRules.machine().boss_intros = 0
	decided.clear()
	ended.clear()
	door_told_in.clear()
	bars.clear()
	bars_shown = 0
	events.boss_shown.connect(_on_boss_shown)
	events.boss_hidden.connect(_on_boss_hidden)
	events.run_outcome_decided.connect(_on_decided)
	events.run_ended.connect(_on_ended)
	events.last_fight_door_shown.connect(_on_door)


func after_each() -> void:
	events.run_outcome_decided.disconnect(_on_decided)
	events.run_ended.disconnect(_on_ended)
	events.last_fight_door_shown.disconnect(_on_door)
	events.boss_shown.disconnect(_on_boss_shown)
	events.boss_hidden.disconnect(_on_boss_hidden)
	SessionRules.machine().boss_intros = intros
	(root.get_node("Frames") as FramesScript).hold_meta(null)
	await commands_applied()
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	await commands_applied()
	tick.begin_run()


func _on_decided(victory: bool) -> void:
	decided.append(victory)


func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	bars.append(actor)
	bars_shown += 1


func _on_boss_hidden(actor: int) -> void:
	bars.erase(actor)


## The party's room each time the line at the last fight's door is asked for.
func _on_door(standing: bool, _at: Vector2) -> void:
	if standing:
		door_told_in.append(flow.chamber_doors.room)


func _on_ended(victory: bool) -> void:
	ended.append(victory)


func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


func _leads_to_the_end() -> bool:
	for door: int in flow.chamber_doors.doors_here():
		if _map().is_end(_map().door_to(door)):
			return true
	return false


## The party through its room's first door.
func _go_on() -> bool:
	var doors: ChamberDoors = flow.chamber_doors
	var door: int = doors.doors_here()[0]
	var to: int = _map().door_to(door)
	(flow.get_wizard(0) as Actor).set_place(doors.zone_of(_map().door_at(doors.room, _map().door_socket(door))).get_center())
	for at in 300:
		if doors.room == to:
			tick.run(DT)
			return true
		tick.run(DT)
	return false


## The party's room cleared, each foe felled as it stands. How many times its own health its last boss had.
func _felled() -> float:
	var room: int = flow.chamber_doors.room
	var strength: float = 0.0
	for at in 900:
		if flow.life.has(room, RoomLife.CLEARED):
			return strength
		(flow.get_wizard(0) as Actor).health.invincible = true
		flow.stand_all_now()
		for foe: Variant in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe) and not (foe as Actor).is_dying():
				var body := foe as Actor
				if body.data.id == &"favourite":
					strength = _strength(body)
				body.die(-1)
		tick.run(DT)
	check(false, "%s is won" % _map().room_templates[room])
	return strength


## How many times its own health a body has: what its room makes of it (one player).
static func _strength(body: Actor) -> float:
	return body.health.max_health / body.data.max_health


func _until(done: Callable, ticks: int) -> void:
	for at in ticks:
		if done.call():
			return
		tick.run(DT)


func test_the_run_is_won_as_he_falls_in_the_last_room() -> void:
	var meta := RunMeta.everything()
	meta.add(RunMeta.DEEDS, &"favourite_downed")
	(root.get_node("Frames") as FramesScript).hold_meta(meta)
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	flow.run_id_to_play = RUNS[0]
	seed(0xca57)
	check(flow.start_run(0), "the run starts")
	tick.run(DT)
	var rooms: int = 0
	var strength: float = 0.0
	var before_last: int = -1
	while true:
		rooms += 1
		if _leads_to_the_end():
			before_last = flow.chamber_doors.room
		strength = _felled()
		check_equal(decided, [] as Array[bool], "nothing won in room %d" % rooms)
		if _map().is_end(flow.chamber_doors.room) or not _go_on():
			break
		# The dead go as a frame ends.
		await tree.process_frame
		check_equal(bars, [] as Array[int], "no bar of a boss left behind in room %d" % rooms)
	check(_map().is_end(flow.chamber_doors.room) and rooms > 50, "walked to its end, %d rooms" % rooms)
	check_equal(door_told_in, [before_last] as Array[int], "the line stood at the door to the Favourite, once, and at no other")
	check(bars_shown > 0, "bosses had bars on the way: %d" % bars_shown)
	check(not flow.ending.opened, "no ending")
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "and no portal home")
	(flow.get_wizard(0) as Actor).health.invincible = false
	_until(func() -> bool: return flow.last_foe.stage == LastFoe.Stage.FIGHTS and not (flow.last_foe.body as Actor).is_spawning(), 1500)
	var foe := flow.last_foe.body as Actor
	check(foe != null and foe.data.id == &"wizard", "he comes")
	if foe == null:
		return
	check(strength > 3.0 and is_equal_approx(_strength(foe), strength), "as strong as the Favourite was there: %s, %s" % [_strength(foe), strength])
	check(decided.is_empty(), "nothing won yet")
	events.crumble_requested.emit(foe.id)
	_until(func() -> bool: return flow.ending.opened, 1500)
	check(flow.ending.farewell, "the farewell")
	# All of it, with nobody to skip it.
	_until(func() -> bool: return not ended.is_empty(), 3500)
	check_equal([decided, ended], [[true] as Array[bool], [true] as Array[bool]], "won as he falls, and the party goes home")


func test_both_chamber_runs_name_him() -> void:
	for id: StringName in RUNS:
		var run := root.get_node("Registry").call(&"get_resource", &"runs", id) as RunDefinition
		check(run.last_foe == &"wizard" and run.last_foe_waits, "%s, for a party that woke him" % id)
