class_name StrikeRings
extends Node2D
## Where the shots of its body will call a strike from the sky (`on expire` with a Thunderbolt after it): a ring on the
## floor at the end of each one's way, as wide as the bolt strikes, a cloud's shadow gathering in it, from `SHOWS`
## seconds before. The Thunderbolt itself has no warning, and a shot is seen, but not where it ends
## (gameplay/actor/README.md). Put under an actor.
##
## Reckoned along a straight way up to the first wall, so it is right for shots that fly straight, slowed or stopped on
## the way or not; one that bends (`SpellsView.strike_at_end`) gets none. Drawn only; nothing here allocates once its rings are made.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
## Its region gives the ring its square; nothing of it is seen.
const TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")
## How long before the strike a ring is there (s), and the most at once.
const SHOWS: float = 1.2
const MOST: int = 12
## A shot is looked at once in so many frames.
const LOOKS_EVERY: int = 6
## How fast a ring follows a shot that something turned on its way (px/s).
const FOLLOWS: float = 480.0
## A shot that ends so close to its reckoned end came to it (s).
const LATE: float = 0.05
## How long after such a cast began, or the last of its shots or rings was seen, they are looked for (s).
const WATCHES: float = 3.0
## How soon a ring is whole, and how soon it goes once its bolt has struck (shares a second).
const COMES: float = 6.0
const GOES: float = 5.0

@export var ramp_base: Color = Color(1.0, 0.72, 0.2)
@export var ramp_light: Color = Color(1.0, 0.94, 0.68)

var actor: Actor = null
var _rings: Array[Sprite2D] = []
var _looks: Array[ShaderMaterial] = []
## By ring: the shot it is of (its birth; -1: none), its slot, how much of it is shown, the seconds until its strike,
## and how many there were as it began.
var _seq: PackedInt64Array = PackedInt64Array()
var _slot: PackedInt32Array = PackedInt32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
## How long after its shot ends its bolt strikes (s): it lies on for that long.
var _after: PackedFloat32Array = PackedFloat32Array()
## Where it goes as its shot is bent on its way.
var _goal: PackedVector2Array = PackedVector2Array()
## Seconds still to look for shots that call a strike.
var _watch: float = 0.0
var _frame: int = 0


func _ready() -> void:
	actor = get_parent() as Actor
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	for column: Variant in [_seq, _slot, _shown, _left, _goal, _whole, _after]:
		column.resize(MOST)
	_seq.fill(-1)
	for at in MOST:
		var ring := Sprite2D.new()
		var look := ShaderMaterial.new()
		look.shader = RING_SHADER
		look.set_shader_parameter(&"ramp_base", ramp_base)
		look.set_shader_parameter(&"ramp_light", ramp_light)
		look.set_shader_parameter(&"ring_cloud", 1.0)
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


func _on_winding(caster: int, _hand: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
	if caster == actor.id and _seen().strike_at_end(tag, true).x > 0.0:
		_watch = WATCHES


func _seen() -> SpellsView:
	return SpellsView.seen_of(actor.spells) as SpellsView


func _process(delta: float) -> void:
	if _watch <= 0.0:
		return
	_watch -= delta
	var shots: ShotView = actor.projectiles.shot_view
	for at in MOST:
		if _seq[at] < 0:
			continue
		_watch = WATCHES
		# (One that a player turned is no more its body's.)
		var lives: bool = shots.is_alive(_slot[at]) and shots.get_actor_of(_slot[at]) == actor.id and shots.get_seq_of(_slot[at]) == _seq[at]
		_left[at] -= delta
		# (One that struck somebody on its way calls none.)
		lives = lives or (_left[at] > 0.0 and _left[at] <= _after[at] + LATE)
		_rings[at].position = _rings[at].position.move_toward(_goal[at], FOLLOWS * delta)
		_show(at, move_toward(_shown[at], 1.0 if lives else 0.0, (COMES if lives else GOES) * delta))
		if not lives and _shown[at] <= 0.0:
			_seq[at] = -1
	_frame = (_frame + 1) % LOOKS_EVERY
	for slot in range(_frame, shots.slot_high(), LOOKS_EVERY):
		if shots.get_actor_of(slot) == actor.id and shots.is_alive(slot):
			_look_at(shots, slot)


## Begins a ring for the shot in `slot` if it calls a strike within `SHOWS` seconds and has none yet.
func _look_at(shots: ShotView, slot: int) -> void:
	if _seen().strike_at_end(shots.get_tag_of(slot), true).x <= 0.0:
		return
	# (On, however long it flies: its way may be slowed and end at no wall yet.)
	_watch = WATCHES
	var strike: Vector4 = strike_of(shots, _seen(), actor.projectiles.grid().view, slot)
	var row: int = _seq.find(shots.get_seq_of(slot))
	if row >= 0:
		# (Something may have bent or stopped it since.)
		if strike.z > 0.0:
			_goal[row] = Vector2(strike.x, strike.y).round()
			_left[row] = strike.w
	elif strike.z > 0.0 and strike.w <= SHOWS:
		_begin(slot, shots.get_seq_of(slot), Vector2(strike.x, strike.y), strike.z, strike.w)


## The strike the shot in `slot` will call as it ends between `walls`: x, y, how wide (0: none), and the seconds until then.
static func strike_of(shots: ShotView, seen: SpellsView, walls: RoomGridView, slot: int) -> Vector4:
	var tag: int = shots.get_tag_of(slot)
	# (Most shots call none at all.)
	if seen.strike_at_end(tag, true).x <= 0.0:
		return Vector4.ZERO
	var long: float = shots.way_left(slot)
	var from: Vector2 = shots.get_position_of(slot)
	var way: Vector2 = shots.heading_of(slot)
	var at: Vector2 = walls.clip_to_room(from, from + way * long)
	var to: float = from.distance_to(at)
	var strike: Vector2 = seen.strike_at_end(tag, to < long - 0.01)
	return Vector4(at.x, at.y, strike.x, shots.time_to(slot, to) + strike.y)


func _begin(slot: int, seq: int, at: Vector2, wide: float, left: float) -> void:
	var row: int = _seq.find(-1)
	if row < 0:
		return
	_seq[row] = seq
	_slot[row] = slot
	_left[row] = left
	_whole[row] = maxf(left, 0.01)
	_after[row] = _seen().strike_at_end(actor.projectiles.shot_view.get_tag_of(slot), true).y
	var side: float = ceilf(wide * 2.0 + 8.0)
	_goal[row] = at.round()
	_rings[row].position = _goal[row]
	_rings[row].region_rect = Rect2(0.0, 0.0, side, side)
	_looks[row].set_shader_parameter(&"ring_radius", wide)
	_looks[row].set_shader_parameter(&"ring_side", side)
	_show(row, 0.0)


func _show(row: int, share: float) -> void:
	_shown[row] = share
	_rings[row].visible = share > 0.0
	_looks[row].set_shader_parameter(&"ring_share", share)
	_looks[row].set_shader_parameter(&"telegraph_progress", clampf(1.0 - _left[row] / _whole[row], 0.0, 1.0))
