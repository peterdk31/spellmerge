extends "res://tests/support/suite.gd"
## The world's unlock (open-world OW12, decision 18; the owner, 2026-12-11: the Lower Vaults unlock once
## a run has downed both bosses, win or not), on the real autoloads: the Run area tells
## `unlock_gained` with the crypt's `WorldRules.bosses_unlock` once every biome's boss room of a world
## of two biomes is cleared, never before and only once; a world of one biome earns nothing; the HUD's
## save keeper writes it to the slot in play (none without a used slot); and the next run's start,
## reading that save (`Run.unlocks_now`), makes a world of three biomes.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const KeeperScript := preload("res://hud/panels/save_keeper.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const FLAG: StringName = &"world_lower_vaults"
const PREFIX: String = "user://test_world_unlock_slot_"

var run: Node
var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var _gained: Array[StringName] = []
var _slots: SaveSlots
var _keeper: KeeperScript
var _save_before: SaveFile = null


func before_each() -> void:
	run = root.get_node("Run")
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	_gained.clear()
	events.unlock_gained.connect(_on_gained)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_slots = SaveSlots.new(PREFIX)
	_clean()
	_keeper = KeeperScript.new()
	root.add_child(own(_keeper))
	_keeper.bind(events, root.get_node("Frames") as KeeperScript.FramesScript, root.get_node("Registry") as KeeperScript.RegistryScript, _slots)
	_keeper.set_process(false)
	_save_before = run.get(&"save") as SaveFile


func after_each() -> void:
	events.unlock_gained.disconnect(_on_gained)
	run.set(&"save", _save_before)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.leave(0)
	_clean()
	tick.begin_run()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


func _on_gained(flag: StringName) -> void:
	_gained.append(flag)


## A crypt run begun on `seed_value` for one player, with the unlocks the tick takes now.
func _begin(seed_value: int) -> BiomeMap:
	tick.begin_run()
	tick.sim.run_seed = seed_value
	events.run_begun.emit(&"crypt", 1)
	return run.get(&"map") as BiomeMap


## The boss rooms of `map`'s biomes (world-wide numbers), by biome.
func _boss_rooms(map: BiomeMap) -> PackedInt32Array:
	var out := PackedInt32Array()
	for biome in map.world_biomes():
		for room in range(map.first_room(biome), map.first_room(biome + 1)):
			if map.room_kinds[room] == &"boss":
				out.append(room)
				break
	return out


func test_the_unlock_is_told_once_both_bosses_are_down_and_not_before() -> void:
	var map: BiomeMap = _begin(41)
	check(map != null and map.world_biomes() == 2, "a first world holds two biomes")
	if map == null:
		return
	var bosses: PackedInt32Array = _boss_rooms(map)
	check_equal(bosses.size(), 2, "a boss room a biome")
	check_equal(run.get(&"unlock_flag"), FLAG, "the crypt's world names the Lower Vaults' flag")
	# Other rooms cleared, the second biome's boss first: nothing yet.
	events.room_cleared.emit(map.room_templates[0], 0)
	events.room_cleared.emit(map.room_templates[map.first_room(1)], map.first_room(1))
	events.room_cleared.emit(map.room_templates[bosses[1]], bosses[1])
	check_equal(_gained, [] as Array[StringName], "one boss down: nothing earned")
	events.room_cleared.emit(map.room_templates[bosses[1]], bosses[1])
	check_equal(_gained, [] as Array[StringName], "the same boss told again: still nothing")
	events.room_cleared.emit(map.room_templates[bosses[0]], bosses[0])
	check_equal(_gained, [FLAG] as Array[StringName], "both bosses down: the flag earned, win or not")
	events.room_cleared.emit(map.room_templates[bosses[0]], bosses[0])
	check_equal(_gained.size(), 1, "and only once a run")


func test_a_world_of_one_biome_earns_nothing() -> void:
	# The run area's watch on a world of one biome (its start biome alone).
	var crypt: RunDefinition = WorldWalk.crypt_holding(root.get_node("Registry"), 1)
	var world: WorldMap = WorldWalk.world_of(root.get_node("Registry"), 41, 1)
	run.set(&"map", world.combined())
	run.call(&"_watch_unlock", crypt, root.get_node("Registry").call(&"run_content"), RunUnlocks.new())
	check_equal(run.get(&"unlock_flag"), &"", "no unlock watched in a world of one biome")
	var map: BiomeMap = run.get(&"map") as BiomeMap
	for boss: int in _boss_rooms(map):
		events.room_cleared.emit(map.room_templates[boss], boss)
	check_equal(_gained, [] as Array[StringName], "its boss down: nothing earned")


func test_the_unlock_is_saved_and_the_next_world_holds_three_biomes() -> void:
	_slots.create(0)
	events.save_slot_chosen.emit(0)
	run.set(&"save", _slots.open(0))
	check(not _slots.open(0).has_flag(FLAG), "a new save has no unlock")
	var map: BiomeMap = _begin(41)
	if map == null:
		check(false, "a run begun")
		return
	for boss: int in _boss_rooms(map):
		events.room_cleared.emit(map.room_templates[boss], boss)
	check_equal(_gained, [FLAG] as Array[StringName], "earned")
	check(_slots.open(0).has_flag(FLAG), "written to the slot in play by the save keeper")
	check((run.call(&"unlocks_now") as RunUnlocks).has(FLAG), "the next run's start reads it")
	flow.stop_run()
	var next: BiomeMap = _begin(41)
	check(tick.sim.unlocks.has(FLAG), "the next run plays by it")
	check(next != null and next.world_biomes() == 3, "and its world holds three biomes (the Lower Vaults)")
	check_equal(run.get(&"unlock_flag"), &"", "earned already: nothing watched")
	for boss: int in _boss_rooms(next):
		events.room_cleared.emit(next.room_templates[boss], boss)
	check_equal(_gained.size(), 1, "its three bosses down: nothing told again")
	events.save_slot_chosen.emit(SaveSlots.NONE)


func test_no_unlock_is_written_without_a_used_slot() -> void:
	events.save_slot_chosen.emit(0)
	events.unlock_gained.emit(FLAG)
	check(not _slots.is_used(0), "an unused slot is never made by an unlock")
	_slots.create(1)
	events.save_slot_chosen.emit(1)
	events.unlock_gained.emit(FLAG)
	check(_slots.open(1).has_flag(FLAG), "the slot in play takes it")
	events.save_slot_chosen.emit(SaveSlots.NONE)
