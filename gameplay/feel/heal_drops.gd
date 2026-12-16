extends Node2D
## The foes' healing drops on the floor (meta progression MP6, the Runekeeper's Mending Drops): each one
## the Rewards area says lies somewhere (`heal_drop_changed`) is drawn there, under the bodies, a small
## red flask with a cork, a glint and a shadow, bobbing a pixel. It comes in by stages (`STAGES`: a
## speck, the flask's lower half, the whole flask, each held `STAGE_FRAMES` frames) and goes the same
## way back while it lifts a pixel a stage, so a drop never pops in or out (docs/STYLE.md, "Smooth");
## whole pixels, as the coins (`coins.gd`).
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as drops come and go.

const EventsScript := preload("res://core/events/events.gd")

## Under the bodies, as the coins.
const Z: int = 0
## How many rows of the flask show by stage, coming in (the last its whole look); going, the other way.
const STAGES: PackedInt32Array = [1, 4, 7]
## Frames each stage is held (at 60 frames a second).
const STAGE_FRAMES: float = 3.0
## How high it floats over its shadow, how far it bobs and how fast.
const LIFT: float = 3.0
const BOB: float = 1.0
const BOB_RATE: float = 0.9
const RED: Color = Color(0.86, 0.2, 0.24)
const RED_DARK: Color = Color(0.5, 0.09, 0.17)
const GLASS: Color = Color(0.93, 0.86, 0.9)
const CORK: Color = Color(0.66, 0.44, 0.27)
const GLINT: Color = Color(1.0, 0.92, 0.92)
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.35)
## The flask by rows from its bottom: [left, width, colour] each, x from its middle.
const ROWS: Array = [
	[-2, 5, RED_DARK],
	[-3, 7, RED],
	[-3, 7, RED],
	[-2, 5, RED],
	[-1, 3, GLASS],
	[-1, 3, GLASS],
	[-1, 3, CORK],
]

## By drop number: [where, how far it has come in (0 to `_whole_frames`, in frames), whether it goes].
var _drops: Dictionary = {}
var _clock: float = 0.0
## The drops gone this frame (reused: no allocation a frame).
var _gone: Array[int] = []


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.heal_drop_changed, _on_heal_drop_changed)


## How many drops it draws that still lie there (for tests).
func lying() -> int:
	var found: int = 0
	for drop: int in _drops:
		if not bool((_drops[drop] as Array)[2]):
			found += 1
	return found


func _on_heal_drop_changed(drop: int, at: Vector2, there: bool) -> void:
	if there:
		if _drops.has(drop) and not bool((_drops[drop] as Array)[2]):
			# Said again (a restore): it keeps how far it has come in.
			(_drops[drop] as Array)[0] = at
		else:
			_drops[drop] = [at, 0.0, false]
	elif _drops.has(drop):
		(_drops[drop] as Array)[2] = true
	queue_redraw()


func _whole_frames() -> float:
	return STAGE_FRAMES * float(STAGES.size())


func _process(delta: float) -> void:
	if _drops.is_empty():
		return
	_clock += delta
	var frames: float = delta * 60.0
	_gone.clear()
	for drop: int in _drops:
		var row: Array = _drops[drop]
		if bool(row[2]):
			row[1] = float(row[1]) - frames
			if float(row[1]) < 0.0:
				_gone.append(drop)
		else:
			row[1] = minf(float(row[1]) + frames, _whole_frames())
	for drop: int in _gone:
		_drops.erase(drop)
	queue_redraw()


func _draw() -> void:
	for drop: int in _drops:
		var row: Array = _drops[drop]
		var at: Vector2 = (row[0] as Vector2).round()
		var stage: int = clampi(floori(float(row[1]) / STAGE_FRAMES), 0, STAGES.size() - 1)
		var shown: int = STAGES[stage]
		var rise: float = float(STAGES.size() - 1 - stage) if bool(row[2]) else 0.0
		var lift: float = LIFT + rise + roundf(sin((_clock * BOB_RATE + float(drop) * 0.37) * PI) * BOB)
		draw_rect(Rect2(at + Vector2(-3.0, 0.0), Vector2(7.0, 1.0)), SHADOW)
		var bottom: Vector2 = at + Vector2(0.0, -lift)
		for y in shown:
			var line: Array = ROWS[y]
			draw_rect(Rect2(bottom + Vector2(float(line[0]), -float(y)), Vector2(float(line[1]), 1.0)), line[2] as Color)
		if shown >= 3:
			draw_rect(Rect2(bottom + Vector2(-2.0, -2.0), Vector2(1.0, 1.0)), GLINT)
