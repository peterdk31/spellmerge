class_name ShotDrawLog
extends RefCounted
## What the tick tells the shots' drawing of its own per-slot state (perf plan change 4, T4-10a:
## docs/milestones/perf-plan.md). The drawing keeps, for each slot, where its shot's tail has got to
## (`_tail_from`, `_tail_carry`, `_tail_n`) and how it was drawn last (`_drawn_seq`): the view's own,
## which the simulation must not write, since with the tick on a thread of its own the drawing reads
## and writes them at the same time. So the tick only says what happened, a row each in the order it
## happened, and the drawing takes the rows at the start of its frame (`ProjectileDraw.take_log`),
## before it draws anything:
##
##     BORN     a shot began in `slot` at `at`: its tail starts there, from its `seq`'s own phase
##     JUMP     the shot in `slot` jumped to `at` (a blink, a portal's pass, an orbit's centre): no tail across the gap
##     ENDED    the shot in `slot` ended in flight at `at`: its tail's last stretch is laid, with what
##              that reads of the shot told here (its slot may be another shot's by the frame)
##     RESTYLE  the shot in `slot` changed how it looks (a deflect, a body): drawn again from its batch
##
## Taken in order, a slot's rows meet the drawing's state as the tick's writes did: a shot born and
## ended between two frames, and a slot that held two shots between them, are laid as before.
##
## Sized once: `FIRST_ROWS` rows to start, doubled when more wait, never shrunk. A frame that never
## comes (a headless run), or a storm of ticks between two frames, is bounded by the manager: past
## MOST_HELD rows the tick's close takes them (`ProjectileManager.hand_views`, the main thread's:
## the drawing's work, never done in a tick's step, perf plan T4-11g), from the view's log: the
## manager's own while attached, the rows a detached `ShotView` took with its copies (`take_from`).
## A step by hand with no Tick (a test, a benchmark) takes them itself past the most, on its
## caller's thread. `clear` (the shots removed, `ProjectileManager.clear`, never mid-fight) forgets
## the rows with them. Not state (core/sim/README.md): the manager's DERIVED `draw_log`.

const FIRST_ROWS: int = 256
## The most rows that wait for a frame (see the class doc).
const MOST_HELD: int = 8192
const BORN: int = 0
const JUMP: int = 1
const ENDED: int = 2
const RESTYLE: int = 3

## The arrays of the rows, by name (`take_from`).
const ARRAYS: Array[StringName] = [&"kind", &"slot", &"at", &"seq", &"core", &"group", &"ramp", &"look", &"tag", &"radius", &"body"]

## Rows waiting, and each row's: what it is, its slot and place; an ENDED row's shot's `seq`,
## colour, tail group, ramp, look bits, spell tag, hit radius and card body (a BORN row's `seq` too).
var rows: int = 0
var kind: PackedByteArray = PackedByteArray()
var slot: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var seq: PackedInt64Array = PackedInt64Array()
var core: PackedColorArray = PackedColorArray()
var group: PackedInt32Array = PackedInt32Array()
var ramp: PackedInt32Array = PackedInt32Array()
var look: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var body: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_size(FIRST_ROWS)


## A shot began in `shot_slot` at `origin`, the `shot_seq`th shot.
func born(shot_slot: int, origin: Vector2, shot_seq: int) -> void:
	var row: int = _next(BORN, shot_slot, origin)
	seq[row] = shot_seq


## The shot in `shot_slot` jumped to `to`.
func jump(shot_slot: int, to: Vector2) -> void:
	_next(JUMP, shot_slot, to)


## The shot in `shot_slot` ended in flight at `to`: its `seq`, colour, tail group, ramp, look bits
## and spell tag, hit radius and card body, as it ended.
func ended(shot_slot: int, to: Vector2, shot_seq: int, shot_core: Color, shot_group: int, shot_ramp: int, shot_look: int, shot_tag: int, shot_radius: float, shot_body: int) -> void:
	var row: int = _next(ENDED, shot_slot, to)
	seq[row] = shot_seq
	core[row] = shot_core
	group[row] = shot_group
	ramp[row] = shot_ramp
	look[row] = shot_look
	tag[row] = shot_tag
	radius[row] = shot_radius
	body[row] = shot_body


## The shot in `shot_slot` changed how it looks.
func restyle(shot_slot: int) -> void:
	_next(RESTYLE, shot_slot, Vector2.ZERO)


## Every row of `other`, in order, after this log's own; `other` forgets them (a detached view's
## copy takes the manager's rows, `ShotView.copy_from`). By whole arrays, never row by row (perf
## plan T4-11i2): with no row of its own waiting (the frame took them) the two logs swap arrays;
## else each array keeps its rows, takes `other`'s after them and is as long as before or longer.
## Nothing else holds a log's arrays: their readers ask the log for them.
func take_from(other: ShotDrawLog) -> void:
	var count: int = other.rows
	if count == 0:
		return
	if rows == 0:
		for name: StringName in ARRAYS:
			var mine: Variant = get(name)
			set(name, other.get(name))
			other.set(name, mine)
		rows = count
		other.rows = 0
		return
	var size: int = maxi(kind.size(), rows + count)
	for name: StringName in ARRAYS:
		var mine: Variant = get(name)
		var theirs: Variant = other.get(name)
		mine.resize(rows)
		mine.append_array(theirs.slice(0, count))
		mine.resize(size)
	rows += count
	other.clear()


## Every row is forgotten (taken, or the shots cleared).
func clear() -> void:
	rows = 0


## Room for `more` rows after those waiting (the native births write theirs in place).
func make_room(more: int) -> void:
	if rows + more > kind.size():
		_size(maxi(rows * 2, rows + more))


func _next(what: int, shot_slot: int, where: Vector2) -> int:
	if rows == kind.size():
		_size(rows * 2)
	var row: int = rows
	rows += 1
	kind[row] = what
	slot[row] = shot_slot
	at[row] = where
	return row


func _size(size: int) -> void:
	kind.resize(size)
	slot.resize(size)
	at.resize(size)
	seq.resize(size)
	core.resize(size)
	group.resize(size)
	ramp.resize(size)
	look.resize(size)
	tag.resize(size)
	radius.resize(size)
	body.resize(size)
