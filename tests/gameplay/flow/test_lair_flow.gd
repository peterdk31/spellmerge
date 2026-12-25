extends "res://tests/support/suite.gd"
## The mini boss lair in play (the owner, 2026-12-08), on the real autoloads, in CB3's split test map
## (tests/support/biome_maps.gd) with the crypt's lair (`crypt_lair`, kind `lair`) west of the start
## room and the stand-in mini boss (tests/support/stand_in_mini_boss.gd) in it: hidden behind cracked
## rock as a secret room is; once found and entered it seals behind the party like a fight room, the
## mini boss stands at once and its health bar is told with its name; nobody teleports out while it is
## sealed; it opens when the mini boss is down, and each wizard's chest rolls from the `lair` table.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const StandInMiniBoss := preload("res://tests/support/stand_in_mini_boss.gd")
const DT: float = 1.0 / 60.0
const WEST: int = 1
const EAST: int = 2
const LAIR_ROOM: StringName = &"crypt_lair"

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var due: Array = []
var shown: Array = []
var _sources: Array[FrameSource] = []


## A seat's frames: nothing pressed.
class Still:
	extends FrameSource

	func fill_frame(_frame: InputFrame, _delta: float) -> void:
		pass


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	StandInMiniBoss.register(registry, StandInMiniBoss.make(registry))
	due.clear()
	shown.clear()
	_sources.clear()
	events.connect("room_rewards_due", _on_due)
	events.connect("boss_shown", _on_boss)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("room_rewards_due", _on_due)
	events.disconnect("boss_shown", _on_boss)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		frames.call("set_source", seat, null)
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	tick.begin_run()


func _on_due(room: int, table: StringName, _spots: PackedVector2Array) -> void:
	due.append([room, table])


func _on_boss(actor: int, boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	shown.append([actor, boss_name])


func _start(players: int) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [LAIR_ROOM, BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName])
	map.room_kinds[WEST] = &"lair"
	map.room_kinds[EAST] = &"fight"
	for seat in players:
		input.add_virtual_device(seat)
		var still := Still.new()
		_sources.append(still)
		frames.call("set_source", seat, still)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of([StandInMiniBoss.ID] as Array[StringName]), RoomFight.of([&"ember_imp"] as Array[StringName])]
	check(flow.start_biome(0, map, fights), "the biome starts")
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _grid() -> RoomGrid:
	return root.get_node("Projectiles").call(&"grid") as RoomGrid


func _put(seat: int, at: Vector2) -> void:
	(flow.get_wizard(seat) as Actor).set_place(at)
	_ticks(2)


## The rock's mouth broken open by its own element.
func _find_secret() -> void:
	var mouth: Rect2 = flow.locks.mouth_of(0)
	events.emit_signal("floor_touched", 0, flow.locks.element_of(WEST), mouth.get_center() + Vector2(20.0, 0.0), 8.0, 0)
	_ticks(1)


## The bodies of `room` no seat drives.
func _foes_in(room: int) -> Array[Actor]:
	var found: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body != null and is_instance_valid(body) and body.room == room and (body.controller == null or body.controller.seat < 0):
			found.append(body)
	return found


func test_the_lair_seals_on_entering_and_opens_with_its_mini_boss_down() -> void:
	var map: BiomeMap = _start(2)
	_ticks(1)
	check(not flow.locks.is_open(WEST), "the lair is hidden behind its rock as a secret room is")
	_find_secret()
	check(flow.locks.is_open(WEST), "found: its rock broken")
	check(not flow.life.has(WEST, RoomLife.SEALED), "not sealed before anyone enters")
	var inside: Vector2 = BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) - RoomSocket.way(RoomSocket.Facing.EAST) * 40.0
	_put(0, inside)
	check(flow.life.has(WEST, RoomLife.STARTED) and flow.life.has(WEST, RoomLife.SEALED), "entered: its fight starts and seals it")
	check(_grid().is_sealed(WEST), "its doorway shut behind the party, as a fight room's")
	var foes: Array[Actor] = _foes_in(WEST)
	check_equal(foes.size(), 1, "the mini boss stands at once")
	if foes.is_empty():
		return
	var boss: Actor = foes[0]
	check_equal(boss.data.id, StandInMiniBoss.ID, "the mini boss picked by data")
	check(not shown.is_empty() and shown.back()[0] == boss.id and shown.back()[1] == StandInMiniBoss.NAME, "its health bar told with its name: %s" % [shown])
	check_equal(boss.players, 2, "counted for the two wizards in play")
	check(is_equal_approx(boss.health.max_health, boss.data.health_for(2, boss.stat_scale)), "its health scaled by the players as a boss's is (health_per_player)")
	check(boss.health.max_health > boss.data.health_for(1, boss.stat_scale), "more with two players than with one")
	check(not MapTeleport.calm(WEST, flow.life), "nobody teleports out of the sealed lair")
	check(due.filter(func(row: Array) -> bool: return row[0] == WEST).is_empty(), "no chest while it stands")
	events.emit_signal("enemy_died", 0, boss, boss.position, -1)
	boss.get_parent().remove_child(boss)
	boss.free()
	_ticks(2)
	check(flow.life.has(WEST, RoomLife.CLEARED) and not flow.life.has(WEST, RoomLife.SEALED), "its mini boss down: cleared and opened")
	check(not _grid().is_sealed(WEST), "its doorway open again")
	check(MapTeleport.calm(WEST, flow.life), "a cleared lair is calm")
	check(due.has([WEST, &"lair"]), "each wizard's chest rolled from the lair's table: %s" % [due])
