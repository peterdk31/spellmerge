extends Control
## The licences page, over the main menu's picture: every licence the game is under and is made with (`licence_texts.gd`),
## one long text on a dark sheet. Up and down (stick, d-pad, arrow keys) roll it for as long as they are held, and so do
## the mouse's wheel and the bar; left and right go to the section before or after; B, Esc or Back closes it.
##
##     page.open()      # fades in, from the top
##     page.closed      # the menu has its buttons back
##
## The text is laid out the first time the page opens, a section a frame, so a menu that never shows it pays nothing and
## opening it never stops the picture. Real time, drawing-side
## UI only.

const PadSourceScript := preload("res://hud/menus/pad_menu/pad_source.gd")
const EventsScript := preload("res://core/events/events.gd")
const TextsScript := preload("res://hud/menus/licences/licence_texts.gd")
const PadScript := preload("res://hud/menus/pad_menu/menu_pad.gd")
const PICTURE_THEME: Theme = preload("res://hud/theme/picture_theme.tres")

## Layout pixels round the sheet: at the sides and the top, and at the bottom, where the prompts are.
const EDGE: int = 24
const TOP: int = 14
const BOTTOM: int = 34
const SHEET := Color(0.0588235, 0.0509804, 0.109804, 0.94)
const GOLD := Color(0.96, 0.76, 0.18)
const TEXT_SIZE: int = 8
const BACK_SIZE: int = 10
## Layout pixels a second a full push rolls, how fast that speed is reached, and how fast a jump gets there (shares of
## the way a second).
const ROLLS: float = 340.0
const EASES: float = 12.0
const JUMPS: float = 14.0
## How far a push to the side goes before it is one.
const SIDEWAYS: float = 0.5
## A section counts as reached from this near (layout pixels).
const NEAR: float = 2.0
## Seconds to fade in and out, and the most one frame counts for.
const FADES: float = 0.2
const MAX_FRAME: float = 0.1

## Closed: the main menu shows its buttons again.
signal closed()

## The event bus, for the sounds; the main menu gives its own.
var events: EventsScript = null

var _scroll: ScrollContainer = null
var _sheet: VBoxContainer = null
var _titles: Array[Label] = []
## The sections still to lay out, and whether they were asked for.
var _to_come: Array[PackedStringArray] = []
var _begun: bool = false
var _pad: PadScript = PadScript.new()
var _open: bool = false
## Where the text stands (its layout pixels above the sheet), its speed, and where a jump goes (below 0: none).
var _at: float = 0.0
var _speed: float = 0.0
var _to: float = -1.0
## The side pushed now (-1, 0 or 1): each push jumps once.
var _side: int = 0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = PICTURE_THEME
	# The page itself has the focus while it is open, so the directions roll it and move no other.
	focus_mode = Control.FOCUS_ALL
	var room: MarginContainer = MarginContainer.new()
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right"]:
		room.add_theme_constant_override(side, EDGE)
	room.add_theme_constant_override(&"margin_top", TOP)
	room.add_theme_constant_override(&"margin_bottom", BOTTOM)
	add_child(room)
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look: StyleBoxFlat = StyleBoxFlat.new()
	look.bg_color = SHEET
	look.set_content_margin_all(10.0)
	panel.add_theme_stylebox_override(&"panel", look)
	room.add_child(panel)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lines)
	lines.add_child(_head())
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(_scroll)
	_sheet = VBoxContainer.new()
	_sheet.name = "Sheet"
	_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_sheet)
	_pad.name = "Pad"
	_pad.row_left = float(EDGE)
	_pad.kind_changed.connect(_show_prompts)
	add_child(_pad)
	modulate.a = 0.0
	visible = false
	set_process(false)


## The page's name, and Back for the mouse.
func _head() -> HBoxContainer:
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "Licences"
	title.theme_type_variation = &"ThinTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back: Button = Button.new()
	back.name = "Back"
	back.text = "Back"
	back.add_theme_font_size_override(&"font_size", BACK_SIZE)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(close)
	head.add_child(back)
	return head


## Shown from the top, fading in.
func open() -> void:
	if not _begun:
		_begun = true
		_to_come = TextsScript.sections()
		_lay_out_next()
	_open = true
	_at = 0.0
	_speed = 0.0
	_to = -1.0
	# The press that opened it may still be held: that is no jump.
	_side = signi(roundi(Input.get_axis(&"ui_left", &"ui_right")))
	_scroll.scroll_vertical = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	set_process(true)
	grab_focus()
	_show_prompts()


## Fades out, the menu's buttons being there at once.
func close() -> void:
	if not _open:
		return
	_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiSounds.send(events, UiSounds.BACK)
	closed.emit()


## The pad's prompts (the menu that makes this page tells it the device in use).
func pad() -> PadScript:
	return _pad


func is_open() -> bool:
	return _open


## Whether every section is there.
func is_laid_out() -> bool:
	return _begun and _to_come.is_empty()


func _lay_out_next() -> void:
	var section: PackedStringArray = _to_come.pop_front()
	var title: Label = Label.new()
	title.text = section[0]
	title.add_theme_color_override(&"font_color", GOLD)
	_sheet.add_child(title)
	_titles.append(title)
	var body: Label = Label.new()
	body.theme_type_variation = &"ThinBody"
	body.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet.add_child(body)
	body.text = section[1] + "\n"


func _show_prompts() -> void:
	_pad.show_prompts(_pad.prompts_for([
		[&"dpad_move", "Up, down: Scroll. Left, right: Section", "Up, Down: Scroll. Left, Right: Section"],
		[&"back", "Back", "Esc: Back"],
	]))


func _gui_input(event: InputEvent) -> void:
	for way: StringName in PadScript.DIRECTIONS:
		if event.is_action(way):
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if _open and PadSourceScript.is_back(event):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	var passed: float = minf(delta, MAX_FRAME)
	modulate.a = move_toward(modulate.a, 1.0 if _open else 0.0, passed / FADES)
	if not _open:
		if modulate.a <= 0.0:
			visible = false
			set_process(false)
		return
	push(Vector2(Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_up", &"ui_down")), passed)
	# After the jump, which needs every section there to be in its place.
	if not _to_come.is_empty():
		_lay_out_next()


## `delta` seconds of the stick (or keys) at `way`: only the way it is pushed most counts, as a stick is never quite straight.
func push(way: Vector2, delta: float) -> void:
	var sideways: bool = absf(way.x) > absf(way.y)
	var side: int = signi(roundi(way.x)) if sideways and absf(way.x) >= SIDEWAYS else 0
	if side != 0 and side != _side:
		jump(side)
	_side = side
	roll(0.0 if sideways else way.y, delta)


## Goes to the section after (1) or before (-1) the one at the top.
func jump(way: int) -> void:
	var from: float = _to if _to >= 0.0 else _at
	var end: float = _end()
	if way > 0:
		for title: Label in _titles:
			if title.position.y > from + NEAR:
				_to = minf(title.position.y, end)
				return
		return
	for i in range(_titles.size() - 1, -1, -1):
		if _titles[i].position.y < from - NEAR:
			_to = _titles[i].position.y
			return


## `delta` seconds of a push of `way` (-1 up to 1 down), or of the jump under way, which a push ends.
func roll(way: float, delta: float) -> void:
	if absf(_at - float(_scroll.scroll_vertical)) >= 1.0:
		# The wheel or the bar moved it.
		_at = float(_scroll.scroll_vertical)
		_to = -1.0
	if way != 0.0:
		_to = -1.0
	_speed = lerpf(_speed, way * ROLLS, 1.0 - exp(-EASES * delta))
	if _to >= 0.0:
		_at = lerpf(_at, _to, 1.0 - exp(-JUMPS * delta))
		if absf(_at - _to) < 0.5:
			_at = _to
			_to = -1.0
	else:
		_at += _speed * delta
	_at = clampf(_at, 0.0, _end())
	_scroll.scroll_vertical = roundi(_at)


## The furthest down it rolls.
func _end() -> float:
	return maxf(_sheet.size.y - _scroll.size.y, 0.0)
