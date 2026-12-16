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

## Where a folk is in its walk.
enum Walk { WAITING, WALKING, AT_PLACE }

## By islet id: [folk (FolkBase), walk (Walk), its way (PackedVector2Array: wait, socket, landing,
## place), seconds along its way, seconds shown, its line now, seconds of its line, its facing now
## (1 right, -1 left: turned through its width over TURN_SECONDS, Smooth), the way it faces].
var _folk: Dictionary[StringName, Array] = {}
var _registry: RegistryScript = null
var _clock: float = 0.0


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
		queue_redraw()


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
		row[7] = move_toward(float(row[7]), float(row[8]), step * 2.0 / TURN_SECONDS)
	queue_redraw()


func _draw() -> void:
	for id: StringName in _folk:
		var row: Array = _folk[id]
		var folk: FolkBase = row[0]
		var feet: Vector2 = feet_of(row)
		if row[1] == Walk.WALKING:
			feet.y -= floorf(absf(sin(float(row[3]) * STEPS * PI)) * BOB * 2.0) * 0.5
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
