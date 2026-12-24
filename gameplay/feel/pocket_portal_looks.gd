extends Node2D
## The pocket worlds' portals as the view draws them (open-world OW13, docs/milestones/open-world.md,
## "D. Pocket worlds"): each open pocket's entrance and its ways out (one a pocket room), as the bus
## tells them (`pocket_portals_shown`). A portal is a ring of void on the floor round a slit of
## rift-light (the rift shard's lime, Arc), its rim turning slowly; one that may not be walked into yet
## (its room sealed by a fight) is dimmed to the void's shadow, its slit shut.
##
## **Smooth** (docs/STYLE.md): every change plays its frames. A portal opens over OPEN_FRAMES stepped
## frames at FPS (at least 3, the plan's: its ring grows out a step a frame, then its slit splits
## open), and closes over the same, backwards; a portal readied or held steps through DIM_STAGES shades
## each way. Its rim's turning is continuous. After a restore (`again`), what is told is drawn as it
## stands, never played in again.
##
## A child of Feel, top level (world space). View only: never state, nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")

## Over the floor and its marks, under the bodies, as the gather doors' look.
const Z: int = 0
## Frames a second the changes step at.
const FPS: float = 12.0
## The frames a portal opens and closes over (the plan: at least 3).
const OPEN_FRAMES: int = 6
## The shades between held (0) and ready.
const DIM_STAGES: int = 3
## The ring's outer radius and its thickness, the slit's half height at its widest, in pixels.
const RADIUS: int = 14
const RING: int = 3
const SLIT: int = 7
## How fast the rim's bright marks turn round it, in turns a second.
const TURN: float = 0.25
## How many bright marks the rim has.
const MARKS: int = 3

## Colours: the void's shades (shadow, base, light) for the ring, the rift-light's for the slit.
var ring_colours: PackedColorArray = Palette.shades_of(&"void")
var slit_colours: PackedColorArray = Palette.shades_of(&"arc")

## Each portal drawn, by its key (`_key`: its pocket's source and its place among its pocket's
## portals): its middle, its frame now and wanted (0 shut ... OPEN_FRAMES open), its shade now and
## wanted (0 held ... DIM_STAGES ready).
var _keys: PackedInt64Array = PackedInt64Array()
var _middles: PackedVector2Array = PackedVector2Array()
var _frames: PackedInt32Array = PackedInt32Array()
var _frames_wanted: PackedInt32Array = PackedInt32Array()
var _shades: PackedInt32Array = PackedInt32Array()
var _shades_wanted: PackedInt32Array = PackedInt32Array()
var _clock: float = 0.0
var _turn: float = 0.0


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.pocket_portals_shown, _on_portals_shown)


## How many portals are drawn (one still closing too; for tests).
func portals() -> int:
	return _keys.size()


## Portal `index`'s frame now (0 shut ... OPEN_FRAMES open) and its shade (for tests).
func frame_of(index: int) -> int:
	return _frames[index] if index >= 0 and index < _frames.size() else -1


func shade_of(index: int) -> int:
	return _shades[index] if index >= 0 and index < _shades.size() else -1


## Portal `index`'s middle (for tests).
func middle_of(index: int) -> Vector2:
	return _middles[index] if index >= 0 and index < _middles.size() else Vector2.INF


## True while a portal still opens, closes or changes its shade.
func is_moving() -> bool:
	return _frames != _frames_wanted or _shades != _shades_wanted


## One step of every change (a frame at FPS); a portal closed all the way goes.
func advance() -> void:
	var at: int = _keys.size() - 1
	while at >= 0:
		_frames[at] += signi(_frames_wanted[at] - _frames[at])
		_shades[at] += signi(_shades_wanted[at] - _shades[at])
		if _frames[at] == 0 and _frames_wanted[at] == 0:
			_drop(at)
		at -= 1
	queue_redraw()


func _process(delta: float) -> void:
	if _keys.is_empty():
		return
	# The rim turns all the time a portal stands (continuous, Smooth); its changes step at FPS.
	_turn = fmod(_turn + delta * TURN, 1.0)
	queue_redraw()
	if not is_moving():
		_clock = 0.0
		return
	_clock += delta
	var step: float = 1.0 / FPS
	while _clock >= step:
		_clock -= step
		advance()


func _draw() -> void:
	for at in _keys.size():
		_draw_portal(at)


## Portal `at`: its ring grown out by its frame (the first half of the frames), then its slit split
## open (the second half); dimmed by its shade.
func _draw_portal(at: int) -> void:
	var middle := Vector2i(_middles[at].round())
	var grown: int = mini(_frames[at] * 2, OPEN_FRAMES)
	var outer: int = maxi((RADIUS * grown) / OPEN_FRAMES, 1)
	var dim: bool = _shades[at] < DIM_STAGES
	var lit: Color = ring_colours[2] if _shades[at] >= DIM_STAGES else (ring_colours[1] if _shades[at] > 0 else ring_colours[0])
	var inner: int = maxi(outer - RING, 0)
	for y in range(-outer, outer + 1):
		var half_out: int = int(sqrt(float(outer * outer - y * y)))
		var half_in: int = int(sqrt(float(inner * inner - y * y))) if absi(y) < inner else -1
		var colour: Color = lit if y < 0 else ring_colours[1 if not dim else 0]
		if half_in < 0:
			draw_rect(Rect2(middle.x - half_out, middle.y + y, half_out * 2 + 1, 1), colour)
		else:
			draw_rect(Rect2(middle.x - half_out, middle.y + y, half_out - half_in, 1), colour)
			draw_rect(Rect2(middle.x + half_in + 1, middle.y + y, half_out - half_in, 1), colour)
			draw_rect(Rect2(middle.x - half_in, middle.y + y, half_in * 2 + 1, 1), Palette.OUTLINE)
	# The rim's bright marks, turning (only once the ring is whole).
	if grown >= OPEN_FRAMES and not dim:
		for mark in MARKS:
			var angle: float = TAU * (_turn + float(mark) / float(MARKS))
			var spot := Vector2(cos(angle), sin(angle)) * (float(outer) - float(RING) * 0.5)
			draw_rect(Rect2(Vector2(middle) + spot.round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), slit_colours[2])
	# The slit: a lens of rift-light split open over the second half of the frames, shut while held.
	var opened: int = maxi(_frames[at] * 2 - OPEN_FRAMES, 0)
	var half: int = (SLIT * opened) / OPEN_FRAMES
	if dim:
		half = (half * _shades[at]) / DIM_STAGES
	if half <= 0:
		return
	for y in range(-half, half + 1):
		var width: int = maxi(int(round(2.0 * (1.0 - absf(float(y)) / float(half + 1)))), 0)
		draw_rect(Rect2(middle.x - width, middle.y + y, width * 2 + 1, 1), slit_colours[1])
		draw_rect(Rect2(middle.x, middle.y + y, 1, 1), slit_colours[2])


## The portals as they stand (`pocket_portals_shown`): one told and not drawn opens; one drawn and no
## longer told closes; each told takes its middle and its shade. `again` (a restore): drawn as it
## stands, at once.
func _on_portals_shown(sources: PackedInt32Array, places: PackedVector2Array, ends: PackedInt32Array, ready: PackedByteArray, again: bool) -> void:
	for at in _keys.size():
		_frames_wanted[at] = 0
	var start: int = 0
	for pocket in sources.size():
		for place in range(start, ends[pocket]):
			var key: int = _key(sources[pocket], place - start)
			var at: int = _keys.find(key)
			if at < 0:
				_keys.append(key)
				_middles.append(places[place])
				_frames.append(0)
				_frames_wanted.append(0)
				_shades.append(DIM_STAGES if ready[place] != 0 else 0)
				_shades_wanted.append(0)
				at = _keys.size() - 1
			_middles[at] = places[place]
			_frames_wanted[at] = OPEN_FRAMES
			_shades_wanted[at] = DIM_STAGES if ready[place] != 0 else 0
		start = ends[pocket]
	if again:
		var at: int = _keys.size() - 1
		while at >= 0:
			_frames[at] = _frames_wanted[at]
			_shades[at] = _shades_wanted[at]
			if _frames[at] == 0:
				_drop(at)
			at -= 1
	queue_redraw()


## A portal's key: its pocket's source and its place among its pocket's portals (0 the entrance).
static func _key(source: int, index: int) -> int:
	return source * 256 + index


func _drop(at: int) -> void:
	_keys.remove_at(at)
	_middles.remove_at(at)
	_frames.remove_at(at)
	_frames_wanted.remove_at(at)
	_shades.remove_at(at)
	_shades_wanted.remove_at(at)
