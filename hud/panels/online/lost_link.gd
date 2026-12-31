extends Control
## The screen of a friend whose link to the host was lost (docs/milestones/online-runs.md, "Coming back"; node
## Root/LostLink, made by `panels.gd`): over the game it played, which stands still meanwhile, it says that this machine
## tries to get back in, and offers to play on alone in its own copy of the run or to leave for the main menu. When the
## way back is gone (`online_changed`'s `&"way_lost"`) it says so, and a new code can be typed in the main menu.
##
## Back in, the loading screen comes down over it and it is gone behind that. It pauses by the command every menu does
## (`pause_requested`), for the first seat played here. View only but for that and its three requests.
##
## **It opens in the middle of a fight**, with buttons held and mashed that press a button here as well (a cast is Space,
## a take A). So its buttons are dim and hear nothing until all is let go and nothing was pressed for QUIET_S; and again
## whenever what they do changes, or the loading screen came down over it. What is held for HELD_S with nothing pressed
## is no fight's (a stick that drifts, a trigger that hangs): it keeps nobody here.
##
## **Smooth:** it fades in and out over FADE_SECONDS; its words change under a fade of their own, and the box grows for
## the button that comes with them, which has its place from the start, so nothing else moves.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const MenuPadScript := preload("res://hud/menus/pad_menu/menu_pad.gd")
const OnlineLineScript := preload("res://hud/widgets/online_line.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const UiSoundsScript := preload("res://hud/widgets/ui_sounds.gd")

const FADE_SECONDS: float = 0.2
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.6)
const QUIET_S: float = 0.6
const HELD_S: float = 3.0
const DIM: float = 0.45
const PANEL: float = 260.0
const EDGE: float = 14.0
const TITLE: String = "Connection lost"
const TRYING: String = "Trying to get back in"
const GONE: String = "Could not get back in. Ask your friend for a new code."
## The group of the menu a new code is typed in, and what is called there.
const JOIN_GROUP: StringName = &"online_join"

## It opens: the menus under it go.
signal opened

## True from the moment it opens until it begins to go.
var is_open: bool = false
## Whether a screen over this one still shows, asked every frame (none: no): the journey, drawing itself away.
var is_under: Callable = Callable()
var _events: EventsScript = null
var _seats: InputManagerScript = null
var _loading: LoadingScript = null
var _box := VBoxContainer.new()
var _words := Label.new()
var _wanted: String = ""
var _alone := Button.new()
var _code := Button.new()
var _menu := Button.new()
var _pad: MenuPadScript = MenuPadScript.new()
## The seat it pauses the game for (-1: none).
var _seat: int = -1
## How far the box has grown for the button of a new code, and whether it is to.
var _grown: float = 0.0
var _gone: bool = false
## Its own game was left for the host's: there is no copy to play on in, and nothing to pause.
var _left: bool = false
## Whether its buttons may be pressed, and how long nothing was.
var _hears: bool = false
var _quiet_s: float = 0.0
var _unpressed_s: float = 0.0
## The sticks' ways and triggers held (pad, axis).
var _pushed: Dictionary[Vector2i, bool] = {}


func _init() -> void:
	name = "LostLink"
	visible = false
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.custom_minimum_size.x = PANEL
	_box.add_theme_constant_override(&"separation", 6)
	add_child(_box)
	var title := Label.new()
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	_words.theme_type_variation = &"ThinSub"
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(PANEL, 34.0)
	_box.add_child(_words)
	for made: Array in [[_alone, "Play on alone", _on_alone], [_menu, "Main menu", _on_menu], [_code, "Type a new code", _on_code]]:
		var button: Button = made[0]
		button.text = made[1]
		button.pressed.connect(made[2])
		_box.add_child(button)
	add_child(_pad)
	_pad.kind_changed.connect(_show_prompts)
	set_process(false)


func bind(events: EventsScript, input: InputManagerScript, loading: LoadingScript) -> void:
	_events = events
	_seats = input
	_loading = loading
	if events != null:
		ViewLater.hear(events.online_changed, _on_online_changed)
		ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)


func _on_online_changed(phase: StringName, _code_now: String, _reason: StringName, _facts: Dictionary) -> void:
	match phase:
		EventsScript.ONLINE_RETURNING:
			_open(TRYING, false)
		EventsScript.ONLINE_WAY_LOST:
			_open(GONE, true)
		EventsScript.ONLINE_LINKED:
			pass  # On its way back: it stands until the loading screen is over it.
		_:
			_close()


## The game under it was left, for the host's or for the main menu: the pause went with it.
func _on_main_menu_requested(_player: int) -> void:
	_seat = -1
	_left = true


func _open(words: String, gone: bool) -> void:
	if not is_open:
		is_open = true
		_left = false
		opened.emit()
		_words.text = words
		_words.modulate.a = 1.0
		_grown = 1.0 if gone else 0.0
		_alone.modulate.a = DIM
		_menu.modulate.a = DIM
		# What it says, the line at the top need not say too.
		get_tree().call_group(OnlineLineScript.GROUP, &"hush", true)
		_seat = _seat_here()
		if _seat >= 0:
			_events.pause_requested.emit(_seat, 1)
	_wanted = words
	_gone = gone
	_code.disabled = not gone
	_code.focus_mode = Control.FOCUS_ALL if gone else Control.FOCUS_NONE
	visible = true
	set_process(true)
	_hush_buttons()


func _close() -> void:
	if not is_open:
		return
	is_open = false
	get_tree().call_group(OnlineLineScript.GROUP, &"hush", false)
	_hush_buttons()
	if _seat >= 0 and not _left:
		_events.pause_requested.emit(_seat, 0)
	_seat = -1


## Its buttons hear nothing, until all was quiet for a while (`_hear_buttons`).
func _hush_buttons() -> void:
	_hears = false
	_quiet_s = 0.0
	_unpressed_s = 0.0
	_pad.close()
	_pad.show_prompts([] as Array[Dictionary])
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null:
		focused.release_focus()
	for button: Button in [_alone, _menu, _code]:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _hear_buttons() -> void:
	_hears = true
	for button: Button in [_alone, _menu, _code]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.open([[_alone], [_menu], [_code]] as Array[Array])
	_show_prompts()
	(_code if _gone else _alone).grab_focus()


## Any press starts the wait anew: a stick pushed or a trigger pulled too, once as it is.
func _input(event: InputEvent) -> void:
	if not is_open or _hears:
		return
	var is_new: bool = event.is_pressed() and not event.is_echo()
	var pushed := event as InputEventJoypadMotion
	if pushed != null:
		var axis: Vector2i = Vector2i(pushed.device, pushed.axis)
		is_new = is_new and not _pushed.has(axis)
		if event.is_pressed():
			_pushed[axis] = true
		else:
			_pushed.erase(axis)
	if is_new:
		_quiet_s = 0.0
		_unpressed_s = 0.0


func _is_covered() -> bool:
	return (_loading != null and _loading.is_down()) or (is_under.is_valid() and bool(is_under.call()))


func _seat_here() -> int:
	for seat in InputManagerScript.MAX_PLAYERS:
		if _seats != null and _seats.is_joined(seat):
			return seat
	return -1


func _show_prompts() -> void:
	if not _hears:
		return
	_pad.show_prompts(_pad.prompts_for([[&"accept", "Choose", "Enter: Choose"]] as Array[Array]))


func _on_alone() -> void:
	if is_open:
		UiSoundsScript.send(_events, UiSoundsScript.CHOOSE)
		_events.online_alone_requested.emit(maxi(_seat, 0))


func _on_menu() -> void:
	if is_open:
		UiSoundsScript.send(_events, UiSoundsScript.CHOOSE)
		_events.main_menu_requested.emit(maxi(_seat, 0))


func _on_code() -> void:
	if is_open:
		_on_menu()
		# The main menu is there by now.
		get_tree().call_group(JOIN_GROUP, &"open_join")


func _process(delta: float) -> void:
	step(delta)


## A frame of it.
func step(delta: float) -> void:
	_box.position = ((size - _box.size) * 0.5).floor()
	if is_open and _is_covered():
		# On its way back in, behind the loading screen, or lost while the journey still shows.
		modulate.a = 0.0
		if _hears:
			_hush_buttons()
		_quiet_s = 0.0
		_unpressed_s = 0.0
	else:
		modulate.a = move_toward(modulate.a, 1.0 if is_open else 0.0, delta / FADE_SECONDS)
	if is_open and not _hears and not _is_covered():
		_quiet_s = 0.0 if Input.is_anything_pressed() else _quiet_s + delta
		_unpressed_s += delta
		if _quiet_s >= QUIET_S or _unpressed_s >= HELD_S:
			_hear_buttons()
	for button: Button in [_alone, _menu]:
		button.modulate.a = move_toward(button.modulate.a, 1.0 if _hears or not is_open else DIM, delta / FADE_SECONDS)
	_grown = move_toward(_grown, 1.0 if _gone else 0.0, delta / FADE_SECONDS)
	_code.modulate.a = _grown * _alone.modulate.a
	if _words.text != _wanted:
		_words.modulate.a = move_toward(_words.modulate.a, 0.0, delta / FADE_SECONDS)
		if _words.modulate.a == 0.0:
			_words.text = _wanted
	else:
		_words.modulate.a = move_toward(_words.modulate.a, 1.0, delta / FADE_SECONDS)
	if modulate.a == 0.0 and not is_open:
		visible = false
		set_process(false)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	var tall: float = lerpf(_menu.position.y + _menu.size.y, _box.size.y, _grown)
	HudArt.glass(self, Rect2(_box.position, Vector2(_box.size.x, tall)).grow(EDGE), HudArt.GLASS_MENU)
