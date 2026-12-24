extends Node2D
## The seats' lamps on the hub's altar (hub awakening HA6; hub-rework.md's HR5, the owner's answer
## 5 of 2026-11-16: "in the player colours"): four small lamps of glass on the party's rug, one on each cushion,
## lit in that seat's colour while it is taken, from any machine. A lamp is a seat's marker, as a
## HUD panel's border is, so a player colour on screen still means a player.
##
## It hears what the bus says and nothing else: `seat_joined` and `seat_left` (every machine hears
## them for every seat, a restore too) and the altar's place (`altar_placed`, the top middle of its
## area; none standing: nothing drawn). A lamp lights and goes out through STAGES (Stone's dim
## shades, the seat's shadow, its base, its full light), a stage every STAGE_FRAMES frames, by whole
## art pixels (docs/STYLE.md, "Smooth"). Drawn on the floor under the bodies and under the room's
## light, so the hub's dark hides it and its reveal kindles it with the rug (`hub_dark.gd`).
##
## A child of Feel, top level (world space). View only: never state, nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")

const SEATS: int = 4
## On the floor, under the bodies (as a remnant lies), under the light.
const Z: int = RoomBase.FLOOR_Z + 2
## One art pixel at 2x detail, in world units.
const ART_PIXEL: float = 0.5
## Each lamp's foot from the top middle of the altar's area (world units, whole art pixels): in the
## saucer on a cushion each (tools/hub_art.py's `rug`), seats 1 and 2 above, 3 and 4 below.
const PLACES: PackedVector2Array = [Vector2(-27.0, 29.0), Vector2(27.0, 29.0), Vector2(-27.0, 73.0), Vector2(27.0, 73.0)]
## A lamp of coloured glass, art pixels from its foot's middle up: `L` its light, `B` its base, `S` its shadow
## (lit from the top-left), with a one-pixel outline round it drawn from the shape.
const SHAPE: PackedStringArray = [
	".....L.....",
	"....LL.....",
	"....LLB....",
	"...LLLB....",
	"...LLBBB...",
	"..LLLBBB...",
	"..LLBBBBS..",
	".LLLBBBBS..",
	".LLBBBBBSS.",
	".LLBBBBSSS.",
	".LLBBBBSSS.",
	"..LBBBSSS..",
	"..LBBBSSS..",
	"...BBSSS...",
	"....BSS....",
]
## The stages from out to lit: 0 Stone's dim shades, 1 the seat's shadow, 2 its base, 3 its light.
const STAGES: int = 4
const STAGE_FRAMES: int = 3
const SEAT_MATERIALS: Array[StringName] = [&"player_1", &"player_2", &"player_3", &"player_4"]
const DIM: PackedColorArray = [Color("14121f"), Color("2b2840"), Color("4a4663")]

## Each seat taken (a bit each), and each lamp's stage now (0 out to STAGES - 1 lit). Read only.
var seats: int = 0
var stages: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The altar: whether one stands, and the top middle of its area.
var _stands: bool = false
var _at: Vector2 = Vector2.ZERO
## Frames since each lamp's last stage.
var _waited: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The outline's pixels round the shape (art pixels from the foot's middle), worked out once.
var _outline: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = Z
	_outline = _outline_of(SHAPE)


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.seat_joined, _on_seat_joined)
		ViewLater.hear(events.seat_left, _on_seat_left)
		ViewLater.hear(events.altar_placed, _on_altar_placed)


func _on_seat_joined(player: int) -> void:
	if player >= 0 and player < SEATS:
		seats |= 1 << player


func _on_seat_left(player: int) -> void:
	if player >= 0 and player < SEATS:
		seats &= ~(1 << player)


func _on_altar_placed(standing: bool, at: Vector2) -> void:
	_stands = standing
	_at = at.snapped(Vector2.ONE * ART_PIXEL)
	if not standing:
		# The hub left: the lamps start from where the seats are when an altar stands again.
		for seat in SEATS:
			stages[seat] = STAGES - 1 if seats & (1 << seat) else 0
	queue_redraw()


func _process(_delta: float) -> void:
	step_frame()


## One frame: each lamp a stage nearer its seat's (lit while taken), a stage every STAGE_FRAMES.
func step_frame() -> void:
	var changed: bool = false
	for seat in SEATS:
		var goal: int = STAGES - 1 if seats & (1 << seat) else 0
		if stages[seat] == goal:
			_waited[seat] = 0
			continue
		_waited[seat] += 1
		if _waited[seat] >= STAGE_FRAMES:
			_waited[seat] = 0
			stages[seat] += 1 if goal > stages[seat] else -1
			changed = true
	if changed:
		queue_redraw()


## The colour of a lamp's `part` ("L", "B" or "S") at `stage` for `seat`.
static func colour_of(seat: int, stage: int, part: String) -> Color:
	var shade: int = 2 if part == "L" else 1 if part == "B" else 0
	if stage <= 0:
		return DIM[shade]
	var ramp: PackedColorArray = Palette.shades_of(SEAT_MATERIALS[seat])
	# Lighting: every part starts at the seat's shadow and climbs to its own shade.
	return ramp[mini(shade, stage - 1)]


## Seat `seat`'s lamp's foot in the world (for tests and the screenshots).
func foot_of(seat: int) -> Vector2:
	return _at + PLACES[seat]


func _draw() -> void:
	if not _stands:
		return
	var px := Vector2.ONE * ART_PIXEL
	var rows: int = SHAPE.size()
	for seat in SEATS:
		var foot: Vector2 = foot_of(seat)
		var corner: Vector2 = foot - Vector2(float(SHAPE[0].length()) * 0.5, float(rows)) * ART_PIXEL
		for p: Vector2 in _outline:
			draw_rect(Rect2(corner + p * ART_PIXEL, px), DIM[0])
		for y in rows:
			var row: String = SHAPE[y]
			for x in row.length():
				var part: String = row[x]
				if part != ".":
					draw_rect(Rect2(corner + Vector2(x, y) * ART_PIXEL, px), colour_of(seat, stages[seat], part))


## The pixels just outside `shape` (four ways), art pixels from its corner.
static func _outline_of(shape: PackedStringArray) -> PackedVector2Array:
	var found := PackedVector2Array()
	var height: int = shape.size()
	var width: int = shape[0].length()
	for y in range(-1, height + 1):
		for x in range(-1, width + 1):
			if _filled(shape, x, y):
				continue
			if _filled(shape, x - 1, y) or _filled(shape, x + 1, y) or _filled(shape, x, y - 1) or _filled(shape, x, y + 1):
				found.append(Vector2(x, y))
	return found


static func _filled(shape: PackedStringArray, x: int, y: int) -> bool:
	return y >= 0 and y < shape.size() and x >= 0 and x < shape[y].length() and shape[y][x] != "."
