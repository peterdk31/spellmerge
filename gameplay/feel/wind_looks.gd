extends RefCounted
## A wind-up's looks in turn on the staff tip (the owner, 2026-12-04: "each card's in turn"): a cast's
## wind-up is its staff's `wind_up` and its carriers' added up, and each carrier whose card names a
## wind-up look (`CarrierCard.wind_look`) shows it for its own share, in staff order (`cast_winding`'s
## `look_cards` and `look_seconds`, `CompiledGroup.wind_look_cards`). Its staff's own share goes to the
## first carrier that names one; a carrier that names none shows nothing for its share. So a Bolt and a
## Black Hole wind up as the bolt's look, then the hole's spiral; a Hammer beside a Black Hole is quiet
## for the slam's share.
##
## Each wind-up is laid out as windows (`begin`): a look's cue and the wind-up seconds it starts and
## ends at (`Vector3(start, end, total)`, what its parts are handed: `Feel._cue_span`). The first
## plays as the wind-up begins; each later one as the wind-up has run to its start (`step`, each frame:
## what has run is its seconds less what it has left, `Spells.cooldown_left`, so a chill stretches the
## windows with it and a freeze holds them). A part that lasts its window (a `spiral`) hands over to
## the next where it ends. A wind-up over (left, cancelled) or a new one of the same staff ends the
## layout. Feel owns one and steps it once a frame; `play` plays a window's cue. View only; sized once,
## allocates nothing a frame.

## The most wind-ups laid out at once (one more takes the place of the oldest), and the most looks
## a wind-up shows (the rest of its carriers' are left out).
const MOST: int = 8
const LOOKS: int = 8
## A window this near the wind-up's end lasts to its end.
const NEAR: float = 0.0001

## Each wind-up: its caster and staff (-1: free), its seconds, its windows and the next to play, its
## tint, cards (a packed look) and tag.
var _caster: PackedInt32Array = PackedInt32Array()
var _staff: PackedInt32Array = PackedInt32Array()
var _total: PackedFloat32Array = PackedFloat32Array()
var _count: PackedInt32Array = PackedInt32Array()
var _next: PackedInt32Array = PackedInt32Array()
var _tint: PackedColorArray = PackedColorArray()
var _look: PackedInt32Array = PackedInt32Array()
var _tag: PackedInt32Array = PackedInt32Array()
var _begun: PackedInt32Array = PackedInt32Array()
## Its windows (LOOKS a wind-up, wind-up * LOOKS + n): the cue and its start and end (seconds).
var _cue: Array[StringName] = []
var _start: PackedFloat32Array = PackedFloat32Array()
var _end: PackedFloat32Array = PackedFloat32Array()
var _begins: int = 0
## The spell runtime (`Spells`, or a view of it), asked whether a staff winds and what it has left.
var spells: Object = null
## Plays a window's cue: (caster, staff, cue, span `Vector3(start, end, total)`, tint, look, tag,
## follows: true for a window after the wind-up's first, which takes over the look before it).
var play: Callable = Callable()


func _init() -> void:
	_caster.resize(MOST)
	_caster.fill(-1)
	_staff.resize(MOST)
	_staff.fill(-1)
	_total.resize(MOST)
	_count.resize(MOST)
	_next.resize(MOST)
	_tint.resize(MOST)
	_look.resize(MOST)
	_tag.resize(MOST)
	_begun.resize(MOST)
	_cue.resize(MOST * LOOKS)
	_start.resize(MOST * LOOKS)
	_end.resize(MOST * LOOKS)


## A wind-up of `caster`'s staff `staff` began, `seconds` long: its carriers' looks `cards` (a card id,
## or `&""` for none; `cue_of` answers its look's cue, `&""` for none) and their shares `shares`, in
## staff order. Lays out its windows and plays those that start at once. Nothing for a wind-up with no look.
func begin(caster: int, staff: int, seconds: float, cards: Array[StringName], shares: PackedFloat32Array, cue_of: Callable, tint: Color, look: int, tag: int) -> void:
	end(caster, staff)
	if caster < 0 or staff < 0 or seconds <= 0.0:
		return
	var told: float = 0.0
	var first: int = -1
	for i in mini(cards.size(), shares.size()):
		told += maxf(shares[i], 0.0)
		if first < 0 and cards[i] != &"" and StringName(cue_of.call(cards[i])) != &"":
			first = i
	if first < 0:
		return
	var w: int = _free()
	var count: int = 0
	var at: float = 0.0
	for i in mini(cards.size(), shares.size()):
		var share: float = maxf(shares[i], 0.0) + (maxf(seconds - told, 0.0) if i == first else 0.0)
		var cue: StringName = StringName(cue_of.call(cards[i])) if cards[i] != &"" else &""
		var from: float = minf(at, seconds)
		at += share
		if cue == &"" or share <= 0.0 or count >= LOOKS or from >= seconds:
			continue
		_cue[w * LOOKS + count] = cue
		_start[w * LOOKS + count] = from
		_end[w * LOOKS + count] = minf(at, seconds)
		count += 1
	if count == 0:
		return
	# The last window lasts to the wind-up's end, whatever stretches it.
	if _end[w * LOOKS + count - 1] >= seconds - NEAR:
		_end[w * LOOKS + count - 1] = seconds
	_caster[w] = caster
	_staff[w] = staff
	_total[w] = seconds
	_count[w] = count
	_next[w] = 0
	_tint[w] = tint
	_look[w] = look
	_tag[w] = tag
	_begins += 1
	_begun[w] = _begins
	_play_due(w, 0.0)


## Each wind-up laid out: over (left or cancelled), it ends; else the windows it has run to play.
func step() -> void:
	var seen: Object = SpellsView.seen_of(spells)
	for w in MOST:
		if _caster[w] < 0:
			continue
		if seen == null or not bool(seen.call(&"is_winding", _caster[w], _staff[w])):
			_caster[w] = -1
			_staff[w] = -1
			continue
		var left: float = maxf(float(seen.call(&"cooldown_left", _caster[w], _staff[w])), 0.0)
		_play_due(w, maxf(_total[w] - left, 0.0))


## The windows of wind-up `w` that start by `run` seconds into it, played in turn.
func _play_due(w: int, run: float) -> void:
	while _caster[w] >= 0 and _next[w] < _count[w] and _start[w * LOOKS + _next[w]] <= run + NEAR:
		var n: int = w * LOOKS + _next[w]
		_next[w] += 1
		if play.is_valid():
			play.call(_caster[w], _staff[w], _cue[n], Vector3(_start[n], _end[n], _total[w]), _tint[w], _look[w], _tag[w], _next[w] > 1)


## The layout of `caster`'s staff `staff` ends (a new wind-up of it takes its place).
func end(caster: int, staff: int) -> void:
	for w in MOST:
		if _caster[w] == caster and _staff[w] == staff:
			_caster[w] = -1
			_staff[w] = -1


## Whether a card's look shows on the wind-up of `caster`'s staff `staff` `run` seconds into it (one
## of its windows holds it): the gathering motes keep out of its way (`wind_gathers.gd`'s `quiet`).
func shows_at(caster: int, staff: int, run: float) -> bool:
	for w in MOST:
		if _caster[w] != caster or _staff[w] != staff:
			continue
		for n in _count[w]:
			if run >= _start[w * LOOKS + n] - NEAR and run < _end[w * LOOKS + n] + NEAR:
				return true
	return false


## A free wind-up's place, else the oldest's.
func _free() -> int:
	var oldest: int = 0
	for w in MOST:
		if _caster[w] < 0:
			return w
		if _begun[w] < _begun[oldest]:
			oldest = w
	return oldest


## The windows of the wind-up of `caster`'s staff `staff` (for tests): each `Vector3(start, end,
## played: 1 or 0)` with its cue, as [cue, Vector3], in turn; empty for none.
func windows_of(caster: int, staff: int) -> Array:
	var out: Array = []
	for w in MOST:
		if _caster[w] != caster or _staff[w] != staff:
			continue
		for n in _count[w]:
			out.append([_cue[w * LOOKS + n], Vector3(_start[w * LOOKS + n], _end[w * LOOKS + n], 1.0 if n < _next[w] else 0.0)])
	return out
