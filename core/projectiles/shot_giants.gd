class_name ShotGiants
extends RefCounted
## The players' giants, for the drawing alone: the shots of a player from GIANT_FROM of hit radius on (the suns of
## `shot_big.gdshaderinc` among them).
## - Those that ended since Feel last read them (`big_shot_bursts.gd`), a row each, from the log of what the steps told
##   (`ProjectileDraw.take_log`).
## - Those an enemy's shot may be drawn over this frame, flying or bursting: told to the enemy shots' shaders
##   (`shot_giants.gdshaderinc`), which then draw a shot there with a dark rim.

const VIEW_ONLY: bool = true
const Manager := preload("res://core/projectiles/projectile_manager.gd")
## The most rows that wait for a reader: past them the new ones are left out.
const MOST: int = 64
## The seconds a giant's burst takes, in which it still shines on what is over it.
const BURST: float = 0.55
const GIANTS: StringName = &"giants"
const GIANTS_ON: StringName = &"giants_on"

## The ended ones' rows.
var rows: int = 0
var at: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var ramp: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var look: PackedInt32Array = PackedInt32Array()
var body: PackedInt32Array = PackedInt32Array()
## This frame's, `seen` of them: middle, hit radius and how bright.
var seen: int = 0
var shown: PackedVector4Array = PackedVector4Array()
## The last ones to burst: place, hit radius and the simulation's second it did, in a ring.
var _bursts: PackedVector4Array = PackedVector4Array()
var _next: int = 0
var _told: int = 0


func _init() -> void:
	at.resize(MOST)
	radius.resize(MOST)
	ramp.resize(MOST)
	core.resize(MOST)
	look.resize(MOST)
	body.resize(MOST)
	shown.resize(Manager.GIANTS_MOST)
	_bursts.resize(Manager.GIANTS_MOST)
	_bursts.fill(Vector4(0.0, 0.0, 0.0, -INF))


## The ENDED row `row` of `log`, at the simulation's second `now`.
func take(log: ShotDrawLog, row: int, now: float) -> void:
	var place: Vector2 = log.at[row]
	_bursts[_next] = Vector4(place.x, place.y, log.radius[row], now)
	_next = (_next + 1) % _bursts.size()
	if rows >= MOST:
		return
	at[rows] = place
	radius[rows] = log.radius[row]
	ramp[rows] = log.ramp[row]
	core[rows] = log.core[row]
	look[rows] = log.look[row]
	body[rows] = log.body[row]
	rows += 1


## The reader has read the ended ones.
func clear() -> void:
	rows = 0


## A frame's giants, told in turn: `open`, `see` for each that flies, `close`.
func open() -> void:
	seen = 0


func see(place: Vector2, hits: float) -> void:
	if seen < shown.size():
		shown[seen] = Vector4(place.x, place.y, hits, 1.0)
		seen += 1


## The bursting ones after them, fading, at the simulation's second `now`; then true when the shaders must be told
## (`tell`): while there are any, and once when there are none any more.
func close(now: float) -> bool:
	for burst: Vector4 in _bursts:
		var left: float = 1.0 - (now - burst.w) / BURST
		if left > 0.0 and left <= 1.0 and seen < shown.size():
			shown[seen] = Vector4(burst.x, burst.y, burst.z, left)
			seen += 1
	var due: bool = seen > 0 or _told > 0
	_told = seen
	return due


func tell(material: ShaderMaterial) -> void:
	material.set_shader_parameter(GIANTS, shown)
	material.set_shader_parameter(GIANTS_ON, seen)
