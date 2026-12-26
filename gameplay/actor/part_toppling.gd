class_name PartToppling
extends PartLeaving
## How a tall part goes when its body dies (`BodyPart.topples`: a broom's handle, a post): nothing holds it
## any more, so it stands a moment, tips, falls over its foot to the side it leaned to, bounces, lies there
## and fades. The parts hung from it that say so (`BodyPart.goes_along`) go down with it, in one piece.

## Seconds it still stands, how hard it falls (radians a second², at level), what a bounce keeps, and when it
## is still.
const STANDS: float = 0.35
const FALLS: float = 15.0
const KEEPS: float = 0.3
const STILL: float = 0.35
## Seconds it fades, once it has lain there (`BodyPart.lies_for`).
const FADES: float = 0.7
## It tips from at least this far off upright (radians).
const TIPPED: float = 0.05
## Lying it is on the floor, under the bodies (gameplay/feel/remnants.gd, LIE_Z).
const LIES_Z: int = RoomBase.FLOOR_Z + 2

var _age: float = 0.0
var _side: float = 1.0
var _turn: float = 0.0
var _speed: float = 0.0
var _lies: float = -1.0
var _lies_for: float = 0.0
## How far its foot drops to the floor (px, in the world), and how far it has.
var _drop: float = 0.0
var _dropped: float = 0.0
var _placed: bool = false
## The cue as it first hits the floor (`BodyPart.topples_cue`).
var _lands_cue: StringName = &""


## The leaving of `part`, whose foot is `over_floor` px over the floor's line, to lie there its `lies_for` seconds.
static func of(part: BodyPart, over_floor: float) -> PartToppling:
	var going := PartToppling.new()
	going._leave(part, over_floor)
	return going


## Give `going` the picture of `part` as it goes, with the parts hung from it that go along.
static func copy_onto(going: PartLeaving, part: BodyPart) -> void:
	going.texture = part.last_texture if part.last_texture != null else part.texture
	going.region_enabled = part.region_enabled
	going.region_rect = part.region_rect
	going.offset = part.offset
	going.centered = part.centered
	going.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_take_along(part, going)


func _leave(part: BodyPart, over_floor: float) -> void:
	copy_onto(self, part)
	_drop = maxf(over_floor, 0.0)
	_lies_for = part.lies_for
	_lands_cue = part.topples_cue


## Copies of the parts hung from `from` that go along, hung from `onto` as they hang now, each by its name.
static func _take_along(from: BodyPart, onto: Sprite2D) -> void:
	for child: Node in from.get_children():
		var part := child as BodyPart
		# One made without art may still hold others that have some.
		if part == null or not part.goes_along or not part.visible or not (part.has_picture() or part.made_bare):
			continue
		var copy: Sprite2D = part.last_picture()
		copy.name = part.name
		copy.transform = part.transform
		copy.show_behind_parent = part.show_behind_parent
		onto.add_child(copy)
		_take_along(part, copy)


## It has come to rest on the floor.
func lies() -> bool:
	return _lies >= 0.0


func step(delta: float) -> bool:
	_age += delta
	if not _placed:
		_placed = true
		_turn = rotation
		_side = -1.0 if _turn < 0.0 else 1.0
	if _lies >= 0.0:
		_lies += delta
		modulate.a = 1.0 - smoothstep(_lies_for, _lies_for + FADES, _lies)
		return _lies < _lies_for + FADES
	if _age < STANDS:
		# A creak: it leans a little farther.
		rotation = _turn + _side * TIPPED * smoothstep(0.0, STANDS, _age)
		return true
	if _speed == 0.0:
		_turn = rotation
	_speed += FALLS * maxf(absf(sin(_turn)), sin(TIPPED)) * delta
	_turn += _side * _speed * delta
	var down: float = _drop * clampf(absf(_turn) / (PI * 0.5), 0.0, 1.0)
	global_position.y += down - _dropped
	_dropped = down
	if absf(_turn) >= PI * 0.5:
		_turn = _side * PI * 0.5
		_speed = -_speed * KEEPS
		LookCues.ask(_lands_cue, -1, global_position, Vector2.RIGHT * _side)
		_lands_cue = &""
		if absf(_speed) < STILL:
			_lies = 0.0
			z_index = LIES_Z
	rotation = _turn
	return true
