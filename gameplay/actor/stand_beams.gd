class_name StandBeams
extends Node2D
## Where the beams of a staff its body planted (`AttackPlan.plants`, `Spells.stand_staff`) are going to stand: a thin line on the
## floor along each, from the moment its cast winds up, brighter until it is there. A beam strikes its whole length at once,
## so whoever stands in one must see it before (gameplay/actor/README.md). Put under an actor.
##
## Drawn only; nothing here allocates while nothing winds up.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true
## How soon a line is there, and how soon it goes once its beam has come (shares a second).
const COMES: float = 5.0
const GOES: float = 7.0
## How wide a line and the light round it are (px), at first and as the beam comes.
const WIDE := Vector2(1.5, 3.0)
const GLOWS := Vector2(5.0, 11.0)

@export var color: Color = Color(1.0, 0.84, 0.42)

var _actor: Actor = null
## By hand: how many beams (0: none), how long (px), the seconds of the wind-up and how many are gone, and how clear its lines are (0 to 1).
var _ways: PackedInt32Array = PackedInt32Array()
var _long: PackedFloat32Array = PackedFloat32Array()
var _seconds: PackedFloat32Array = PackedFloat32Array()
var _gone: PackedFloat32Array = PackedFloat32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector2Array = PackedVector2Array()
var _way: PackedVector2Array = PackedVector2Array()
## The room it stands in: no line goes on through its walls.
var _room: Rect2 = Rect2()


func _ready() -> void:
	_actor = get_parent() as Actor
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = plain
	for column: Variant in [_ways, _long, _seconds, _gone, _shown, _from, _way]:
		column.resize(SpellLimits.STAFFS)
	if _actor != null and _actor.events != null:
		ViewLater.hear_at(_actor.events.cast_winding, _on_winding, _winding_moment)


func _exit_tree() -> void:
	if _actor != null and _actor.events != null and ViewLater.hears(_actor.events.cast_winding, _on_winding):
		ViewLater.unhear(_actor.events.cast_winding, _on_winding)


## The beams of a cast that winds up on a staff that stands, and its room; null leaves the event.
func _winding_moment(sent: Array) -> Variant:
	if sent[0] != _actor.id or _actor.spells == null or not _actor.spells.is_standing(_actor.id, sent[1]):
		return null
	var spell: CompiledSpell = _actor.spells.profile(sent[8])
	if spell == null or not spell.has_trait(CarrierTraits.RAY):
		return null
	var grid: RoomGrid = _actor.projectiles.grid()
	var place: int = grid.place_at(sent[3])
	# (What a mirror casts back lies on an even nova's own ways.)
	var ways: int = spell.nova_ways()
	return [ways * 2 if spell.mirrors() and ways % 2 == 1 else ways, spell.ray_length, grid.place_rect(place) if place != RoomGrid.NO_PLACE else grid.bounds()]


func _on_winding(_caster: int, hand: int, _card: StringName, _origin: Vector2, _direction: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array, ways: int, long: float, room: Rect2) -> void:
	_ways[hand] = ways
	_long[hand] = long
	_seconds[hand] = maxf(seconds, 0.01)
	_gone[hand] = 0.0
	_room = room


func _process(delta: float) -> void:
	var any: bool = false
	var seen: SpellsView = SpellsView.seen_of(_actor.spells) as SpellsView if _actor != null and _actor.spells != null else null
	for hand in _ways.size():
		if _ways[hand] == 0:
			continue
		any = true
		_gone[hand] += delta
		# (By the cast itself: one that is held, or broken off, keeps its line or loses it.)
		var winds: bool = seen != null and seen.is_winding(_actor.id, hand) and seen.is_standing(_actor.id, hand)
		if winds:
			# They turn with it.
			_from[hand] = seen.cast_origin_of(_actor.id, hand)
			_way[hand] = seen.cast_way_of(_actor.id, hand)
		_shown[hand] = move_toward(_shown[hand], 1.0 if winds else 0.0, (COMES if winds else GOES) * delta)
		if not winds and _shown[hand] <= 0.0:
			_ways[hand] = 0
	if any:
		queue_redraw()


func _draw() -> void:
	for hand in _ways.size():
		if _shown[hand] <= 0.0:
			continue
		var full: float = clampf(_gone[hand] / _seconds[hand], 0.0, 1.0)
		for at in _ways[hand]:
			var way: Vector2 = _way[hand].rotated(TAU * at / _ways[hand])
			var to: Vector2 = _from[hand] + way * _within(_from[hand], way, _long[hand])
			draw_line(_from[hand], to, Color(color, 0.22 * _shown[hand] * (0.5 + full)), lerpf(GLOWS.x, GLOWS.y, full))
			draw_line(_from[hand], to, Color(color.lightened(0.5 * full), _shown[hand] * lerpf(0.45, 0.95, full)), lerpf(WIDE.x, WIDE.y, full))


## How far a line of `long` px goes from `from` along `way` before it leaves the room.
func _within(from: Vector2, way: Vector2, long: float) -> float:
	if not _room.has_point(from):
		return long
	var least: float = long
	if absf(way.x) > 0.0001:
		least = minf(least, ((_room.end.x if way.x > 0.0 else _room.position.x) - from.x) / way.x)
	if absf(way.y) > 0.0001:
		least = minf(least, ((_room.end.y if way.y > 0.0 else _room.position.y) - from.y) / way.y)
	return least
