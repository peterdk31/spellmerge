class_name BigShotEnds
extends RefCounted
## The players' big shots (`shot_big.gdshaderinc`) that ended since Feel last read them (`big_shot_bursts.gd`), a row each,
## for the drawing alone: the drawing takes them from the log of what the steps told (`ProjectileDraw.take_log`).

const VIEW_ONLY: bool = true
## From this hit radius on a shot is a big one (the shader's BIG_FROM).
const FROM: float = 14.0
## The most rows that wait for a reader: past them the new ones are left out.
const MOST: int = 64

var rows: int = 0
var at: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var ramp: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var look: PackedInt32Array = PackedInt32Array()
var body: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	at.resize(MOST)
	radius.resize(MOST)
	ramp.resize(MOST)
	core.resize(MOST)
	look.resize(MOST)
	body.resize(MOST)


## The ENDED row `row` of `log`.
func take(log: ShotDrawLog, row: int) -> void:
	if rows >= MOST:
		return
	at[rows] = log.at[row]
	radius[rows] = log.radius[row]
	ramp[rows] = log.ramp[row]
	core[rows] = log.core[row]
	look[rows] = log.look[row]
	body[rows] = log.body[row]
	rows += 1


func clear() -> void:
	rows = 0
