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
## seat's `take` (`wants`), never while the boss's intro is open (its A is the intro's). The bar stands
## still while the game is paused (`step`'s `paused`: the offer's time is the simulation's, which stops).
##
## The same prompt says what A does where it does something lying nowhere in the world (`set_note`, by
## the panels' `take_owner`: "Open reward" for an offer rolled while away, "Play online" at the online
## altar), with no bar, while no invitation is offered to the seat (the invitation's A comes first).
## A note stands over the seat's own wizard (the owner, 2026-12-17: "Over the wizard"), following it,
## where Feel says it is drawn (`SeatSpots`, core/display: just over its head and staff, the camera's
## shake left out), or, where it would hide any player's face there, on another side of it
## (`note_places.gd`), kept inside the seat's view (the screen, or its cell while the screen is
## split); where the wizard was last drawn while it is not, none before its wizard is first
## drawn, and under the seat's corner panel only with no `SeatSpots` at all (no Feel: tests).
## Smooth (docs/STYLE.md): each fades in and out over FADE_SECONDS, never pops, on real time; the bar
## shrinks by whole pixels.
## Display only: it reads no input, sends nothing and never touches the simulation. Each seat's prompt
## is made the first time it is wanted (`prompt_of`), never at the HUD's start.
##
##     prompts.bind(events, input)
##     prompts.set_note(seat, verb, words)                    # each frame, by the panels
##     prompts.step(delta, menus, views, layer, corners, paused, spots)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")
const NotePlacesScript := preload("res://hud/panels/note_places.gd")
const MapCoversScript := preload("res://hud/panels/map_covers.gd")

const PLAYER_COUNT: int = 4
## How far over its point an invitation's lower edge stands, in this layer's pixels.
const LIFT: float = ItemHintScript.LIFT
## The words after the glyph.
const TO_JOIN: String = "to join the boss"
## The item number the prompt is shown as (past any item's and the other hints' kinds, the stone's).
const BOSS_JOIN: int = ItemHintScript.ARMORY + 2
## The item number a note is shown as (`set_note`).
const NOTE: int = BOSS_JOIN + 1
## How long a prompt takes to fade fully in or out, in seconds.
const FADE_SECONDS: float = 0.2
## How far over its view's anchor (its wizard) a prompt stands, in this layer's pixels.
const OVER: float = 28.0
## The draining bar: its height and gap under the prompt, in pixels.
const BAR: float = 2.0
const BAR_GAP: float = 2.0

var _input: InputManagerScript = null
## Fades the notes a teammate's open map covers (`panels.gd`'s; null: none are). Never an invitation: its
## time runs out.
var covers: MapCoversScript = null
## By seat: its prompt, null until first wanted.
var _hints: Array[ItemHintScript] = [null, null, null, null]
## By seat: how far its prompt is faded in (0 hidden, 1 full).
var _shown: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## By seat: offered now (by the bus), the seconds left to the seal as counted here, and the seconds
## the offer was told with (the bar's whole length).
var _offered: Array[bool] = [false, false, false, false]
var _left: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _whole: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
## By seat: whether its invitation was wanted at the last step.
var _wanted: Array[bool] = [false, false, false, false]
## By seat: its note's verb and words (`set_note`; empty words: none), and what its prompt shows now
## (BOSS_JOIN, NOTE or -1) with the note's words it was shown with.
var _note_verb: PackedStringArray = PackedStringArray(["", "", "", ""])
var _note_words: PackedStringArray = PackedStringArray(["", "", "", ""])
var _showing: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _shown_note: PackedStringArray = PackedStringArray(["", "", "", ""])
## By seat: where its wizard was last drawn while its note shows (`SeatSpots`, screen pixels), valid
## while its bit is in `_spot_known` (forgotten as the prompt goes).
var _spot: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _spot_known: int = 0
## By seat: how many screen pixels a world pixel was there (`SeatSpots.zoom`).
var _spot_zoom: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Which side of its wizard each note stands on.
var _places: NotePlacesScript = NotePlacesScript.new()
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


## True while seat `player`'s invitation is wanted: offered, the seat joined and no menu of theirs
## open (`menus` as `step` was last given it). The panels send `boss_join_requested` on its `take` then.
func wants(player: int) -> bool:
	return _wanted[player]


## Seat `player`'s A does something lying nowhere in the world: `verb` and `words` after its glyph
## ("Open" "reward"); empty `words`: nothing to say. Shown while no invitation is (`step`).
func set_note(player: int, verb: String, words: String) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_note_verb[player] = verb
		_note_words[player] = words


## What seat `player`'s prompt shows now: BOSS_JOIN, NOTE or -1 (for tests).
func showing(player: int) -> int:
	return _showing[player]


## A frame: `menus` holds, by seat, whether a menu covers it. While the screen is split (`views`) each
## seat's invitation stands over its own view's anchor (`layer`: the screen's pixels into this layer's),
## else at `corners[seat]` (this layer's pixels: under the seat's corner panel; the screen's middle
## with none); a note over the seat's wizard (`spots`: where Feel draws them; null: no Feel, under
## the corner panel).
## Real time for the fades and the bar; `paused`: the game is paused, so the bar holds.
func step(delta: float, menus: Array[bool], views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY, corners: PackedVector2Array = PackedVector2Array(), paused: bool = false, spots: SeatSpots = null) -> void:
	var split: bool = views != null and views.is_split()
	_stacked.fill(0)
	_places.begin(spots, get_viewport_rect().size)
	var shown: bool = false
	for player in PLAYER_COUNT:
		if not paused:
			_left[player] = maxf(_left[player] - delta, 0.0)
		var free: bool = not menus[player] and _input != null and _input.is_joined(player)
		var want: bool = _offered[player] and free
		# With Feel drawing (`spots`), a note waits for its wizard to be drawn: it never shows under the
		# panel first and then jumps over the wizard.
		var placed: bool = spots == null or spots.has(player) or _spot_known & (1 << player) != 0
		var note: bool = not want and free and _note_words[player] != "" and placed
		_wanted[player] = want
		if not want and not note and _hints[player] == null:
			continue
		var hint: ItemHintScript = prompt_of(player)
		var target: int = BOSS_JOIN if want else (NOTE if note else -1)
		var words: String = _note_verb[player] + _note_words[player] if note else ""
		# Something else to say while the old shows: the old fades out first, never swapped in a jump.
		var other: bool = target >= 0 and (_showing[player] != target or (target == NOTE and _shown_note[player] != words))
		if other and (_shown[player] <= 0.0 or _showing[player] < 0):
			if target == BOSS_JOIN:
				hint.show_item(player, BOSS_JOIN, {"name": TO_JOIN}, "")
			else:
				hint.show_item(player, NOTE, {"name": _note_words[player]}, _note_verb[player])
			_showing[player] = target
			_shown_note[player] = words
			other = false
		var fade: float = delta / FADE_SECONDS if FADE_SECONDS > 0.0 else 1.0
		_shown[player] = clampf(_shown[player] + (fade if target >= 0 and not other else -fade), 0.0, 1.0)
		hint.modulate.a = _shown[player]
		hint.visible = _shown[player] > 0.0 and _showing[player] >= 0
		if not hint.visible:
			if _shown[player] <= 0.0:
				_showing[player] = -1
				_spot_known &= ~(1 << player)
				_places.forget(player)
			continue
		shown = true
		# Its row's cross-fade and its card's unrolling run on its own step (a new note's words too).
		hint.step(delta)
		if spots != null and spots.has(player):
			_spot[player] = spots.at[player]
			_spot_zoom[player] = spots.zoom[player]
			_spot_known |= 1 << player
		if _showing[player] == NOTE and _spot_known & (1 << player) != 0:
			# Not seen now: where it comes in next it owes nothing to the map it left, or it would flash over one.
			if covers != null and _places.seen(player) <= 0.0:
				covers.forget(hint)
			_place_by_wizard(delta, hint, player, views if split else null, layer, corners)
			hint.modulate.a = _shown[player] * _places.seen(player) * (covers.seen(hint) if covers != null else 1.0)
			continue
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


## Seat `player`'s note `hint` by its wizard, where it hides nobody's face (`NotePlaces`).
func _place_by_wizard(delta: float, hint: ItemHintScript, player: int, views: ScreenViews, layer: Transform2D, corners: PackedVector2Array) -> void:
	# The hint's size and place in screen pixels (`layer` takes the screen's into this layer's).
	var scale: float = layer.x.x if layer.x.x > 0.0 else 1.0
	var size: Vector2 = hint.size / scale
	var under_panel: Vector2 = layer.affine_inverse() * (corners[player] - Vector2(0.0, ItemHintScript.LIFT)) if player < corners.size() else Vector2.INF
	var foot: Vector2 = _places.foot_of(delta, player, size, _spot[player], _spot_zoom[player], views, under_panel)
	# `place_over` stands a hint ItemHint.LIFT over its point: its lower middle is put on the foot.
	hint.place_over(layer * foot + Vector2(0.0, ItemHintScript.LIFT))


## How much of seat `player`'s bar is left, 0 to 1 (for tests).
func bar_of(player: int) -> float:
	return clampf(_left[player] / _whole[player], 0.0, 1.0) if _whole[player] > 0.0 else 0.0


## Each shown prompt's bar under it, as wide as the time left, in whole pixels.
func _draw() -> void:
	for player in PLAYER_COUNT:
		var hint: ItemHintScript = _hints[player]
		if hint == null or not hint.visible or _showing[player] != BOSS_JOIN:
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
