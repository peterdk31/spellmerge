extends Control
## One of the party screen's four spots (`party_screen.gd`): empty with how to join, a player who scrolls through the
## saved wizards (`hud/widgets/wizard_picker.gd`, as in a run's corner), one who has picked, or a new wizard (with
## no run in the save, the one of this spot's colour: `stand_for`). Drawing only. **Smooth** (docs/STYLE.md): what it shows fades over into what it shows next.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const PickerScript := preload("res://hud/widgets/wizard_picker.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

enum Shows { EMPTY, CHOOSING, PICKED, NEW }

const FADE_SECONDS: float = 0.15
const MARGIN: float = 8.0
const TITLE_HEIGHT: float = 14.0
const ROW_GAP: float = 4.0
const EMPTY_TEXT: String = "Press A or Enter to join"
const NEW_TEXT: String = "New wizard"
const NEW_WORDS: String = "Starts with a basic staff"
const TITLES: Dictionary[int, String] = {Shows.CHOOSING: "Choose your wizard", Shows.PICKED: "Ready", Shows.NEW: "Ready"}
## The title over a player who chooses on another machine.
const CHOOSES_THERE: String = "Choosing a wizard"

## The staff a new wizard is drawn as: the first it starts with (flow's STARTER_HEADS; a test compares them).
const NEW_STAFF: StringName = &"curl"
const NO_SEAT: int = -1

var shows: Shows = Shows.EMPTY
## Whether its player is at this machine.
var is_here: bool = true
## The seat whose wizard a new one here is, shown by its colour; NO_SEAT: only that it is new.
var _stands_for: int = NO_SEAT
var _new_head: Texture2D = null
var picker: PickerScript = PickerScript.new()
var row: ActionRowScript = ActionRowScript.new()
## How far each look is shown, by `Shows`.
var _shown: PackedFloat32Array = PackedFloat32Array([1.0, 0.0, 0.0, 0.0])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	picker.position = Vector2(MARGIN, MARGIN + TITLE_HEIGHT)
	picker.modulate.a = 0.0
	add_child(picker)
	row.position = Vector2(MARGIN, MARGIN + TITLE_HEIGHT + PickerScript.SIZE.y + ROW_GAP)
	row.modulate.a = 0.0
	add_child(row)
	fit()


func bind(input: InputManagerScript, registry: RegistryScript) -> void:
	picker.registry = registry
	row.bind(input)


## A new wizard here is seat `seat`'s, in its colour (NO_SEAT: which one is not said).
func stand_for(seat: int) -> void:
	_stands_for = seat
	var staff: StaffBase = picker.registry.get_resource(&"wizard", NEW_STAFF) as StaffBase if picker.registry != null else null
	_new_head = staff.still_head() if staff != null else null
	queue_redraw()


func fit() -> void:
	custom_minimum_size = Vector2(PickerScript.SIZE.x + MARGIN * 2.0, row.position.y + ActionRowScript.height() + MARGIN)
	size = custom_minimum_size


## It shows `now` from here on, at once with `at_once`.
func show_as(now: Shows, at_once: bool = false) -> void:
	shows = now
	if at_once:
		for look in _shown.size():
			_shown[look] = 1.0 if look == now else 0.0
		_apply()


func share_of(look: Shows) -> float:
	return _shown[look]


func advance(delta: float) -> void:
	picker.advance(delta)
	row.step()
	var moved: bool = false
	for look in _shown.size():
		var next: float = move_toward(_shown[look], 1.0 if look == shows else 0.0, delta / FADE_SECONDS)
		moved = moved or next != _shown[look]
		_shown[look] = next
	if moved:
		_apply()


func _apply() -> void:
	picker.modulate.a = minf(1.0, _shown[Shows.CHOOSING] + _shown[Shows.PICKED])
	row.modulate.a = 1.0 - _shown[Shows.EMPTY]
	queue_redraw()


func _draw() -> void:
	# No player's colour or number: they are the wizard's.
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU)
	var word: int = UiText.size_of(UiText.Role.BODY)
	for look: int in TITLES:
		if _shown[look] > 0.0:
			var title: String = TITLES[look] if is_here or look != Shows.CHOOSING else CHOOSES_THERE
			_say(title, MARGIN + 7.0, word, Color(HudArt.TEXT, _shown[look]), HORIZONTAL_ALIGNMENT_LEFT)
	var middle: float = floorf(size.y * 0.5)
	if _shown[Shows.EMPTY] > 0.0:
		_say(EMPTY_TEXT, middle + 3.0, word, Color(HudArt.TEXT_MUTED, HudArt.TEXT_MUTED.a * _shown[Shows.EMPTY]), HORIZONTAL_ALIGNMENT_CENTER)
	if _shown[Shows.NEW] > 0.0 and _stands_for != NO_SEAT:
		_draw_new(_shown[Shows.NEW], word)
	elif _shown[Shows.NEW] > 0.0:
		_say(NEW_TEXT, middle - 4.0, word, Color(HudArt.TEXT, _shown[Shows.NEW]), HORIZONTAL_ALIGNMENT_CENTER)
		_say(NEW_WORDS, middle + 9.0, word, Color(HudArt.TEXT_MUTED, HudArt.TEXT_MUTED.a * _shown[Shows.NEW]), HORIZONTAL_ALIGNMENT_CENTER)


## The new wizard of seat `_stands_for`, where a saved one stands in the picker.
func _draw_new(alpha: float, word: int) -> void:
	var top: Vector2 = picker.position
	var color := Color(HudArt.player_ramp(_stands_for)[HudArt.LIGHT], alpha)
	var words: float = top.x + PickerScript.WORDS
	var right: float = top.x + PickerScript.SIZE.x - PickerScript.SIDE
	StaffHeadScript.draw_body(self, _new_head, top + PickerScript.BODY_AT, PickerScript.BODY_TIMES, _stands_for, alpha)
	draw_rect(Rect2(words, top.y, right - words, HudArt.ACCENT), color)
	draw_string(UiText.font(), Vector2(words, top.y + 14.0), PickerScript.name_of(_stands_for), HORIZONTAL_ALIGNMENT_LEFT, right - words, word, Color(HudArt.TEXT, alpha))
	HudArt.seat_pips(self, Vector2(right - 1.0, top.y + 8.0), _stands_for, color, true)


func _say(text: String, y: float, font_size: int, color: Color, align: HorizontalAlignment) -> void:
	draw_string(UiText.font(), Vector2(MARGIN, y), text, align, size.x - MARGIN * 2.0, font_size, color)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		fit()
		queue_redraw()
