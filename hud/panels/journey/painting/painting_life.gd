extends Node2D
## The small things that live in the painting, in two layers. BEHIND the road: what is always falling down the shaft, the
## bridge over it, the wizard's shadow in his window, the pennants on his towers, gulls over the sea. BEFORE it all: the
## leaves the wind carries off the graveyard's hill, and a moth round the gardens' lamp. Everything is worked out from the
## picture's clock, so nothing is kept.

const PaintingScript := preload("res://hud/panels/journey/painting/painting_style.gd")

enum Layer { BEHIND, BEFORE }

const GRAVEYARD: int = 2
const SHORE: int = 3
const GARDENS: int = 4
const BRIDGE_AT: Vector2 = Vector2(600.0, 466.0)
const SHAFT_X: float = 600.0
const SHAFT_TOP: float = 262.0
const SHAFT_FOOT: float = 640.0
const FALL_TIME: float = 5.2
const FALLING: int = 3
const KINDS: int = 4
const WINDOW: Vector2 = Vector2(600.0, 143.0)
const WINDOW_WIDE: float = 10.0
## He walks past his window this often, and takes this long over it (seconds).
const PACE_EVERY: float = 7.0
const PACE_TIME: float = 2.4
const FLAGS: Array[Vector2] = [Vector2(748.0, 62.0), Vector2(500.0, 100.0)]
const GULLS: Array[Vector2] = [Vector2(1186.0, 332.0), Vector2(1216.0, 348.0), Vector2(1160.0, 352.0)]
const LEAVES: int = 7
const LAMP: Vector2 = Vector2(1096.0, 366.0)

var layer: Layer = Layer.BEHIND
var sheet: Texture2D = null

var _view: JourneyView = null
var _flags: Array[Rect2] = []
var _gulls: Array[Rect2] = []
var _lost: Array[Rect2] = []


func _ready() -> void:
	for frame in 4:
		_flags.append(PaintingScript.part(StringName("flag_%d" % frame)))
	for frame in 3:
		_gulls.append(PaintingScript.part(StringName("gull_%d" % frame)))
	for kind in KINDS:
		_lost.append(PaintingScript.part(StringName("lost_%d" % kind)))


func show_view(view: JourneyView) -> void:
	_view = view
	queue_redraw()


func _draw() -> void:
	if _view == null:
		return
	if layer == Layer.BEHIND:
		_draw_falling()
		_draw_wizard()
		_draw_flags()
		_draw_gulls()
		var bridge: Rect2 = PaintingScript.part(&"bridge")
		_put(bridge, BRIDGE_AT + Vector2(-bridge.size.x * 0.5, 9.0 + 6.0 - 34.0).round())
		return
	_draw_leaves()
	_draw_moth()


func _put(from: Rect2, corner: Vector2, colour: Color = Color.WHITE) -> void:
	draw_texture_rect_region(sheet, Rect2(corner.round(), from.size), from, colour)


## Slippers, hats, books: turning over slowly on their way down, a little faster the farther they are.
func _draw_falling() -> void:
	for index in FALLING:
		var gone: float = _view.time / FALL_TIME + float(index) / float(FALLING)
		var share: float = fposmod(gone, 1.0)
		var kind: Rect2 = _lost[(int(gone) * 3 + index) % KINDS]
		var at := Vector2(SHAFT_X + 7.0 * sin(gone * 9.0 + float(index)), lerpf(SHAFT_TOP, SHAFT_FOOT, share * (0.75 + 0.25 * share)))
		var seen: float = smoothstep(0.0, 0.08, share) * (1.0 - smoothstep(0.90, 1.0, share))
		draw_set_transform(at.round(), snappedf(_view.time * (1.1 + 0.4 * float(index)), PI / 8.0), Vector2.ONE * 0.8)
		draw_texture_rect_region(sheet, Rect2(-kind.size * 0.5, kind.size), kind, Color(0.88, 0.86, 1.0, seen))
	draw_set_transform(Vector2.ZERO)


func _draw_wizard() -> void:
	var since: float = fposmod(_view.time + 4.6, PACE_EVERY)
	if since > PACE_TIME:
		return
	var from: Rect2 = PaintingScript.part(&"shadow")
	var left: float = lerpf(WINDOW.x + 12.0, WINDOW.x - 12.0 - from.size.x, since / PACE_TIME)
	var top: float = WINDOW.y - 9.0 + roundf(1.0 * sin(since * 9.0))
	# Cut to the round of the glass, column by column.
	for column in int(from.size.x):
		var x: float = roundf(left) + float(column) + 0.5
		var off: float = absf(x - WINDOW.x)
		if off >= WINDOW_WIDE:
			continue
		var high: float = sqrt(WINDOW_WIDE * WINDOW_WIDE - off * off)
		var y0: float = maxf(roundf(top), roundf(WINDOW.y - high))
		var y1: float = minf(roundf(top) + from.size.y, roundf(WINDOW.y + high))
		draw_texture_rect_region(sheet, Rect2(x - 0.5, y0, 1.0, y1 - y0), Rect2(from.position + Vector2(float(column), y0 - roundf(top)), Vector2(1.0, y1 - y0)))


func _draw_flags() -> void:
	for index in FLAGS.size():
		var frame: Rect2 = _flags[int(_view.time * 7.0 + float(index) * 1.5) % _flags.size()]
		_put(frame, FLAGS[index] + Vector2(0.0, -6.0), Color(0.62, 0.60, 0.92).lerp(Color.WHITE, _view.awake[5]))


func _draw_gulls() -> void:
	var lit: float = _view.awake[SHORE]
	for index in GULLS.size():
		var turn: float = _view.time * (0.33 + 0.05 * float(index)) + float(index) * 2.1
		var beat: float = fposmod(_view.time * 1.9 + float(index) * 0.7, 3.0)
		# A few beats, then it glides.
		var frame: int = [0, 1, 2, 1][int(beat * 8.0) % 4] if beat < 1.5 else 1
		_put(_gulls[frame], GULLS[index] + Vector2(34.0 * sin(turn), 9.0 * sin(turn * 1.7)), Color(0.50, 0.52, 0.78).lerp(Color.WHITE, lit))


func _draw_leaves() -> void:
	var from: Rect2 = PaintingScript.part(&"leaf")
	for index in LEAVES:
		var gone: float = fposmod(_view.time * 0.11 + float(index) * 0.377, 1.0)
		var at := Vector2(40.0 + 520.0 * gone + 20.0 * float(index % 3), 300.0 + 23.0 * float(index % 5) + 60.0 * gone + 11.0 * sin(gone * 19.0 + float(index)))
		draw_set_transform(at.round(), snappedf(gone * 21.0, PI * 0.5), Vector2.ONE)
		draw_texture_rect_region(sheet, Rect2(-from.size * 0.5, from.size), from, Color(1.0, 1.0, 1.0, sin(PI * gone) * (0.35 + 0.65 * _view.awake[GRAVEYARD])))
	draw_set_transform(Vector2.ZERO)


func _draw_moth() -> void:
	if _view.awake[GARDENS] <= 0.0:
		return
	var turn: float = _view.time * 3.1
	_put(PaintingScript.part(&"moth"), LAMP + Vector2(9.0 * sin(turn), 6.0 * cos(turn * 1.37)), Color(1.0, 1.0, 1.0, _view.awake[GARDENS]))
