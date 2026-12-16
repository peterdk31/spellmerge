extends Node2D
## A folk freed from its cage, drawn (meta progression MP8, docs/milestones/meta-progression.md, "Hub
## folk and islets": "the folk rises in a beam (Feel's departure look, its own)"): as a seat's spell
## breaks the cage (`folk_freed`, Run's), the folk stands out of it in a shaft of light, says its
## rescued line and rises up out of the view, the shaft narrowing after it, and the chime
## (`folk_freed`) sounds.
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
const STAND_FRAMES: int = 36
const RISE_FRAMES: int = 54
## The shaft's width at its widest and how high it reaches over the feet (world pixels).
const SHAFT_WIDTH: float = 18.0
const SHAFT_HEIGHT: float = 220.0
## How far the folk rises (world pixels) by the end of its rise.
const RISE: float = 180.0
## How long its line stays over where it was freed (seconds), and its fade (frames).
const LINE_SECONDS: float = 3.0
const LINE_FADE: int = 8
const FONT_SIZE: int = 8
## The sound as it is freed.
const SOUND: StringName = &"folk_freed"

## The beams playing: [folk (FolkBase), where (feet, world pixels), frames played (60 a second of the
## view's clock, whatever the frame rate), seconds played].
var _beams: Array[Array] = []
var _registry: RegistryScript = null
var _play: Callable = Callable()
var _light: Color = Palette.shades_of(&"bone")[2]
var _glow: Color = Palette.shades_of(&"mana")[2]


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The registry its folk's looks are read from and the sound player (`Feel._play`).
func setup(registry: RegistryScript, play: Callable) -> void:
	_registry = registry
	_play = play


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.folk_freed, _on_folk_freed)


## The beams playing now, each [folk id, frames played] (for tests).
func playing() -> Array:
	var out: Array = []
	for row: Array in _beams:
		out.append([(row[0] as FolkBase).id, row[2]])
	return out


func _on_folk_freed(_player: int, folk_id: StringName, at: Vector2) -> void:
	var folk: FolkBase = _registry.get_resource(FolkBase.FOLDER, folk_id) as FolkBase if _registry != null else null
	if folk == null:
		return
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
	if _beams.is_empty():
		return
	var whole: int = frames() + ceili(LINE_SECONDS * 60.0)
	for i in range(_beams.size() - 1, -1, -1):
		_beams[i][3] = float(_beams[i][3]) + minf(delta, 0.1)
		_beams[i][2] = floori(float(_beams[i][3]) * 60.0)
		if int(_beams[i][2]) > whole:
			_beams.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for row: Array in _beams:
		_draw_beam(row[0] as FolkBase, row[1] as Vector2, int(row[2]))


func _draw_beam(folk: FolkBase, at: Vector2, frame: int) -> void:
	var width: float = width_at(frame)
	if frame < frames() and width > 0.0:
		var shaft := Rect2(Vector2(at.x - floorf(width * 0.5), at.y - SHAFT_HEIGHT), Vector2(width, SHAFT_HEIGHT + 2.0))
		draw_rect(shaft.grow_individual(2.0, 0.0, 2.0, 0.0), Color(_glow, 0.35))
		draw_rect(shaft, Color(_light, 0.75))
	if frame < frames() and folk.look != null:
		var shown: float = clampf(float(frame - GROW_FRAMES / 2) / float(GROW_FRAMES), 0.0, 1.0)
		var leaving: float = clampf(float(frames() - frame) / float(GROW_FRAMES), 0.0, 1.0)
		var size: Vector2 = Vector2(folk.frame_size) * 0.5
		var feet: Vector2 = Vector2(at.x, at.y - lift_at(frame))
		var box := Rect2(Vector2(feet.x - floorf(size.x * 0.5), feet.y - size.y), size)
		draw_texture_rect_region(folk.look, box, folk.frame_rect(floori(float(frame) * folk.fps / 60.0)), Color(1, 1, 1, shown * leaving))
	_draw_line(folk.rescued[0] if not folk.rescued.is_empty() else "", at + Vector2(0.0, -64.0), frame - GROW_FRAMES)


## A line said over `at`, faded in and out (`LINE_FADE` frames), `frame` frames after it began.
func _draw_line(line: String, at: Vector2, frame: int) -> void:
	var last: int = ceili(LINE_SECONDS * 60.0)
	if line == "" or frame < 0 or frame > last:
		return
	var alpha: float = clampf(minf(float(frame) / LINE_FADE, float(last - frame) / LINE_FADE), 0.0, 1.0)
	FolkSpeech.draw(self, line, at, alpha, FONT_SIZE)
