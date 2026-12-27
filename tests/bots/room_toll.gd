extends RefCounted
## What each room of a playtest's run cost its wizards (tests/bots/playtest.gd): the health each lost there,
## who went down, and by whose blows. A wizard on a bridge is in the room it came from.
##
##     toll.hear(events, actors)
##     toll.step(rooms, map)             # each tick: where each seat's wizard is
##     for line in toll.lines(): ...     # at the end, a line for each room that cost anything

const ActorsScript := preload("res://core/actors/actors.gd")
const LastBlowsScript := preload("res://tests/bots/last_blows.gd")
## How many of a room's attackers a line names, the hardest first.
const NAMED: int = 4

var _actors: ActorsScript = null
## The run's map as last told of: a run lost has none left when its toll is asked for.
var _map: BiomeMap = null
## By seat: the room it was last in.
var _rooms: PackedInt32Array = PackedInt32Array()
## By room: the health lost by seat, the downs by seat, and the health taken by attacker.
var _lost: Dictionary[int, PackedFloat32Array] = {}
var _downs: Dictionary[int, PackedInt32Array] = {}
var _by: Dictionary[int, Dictionary] = {}


func hear(events: EventBus, actors: ActorsScript) -> void:
	_actors = actors
	events.hit_landed.connect(_on_hit_landed)
	events.player_downed.connect(_on_player_downed)


## A new run: nothing lost yet.
func clear() -> void:
	_rooms.clear()
	_lost.clear()
	_downs.clear()
	_by.clear()


## `rooms` by seat, -1 or a place past the map's rooms (a bridge): it stays in the room it was in.
func step(rooms: PackedInt32Array, map: BiomeMap) -> void:
	_map = map
	while _rooms.size() < rooms.size():
		_rooms.append(-1)
	for seat in rooms.size():
		if rooms[seat] >= 0 and rooms[seat] < map.rooms():
			_rooms[seat] = rooms[seat]


func lost(room: int, seat: int) -> float:
	return _lost[room][seat] if _lost.has(room) else 0.0


func downs(room: int, seat: int) -> int:
	return _downs[room][seat] if _downs.has(room) else 0


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	var rooms: Array[int] = _lost.keys()
	rooms.sort()
	for room in rooms:
		var each := PackedStringArray()
		for seat in _rooms.size():
			each.append("P%d %.0f%s" % [seat + 1, lost(room, seat), " (down %d)" % downs(room, seat) if downs(room, seat) > 0 else ""])
		out.append("toll of room %d (%s, %s): %s; by %s" % [room, _map.room_templates[room], _map.room_kinds[room], ", ".join(each), ", ".join(_hardest(room))])
	return out


func _hardest(room: int) -> PackedStringArray:
	var by: Dictionary = _by.get(room, {})
	var names: Array = by.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b] or (by[a] == by[b] and a < b))
	var out := PackedStringArray()
	for who: String in names.slice(0, NAMED):
		out.append("%s %.0f" % [who, by[who]])
	return out


## The row of the room `seat` is in, or -1 (not a seat's, or in no room yet).
func _room_of(seat: int) -> int:
	if seat < 0 or seat >= _rooms.size() or _rooms[seat] < 0:
		return -1
	var room: int = _rooms[seat]
	if not _lost.has(room):
		var none := PackedFloat32Array()
		none.resize(ActorsScript.SEATS)
		_lost[room] = none
		var nobody := PackedInt32Array()
		nobody.resize(ActorsScript.SEATS)
		_downs[room] = nobody
		_by[room] = {}
	return room


func _on_hit_landed(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
	var body := target as Actor
	if body == null or not body.is_seat_body() or kind == &"heal":
		return
	var room: int = _room_of(body.seat())
	if room < 0:
		return
	_lost[room][body.seat()] += amount
	var who: String = _name_of(_actors.node_of(caster) as Actor, body)
	_by[room][who] = float(_by[room].get(who, 0.0)) + amount


func _name_of(by: Actor, hurt: Actor) -> String:
	if by == null:
		return "nobody"
	if by == hurt:
		return "itself"
	return "a teammate" if by.is_seat_body() else LastBlowsScript.name_of(by)


func _on_player_downed(seat: int) -> void:
	var room: int = _room_of(seat)
	if room >= 0:
		_downs[room][seat] += 1
