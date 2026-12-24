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
var _status_power: PackedFloat32Array = PackedFloat32Array()
var _chill_stacks: PackedInt32Array = PackedInt32Array()
var _health: PackedFloat64Array = PackedFloat64Array()
var _row_by_node: Dictionary[int, int] = {}
## The stagger meters as the last copy held them (`CombatStagger`'s rows, by its names).
var _stagger_fill: PackedFloat32Array = PackedFloat32Array()
var _stagger_toward: PackedFloat32Array = PackedFloat32Array()
var _stagger_mark: PackedFloat32Array = PackedFloat32Array()
var _stagger_whole: PackedFloat32Array = PackedFloat32Array()
var _stagger_dazed: PackedFloat32Array = PackedFloat32Array()
var _stagger_flags: PackedByteArray = PackedByteArray()
## Who draws each row's body in (`CombatReels`), and how many are on their way.
var _reel_by: PackedInt32Array = PackedInt32Array()
var _reel_count: int = 0
var _live: PackedInt32Array = PackedInt32Array()
## The back view (perf plan T4-11l, the Tick's threaded mode): a detached view of the same Combat that
## the tick's thread fills at its steps' end (`copy_back`), whose rows this one trades with at the
## close (`trade`). Readers keep this object; only the arrays it holds change. Made at its first use.
var _back: CombatView = null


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
	_back = null


## The back view takes Combat as it is now (perf plan T4-11l: the tick's thread, at its steps' end;
## `Combat.hand_back_view`): `copy_from` into the back view, made detached at its first use. Nothing
## for an attached view.
func copy_back(combat: CombatScript) -> void:
	if not detached:
		return
	if _back == null:
		_back = CombatView.new(combat)
		_back.detach()
	else:
		_back.copy_from(combat)


## The back view written by `copy_back` is put in front (the close, on the main thread with the
## tick's thread parked): every array `copy_from` fills trades places with the back view's. Nothing
## is copied. With no back view yet, a copy.
func trade(combat: CombatScript) -> void:
	if _back == null or not detached:
		copy_from(combat)
		return
	var b: CombatView = _back
	var body: PackedByteArray = _body
	_body = b._body
	b._body = body
	var node_id: PackedInt64Array = _node_id
	_node_id = b._node_id
	b._node_id = node_id
	var status_left: PackedFloat32Array = _status_left
	_status_left = b._status_left
	b._status_left = status_left
	var status_power: PackedFloat32Array = _status_power
	_status_power = b._status_power
	b._status_power = status_power
	var chill_stacks: PackedInt32Array = _chill_stacks
	_chill_stacks = b._chill_stacks
	b._chill_stacks = chill_stacks
	var health: PackedFloat64Array = _health
	_health = b._health
	b._health = health
	var row_by_node: Dictionary[int, int] = _row_by_node
	_row_by_node = b._row_by_node
	b._row_by_node = row_by_node
	var live: PackedInt32Array = _live
	_live = b._live
	b._live = live
	var fill: PackedFloat32Array = _stagger_fill
	_stagger_fill = b._stagger_fill
	b._stagger_fill = fill
	var toward: PackedFloat32Array = _stagger_toward
	_stagger_toward = b._stagger_toward
	b._stagger_toward = toward
	var mark: PackedFloat32Array = _stagger_mark
	_stagger_mark = b._stagger_mark
	b._stagger_mark = mark
	var whole: PackedFloat32Array = _stagger_whole
	_stagger_whole = b._stagger_whole
	b._stagger_whole = whole
	var dazed: PackedFloat32Array = _stagger_dazed
	_stagger_dazed = b._stagger_dazed
	b._stagger_dazed = dazed
	var flags: PackedByteArray = _stagger_flags
	_stagger_flags = b._stagger_flags
	b._stagger_flags = flags
	var reel_by: PackedInt32Array = _reel_by
	_reel_by = b._reel_by
	b._reel_by = reel_by
	var reel_count: int = _reel_count
	_reel_count = b._reel_count
	b._reel_count = reel_count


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
	_status_power.clear()
	_status_power.append_array(combat._status_power)
	_chill_stacks.clear()
	_chill_stacks.append_array(combat._chill_stacks)
	_health.clear()
	_health.append_array(combat._health)
	_row_by_node.clear()
	_row_by_node.merge(combat._row_by_node)
	_live.clear()
	_live.append_array(combat._live)
	# The rows in play alone (Combat's first `_in_play`): a dormant body is drawn nowhere.
	_live.resize(combat._in_play)
	var meters: CombatStagger = combat.stagger
	_stagger_fill.clear()
	_stagger_fill.append_array(meters._fill)
	_stagger_toward.clear()
	_stagger_toward.append_array(meters._toward)
	_stagger_mark.clear()
	_stagger_mark.append_array(meters._mark)
	_stagger_whole.clear()
	_stagger_whole.append_array(meters._whole)
	_stagger_dazed.clear()
	_stagger_dazed.append_array(meters._dazed_left)
	_stagger_flags.clear()
	_stagger_flags.append_array(meters._flags)
	_reel_by.clear()
	_reel_by.append_array(combat.reels._by)
	_reel_count = combat.reels.count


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


## Every status on a body in play, for the looks that draw them (gameplay/feel/status_looks.gd): each
## as `row * Combat.STATUS_COUNT + its place in Combat.STATUSES`, written into `out` (as many as fit),
## and how many. Its body is `node_of_row`'s, its numbers `status_row`'s.
func afflicted(out: PackedInt32Array) -> int:
	var live: PackedInt32Array = _live if detached else _combat._live
	var rows: int = live.size() if detached else _combat._in_play
	var left: PackedFloat32Array = _status_left if detached else _combat._status_left
	var most: int = out.size()
	var count: int = 0
	for i in rows:
		var at: int = live[i] * CombatScript.STATUS_COUNT
		for st in CombatScript.STATUS_COUNT:
			if left[at + st] > 0.0 and count < most:
				out[count] = at + st
				count += 1
	return count


## The status `at` (as `afflicted` names it): x its seconds left, y its strength in its own units
## (`Combat.apply_status`: a burn's damage a second, else a percent; 0 for a freeze), z the times it
## is stacked (a chill's stacks, 1 for any other).
func status_row(at: int) -> Vector3:
	var st: int = at % CombatScript.STATUS_COUNT
	var left: PackedFloat32Array = _status_left if detached else _combat._status_left
	var power: PackedFloat32Array = _status_power if detached else _combat._status_power
	var stacks: PackedInt32Array = _chill_stacks if detached else _combat._chill_stacks
	return Vector3(left[at], power[at] * CombatScript.STATUS_STRENGTH_PER_POWER[st], float(stacks[floori(float(at) / float(CombatScript.STATUS_COUNT))]) if st == CombatScript.ST_CHILL else 1.0)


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


## The bodies whose stagger meter shows now (filled, or dazed), whose meter is not told on the bus
## (the HUD shows those: a wizard's, a boss's) unless `told_too`: written into `out` (sized by the
## caller, at least `Actors.ACTORS`), how many returned. For Feel's bars (`StaggerBars`).
func staggered(out: PackedInt32Array, told_too: bool = false) -> int:
	var live: PackedInt32Array = _live if detached else _combat._live
	var rows: int = live.size() if detached else _combat._in_play
	var fill: PackedFloat32Array = _stagger_fill if detached else _combat.stagger._fill
	var dazed: PackedFloat32Array = _stagger_dazed if detached else _combat.stagger._dazed_left
	var flags: PackedByteArray = _stagger_flags if detached else _combat.stagger._flags
	var count: int = 0
	for at in rows:
		var row: int = live[at]
		if (fill[row] > 0.0 or dazed[row] > 0.0) and (told_too or flags[row] & CombatStagger.TOLD == 0) and count < out.size():
			out[count] = row
			count += 1
	return count


## The bodies the Reel card draws in now, written into `out` (at least `Actors.ACTORS`), how many returned:
## for Feel's lines (`reel_lines.gd`). With none on its way it looks at no row.
func reeled(out: PackedInt32Array) -> int:
	if (_reel_count if detached else _combat.reels.count) == 0:
		return 0
	var live: PackedInt32Array = _live if detached else _combat._live
	var rows: int = live.size() if detached else _combat._in_play
	var count: int = 0
	for at in rows:
		if reeler_of(live[at]) != ActorsScript.NONE and count < out.size():
			out[count] = live[at]
			count += 1
	return count


## Who draws the body of the row `row` in (an actor id); NONE when nobody does.
func reeler_of(row: int) -> int:
	return _reel_by[row] if detached else _combat.reels.caster_of(row)


## The body of the row `row` (as `staggered` names it), or null when it has gone.
func node_of_row(row: int) -> Node2D:
	if detached:
		if row < 0 or row >= _node_id.size() or _body[row] == CombatScript.BODY_NONE or not is_instance_id_valid(_node_id[row]):
			return null
		return instance_from_id(_node_id[row]) as Node2D
	if row < 0 or row >= CombatScript.ACTORS or _combat._body[row] == CombatScript.BODY_NONE:
		return null
	var node: Node2D = _combat._nodes[row]
	return node if is_instance_valid(node) else null


## The stagger meter of the row `row`: x its whole's share full, y the share where the next wind-up
## breaks, z the seconds of its daze left, w 1 when a full meter dazes it (`Combat.stagger_of`).
func stagger_row(row: int) -> Vector4:
	if row < 0 or row >= CombatScript.ACTORS:
		return Vector4(0.0, 1.0, 0.0, 0.0)
	if not detached:
		var meters: CombatStagger = _combat.stagger
		return Vector4(meters.share_of(row), meters.mark_share_of(row), meters.dazed_left(row), 1.0 if meters.dazes(row) else 0.0)
	var whole: float = _stagger_whole[row]
	if whole <= 0.0:
		return Vector4(0.0, 1.0, 0.0, 0.0)
	return Vector4(clampf(_stagger_fill[row] / whole, 0.0, 1.0), CombatStagger.mark_share(_stagger_fill[row], _stagger_toward[row], _stagger_mark[row], whole), _stagger_dazed[row], 1.0 if _stagger_flags[row] & CombatStagger.DAZES != 0 else 0.0)


## True when the row's meter is told on the bus (a wizard's, a boss's: the HUD draws it).
func stagger_told(row: int) -> bool:
	if row < 0 or row >= CombatScript.ACTORS:
		return false
	var flags: PackedByteArray = _stagger_flags if detached else _combat.stagger._flags
	return row < flags.size() and flags[row] & CombatStagger.TOLD != 0


## Seconds of the daze on `actor` (an id or its node) left, 0 for none (`Combat.dazed_left`).
func dazed_left(actor: Variant) -> float:
	if not detached:
		return _combat.dazed_left(actor)
	var row: int = _row_of(actor)
	return _stagger_dazed[row] if row != ActorsScript.NONE else 0.0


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
