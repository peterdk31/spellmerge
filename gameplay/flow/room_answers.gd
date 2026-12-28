class_name RoomAnswers
extends RefCounted
## What of a room answers its party (docs/milestones/wizards-castle.md, "Your light"), told by the props' own data:
##
## - **Coming in** (`PropStates.on_entry`): of the props with the same states, the one nearest to a wizard who
##   stands in the room as it is entered goes into that state: a dark hall's candle by the door is lit, whichever
##   door that is, so no room starts at nothing.
## - **Its fight won** (`PropStates.on_cleared`): every one of them goes into that state, in a wave outward from where the last foe
##   fell that reaches the farthest after WAVE_SECONDS: every candle lights, and nobody searches a black room for the way out.
##   A kind the fallen body sets itself (`EnemyBase.death_props`, by `PropCalls`) is left to it.
##
## Flow tells it both and steps it (it holds one). Its state is a row for each room with a foe fallen in it, until its
## wave is over; the props' states are their own.

const ActorsScript := preload("res://core/actors/actors.gd")
## Seconds from the last foe's fall till the farthest prop has answered.
const WAVE_SECONDS: float = 1.0
## `since` of a room whose fight goes on.
const FIGHTS: float = -1.0

## Each row's room, where a foe fell last in it, and the seconds since it was won (FIGHTS: it is not yet).
var rooms: PackedInt32Array = PackedInt32Array()
var fell_at: PackedVector2Array = PackedVector2Array()
var since: PackedFloat64Array = PackedFloat64Array()
## Who fell in it (actor ids), and how the air breaks as it is won (`ClearedAir`: the last fallen's, null for a room's).
var fallen: Array[PackedInt32Array] = []
var breaks: Array[ShotShatter] = []


## The props among `bodies` that stand in `room` answer the wizards of `wizards` in it.
static func came_in(room: int, bodies: Array[Node], wizards: Array[Node2D]) -> void:
	# By an engine type: a step may not put a node of the tree into a container typed by a script
	# (core/sim/README.md, "Refused").
	var nearest: Dictionary[PropStates, Node] = {}
	var how_near: Dictionary[PropStates, float] = {}
	for body: Node in bodies:
		# (A fallen body may be freed already, and a freed one cannot be handed to a typed function.)
		if not is_instance_valid(body):
			continue
		var prop: Actor = _answering(body, room)
		if prop == null or prop.state_triggers.states.on_entry == &"" or not prop.state_triggers.in_first_state():
			continue
		var states: PropStates = prop.state_triggers.states
		var far: float = _far_from(prop, room, wizards)
		if far < how_near.get(states, INF):
			how_near[states] = far
			nearest[states] = prop
	for states: PropStates in nearest:
		(nearest[states] as Actor).state_triggers.enter(states.on_entry)


## A foe fell at `at` in `room`: the last one's place is where the wave begins. Its actor id (NONE: not known), and how
## the air of the room breaks once it is won (a boss's; null: as it did, a room's where no boss fell).
func fell(room: int, at: Vector2, id: int = ActorsScript.NONE, shatter: ShotShatter = null) -> void:
	var row: int = rooms.find(room)
	if row < 0:
		_add(room, at, FIGHTS)
		row = rooms.size() - 1
	elif since[row] < 0.0:
		fell_at[row] = at
	else:
		return
	if id != ActorsScript.NONE and not fallen[row].has(id):
		fallen[row].append(id)
	# (A boss's helpers crumble after it: the room breaks as the boss did.)
	if shatter != null:
		breaks[row] = shatter


## The fight of `room` is won; the wave begins at `middle` when no foe was seen to fall in it.
func won(room: int, middle: Vector2) -> void:
	var row: int = rooms.find(room)
	if row < 0:
		_add(room, middle, 0.0)
	else:
		since[row] = 0.0


## Each wave on by `delta`, over the props among `bodies` but those `calls` are still to set (null: none).
func step(delta: float, bodies: Array[Node], calls: PropCalls = null) -> void:
	for row in range(rooms.size() - 1, -1, -1):
		if since[row] < 0.0:
			continue
		since[row] += delta
		_wave(row, bodies, calls)
		if since[row] >= WAVE_SECONDS:
			rooms.remove_at(row)
			fell_at.remove_at(row)
			since.remove_at(row)
			fallen.remove_at(row)
			breaks.remove_at(row)


func clear() -> void:
	rooms.clear()
	fell_at.clear()
	since.clear()
	fallen.clear()
	breaks.clear()


func _add(room: int, at: Vector2, seconds: float) -> void:
	rooms.append(room)
	fell_at.append(at)
	since.append(seconds)
	fallen.append(PackedInt32Array())
	breaks.append(null)


## Every prop of the row's room the wave has reached goes into its state.
func _wave(row: int, bodies: Array[Node], calls: PropCalls) -> void:
	# By an engine type, as `came_in`'s.
	var answering: Array[Node] = []
	var farthest: float = 0.0
	for body: Node in bodies:
		if not is_instance_valid(body):
			continue
		var prop: Actor = _answering(body, rooms[row])
		if prop != null and prop.state_triggers.states.on_cleared != &"" and not (calls != null and calls.may_set(prop.prop.id, rooms[row])):
			answering.append(prop)
			farthest = maxf(farthest, prop.place().distance_to(fell_at[row]))
	var share: float = minf(since[row] / WAVE_SECONDS, 1.0)
	for body: Node in answering:
		var prop := body as Actor
		var to: StringName = prop.state_triggers.states.on_cleared
		if prop.place().distance_to(fell_at[row]) <= farthest * share and prop.state_triggers.state_id() != to:
			prop.state_triggers.enter(to)


## `body` (a live one) as a prop with states that stands in `room` (null: it is none).
static func _answering(body: Node, room: int) -> Actor:
	var prop := body as Actor
	if prop == null or prop.state_triggers == null or prop.state_triggers.states == null:
		return null
	return prop if prop.is_inside_tree() and prop.room == room else null


## How far `prop` stands from the nearest of `wizards` in `room` (INF: none is).
static func _far_from(prop: Actor, room: int, wizards: Array[Node2D]) -> float:
	var far: float = INF
	for wizard: Node2D in wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null and actor.room == room:
			far = minf(far, actor.place().distance_to(prop.place()))
	return far
