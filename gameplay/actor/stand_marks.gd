class_name StandMarks
extends Node2D
## The light on the floor where a staff its body planted stands on and casts (`AttackPlan.stays`, `Spells.stand_staff`):
## whoever walks through a pattern sees the middle it comes from, wherever the body has gone. Put under an actor, it
## finds that actor's stands by itself. A light is a spot's, not a staff's: two staffs that stand on one spot have one
## light, which stays whole while either casts. It grows as a staff is planted there and shrinks as the last is over;
## as the body dies its lights are left to go out by themselves (`Left`).
##
## Drawn only; nothing here allocates once it is set up, but as the body dies.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How quickly a light comes and goes (shares a second), and how fast it turns (radians a second).
const COMES: float = 2.6
const GOES: float = 1.8
const TURNS: float = 0.7
## Two staffs nearer each other than this stand on one spot (px).
const ONE_SPOT: float = 4.0
const BLANK: int = 2

## Its shader takes `size` (px), `shown` (0 to 1) and `turned` (radians).
@export var shader: Shader = null
@export var size: float = 72.0

var _actor: Actor = null
## (Top level: their positions are the world's.) As many as staffs can stand.
var _lights: Array[Sprite2D] = []
var _shades: Array[ShaderMaterial] = []
var _shown: PackedFloat32Array = PackedFloat32Array()
## By light: whether a staff stands at its spot now.
var _wanted: PackedByteArray = PackedByteArray()
var _turned: float = 0.0


func _ready() -> void:
	_actor = get_parent() as Actor
	# Two pixels a side, so that half of it is a whole pixel: Godot rounds a sprite's offset.
	var blank: Image = Image.create_empty(BLANK, BLANK, false, Image.FORMAT_RGBA8)
	blank.fill(Color.WHITE)
	var texture: ImageTexture = ImageTexture.create_from_image(blank)
	for at in SpellLimits.STAFFS:
		var shade := ShaderMaterial.new()
		shade.shader = shader
		shade.set_shader_parameter(&"size", Vector2.ONE * size)
		var light := Sprite2D.new()
		light.name = "Light%d" % at
		light.texture = texture
		light.centered = false
		light.offset = Vector2.ONE * -0.5 * BLANK
		light.scale = Vector2.ONE * size / BLANK
		light.material = shade
		light.top_level = true
		light.z_as_relative = false
		light.z_index = RoomBase.FLOOR_Z + 1
		light.visible = false
		add_child(light)
		_lights.append(light)
		_shades.append(shade)
		_shown.append(0.0)
		_wanted.append(0)


func _exit_tree() -> void:
	if _actor != null and _actor.seen.is_dying() and _actor.get_parent() != null:
		_leave_to(_actor.get_parent())


func _process(delta: float) -> void:
	if _actor == null or _actor.spells == null:
		return
	var seen: SpellsView = SpellsView.seen_of(_actor.spells) as SpellsView
	if seen == null:
		return
	_wanted.fill(0)
	for hand in SpellLimits.STAFFS:
		if seen.is_standing(_actor.id, hand):
			_want(seen.cast_origin_of(_actor.id, hand))
	_turned = wrapf(_turned + TURNS * delta, 0.0, TAU)
	for at in _lights.size():
		_shown[at] = move_toward(_shown[at], float(_wanted[at]), (COMES if _wanted[at] != 0 else GOES) * delta)
		_lights[at].visible = _shown[at] > 0.0
		if _lights[at].visible:
			_shades[at].set_shader_parameter(&"shown", _shown[at])
			_shades[at].set_shader_parameter(&"turned", _turned)


## A staff stands at `spot`: the light there is wanted, or one that is out is put there. (With none out, it waits for
## the next that has gone.)
func _want(spot: Vector2) -> void:
	var out: int = -1
	for at in _lights.size():
		if _shown[at] <= 0.0 and _wanted[at] == 0:
			out = at if out < 0 else out
		elif _lights[at].position.distance_to(spot) < ONE_SPOT:
			_wanted[at] = 1
			return
	if out >= 0:
		_lights[out].position = spot
		_wanted[out] = 1


## Its body is dead: the lights still there go out under `parent`, as they do when their staffs are lifted.
func _leave_to(parent: Node) -> void:
	var left := Left.new()
	for at in _lights.size():
		if _shown[at] > 0.0:
			left.take(_lights[at], _shades[at], _shown[at], _turned)
	if left.get_child_count() == 0:
		left.free()
		return
	# (Not now: this leaves the tree in the middle of the parent's own change.)
	parent.add_child.call_deferred(left)


## The lights of a body that is gone, going out.
class Left:
	extends Node2D
	const VIEW_ONLY: bool = true

	var _shades: Array[ShaderMaterial] = []
	var _shown: PackedFloat32Array = PackedFloat32Array()
	var _turned: float = 0.0

	## A copy of `light` as it is drawn now, `shown` and `turned` so far.
	func take(light: Sprite2D, shade: ShaderMaterial, shown: float, turned: float) -> void:
		add_child(light.duplicate())
		_shades.append(shade)
		_shown.append(shown)
		_turned = turned

	func _process(delta: float) -> void:
		_turned = wrapf(_turned + TURNS * delta, 0.0, TAU)
		var most: float = 0.0
		for at in _shades.size():
			_shown[at] = maxf(_shown[at] - GOES * delta, 0.0)
			most = maxf(most, _shown[at])
			_shades[at].set_shader_parameter(&"shown", _shown[at])
			_shades[at].set_shader_parameter(&"turned", _turned)
		if most <= 0.0:
			queue_free()
