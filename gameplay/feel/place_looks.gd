extends Node2D
## The looks of the islets' places (meta progression MP9, docs/milestones/meta-progression.md, "Hub folk
## and islets": "On each islet a rescued folk keeps a place: the blueprint table, ..."): each place a
## source of rows gives a look to (`PlaceRows.look`: the blueprint table's, content/meta/blueprint_table)
## is drawn where its place stands on its islet (`IsletBase.place_at`, from the islet's coast socket as
## the hub's layout tells it, `islet_shown`) once the islet is up, faded in as its folk walks to it; and
## an act done at it (`place_act_done` with no refusal: a blueprint built) lights it, a ring of Mana
## light rising off it and fading (`BUILT_SECONDS`). Nothing pops in or out (docs/STYLE.md, "Smooth").
##
## Which look is whose: the registry's `PlaceRows` naming the islet's `place`, so a new place's look is
## its data file. A child of Feel, in world space. View only, on real time: nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Among the bodies' layer, as the folk.
const Z: int = 1
## The registry folder of the islets.
const ISLET_FOLDER: StringName = &"islets"
## Its art's detail: art pixels a world pixel.
const DETAIL: float = 2.0
## How long it takes to fade in once its islet is up (seconds).
const FADE_IN: float = 0.6
## An act done there: how long its light lasts (seconds), and its rings' rise and size (pixels).
const BUILT_SECONDS: float = 0.9
const BUILT_RISE: float = 18.0
const BUILT_RADIUS: float = 20.0
const LIGHT: Color = Color("6f86f0")
const SPARK: Color = Color("c4f6f2")

## By place id: [look (Texture2D), its foot (art pixels), where its foot stands (world pixels), seconds
## shown, seconds since an act was done there (-1: none)].
var _looks: Dictionary[StringName, Array] = {}
var _registry: RegistryScript = null


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(registry: RegistryScript) -> void:
	_registry = registry


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.islet_shown, _on_islet_shown)
		ViewLater.hear(events.guide_placed, _on_guide_placed)
		ViewLater.hear(events.place_act_done, _on_place_act_done)


## The places drawn now, by id: where each look's foot stands (for tests and the screenshots).
func shown() -> Dictionary:
	var out: Dictionary = {}
	for place: StringName in _looks:
		out[place] = (_looks[place] as Array)[2]
	return out


## The source of rows at `place` with a look in `registry`, or null.
static func source_of(registry: Object, place: StringName) -> PlaceRows:
	if registry == null or place == &"":
		return null
	for folder: StringName in registry.call(&"get_folders"):
		for resource: Resource in registry.call(&"get_all", folder):
			var source := resource as PlaceRows
			if source != null and source.place == place and source.look != null:
				return source
	return null


## The hub left (no guide): nothing is drawn any more.
func _on_guide_placed(actor: int, _at: Vector2, _lines: GuideLines) -> void:
	if actor == ActorsScript.NONE:
		_looks.clear()
		queue_redraw()


func _on_islet_shown(id: StringName, stage: int, _ticks: int, socket: Vector2, facing: int, _bridge: Rect2, _area: Rect2) -> void:
	var islet: IsletBase = _registry.get_resource(ISLET_FOLDER, id) as IsletBase if _registry != null else null
	if islet == null or islet.place == &"":
		return
	if stage != IsletBase.Stage.UP:
		_looks.erase(islet.place)
		queue_redraw()
		return
	var source: PlaceRows = source_of(_registry, islet.place)
	if source == null:
		return
	var origin: Vector2 = CoastSocket.islet_origin(socket, facing, islet.bridge, islet.landing)
	var foot: Vector2 = origin + islet.place_at + source.look_at
	if _looks.has(islet.place):
		(_looks[islet.place] as Array)[2] = foot
	else:
		_looks[islet.place] = [source.look, source.look_foot, foot, 0.0, -1.0]
	queue_redraw()


## An act at a place was done (no refusal): its look lights.
func _on_place_act_done(_player: int, place: StringName, _row: StringName, why: String) -> void:
	if why == "" and _looks.has(place):
		(_looks[place] as Array)[4] = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	if _looks.is_empty():
		return
	var step: float = minf(delta, 0.1)
	for place: StringName in _looks:
		var row: Array = _looks[place]
		row[3] = float(row[3]) + step
		if float(row[4]) >= 0.0:
			row[4] = float(row[4]) + step
			if float(row[4]) > BUILT_SECONDS:
				row[4] = -1.0
	queue_redraw()


func _draw() -> void:
	for place: StringName in _looks:
		var row: Array = _looks[place]
		var look: Texture2D = row[0]
		var foot: Vector2 = row[2]
		var alpha: float = clampf(float(row[3]) / FADE_IN, 0.0, 1.0)
		draw_set_transform(foot, 0.0, Vector2.ONE / DETAIL)
		draw_texture_rect(look, Rect2(-(row[1] as Vector2), look.get_size()), false, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform(Vector2.ZERO)
		var since: float = float(row[4])
		if since >= 0.0:
			# A ring of Mana light rising off its top, widening and fading; sparks with it.
			var t: float = since / BUILT_SECONDS
			var top: Vector2 = foot + Vector2(0.0, -(row[1] as Vector2).y / DETAIL * 0.6 - t * BUILT_RISE)
			var fade: float = 1.0 - t
			draw_set_transform(top, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, BUILT_RADIUS * (0.4 + 0.6 * t), 0.0, TAU, 24, Color(LIGHT, 0.7 * fade), 1.0)
			draw_circle(Vector2.ZERO, BUILT_RADIUS * 0.5 * (1.0 - t * 0.5), Color(LIGHT, 0.18 * fade))
			draw_set_transform(Vector2.ZERO)
			for i in 6:
				var angle: float = TAU * float(i) / 6.0 + t
				var spark: Vector2 = top + Vector2(cos(angle), sin(angle) * 0.45) * BUILT_RADIUS * (0.3 + 0.7 * t) + Vector2(0.0, -t * 6.0)
				draw_rect(Rect2(spark.round(), Vector2.ONE), Color(SPARK, fade))
