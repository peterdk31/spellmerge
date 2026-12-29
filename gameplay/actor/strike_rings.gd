class_name StrikeRings
extends Node2D
## Where what its body sets off apart from itself will strike: a ring on the floor, as wide as it strikes, a second one
## closing on its edge until it does, from `SHOWS` seconds before. A shot is seen, but not where it ends, nor how far
## round it a blade there reaches (gameplay/actor/README.md). Put under an actor. It shows
## - the end of a shot that calls a strike from the sky (a Thunderbolt: a cloud's shadow gathers in its ring) or a blow (a
##   Scythe, a Katana, a Hammer) as it ends, reckoned to the first wall, its curl with it;
## - a shot whose timer sets off a blow: its ring travels with it, and closes once a beat;
## - the end of its body's own run (a Dash) that ends in one: from its wind-up on.
## What each strikes is `SpellsView.end_strike`'s to say; a shot that bends another way than a curl ends nobody knows where,
## and has none. Drawn only; nothing here allocates once its rings are made.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
## Its region gives the ring its square; nothing of it is seen.
const TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")
## What a ring is of: none, a shot's end, a shot's timer, its body's run (still wound up, under way, over).
enum Of { NONE, END, BEAT, RUN_WINDS, RUN, RUN_OVER }
## How long before the strike a ring is there (s), and the most at once.
const SHOWS: float = 1.2
const MOST: int = 16
## A shot is looked at once in so many frames.
const LOOKS_EVERY: int = 6
## How fast a ring follows a shot that something turned on its way (px/s).
const FOLLOWS: float = 480.0
## A shot that ends so close to its reckoned end came to it, and a run so soon after its wind-up has left (s).
const LATE: float = 0.08
## How long after such a cast began, or the last of its shots or rings was seen, they are looked for (s).
const WATCHES: float = 3.0
## How soon a ring is whole, and how soon it goes, or opens again for a timer's next beat, once it has struck (shares a second).
const COMES: float = 6.0
const GOES: float = 5.0

@export var ramp_base: Color = Color(1.0, 0.72, 0.2)
@export var ramp_light: Color = Color(1.0, 0.94, 0.68)

var actor: Actor = null
var _rings: Array[Sprite2D] = []
var _looks: Array[ShaderMaterial] = []
## By ring: what it is of (`Of`), the shot it is of (its birth) and its slot (a run: the staff that casts it), how much of it
## is shown, the seconds until its strike, how many there were as it began, and how far its second ring has closed.
var _of: PackedByteArray = PackedByteArray()
var _seq: PackedInt64Array = PackedInt64Array()
var _slot: PackedInt32Array = PackedInt32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
var _closed: PackedFloat32Array = PackedFloat32Array()
## How long after it is set off it strikes (s): it lies on for that long.
var _after: PackedFloat32Array = PackedFloat32Array()
## Where it goes as its shot is bent on its way.
var _goal: PackedVector2Array = PackedVector2Array()
## A run's: how far it goes (px) and how long it takes (s).
var _run: PackedVector2Array = PackedVector2Array()
## Seconds still to look for shots that set something off.
var _watch: float = 0.0
var _frame: int = 0


func _ready() -> void:
	actor = get_parent() as Actor
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	for column: Variant in [_of, _seq, _slot, _shown, _left, _goal, _whole, _after, _closed, _run]:
		column.resize(MOST)
	for at in MOST:
		var ring := Sprite2D.new()
		var look := ShaderMaterial.new()
		look.shader = RING_SHADER
		look.set_shader_parameter(&"ramp_base", ramp_base)
		look.set_shader_parameter(&"ramp_light", ramp_light)
		ring.texture = TEXTURE
		ring.material = look
		ring.region_enabled = true
		ring.visible = false
		add_child(ring)
		_rings.append(ring)
		_looks.append(look)
	if actor != null and actor.events != null:
		ViewLater.hear(actor.events.cast_winding, _on_winding)


func _exit_tree() -> void:
	if actor != null and actor.events != null and ViewLater.hears(actor.events.cast_winding, _on_winding):
		ViewLater.unhear(actor.events.cast_winding, _on_winding)


func _on_winding(caster: int, hand: int, _card: StringName, _origin: Vector2, direction: Vector2, seconds: float, _tint: Color, _look: int, tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
	if caster != actor.id:
		return
	var strike: EndStrike = _seen().end_strike(tag, true)
	if strike.wide <= 0.0:
		return
	_watch = WATCHES
	if strike.run > 0.0:
		var row: int = _begin(Of.RUN_WINDS, strike, _run_end(strike.run, direction), direction.angle(), seconds + strike.run_takes + strike.wait)
		if row >= 0:
			_slot[row] = hand
			_run[row] = Vector2(strike.run, strike.run_takes)


func _seen() -> SpellsView:
	return SpellsView.seen_of(actor.spells) as SpellsView


func _process(delta: float) -> void:
	if _watch <= 0.0:
		return
	_watch -= delta
	var shots: ShotView = actor.projectiles.shot_view
	for at in MOST:
		if _of[at] == Of.NONE:
			continue
		_watch = WATCHES
		_left[at] -= delta
		var lives: bool = _step_run(at) if _of[at] >= Of.RUN_WINDS else _step_shot(shots, at)
		_rings[at].position = _rings[at].position.move_toward(_goal[at], FOLLOWS * delta)
		var closed: float = clampf(1.0 - _left[at] / _whole[at], 0.0, 1.0)
		# (A timer's opens again for its next beat, never at one jump.)
		_closed[at] = maxf(closed, _closed[at] - COMES * delta)
		_show(at, move_toward(_shown[at], 1.0 if lives else 0.0, (COMES if lives else GOES) * delta))
		if not lives and _shown[at] <= 0.0:
			_of[at] = Of.NONE
	_frame = (_frame + 1) % LOOKS_EVERY
	for slot in range(_frame, shots.slot_high(), LOOKS_EVERY):
		if shots.get_actor_of(slot) == actor.id and shots.is_alive(slot):
			_look_at(shots, slot)


## Whether ring `at`, of a shot, still tells of a strike to come.
func _step_shot(shots: ShotView, at: int) -> bool:
	# (One that a player turned is no more its body's.)
	var flies: bool = shots.is_alive(_slot[at]) and shots.get_actor_of(_slot[at]) == actor.id and shots.get_seq_of(_slot[at]) == _seq[at]
	if _of[at] == Of.BEAT and flies:
		_goal[at] = shots.get_position_of(_slot[at]).round()
		_rings[at].position = _goal[at]
		# (Whole while it strikes; with no beat to come it goes.)
		return _left[at] > -LOOKS_EVERY * 2.0 / 60.0
	# (One that struck somebody on its way sets nothing off.)
	return flies or (_left[at] > -LATE and _left[at] <= _after[at] + LATE)


## Whether ring `at`, of its body's run, still tells of a strike to come: it moves on from the wind-up to the run, and
## lies where the body really is once that is over.
func _step_run(at: int) -> bool:
	var dashes: bool = actor.seen.is_dashing()
	match _of[at]:
		Of.RUN_WINDS:
			if _seen().is_winding(actor.id, _slot[at]):
				var way: Vector2 = _seen().aim_of(actor.id)
				if way.is_finite():
					_goal[at] = _run_end(_run[at].x, way).round()
					_looks[at].set_shader_parameter(&"ring_way", way.angle())
				_left[at] = maxf(_left[at], _run[at].y + _after[at])
			elif dashes:
				_of[at] = Of.RUN
				_left[at] = _run[at].y + _after[at]
			else:
				# Broken off, or its body has not set off yet.
				return _left[at] > _run[at].y + _after[at] - LATE
		Of.RUN:
			if not dashes:
				_of[at] = Of.RUN_OVER
				_left[at] = _after[at]
		Of.RUN_OVER:
			_goal[at] = actor.projectiles.shot_view.get_anchor(actor.id).round()
			return _left[at] > -LATE
	return true


## Where a run of its body `far` px along `way` ends.
func _run_end(far: float, way: Vector2) -> Vector2:
	var from: Vector2 = actor.projectiles.shot_view.get_anchor(actor.id)
	return actor.projectiles.grid().view.clip_to_room(from, from + way * far)


## Begins a ring for the shot in `slot` if it sets a strike off within `SHOWS` seconds and has none yet.
func _look_at(shots: ShotView, slot: int) -> void:
	var tag: int = shots.get_tag_of(slot)
	if _seen().end_strike(tag, true).wide <= 0.0:
		return
	# (On, however long it flies: its way may be slowed and end at no wall yet.)
	_watch = WATCHES
	var strike: Vector4 = strike_of(shots, _seen(), actor.projectiles.grid().view, slot)
	if strike.z <= 0.0:
		return
	var row: int = _row_of(shots.get_seq_of(slot))
	if row >= 0:
		# (Something may have bent or stopped it since.)
		_goal[row] = Vector2(strike.x, strike.y).round()
		_left[row] = strike.w
	elif strike.w <= SHOWS:
		var what: EndStrike = _seen().end_strike(tag, true)
		row = _begin(Of.BEAT if what.every > 0.0 else Of.END, what, Vector2(strike.x, strike.y), shots.heading_of(slot).angle(), strike.w)
		if row >= 0:
			_slot[row] = slot
			_seq[row] = shots.get_seq_of(slot)
			if what.every > 0.0:
				_whole[row] = what.every


## The strike the shot in `slot` will set off between `walls`: the middle of it (x, y), how wide (0: none), and the seconds until then.
static func strike_of(shots: ShotView, seen: SpellsView, walls: RoomGridView, slot: int) -> Vector4:
	var tag: int = shots.get_tag_of(slot)
	# (Most shots set off none at all.)
	var strike: EndStrike = seen.end_strike(tag, true)
	if strike.wide <= 0.0:
		return Vector4.ZERO
	if strike.every > 0.0:
		var until: float = strike.next_beat(shots.age_of(slot), shots.span_of(slot), shots.time_left(slot))
		var now: Vector2 = shots.get_position_of(slot)
		return Vector4(now.x, now.y, strike.wide, until) if until >= 0.0 else Vector4.ZERO
	var end: Vector4 = shots.end_of(slot, walls)
	strike = seen.end_strike(tag, end.w < shots.time_left(slot) - 0.001)
	var at := Vector2(end.x, end.y)
	if strike.ahead > 0.0:
		at = walls.clip_to_room(at, at + Vector2.from_angle(end.z) * strike.ahead)
	return Vector4(at.x, at.y, strike.wide, end.w + strike.wait)


## The ring of the shot born `seq`, or -1.
func _row_of(seq: int) -> int:
	for row in MOST:
		if (_of[row] == Of.END or _of[row] == Of.BEAT) and _seq[row] == seq:
			return row
	return -1


## Begins a ring of `strike` round `at`, its way `turn` (rad), `left` seconds before it strikes: which, or -1 with all in use.
func _begin(of: Of, strike: EndStrike, at: Vector2, turn: float, left: float) -> int:
	var row: int = _of.find(Of.NONE)
	if row < 0:
		return -1
	_of[row] = of
	_left[row] = left
	_whole[row] = maxf(left, 0.01)
	_after[row] = strike.wait
	_closed[row] = 0.0
	var side: float = ceilf(strike.wide * 2.0 + 8.0)
	_goal[row] = at.round()
	_rings[row].position = _goal[row]
	_rings[row].region_rect = Rect2(0.0, 0.0, side, side)
	_looks[row].set_shader_parameter(&"ring_radius", strike.wide)
	_looks[row].set_shader_parameter(&"ring_side", side)
	_looks[row].set_shader_parameter(&"ring_cloud", 1.0 if strike.from_sky else 0.0)
	_looks[row].set_shader_parameter(&"ring_half", strike.half)
	_looks[row].set_shader_parameter(&"ring_way", turn)
	_show(row, 0.0)
	return row


func _show(row: int, share: float) -> void:
	_shown[row] = share
	_rings[row].visible = share > 0.0
	_looks[row].set_shader_parameter(&"ring_share", share)
	_looks[row].set_shader_parameter(&"telegraph_progress", _closed[row])
