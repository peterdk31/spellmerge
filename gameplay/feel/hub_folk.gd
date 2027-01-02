extends Node2D
## The hub's folk, drawn (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and
## islets"): each folk rescued, from what the hub's layout tells of its islet (`islet_shown`, Flow's).
##
## - **Waiting at the coast** (its islet READY): it stands beside the dark rune at its islet's coast
##   socket, on the island's side, idling; a seat beside the rune (`place_near_changed` naming the
##   islet's place) hears its waiting line over it.
## - **Walking to its place** (its islet seen RISING, then UP: the raising played here): it waits while
##   the islet climbs and the bridge lights, then walks from the coast over the bridge to its landing and
##   on to its place (`IsletBase.place_at`), `WALK_SPEED` pixels a second, turned the way it goes, a
##   step's bob as it walks; there it says its line at its place.
## - **At its place** (its islet UP at the landing, or after its walk): it stands at its place, idling.
## - **Hailing** (docs/milestones/rescue-room.md, "The hub"): so a player sees where something new is, it waves and hops in
##   a shaft of light: while it waits at the coast, until a seat has come up to it this landing; and at its place, until
##   the save has bought something there (`PlaceRow.is_unused`, by the meta the hub plays by, `hub_meta_told`), so once a
##   save and never at a place that sells nothing (the Archivist's).
##
## Which folk is whose: the registry's `FolkBase` whose `islet` is the islet told (`FolkBase.of_islet`);
## where its islet stands: the registry's `IsletBase` (its socket, bridge, landing and place), so a new
## folk and islet are their folders only. **Smooth** (docs/STYLE.md): it walks by sub-pixels, its lines
## fade in and out, and it is faded in where it first stands. View only: the view's clock for its walk
## and idle; nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Among the bodies' layer, over the islets' grounds and the bridges.
const Z: int = 1
## The registry folder of the islets.
const ISLET_FOLDER: StringName = &"islets"
## Where it waits from its socket: back toward the island, and aside of the rune (world pixels).
const WAIT_BACK: float = 18.0
const WAIT_ASIDE: float = 22.0
## Its walk: pixels a second, its bob's height and its steps a second.
const WALK_SPEED: float = 36.0
const BOB: float = 1.0
const STEPS: float = 4.0
## Its lines: how long one stays (seconds), its fade (seconds), its words' size and height over its feet.
const LINE_SECONDS: float = 3.5
const LINE_FADE: float = 0.15
const FONT_SIZE: int = 8
const LINE_OVER: float = 56.0
## How long it takes to be faded in where it first stands (seconds).
const FADE_IN: float = 0.3
## How long it takes to turn round (its width through nothing to the other way: Smooth).
const TURN_SECONDS: float = 0.2

## Its hail: how long one round is (seconds) and how much of it it hops for, how high, how far its ring of light runs out
## and how high its shaft of light stands (world pixels), and how long it takes to begin and to end. Once a round it waves:
## its beats a second, and how often to and fro.
const HAIL_SECONDS: float = 2.4
const WAVE_FPS: float = 9.0
const WAVE_LOOPS: int = 3
const SHAFT_HIGH: float = 190.0
const SHAFT_WIDE: float = 30.0
const MOTES: int = 9
const HAIL_HOPS: float = 0.34
const HAIL_HIGH: float = 5.0
const HAIL_REACH: float = 64.0
const HAIL_EASE: float = 0.5

## Where a folk is in its walk.
enum Walk { WAITING, WALKING, AT_PLACE }

## By islet id: [folk (FolkBase), walk (Walk), its way (PackedVector2Array: wait, socket, landing,
## place), seconds along its way, seconds shown, its line now, seconds of its line, its facing now
## (1 right, -1 left: turned through its width over TURN_SECONDS, Smooth), the way it faces].
var _folk: Dictionary[StringName, Array] = {}
var _registry: RegistryScript = null
var _clock: float = 0.0
## The hub's meta as last told, the places (of the folk at theirs) that sell something and never sold this save anything,
## and the islets' runes a seat has come up to this landing.
var _meta: RunMeta = null
var _unused: Dictionary[StringName, bool] = {}
var _met: Dictionary[StringName, bool] = {}
## By islet id: how much its folk hails now (0 to 1, eased), and how long its wave has gone on (seconds; not there: it
## stands). A wave begun is waved out.
var _hails: Dictionary[StringName, float] = {}
var _waves: Dictionary[StringName, float] = {}
var _calling: Dictionary[StringName, Vector2] = {}
var _spark: Color = Palette.shades_of(&"spark")[2]


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(registry: RegistryScript) -> void:
	_registry = registry


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.islet_shown, _on_islet_shown)
		ViewLater.hear(events.guide_placed, _on_guide_placed)
		ViewLater.hear(events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(events.hub_meta_told, _on_hub_meta_told)


## The folk drawn now, by id: [walk, where its feet are] (for tests and the screenshots).
func shown() -> Dictionary:
	var out: Dictionary = {}
	for islet: StringName in _folk:
		var row: Array = _folk[islet]
		out[(row[0] as FolkBase).id] = [row[1], feet_of(row)]
	return out


## The hub left (no guide): nothing of its folk is drawn any more.
func _on_guide_placed(actor: int, _at: Vector2, _lines: GuideLines) -> void:
	if actor == ActorsScript.NONE:
		_folk.clear()
		_met.clear()
		_hails.clear()
		_waves.clear()
		queue_redraw()


## The hub plays by `meta` now (told in a run too, where no folk stands and nothing is asked).
func _on_hub_meta_told(meta: RunMeta) -> void:
	_meta = meta
	for islet: StringName in _folk:
		if _folk[islet][1] == Walk.AT_PLACE:
			_ask_place(_folk[islet][0])


## Whether anything was ever bought at the place of `folk`, who stands there now.
func _ask_place(folk: FolkBase) -> void:
	_unused[folk.place] = _meta != null and PlaceRow.is_unused(_registry, folk.place, folk.sells, _meta)


## Whether the folk of `row`, its islet's id `islet`, has something to show nobody has come for yet.
func is_hailing(islet: StringName) -> bool:
	if not _folk.has(islet):
		return false
	var row: Array = _folk[islet]
	if row[1] == Walk.WALKING:
		return false
	if row[1] == Walk.WAITING:
		return not _met.has(islet)
	return bool(_unused.get((row[0] as FolkBase).place, false))


## Where each folk that hails stands, its middle (world pixels), by its islet's id: one table, filled anew each time.
func calling() -> Dictionary[StringName, Vector2]:
	_calling.clear()
	for islet: StringName in _folk:
		if is_hailing(islet):
			_calling[islet] = feet_of(_folk[islet]) - Vector2(0.0, (_folk[islet][0] as FolkBase).frame_size.y * 0.25)
	return _calling


## The folk of `islet` (drawn now), and the picture of it that is: [its strip, the frame's rectangle].
func folk_of(islet: StringName) -> FolkBase:
	return _folk[islet][0]


func picture_of(islet: StringName) -> Array:
	var folk: FolkBase = folk_of(islet)
	if _waves.has(islet):
		var waved: Rect2 = folk.wave_rect(floori(_waves[islet] * WAVE_FPS), WAVE_LOOPS)
		if waved.has_area():
			return [folk.wave, waved]
	return [folk.look, folk.frame_rect(floori(_clock * folk.fps))]


## How far into a round of its hail the folk of `islet` is (0 to 1).
func wave_share(islet: StringName) -> float:
	return float(_waves.get(islet, 0.0)) / HAIL_SECONDS


func _on_islet_shown(id: StringName, stage: int, _ticks: int, socket: Vector2, facing: int, _bridge: Rect2, _area: Rect2) -> void:
	if stage == IsletBase.Stage.HIDDEN:
		_folk.erase(id)
		queue_redraw()
		return
	var islet: IsletBase = _registry.get_resource(ISLET_FOLDER, id) as IsletBase if _registry != null else null
	var folk: FolkBase = FolkBase.of_islet(FolkBase.all_of(_registry), id)
	if islet == null or folk == null or folk.look == null:
		return
	var way: PackedVector2Array = way_of(islet, socket, facing)
	if not _folk.has(id):
		var first: Walk = Walk.AT_PLACE if stage == IsletBase.Stage.UP else Walk.WAITING
		_folk[id] = [folk, first, way, 0.0, 0.0, "", 0.0, 1.0, 1.0]
		if first == Walk.AT_PLACE:
			_ask_place(folk)
		queue_redraw()
		return
	var row: Array = _folk[id]
	row[2] = way
	# Seen waiting (or rising), then up: its bridge is lit, so it walks to its place.
	if stage == IsletBase.Stage.UP and row[1] == Walk.WAITING:
		row[1] = Walk.WALKING
		row[3] = 0.0
		row[5] = ""
		row[6] = 0.0
	queue_redraw()


## A seat came near a place (or left one): beside a waiting folk's rune, it says its waiting line.
func _on_place_near_changed(_player: int, place: StringName, _at: Vector2) -> void:
	_met[place] = true
	if not _folk.has(place):
		return
	var row: Array = _folk[place]
	if row[1] == Walk.WAITING:
		_say(row, (row[0] as FolkBase).waiting)


## Its way from where it waits to its place (world pixels): where it waits, its socket, its islet's
## landing, its place.
static func way_of(islet: IsletBase, socket: Vector2, facing: int) -> PackedVector2Array:
	var out_way: Vector2 = RoomSocket.way(facing)
	var aside := Vector2(-out_way.y, out_way.x)
	var origin: Vector2 = CoastSocket.islet_origin(socket, facing, islet.bridge, islet.landing)
	return PackedVector2Array([
		socket - out_way * WAIT_BACK + aside * WAIT_ASIDE,
		socket,
		origin + islet.landing,
		origin + islet.place_at,
	])


## Where a row's feet are now: along its way by its seconds walked.
static func feet_of(row: Array) -> Vector2:
	var way: PackedVector2Array = row[2]
	match int(row[1]):
		Walk.WAITING:
			return way[0]
		Walk.AT_PLACE:
			return way[way.size() - 1]
	var left: float = float(row[3]) * WALK_SPEED
	for i in range(1, way.size()):
		var step: float = way[i - 1].distance_to(way[i])
		if left <= step:
			return way[i - 1].lerp(way[i], left / step if step > 0.0 else 1.0)
		left -= step
	return way[way.size() - 1]


## The length of a way (world pixels).
static func length_of(way: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(1, way.size()):
		total += way[i - 1].distance_to(way[i])
	return total


func _say(row: Array, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	var at: int = lines.find(String(row[5]))
	row[5] = lines[(at + 1) % lines.size()]
	row[6] = 0.0


func _process(delta: float) -> void:
	if _folk.is_empty():
		return
	var step: float = minf(delta, 0.1)
	_clock += step
	for id: StringName in _folk:
		var row: Array = _folk[id]
		row[4] = float(row[4]) + step
		if String(row[5]) != "":
			row[6] = float(row[6]) + step
			if float(row[6]) > LINE_SECONDS:
				row[5] = ""
		if row[1] == Walk.WALKING:
			var before: Vector2 = feet_of(row)
			row[3] = float(row[3]) + step
			var now: Vector2 = feet_of(row)
			if absf(now.x - before.x) > 0.01:
				row[8] = -1.0 if now.x < before.x else 1.0
			if float(row[3]) * WALK_SPEED >= length_of(row[2]):
				row[1] = Walk.AT_PLACE
				row[8] = 1.0
				_ask_place(row[0])
				_say(row, (row[0] as FolkBase).at_place)
		var hails: bool = is_hailing(id)
		_hails[id] = move_toward(float(_hails.get(id, 0.0)), 1.0 if hails else 0.0, step / HAIL_EASE)
		if _waves.has(id):
			_waves[id] += step
			if _waves[id] >= HAIL_SECONDS and not hails:
				_waves.erase(id)
			elif _waves[id] >= HAIL_SECONDS:
				_waves[id] -= HAIL_SECONDS
		elif hails:
			_waves[id] = 0.0
		row[7] = move_toward(float(row[7]), float(row[8]), step * 2.0 / TURN_SECONDS)
	queue_redraw()


func _draw() -> void:
	for id: StringName in _folk:
		var row: Array = _folk[id]
		var folk: FolkBase = row[0]
		var feet: Vector2 = feet_of(row)
		if row[1] == Walk.WALKING:
			feet.y -= floorf(absf(sin(float(row[3]) * STEPS * PI)) * BOB * 2.0) * 0.5
		var hail: float = _hails.get(id, 0.0)
		if hail > 0.0:
			_draw_hail(feet, hail, wave_share(id))
		if _waves.has(id):
			feet.y -= absf(sin(minf(_waves[id] / HAIL_SECONDS / HAIL_HOPS, 1.0) * TAU)) * HAIL_HIGH
		var size: Vector2 = Vector2(folk.frame_size) * 0.5
		var picture: Array = picture_of(id)
		var alpha: float = clampf(float(row[4]) / FADE_IN, 0.0, 1.0)
		var box := Rect2(Vector2(feet.x - floorf(size.x * 0.5), feet.y - size.y), size)
		var facing: float = float(row[7])
		if facing != 1.0:
			# Turning or turned: mirrored about its feet by its facing, through nothing to the other way.
			draw_set_transform(Vector2(feet.x * (1.0 - facing), 0.0), 0.0, Vector2(facing, 1.0))
			draw_texture_rect_region(picture[0], box, picture[1], Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect_region(picture[0], box, picture[1], Color(1, 1, 1, alpha))
		var line: String = row[5]
		if line != "":
			var said: float = row[6]
			var fade: float = clampf(minf(said, LINE_SECONDS - said) / LINE_FADE, 0.0, 1.0)
			FolkSpeech.draw(self, line, feet + Vector2(0.0, -LINE_OVER), fade, FONT_SIZE)


## The light a hailing folk stands in, `share` of it shown, `at` of its round (0 to 1) gone: a pool on the ground a ring runs out of, a shaft over it that
## breathes, and motes that rise in it.
func _draw_hail(feet: Vector2, share: float, at: float) -> void:
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.45))
	for ring in range(4, 0, -1):
		draw_circle(Vector2.ZERO, HAIL_REACH * 0.2 * float(ring), Color(_spark, 0.13 * share))
	draw_arc(Vector2.ZERO, HAIL_REACH * (0.25 + 0.75 * at), 0.0, TAU, 40, Color(_spark, 0.9 * share * sin(at * PI)), 2.0)
	draw_set_transform(Vector2.ZERO)
	var lit: float = share * (0.85 + 0.15 * sin(at * TAU))
	for wide: float in [1.0, 0.62, 0.3] as Array[float]:
		var half: float = SHAFT_WIDE * wide
		var foot := Color(_spark, 0.16 * lit)
		var none := Color(_spark, 0.0)
		var high := Vector2(0.0, -SHAFT_HIGH)
		# Each half from its bright middle to nothing at its side, so it has no edge.
		for side: float in [-1.0, 1.0] as Array[float]:
			draw_polygon([feet, feet + Vector2(half * side, 0.0), feet + high + Vector2(half * side, 0.0), feet + high], [foot, none, none, none])
	for mote in MOTES:
		var up: float = fposmod(_clock * 0.3 + float(mote) * 0.618, 1.0)
		var aside: float = (fposmod(float(mote) * 0.381, 1.0) - 0.5) * SHAFT_WIDE * 1.2 + sin(_clock * 1.7 + float(mote)) * 2.0
		draw_rect(Rect2(feet + Vector2(aside, -up * SHAFT_HIGH * 0.6), Vector2(1.0, 1.0)), Color(_spark, sin(up * PI) * share))
