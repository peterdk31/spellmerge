extends Control
## The run starter's prompts (the owner's playtest of 2026-12-04; node Root/StonePrompts, made by
## `panels.gd`): while the hub's teleporter stone is lit (`start_stone_changed`: lit only while every
## wizard of the hub stands on it, so every joined seat's wizard is on it then), each joined seat with
## no menu open is shown "<glyph> to begin" over the stone (`start_stone_placed`): the `take` button's
## glyph of the seat's own device (F on the keyboard, A on a pad; `hud/widgets/action_glyph.gd`),
## the button the panels start the run on, in the item hint's look (`hud/widgets/item_hint.gd`), the
## seats' prompts stacked as players sharing an item are. Not the old top-of-screen line (the owner,
## 2026-12-03, hub awakening HA-N): a small prompt each.
## None once the party departs (`run_departure_changed`, `party_rising`: the run has begun).
## Smooth (docs/STYLE.md): each fades in and out over FADE_SECONDS, never pops, on real time.
## Display only: it reads no input, sends nothing and never touches the simulation. Each seat's prompt
## is made the first time it is wanted (`prompt_of`), never at the HUD's start (most runs never light the
## stone with four seats; tests/hud/test_hud_start_speed.gd).
##
##     prompts.bind(events, input)
##     prompts.step(delta, menus, to_screen, views, layer)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

const PLAYER_COUNT: int = 4
## The words after the glyph.
const TO_BEGIN: String = "to begin"
## The item number the prompt is shown as (past any item's and the other hints' kinds).
const STONE: int = ItemHintScript.ARMORY + 1
## How long a prompt takes to fade fully in or out, in seconds.
const FADE_SECONDS: float = 0.2

## The input manager (whose seats are joined); null: the "PlayerInput" autoload, set by `bind`.
var _input: InputManagerScript = null
## By seat: its prompt, null until first wanted.
var _hints: Array[ItemHintScript] = [null, null, null, null]
## By seat: how far its prompt is faded in (0 hidden, 1 full).
var _shown: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## By seat: whether its prompt was wanted at the last step (its words are set as it becomes wanted).
var _wanted: Array[bool] = [false, false, false, false]
## Whether the stone is lit, whether one stands and where (room pixels: the top middle of its area).
var _lit: bool = false
var _stands: bool = false
var _at: Vector2 = Vector2.ZERO
## True while the party rises or departs (the run begun): no prompt then.
var _rising: bool = false
var _departing: bool = false
## By view (or one for the whole screen): how many prompts are stacked there this frame (scratch).
var _stacked: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Hear `events` and use `input` for the joined seats and the glyphs (null: the autoload).
func bind(events: EventsScript, input: InputManagerScript) -> void:
	_input = input if input != null else get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	for hint in _hints:
		if hint != null:
			hint.bind(_input, null)
	if events != null:
		ViewLater.hear(events.start_stone_changed, _on_start_stone_changed)
		ViewLater.hear(events.start_stone_placed, _on_start_stone_placed)
		ViewLater.hear(events.party_rising, _on_party_rising)
		ViewLater.hear(events.run_departure_changed, _on_run_departure_changed)


## Seat `player`'s prompt (made the first time it is asked for; for tests and screenshots).
func prompt_of(player: int) -> ItemHintScript:
	if _hints[player] == null:
		var hint := ItemHintScript.new()
		hint.name = "StonePrompt%d" % (player + 1)
		hint.visible = false
		add_child(hint)
		hint.bind(_input, null)
		_hints[player] = hint
	return _hints[player]


## How far seat `player`'s prompt is faded in, 0 to 1 (for tests).
func shown_of(player: int) -> float:
	return _shown[player]


## True while seat `player`'s prompt is wanted: the stone lit and standing, the seat joined and no
## menu of theirs open (`menus` as `step` was last given it).
func wants(player: int) -> bool:
	return _wanted[player]


## A frame: `menus` holds, by seat, whether a menu covers it (or no room stands); `to_screen` turns
## room pixels into this layer's (the camera now). While the screen is split (`views`) each seat's
## prompt is put where its own view shows the stone (another machine's seat's, where any view shows
## it), hidden while that cell does not hold it (`layer`: the screen's pixels into this layer's), and
## the prompts stack only with those in the same view.
## Real time for the fades.
func step(delta: float, menus: Array[bool], to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	var split: bool = views != null and views.is_split()
	_stacked.fill(0)
	for player in PLAYER_COUNT:
		var want: bool = _lit and _stands and not _rising and not _departing and not menus[player] and _input != null and _input.is_joined(player)
		if not want and _hints[player] == null:
			# Never wanted yet: nothing made, nothing to fade.
			_wanted[player] = false
			continue
		var hint: ItemHintScript = prompt_of(player)
		if want and not _wanted[player]:
			hint.show_item(player, STONE, {"name": TO_BEGIN}, "")
		_wanted[player] = want
		var fade: float = delta / FADE_SECONDS if FADE_SECONDS > 0.0 else 1.0
		_shown[player] = clampf(_shown[player] + (fade if want else -fade), 0.0, 1.0)
		hint.modulate.a = _shown[player]
		hint.visible = _shown[player] > 0.0 and hint.item() == STONE
		if not hint.visible:
			continue
		var place: Vector2 = to_screen * _at
		var cell: int = _stacked.size() - 1
		if split:
			var view: int = views.view_of_seat(player)
			if view < 0:
				view = views.view_showing(_at)
			var on_screen: Vector2 = views.to_screen[view] * _at if view >= 0 else Vector2.INF
			hint.visible = view >= 0 and views.cell_holds(view, on_screen, 0.0)
			if not hint.visible:
				continue
			place = layer * on_screen
			cell = mini(view, _stacked.size() - 2)
		hint.place_over(place, _stacked[cell])
		_stacked[cell] += 1


func _on_start_stone_changed(_standing: int, _wizards: int, lit: bool) -> void:
	_lit = lit


func _on_party_rising(rising: bool) -> void:
	_rising = rising


func _on_run_departure_changed(departing: bool) -> void:
	_departing = departing


func _on_start_stone_placed(standing: bool, at: Vector2) -> void:
	_stands = standing
	if standing:
		# Kept as the hub is left, so a prompt fading out stays where it was.
		_at = at
