class_name StandMarks
extends Node2D
## The light on the floor where a staff its body planted stands on and casts (`AttackPlan.stays`, `Spells.stand_staff`):
## whoever walks through a pattern sees the middle it comes from, wherever the body has gone. Put under an actor, it
## finds that actor's stands by itself; two staffs that stand on one spot have one light. A light grows as its staff is
## planted and shrinks as it is over.
##
## Drawn only; nothing here allocates once it is set up.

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
## (Top level: their positions are the world's.)
var _lights: Array[Sprite2D] = []
var _shades: Array[ShaderMaterial] = []
var _shown: PackedFloat32Array = PackedFloat32Array()
var _turned: float = 0.0


func _ready() -> void:
	_actor = get_parent() as Actor
	# Two pixels a side, so that half of it is a whole pixel: Godot rounds a sprite's offset.
	var blank: Image = Image.create_empty(BLANK, BLANK, false, Image.FORMAT_RGBA8)
	blank.fill(Color.WHITE)
	var texture: ImageTexture = ImageTexture.create_from_image(blank)
	for hand in SpellLimits.STAFFS:
		var shade := ShaderMaterial.new()
		shade.shader = shader
		shade.set_shader_parameter(&"size", Vector2.ONE * size)
		var light := Sprite2D.new()
		light.name = "Light%d" % hand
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


func _process(delta: float) -> void:
	if _actor == null or _actor.spells == null:
		return
	var seen: SpellsView = SpellsView.seen_of(_actor.spells) as SpellsView
	if seen == null:
		return
	_turned = wrapf(_turned + TURNS * delta, 0.0, TAU)
	for hand in _lights.size():
		var stands: bool = seen.is_standing(_actor.id, hand)
		var light: Sprite2D = _lights[hand]
		if stands:
			var at: Vector2 = seen.cast_origin_of(_actor.id, hand)
			if _shown[hand] <= 0.0 or at.distance_to(light.position) < ONE_SPOT:
				light.position = at
			else:
				# It stood elsewhere: that light goes first.
				stands = false
			stands = stands and not _is_lit_before(hand, at)
		_shown[hand] = move_toward(_shown[hand], 1.0 if stands else 0.0, (COMES if stands else GOES) * delta)
		light.visible = _shown[hand] > 0.0
		if light.visible:
			_shades[hand].set_shader_parameter(&"shown", _shown[hand])
			_shades[hand].set_shader_parameter(&"turned", _turned)


## Whether a hand before `hand` has its light at `at`.
func _is_lit_before(hand: int, at: Vector2) -> bool:
	for other in hand:
		if _shown[other] > 0.0 and _lights[other].position.distance_to(at) < ONE_SPOT:
			return true
	return false
