class_name BeamFades
extends RefCounted
## What the live beams' rows (`BeamView`) alone would show in one jump, drawn smoothly instead (the
## owner, 2026-12-22: "a beam never goes in one frame"; docs/STYLE.md, "Smooth"):
##
## - **A beam that ended early** (the air cleared, its caster fading away or dead, a hold let go, its
##   portal shut) hurts no more from that moment, and its look dies out where it was over DIE_SECONDS,
##   dissolving as a beam at the end of its own life does. One whose life ran out has done so already.
## - **A beam that took on other infusions** (`Carrier.change_tag`) turns from its staff on: its new look
##   runs down it over CHANGE_SECONDS, its old one ahead of that front. Another change meanwhile starts a
##   front of its own behind it.
##
## `step` compares the rows with the last frame's and hands back the live rows to draw, each only as far
## as its newest front; `extra` holds everything else (rows of its own, the same columns), so both are
## drawn by the one look (`BeamLooks.step`). View only: it reads the view, once a frame, and
## keeps a copy of its rows while a beam burns (whole columns at a time, `BeamView.copy`: far cheaper
## than a script's walk through them).

const VIEW_ONLY: bool = true

const DIE_SECONDS: float = 0.3
const CHANGE_SECONDS: float = 0.35
## The share of its life a row of `extra` fades over: any number between 0 and 1 (`_look_at`).
const SHARE: float = 0.5
const LEAST_AGE: float = 0.01
## A beam whose life had no more than this left past the time since the last frame ended by itself
## (seconds; the rows' numbers are 32 bits).
const ENDED: float = 0.002

## The rows drawn beside the live ones this frame.
var extra: BeamView = BeamView.new()

## Whether the last frame drew no beam and nothing of one was left (kept by `FeelBeams._draw_live_beams`).
var drawn_at_rest: bool = false

## The rows as the last frame found them, and the live rows cut at their fronts (the rows' own columns
## but `reach`).
var _was: BeamView = BeamView.new()
var _shown: BeamView = BeamView.new()
var _shown_reach: PackedFloat32Array = PackedFloat32Array()
## The beams that die out: their rows as they last were, and how whole each still is (0: a free row).
var _dying: BeamView = BeamView.new()
var _dying_fade: PackedFloat32Array = PackedFloat32Array()
## The changes under way, the oldest first: the beam's birth, the spell it had before and the seconds since.
var _change_born: PackedInt64Array = PackedInt64Array()
var _change_spell: Array[CompiledSpell] = []
var _change_age: PackedFloat32Array = PackedFloat32Array()
var _used: int = 0


func _init() -> void:
	for view: BeamView in [extra, _was, _dying]:
		view.hold_own()
		view.fade_share = SHARE


## The rows of `beams` (null: none) to draw this frame, `delta` seconds after the last: `beams` itself
## while no live beam changes. `extra` is what to draw besides.
func step(beams: BeamView, delta: float) -> BeamView:
	for at in _dying.rows:
		_dying_fade[at] = maxf(_dying_fade[at] - delta / DIE_SECONDS, 0.0)
	for i in range(_change_born.size() - 1, -1, -1):
		_change_age[i] += delta
		if _change_age[i] >= CHANGE_SECONDS:
			_drop_change(i)
	if beams == null:
		_was.rows = 0
		_lay_extra(null)
		return null
	_compare(beams)
	_remember(beams)
	_lay_extra(beams)
	return _cut(beams)


## A world laid anew: nothing of the last one dies out or changes over it.
func clear() -> void:
	_was.rows = 0
	_dying_fade.fill(0.0)
	_change_born.clear()
	_change_spell.clear()
	_change_age.clear()
	_lay_extra(null)


## True while something is drawn besides the live rows.
func busy() -> bool:
	return _used > 0


## Whether nothing of a beam is left here: none remembered, dying out or changing.
func at_rest() -> bool:
	if _used > 0 or _was.rows > 0 or not _change_born.is_empty():
		return false
	for at in _dying.rows:
		if _dying_fade[at] > 0.0 or _dying.spell[at] != null:
			return false
	return true


## The live rows that ended or changed since the last frame.
func _compare(beams: BeamView) -> void:
	for at in _was.rows:
		if _was.on[at] == 0:
			continue
		var on: bool = at < beams.rows and beams.on[at] != 0 and beams.born[at] == _was.born[at]
		if not on:
			if _was.life[at] - (beams.clock - _was.clock) > ENDED:
				_die(at)
		elif beams.spell[at] != _was.spell[at] and beams.elements(at) != _was.elements(at):
			_change_born.append(_was.born[at])
			_change_spell.append(_was.spell[at])
			_change_age.append(0.0)


## Row `at` of the last frame's dies out from here, as whole as it was drawn.
func _die(at: int) -> void:
	var fade: float = _was.fade(at)
	if _was.reach[at] <= 0.0 or _was.count[at] < 2 or fade <= 0.0:
		return
	var row: int = 0
	while row < _dying.rows and _dying_fade[row] > 0.0:
		row += 1
	if row >= _dying.rows or _was.stride > _dying.stride:
		_fit(_dying, maxi(row + 1, _dying.rows), maxi(_was.stride, _dying.stride))
		_dying_fade.resize(_dying.rows)
	_dying_fade[row] = fade
	_copy_row(_was, at, _dying, row)


## The rows are what the next frame compares with.
func _remember(beams: BeamView) -> void:
	if beams.on.has(1):
		_was.copy(beams)
	else:
		_was.rows = 0


## The rows of `extra`: each beam that dies out, and the old looks of each beam that changes.
func _lay_extra(beams: BeamView) -> void:
	for at in _used:
		extra.on[at] = 0
		extra.spell[at] = null
	_used = 0
	if beams != null:
		extra.clock = beams.clock
		extra.room = beams.room
	for at in _dying.rows:
		if _dying_fade[at] <= 0.0:
			_dying.spell[at] = null
			continue
		var age: float = _dying.span[at] - _dying.life[at]
		var front: float = _lay_changes(_dying, at, _dying_fade[at], age)
		_lay(_dying, at, _dying.spell[at], 0.0, front, _dying_fade[at], age)
	if beams == null:
		return
	for at in beams.rows:
		if beams.on[at] == 0 or (_change_born.is_empty() and beams.parts[at] == 0):
			continue
		var age: float = beams.span[at] - beams.life[at]
		var front: float = _lay_changes(beams, at, beams.fade(at), age)
		# Past a flower bed the beam's own row stops (`_cut`) and its parts are drawn here.
		for n in beams.parts[at]:
			_lay_part(beams, at, n, 0.0, front, beams.fade(at), age)


## The old looks of beam `at` of `from`, each from its front to the one before it (the first to the
## beam's end); how far its newest front has come (the beam's whole reach: none).
func _lay_changes(from: BeamView, at: int, fade: float, age: float) -> float:
	var end: float = from.reach[at]
	for i in _change_born.size():
		if _change_born[i] != from.born[at]:
			continue
		var front: float = _front(from.reach[at], i)
		_lay(from, at, _change_spell[i], front, end, fade, age)
		end = front
	return end


## How far down a beam `reach` long the front of change `i` has come.
func _front(reach: float, i: int) -> float:
	return reach * clampf(_change_age[i] / CHANGE_SECONDS, 0.0, 1.0)


func _has_parts(beams: BeamView) -> bool:
	for at in beams.rows:
		if beams.on[at] != 0 and beams.parts[at] > 0:
			return true
	return false


## The live rows to draw: each that changes only as far as its newest front, each that crossed a flower
## bed only as far as the first.
func _cut(beams: BeamView) -> BeamView:
	if _change_born.is_empty() and not _has_parts(beams):
		return beams
	_shown_reach.resize(beams.rows)
	for at in beams.rows:
		_shown_reach[at] = beams.reach[at]
		for i in _change_born.size():
			if beams.on[at] != 0 and _change_born[i] == beams.born[at]:
				_shown_reach[at] = _front(beams.reach[at], i)
		if beams.on[at] != 0 and beams.parts[at] > 0:
			_shown_reach[at] = minf(_shown_reach[at], beams.part_from[at * RayHit.PARTS_MOST])
	_shown.share(beams)
	_shown.reach = _shown_reach
	return _shown


## The look of beam `at` of `from`, `spell`, from `start` to `end`: one row, or, for a beam that crossed flower
## beds (`BeamView.parts`) drawn as itself, a row a part.
func _lay(from: BeamView, at: int, spell: CompiledSpell, start: float, end: float, fade: float, age: float) -> void:
	if from.parts[at] == 0 or spell != from.spell[at]:
		_lay_row(from, at, spell, start, end, fade, age)
		return
	_lay_row(from, at, spell, start, minf(end, from.part_from[at * RayHit.PARTS_MOST]), fade, age)
	for n in from.parts[at]:
		_lay_part(from, at, n, start, end, fade, age)


## Part `n` of beam `at` of `from`, what of it lies between `start` and `end`.
func _lay_part(from: BeamView, at: int, n: int, start: float, end: float, fade: float, age: float) -> void:
	var part: int = at * RayHit.PARTS_MOST + n
	var until: float = from.part_from[part + 1] if n + 1 < from.parts[at] else end
	_lay_row(from, at, from.part_spell[part], maxf(start, from.part_from[part]), minf(until, end), fade, age)


## A row of `extra`: beam `at` of `from` drawn as `spell` from `start` to `end` pixels along its path,
## `fade` whole, `age` seconds old.
func _lay_row(from: BeamView, at: int, spell: CompiledSpell, start: float, end: float, fade: float, age: float) -> void:
	if end - start <= 0.0 or fade <= 0.0:
		return
	if _used >= extra.rows or from.stride > extra.stride:
		_fit(extra, maxi(_used + 1, extra.rows), maxi(from.stride, extra.stride))
	var row: int = _used
	_used += 1
	extra.on[row] = 1
	extra.reach[row] = end - start
	extra.caster[row] = from.caster[at]
	extra.tag[row] = from.tag[at]
	extra.born[row] = from.born[at]
	extra.hit_at[row] = from.hit_at[at]
	extra.spell[row] = spell
	_look_at(row, fade, age)
	var first: int = at * from.stride
	var base: int = row * extra.stride
	var made: int = 0
	var walked: float = 0.0
	var prev: Vector2 = from.points[first]
	if start <= 0.0:
		extra.points[base] = prev
		made = 1
	for n in range(1, from.count[at]):
		var point: Vector2 = from.points[first + n]
		var piece: float = prev.distance_to(point)
		if made == 0 and walked + piece > start:
			extra.points[base] = prev.move_toward(point, start - walked)
			made = 1
		walked += piece
		if made > 0:
			extra.points[base + made] = point
			made += 1
		prev = point
	extra.count[row] = made


## Row `row` of `extra` is drawn `fade` whole and grown for `age` seconds: a life and a span that
## say both (`BeamView.fade`, `growth`).
func _look_at(row: int, fade: float, age: float) -> void:
	var old: float = maxf(age, LEAST_AGE)
	var span: float = old / (1.0 - SHARE * clampf(fade, 0.0, 1.0))
	extra.span[row] = span
	extra.life[row] = span - old


func _drop_change(i: int) -> void:
	_change_born.remove_at(i)
	_change_spell.remove_at(i)
	_change_age.remove_at(i)


## Row `at` of `from` into row `row` of `to` (its own columns, `from`'s stride or wider).
func _copy_row(from: BeamView, at: int, to: BeamView, row: int) -> void:
	to.on[row] = from.on[at]
	to.count[row] = from.count[at]
	to.reach[row] = from.reach[at]
	to.caster[row] = from.caster[at]
	to.tag[row] = from.tag[at]
	to.born[row] = from.born[at]
	to.hit_at[row] = from.hit_at[at]
	to.life[row] = from.life[at]
	to.span[row] = from.span[at]
	to.spell[row] = from.spell[at]
	to.parts[row] = from.parts[at]
	for n in from.parts[at]:
		to.part_from[row * RayHit.PARTS_MOST + n] = from.part_from[at * RayHit.PARTS_MOST + n]
		to.part_spell[row * RayHit.PARTS_MOST + n] = from.part_spell[at * RayHit.PARTS_MOST + n]
	var first: int = at * from.stride
	var base: int = row * to.stride
	for n in from.count[at]:
		to.points[base + n] = from.points[first + n]


## Room for `rows` rows of `stride` points in `view`'s own columns, its rows kept.
func _fit(view: BeamView, rows: int, stride: int) -> void:
	var had: int = view.stride
	var kept: PackedVector2Array = view.points.duplicate() if had != stride else PackedVector2Array()
	var before: int = view.rows
	view.hold(rows, stride)
	if had == stride:
		return
	for row in before:
		for n in had:
			view.points[row * stride + n] = kept[row * had + n]
