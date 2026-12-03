extends Control
## The wards a seat's shown body holds (run loop RL7b, docs/milestones/run-loop.md, "Relics": "the
## corner panel shows each ward held as a small icon in its element's colour"), on the corner panel's
## purse row after the rerolls (`player_panel.gd`, `set_wards`): a small shield an element
## (`WardMarks.SHIELDS`: a flame, a crystal, a bolt on it, so never told by colour alone), then the
## self and team wards' (RL7c: a hole through it, two figures), in `RelicBase.SIGNS`' order, a bit each
## (`RelicBase.sign_bits_of`). `panels.gd` tells it from the relics bag (`bag_changed`: each relic's
## `ward` and `passes`), a possessed foe's while possessing.
##
## Smooth (docs/STYLE.md): a ward taken slides its shield up into view from under the row's edge, and
## one let go sinks out; each a play of POSE_COUNT poses held POSE_TIME each, by whole pixels, cut by
## the control's edge (`clip_contents`), never faded. The room it takes grows and shrinks with the
## plays by whole pixels, so the row never moves in one jump. `set_wards(bits, true)` (a snapshot, a
## change of body) draws them as they stand at once.
##
## Display only: no input, no simulation state. It processes only while a play runs, draws in whole
## pixels and allocates nothing a frame.

const WardMarks := preload("res://hud/widgets/ward_marks.gd")
## How long each pose holds (seconds), and the poses of a play (four, three frames each at 60 a second).
const POSE_TIME: float = 0.05
const POSE_COUNT: int = 4
## A shield's downward offset each pose, as a share of its height (rounded to whole pixels): in, out.
const APPEAR: PackedFloat32Array = [0.75, 0.5, 0.25, 0.0]
const LEAVE: PackedFloat32Array = [0.25, 0.5, 0.75, 1.0]
## The gap after each shield (layout pixels), and the room above it for its outline.
const GAP: int = 2
const EDGE: int = 1

## The ward bits held now (as told) and shown (each slot's: shown or playing).
var _target: int = 0
var _shown: int = 0
## Each slot's play: 0 none, 1 in, -1 out; its pose and the seconds in it.
var _play: PackedInt32Array = PackedInt32Array()
var _pose: PackedInt32Array = PackedInt32Array()
var _time: PackedFloat32Array = PackedFloat32Array()
## Each slot's shades, read once.
var _shades: Array[PackedColorArray] = []


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	visible = false
	for sign_name: StringName in RelicBase.SIGNS:
		_shades.append(WardMarks.shades_of(sign_name))
	_play.resize(RelicBase.SIGNS.size())
	_pose.resize(RelicBase.SIGNS.size())
	_time.resize(RelicBase.SIGNS.size())


## The shown body holds the wards `bits` (`RelicBase.sign_bits_of`, a bit a slot of `RelicBase.SIGNS`).
## `at_once`: drawn as they stand.
func set_wards(bits: int, at_once: bool) -> void:
	_target = bits
	for slot in RelicBase.SIGNS.size():
		var bit: int = 1 << slot
		var want: bool = (bits & bit) != 0
		var has: bool = (_shown & bit) != 0
		if at_once:
			_play[slot] = 0
			_shown = (_shown | bit) if want else (_shown & ~bit)
		elif want != has and _play[slot] == 0:
			_start(slot, want)
	_refresh()


## The wards drawn now (playing in or out included).
func shown_wards() -> int:
	return _shown


## True while any shield slides.
func is_playing() -> bool:
	return _play.has(1) or _play.has(-1)


## How far down slot `slot`'s shield is drawn now (whole pixels).
func offset_of(slot: int) -> int:
	var tall: float = float(WardMarks.SHIELD_SIZE.y + EDGE * 2)
	if _play[slot] == 1:
		return roundi(APPEAR[_pose[slot]] * tall)
	if _play[slot] == -1:
		return roundi(LEAVE[_pose[slot]] * tall)
	return 0


## Step the plays `delta` seconds on (each frame by `_process`; a test calls it itself).
func advance(delta: float) -> void:
	for slot in _play.size():
		if _play[slot] == 0:
			continue
		_time[slot] += delta
		while _play[slot] != 0 and _time[slot] >= POSE_TIME:
			_time[slot] -= POSE_TIME
			_pose[slot] += 1
			if _pose[slot] >= POSE_COUNT:
				if _play[slot] == -1:
					_shown &= ~(1 << slot)
				_play[slot] = 0
				_pose[slot] = 0
				_time[slot] = 0.0
				# Told otherwise meanwhile: play back toward it.
				var want: bool = (_target & (1 << slot)) != 0
				if want != ((_shown & (1 << slot)) != 0):
					_start(slot, want)
	_refresh()


func _process(delta: float) -> void:
	advance(delta)


func _start(slot: int, appear: bool) -> void:
	_play[slot] = 1 if appear else -1
	_pose[slot] = 0
	_time[slot] = 0.0
	if appear:
		_shown |= 1 << slot


## The room a slot takes now: its whole width at rest, as much as shows while it slides.
func _room_of(slot: int) -> float:
	if (_shown & (1 << slot)) == 0:
		return 0.0
	var tall: float = float(WardMarks.SHIELD_SIZE.y + EDGE * 2)
	var share: float = 1.0 - float(offset_of(slot)) / tall
	return roundf(float(WardMarks.SHIELD_SIZE.x + EDGE * 2 + GAP) * share)


func _refresh() -> void:
	var wide: float = 0.0
	for slot in _play.size():
		wide += _room_of(slot)
	var room := Vector2(wide, float(WardMarks.SHIELD_SIZE.y + EDGE * 2) if wide > 0.0 else 0.0)
	if custom_minimum_size != room:
		custom_minimum_size = room
	visible = _shown != 0
	set_process(is_playing())
	queue_redraw()


func _draw() -> void:
	var x: float = 0.0
	for slot in _play.size():
		if (_shown & (1 << slot)) == 0:
			continue
		var sign_name: StringName = RelicBase.SIGNS[slot]
		WardMarks.draw_picture(self, WardMarks.SHIELDS[sign_name], Vector2(x + EDGE, EDGE + offset_of(slot)), _shades[slot])
		x += _room_of(slot)
