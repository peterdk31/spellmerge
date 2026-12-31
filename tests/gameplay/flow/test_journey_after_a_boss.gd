extends "res://tests/support/suite.gd"
## The journey after a real boss (docs/milestones/journey-map.md): a chamber run's first place walked to its end by
## four, on the real autoloads and the real HUD. It comes only once the party leaves the boss's room by its door, so
## after the chests, the pick of staffs and the boss's fall; and who still has a menu open then has it closed.
# It runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const SEATS: int = 4
## Whose reward menu is open as the party leaves, and the half that takes it through the door.
const READER: int = 2
const LEAVERS: Array[int] = [0, 1]

var flow: FlowScript
var events: EventBus
var tick: TickScript
## What happened, in order: &"boss" (a boss fell), &"chests", &"staffs", &"journey".
var told: Array[StringName] = []
var _intros: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_intros = SessionRules.machine().boss_intros
	SessionRules.machine().boss_intros = 0
	events.room_rewards_due.connect(_on_chests)
	events.room_staffs_due.connect(_on_staffs)
	events.journey_opened.connect(_on_journey)


func after_each() -> void:
	events.room_rewards_due.disconnect(_on_chests)
	events.room_staffs_due.disconnect(_on_staffs)
	events.journey_opened.disconnect(_on_journey)
	SessionRules.machine().boss_intros = _intros
	SessionRules.machine().screen_waits = 0
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in SEATS:
		root.get_node("PlayerInput").call(&"leave", seat)
	tick.begin_run()


func _on_chests(_room: int, _table: StringName, _spots: PackedVector2Array) -> void:
	told.append(&"chests")


func _on_staffs(_room: int, _spots: PackedVector2Array) -> void:
	told.append(&"staffs")


func _on_journey(_places: Array[StringName], from: int, _to: int, _fresh: bool, _staffs: Array[StringName]) -> void:
	if from >= 0:
		told.append(&"journey")


func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


func _ticks(count: int) -> void:
	for _at in count:
		tick.run(DT)


## The room won: each foe falls as it stands.
func _win(room: int) -> bool:
	for seat in SEATS:
		(flow.get_wizard(seat) as Actor).health.invincible = true
	for _at in 10 * SECOND:
		if flow.life.has(room, RoomLife.CLEARED):
			return true
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	return false


## Through a door to the next room: `seats` go to it, the others stay where they are.
func _leave(seats: Array[int]) -> bool:
	var doors: ChamberDoors = flow.chamber_doors
	var here: int = doors.room
	for seat in seats:
		(flow.get_wizard(seat) as Actor).set_place(doors.zone_of(doors.doors_here()[0]).get_center())
	for _at in 60 * SECOND:
		if doors.room != here:
			return true
		tick.run(DT)
	return false


func test_the_journey_comes_after_all_a_boss_leaves_and_closes_every_menu() -> void:
	var hud: HudScript = root.get_node("Hud") as HudScript
	var screen: JourneyScreen = hud.find_child("Journey", true, false) as JourneyScreen
	for seat in SEATS:
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	flow.run_id_to_play = ChamberMaps.RUN
	SessionRules.machine().screen_waits = 1
	seed(4)
	check(flow.start_run(0), "the chamber run starts")
	flow.screen_wait.clear(tick.sim)
	tick.run(DT)
	var last: int = _map().first_room(1) - 1
	while flow.chamber_doors.room != last:
		var here: int = flow.chamber_doors.room
		if not _win(here) or not _leave([0, 1, 2, 3] as Array[int]):
			check(false, "room %d is left behind" % here)
			return
		tick.run(DT)
	check(not told.has(&"journey"), "no journey on the way inside a place")
	told.clear()
	check(_win(last), "the boss is beaten")
	_ticks(8 * SECOND)
	check(told.has(&"chests"), "its chests are there")
	check(not told.has(&"journey") and not tick.sim.is_stopped(), "nothing comes over them: the party takes its time")
	hud.get_reward(READER).open_menu()
	check(hud.get_reward(READER).is_open(), "one still reads what the chest holds")
	screen.enabled = true
	screen.settings = SettingsFile.new("user://test_journey_after_a_boss.cfg")
	check(_leave(LEAVERS), "half the party takes it on")
	check_equal(told[-1], &"journey", "now the journey, last of all")
	check(tick.sim.stopped_for(Sim.JOURNEY) and screen.is_showing(), "the game stands for it")
	for seat in SEATS:
		check(not hud.get_reward(seat).is_open(), "seat %d has no menu open under it" % seat)
	screen.clear()
	screen.enabled = false
	events.journey_walked_requested.emit(3, 1)
	tick.run(DT)
	check(not tick.sim.is_stopped(), "any player's word lets it go on")
