class_name CombatView
extends RefCounted
## What the views read of Combat (perf plan change 4, T4-10f: docs/milestones/perf-plan.md; the
## owner's decision of 2026-12-01, a copy by object). The frame's code (Feel's poll of the shown
## statuses, a look's step) asks it Combat's own questions by Combat's names (`status_left`,
## `has_status`, `health_of`), never Combat, so a tick on a thread of its own can write the rows
## while a frame is drawn. Combat holds its one view (`Combat.view`); the simulation, and a moment
## (`ViewLater.hear_at`: read in the tick's steps, as the event is sent), keep asking Combat.
##
## Two ways, as the actor table's view (core/actors/actors_view.gd):
##
##     attached  (today, and the web for good) each question is asked of Combat as it comes:
##               nothing is copied, and a status put on outside a tick shows at once.
##     detached  (`Combat.detach_view`; for the tick's thread, perf plan T4-11) the rows are this
##               view's own, filled by `copy_from` and by nothing else: a frame reads what the last
##               copy held, whatever Combat's steps wrote since.
##
## `copy_from` fills the view's own arrays in place (`clear` and `append_array`, the rows by node
## `clear` and `merge`): the statuses' seconds, the plain bodies' health, which rows are bodies and
## whose. The health of a body of the kit is its own (`Health`), so a detached view reads it from
## the body's view row (`Actor.seen`, T4-10d), as Combat reads it from the body. Combat copies a
## detached view at each tick's end (`hand_view`), and at once where its rows change outside a
## tick's steps (a run's start, a snapshot restored). Not state (core/sim/README.md): Combat's
## DERIVED `view`.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
const CombatScript := preload("res://gameplay/combat/combat.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## True while this view holds copies of its own (see the class doc).
var detached: bool = false

var _combat: CombatScript = null
## Combat's rows as the last copy held them (read only detached), by Combat's names.
var _body: PackedByteArray = PackedByteArray()
var _node_id: PackedInt64Array = PackedInt64Array()
var _status_left: PackedFloat32Array = PackedFloat32Array()
var _health: PackedFloat64Array = PackedFloat64Array()
var _row_by_node: Dictionary[int, int] = {}


func _init(combat: CombatScript) -> void:
	_combat = combat


## Detached from now on: rows of its own, holding Combat as it is.
func detach() -> void:
	if detached:
		return
	detached = true
	copy_from(_combat)


## Attached again: Combat is asked (tests; the game never goes back).
func attach() -> void:
	detached = false


## A detached view takes Combat as it is now (the tick's end, `Combat.hand_view`): each array
## filled in place. Nothing for an attached view, which asks Combat.
func copy_from(combat: CombatScript) -> void:
	if not detached:
		return
	_body.clear()
	_body.append_array(combat._body)
	_node_id.clear()
	_node_id.append_array(combat._node_id)
	_status_left.clear()
	_status_left.append_array(combat._status_left)
	_health.clear()
	_health.append_array(combat._health)
	_row_by_node.clear()
	_row_by_node.merge(combat._row_by_node)


## Seconds left of `status_id` on `actor` (an id or its node); 0 when it is off or the actor is not
## registered (`Combat.status_left`).
func status_left(actor: Variant, status_id: StringName) -> float:
	if not detached:
		return _combat.status_left(actor, status_id)
	var row: int = _row_of(actor)
	var st: int = CombatScript.STATUS_AT.get(status_id, -1)
	if row == ActorsScript.NONE or st < 0:
		return 0.0
	return _status_left[row * CombatScript.STATUS_COUNT + st]


func has_status(actor: Variant, status_id: StringName) -> bool:
	return status_left(actor, status_id) > 0.0


## Health left of `actor` (an id or its node), or -1 if it is not registered (`Combat.health_of`).
func health_of(actor: Variant) -> float:
	if not detached:
		return _combat.health_of(actor)
	var row: int = _row_of(actor)
	if row == ActorsScript.NONE:
		return -1.0
	if _body[row] == CombatScript.BODY_ACTOR:
		var kit: Actor = instance_from_id(_node_id[row]) as Actor
		return kit.seen.health if kit.seen.has_health else -1.0
	return _health[row]


## The row of `actor` in the copy, as `Combat._row_of` finds it in Combat: an actor id (the row
## itself, or the row of the body the actor table's view keeps under that id) or a node. NONE when
## not registered, or freed since. (An id with no row of its own asks the actor table's view for
## its body: the table is a service Combat found at set-up, not a row a step writes.)
func _row_of(actor: Variant) -> int:
	if actor is int:
		var id: int = actor
		if id < 0 or id >= _body.size():
			return ActorsScript.NONE
		if _body[id] != CombatScript.BODY_NONE:
			return id if is_instance_id_valid(_node_id[id]) else ActorsScript.NONE
		var table: ActorsScript = _combat._table()
		var node: Node = table.view.node_of(id) if table != null else null
		return _row_of_node(node) if node != null else ActorsScript.NONE
	if actor is Object:
		return _row_of_node(actor)
	return ActorsScript.NONE


func _row_of_node(node: Variant) -> int:
	if not is_instance_valid(node):
		return ActorsScript.NONE
	return _row_by_node.get((node as Object).get_instance_id(), ActorsScript.NONE)
