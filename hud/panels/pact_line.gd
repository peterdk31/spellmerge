extends Control
## The circle's line (meta progression MP13, docs/milestones/meta-progression.md, "Pacts"; node
## Root/PactLine, made by `panels.gd`): which pacts the run from the circle takes, said at the hub's
## teleporter stone ("Pacts: Thin Veil, Lean Purse"), since stepping into the circle is each player's
## consent (the owner's answer 12, the door rule). Shown while the stone stands (`start_stone_placed`)
## and any pact is on (`pacts_changed`, Progression's: the hub's meta's pacts on, their names the
## registry's `PactBase`s), under the stone's top edge, in a glass plate with the pact stone's word in
## gold; none once the party rises or departs.
## Smooth (docs/STYLE.md): it fades in and out over FADE_SECONDS, never pops, on real time, and keeps
## its last words while fading out; new words while it shows cross over through a fade out and in. Display only: it reads no input, sends nothing and never touches
## the simulation.
##
##     line.bind(events, registry)
##     line.step(delta, to_screen, views, layer)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

## The words before the pacts' names.
const LEAD: String = "Pacts:"
## How long it takes to fade fully in or out, in seconds.
const FADE_SECONDS: float = 0.25
## Its padding around the words, and how far under the stone's top middle its top stands (layout px).
const PAD := Vector2(5.0, 3.0)
const DROP: float = 6.0
## The gap between the lead and the names.
const GAP: float = 4.0
const ROLE: UiText.Role = UiText.Role.BODY

## The registry the pacts' names are read from (anything that answers `get_resource(folder, id)`).
var _registry: Object = null
## The words now (empty: no pact on) and the words drawn (kept while it fades out).
var _names: String = ""
var _drawn: String = ""
## Whether the stone stands and where (room pixels: the top middle of its area).
var _stands: bool = false
var _at: Vector2 = Vector2.ZERO
## True while the party rises or departs (the run begun): no line then.
var _rising: bool = false
var _departing: bool = false
## How far it is faded in (0 hidden, 1 full).
var _shown: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Hear `events`; read the pacts' names from `registry` (null: the "Registry" autoload).
func bind(events: EventsScript, registry: Object = null) -> void:
	_registry = registry if registry != null else get_node_or_null(^"/root/Registry")
	if events != null:
		ViewLater.hear(events.pacts_changed, _on_pacts_changed)
		ViewLater.hear(events.start_stone_placed, _on_start_stone_placed)
		ViewLater.hear(events.party_rising, _on_party_rising)
		ViewLater.hear(events.run_departure_changed, _on_run_departure_changed)


## The words it says now ("" with no pact on; for tests): the lead and the names.
func words() -> String:
	return "%s %s" % [LEAD, _names] if _names != "" else ""


## How far it is faded in, 0 to 1 (for tests).
func shown() -> float:
	return _shown


## True while it is wanted: a pact on, the stone standing, the party not rising or departing.
func wants() -> bool:
	return _names != "" and _stands and not _rising and not _departing


## The pacts' names, in their stone's order, joined ("Thin Veil, Lean Purse"); an id the registry has
## no pact of is said in words.
static func names_of(ids: Array[StringName], registry: Object) -> String:
	var pacts: Array[PactBase] = []
	var unknown: PackedStringArray = PackedStringArray()
	for id: StringName in ids:
		var pact: PactBase = registry.call(&"get_resource", PactBase.FOLDER, id) as PactBase if registry != null else null
		if pact != null:
			pacts.append(pact)
		else:
			unknown.append(String(id).capitalize())
	pacts.sort_custom(func(a: PactBase, b: PactBase) -> bool: return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	var out: PackedStringArray = PackedStringArray()
	for pact: PactBase in pacts:
		out.append(pact.shown_name())
	out.append_array(unknown)
	return ", ".join(out)


## A frame: `to_screen` turns room pixels into this layer's (the camera now). While the screen is
## split (`views`) it stands where the first view showing the stone shows it (`layer`: the screen's
## pixels into this layer's), hidden while none does. Real time for the fade.
func step(delta: float, to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	var fade: float = delta / FADE_SECONDS if FADE_SECONDS > 0.0 else 1.0
	# New words while old ones show: the old fade out first, then the new fade in (never a jump).
	var swapping: bool = wants() and _drawn != _names and _drawn != ""
	if wants() and _drawn != _names and (_drawn == "" or _shown <= 0.0):
		_drawn = _names
		_fit()
		swapping = false
	_shown = clampf(_shown + (fade if wants() and not swapping else -fade), 0.0, 1.0)
	modulate.a = _shown
	visible = _shown > 0.0 and _drawn != ""
	if not visible:
		return
	var place: Vector2 = to_screen * _at
	if views != null and views.is_split():
		var view: int = views.view_showing(_at)
		if view < 0:
			visible = false
			return
		place = layer * (views.to_screen[view] * _at)
	position = Vector2(roundf(place.x - size.x * 0.5), roundf(place.y + DROP))


## Its size for the words drawn.
func _fit() -> void:
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var lead: float = font.get_string_size(LEAD, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var names: float = font.get_string_size(_drawn, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	size = Vector2(ceilf(lead + GAP + names + PAD.x * 2.0), ceilf(font.get_height(text_size) + PAD.y * 2.0))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _drawn != "":
		_fit()


func _draw() -> void:
	if _drawn == "":
		return
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU, 0, HudArt.GOLD, size.x)
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var base := Vector2(PAD.x, PAD.y + font.get_ascent(text_size)).round()
	draw_string(font, base, LEAD, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.GOLD)
	var lead: float = font.get_string_size(LEAD, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	draw_string(font, base + Vector2(roundf(lead + GAP), 0.0), _drawn, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.TEXT)


func _on_pacts_changed(pacts: Array[StringName]) -> void:
	_names = names_of(pacts, _registry)


func _on_start_stone_placed(standing: bool, at: Vector2) -> void:
	_stands = standing
	if standing:
		# Kept as the hub is left, so a line fading out stays where it was.
		_at = at


func _on_party_rising(rising: bool) -> void:
	_rising = rising


func _on_run_departure_changed(departing: bool) -> void:
	_departing = departing
