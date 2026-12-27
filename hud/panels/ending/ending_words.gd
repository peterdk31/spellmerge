extends Control
## The words over the run's ending (docs/milestones/wizards-castle.md, "The ending"): what the wizard says, the credits, and
## the way past it for one who has seen it. The pictures are Feel's; this hears the same events through a clock of its own
## (`EndingClock`) and knows nothing of Flow.
##
## - **The HUD leaves the picture**: everything under this overlay in the HUD's root fades out as the hand's shadow comes
##   and is back once the ending has closed (`_veil`: drawn only, each panel's own look is not written).
## - **The credits** (`PAGES`) say only what is true: who made it, and under which licences.
## - **Skipping**: `accept` of a seat played on this machine (`press`, called by the panels) sends
##   `ending_skip_requested`, once the ending was seen (the slot in play's flag, asked and set through `was_seen`
##   and `tell_seen`, each told whether it is the farewell, which has a flag of its own; or in this sitting), never with the pause menu open, and not in its first moment, so an A mashed at
##   the Favourite skips nothing. The hint shows only then.
##
##     words.bind(events)
##     words.step(delta)      # every frame, by the panels
##     words.press(seat)      # a seat's accept, by the panels

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")

const ACCEPT: StringName = &"accept"
## The seconds the HUD takes to leave and come back, and those before a press skips.
const VEILS: float = 0.5
const DEAF: float = 0.8
## The seconds it stays away once the ending has closed: the way home covers the picture meanwhile.
const STAYS_AWAY: float = 1.4
## What he says: the words, their beat, seconds into it they show and go, and where their middle is (layout px).
const LINES: Array[String] = ["\"Huh. Still works.\"", "\"Oops.\""]
## (Neither is said in the farewell: he is dead.)
const LINE_BEATS: Array[int] = [EndingBeats.FACE, EndingBeats.BOTTOM]
const LINE_FROM: Array[float] = [EndingBeats.HE_SAYS, EndingBeats.OOPS]
const LINE_STANDS: Array[float] = [2.1, 1.7]
const LINE_AT: Array[Vector2] = [Vector2(320.0, 334.0), Vector2(438.0, 40.0)]
## The credits: pages of [the quiet line over it, the line, the quiet line's size if not SMALL], and seconds into their beat each page shows and goes.
const PAGES: Array[Array] = [
	[["", "SPELLMERGE"], ["Written, drawn and composed by", "Claude, an AI"], ["Vision and direction", "peterdk31"], ["Shaped by everyone who\nplays, reports and suggests", ""], ["Made with Godot Engine", ""]],
	[["The code is free software", "GPL-3.0-or-later"], ["Its art and sound are free too", "CC-BY-SA-4.0"], ["Godot Engine is free too", "MIT licence"], ["(c) 2014-present Godot Engine contributors\n(c) 2007-2014 Juan Linietsky, Ariel Manzur", "", FINE]],
]
const PAGE_FROM: Array[float] = [2.0, 13.4]
const PAGE_TO: Array[float] = [12.6, 21.0]
## The column's middle, and seconds each line comes after the one over it, and to fade.
const COLUMN_X: float = 249.0
const COLUMN_WIDE: float = 200.0
const EACH: float = 0.45
const FADES: float = 0.7
const SMALL: int = 12
const FINE: int = 8
const BIG: int = 12
const TITLE: int = 24
## The gap between a page's entries.
const GAP: float = 16.0
const QUIET := Color(0.66, 0.65, 0.76)
const GOLD := Color(0.96, 0.76, 0.18)

## The frames service whose `screen_seats` says which seats this machine speaks for (null: the "Frames" autoload); whether
## the pause menu is open; the input whose devices pick the glyph; and what asks and keeps that it was seen (the panels').
var frames: Node = null
var menu_open: Callable = Callable()
var input: InputManagerScript = null
var was_seen: Callable = Callable()
var tell_seen: Callable = Callable()

var clock: EndingClock = EndingClock.new()

var _events: EventsScript = null
var _drawn: int = 0
## Seen in this sitting (the ending, the farewell), and whether it was before this one opened (the hint, the press).
var _seen: Array[bool] = [false, false]
var _may_skip: bool = false
var _asked: bool = false
## How far the HUD is gone (0 to 1), and whether anything of it is veiled still.
var _gone: float = 0.0
var _veiled: bool = false
var _away_for: float = 0.0
var _spoken: Array[Label] = []
var _pages: Array[Control] = []
## Each page's labels.
var _lines: Array[Array] = []
var _hint: HBoxContainer = null
var _glyph: ActionGlyphScript = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	for i in LINES.size():
		var line: Label = _label(LINES[i], BIG, Color.WHITE)
		line.size = Vector2(320.0, 16.0)
		line.position = LINE_AT[i] - line.size * 0.5
		add_child(line)
		_spoken.append(line)
	_hint = HBoxContainer.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_constant_override(&"separation", 4)
	_glyph = ActionGlyphScript.new()
	_hint.add_child(_glyph)
	_hint.add_child(_label("Skip", FINE, QUIET))
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _ready() -> void:
	if frames == null:
		frames = get_node_or_null(^"/root/Frames")
	for page in PAGES:
		_pages.append(_page(page))
		_lines.append(_pages[-1].get_children())


func bind(events: EventsScript) -> void:
	_events = events
	clock.bind(events)


## A frame of the HUD's, `delta` seconds on (0 while the game is paused).
func step(delta: float) -> void:
	if clock.open and _drawn != clock.openings:
		_drawn = clock.openings
		_may_skip = _seen[int(clock.farewell)] or (was_seen.is_valid() and bool(was_seen.call(clock.farewell)))
		_asked = false
		if input == null and is_inside_tree():
			input = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
			_glyph.bind(input)
		_glyph.show_action(_first_seat_here(), ACCEPT)
	clock.step(delta)
	if clock.open and not _seen[int(clock.farewell)] and clock.beat() >= EndingBeats.BOTTOM:
		_seen[int(clock.farewell)] = true
		if tell_seen.is_valid():
			tell_seen.call(clock.farewell)
	_away_for = STAYS_AWAY if is_showing() else maxf(_away_for - delta, 0.0)
	_gone = move_toward(_gone, 1.0 if _away_for > 0.0 else 0.0, delta / VEILS)
	visible = is_showing()
	_veil()
	if visible:
		_show_words()


## Whether the ending holds the picture: no menu but the pause menu opens, and accept is its.
func is_showing() -> bool:
	return clock.open and clock.beat() >= EndingBeats.SHADOW


## Seat `seat` pressed accept (the panels). True when it sent the skip.
func press(seat: int) -> bool:
	if _events == null or not is_showing() or not _may_skip or _asked or clock.since_stood() < DEAF:
		return false
	if menu_open.is_valid() and bool(menu_open.call()):
		return false
	if seat < 0 or _seats_here() & (1 << seat) == 0:
		return false
	_asked = true
	_events.ending_skip_requested.emit(seat)
	return true


## Gone at once (a run starts or ends, the main menu); the HUD comes back as it will.
func clear() -> void:
	clock.open = false
	visible = false


## Whether credits page `at` shows now, and spoken line `at` (for tests).
func page_shown(at: int) -> float:
	return _between(clock.since(EndingBeats.CREDITS), PAGE_FROM[at], PAGE_TO[at])


func line_shown(at: int) -> float:
	if clock.farewell:
		return 0.0
	return _between(clock.since(LINE_BEATS[at]), LINE_FROM[at], LINE_FROM[at] + LINE_STANDS[at])


func can_skip() -> bool:
	return _may_skip


func _show_words() -> void:
	for i in _spoken.size():
		_spoken[i].modulate.a = line_shown(i)
	var on: float = clock.since(EndingBeats.CREDITS)
	for i in _pages.size():
		var out: float = 1.0 - smoothstep(PAGE_TO[i] - FADES, PAGE_TO[i], on)
		var labels: Array = _lines[i]
		_pages[i].visible = on > PAGE_FROM[i] and out > 0.0
		for k in labels.size():
			var from: float = PAGE_FROM[i] + EACH * float((labels[k] as Label).get_meta(&"entry", k))
			(labels[k] as Label).modulate.a = smoothstep(from, from + FADES, on) * out
	var hint: float = smoothstep(DEAF, DEAF + 0.5, clock.since_stood()) if _may_skip else 0.0
	_hint.modulate.a = hint * (1.0 - smoothstep(3.0, 3.6, clock.since(EndingBeats.BOTTOM)))


static func _between(on: float, from: float, to: float) -> float:
	return smoothstep(from, from + 0.25, on) * (1.0 - smoothstep(to - 0.35, to, on))


## Everything of the HUD's under this fades as `_gone` says: what is drawn alone, so a panel's own fade goes on under it.
func _veil() -> void:
	if _gone <= 0.0 and not _veiled:
		return
	_veiled = _gone > 0.0
	var left: float = 1.0 - smoothstep(0.0, 1.0, _gone)
	for i in get_index():
		var one := get_parent().get_child(i) as Control
		if one != null:
			RenderingServer.canvas_item_set_modulate(one.get_canvas_item(), Color(one.modulate, one.modulate.a * left))


func _page(entries: Array) -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.visible = false
	add_child(page)
	var y: float = 0.0
	for i in entries.size():
		var entry: Array = entries[i]
		var title: bool = i == 0 and String(entry[0]).is_empty()
		for part in 2:
			var text: String = entry[part]
			if text.is_empty():
				continue
			var quiet: int = int(entry[2]) if entry.size() > 2 else SMALL
			var made: Label = _label(text, quiet if part == 0 else (TITLE if title else BIG), QUIET if part == 0 else (GOLD if title else Color.WHITE))
			page.add_child(made)
			made.set_meta(&"entry", i)
			made.position = Vector2(COLUMN_X - COLUMN_WIDE * 0.5, y)
			made.size = Vector2(COLUMN_WIDE, made.get_minimum_size().y)
			y += made.size.y + 1.0
		y += GAP
	# Its middle a little over the picture's.
	for one in page.get_children():
		(one as Label).position.y = roundf((one as Label).position.y + 172.0 - (y - GAP) * 0.5)
	return page


func _label(text: String, size_px: int, tint: Color) -> Label:
	var made := Label.new()
	made.text = text
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_theme_font_size_override(&"font_size", size_px)
	made.add_theme_color_override(&"font_color", tint)
	made.add_theme_color_override(&"font_shadow_color", Palette.OUTLINE)
	made.add_theme_constant_override(&"shadow_offset_x", 1)
	made.add_theme_constant_override(&"shadow_offset_y", 1)
	return made


func _seats_here() -> int:
	return int(frames.call(&"screen_seats")) if frames != null and frames.has_method(&"screen_seats") else 0


## The seat here whose button the hint shows: the first with a pad, else the first.
func _first_seat_here() -> int:
	var mask: int = _seats_here()
	var first: int = -1
	for seat in 4:
		if mask & (1 << seat) == 0:
			continue
		if first < 0:
			first = seat
		if input != null and GlyphsScript.is_pad(input.glyph_kind(seat)):
			return seat
	return maxi(first, 0)
