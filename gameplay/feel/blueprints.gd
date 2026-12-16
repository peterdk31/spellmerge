extends Node2D
## The blueprints on the floor (meta progression MP9, docs/milestones/meta-progression.md, "What the
## players see": "rolled sheets of light each in the tier colour of what it draws"): each blueprint the
## Rewards area says lies somewhere (`blueprint_changed`) is drawn there, under the bodies: a sheet
## rolled at both ends (`art/meta/blueprint_<tier>@2x.svg`, 2x detail, drawn at half size: 16 × 12
## pixels) in its drawn thing's tier (`LootTier`, told with it: never worked out here), floating a
## little over a soft ring of its tier's light on the floor, bobbing slowly. It comes in by rising out of
## that light, eased (`COME_SECONDS`); taken, it rises and fades while "Blueprint kept" rises over it in
## its tier's light (`KEPT_SECONDS`); gone otherwise (its world went, the run's outcome), it fades where
## it lies. Nothing pops in or out (docs/STYLE.md, "Smooth": eased motion and fades in what moves, glow
## for effects only; the art stays crisp).
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as blueprints come and go.

const EventsScript := preload("res://core/events/events.gd")
## Its art by tier (common to fabled, `LootTier.TIERS`).
const ART: Array[Texture2D] = [
	preload("res://art/meta/blueprint_common@2x.svg"),
	preload("res://art/meta/blueprint_uncommon@2x.svg"),
	preload("res://art/meta/blueprint_rare@2x.svg"),
	preload("res://art/meta/blueprint_very_rare@2x.svg"),
	preload("res://art/meta/blueprint_fabled@2x.svg"),
]

## Under the bodies, as the items on the ground; its "Blueprint kept" words over everything in the world.
const Z: int = 0
const WORDS_Z: int = 20
## Its art's detail: art pixels a world pixel.
const DETAIL: float = 2.0
## Where its art's middle is, in art pixels from its top-left.
const MIDDLE: Vector2 = Vector2(16.0, 12.0)
## How high over the floor it floats, how far it bobs and how fast (pixels, a second).
const FLOAT: float = 7.0
const BOB: float = 1.5
const BOB_RATE: float = 0.45
## How long it takes to come in, and to go taken or gone, in seconds.
const COME_SECONDS: float = 0.4
const GO_SECONDS: float = 0.35
const KEPT_SECONDS: float = 1.4
## How high it rises as it is taken, and its words' rise, size and height over its foot.
const GO_RISE: float = 10.0
const KEPT_RISE: float = 14.0
const KEPT_TEXT: String = "Blueprint kept"
const FONT_SIZE: int = 8
const KEPT_OVER: float = 22.0
## Its light on the floor (an effect, so soft: docs/STYLE.md, "Smooth"), flattened, breathing slowly.
const GLOW_ALPHA: float = 0.22
const GLOW_RADII: PackedFloat32Array = [16.0, 11.0, 6.0]
const GLOW_FLAT: float = 0.45
const GLOW_RATE: float = 0.6
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.3)

## By sheet number: [where, its tier, how far it has come in (0 to 1), how it goes (0: lying, 1: taken,
## 2: gone), seconds since it began to go, its item's id].
var _sheets: Dictionary = {}
var _clock: float = 0.0
## Where the "Blueprint kept" words are drawn (a child over the world).
var _words: Node2D = null
## The sheets done going this frame (reused: no allocation a frame).
var _done: Array[int] = []


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_words = Node2D.new()
	_words.name = "Words"
	_words.z_as_relative = false
	_words.z_index = WORDS_Z
	_words.draw.connect(_draw_words)
	add_child(_words)


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.blueprint_changed, _on_blueprint_changed)
		ViewLater.hear(events.blueprint_taken, _on_blueprint_taken)


## How many it draws that still lie there (for tests and the screenshots).
func lying() -> int:
	var found: int = 0
	for sheet: int in _sheets:
		if int((_sheets[sheet] as Array)[3]) == 0:
			found += 1
	return found


## How many it draws, going ones too (for tests).
func count() -> int:
	return _sheets.size()


## The tiers of those lying, in the order they came (for tests).
func tiers_lying() -> PackedInt32Array:
	var out := PackedInt32Array()
	for sheet: int in _sheets:
		var row: Array = _sheets[sheet]
		if int(row[3]) == 0:
			out.append(int(row[1]))
	return out


## The art of tier `tier` (clamped).
static func art_of(tier: int) -> Texture2D:
	return ART[LootTier.clamp_tier(tier)]


func _on_blueprint_changed(sheet: int, at: Vector2, id: StringName, tier: int, there: bool) -> void:
	if there:
		if _sheets.has(sheet) and int((_sheets[sheet] as Array)[3]) == 0:
			# Said again (a restore): it keeps how far it has come in.
			(_sheets[sheet] as Array)[0] = at
		else:
			_sheets[sheet] = [at, tier, 0.0, 0, 0.0, id]
	elif _sheets.has(sheet):
		var row: Array = _sheets[sheet]
		if int(row[3]) == 0:
			row[3] = 2
			row[4] = 0.0
	queue_redraw()


## A seat took the blueprint of `id`: heard after `blueprint_changed` said it gone (the same tick, in
## that order), its going sheet is marked taken, so it rises and says it is kept.
func _on_blueprint_taken(_player: int, id: StringName) -> void:
	for sheet: int in _sheets:
		var row: Array = _sheets[sheet]
		if int(row[3]) == 2 and StringName(row[5]) == id:
			row[3] = 1
			row[4] = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _sheets.is_empty():
		return
	_clock += delta
	_done.clear()
	for sheet: int in _sheets:
		var row: Array = _sheets[sheet]
		var going: int = int(row[3])
		if going == 0:
			row[2] = minf(float(row[2]) + delta / COME_SECONDS, 1.0)
			continue
		row[4] = float(row[4]) + delta
		if float(row[4]) >= (KEPT_SECONDS if going == 1 else GO_SECONDS):
			_done.append(sheet)
	for sheet: int in _done:
		_sheets.erase(sheet)
	queue_redraw()
	if _words != null:
		_words.queue_redraw()


func _draw() -> void:
	for sheet: int in _sheets:
		var row: Array = _sheets[sheet]
		var at: Vector2 = row[0] as Vector2
		var tier: int = int(row[1])
		var come: float = _ease_out(float(row[2]))
		var going: int = int(row[3])
		var since: float = float(row[4])
		var light: Color = LootTier.RAMPS[LootTier.clamp_tier(tier) * 3 + 2]
		var fade: float = 1.0
		var rise: float = 0.0
		if going == 1:
			var t: float = clampf(since / GO_SECONDS, 0.0, 1.0)
			fade = 1.0 - t
			rise = _ease_out(t) * GO_RISE
		elif going == 2:
			fade = 1.0 - clampf(since / GO_SECONDS, 0.0, 1.0)
		var breath: float = 0.75 + 0.25 * sin((_clock * GLOW_RATE + float(sheet) * 0.29) * TAU)
		# Its light on the floor, flattened.
		draw_set_transform(at, 0.0, Vector2(1.0, GLOW_FLAT))
		for radius: float in GLOW_RADII:
			draw_circle(Vector2.ZERO, radius * come, Color(light, GLOW_ALPHA * breath * fade))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(at + Vector2(-7.0, -0.5) * come, Vector2(14.0, 1.5) * come), Color(SHADOW, SHADOW.a * fade))
		# The sheet, floating and bobbing, risen out of its light as it came in.
		var bob: float = sin((_clock * BOB_RATE + float(sheet) * 0.37) * TAU) * BOB
		var middle: Vector2 = at + Vector2(0.0, -(FLOAT * come + bob * come + rise))
		var scale_now: float = (0.6 + 0.4 * come) / DETAIL
		draw_set_transform(middle, 0.0, Vector2(scale_now, scale_now))
		var art: Texture2D = art_of(tier)
		draw_texture_rect(art, Rect2(-MIDDLE, art.get_size()), false, Color(1.0, 1.0, 1.0, fade * minf(come * 2.0, 1.0)))
		draw_set_transform(Vector2.ZERO)


## "Blueprint kept" over each one taken, rising, in and out (on the words' child, over the world).
func _draw_words() -> void:
	for sheet: int in _sheets:
		var row: Array = _sheets[sheet]
		if int(row[3]) != 1:
			continue
		var t: float = clampf(float(row[4]) / KEPT_SECONDS, 0.0, 1.0)
		var words: float = minf(t * 6.0, 1.0) * clampf((1.0 - t) * 3.0, 0.0, 1.0)
		FolkSpeech.draw(_words, KEPT_TEXT, (row[0] as Vector2) + Vector2(0.0, -KEPT_OVER - _ease_out(t) * KEPT_RISE), words, FONT_SIZE)


## Eased out (0 to 1).
static func _ease_out(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u
