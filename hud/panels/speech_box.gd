extends Control
## The speech box (hub awakening HA-N, docs/milestones/hub-awakening.md, "The Runekeeper": "How it
## talks"; node Root/SpeechBox, made by `panels.gd`): what a guide (a prop of the role `guide`, the
## Runekeeper) says to the party. **One box for the whole party** (the owner, 2026-12-03: "P1's box is
## always enough"), over the guide as the camera shows it now, edged in gold; in a split view it is in
## the pane of the first seat near the guide (or the pane that shows it). Nothing pauses and nobody
## waits: its lines move on by themselves, and **any seat's A** moves it on sooner (as the boss
## intro's, the owner's decision of 2026-11-16).
##
## What it hears (all view only, from flow's `HubRules`): where the guide stands and its lines
## (`guide_placed`), the seats whose wizards stand in its reach (`guide_near_changed`), its pulses
## (`awakening_pulsed`) and the level it is at when no pulse was told (`awakening_level`: 0 as the hub
## starts, a restore). From those:
##
## - **The stir lines:** as pulse 1 and pulse 2 go out (`GuideLines.stirs`), with any seat in its
##   reach, the box shows that pulse's line on its next frame, gone after STIR_SECONDS. With no cooldown
##   between the hits (the owner, 2026-12-04) pulses told on one frame show only the last one's line,
##   and none once pulse 3 is among them: a line is skipped, never stacked. Nothing is said before the
##   first pulse.
## - **The intro:** WAKE_SECONDS after pulse 3 (as the guide settles awake), or later as soon as any
##   seat comes near, the box tells the intro (`GuideLines.intro`), once a landing for the party (no
##   save flag: `awakening_level(0)` starts a new landing). Each line moves on after LINE_SECONDS.
## - **A** (`press`, the panels' `accept`, which hand it here last: `wants_accept`): any seat's A while
##   the box is open shows the next line (the last, or a stir line, shuts it); a seat's A beside the
##   awake guide with the box shut tells the intro again.
## - **Walking off:** once every seat is out of reach the box shuts, the rest skipped.
##
## Each line shown, and the box shut, is told (`speech_changed`), so the guide's look talks while the
## box is open on it and mumbles a line (`PropStateLook.talk`, `talk_cue`). It holds no state of the
## game and reads no input but the presses the panels hand it: nothing in the game's hash changes by
## it. Off (`enabled` false) while the game is automated (`CommandLine.automated()`: tests turn it on).
## Its clock is the HUD's (`step`'s real time). Smooth (docs/STYLE.md): the box opens and shuts over
## STAGES frames by whole pixels, a new line's box steps to its new size the same way, and its words
## are written out a letter at a time. In the flat look (HUD redesign H5a): a glass card
## (`HudArt.glass`) edged in gold (a gold accent along its whole top and a gold hairline round it: the
## party's box, no seat's colour), its words in the thin face's body role (`UiText`, following the
## Text size: an open box is laid out again on NOTIFICATION_THEME_CHANGED) and A's slim chip.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const PLAYER_COUNT: int = 4
## How long a stir line stays, and an intro line before the next, in seconds (the HUD's clock).
const STIR_SECONDS: float = 3.0
const LINE_SECONDS: float = 4.0
## How long after pulse 3 the intro starts (as the guide's third pulse settles awake).
const WAKE_SECONDS: float = 1.5
## The button that moves the box on (the menus' A).
const ACTION: StringName = &"accept"
## The box opening, shutting or changing size: its stages, one a STAGE_SECONDS (Smooth: at least 3).
const STAGES: int = 3
const STAGE_SECONDS: float = 0.05
## How fast its words are written out, letters a second.
const LETTERS_PER_SECOND: float = 50.0
## Its words' size and the widest a line runs before it wraps, its padding and gaps, and how far over
## the guide's head its lower edge sits (layout pixels).
const ROLE: UiText.Role = UiText.Role.BODY
const WRAP: float = 120.0
const PAD: float = 4.0
const GAP: float = 3.0
const LIFT: float = 18.0
const TEXT: Color = HudArt.TEXT
## Its gold edge, round the glass (the accent along its top is full gold).
const EDGE: Color = Color(0.949, 0.761, 0.188, 0.6)

## What the box says: nothing, a stir line, the intro.
enum Says { NOTHING, STIR, INTRO }

## Off while the game is automated (the panels set it); a test turns it on.
var enabled: bool = false
var events: EventsScript = null
## The guide told (its actor id; NONE: none), where its box sits (world pixels) and its lines.
var _guide: int = ActorsScript.NONE
var _at: Vector2 = Vector2.ZERO
var _lines: GuideLines = null
## The seats whose wizards stand in its reach, a bit each.
var _near: int = 0
## True once pulse 3 was told (or a restore says level 3): the intro is there to say, once the wait
## after the pulse (`_wake_left`, s) is over.
var _awake: bool = false
var _wake_left: float = 0.0
## The pulse (1 or 2) whose stir line is due on the next frame (0: none).
var _stir_due: int = 0
## What the box says, which line (of the stirs or the intro; -1: shut), how long the line has left,
## and whether the party heard the intro this landing.
var _says: Says = Says.NOTHING
var _line: int = -1
var _left: float = 0.0
var _heard: bool = false
var _box: Bubble = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box = Bubble.new()
	_box.name = "Box"
	add_child(_box)


## Hear the guide's messages on `bus` and show A's glyph from `input` (null: the autoload).
func bind(bus: EventsScript, input: InputManagerScript = null) -> void:
	events = bus
	_box.bind(input)
	if events == null:
		return
	if not ViewLater.hears(events.guide_placed, _on_guide_placed):
		ViewLater.hear(events.guide_placed, _on_guide_placed)
		ViewLater.hear(events.guide_near_changed, _on_guide_near_changed)
		ViewLater.hear(events.awakening_pulsed, _on_awakening_pulsed)
		ViewLater.hear(events.awakening_level, _on_awakening_level)


## True while seat `player`'s A is the box's: the box is open (any seat's), or the seat stands beside
## the awake guide (within a hub place's zone, nearer, A opens the place's menu first, MP6). The panels ask it last, after every other use of A (the lit circle, an item, an
## offer, the altar, the Armory's stands).
func wants_accept(player: int) -> bool:
	if not enabled or player < 0 or player >= PLAYER_COUNT:
		return false
	return _line >= 0 or (_intro_ready() and _near & (1 << player) != 0)


## True while the box shows a line (any seat's): A then reads on, before a place's menu opens.
func is_talking() -> bool:
	return _line >= 0


## Seat `player` pressed A, the box's (`wants_accept`): the next line, or the intro again.
func press(player: int) -> void:
	if not wants_accept(player):
		return
	if _line < 0:
		_open(Says.INTRO, 0)
	elif _says == Says.INTRO and _line + 1 < _lines.intro.size():
		_open(Says.INTRO, _line + 1)
	else:
		_shut()


## The line the box shows ("" while it is shut).
func line() -> String:
	if _line < 0 or _lines == null:
		return ""
	var lines: Array[String] = _lines.stirs if _says == Says.STIR else _lines.intro
	return lines[_line] if _line < lines.size() else ""


## The box (for tests and screenshots).
func box() -> Control:
	return _box


## A frame of `delta` seconds (real time, the HUD's clock): the line's time, the intro's start, and the
## box over the guide. `menus` holds, by seat, whether a menu covers the view (the box hides while every
## seat's is covered: out of a room, the pause menu); `to_screen` turns world pixels into this layer's
## (the camera now); while the screen is split (`views`) the box is put where the first near seat's view
## shows the guide (`layer`: the screen's pixels into this layer's), hidden when that cell does not
## hold it.
func step(delta: float, menus: Array[bool], to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	if _stir_due > 0:
		if _lines != null and _lines.stir_of(_stir_due) != "" and enabled and _near != 0:
			_open(Says.STIR, _stir_due - 1)
		_stir_due = 0
	if _awake and _wake_left > 0.0:
		_wake_left = maxf(_wake_left - delta, 0.0)
	if _line >= 0:
		_left -= delta
		if _left <= 0.0:
			_next_by_itself()
	elif _intro_ready() and enabled and not _heard and _near != 0:
		# The intro to the party once a landing (after pulse 3, or as the first seat comes near later).
		_open(Says.INTRO, 0)
	_place(delta, menus, to_screen, views, layer)


## The intro is there to say: the guide awake and settled, with lines to say.
func _intro_ready() -> bool:
	return _awake and _wake_left <= 0.0 and _guide != ActorsScript.NONE and _lines != null and not _lines.intro.is_empty()


## A line's time is up: the intro's next line, else the box shuts.
func _next_by_itself() -> void:
	if _says == Says.INTRO and _line + 1 < _lines.intro.size():
		_open(Says.INTRO, _line + 1)
	else:
		_shut()


## The box shows line `at` of what it `says`, and the guide is told it talks.
func _open(says: Says, at: int) -> void:
	_says = says
	_line = at
	_left = STIR_SECONDS if says == Says.STIR else LINE_SECONDS
	if says == Says.INTRO:
		_heard = true
	var said: String = line()
	_box.say(said)
	if events != null:
		events.speech_changed.emit(_guide, said)


## The box shuts (if open), and the guide is told.
func _shut() -> void:
	if _line < 0:
		return
	_says = Says.NOTHING
	_line = -1
	_box.say("")
	if events != null:
		events.speech_changed.emit(_guide, "")


## The box over the guide.
func _place(delta: float, menus: Array[bool], to_screen: Transform2D, views: ScreenViews, layer: Transform2D) -> void:
	_box.step(delta)
	var covered: bool = true
	for player in PLAYER_COUNT:
		covered = covered and menus[player]
	_box.visible = _box.shows() and not covered
	if not _box.visible:
		return
	var point: Vector2 = to_screen * _at
	if views != null and views.is_split():
		var view: int = -1
		for player in PLAYER_COUNT:
			if view < 0 and _near & (1 << player) != 0:
				view = views.view_of_seat(player)
		if view < 0:
			view = views.view_showing(_at)
		var on_screen: Vector2 = views.to_screen[view] * _at if view >= 0 else Vector2.INF
		_box.visible = view >= 0 and views.cell_holds(view, on_screen, 0.0)
		if not _box.visible:
			return
		point = layer * on_screen
	_box.position = Vector2(roundf(point.x - _box.size.x * 0.5), roundf(point.y - LIFT - _box.size.y))


func _on_guide_placed(guide: int, at: Vector2, lines: GuideLines) -> void:
	if guide != _guide or lines != _lines:
		# Another guide (or none): what was said is forgotten; its level is told next.
		_shut()
		_awake = false
		_wake_left = 0.0
		_stir_due = 0
	_guide = guide
	_at = at
	_lines = lines


func _on_guide_near_changed(seats: int) -> void:
	_near = seats
	if seats == 0:
		# Every seat walked off: the box shuts, the rest skipped (the intro counts as heard).
		_shut()


func _on_awakening_pulsed(level: int, _origin: Vector2) -> void:
	if _lines == null:
		return
	if level < 3:
		# Shown on the next frame, so a later pulse told on this one takes its place.
		_stir_due = level
		return
	# The third pulse: a stir line ends (or one due is skipped), and the intro comes once it settles awake.
	_stir_due = 0
	if _says == Says.STIR:
		_shut()
	_awake = true
	_wake_left = WAKE_SECONDS


func _on_awakening_level(level: int) -> void:
	_shut()
	_stir_due = 0
	_awake = level >= 3
	_wake_left = 0.0
	if level == 0:
		# A new landing: the party hears the intro again.
		_heard = false


## The box: its frame in the guide's gold, its words written out a letter at a time and A's
## glyph in its corner; it opens and shuts over STAGES frames, and steps to a new line's size the same
## way. Display only.
class Bubble:
	extends Control

	## Whose A glyph it shows (the first seat's: any seat's A moves it on).
	var player: int = 0
	## The line shown (empty: shutting or shut), the letters of it written so far, and the full size of
	## its box.
	var _text: String = ""
	var _letters: float = 0.0
	var _full: Vector2 = Vector2.ZERO
	## The size it steps from and to, the stage it is at (STAGES: there), and the stage's clock.
	var _from: Vector2 = Vector2.ZERO
	var _to: Vector2 = Vector2.ZERO
	var _stage: int = STAGES
	var _clock: float = 0.0
	var _glyph: Control = null
	## True while an open box steps to its line's size at a new text size: its words stay shown.
	var _refit: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visible = false
		var glyph := preload("res://hud/widgets/action_glyph.gd").new()
		glyph.name = "Glyph"
		glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
		add_child(glyph)
		_glyph = glyph

	func bind(input: Object) -> void:
		_glyph.call(&"bind", input)

	## Show `line` (empty: shut), stepping from the size shown to its own.
	func say(line: String) -> void:
		_refit = false
		_from = size if shows() else Vector2.ZERO
		_text = line
		_letters = 0.0
		_full = _size_for(line) if line != "" else Vector2.ZERO
		_to = _full
		_stage = 0
		_clock = 0.0
		if line != "":
			_glyph.call(&"show_action", player, &"accept")
		_lay_out()

	## True while it shows anything (a line, or a box still shutting).
	func shows() -> bool:
		return _text != "" or _stage < STAGES

	## The line it shows (empty: none).
	func text() -> String:
		return _text

	## How many of its line's letters are written.
	func letters() -> int:
		return mini(floori(_letters), _text.length())

	## True once it stands at its full size.
	func is_open() -> bool:
		return _text != "" and _stage >= STAGES

	func step(delta: float) -> void:
		if _stage < STAGES:
			_clock += delta
			while _clock >= STAGE_SECONDS and _stage < STAGES:
				_clock -= STAGE_SECONDS
				_stage += 1
			_lay_out()
		elif _text != "" and letters() < _text.length():
			_letters += delta * LETTERS_PER_SECOND
			queue_redraw()

	func _lay_out() -> void:
		var share: float = float(_stage) / float(STAGES)
		size = (_from + (_to - _from) * share).round()
		_glyph.visible = _words_shown()
		# A's glyph in the corner after the words, on their last line.
		_glyph.position = (size - _glyph_size() - Vector2(PAD, PAD)).round()
		queue_redraw()

	## True while its words are drawn: open, or stepping to a new text size's box.
	func _words_shown() -> bool:
		return is_open() or (_refit and _text != "")

	func _glyph_size() -> Vector2:
		var glyph: Vector2 = _glyph.custom_minimum_size
		var slim: float = ActionGlyphScript.slim_height()
		return Vector2(maxf(glyph.x, slim), maxf(glyph.y, slim))

	## The box round `line`: its words wrapped at WRAP, A's glyph beside their last line, padded.
	func _size_for(line: String) -> Vector2:
		var font: Font = UiText.font()
		var words: Vector2 = font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, WRAP, UiText.size_of(ROLE))
		var glyph: Vector2 = _glyph_size()
		return Vector2(ceilf(words.x) + GAP + glyph.x + PAD * 2.0, maxf(ceilf(words.y), glyph.y) + PAD * 2.0).round()

	func _notification(what: int) -> void:
		# The text size changed: an open box steps to its line's new size.
		if what == NOTIFICATION_THEME_CHANGED and _text != "":
			# The chip measured at the new size first (a child hears the change after its box).
			_glyph.call(&"show_action", player, &"accept")
			_refit = true
			_from = size
			_full = _size_for(_text)
			_to = _full
			_stage = 0
			_clock = 0.0
			_lay_out()

	func _draw() -> void:
		if size.x < 6.0 or size.y < 6.0:
			return
		var rect := Rect2(Vector2.ZERO, size)
		HudArt.glass(self, rect, HudArt.GLASS_MENU, 0, HudArt.GOLD, size.x)
		HudArt.cut_ring(self, rect, EDGE)
		if not _words_shown():
			return
		var font: Font = UiText.font()
		var font_size: int = UiText.size_of(ROLE)
		draw_multiline_string(font, Vector2(PAD, PAD + font.get_ascent(font_size)).round(), _text.substr(0, letters()), HORIZONTAL_ALIGNMENT_LEFT, WRAP, font_size, -1, TEXT)
