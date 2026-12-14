extends Control
## The performance overlay's frame-time graph (the owner, 2026-12-14, on frame pacing): the last
## FRAMES drawn frames, a bar each, newest on the right, as tall as the frame's ms (to TOP_MS) and
## coloured by the simulation ticks its physics steps ran (0: blue, the picture shown again with
## nothing new; 1: green; 2: amber; 3 or more: red, a catch-up). Lines mark 60 a second (16.7 ms)
## and 30 a second (33.3 ms), and its `caption` is written under it (the overlay's F4 line). An even
## picture is a flat row of green bars; a stutter shows as bars of other colours or heights among them.
##
## Fed by `hud/menus/dev/perf_overlay.gd` (`add`); it allocates nothing a frame and draws only while
## shown. View only.

## Frames kept and drawn.
const FRAMES: int = 120
## The ms at the graph's top (a longer frame is drawn to the top).
const TOP_MS: float = 50.0
const BAR: Vector2 = Vector2(2.0, 40.0)
const BACK: Color = Color(0.0, 0.0, 0.0, 0.6)
const LINE: Color = Color(1.0, 1.0, 1.0, 0.35)
## The caption's font size and the room under the bars it takes.
const CAPTION_SIZE: int = 8
const CAPTION_ROOM: float = 12.0
const CAPTION_COLOUR: Color = Color(1.0, 1.0, 1.0)
## A bar's colour by its frame's ticks: 0, 1, 2, 3 or more.
const TICK_COLOURS: Array[Color] = [Color(0.35, 0.6, 1.0), Color(0.35, 0.85, 0.4), Color(1.0, 0.75, 0.2), Color(1.0, 0.3, 0.25)]

## By frame, a ring: the frame's ms and its ticks.
var ms: PackedFloat32Array = PackedFloat32Array()
var ticks: PackedByteArray = PackedByteArray()
## The ring's next slot and how many frames it holds.
var next: int = 0
var held: int = 0
## The line written under the bars.
var caption: String = "":
	set(value):
		if value != caption:
			caption = value
			queue_redraw()


func _init() -> void:
	ms.resize(FRAMES)
	ticks.resize(FRAMES)
	custom_minimum_size = Vector2(BAR.x * FRAMES, BAR.y + CAPTION_ROOM)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A drawn frame of `frame_ms` that ran `ticked` ticks.
func add(frame_ms: float, ticked: int) -> void:
	ms[next] = frame_ms
	ticks[next] = clampi(ticked, 0, 255)
	next = (next + 1) % FRAMES
	held = mini(held + 1, FRAMES)
	queue_redraw()


## The share of the frames held that ran `ticked` ticks (3: 3 or more).
func share(ticked: int) -> float:
	if held == 0:
		return 0.0
	var count: int = 0
	for i in held:
		if mini(ticks[i], 3) == ticked:
			count += 1
	return float(count) / float(held)


## Emptied (as the overlay is shown again).
func clear() -> void:
	next = 0
	held = 0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	for i in held:
		# Oldest first, from the left: the ring's slot `held` frames back.
		var slot: int = (next - held + i + FRAMES) % FRAMES
		var tall: float = minf(ms[slot] / TOP_MS, 1.0) * BAR.y
		draw_rect(Rect2(Vector2(BAR.x * (FRAMES - held + i), BAR.y - tall), Vector2(BAR.x, tall)), TICK_COLOURS[mini(ticks[slot], 3)])
	for line_ms: float in [1000.0 / 60.0, 1000.0 / 30.0]:
		var y: float = BAR.y - line_ms / TOP_MS * BAR.y
		draw_line(Vector2(0.0, y), Vector2(size.x, y), LINE)
	if caption != "":
		draw_string(get_theme_default_font(), Vector2(2.0, BAR.y + CAPTION_ROOM - 2.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, CAPTION_SIZE, CAPTION_COLOUR)
