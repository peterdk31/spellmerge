extends Node2D
## A folk freed from its cage, drawn (meta progression MP8, docs/milestones/meta-progression.md, "Hub
## folk and islets": "the folk rises in a beam (Feel's departure look, its own)"; docs/milestones/rescue-room.md): as a
## seat's spell breaks the cage (`folk_freed`, Run's), the folk stands out of it in a shaft of light and says its line
## (`FolkBase.freed_line`), then rises up out of the view, the shaft narrowing after it, and the chime (`folk_freed`)
## sounds. What its gift gives the run stands under it as a sign (`FolkGift.sign_text`), and a gift worn rather than
## picked up (its `effects`) flies to every wizard as sparks. Before that, its guards down (`folk_called`), it calls from
## its cage (`FolkBase.caged`).
##
## **Smooth** (docs/STYLE.md): the shaft grows from a line, its look and the folk's fade in and out over
## frames, and the folk lifts by whole pixels, a step more each frame (as the departure's beams do);
## nothing changes in one jump. View only: it runs on the view's clock and nothing in the game reads it.
## Over the bodies.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Over the bodies.
const Z: int = 30
## Its frames (at the view's 60 a second): the shaft grows, the folk stands in it, then rises; the
## whole beam's.
const GROW_FRAMES: int = 18
const STAND_FRAMES: int = 150
const RISE_FRAMES: int = 54
## The shaft's width at its widest and how high it reaches over the feet (world pixels).
const SHAFT_WIDTH: float = 18.0
const SHAFT_HEIGHT: float = 220.0
## How far the folk rises (world pixels) by the end of its rise.
const RISE: float = 180.0
## How long its line stays over where it was freed (seconds), and its fade (frames).
const LINE_SECONDS: float = 3.5
const LINE_FADE: int = 8
const FONT_SIZE: int = 8
## The gift's sign: when it comes up (frames after the folk is freed), how long it stays (seconds), how far under the
## cage's feet its words stand and how far it comes up into its place (world pixels), and its size.
const SIGN_FROM: int = 40
const SIGN_SECONDS: float = 5.0
const SIGN_UNDER: float = 40.0
const SIGN_RISE: float = 8.0
const SIGN_SIZE: int = 16
## The sparks of a gift worn: how many to a wizard, when the first leaves and how far apart they follow (frames), and how
## long each is on its way; how high over the cage's feet they leave and over a wizard's they land (world pixels), and
## how far out they swing.
const SPARKS: int = 14
const SEATS: int = 4
const SPARKS_FROM: int = 24
const SPARK_EVERY: int = 3
const SPARK_FRAMES: int = 40
const SPARK_OUT: Vector2 = Vector2(0.0, -36.0)
const SPARK_IN: Vector2 = Vector2(0.0, -10.0)
const SPARK_SWING: float = 26.0
## How far under its cage's feet what a folk says stands: over it a door's sign may hang, at the screen's edge.
const SAID_UNDER: float = 18.0
## The sound as it is freed.
const SOUND: StringName = &"folk_freed"

## The beams playing: [folk (FolkBase), where (feet, world pixels), frames played (60 a second of the
## view's clock, whatever the frame rate), seconds played].
var _beams: Array[Array] = []
## The calls from a cage still shown: [folk (FolkBase), where (the cage's feet), seconds shown].
var _calls: Array[Array] = []
var _registry: RegistryScript = null
## The wizards' feet now, in world pixels: `fill(out) -> count` (Feel's).
var _wizards: Callable = Callable()
var _feet: PackedVector2Array = []
var _play: Callable = Callable()
var _light: Color = Palette.shades_of(&"bone")[2]
var _glow: Color = Palette.shades_of(&"mana")[2]
var _spark: Color = Palette.shades_of(&"spark")[2]


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The registry its folk's looks are read from, the sound player (`Feel._play`) and the wizards' feet (`_wizards`).
func setup(registry: RegistryScript, play: Callable, wizards: Callable = Callable()) -> void:
	_registry = registry
	_play = play
	_wizards = wizards


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.folk_freed, _on_folk_freed)
		ViewLater.hear(events.folk_called, _on_folk_called)


## The beams playing now, each [folk id, frames played] (for tests).
func playing() -> Array:
	var out: Array = []
	for row: Array in _beams:
		out.append([(row[0] as FolkBase).id, row[2]])
	return out


## The folk `folk_id` calls from its cage at `at`, its guards down.
func _on_folk_called(folk_id: StringName, at: Vector2) -> void:
	var folk: FolkBase = _folk_of(folk_id)
	if folk != null and not folk.caged.is_empty():
		_calls.append([folk, at, 0.0])
		queue_redraw()


func _folk_of(folk_id: StringName) -> FolkBase:
	return _registry.get_resource(FolkBase.FOLDER, folk_id) as FolkBase if _registry != null else null


func _on_folk_freed(_player: int, folk_id: StringName, at: Vector2) -> void:
	var folk: FolkBase = _folk_of(folk_id)
	if folk == null:
		return
	for row: Array in _calls:
		# What it called from there fades out at once.
		row[2] = maxf(float(row[2]), LINE_SECONDS - float(LINE_FADE) / 60.0)
	_beams.append([folk, at, 0, 0.0])
	if _play.is_valid():
		_play.call(SOUND, at)
	queue_redraw()


## The whole of a beam, in frames.
static func frames() -> int:
	return GROW_FRAMES + STAND_FRAMES + RISE_FRAMES


## How far up the folk is `frame` frames into its beam (whole pixels, growing a frame).
static func lift_at(frame: int) -> float:
	var rising: int = frame - GROW_FRAMES - STAND_FRAMES
	if rising <= 0:
		return 0.0
	var share: float = float(rising) / float(RISE_FRAMES)
	return floorf(RISE * share * share)


## How wide the shaft is `frame` frames in: grown from a line, held, narrowed to nothing as the folk
## leaves.
static func width_at(frame: int) -> float:
	if frame < GROW_FRAMES:
		return floorf(SHAFT_WIDTH * float(frame + 1) / float(GROW_FRAMES))
	var rising: int = frame - GROW_FRAMES - STAND_FRAMES
	if rising <= 0:
		return SHAFT_WIDTH
	return floorf(SHAFT_WIDTH * (1.0 - float(rising) / float(RISE_FRAMES)))


func _process(delta: float) -> void:
	if _beams.is_empty() and _calls.is_empty():
		return
	for i in range(_calls.size() - 1, -1, -1):
		_calls[i][2] = float(_calls[i][2]) + minf(delta, 0.1)
		if float(_calls[i][2]) > LINE_SECONDS:
			_calls.remove_at(i)
	var whole: int = maxi(frames() + ceili(LINE_SECONDS * 60.0), SIGN_FROM + ceili(SIGN_SECONDS * 60.0))
	for i in range(_beams.size() - 1, -1, -1):
		_beams[i][3] = float(_beams[i][3]) + minf(delta, 0.1)
		_beams[i][2] = floori(float(_beams[i][3]) * 60.0)
		if int(_beams[i][2]) > whole:
			_beams.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for row: Array in _calls:
		_draw_line((row[0] as FolkBase).caged[0], (row[1] as Vector2) + Vector2(0.0, SAID_UNDER), floori(float(row[2]) * 60.0))
	for row: Array in _beams:
		_draw_beam(row[0] as FolkBase, row[1] as Vector2, int(row[2]))


func _draw_beam(folk: FolkBase, at: Vector2, frame: int) -> void:
	var width: float = width_at(frame)
	if frame < frames() and width > 0.0:
		_draw_shaft(at, width * 1.5, Color(_glow, 0.4))
		_draw_shaft(at, width * 0.5, Color(_light, 0.6))
	if frame < frames() and folk.look != null:
		var shown: float = clampf(float(frame - GROW_FRAMES / 2) / float(GROW_FRAMES), 0.0, 1.0)
		var leaving: float = clampf(float(frames() - frame) / float(GROW_FRAMES), 0.0, 1.0)
		var size: Vector2 = Vector2(folk.frame_size) * 0.5
		var feet: Vector2 = Vector2(at.x, at.y - lift_at(frame))
		var box := Rect2(Vector2(feet.x - floorf(size.x * 0.5), feet.y - size.y), size)
		draw_texture_rect_region(folk.look, box, folk.frame_rect(floori(float(frame) * folk.fps / 60.0)), Color(1, 1, 1, shown * leaving))
	_draw_line(folk.freed_line(), at + Vector2(0.0, SAID_UNDER), frame - GROW_FRAMES)
	if folk.gift != null:
		if not folk.gift.effects.is_empty():
			_draw_sparks(at, frame - SPARKS_FROM)
		_draw_sign(folk.gift.sign_text, at, frame - SIGN_FROM)


## What the gift gives, in large words under the cage at `at`, `frame` frames after it came up: eased up into its place.
func _draw_sign(words: String, at: Vector2, frame: int) -> void:
	var last: int = ceili(SIGN_SECONDS * 60.0)
	if frame < 0 or frame > last:
		return
	var come: float = clampf(float(frame) / 16.0, 0.0, 1.0)
	var left: float = 1.0 - come
	var rise: float = SIGN_RISE * left * left
	var alpha: float = minf(come, clampf(float(last - frame) / 20.0, 0.0, 1.0))
	FolkSpeech.draw(self, words, at + Vector2(0.0, SIGN_UNDER + rise), alpha, SIGN_SIZE, _spark)


## The gift's sparks from the cage at `at` to each wizard where it is now, `frame` frames after the first left.
func _draw_sparks(at: Vector2, frame: int) -> void:
	if frame < 0 or frame > SPARKS * SPARK_EVERY + SPARK_FRAMES or not _wizards.is_valid():
		return
	_feet.resize(SEATS)
	for wizard: int in _wizards.call(_feet) as int:
		var from: Vector2 = at + SPARK_OUT
		var to: Vector2 = _feet[wizard] + SPARK_IN
		var out: Vector2 = (to - from).orthogonal().normalized() * SPARK_SWING
		for spark in SPARKS:
			var t: float = float(frame - spark * SPARK_EVERY) / float(SPARK_FRAMES)
			if t <= 0.0 or t >= 1.0:
				continue
			var eased: float = t * t * (3.0 - 2.0 * t)
			var swing: float = sin(t * PI) * (1.0 if spark % 2 == 0 else -1.0) * (0.4 + 0.2 * float(spark % 4))
			var place: Vector2 = from.lerp(to, eased) + out * swing
			var shown: float = sin(t * PI)
			draw_circle(place, 1.5 + 3.0 * shown, Color(_spark, 0.25 * shown))
			draw_circle(place, 0.5 + shown, Color(_light, shown))


## Light falling on `at` from above, `reach` to each side: clear at its edges, `tint` down its middle, thinning upward,
## with its pool on the floor.
func _draw_shaft(at: Vector2, reach: float, tint: Color) -> void:
	var clear := Color(tint, 0.0)
	var high := Color(tint, tint.a * 0.35)
	var top := Vector2(at.x, at.y - SHAFT_HEIGHT)
	for side: float in [-1.0, 1.0]:
		var out := Vector2(reach * side, 0.0)
		draw_polygon(PackedVector2Array([top, top + out * 0.7, at + out, at]), PackedColorArray([high, clear, clear, tint]))
	for ring in range(3, 0, -1):
		draw_set_transform(at, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, reach * (0.7 + 0.35 * float(ring)), Color(tint, tint.a * 0.3))
	draw_set_transform(Vector2.ZERO)


## A line said over `at`, faded in and out (`LINE_FADE` frames), `frame` frames after it began.
func _draw_line(line: String, at: Vector2, frame: int) -> void:
	var last: int = ceili(LINE_SECONDS * 60.0)
	if line == "" or frame < 0 or frame > last:
		return
	var alpha: float = clampf(minf(float(frame) / LINE_FADE, float(last - frame) / LINE_FADE), 0.0, 1.0)
	FolkSpeech.draw(self, line, at, alpha, FONT_SIZE)
