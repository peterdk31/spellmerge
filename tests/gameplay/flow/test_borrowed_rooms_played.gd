extends "res://tests/support/suite.gd"
## A borrowed room played (`MapRules.borrows`, docs/milestones/graveyard.md, GY6), on the real
## autoloads: a run of the Vaults and the made-up moor (tests/support/borrowing_biome.gd), started as
## any run. The moor's borrowed rooms say they stand in the moor: their foes spawn in its style, their
## music and ambience are its own, their template's look stays the crypt's; and the map comes back
## through a snapshot with its biomes' ids.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const BorrowingBiome := preload("res://tests/support/borrowing_biome.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const BiomeSoundScript := preload("res://gameplay/feel/biome_sound.gd")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: Node
var input: Node
var registry: Node
var _run_id: StringName = &""


func before_each() -> void:
	super.before_each()
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick")
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	BorrowingBiome.add_to(registry)
	_run_id = flow.run_id_to_play
	flow.run_id_to_play = BorrowingBiome.RUN
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.call(&"add_virtual_device", 0)
	tick.call(&"begin_run")
	# The run's seed is the machine's chance (`SimSeed.fresh`): pinned.
	seed(0x6706)
	check(flow.start_run(0), "the moor's run starts")
	tick.call(&"run", DT)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = _run_id
	input.call(&"leave", 0)
	BorrowingBiome.remove_from(registry)
	tick.call(&"begin_run")
	super.after_each()


## The first room of `map`'s moor whose template is (`borrowed`) the crypt's, or else its own, and whose
## kind names no music of its own.
func _moor_room(map: BiomeMap, borrowed: bool) -> int:
	for room in range(map.first_room(1), map.rooms()):
		var kind := registry.call(&"get_resource", &"room_kinds", map.room_kinds[room]) as RoomKind
		if map.biome_of(room) == 1 and (_biome_of(map.room_templates[room]) == BorrowingBiome.LENDER) == borrowed and kind.music == null and kind.air == null:
			return room
	return -1


func _biome_of(template: StringName) -> StringName:
	return (registry.call(&"get_resource", &"rooms", template) as RoomBase).biome


func test_a_borrowed_room_is_of_the_biome_it_stands_in() -> void:
	var map: BiomeMap = flow.biome.map
	var borrowed: int = _moor_room(map, true)
	var own_room: int = _moor_room(map, false)
	check(borrowed >= 0 and own_room >= 0, "the moor has a borrowed room and one of its own")
	if borrowed < 0 or own_room < 0:
		return
	# Its foes spawn in the moor's style, the Vaults' in theirs.
	var style := SpawnStyle.from_default()
	style.id = &"moor_style"
	style.biomes = [BorrowingBiome.BIOME] as Array[StringName]
	registry.call(&"add", SpawnStyle.FOLDER, style)
	check_equal(flow.spawn_style_for(EnemyBase.new(), borrowed), style, "a foe in the borrowed room spawns as the moor's")
	check_equal(flow.spawn_style_for(EnemyBase.new(), own_room), style, "as in its own")
	check(flow.spawn_style_for(EnemyBase.new(), 0) != style, "and not in the Vaults")
	for bridge in map.bridges():
		if map.biome_of(map.end_room(bridge, 0)) == 1 and map.join_of(bridge) == BiomeMap.JOIN_NONE:
			check_equal(flow.spawn_style_for(EnemyBase.new(), map.rooms() + bridge), style, "and on a bridge of the moor's")
			break
	# Stood as Flow stands them: one of the room's own foes, and one with no home room (an add).
	var foe := registry.call(&"get_resource", &"enemies", BorrowingBiome.named(&"bone_husk")) as EnemyBase
	var middle: Vector2 = flow._world_local(flow.biome.room_rect(borrowed).get_center())
	for home: int in [borrowed, RoomGrid.NO_PLACE]:
		var body: Actor = flow._stand_enemy(flow.world, foe, middle, true, &"", home == RoomGrid.NO_PLACE, home)
		check(body != null and body.spawn_style == style.id, "a foe stood there (home %d) spawns in the moor's style" % home)
	registry.call(&"remove", SpawnStyle.FOLDER, style.id)
	# Its sound is the moor's, walked into as the game's own hearing follows it.
	var hearing: RoomHearingScript = root.get_node("Feel").call(&"room_hearing") as RoomHearingScript
	var grid: RoomGrid = flow.projectiles.grid()
	var theirs := registry.call(&"get_resource", &"rooms", BorrowingBiome.named(&"arena_02")) as RoomBase
	var crypts := registry.call(&"get_resource", &"rooms", map.room_templates[0]) as RoomBase
	hearing.step(flow.actors, 0, grid)
	check(hearing.followed() == 0 and hearing.music() == crypts.music and hearing.air() == crypts.ambience, "the Vaults sound as the crypt")
	for room: int in [own_room, borrowed]:
		Actor.set_place_of(flow.get_wizard(0) as Actor, flow.biome.room_rect(room).get_center())
		hearing.step(flow.actors, 0, grid)
		check_equal(hearing.followed(), room, "the music follows into room %d (%s)" % [room, map.room_templates[room]])
		check(hearing.music() == theirs.music, "room %d plays the moor's music" % room)
		check(hearing.air() == theirs.ambience, "room %d has the moor's ambience" % room)


func test_the_map_comes_back_through_a_snapshot() -> void:
	var map: BiomeMap = flow.biome.map.copy()
	check(map.biome_ids.has(BorrowingBiome.BIOME), "the map names the moor")
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot: Snapshot = Snapshot.take(areas, root)
	flow.biome.map.biome_ids.clear()
	snapshot.restore(tick.call(&"state_areas"), root)
	check(flow.biome.map.same_as(map), "the map is the snapshot's, its biomes' ids too")


## A biome's sound is what most of its own rooms name; its walkways do not count, a room with none
## neither.
func test_a_biome_sounds_as_most_of_its_rooms() -> void:
	var few := MusicTrack.new()
	var most := MusicTrack.new()
	var rooms: Array[Resource] = []
	for row: Array in [[few, false], [null, false], [most, false], [few, true], [few, true], [most, false]]:
		var room := RoomBase.new()
		room.biome = &"fen"
		room.music = row[0]
		room.walkway = row[1]
		rooms.append(room)
	var sound: BiomeSoundScript = BiomeSoundScript.of(rooms, &"fen")
	check(sound.music == most, "the track most of its rooms name")
	check(sound.ambience == null, "no ambience named: none")
	check(BiomeSoundScript.of(rooms, &"moor").music == null, "nor of a biome with no rooms")
