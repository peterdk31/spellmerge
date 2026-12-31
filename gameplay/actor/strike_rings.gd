class_name StrikeRings
extends Node2D
## Where what its body sets off apart from itself will strike: a ring on the floor, as wide as it strikes, a second one
## closing on its edge until it does, from `SHOWS` seconds before. A shot is seen, but not where it ends, nor how far
## round it a blade there reaches (gameplay/actor/README.md). Put under an actor. It shows
## - the end of a shot that calls a strike from the sky (a Thunderbolt: a cloud's shadow gathers in its ring) or a blow (a
##   Scythe, a Katana, a Hammer) as it ends, reckoned to the first wall, its curl with it;
## - a shot whose timer sets off a blow: its ring travels with it, and closes once a beat;
## - each place where a shot's timer calls a strike from the sky, if it flies straight: its own ring there, which lies still;
## - the end of its body's own run (a Dash) that ends in one: from its wind-up on.
## What each strikes is `SpellsView.end_strike`'s to say; a shot that bends another way than a curl ends nobody knows where,
## and has none. Drawn only; nothing here allocates once its rings are made.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
## Its region gives the ring its square; nothing of it is seen.
const TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")
## What a ring is of: none, a shot's end, a shot's timer, one beat of it (`EndStrike.falls`), its body's run (still wound up, under way, over).
enum Of { NONE, END, BEAT, FALL, RUN_WINDS, RUN, RUN_OVER }
## How long before the strike a ring is there (s), and the most at once.
const SHOWS: float = 1.2
const MOST: int = 40
## A shot is looked at once in so many frames.
const LOOKS_EVERY: int = 6
## How fast a ring follows a shot that something turned on its way (px/s).
const FOLLOWS: float = 480.0
## A shot whose timer is due so little past the wall may still call its strike there (px): better a ring too many.
const AT_WALL: float = 12.0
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
## Which beat of its shot's timer it is of (`EndStrike.beat`; -1: of no one beat).
var _beat: PackedInt32Array = PackedInt32Array()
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
## How far ahead of where it is set off the middle of its blow is (px).
var _ahead: PackedFloat32Array = PackedFloat32Array()
## Seconds still to look for shots that set something off.
var _watch: float = 0.0
var _frame: int = 0


func _ready() -> void:
	actor = get_parent() as Actor
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	for column: Variant in [_of, _seq, _slot, _beat, _shown, _left, _goal, _whole, _after, _closed, _run, _ahead]:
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
		strike.at = _run_end(strike.run, strike.ahead, direction)
		strike.way = direction.angle()
		strike.left = seconds + strike.run_takes + strike.wait
		var row: int = _begin(Of.RUN_WINDS, strike)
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
		var strike: EndStrike = strike_of(shots, _seen(), actor.projectiles.grid().view, _slot[at])
		if strike.wide > 0.0:
			_aim(at, strike)
			_rings[at].position = _goal[at]
		# (With no beat to come it goes.)
		return _left[at] > -LATE
	if _of[at] == Of.FALL:
		# (Once called, what winds up on its own strikes without its shot.)
		return _left[at] > 0.0 and (flies or _left[at] <= _after[at])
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
					_goal[at] = _run_end(_run[at].x, _ahead[at], way).round()
					_looks[at].set_shader_parameter(&"ring_way", way.angle())
				_left[at] = maxf(_left[at], _run[at].y + _after[at])
			elif dashes:
				_of[at] = Of.RUN
				_left[at] = _run[at].y + _after[at]
			else:
				# Broken off, or its body has not set off yet: what was left of its wind-up counts no more.
				_left[at] = minf(_left[at], _run[at].y + _after[at])
				return _left[at] > _run[at].y + _after[at] - LATE
		Of.RUN:
			if not dashes:
				_of[at] = Of.RUN_OVER
				_left[at] = _after[at]
		Of.RUN_OVER:
			_goal[at] = _ahead_of(actor.projectiles.shot_view.get_anchor(actor.id), _ahead[at], float(_looks[at].get_shader_parameter(&"ring_way"))).round()
			return _left[at] > -LATE
	return true


## Where the middle of a blow is, `ahead` px on, that a run of its body `far` px along `way` ends in: its feet stop short of a wall.
func _run_end(far: float, ahead: float, way: Vector2) -> Vector2:
	var from: Vector2 = actor.projectiles.shot_view.get_anchor(actor.id)
	var feet: float = actor.seen.foot_radius()
	var end: Vector2 = actor.projectiles.grid().view.clip_to_room(from, from + way * (far + feet))
	return _ahead_of(from + way * maxf(from.distance_to(end) - feet, 0.0), ahead, way.angle())


func _ahead_of(at: Vector2, ahead: float, way: float) -> Vector2:
	return actor.projectiles.grid().view.clip_to_room(at, at + Vector2.from_angle(way) * ahead) if ahead > 0.0 else at


## Begins a ring for each strike the shot in `slot` sets off within `SHOWS` seconds that has none yet.
func _look_at(shots: ShotView, slot: int) -> void:
	if _seen().end_strike(shots.get_tag_of(slot), true).wide <= 0.0:
		return
	# (On, however long it flies: its way may be slowed and end at no wall yet.)
	_watch = WATCHES
	var walls: RoomGridView = actor.projectiles.grid().view
	var strike: EndStrike = strike_of(shots, _seen(), walls, slot)
	var later: int = 0
	while strike.falls and strike.left <= SHOWS:
		_tell(shots, slot, strike)
		later += 1
		strike = strike_of(shots, _seen(), walls, slot, later)
	if strike.wide > 0.0 and not strike.falls:
		_tell(shots, slot, strike)


## The ring for `strike` of the shot in `slot`: begun once it is near, or put right.
func _tell(shots: ShotView, slot: int, strike: EndStrike) -> void:
	var row: int = _row_of(shots.get_seq_of(slot), strike.beat)
	if row >= 0:
		# (Something may have bent or stopped it since.)
		_aim(row, strike)
	elif strike.left <= SHOWS:
		row = _begin(Of.FALL if strike.falls else Of.BEAT if strike.every > 0.0 else Of.END, strike)
		if row >= 0:
			_slot[row] = slot
			_seq[row] = shots.get_seq_of(slot)


## The strike the shot in `slot` will set off between `walls`, with where, which way and when (`EndStrike.at`, `way`,
## `left`); one `wide` 0 for none. Of one that `falls`, the `later`th after the next. `seen`'s one answer (`SpellsView.end_strike`): read at once.
static func strike_of(shots: ShotView, seen: SpellsView, walls: RoomGridView, slot: int, later: int = 0) -> EndStrike:
	var tag: int = shots.get_tag_of(slot)
	# (Most shots set off none at all.)
	var strike: EndStrike = seen.end_strike(tag, true)
	if strike.wide <= 0.0:
		return strike
	if strike.falls:
		return _fall_of(shots, walls, slot, strike, later)
	if strike.every > 0.0:
		var until: float = strike.next_beat(shots.age_of(slot), shots.span_of(slot), shots.time_left(slot))
		if until < 0.0:
			strike.clear()
			return strike
		strike.at = shots.get_position_of(slot)
		strike.way = shots.heading_of(slot).angle()
		strike.left = until
	else:
		var end: Vector4 = shots.end_of(slot, walls)
		strike = seen.end_strike(tag, end.w < shots.time_left(slot) - 0.001)
		strike.at = Vector2(end.x, end.y)
		strike.way = end.z
		strike.left = end.w + strike.wait
	if strike.ahead > 0.0:
		strike.at = walls.clip_to_room(strike.at, strike.at + Vector2.from_angle(strike.way) * strike.ahead)
	return strike


## `strike` as the `later`th after the next beat of the timer of the shot in `slot` lets it fall: where the shot is then,
## between `walls`; none once the shot ends sooner, in its time or at a wall.
static func _fall_of(shots: ShotView, walls: RoomGridView, slot: int, strike: EndStrike, later: int) -> EndStrike:
	var age: float = shots.age_of(slot)
	var first: float = SpellRuntime.first_tick(strike.every, shots.span_of(slot))
	strike.beat = maxi(floori((age - first) / strike.every) + 1, 0) + later
	var until: float = maxf(first + strike.every * strike.beat - age, 0.0)
	var from: Vector2 = shots.get_position_of(slot)
	var on: Vector2 = from + shots.heading_of(slot) * shots.way_in(slot, until)
	strike.at = walls.clip_to_room(from, on)
	strike.way = shots.heading_of(slot).angle()
	strike.left = until + strike.wait
	if until >= shots.time_left(slot) or strike.at.distance_to(on) > AT_WALL:
		strike.clear()
	return strike


## The ring of the shot born `seq` (of `beat` of its timer), or -1.
func _row_of(seq: int, beat: int) -> int:
	for row in MOST:
		if _of[row] >= Of.END and _of[row] <= Of.FALL and _seq[row] == seq and _beat[row] == beat:
			return row
	return -1


## Begins a ring of `strike`: which, or -1 with all in use.
func _begin(of: Of, strike: EndStrike) -> int:
	var row: int = _of.find(Of.NONE)
	if row < 0:
		return -1
	_of[row] = of
	_whole[row] = maxf(strike.every if of == Of.BEAT else strike.left, 0.01)
	_after[row] = strike.wait
	_beat[row] = strike.beat
	_ahead[row] = strike.ahead
	_closed[row] = 0.0
	var side: float = ceilf(strike.wide * 2.0 + 8.0)
	_rings[row].region_rect = Rect2(0.0, 0.0, side, side)
	_looks[row].set_shader_parameter(&"ring_radius", strike.wide)
	_looks[row].set_shader_parameter(&"ring_side", side)
	_looks[row].set_shader_parameter(&"ring_cloud", 1.0 if strike.from_sky else 0.0)
	_looks[row].set_shader_parameter(&"ring_half", strike.half)
	_aim(row, strike)
	_rings[row].position = _goal[row]
	_show(row, 0.0)
	return row


## Ring `row` is where, which way and when `strike` says.
func _aim(row: int, strike: EndStrike) -> void:
	_goal[row] = strike.at.round()
	_left[row] = strike.left
	_looks[row].set_shader_parameter(&"ring_way", strike.way)


func _show(row: int, share: float) -> void:
	_shown[row] = share
	_rings[row].visible = share > 0.0
	_looks[row].set_shader_parameter(&"ring_share", share)
	_looks[row].set_shader_parameter(&"telegraph_progress", _closed[row])
