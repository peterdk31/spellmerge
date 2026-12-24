extends Node2D
## The Rune Hollows' shrines (meta progression MP5c, docs/milestones/meta-progression.md, "Where it
## comes from", 1): each shrine the Rewards area says stands somewhere (`rune_shrine_changed`) is drawn
## there: a pillar of old stone carved with runes on a stepped plinth, a crystal on its cap
## (`content/props/rune_shrine/shrine@2x.svg`, 2x detail, drawn at half size). While any seat's own pick
## still lies at it, its runes and crystal burn with Ice light (`shrine_lit@2x.svg` laid over it), a glow
## breathing on the floor round it and sparks rising off its crystal; once every pick there is taken it
## dims to a faint ember of that light, spent.
##
## Every change animates (docs/STYLE.md, "Smooth"): it rises out of the floor as it first stands, eased
## (`COME_SECONDS`), its light fades between lit and spent (`LIT_SECONDS`), and it sinks and fades as
## its world goes (`GO_SECONDS`). Said again after a restore, it keeps how far it had come and how lit it
## was. The art stays crisp; only the light is soft.
##
## Each is drawn on an item of its own (`PlaceItems`).
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads it.
## It allocates only as shrines come and go.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const PlaceItemsScript := preload("res://gameplay/feel/place_items.gd")
const ART: Texture2D = preload("res://content/props/rune_shrine/shrine@2x.svg")
const LIT_ART: Texture2D = preload("res://content/props/rune_shrine/shrine_lit@2x.svg")

## Under the bodies, as the items on the ground and a Spellmerger's stone.
const Z: int = 0
## Its art's detail: art pixels a world pixel.
const DETAIL: float = 2.0
## Where its art's foot is, in art pixels from its top-left (the middle of its plinth's base).
const FOOT: Vector2 = Vector2(32.0, 78.0)
## Where its crystal shines from, in art pixels from its top-left.
const CRYSTAL: Vector2 = Vector2(32.0, 8.0)
## How long it takes to rise in whole, to light or dim, and to go, in seconds.
const COME_SECONDS: float = 0.6
const LIT_SECONDS: float = 0.5
const GO_SECONDS: float = 0.45
## How far its light falls once spent (0 dark, 1 lit).
const SPENT: float = 0.18
## Its glow on the floor (an effect, so soft): rings of Ice light, flattened, breathing slowly.
const GLOW: Color = Color(0.31, 0.84, 0.86, 0.18)
const GLOW_RADII: PackedFloat32Array = [26.0, 19.0, 12.0]
const GLOW_FLAT: float = 0.4
const GLOW_RATE: float = 0.5
## Its crystal's halo (soft) and the sparks rising off it.
const HALO: Color = Color(0.77, 0.96, 0.95, 0.22)
const HALO_RADII: PackedFloat32Array = [9.0, 6.0, 3.5]
const SPARK: Color = Color("c4f6f2")
const SPARKS: int = 4
const SPARK_RISE: float = 14.0
const SPARK_RATE: float = 0.55
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.35)

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere).
var unseen: UnseenMaskScript = null
## Feel's view boxes, for its pass: what is far from every view is not drawn again.
var view_boxes: ViewBoxesScript:
	get:
		return _drawn.view_boxes
	set(value):
		_drawn.view_boxes = value
## An item of its own for each.
var _drawn := PlaceItemsScript.new(&"Shrines", _draw_shrine)
## By room: [where, how far it has risen (0 to 1), how lit it is (0 to 1), how lit it goes to, whether
## it goes].
var _shrines: Dictionary = {}
var _clock: float = 0.0
## The shrines gone this frame (reused: no allocation a frame).
var _gone: Array[int] = []


func _init() -> void:
	add_child(_drawn)


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.rune_shrine_changed, _on_rune_shrine_changed)


## How many shrines it draws, going ones too (for tests).
func count() -> int:
	return _shrines.size()


## How lit room `room`'s shrine is now and goes to, [now, target] (for tests; empty: none drawn).
func light_of(room: int) -> Array:
	if not _shrines.has(room):
		return []
	var row: Array = _shrines[room]
	return [float(row[2]), float(row[3])]


func _on_rune_shrine_changed(room: int, at: Vector2, waiting: int, shown: bool) -> void:
	var target: float = 1.0 if waiting != 0 else SPENT
	if shown:
		if _shrines.has(room) and not bool((_shrines[room] as Array)[4]):
			# Said again (a pick taken, a restore): it keeps how far it has risen and how lit it is.
			var row: Array = _shrines[room]
			row[0] = at
			row[3] = target
		else:
			_shrines[room] = [at, 0.0, target, target, false]
	elif _shrines.has(room):
		# Going: from how far it had risen.
		(_shrines[room] as Array)[4] = true
	_redraw()


func _process(delta: float) -> void:
	if _shrines.is_empty():
		return
	_clock += delta
	_gone.clear()
	for room: int in _shrines:
		var row: Array = _shrines[room]
		if bool(row[4]):
			row[1] = float(row[1]) - delta / GO_SECONDS
			if float(row[1]) <= 0.0:
				_gone.append(room)
		else:
			row[1] = minf(float(row[1]) + delta / COME_SECONDS, 1.0)
		row[2] = move_toward(float(row[2]), float(row[3]), delta / LIT_SECONDS)
	for room: int in _gone:
		_shrines.erase(room)
	_redraw()


func _redraw() -> void:
	_drawn.begin()
	for room: int in _shrines:
		_drawn.say(room, (_shrines[room] as Array)[0] as Vector2)
	_drawn.end()


## Room `room`'s shrine, on `on`.
func _draw_shrine(room: int, on: Node2D) -> void:
	if not _shrines.has(room):
		return
	var size: Vector2 = ART.get_size()
	var row: Array = _shrines[room]
	var at: Vector2 = row[0] as Vector2
	if unseen != null and unseen.hides(at.round()):
		return
	var come: float = float(row[1])
	var going: bool = bool(row[4])
	var lit: float = float(row[2])
	var risen: float = _ease_out(come)
	var alpha: float = come if going else minf(come * 3.0, 1.0)
	var breath: float = 0.75 + 0.25 * sin((_clock * GLOW_RATE + float(room) * 0.29) * TAU)
	# The glow on the floor, under it.
	on.draw_set_transform(at + Vector2(0.0, -2.0), 0.0, Vector2(1.0, GLOW_FLAT))
	for radius: float in GLOW_RADII:
		on.draw_circle(Vector2.ZERO, radius, Color(GLOW, GLOW.a * alpha * lit * breath))
	on.draw_set_transform(Vector2.ZERO)
	on.draw_rect(Rect2(at + Vector2(-14.0, -1.0), Vector2(28.0, 2.0)), Color(SHADOW, SHADOW.a * alpha))
	# Rising out of the floor (or sinking back): its top `shown` rows stand above the floor, the rest
	# still under it, clipped by whole art pixels.
	var shown: float = floorf(size.y * risen)
	if shown <= 0.0:
		return
	var region := Rect2(0.0, 0.0, size.x, shown)
	var place := Rect2(Vector2(-FOOT.x, size.y - FOOT.y - shown), Vector2(size.x, shown))
	on.draw_set_transform(at, 0.0, Vector2(1.0 / DETAIL, 1.0 / DETAIL))
	on.draw_texture_rect_region(ART, place, region, Color(1.0, 1.0, 1.0, alpha))
	if lit > 0.0:
		on.draw_texture_rect_region(LIT_ART, place, region, Color(1.0, 1.0, 1.0, alpha * lit))
	on.draw_set_transform(Vector2.ZERO)
	if lit <= 0.0 or come < 1.0:
		return
	# Its crystal's halo and the sparks rising off it.
	var crystal: Vector2 = at + (CRYSTAL - FOOT) / DETAIL
	for radius: float in HALO_RADII:
		on.draw_circle(crystal, radius, Color(HALO, HALO.a * lit * breath))
	for i in SPARKS:
		var phase: float = fmod(_clock * SPARK_RATE + float(i) / float(SPARKS) + float(room) * 0.17, 1.0)
		var side: float = sin((phase * 2.0 + float(i) * 0.7) * PI) * 3.0
		var spark_at: Vector2 = (crystal + Vector2(side, -phase * SPARK_RISE)).round()
		on.draw_rect(Rect2(spark_at, Vector2.ONE), Color(SPARK, lit * (1.0 - phase)))


## Eased out (0 to 1, ending at 1 with no overshoot: a stone rises, it never bounces).
static func _ease_out(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u
