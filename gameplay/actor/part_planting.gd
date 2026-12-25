class_name PartPlanting
extends PartLeaving
## How a blade goes when its body dies (`BodyPart.plants`): it is flung up, turns over as it goes, comes down on its
## point, stays stuck in the ground, quivers, and fades. The parts hung from it that say so (`BodyPart.goes_along`) go
## with it, in one piece.

## Seconds in the air, how high it is flung (px), how far to its side for each unit of `fling`, whole turns on the way
## besides the half that puts its point down, and how crooked it lands (degrees).
const FLIES: float = 0.85
const HIGH: float = 74.0
const ASIDE: float = 26.0
const TURNS: float = 1.0
const CROOKED: float = 13.0
## How deep it goes in (px), and how it quivers there: degrees, a second, and how fast it dies away.
const DEEP: float = 12.0
const QUIVER: Vector3 = Vector3(7.0, 62.0, 5.5)
## Seconds it stands there, then fades.
const STAYS: float = 2.6
const FADES: float = 0.7
const GROUND_CUT: Shader = preload("res://gameplay/actor/ground_cut.gdshader")
const FLOOR_UNDER: float = 2.0

var _age: float = 0.0
var _point: float = 0.0
var _aside: float = 0.0
var _from := Vector2(INF, INF)
var _turned: float = 0.0


## The leaving of `part`, whose point is `point` px over its pivot; it goes to the side its art lies on.
static func of(part: BodyPart, point: float) -> PartPlanting:
	var going := PartPlanting.new()
	PartToppling.copy_onto(going, part)
	going._point = point
	going._aside = (signf(part.offset.x) if part.offset.x != 0.0 else 1.0) * part.fling * ASIDE
	return going


func step(delta: float) -> bool:
	if not _from.is_finite():
		_from = global_position
		_turned = rotation
	_age += delta
	var side: float = signf(_aside)
	var ends: float = side * (PI * (1.0 + 2.0 * TURNS) - deg_to_rad(CROOKED))
	var stuck: float = _age - FLIES
	var way: float = minf(_age / FLIES, 1.0)
	var floor_line: float = feet if is_finite(feet) else _from.y
	var lands := Vector2(_from.x + _aside, floor_line + DEEP - _point * cos(deg_to_rad(CROOKED)))
	global_position = _from.lerp(lands, way) + Vector2.UP * HIGH * 4.0 * way * (1.0 - way)
	rotation = lerpf(_turned, ends, way)
	if stuck < 0.0:
		return true
	if material == null:
		var cut := ShaderMaterial.new()
		cut.shader = GROUND_CUT
		cut.set_shader_parameter(&"floor_y", floor_line + FLOOR_UNDER)
		material = cut
		for child: Node in find_children("*", "Sprite2D", true, false):
			(child as Sprite2D).use_parent_material = true
		z_index = PartToppling.LIES_Z
	# It quivers round its point, which stays where it went in.
	var swing: float = deg_to_rad(QUIVER.x) * exp(-stuck * QUIVER.z) * sin(stuck * QUIVER.y)
	rotation = ends + swing
	var tip: Vector2 = lands + Vector2(0.0, -_point).rotated(ends)
	global_position = tip - Vector2(0.0, -_point).rotated(rotation)
	modulate.a = 1.0 - smoothstep(STAYS, STAYS + FADES, stuck)
	return stuck < STAYS + FADES
