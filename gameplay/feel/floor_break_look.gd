class_name FloorBreakLook
extends Node2D
## The floors of a fight giving way as drawn (`FloorBreak`; `floor_breaks_shown`): a quad a room over its floor and under
## everything that lies or stands on it (`floor_break.gdshader`), which runs by the seconds since it began. Each piece plays
## its moments as it begins to crack and as it falls (`play_cue`); one that did so before it was told is only drawn.
##
## View only. Its clock is the frame's, but never past the next moment of the game's (a piece that cracks or falls) before
## it is told that (the game holds still for a blow now and then, a frame does not).

const VIEW_ONLY: bool = true
const SHADER: Shader = preload("res://gameplay/feel/floor_break.gdshader")
const WarmupScript := preload("res://core/projectiles/shader_warmup.gd")
## The most pieces the shader takes.
const MOST: int = 24
## How much brighter it is in a boss's whole night (`boss_night.gd`): where the floor ends has to be seen.
const NIGHT_LIFT: float = 2.6
## How big its moments are played.
const CUE_SIZE: float = 1.0
## Its floor is the room's, over that and under the marks that come after it in the tree.
const Z: int = RoomBase.FLOOR_Z + 1


## A room's floor as drawn.
class Shown:
	extends RefCounted
	var how: FloorBreak = null
	var room: int = -1
	var clock: float = 0.0
	## The last the game told of it (s).
	var told: float = 0.0
	var night: float = 0.0
	var sprite: Sprite2D = null
	var shade: ShaderMaterial = null


## Plays a cue: (cue, actor, at, way, size).
var play_cue: Callable = Callable()
var _shown: Array[Shown] = []


func _init() -> void:
	name = "FloorBreakLook"
	top_level = true
	WarmupScript.want(SHADER, WarmupScript.RECT)


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.floor_breaks_shown, _on_shown)


## `delta` seconds of the game's on, with a boss's night `night` (0 to 1).
func step(delta: float, night: float) -> void:
	for one: Shown in _shown:
		if one.night != night:
			one.night = night
			one.shade.set_shader_parameter(&"lift", lerpf(1.0, NIGHT_LIFT, night))
		var was: float = one.clock
		if was > one.how.ends_at() + 2.0:
			continue
		one.clock = minf(was + delta, one.how.next_moment(one.told) - 0.001)
		one.clock = maxf(one.clock, one.told)
		one.shade.set_shader_parameter(&"clock", one.clock)
		for piece in one.how.count():
			var falls: float = one.how.falls_at[piece]
			_play_at(one, piece, falls - one.how.cracks, was, one.how.cracks_cue)
			_play_at(one, piece, falls, was, one.how.falls_cue)


## How many floors it draws, and how far one is (tests).
func count() -> int:
	return _shown.size()


func clock_of(row: int) -> float:
	return _shown[row].clock


func _play_at(one: Shown, piece: int, at: float, was: float, cue: StringName) -> void:
	if at > was and at <= one.clock and cue != &"" and play_cue.is_valid():
		play_cue.call(cue, -1, one.sprite.position + one.how.middle_of(piece), Vector2.DOWN, CUE_SIZE)


func _on_shown(room: int, how: FloorBreak, at: Vector2, seconds: float) -> void:
	if room < 0:
		for one: Shown in _shown:
			one.sprite.queue_free()
		_shown.clear()
		return
	for shown: Shown in _shown:
		if shown.room == room:
			shown.told = seconds
			return
	var one := Shown.new()
	one.room = room
	one.told = seconds
	one.how = how
	one.clock = seconds
	one.shade = ShaderMaterial.new()
	one.shade.shader = SHADER
	one.shade.set_shader_parameter(&"floor_art", how.floor)
	one.shade.set_shader_parameter(&"fallen", how.fallen)
	one.shade.set_shader_parameter(&"map", how.map)
	one.shade.set_shader_parameter(&"size", how.size)
	one.shade.set_shader_parameter(&"cracks", how.cracks)
	one.shade.set_shader_parameter(&"clock", seconds)
	var pieces := PackedVector3Array()
	pieces.resize(MOST)
	for piece in mini(how.count(), MOST):
		var middle: Vector2 = how.middle_of(piece)
		pieces[piece] = Vector3(middle.x, middle.y, how.falls_at[piece])
	one.shade.set_shader_parameter(&"pieces", pieces)
	one.sprite = Sprite2D.new()
	one.sprite.texture = how.fallen
	one.sprite.scale = Vector2.ONE * how.size.x / float(how.fallen.get_width())
	one.sprite.centered = false
	one.sprite.position = at
	one.sprite.z_index = Z
	one.sprite.material = one.shade
	add_child(one.sprite)
	_shown.append(one)
