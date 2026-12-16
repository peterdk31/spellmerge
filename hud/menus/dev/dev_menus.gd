extends Control
## The developer menus (the owner, 2026-12-09): one `dev_menu.gd` a seat, the hidden combo that opens
## them (`dev_combo.gd`) and the combo's fill. Made by `hud/panels/panels.gd` (node Root/DevMenus, over
## the other menus), which asks it each poll (`gate`, `poll_seat`) and closes a seat's where it closes
## every menu of the seat's.
##
## - **The combo:** a seat's gamepad holding Back and Start, or the keyboard holding F12 (or F8) for
##   the keyboard's seat (else this machine's first while joined), for `DevCombo.HOLD_SECONDS`, where
##   the seat may open a menu (in a room, no menu of its own open, the pause menu closed, not down).
## - **The fill:** while a hold lasts, a small glass card in the middle of the seat's room says
##   DEVELOPER MENU over a gold line filling to the end (Smooth: it fades in and out, the line eases).
## - **Only the host's seats:** while this machine plays another's game (a client: its frames come as
##   a live replay, `Frames.is_playing`; a replay watched alike) no hold fills and no menu opens; the
##   host drops the commands from a guest's frames too (`InputFrame.HOST_ONLY`, net/).

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const DevMenuScript := preload("res://hud/menus/dev/dev_menu.gd")
const DevCombo := preload("res://hud/menus/dev/dev_combo.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const SEATS: int = 4
const PAUSE_ACTION: StringName = &"pause"
const SELECT_ACTION: StringName = &"inventory"
const FILL_WORDS: String = "DEVELOPER MENU"
const FILL_SIZE: Vector2 = Vector2(96.0, 22.0)
const FADE_SECONDS: float = 0.12
const LINE_FOLLOW: float = 0.5

## Whether this machine's seats are the host's now (true offline). `dev_menus` asks it; the HUD sets
## it to ask the frames service (`Frames.is_playing`: false where this machine plays its own game).
var is_host: Callable = Callable()

var _events: EventsScript = null
var _player_input: InputManagerScript = null
var _menus: Array[DevMenuScript] = []
var _combo: DevCombo = DevCombo.new()
## The keyboard's keys held (`DevCombo.KEYS`), by keycode.
var _keys: Dictionary = {}
## By seat: the fill's fade, its line as drawn (eased to the combo's share) and its room.
var _alpha: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _line: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _rooms: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for seat in SEATS:
		var menu := DevMenuScript.new()
		menu.name = "Dev%d" % (seat + 1)
		menu.index = seat
		add_child(menu)
		_menus.append(menu)


## Bind every seat's menu (once).
func bind(events: EventsScript, ui_focus: UIFocusScript, spells: SpellsScript, input: InputManagerScript, registry: RegistryScript) -> void:
	_events = events
	_player_input = input
	set_registry(registry)
	for menu in _menus:
		menu.bind(events, ui_focus, spells, input)


## Find the rows in `registry` from now on (tests give their own).
func set_registry(registry: RegistryScript) -> void:
	for menu in _menus:
		menu.registry = registry


func menu(seat: int) -> DevMenuScript:
	return _menus[seat] if seat >= 0 and seat < SEATS else null


func is_open(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and _menus[seat].is_open()


func close(seat: int) -> void:
	if seat >= 0 and seat < SEATS:
		_menus[seat].close_menu()


func move_room(seat: int, room: Rect2) -> void:
	if seat < 0 or seat >= SEATS:
		return
	_menus[seat].move_room(room)
	if _rooms[seat] != room:
		_rooms[seat] = room
		queue_redraw()


## How full seat `seat`'s hold is, 0 to 1 (for tests and screenshots).
func hold_share(seat: int) -> float:
	return _combo.share(seat)


## Seat `seat`'s Back (`select_now`) and Start (`pause_now`) presses since the last poll, as they are
## to act now (`DevCombo.gate`): `free` when a press would open a menu. Held back to act as let go only
## where the combo can open the developer menu (this machine's seats are the host's, `is_host`); where
## it cannot (a client, a replay), Start and Select act as they go down. Returns [pause, select].
func gate(seat: int, pause_now: bool, select_now: bool, free: bool) -> Array[bool]:
	if _player_input == null:
		return [pause_now, select_now]
	var host: bool = not is_host.is_valid() or bool(is_host.call())
	free = free and host
	var pressed: int = (DevCombo.PAUSE if pause_now else 0) | (DevCombo.SELECT if select_now else 0)
	var held: int = (DevCombo.PAUSE if _player_input.is_held(seat, PAUSE_ACTION) else 0) | (DevCombo.SELECT if _player_input.is_held(seat, SELECT_ACTION) else 0)
	var out: int = _combo.gate(seat, _is_pad(seat), free, pressed, held)
	return [out & DevCombo.PAUSE != 0, out & DevCombo.SELECT != 0]


## Seat `seat`'s hold `delta` real seconds on, where it `may` open a menu: its menu opens as the hold
## fills, in `room`. The fill follows.
func poll_seat(seat: int, may: bool, room: Rect2, delta: float) -> void:
	if seat < 0 or seat >= SEATS or _player_input == null:
		return
	var host: bool = not is_host.is_valid() or bool(is_host.call())
	var holding: bool = _pad_holding(seat) or (_keyboard_seat() == seat and _key_holding())
	if _combo.hold(seat, holding, may and host and _player_input.is_joined(seat), delta):
		move_room(seat, room)
		_menus[seat].open_menu()
	elif _combo.share(seat) > 0.0:
		move_room(seat, room)
	var share: float = _combo.share(seat)
	var alpha: float = move_toward(_alpha[seat], 1.0 if share > 0.0 else 0.0, delta / FADE_SECONDS)
	# Held: the line is the hold's share; let go (or filled), it eases back to empty.
	var line: float = share if share > 0.0 else _line[seat] * (1.0 - LINE_FOLLOW)
	if line < 0.01:
		line = share
	if alpha != _alpha[seat] or line != _line[seat]:
		_alpha[seat] = alpha
		_line[seat] = line
		queue_redraw()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo or not DevCombo.is_key(key.keycode):
		return
	if key.pressed:
		_keys[key.keycode] = true
	else:
		_keys.erase(key.keycode)


## The window lost the focus: a key held then may never be let go here, so none is held.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_keys.clear()


## Press or let go the keyboard's key (tests).
func press_key(keycode: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = down
	_input(event)


## True when seat `seat`'s gate and hold this frame, with no new press, would change nothing: no combo
## held or under way, and its line and fade at rest (the HUD's poll skips a quiet seat by it).
func is_idle(seat: int) -> bool:
	if seat < 0 or seat >= SEATS or _player_input == null:
		return true
	if _pad_holding(seat) or (_keyboard_seat() == seat and _key_holding()) or _alpha[seat] != 0.0 or _line[seat] != 0.0:
		return false
	var held: int = (DevCombo.PAUSE if _player_input.is_held(seat, PAUSE_ACTION) else 0) | (DevCombo.SELECT if _player_input.is_held(seat, SELECT_ACTION) else 0)
	return _combo.is_idle(seat, held)


func _key_holding() -> bool:
	return not _keys.is_empty()


## A gamepad's seat holding Back and Start together.
func _pad_holding(seat: int) -> bool:
	return _is_pad(seat) and _player_input.is_held(seat, PAUSE_ACTION) and _player_input.is_held(seat, SELECT_ACTION)


## Whether seat `seat` plays on a real gamepad of this machine.
func _is_pad(seat: int) -> bool:
	if _player_input == null or not _player_input.is_joined(seat):
		return false
	var device: int = _player_input.device_of(seat)
	return device != InputManagerScript.KEYBOARD and not InputManagerScript.is_virtual(device)


## The keyboard's seat: its own, else this machine's first while joined (as the cheat code's).
func _keyboard_seat() -> int:
	var seat: int = _player_input.player_of(InputManagerScript.KEYBOARD)
	if seat != InputManagerScript.NO_PLAYER:
		return seat
	seat = _player_input.own_first_seat()
	return seat if _player_input.is_joined(seat) else InputManagerScript.NO_PLAYER


func _draw() -> void:
	var font: Font = UiText.font()
	var label_size: int = UiText.size_of(UiText.Role.LABEL)
	for seat in SEATS:
		if _alpha[seat] <= 0.0 or _rooms[seat].size == Vector2.ZERO:
			continue
		var alpha: float = _alpha[seat]
		var card := Rect2((_rooms[seat].get_center() - FILL_SIZE * 0.5).floor(), FILL_SIZE)
		HudArt.glass(self, card, HudArt.GLASS_MENU, 0, HudArt.player_ramp(seat)[HudArt.LIGHT], 0.0, alpha)
		var line := Rect2(card.position + Vector2(6.0, card.size.y - 7.0), Vector2(card.size.x - 12.0, 2.0))
		HudArt.meter(self, line, _line[seat], HudArt.GOLD * Color(1.0, 1.0, 1.0, alpha), HudArt.GOLD.darkened(0.4) * Color(1.0, 1.0, 1.0, alpha), Color(HudArt.OUTLINE, alpha))
		draw_string(font, card.position + Vector2(0.0, 5.0 + font.get_ascent(label_size)), FILL_WORDS, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, label_size, Color(HudArt.TEXT, alpha))
