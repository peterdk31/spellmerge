extends Node2D
## The Singing Glass as it is used (content/relics/singing_glass; the owner, 2026-12-28: "1, Singing Glass"): a
## crystal goblet comes up over its user's head, a drink in the user's own colour in it, trembles harder as its note
## swells, cracks and breaks as the shots of the room burst (`BreakShotsUse.CUE`, `cue_shown`; the seconds are its
## use's own shatter's). It goes with its user. Nothing is drawn, and no frame stepped, while no glass is up. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const WHOLE: Texture2D = preload("res://art/vfx/singing_glass_whole@2x.svg")
const CRACKED: Texture2D = preload("res://art/vfx/singing_glass_cracked@2x.svg")

const VIEW_ONLY: bool = true

const BREAKS_CUE: StringName = &"glass_breaks"
## Its size in the world, and how high its middle stands over its user's.
const SIZE: float = 24.0
const UP: float = 34.0
## How far it rises as it comes, and the share of its time that takes; from which share on it is cracked.
const RISES: float = 8.0
const COMES: float = 0.22
const CRACKS_AT: float = 0.6
const CRACKS_BY: float = 0.75
## How far it trembles at the end (pixels), and how fast (turns a second).
const TREMBLES: float = 0.9
const TREMBLE_RATE: float = 34.0
## The drink, from the goblet's corner: a row each, wider to the top.
const DRINK: Array[Rect2] = [Rect2(5.5, 6.5, 12.0, 1.5), Rect2(6.0, 8.0, 11.0, 1.5), Rect2(7.0, 9.5, 9.0, 1.5), Rect2(8.0, 11.0, 7.0, 1.0), Rect2(9.0, 12.0, 5.0, 1.0)]
## How strongly it is seen, and once the glass is cracked.
const DRINK_SHOWS: float = 0.8
const DRINK_LEFT: float = 0.4

## Plays a cue (Feel's): (cue, actor, at, way, size).
var play_cue: Callable = Callable()

## The users whose glass is up: who, which body, how long it has stood and how long it stands, and where it was last.
var _who: PackedInt32Array = PackedInt32Array()
var _body: PackedInt64Array = PackedInt64Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _stands: PackedFloat32Array = PackedFloat32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _tint: PackedColorArray = PackedColorArray()


func bind(events: EventBus) -> void:
	ViewLater.hear(events.cue_shown, _on_cue_shown)


func _on_cue_shown(caster: int, cue: StringName, at: Vector2, _direction: Vector2, size: float, _color: Color, _look: int) -> void:
	if cue == BreakShotsUse.CUE:
		show_glass(caster, at, size)


## A glass over `user`, who stands at `at`, that breaks after `seconds`.
func show_glass(user: int, at: Vector2, seconds: float) -> void:
	_who.append(user)
	_body.append(0)
	_age.append(0.0)
	_stands.append(maxf(seconds, 0.01))
	_at.append(at)
	_tint.append(Color.WHITE)


## How many are up (tests).
func count() -> int:
	return _who.size()


## Where the glass `n` is drawn, its middle (tests).
func place_of(n: int) -> Vector2:
	return _at[n] + Vector2(0.0, -UP + RISES * (1.0 - _come(_age[n] / _stands[n])))


static func _come(share: float) -> float:
	return smoothstep(0.0, COMES, share)


## A frame of `delta` seconds.
func step(actor_table: ActorsScript, delta: float) -> void:
	if _who.is_empty():
		return
	var table: ActorsView = actor_table.view if actor_table != null else null
	for n in range(_who.size() - 1, -1, -1):
		_follow(table, n)
		_age[n] += delta
		if _age[n] < _stands[n]:
			continue
		if play_cue.is_valid():
			play_cue.call(BREAKS_CUE, _who[n], place_of(n), Vector2.UP, 0.0)
		_who.remove_at(n)
		_body.remove_at(n)
		_age.remove_at(n)
		_stands.remove_at(n)
		_at.remove_at(n)
		_tint.remove_at(n)
	queue_redraw()


## Its user's place and colour now, while that is still the same body: an id is taken again once its body is gone.
func _follow(table: ActorsView, n: int) -> void:
	var body := table.node_of(_who[n]) as Actor if table != null else null
	if body == null or not body.is_inside_tree():
		return
	if _body[n] == 0:
		_body[n] = body.get_instance_id()
		_tint[n] = ProjectileManagerScript.ramp_light(table.ramp_of(_who[n]))
	if _body[n] == body.get_instance_id():
		_at[n] = body.seen.place_seen()


func _draw() -> void:
	for n in _who.size():
		var share: float = clampf(_age[n] / _stands[n], 0.0, 1.0)
		var shown: float = _come(share)
		var cracked: float = smoothstep(CRACKS_AT, CRACKS_BY, share)
		var shake: float = sin(_age[n] * TREMBLE_RATE * TAU) * TREMBLES * share * share
		var corner: Vector2 = place_of(n) + Vector2(shake - SIZE * 0.5, -SIZE * 0.5)
		var box := Rect2(corner, Vector2(SIZE, SIZE))
		draw_texture_rect(WHOLE, box, false, Color(1.0, 1.0, 1.0, shown))
		if cracked > 0.0:
			draw_texture_rect(CRACKED, box, false, Color(1.0, 1.0, 1.0, shown * cracked))
		# The drink runs out through the crack.
		var drink := Color(_tint[n], shown * lerpf(DRINK_SHOWS, DRINK_LEFT, cracked))
		for row: Rect2 in DRINK:
			draw_rect(Rect2(corner + row.position, row.size), drink)
