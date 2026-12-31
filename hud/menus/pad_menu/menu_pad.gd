extends Control
## A gamepad's (and the arrow keys') way through a menu of Godot's own focus (the main menu and the
## save picker; the owner, 2026-12-16: "easier to navigate using a controller"): the same rules as
## every menu that steers by `core/ui_focus/menu_stepper.gd`, driven over `Control`s that Godot
## focuses. Those two menus are used before any seat has joined, which is what `UIFocus` needs, so
## they step by this instead, with the stepper's own held repeat and dominant axis:
##
##     pad.open([[play], [unlocked], [host, join]])     # rows, top to bottom; a row left to right
##     pad.show_prompts(entries)                        # ActionRow entries (`prompts_for` makes them)
##     pad.close()
##
## Up and down go to the row above or below (the column is kept as far as the row reaches), left and
## right along the row. A fresh push wraps round past the last (or first) one; a held repeat stops
## at the end (the owner, 2026-12-16). Hidden, disabled and unfocusable controls are skipped, so a
## menu keeps one list for what may show. While open and the focus is on a button (or nowhere) the
## `ui_*` directions are taken here, so Godot's own focus move never doubles a step; a text box keeps
## its arrow keys. A prompt row sits along the bottom: the glyphs follow the device used last (a
## PlayStation pad shows its own), and the keyboard gets plain words, as its keys differ from a pad's.
##
## Real time, drawing-side UI only.

const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")
const SourceScript := preload("res://hud/menus/pad_menu/pad_source.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")

## Layout pixels between the prompt row and the bottom edge.
const ROW_MARGIN: float = 10.0
## The directions Godot's own focus would move by, which an open pad takes over.
const DIRECTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]

## Layout pixels from the left edge to the prompt row (a menu laid out at the left); below 0: in the middle.
var row_left: float = -1.0

var _rows: Array[Array] = []
var _open: bool = false
var _stepper: MenuStepperScript = MenuStepperScript.new()
var _source: SourceScript = SourceScript.new()
var _row: ActionRowScript = ActionRowScript.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.bind(_source)
	add_child(_row)
	_source.glyph_kind_changed.connect(func(_player: int) -> void: kind_changed.emit())
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_source):
		_source.free()


## The device used last changed, so the prompts are worded again.
signal kind_changed()


## Steps through `rows` (Arrays of Controls) from now on; a direction already held does nothing
## until it is let go.
func open(rows: Array[Array]) -> void:
	_rows = rows
	_open = true
	_stepper.prime(_source, 0)
	set_process(true)


## No longer steps (the prompts stay as they are).
func close() -> void:
	_open = false


## The rows to step through now, the pad staying open.
func set_rows(rows: Array[Array]) -> void:
	_rows = rows


func is_open() -> bool:
	return _open


## True when the last device used is a gamepad (its glyphs shown), false for the keyboard.
func is_pad() -> bool:
	return GlyphsScript.is_pad(_source.glyph_kind(0))


## Words its prompts for the device `other` follows: for a menu made as its button was pressed, which saw no event yet.
func start_as(other: Control) -> void:
	_source.start_as((other.get(&"_source") as SourceScript).glyph_kind(0))


## What each prompt says, for the device in use: `pairs` are [action, words, keyboard words]; a pad
## gets the action's glyph and the words, the keyboard just its words.
func prompts_for(pairs: Array[Array]) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for pair: Array in pairs:
		if is_pad():
			entries.append(ActionRowScript.entry(pair[0], pair[1]))
		else:
			entries.append(ActionRowScript.entry(&"", pair[2]))
	return entries


func show_prompts(entries: Array[Dictionary]) -> void:
	_row.show_entries(0, entries)


## The prompt row's entries now (tests read them).
func prompts() -> Array[Dictionary]:
	return _row.entries()


func _input(event: InputEvent) -> void:
	_source.feed(event)
	if not _open or not is_visible_in_tree() or not _takes_focus_moves():
		return
	for action: StringName in DIRECTIONS:
		if event.is_action(action):
			get_viewport().set_input_as_handled()
			return


## A gamepad's A presses the button with the focus: Godot's own `ui_accept` has no gamepad button. After every
## `_input`, so whoever asks which device was used last knows.
func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if not _open or not is_visible_in_tree() or button == null or not button.pressed or button.button_index != JOY_BUTTON_A:
		return
	var focused := get_viewport().gui_get_focus_owner() as BaseButton
	if focused != null and not focused.disabled:
		get_viewport().set_input_as_handled()
		focused.pressed.emit()


## Whether the focus is where this pad steers: on a button, or nowhere (a text box keeps its arrows).
func _takes_focus_moves() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused == null or focused is BaseButton


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_place_row()
		if _row.is_moving():
			_row.step()
	if _open and is_visible_in_tree():
		advance(delta)


## One poll of the stepper, `delta` seconds after the last, and the step it gives taken.
func advance(delta: float) -> void:
	if not _takes_focus_moves():
		# A text box has the focus: it keeps its arrows. The stepper still reads, so a push held
		# from before does not step the moment the focus is back on a button.
		_stepper.poll(_source, 0, delta)
		return
	var step: Vector2i = _stepper.poll(_source, 0, delta)
	if step != Vector2i.ZERO:
		step_focus(step, _stepper.is_repeat())


## Moves the focus one step in `way` (a unit direction). `repeat`: a held repeat, which never wraps.
## Returns true when the focus moved.
func step_focus(way: Vector2i, repeat: bool) -> bool:
	var rows: Array[Array] = _usable_rows()
	if rows.is_empty():
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	var at: Vector2i = _find(rows, focused)
	if at.x < 0:
		(rows[0][0] as Control).grab_focus()
		return true
	var target: Control = null
	if way.y != 0:
		var next: int = at.y + way.y
		if next < 0 or next >= rows.size():
			if repeat:
				return false
			next = (next + rows.size()) % rows.size()
		var row: Array = rows[next]
		target = row[mini(at.x, row.size() - 1)]
	else:
		var row: Array = rows[at.y]
		var next: int = at.x + way.x
		if next < 0 or next >= row.size():
			if repeat or row.size() < 2:
				return false
			next = (next + row.size()) % row.size()
		target = row[next]
	if target == focused:
		return false
	target.grab_focus()
	return true


## The rows with only what can take the focus now, none of them empty.
func _usable_rows() -> Array[Array]:
	var usable: Array[Array] = []
	for row: Array in _rows:
		var live: Array = []
		for control: Control in row:
			if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE \
					and not (control is BaseButton and (control as BaseButton).disabled):
				live.append(control)
		if not live.is_empty():
			usable.append(live)
	return usable


## Where `control` is in `rows`: x the column, y the row (-1 when it is in none).
static func _find(rows: Array[Array], control: Control) -> Vector2i:
	for y in rows.size():
		var at: int = rows[y].find(control)
		if at >= 0:
			return Vector2i(at, y)
	return Vector2i(-1, -1)


func _place_row() -> void:
	var left: float = row_left if row_left >= 0.0 else floorf((size.x - _row.width_now()) * 0.5)
	_row.position = Vector2(left, size.y - ActionRowScript.height() - ROW_MARGIN)
