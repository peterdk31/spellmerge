extends RefCounted
## What one room's cover lends as Feel shows it (the gardens' flower beds, docs/milestones/castle-gardens.md,
## "How you see it before you cast"): the view's own map of its open flowers (`lends`, a `FloorLends` filled
## from the states the view shows, `cover.gd`), which `bed_aim.gd` reads each seat's aim line against, and
## how a tuft's row says whether it glows on such a line (`code`, read by `cover.gdshader`). Never the
## simulation's map: a frame may be drawn while a tick writes that one.

## The shader's codes in a row's colour alpha, over HIDDEN: a tuft of a state that lends nothing; one that
## lends; one that began to with this state (its glow fades in), and one that ceased to (it fades out).
const HIDDEN: float = 0.0
const PLAIN: float = 1.0
const LENDS: float = 0.9
const OPENED: float = 0.8
const CLOSED: float = 0.7

## The open flowers, as shown; null for a room with no bed.
var lends: FloorLends = null
var _layout: CoverLayout = null


## The room `layout` laid, every cell in its kind's first state.
func lay(layout: CoverLayout) -> void:
	_layout = layout
	lends = FloorLends.over(layout, _lent_by(layout.kinds))
	if lends == null:
		return
	for cell in layout.cells.size():
		if layout.cells[cell] != 0:
			show(cell, 0)


## Cell `cell` shows its kind's state `state` from now on.
func show(cell: int, state: int) -> void:
	if lends == null:
		return
	var shown: CoverState = _layout.kinds[_layout.cells[cell] - 1].states[state]
	lends.put(cell, lends.elements.find(shown.lends) + 1 if shown != null and shown.lends != &"" else 0)


## The alpha of a tuft that shows `state` after `before` (null: laid so).
static func code(before: CoverState, state: CoverState) -> float:
	var lent: bool = before.lends != &"" if before != null else state.lends != &""
	if state.lends != &"":
		return LENDS if lent else OPENED
	return CLOSED if lent else PLAIN


static func _lent_by(kinds: Array[CoverKind]) -> Array[StringName]:
	var found: Array[StringName] = []
	for kind in kinds:
		if kind == null:
			continue
		for state in kind.states:
			if state != null and state.lends != &"" and not found.has(state.lends) and found.size() < FloorLends.ELEMENTS_MOST:
				found.append(state.lends)
	return found
