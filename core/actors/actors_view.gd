class_name ActorsView
extends RefCounted
## What the views read of the actor table (perf plan change 4, T4-10c:
## docs/milestones/perf-plan.md; the owner's decision of 2026-12-01, a copy by object). Feel's
## passes, the HUD and the frame's looks pass ask it the table's own questions (`open_ids`,
## `node_of`, `ramp_of`, `team_of`, the seats', `key_of`, a body's place), never the table, so a tick
## on a thread of its own can write the table while a frame is drawn. The table holds its one view
## (`Actors.view`); the simulation keeps reading the table.
##
## Two ways:
##
##     attached  (today, and the web for good) each array here IS the table's own (shared, nothing
##               copied), and the two numbers (`_high`, `_count`) are read from the table as they
##               are asked for: an id opened outside a tick is seen at once, as it was.
##     detached  (`Actors.detach_view`; for the tick's thread, perf plan T4-11) the arrays and the
##               numbers are this view's own, filled by `copy_from` and by nothing else: a frame
##               reads what the last copy held, whatever the table's steps wrote since.
##
## `copy_from` fills the view's own arrays (`clear` and `append_array`: `duplicate()` would share
## its buffer until a write; each gives back and takes one buffer a copy, which only a native copy
## would not, perf plan T4-11). The table copies a
## detached view again at once where its ids change outside a tick's steps (`clear`, a run's start,
## a snapshot restored), and links an attached one again where its arrays may be new ones (a
## snapshot restored). Not state (core/sim/README.md): the table's DERIVED `view`.
##
## A place here is the row's (`Actors.places`): where the steps left the body. `place_of(node)`
## gives where it is drawn (`drawn`, core/actors/drawn_places.gd: between its last two ticks' rows,
## the row itself while a tick closes) for the body an open id of this table keeps, else the node's
## own place (where
## `Actor.place_of` reads the row of whichever table the body holds: the same in a game). What a view reads of
## a body past its node (`node_of`: its aim, its health, its look) is the body's own (T4-10d).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
const Table := preload("res://core/actors/actors.gd")

## The table's arrays the views read (see the class doc), by the table's names.
const SIM: Array[StringName] = [&"_open", &"_live", &"_team", &"_ramp", &"_seat", &"_node", &"_birth", &"_seat_actor", &"_seat_home", &"places", &"radii", &"body_flags"]

## True while this view holds copies of its own (see the class doc).
var detached: bool = false

var _table: Table = null
var _open: PackedByteArray
## The ids in play, lowest first (`Actors._live`): a dormant id is none of the views' (its body rests
## out of the tree), as if closed: `is_open` false, `node_of` null.
var _live: PackedInt32Array
var _team: PackedInt32Array
var _ramp: PackedInt32Array
var _seat: PackedInt32Array
var _node: PackedInt64Array
var _birth: PackedInt64Array
var _seat_actor: PackedInt32Array
var _seat_home: PackedInt32Array
## The body table's columns the views read: each body's place as the steps left it, its radius
## against the walls and its `Actors.FLAG_*` bits. Read only.
var places: PackedVector2Array
var radii: PackedFloat32Array
var body_flags: PackedByteArray
## Whose time stands still (`Actors.stopped`): the table's own while attached. Read only.
var stopped: StoppedTime
## Where each body is drawn between ticks (the Tick's `turn` at a close, `follow` at a frame).
var drawn: DrawnPlaces = DrawnPlaces.new()
## The table's numbers (`Actors._high`, `_count`) as the last copy held them: read only detached.
var _high: int = 0
var _count: int = 0


func _init(table: Table) -> void:
	_table = table
	link()


## Attached: every array is the table's own again (after the table's were set anew: a snapshot
## restored). Nothing for a detached view, which holds its copies.
func link() -> void:
	if detached:
		return
	for name in SIM:
		set(name, _table.get(name))
	stopped = _table.stopped


## Detached from now on: arrays of its own, sized once, holding the table as it is.
func detach() -> void:
	if detached:
		return
	detached = true
	for name in SIM:
		# A new array of the table's type, whichever packed type it is (so a Variant), emptied:
		# `duplicate()` alone shares its buffer until a write.
		var own: Variant = _table.get(name).duplicate()
		own.resize(0)
		set(name, own)
	stopped = StoppedTime.new()
	copy_from(_table)


## Attached again: the table's own arrays (tests; the game never goes back).
func attach() -> void:
	detached = false
	link()


## A detached view takes the table as it is now (the tick's end, `Actors.hand_view`): each array
## filled in place, nothing allocated. Nothing for an attached view, which is the table's.
func copy_from(table: Table) -> void:
	if not detached:
		return
	_open.clear()
	_open.append_array(table._open)
	_live.clear()
	_live.append_array(table._live)
	_team.clear()
	_team.append_array(table._team)
	_ramp.clear()
	_ramp.append_array(table._ramp)
	_seat.clear()
	_seat.append_array(table._seat)
	_node.clear()
	_node.append_array(table._node)
	_birth.clear()
	_birth.append_array(table._birth)
	_seat_actor.clear()
	_seat_actor.append_array(table._seat_actor)
	_seat_home.clear()
	_seat_home.append_array(table._seat_home)
	places.clear()
	places.append_array(table.places)
	radii.clear()
	radii.append_array(table.radii)
	body_flags.clear()
	body_flags.append_array(table.body_flags)
	stopped.copy_from(table.stopped)
	_high = table._high
	_count = table._count


## True while the table this is the view of is there (a view kept past its table: a test's teardown).
func alive() -> bool:
	return is_instance_valid(_table)


## `Actors.is_open`, but false for a dormant id (none of the views').
func is_open(id: int) -> bool:
	return id >= 0 and id < Table.ACTORS and _open[id] == Table.OPEN


## `Actors.open_count`, less the dormant ids.
func open_count() -> int:
	return _live.size()


## `Actors.open_ids`: the open ids, lowest first, written into `out` (grown when short, never
## shrunk); returns how many.
func open_ids(out: PackedInt32Array) -> int:
	var n: int = _live.size()
	if out.size() < n:
		out.resize(Table.ACTORS)
	for at in n:
		out[at] = _live[at]
	return n


## `Actors.team_of`.
func team_of(id: int) -> int:
	return _team[id] if is_open(id) else Table.NONE


## `Actors.teams`: every id's team, NONE for an id not open. Read only.
func teams() -> PackedInt32Array:
	return _team


## `Actors.ramp_of`.
func ramp_of(id: int) -> int:
	return _ramp[id] if is_open(id) else Table.NONE


## `Actors.seat_of`.
func seat_of(id: int) -> int:
	return _seat[id] if is_open(id) else Table.NONE


## `Actors.actor_of_seat`.
func actor_of_seat(seat: int) -> int:
	return _seat_actor[seat] if seat >= 0 and seat < Table.SEATS else Table.NONE


## `Actors.home_of_seat`.
func home_of_seat(seat: int) -> int:
	return _seat_home[seat] if seat >= 0 and seat < Table.SEATS else Table.NONE


## `Actors.shown_of_seat`.
func shown_of_seat(seat: int) -> int:
	var driven: int = actor_of_seat(seat)
	return driven if driven != Table.NONE else home_of_seat(seat)


## `Actors.budget_of`.
func budget_of(id: int) -> int:
	var seat: int = seat_of(id)
	return seat if seat != Table.NONE else Table.SHARED


## `Actors.key_of`.
func key_of(id: int) -> int:
	return _birth[id] * Table.ACTORS + id if is_open(id) else 0


## `Actors.nodes`: each id's node's instance id (0 for none). Read only.
func nodes() -> PackedInt64Array:
	return _node


## `Actors.node_of`: the actor's node, or null (none set, the actor closed, the node freed).
func node_of(id: int) -> Node:
	if not is_open(id) or _node[id] == 0:
		return null
	return instance_from_id(_node[id]) as Node


## Where `node` is drawn for a view (global, room pixels): for the body an open id keeps, its drawn
## place (`drawn`: between its last two ticks' rows in a frame, its row while a tick closes; its row
## where it was not turned for its node or moved since), else its node's place (a plain body, a node no actor is).
## `Actors.place_of` for the views; it counts nothing (`Actors.node_places_read` is the simulation's).
func place_of(node: Node2D) -> Vector2:
	var id: Variant = node.get(&"id")
	if typeof(id) == TYPE_INT and int(id) >= 0 and int(id) < Table.ACTORS and _open[id] == Table.OPEN and _node[id] == node.get_instance_id() and body_flags[id] & Table.FLAG_BODY != 0:
		return drawn.drawn_of(id, _node[id], places[id])
	return node.global_position
