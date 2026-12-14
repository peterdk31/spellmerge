extends Control
## The boss's invitation prompts (open-world OW12, docs/milestones/open-world.md, decision 17: "a
## biome's boss gate pulls nobody by force"; node Root/BossJoinPrompts, made by `panels.gd`): while a
## seat is offered to join a boss fight its gate opened without it (`boss_join_offered`), it is shown
## "<glyph> to join the boss" in its own view while the screen is split (the anchor of its view,
## where its wizard is drawn), else under its own corner panel (`step`'s `corners`; the screen's middle
## with none), the `take` button's glyph of the seat's own device (F on the
## keyboard, A on a pad; `hud/widgets/action_glyph.gd`), in the item hint's look
## (`hud/widgets/item_hint.gd`), the seats' prompts stacked in one view as players sharing an item are.
## Under the words a thin bar drains to the seal (`seconds`, counted down on real time: a view's
## guess; the simulation says when the offer ends). The panels send `boss_join_requested` on that
## seat's `take` (`wants`), never while the boss's intro is open (its A is the intro's).
## Smooth (docs/STYLE.md): each fades in and out over FADE_SECONDS, never pops, on real time; the bar
## shrinks by whole pixels.
## Display only: it reads no input, sends nothing and never touches the simulation. Each seat's prompt
## is made the first time it is wanted (`prompt_of`), never at the HUD's start.
##
##     prompts.bind(events, input)
##     prompts.step(delta, menus, views, layer, corners)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

const PLAYER_COUNT: int = 4
## The words after the glyph.
const TO_JOIN: String = "to join the boss"
## The item number the prompt is shown as (past any item's and the other hints' kinds, the stone's).
const BOSS_JOIN: int = ItemHintScript.ARMORY + 2
## How long a prompt takes to fade fully in or out, in seconds.
const FADE_SECONDS: float = 0.2
## How far over its view's anchor (its wizard) a prompt stands, in this layer's pixels.
const OVER: float = 28.0
## The draining bar: its height and gap under the prompt, in pixels.
const BAR: float = 2.0
const BAR_GAP: float = 2.0

var _input: InputManagerScript = null
## By seat: its prompt, null until first wanted.
var _hints: Array[ItemHintScript] = [null, null, null, null]
## By seat: how far its prompt is faded in (0 hidden, 1 full).
var _shown: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## By seat: offered now (by the bus), the seconds left to the seal as counted here, and the seconds
## the offer was told with (the bar's whole length).
var _offered: Array[bool] = [false, false, false, false]
var _left: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _whole: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## By seat: whether its prompt was wanted at the last step.
var _wanted: Array[bool] = [false, false, false, false]
## By view (or one for the whole screen): how many prompts are stacked there this frame (scratch).
var _stacked: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## A prompt's bar was drawn at the last redraw: the next frame with none shown draws once more, to clear it.
var _drew: bool = false
## Off by default: every frame draws the bars again, a prompt shown or not (the tests' twin,
## `tests/hud/test_hud_on_change.gd`). On change (the HUD's performance pass of 2026-12-14): only
## while a prompt shows, its bar shrinking every frame, and once as the last one goes.
var every_frame: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Hear `events` and use `input` for the joined seats and the glyphs (null: the autoload).
func bind(events: EventsScript, input: InputManagerScript) -> void:
	_input = input if input != null else get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	for hint in _hints:
		if hint != null:
			hint.bind(_input, null)
	if events != null:
		ViewLater.hear(events.boss_join_offered, _on_boss_join_offered)


## Seat `player`'s prompt (made the first time it is asked for; for tests and screenshots).
func prompt_of(player: int) -> ItemHintScript:
	if _hints[player] == null:
		var hint := ItemHintScript.new()
		hint.name = "BossJoinPrompt%d" % (player + 1)
		hint.visible = false
		add_child(hint)
		hint.bind(_input, null)
		_hints[player] = hint
	return _hints[player]


## How far seat `player`'s prompt is faded in, 0 to 1 (for tests).
func shown_of(player: int) -> float:
	return _shown[player]


## True while seat `player`'s prompt is wanted: offered, the seat joined and no menu of theirs open
## (`menus` as `step` was last given it). The panels send `boss_join_requested` on its `take` then.
func wants(player: int) -> bool:
	return _wanted[player]


## A frame: `menus` holds, by seat, whether a menu covers it. While the screen is split (`views`) each
## seat's prompt stands over its own view's anchor (`layer`: the screen's pixels into this layer's),
## else at `corners[seat]` (this layer's pixels: under the seat's corner panel; the screen's middle
## with none). Real time for the fades and the bar.
func step(delta: float, menus: Array[bool], views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY, corners: PackedVector2Array = PackedVector2Array()) -> void:
	var split: bool = views != null and views.is_split()
	_stacked.fill(0)
	var shown: bool = false
	for player in PLAYER_COUNT:
		_left[player] = maxf(_left[player] - delta, 0.0)
		var want: bool = _offered[player] and not menus[player] and _input != null and _input.is_joined(player)
		if not want and _hints[player] == null:
			_wanted[player] = false
			continue
		var hint: ItemHintScript = prompt_of(player)
		if want and not _wanted[player]:
			hint.show_item(player, BOSS_JOIN, {"name": TO_JOIN}, "")
		_wanted[player] = want
		var fade: float = delta / FADE_SECONDS if FADE_SECONDS > 0.0 else 1.0
		_shown[player] = clampf(_shown[player] + (fade if want else -fade), 0.0, 1.0)
		hint.modulate.a = _shown[player]
		hint.visible = _shown[player] > 0.0 and hint.item() == BOSS_JOIN
		if not hint.visible:
			continue
		shown = true
		var place: Vector2 = corners[player] if player < corners.size() else layer * (get_viewport_rect().size * 0.5) - Vector2(0.0, OVER)
		var stack: int = 0
		var cell: int = _stacked.size() - 1
		if split:
			var view: int = views.view_of_seat(player)
			if view >= 0:
				place = layer * views.anchor[view] - Vector2(0.0, OVER)
				cell = mini(view, _stacked.size() - 2)
				stack = _stacked[cell]
				_stacked[cell] += 1
		elif player >= corners.size():
			stack = _stacked[cell]
			_stacked[cell] += 1
		hint.place_over(place, stack)
	if shown or _drew or every_frame:
		queue_redraw()
	_drew = shown


## How much of seat `player`'s bar is left, 0 to 1 (for tests).
func bar_of(player: int) -> float:
	return clampf(_left[player] / _whole[player], 0.0, 1.0) if _whole[player] > 0.0 else 0.0


## Each shown prompt's bar under it, as wide as the time left, in whole pixels.
func _draw() -> void:
	for player in PLAYER_COUNT:
		var hint: ItemHintScript = _hints[player]
		if hint == null or not hint.visible:
			continue
		var width: float = floorf(hint.size.x * bar_of(player))
		if width <= 0.0:
			continue
		var colour: Color = Palette.shades_of(&"fire")[1]
		colour.a = _shown[player]
		draw_rect(Rect2(Vector2(hint.position.x, hint.position.y + hint.size.y + BAR_GAP).round(), Vector2(width, BAR)), colour)


func _on_boss_join_offered(player: int, room: int, seconds: float) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	var offered: bool = room >= 0
	if offered and not _offered[player]:
		_whole[player] = maxf(seconds, 0.001)
		_left[player] = seconds
	_offered[player] = offered
