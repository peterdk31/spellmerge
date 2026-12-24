extends Control
## The run switch's sign (chamber runs CH1c, docs/milestones/chamber-runs.md, the owner's answer 4;
## node Root/RunSwitchSign, made by `panels.gd`; for the trial, deleted after it): over the hub's run
## switch (`run_switch_changed`), which run the rune circle starts ("Next run: The Crypt") and what a
## hit on the stone changes it to ("Hit the stone for Chambers"), by their `shown_name`, in a glass
## plate. None once the party rises or departs.
## Smooth (docs/STYLE.md): it fades in and out over FADE_SECONDS on real time and keeps its last words
## while fading out; new words cross over through a fade of the words, the plate easing to their width.
## Display only: it reads no input, sends nothing and never touches the simulation.
##
##     sign.bind(events, registry)
##     sign.step(delta, to_screen, views, layer)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const RUNS: StringName = &"runs"
const LEAD: String = "Next run:"
const HINT: String = "Hit the stone for %s"
## How long it takes to fade fully in or out, and its words half of a change, in seconds.
const FADE_SECONDS: float = 0.25
const WORDS_SECONDS: float = 0.15
## Its padding, the gap between the lead and the name, and how far over the stone's top its foot
## stands (layout px).
const PAD := Vector2(5.0, 3.0)
const GAP: float = 4.0
const RISE: float = 5.0
const ROLE: UiText.Role = UiText.Role.BODY

## The registry the runs' names are read from (anything that answers `get_resource(folder, id)`).
var _registry: Object = null
## The words now (the run's name, the hint), and those drawn (the last ones, until they faded out).
var _name: String = ""
var _hint: String = ""
var _drawn_name: String = ""
var _drawn_hint: String = ""
## Whether the switch stands and where (room pixels: its stone's top middle).
var _stands: bool = false
var _at: Vector2 = Vector2.ZERO
## True while the party rises or departs (the run begun): no sign then.
var _rising: bool = false
var _departing: bool = false
## How far it is faded in, and its words (0 hidden, 1 full); its width now.
var _shown: float = 0.0
var _words: float = 0.0
var _width: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Hear `events`; read the runs' names from `registry` (null: the "Registry" autoload).
func bind(events: EventsScript, registry: Object = null) -> void:
	_registry = registry if registry != null else get_node_or_null(^"/root/Registry")
	if events != null:
		ViewLater.hear(events.run_switch_changed, _on_run_switch_changed)
		ViewLater.hear(events.party_rising, _on_party_rising)
		ViewLater.hear(events.run_departure_changed, _on_run_departure_changed)


## The words it says now, a line a row (for tests).
func words() -> String:
	return "%s %s\n%s" % [LEAD, _name, _hint] if _name != "" else ""


## The words drawn now (the last ones until they faded out; for tests).
func drawn_words() -> String:
	return "%s %s\n%s" % [LEAD, _drawn_name, _drawn_hint] if _drawn_name != "" else ""


## How far it is faded in, 0 to 1 (for tests).
func shown() -> float:
	return _shown


## True while it is wanted: the switch standing, the party not rising or departing.
func wants() -> bool:
	return _stands and _name != "" and not _rising and not _departing


## A frame: `to_screen` turns room pixels into this layer's (the camera now). While the screen is
## split (`views`) it stands where the first view showing the switch shows it (`layer`: the screen's
## pixels into this layer's), hidden while none does. Real time for the fades.
func step(delta: float, to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	var want: bool = wants()
	_shown = move_toward(_shown, 1.0 if want else 0.0, delta / FADE_SECONDS)
	visible = _shown > 0.0
	if not visible:
		_drawn_name = ""
		_words = 0.0
		return
	var stale: bool = want and (_drawn_name != _name or _drawn_hint != _hint)
	if stale and (_words <= 0.0 or _drawn_name == ""):
		var first: bool = _drawn_name == ""
		_drawn_name = _name
		_drawn_hint = _hint
		stale = false
		if first:
			# Nothing was shown: the plate comes in at its words' width, faded as a whole.
			_width = _wanted_width()
			_words = 1.0
	_words = move_toward(_words, 0.0 if stale else 1.0, delta / WORDS_SECONDS)
	_width = lerpf(_width, _wanted_width(), 1.0 - exp(-delta * 18.0))
	modulate.a = _shown
	var font: Font = UiText.font()
	size = Vector2(ceilf(_width), ceilf(font.get_height(UiText.size_of(ROLE)) * 2.0 + PAD.y * 2.0))
	queue_redraw()
	var place: Vector2 = to_screen * _at
	if views != null and views.is_split():
		var view: int = views.view_showing(_at)
		if view < 0:
			visible = false
			return
		place = layer * (views.to_screen[view] * _at)
	position = Vector2(roundf(place.x - size.x * 0.5), roundf(place.y - RISE - size.y))


## The width the words drawn want.
func _wanted_width() -> float:
	return maxf(_width_of(LEAD) + GAP + _width_of(_drawn_name), _width_of(_drawn_hint)) + PAD.x * 2.0


func _width_of(text: String) -> float:
	return UiText.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(ROLE)).x


func _draw() -> void:
	if _drawn_name == "":
		return
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU, 0, HudArt.GOLD, size.x)
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var lead: float = _width_of(LEAD)
	var left: float = roundf((size.x - lead - GAP - _width_of(_drawn_name)) * 0.5)
	var base: float = roundf(PAD.y + font.get_ascent(text_size))
	draw_string(font, Vector2(left, base), LEAD, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.GOLD)
	draw_string(font, Vector2(left + roundf(lead + GAP), base), _drawn_name, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, _faded(HudArt.TEXT))
	var under: float = roundf((size.x - _width_of(_drawn_hint)) * 0.5)
	draw_string(font, Vector2(under, base + roundf(font.get_height(text_size))), _drawn_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, _faded(HudArt.TEXT_MUTED))


## `colour` as far in as the words are.
func _faded(colour: Color) -> Color:
	return Color(colour, colour.a * _words)


## The name of the run `id` for people; an id the registry has no run of in words.
func _name_of(id: StringName) -> String:
	var run: RunDefinition = _registry.call(&"get_resource", RUNS, id) as RunDefinition if _registry != null else null
	return run.shown_name() if run != null else String(id).capitalize()


func _on_run_switch_changed(standing: bool, at: Vector2, run: StringName, next: StringName) -> void:
	_stands = standing
	if standing:
		# Its place and words are kept as the hub is left, so a sign fading out stays as it was.
		_at = at
		_name = _name_of(run)
		_hint = HINT % _name_of(next)


func _on_party_rising(rising: bool) -> void:
	_rising = rising


func _on_run_departure_changed(departing: bool) -> void:
	_departing = departing
