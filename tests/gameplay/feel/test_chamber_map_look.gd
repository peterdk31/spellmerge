extends "res://tests/support/suite.gd"
## A chamber run on the held Y map (docs/milestones/chamber-runs.md, CH3; gameplay/feel/chamber_map_look.gd
## in party_map_view.gd), on the real autoloads with a hand-made map: the party's room alone in its shape,
## the way it came over it, and what waits behind each of its doors.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const PartyMapViewScript := preload("res://gameplay/feel/party_map_view.gd")
const DoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DT: float = 1.0 / 60.0

var _flow: FlowScript
var _tick: TickScript
var _input: Node
var _registry: Node
var _feel: Node
var _map: PartyMapViewScript


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_registry = root.get_node("Registry")
	_feel = root.get_node("Feel")
	_map = _feel.call(&"party_map") as PartyMapViewScript
	_map.peek_after = 0.0
	_map.input = _input as InputManagerScript
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)
	_input.add_virtual_device(0)


func after_each() -> void:
	_map.peek_after = PartyMapViewScript.PEEK_AFTER
	_flow.stop_run()
	_flow.world_parent = null
	_flow.mode = FlowScript.MODE_RUN
	_input.leave(0)
	_tick.begin_run()


func _start_chambers() -> void:
	var map: ChamberMap = ChamberMaps.forked()
	check(_flow.start_biome(0, map, ChamberMaps.fights(map, [&"ember_imp"] as Array[StringName])), "the chamber run starts")
	_tick.run(DT)
	_step()


func _step(frames: int = 1) -> void:
	var views := ScreenViewsScript.new()
	views.set_single(Vector2(640.0, 360.0), Transform2D.IDENTITY, 1)
	for _frame in frames:
		_map.step(DT, root.get_node("Actors") as ActorsScript, 1, root.get_node("Projectiles").call(&"grid") as RoomGrid, views)


## The party's map as Flow would tell it with the rooms `entered` entered.
func _enter(entered: PackedInt32Array) -> void:
	var seen := PackedByteArray()
	seen.resize(4)
	for room: int in entered:
		seen[room] = PartyMapViewScript.ENTERED
	_map.call(&"_on_rooms_seen", seen, false)


func test_only_the_partys_room_is_drawn() -> void:
	_start_chambers()
	check(_map.in_chambers(), "a chamber run's map")
	check_equal([_map.draws(0), _map.draws(1), _map.draws(2)], [true, false, false], "no other room's shape")
	_enter(PackedInt32Array([0, 2]))
	_step()
	check_equal([_map.draws(0), _map.draws(2)], [false, true], "then the next one's")
	check_equal(_map.chambers().way_length(), 2, "and the way there: only the rooms entered")


func test_a_biome_keeps_its_own_map() -> void:
	var map: BiomeMap = BiomeMaps.split(_registry)
	check(_flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	_tick.run(DT)
	_step()
	check(not _map.in_chambers(), "bridges: no chamber run")


## An open map never changes room under the player's eyes: it shuts, then opens on the next.
func test_an_open_map_shuts_before_it_shows_the_next_room() -> void:
	_start_chambers()
	_input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	_step(60)
	check_equal(_map.stage_of(0), PartyMapViewScript.OPEN_STAGES, "open")
	check_equal(_map.chambers().doors().size(), 2, "with its doors")
	# Regression (review): the move forgets the world's doors, and an open map's all went in one frame.
	EventBus.of(_feel).chamber_door_shown.emit(-1, Rect2(), Vector2.ZERO, &"", false, 0)
	await process_frame
	check_equal((_feel.call(&"chamber_doors") as DoorLooksScript).doors(), 0, "the world's doors are forgotten")
	_step()
	check_equal(_map.chambers().doors().size(), 2, "the open map keeps its room's as the world's go")
	_enter(PackedInt32Array([0, 1]))
	var jumped: bool = false
	var opened: bool = false
	for _frame in 120:
		var before: int = _map.chambers().room
		var open: bool = _map.stage_of(0) > 0
		_step()
		jumped = jumped or (open and _map.chambers().room != before)
		opened = opened or (_map.chambers().room == 1 and _map.stage_of(0) == PartyMapViewScript.OPEN_STAGES)
	_input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
	check(not jumped, "never while open")
	check(opened, "open again on the next room")


func test_a_boss_ends_a_line_of_the_way() -> void:
	_start_chambers()
	_enter(PackedInt32Array([0, 1, 3]))
	_step()
	var cells: Array[Vector2i] = [_map.chambers().cell_of(0), _map.chambers().cell_of(1), _map.chambers().cell_of(2)]
	check_equal(cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i], "a level's chambers on one line, its boss the last")


## Each door's icon stands outside its wall and inside the map.
func test_the_doors_icons_lie_round_the_room() -> void:
	_start_chambers()
	var doors: Array[DoorLooksScript.Door] = (_feel.call(&"chamber_doors") as DoorLooksScript).all()
	check_equal(doors.size(), 2, "both doors told")
	var room: Rect2 = (root.get_node("Projectiles").call(&"grid") as RoomGrid).place_rect(0)
	var area: Rect2 = _map.chambers().area_of(room, PartyMapViewScript.MAP_CELL)
	for door: DoorLooksScript.Door in doors:
		var at: Vector2 = _map.chambers().door_point(door, PartyMapViewScript.MAP_CELL)
		check((at - door.area.get_center()).dot(door.way) > door.area.size.dot(door.way.abs()) * 0.5, "out past the lip")
		check(area.encloses(Rect2(at, Vector2.ZERO).grow(_map.chambers().SIDE * 0.5 * PartyMapViewScript.MAP_CELL)), "whole on the map: %s in %s, the room %s" % [at, area, room])


## Feel itself runs them: the start room's doors, lit from the first, have their signs, and their sounds a
## player.
func test_feel_steps_the_signs_and_plays_the_sounds() -> void:
	_start_chambers()
	for _frame in 30:
		await process_frame
	var looks := _feel.call(&"chamber_doors") as DoorLooksScript
	check_equal(looks.light_of(looks.all()[0].number), 1.0, "a door lit")
	check_equal(int((_feel.call(&"chamber_signs") as Node).call(&"signs")), 2, "a sign a door")
	check(looks.wizard_of(0).is_finite(), "where the wizard stands is told, for the signs to keep off")
	check_equal(looks.sound, Callable(_feel, &"_play"), "Feel plays their sounds")


## Regression (review): the line from a chamber to the next lay hidden under the icon before it.
func test_the_ways_line_lies_between_two_icons() -> void:
	var look: Object = _map.chambers()
	var line: Rect2 = look.step_line()
	var half: float = look.SIDE * 0.5
	check(line.position.x >= half - look.STEP and line.end.x <= -half and line.size.x >= 1.0, "%s, icons %s a side, %s apart" % [line, look.SIDE, look.STEP])
