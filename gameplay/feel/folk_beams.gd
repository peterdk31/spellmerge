extends Node2D
## A folk freed from its cage, drawn (meta progression MP8, docs/milestones/meta-progression.md, "Hub
## folk and islets": "the folk rises in a beam (Feel's departure look, its own)"; docs/milestones/rescue-room.md): as a
## seat's spell breaks the cage (`folk_freed`, Run's) and its bars fly, the folk stands where it was seen in it, steps out
## over the cage's foot, shakes itself, says its line (`FolkBase.freed_line`) and hands over its gift, then a shaft of
## light takes it up out of the view. What its gift gives stands over it as a sign (`FolkGift.sign_text`), and a gift worn
## rather than picked up flies from its hand to every wizard (`FolkGift.picture`). Before that, its guards down
## (`folk_called`), it calls from its cage (`FolkBase.caged`).
##
## **Smooth** (docs/STYLE.md): every stage begins where the one before ends, and its words fade in and out. View only: it
## runs on the view's clock and nothing in the game reads it. Over the bodies.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Over the bodies.
const Z: int = 30
## Its frames (at the view's 60 a second), each stage's first: it steps out of the cage's foot, shakes itself, hands over
## its gift, and the shaft comes for it, which grows for GROW_FRAMES and then takes it up.
const COME_FRAMES: int = 9
const STEP_FROM: int = 34
const STEP_FRAMES: int = 26
const SHAKE_FROM: int = 66
const SHAKE_FRAMES: int = 30
const GIVE_FROM: int = 112
const LEAVE_FROM: int = 230
const GROW_FRAMES: int = 18
const RISE_FRAMES: int = 54
## Where it stands from the cage's feet: in it (as the cage's picture has it), and out before it; how high it hops
## between the two, and how far it shakes (world pixels).
const INSIDE: Vector2 = Vector2(0.0, -3.0)
const OUTSIDE: Vector2 = Vector2(0.0, 16.0)
const STEP_HIGH: float = 9.0
const SHAKES: float = 2.0
## The shaft's width at its widest and how high it reaches over the feet (world pixels).
const SHAFT_WIDTH: float = 18.0
const SHAFT_HEIGHT: float = 220.0
## How far the folk rises (world pixels) by the end of its rise.
const RISE: float = 180.0
## How long its line stays over where it was freed (seconds), and its fade (frames).
const LINE_SECONDS: float = 3.5
const LINE_FADE: int = 8
const FONT_SIZE: int = 8
## Its words: how high over its feet a line stands, and over the foot of the cage it calls from (world pixels).
const SAID_OVER: float = 56.0
const CALLED_OVER: float = 84.0
## The gift's sign: when it comes up (frames after the folk is freed), how long it stays (seconds), how high over the
## folk's feet it stands and how far it comes up into its place (world pixels), and its size.
const SIGN_FROM: int = GIVE_FROM + 20
const SIGN_SECONDS: float = 4.5
const SIGN_OVER: float = 86.0
const SIGN_RISE: float = 8.0
const SIGN_SIZE: int = 16
## A gift worn, on its way to each wizard: how long it is held up over the folk and how long it flies (frames); from how
## high over the folk's feet, how high it swings on the way, and where over a wizard's feet it ends (world pixels); the
## sparks it trails, and how many frames apart they left it.
const SEATS: int = 4
const HELD_FRAMES: int = 24
const FLY_FRAMES: int = 44
const HELD_OVER: float = 30.0
const FLY_HIGH: float = 34.0
const TAKEN_OVER: float = 12.0
const SPARKS: int = 9
const SPARK_APART: int = 2
## The ring it goes into a wizard with (frames, world pixels).
const TAKEN_FRAMES: int = 20
const TAKEN_REACH: float = 20.0
## The sound as it is freed.
## The bars that fly farther than the cage's picture shows: where each comes to lie from the cage's foot (world pixels),
## how long it takes, how high it flies, how often it comes down on the way, its turns, its length, and how long it is
## seen to go.
const BARS_TO: PackedVector2Array = [Vector2(-118.0, 20.0), Vector2(109.0, 47.0), Vector2(-76.0, 66.0)]
const BAR_FRAMES: PackedInt32Array = [78, 66, 58]
const BAR_HIGH: float = 46.0
const BAR_BOUNCES: int = 3
const BAR_TURNS: PackedFloat32Array = [-2.4, 2.1, -1.55]
const BAR_LONG: float = 21.0
const BAR_GONE_FRAMES: int = 50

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
var _stone: PackedColorArray = Palette.shades_of(&"stone")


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
		# (From as much of it as had come.)
		row[2] = maxf(float(row[2]), LINE_SECONDS - minf(float(row[2]), float(LINE_FADE) / 60.0))
	_beams.append([folk, at, 0, 0.0])
	if _play.is_valid():
		_play.call(SOUND, at)
	queue_redraw()


## The whole of a beam, in frames: till the folk is gone.
static func frames() -> int:
	return LEAVE_FROM + GROW_FRAMES + RISE_FRAMES


## Where the folk's feet are from the cage's, `frame` frames after it was freed: in the cage, hopping out of its foot,
## shaking itself, standing, then up with the shaft.
static func stands_at(frame: int) -> Vector2:
	var out: float = smoothstep(0.0, 1.0, float(frame - STEP_FROM) / float(STEP_FRAMES))
	var place: Vector2 = INSIDE.lerp(OUTSIDE, out) + Vector2(0.0, -STEP_HIGH * sin(out * PI))
	var shaken: float = clampf(float(frame - SHAKE_FROM) / float(SHAKE_FRAMES), 0.0, 1.0)
	place.x += sin(shaken * TAU * 5.0) * SHAKES * sin(shaken * PI)
	return place - Vector2(0.0, lift_at(frame))


## How far up the folk is `frame` frames into its beam (whole pixels, growing a frame).
static func lift_at(frame: int) -> float:
	var share: float = clampf(float(frame - LEAVE_FROM - GROW_FRAMES) / float(RISE_FRAMES), 0.0, 1.0)
	return floorf(RISE * share * share)


## How wide the shaft is `frame` frames in: none till it comes for the folk, grown from a line, then narrowed to nothing
## as the folk leaves.
static func width_at(frame: int) -> float:
	var come: float = clampf(float(frame - LEAVE_FROM) / float(GROW_FRAMES), 0.0, 1.0)
	var gone: float = clampf(float(frame - LEAVE_FROM - GROW_FRAMES) / float(RISE_FRAMES), 0.0, 1.0)
	return SHAFT_WIDTH * minf(come, 1.0 - gone)


func _process(delta: float) -> void:
	if _beams.is_empty() and _calls.is_empty():
		return
	for i in range(_calls.size() - 1, -1, -1):
		_calls[i][2] = float(_calls[i][2]) + minf(delta, 0.1)
		if float(_calls[i][2]) > LINE_SECONDS:
			_calls.remove_at(i)
	var whole: int = maxi(frames(), SIGN_FROM + ceili(SIGN_SECONDS * 60.0))
	for i in range(_beams.size() - 1, -1, -1):
		_beams[i][3] = float(_beams[i][3]) + minf(delta, 0.1)
		_beams[i][2] = floori(float(_beams[i][3]) * 60.0)
		if int(_beams[i][2]) > whole:
			_beams.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for row: Array in _calls:
		_draw_line((row[0] as FolkBase).caged[0], (row[1] as Vector2) - Vector2(0.0, CALLED_OVER), floori(float(row[2]) * 60.0))
	for row: Array in _beams:
		_draw_beam(row[0] as FolkBase, row[1] as Vector2, int(row[2]))


func _draw_beam(folk: FolkBase, at: Vector2, frame: int) -> void:
	_draw_bars(at, frame)
	var width: float = width_at(frame)
	if width > 0.0:
		_draw_shaft(at + OUTSIDE, width * 1.5, Color(_glow, 0.4))
		_draw_shaft(at + OUTSIDE, width * 0.5, Color(_light, 0.6))
	if frame < frames() and folk.look != null:
		# It comes in as the cage's picture, with it in it, goes (the breaking's `fade`).
		var shown: float = minf(float(frame + 1) / float(COME_FRAMES), 1.0) * clampf(float(frames() - frame) / float(GROW_FRAMES), 0.0, 1.0)
		var size: Vector2 = Vector2(folk.frame_size) * 0.5
		var feet: Vector2 = at + stands_at(frame)
		var box := Rect2(Vector2(feet.x - size.x * 0.5, feet.y - size.y), size)
		draw_texture_rect_region(folk.look, box, folk.frame_rect(floori(float(frame) * folk.fps / 60.0)), Color(1, 1, 1, shown))
	_draw_line(folk.freed_line(), at + OUTSIDE - Vector2(0.0, SAID_OVER), frame - SHAKE_FROM - SHAKE_FRAMES / 2)
	if folk.gift != null:
		_draw_handed(folk.gift.picture, at + OUTSIDE, frame - GIVE_FROM)
		_draw_sign(folk.gift.sign_text, at + OUTSIDE - Vector2(0.0, SIGN_OVER), frame - SIGN_FROM)


## Where the bar `bar` is `frame` frames after the cage broke, from the cage's foot: (along the floor, its height off it).
## Each time it comes down it flies half as high and, in all, slower and slower.
static func bar_at(bar: int, frame: int) -> Vector3:
	var t: float = clampf(float(frame) / float(BAR_FRAMES[bar]), 0.0, 1.0)
	var gone: float = 1.0 - (1.0 - t) * (1.0 - t)
	var hop: float = gone * BAR_BOUNCES
	var high: float = BAR_HIGH * pow(0.4, floorf(hop)) * absf(sin(hop * PI))
	return Vector3(BARS_TO[bar].x * gone, BARS_TO[bar].y * gone, high)


## A few bars tumble out past the round floor, lie there, and fade with the folk gone.
func _draw_bars(at: Vector2, frame: int) -> void:
	var shown: float = clampf(float(frames() + GROW_FRAMES - frame) / float(BAR_GONE_FRAMES), 0.0, 1.0)
	if shown <= 0.0:
		return
	for bar in BARS_TO.size():
		var now: Vector3 = bar_at(bar, frame)
		var ground: Vector2 = at + Vector2(now.x, now.y)
		var turn: float = BAR_TURNS[bar] * TAU * now.x / BARS_TO[bar].x
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, BAR_LONG * 0.35, Color(Palette.OUTLINE, 0.35 * shown))
		draw_set_transform(ground - Vector2(0.0, now.z + 1.5), turn)
		draw_rect(Rect2(-BAR_LONG * 0.5 - 0.5, -2.0, BAR_LONG + 1.0, 4.0), Color(Palette.OUTLINE, shown))
		draw_rect(Rect2(-BAR_LONG * 0.5, -1.5, BAR_LONG, 3.0), Color(_stone[1], shown))
		draw_rect(Rect2(-BAR_LONG * 0.5, -1.5, BAR_LONG, 1.0), Color(_stone[2], shown))
	draw_set_transform(Vector2.ZERO)


## What the gift gives, in large words at `at`, `frame` frames after it came up: eased up into its place.
func _draw_sign(words: String, at: Vector2, frame: int) -> void:
	var last: int = ceili(SIGN_SECONDS * 60.0)
	if frame < 0 or frame > last:
		return
	var come: float = clampf(float(frame) / 16.0, 0.0, 1.0)
	var left: float = 1.0 - come
	var rise: float = SIGN_RISE * left * left
	var alpha: float = minf(come, clampf(float(last - frame) / 20.0, 0.0, 1.0))
	FolkSpeech.draw(self, words, at + Vector2(0.0, rise), alpha, SIGN_SIZE, _spark)


## A gift worn, `picture` (null: it lies by the cage instead), handed by the folk standing at `at` to each wizard where it
## is now, `frame` frames after it was brought out: held up, then flown over, sparks behind it, and taken in.
func _draw_handed(picture: Texture2D, at: Vector2, frame: int) -> void:
	if picture == null or frame < 0 or frame > HELD_FRAMES + FLY_FRAMES + TAKEN_FRAMES or not _wizards.is_valid():
		return
	var from: Vector2 = at - Vector2(0.0, HELD_OVER)
	if frame < HELD_FRAMES:
		var come: float = smoothstep(0.0, 1.0, float(frame) / 12.0)
		_draw_thing(picture, from + Vector2(0.0, 8.0 * (1.0 - come)), come)
		return
	_feet.resize(SEATS)
	for wizard: int in _wizards.call(_feet) as int:
		var to: Vector2 = _feet[wizard] - Vector2(0.0, TAKEN_OVER)
		var flown: int = frame - HELD_FRAMES
		for spark in SPARKS:
			var behind: float = float(flown - (spark + 1) * SPARK_APART) / float(FLY_FRAMES)
			if behind > 0.0 and behind < 1.0:
				var left: float = 1.0 - float(spark) / float(SPARKS)
				draw_circle(_flown_to(from, to, behind), 2.5 * left, Color(_spark, 0.3 * left))
				draw_circle(_flown_to(from, to, behind), left, Color(_light, left))
		if flown <= FLY_FRAMES:
			_draw_thing(picture, _flown_to(from, to, float(flown) / float(FLY_FRAMES)), 1.0)
		else:
			var taken: float = float(flown - FLY_FRAMES) / float(TAKEN_FRAMES)
			_draw_thing(picture, to, 1.0 - minf(taken * 3.0, 1.0))
			draw_arc(to, TAKEN_REACH * (1.0 - (1.0 - taken) * (1.0 - taken)), 0.0, TAU, 32, Color(_spark, 1.0 - taken), 1.5)


static func _flown_to(from: Vector2, to: Vector2, share: float) -> Vector2:
	var eased: float = smoothstep(0.0, 1.0, share)
	return from.lerp(to, eased) - Vector2(0.0, FLY_HIGH * sin(eased * PI))


## The gift's picture (2x detail), its middle at `place`, `shown` of it, in a little light of its own.
func _draw_thing(picture: Texture2D, place: Vector2, shown: float) -> void:
	for ring in range(3, 0, -1):
		draw_circle(place, 5.0 * float(ring), Color(_spark, 0.12 * shown))
	var size: Vector2 = picture.get_size() * 0.5
	draw_texture_rect(picture, Rect2(place - size * 0.5, size), false, Color(1, 1, 1, shown))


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
