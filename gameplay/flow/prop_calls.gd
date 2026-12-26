class_name PropCalls
extends RefCounted
## The props boss phases are setting into a state (`EnemyPhase.props`, `PhaseProps`), each call a row: whose it is,
## its entry, its phase and its room, the seconds to its next prop, those still to come in their order, and those
## whose turn came while a body stood in their way. Each is asked on the bus in its turn (`prop_state_requested`);
## one that would close on a body waits and is asked again at every step. A call stands still while its caller is
## possessed, and ends with its caller's death or its phase; the ones a body makes as it dies
## (`EnemyBase.death_props`) have no caller any more, and go on to their end. Flow's state (it holds one).

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The phase of a call its body made as it died.
const DEAD: int = -1
## As near to straight above the middle as this it is twelve, not a hair past it (radians).
const STRAIGHT_UP: float = 0.01

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"callers"]

var callers: Array[Node] = []
var entries: Array[PhaseProps] = []
var phases: PackedInt32Array = PackedInt32Array()
var rooms: PackedInt32Array = PackedInt32Array()
## Where the callers stood as they called.
var places: PackedVector2Array = PackedVector2Array()
var left: PackedFloat64Array = PackedFloat64Array()
## Whether the call's round has begun (its props are listed as it does), and the seconds since.
var begun: PackedByteArray = PackedByteArray()
var since: PackedFloat64Array = PackedFloat64Array()
## The props' actor ids still to be set, and those held up.
var to_come: Array[PackedInt32Array] = []
var held_up: Array[PackedInt32Array] = []


## The phase `phase` of `caller`, in `room`, sets the props `entry` names.
func add(caller: Actor, entry: PhaseProps, phase: int, room: int) -> void:
	callers.append(caller if phase != DEAD else null)
	places.append(caller.place())
	entries.append(entry)
	phases.append(phase)
	rooms.append(room)
	left.append(entry.wait)
	begun.append(0)
	since.append(0.0)
	to_come.append(PackedInt32Array())
	held_up.append(PackedInt32Array())


## Every call on by `delta`, over the bodies `bodies` of the rooms; `room_at` tells the room of a place
## ((at: Vector2) -> int), `table` who is who.
func step(delta: float, bodies: Array[Node], room_at: Callable, table: ActorsScript, events: EventsScript) -> void:
	var row: int = 0
	while row < callers.size():
		var caller := callers[row] as Actor if is_instance_valid(callers[row]) else null
		if phases[row] != DEAD:
			if caller == null or caller.is_dying() or caller.phases == null or caller.phases.current != phases[row]:
				_forget(row)
				continue
			if caller.possessed_by != null:
				row += 1
				continue
			places[row] = caller.place()
		left[row] -= delta
		_ask_held_up(row, table, events)
		if begun[row] != 0:
			since[row] += delta
		elif left[row] <= 0.0:
			begun[row] = 1
			since[row] = -left[row]
			# Those a body still stands on are listed anew.
			held_up[row].clear()
			to_come[row] = _listed(entries[row], places[row], rooms[row], bodies, room_at)
		_set_due(row, table, events)
		if begun[row] != 0 and to_come[row].is_empty() and _is_over(row):
			continue
		row += 1


func clear() -> void:
	for row in range(callers.size() - 1, -1, -1):
		_forget(row)


## Sets the props of call `row` that are due.
func _set_due(row: int, table: ActorsScript, events: EventsScript) -> void:
	var entry: PhaseProps = entries[row]
	var next: int = 0
	while begun[row] != 0 and left[row] <= 0.0 and next < to_come[row].size():
		var id: int = to_come[row][next]
		next += 1
		left[row] += entry.gap
		if not _set_one(id, entry, table, events):
			held_up[row].append(id)
	if next > 0:
		to_come[row] = to_come[row].slice(next)


func _ask_held_up(row: int, table: ActorsScript, events: EventsScript) -> void:
	for n in range(held_up[row].size() - 1, -1, -1):
		if _set_one(held_up[row][n], entries[row], table, events):
			held_up[row].remove_at(n)


## The prop `id` is set, or needs no setting (gone, or in no state the entry takes): false while a body is in its way.
static func _set_one(id: int, entry: PhaseProps, table: ActorsScript, events: EventsScript) -> bool:
	var prop := table.node_of(id) as Actor
	if prop == null or prop.is_dying() or prop.prop == null or prop.prop.id != entry.prop or prop.state_triggers == null or not entry.takes(prop.state_triggers.state_id()):
		return true
	if not prop.state_triggers.closes_on_nobody(entry.state):
		return false
	events.prop_state_requested.emit(id, entry.state)
	return true


## A round of call `row` is through: another is due with `every`, else the call ends once none is held up. True
## when it ended.
func _is_over(row: int) -> bool:
	var every: float = entries[row].every
	if every > 0.0:
		begun[row] = 0
		left[row] = maxf(every - since[row], 0.0)
		return false
	if held_up[row].is_empty():
		_forget(row)
		return true
	return false


## The props of `entry`'s kind in `room`, in its order.
static func _listed(entry: PhaseProps, from: Vector2, room: int, bodies: Array[Node], room_at: Callable) -> PackedInt32Array:
	var found: Array[Actor] = []
	var box := Rect2()
	for body: Node in bodies:
		var prop: Actor = body as Actor if is_instance_valid(body) else null
		if prop == null or prop.prop == null or prop.prop.id != entry.prop or prop.is_dying() or int(room_at.call(prop.place())) != room:
			continue
		box = Rect2(prop.place(), Vector2.ZERO) if found.is_empty() else box.expand(prop.place())
		found.append(prop)
	var ids := PackedInt32Array()
	var ranks := PackedFloat64Array()
	for prop: Actor in found:
		var rank: float = _rank(entry.order, prop.place(), from, box.get_center())
		# Kept in order as they come: of two alike the one laid first stays first.
		var at: int = ranks.size()
		while at > 0 and ranks[at - 1] > rank:
			at -= 1
		ids.insert(at, prop.id)
		ranks.insert(at, rank)
	return ids


static func _rank(order: PhaseProps.Order, at: Vector2, from: Vector2, middle: Vector2) -> float:
	match order:
		PhaseProps.Order.NEAR:
			return at.distance_squared_to(from)
		PhaseProps.Order.FAR:
			return -at.distance_squared_to(from)
		PhaseProps.Order.ACROSS:
			return at.x
		PhaseProps.Order.DOWN:
			return at.y
		PhaseProps.Order.ROUND:
			return _hour(at - middle)
		PhaseProps.Order.ROUND_BACK:
			return -_hour(at - middle)
	return 0.0


## How far round from straight up `off` lies, as a clock's hands go: above 0, straight up a whole round.
static func _hour(off: Vector2) -> float:
	return fposmod(DMath.angle(Vector2(-off.y, off.x)) - STRAIGHT_UP, TAU) + STRAIGHT_UP


## Whether a call may still set a prop of the kind `prop` in `room`: it is listed, or will be as the call's
## round begins.
func may_set(prop: StringName, room: int) -> bool:
	for row in callers.size():
		if rooms[row] == room and entries[row].prop == prop:
			return true
	return false


func _forget(row: int) -> void:
	callers.remove_at(row)
	entries.remove_at(row)
	phases.remove_at(row)
	rooms.remove_at(row)
	places.remove_at(row)
	left.remove_at(row)
	begun.remove_at(row)
	since.remove_at(row)
	to_come.remove_at(row)
	held_up.remove_at(row)
