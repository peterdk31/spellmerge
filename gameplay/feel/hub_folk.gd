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
## - **Hailing** (docs/milestones/rescue-room.md, "The hub"): so a player sees where something new is, it hops in a ring of
##   light until a seat has come up to it this landing: while it waits at the coast, and at its place while something there
##   can be paid with the Runedust the hub plays by (`hub_meta_told`).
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
## (world pixels), and how long it takes to begin and to end.
const HAIL_SECONDS: float = 1.8
const HAIL_HOPS: float = 0.45
const HAIL_HIGH: float = 5.0
const HAIL_REACH: float = 42.0
const HAIL_EASE: float = 0.5

## Where a folk is in its walk.
enum Walk { WAITING, WALKING, AT_PLACE }

## By islet id: [folk (FolkBase), walk (Walk), its way (PackedVector2Array: wait, socket, landing,
## place), seconds along its way, seconds shown, its line now, seconds of its line, its facing now
## (1 right, -1 left: turned through its width over TURN_SECONDS, Smooth), the way it faces].
var _folk: Dictionary[StringName, Array] = {}
var _registry: RegistryScript = null
var _clock: float = 0.0
## The places with something to pay for with the Runedust at hand, and those (a place, or an islet's rune) a seat has come
## up to this landing.
var _payable: Dictionary[StringName, bool] = {}
var _met: Dictionary[StringName, bool] = {}
## By islet id: how much its folk hails now (0 to 1, eased).
var _hails: Dictionary[StringName, float] = {}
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
		queue_redraw()


## The hub plays by `meta` now: which folk's places have something it can pay for.
func _on_hub_meta_told(meta: RunMeta) -> void:
	_payable.clear()
	for folk: FolkBase in FolkBase.all_of(_registry):
		_payable[folk.place] = PlaceRow.rows_at(_registry, folk.place).any(func(row: PlaceRow) -> bool:
			var view: RowView = row.view(meta) if row.shown(meta) else null
			return view != null and view.enabled and view.price > 0)


## Whether the folk of `row`, its islet's id `islet`, has something to show nobody has come up to yet.
func is_hailing(islet: StringName) -> bool:
	if not _folk.has(islet):
		return false
	var row: Array = _folk[islet]
	if row[1] == Walk.WALKING:
		return false
	if row[1] == Walk.WAITING:
		return not _met.has(islet)
	var place: StringName = (row[0] as FolkBase).place
	return bool(_payable.get(place, false)) and not _met.has(place)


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
				_say(row, (row[0] as FolkBase).at_place)
		_hails[id] = move_toward(float(_hails.get(id, 0.0)), 1.0 if is_hailing(id) else 0.0, step / HAIL_EASE)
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
			_draw_hail(feet, hail)
			var round_at: float = fposmod(_clock, HAIL_SECONDS) / HAIL_SECONDS
			feet.y -= absf(sin(minf(round_at / HAIL_HOPS, 1.0) * TAU)) * HAIL_HIGH * hail
		var size: Vector2 = Vector2(folk.frame_size) * 0.5
		var frame: int = floori(_clock * folk.fps)
		var alpha: float = clampf(float(row[4]) / FADE_IN, 0.0, 1.0)
		var box := Rect2(Vector2(feet.x - floorf(size.x * 0.5), feet.y - size.y), size)
		var facing: float = float(row[7])
		if facing != 1.0:
			# Turning or turned: mirrored about its feet by its facing, through nothing to the other way.
			draw_set_transform(Vector2(feet.x * (1.0 - facing), 0.0), 0.0, Vector2(facing, 1.0))
			draw_texture_rect_region(folk.look, box, folk.frame_rect(frame), Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect_region(folk.look, box, folk.frame_rect(frame), Color(1, 1, 1, alpha))
		var line: String = row[5]
		if line != "":
			var said: float = row[6]
			var fade: float = clampf(minf(said, LINE_SECONDS - said) / LINE_FADE, 0.0, 1.0)
			FolkSpeech.draw(self, line, feet + Vector2(0.0, -LINE_OVER), fade, FONT_SIZE)


## The light a hailing folk stands in, and the ring that runs out from it once a round, `share` of it shown.
func _draw_hail(feet: Vector2, share: float) -> void:
	var at: float = fposmod(_clock, HAIL_SECONDS) / HAIL_SECONDS
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.45))
	for ring in range(4, 0, -1):
		draw_circle(Vector2.ZERO, HAIL_REACH * 0.2 * float(ring), Color(_spark, 0.15 * share))
	draw_arc(Vector2.ZERO, HAIL_REACH * (0.25 + 0.75 * at), 0.0, TAU, 40, Color(_spark, 0.9 * share * sin(at * PI)), 2.0)
	draw_set_transform(Vector2.ZERO)
