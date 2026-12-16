extends Node
## Per-player UI focus: one autoload ("UIFocus") that lets every player move
## through their own panel with their own device, because Godot has only one
## global focus.
##
## A panel belongs to one player. The owner opens it with the controls it
## offers, in order; from then on only that player's input moves its focus:
##
##     UIFocus.open(player, [resume_button, options_button])
##     UIFocus.activated.connect(_on_activated)  # (player, control)
##
## The panel (or a widget) listens to the signals and checks that the player is
## its owner. This service never calls `grab_focus` and never reads `Input`: it
## asks `PlayerInput` by player index, so a panel open for player 2 ignores
## players 1, 3 and 4 completely, and a closed panel costs nothing. Opening
## never pauses the game, and no player ever waits for another.
##
## Controls: every seat moves through one menu stepper (core/ui_focus/menu_stepper.gd, the owner,
## 2026-12-16): the left stick, the d-pad (`quick_*`) and the move keys together, one step a poll
## in the dominant direction, again after a moment held and then quickly while held. Up and left go
## to the previous control, down and right to the next; a list opened with an `Axis` (`open`'s
## `axis`: VERTICAL or HORIZONTAL) hears only its own axis. A fresh push wraps round from the last
## control to the first (and back); a held repeat stops at the end (`move_focus`'s `wrap`). `accept`
## (A) activates the focused control, `back` (B) cancels, `alternate` (X) sends `alternate` and
## `extra` (Y; R) sends `extra` for the focused control, `page_prev` / `page_next` (LB, RB) send
## `paged`, and LT / RT (`staff_4` / `staff_2`) send `jumped`, a long list's page of one screen. A
## panel laid out in two dimensions gives a navigator (`set_navigator`): each move asks it for the
## control in that direction first, and only when it has none does the move go to the previous or
## next control (`is_repeating` tells a navigator whether the move is a held repeat, which should
## not wrap). `focus(player, control)` jumps straight to a control. Presses come from PlayerInput's
## press counter, so even a tap released within one frame is not lost, and a button or direction
## already held when the panel opens (the one that opened it) does nothing until it is let go and
## pressed again.
##
## While a panel is open its owner's gameplay input is captured
## (PlayerInput.set_captured): the wizard does not walk or cast a staff, and
## gameplay needs no check of its own. The other players are not affected.
##
## A control can take focus when it is valid, visible in the tree (a hidden
## parent counts; a control not in the tree uses its own `visible`) and does not
## have `disabled` set. Its `focus_mode` is ignored, since Godot's focus is
## never used. The focused control is checked again every frame and before
## each activation: if it was disabled, hidden or freed, focus moves on to the
## next usable control (or to none) and nothing is activated for it. Nothing
## here allocates per frame.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")

## Which directions a panel hears (`open`'s `axis`): all four (a panel in two dimensions, or a
## list that takes either), or only up and down (a list down the screen) or left and right (a row).
enum Axis { BOTH, VERTICAL, HORIZONTAL }

const MAX_PLAYERS: int = InputManagerScript.MAX_PLAYERS
## Returned by focus_index() where nothing is focused.
const NO_FOCUS: int = -1

## A (Space) activates and B (Q) goes back, as on most gamepads (staffs A6a); X (J) is the
## panel's second action on the focused control, LB and RB (Z, C) page (staffs B8).
const ACTIVATE: StringName = &"accept"
const CANCEL: StringName = &"back"
const ALTERNATE: StringName = &"alternate"
## Y (R): the panel's third action on the focused control (the reward menu's reroll).
const EXTRA: StringName = &"extra"
const PAGE_PREV: StringName = &"page_prev"
const PAGE_NEXT: StringName = &"page_next"
## LT and RT (Q or L, J): a long list's page of one screen back and on (`jumped`).
const JUMP_PREV: StringName = &"staff_4"
const JUMP_NEXT: StringName = &"staff_2"
## `open`'s `axis` left out: BOTH for a new panel, the one it had for a replacing one.
const KEEP_AXIS: int = -1
## The axes the stepper reads, by `Axis`.
const AXES: Array[Vector2] = [MenuStepperScript.BOTH, MenuStepperScript.VERTICAL, MenuStepperScript.HORIZONTAL]
## Every button read while a panel is open (the directions are the stepper's; the d-pad never
## walks, the owner, 2026-11-20, but in a menu it steps the focus as the stick does).
const WATCHED: Array[StringName] = [
	&"accept", &"back", &"alternate", &"extra", &"page_prev", &"page_next", &"staff_4", &"staff_2",
]

## A panel opened for `player`.
signal opened(player: int)
## A panel closed (by close(), or because the player's device left).
signal closed(player: int)
## `control` is now the focused control of `player`'s panel.
signal focus_changed(player: int, control: Control)
## `player` activated `control`.
signal activated(player: int, control: Control)
## `player` asked to go back. The panel decides what that means (usually close()).
signal cancelled(player: int)
## `player` pressed the second action (`alternate`, X) on `control`. The panel decides what it does.
signal alternate(player: int, control: Control)
## `player` pressed the third action (`extra`, Y) on `control`. The panel decides what it does.
signal extra(player: int, control: Control)
## `player` paged: -1 for `page_prev`, +1 for `page_next`. The panel decides what it does.
signal paged(player: int, step: int)
## `player` jumped: -1 for LT, +1 for RT. A long list moves its focus by one screen; the panel
## decides what it does.
signal jumped(player: int, step: int)

## The input manager and the event bus. Only tests set these, before adding the
## node, to use their own; otherwise the "PlayerInput" and "Events" autoloads.
var input: InputManagerScript = null
var events: EventsScript = null

## Per player: the controls of the open panel (empty when closed).
var _controls: Array[Array] = []
var _open: Array[bool] = []
var _focus: Array[int] = []
## Per player: action -> PlayerInput's press count at the last poll.
var _seen: Array[Dictionary] = []
## Per player: the open panel's navigator (see `set_navigator`), or an empty Callable.
var _navigators: Array[Callable] = []
## Per player: the menu stepper, and the axes of the open panel (`AXES`).
var _steppers: Array[MenuStepperScript] = []
var _axes: Array[Vector2] = []


func _init() -> void:
	# The pause menu is worked while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for player in MAX_PLAYERS:
		var controls: Array = []
		_controls.append(controls)
		_open.append(false)
		_focus.append(NO_FOCUS)
		var seen: Dictionary = {}
		for action in WATCHED:
			seen[action] = 0
		_seen.append(seen)
		_navigators.append(Callable())
		_steppers.append(MenuStepperScript.new())
		_axes.append(MenuStepperScript.BOTH)


func _ready() -> void:
	if input == null:
		input = get_node_or_null("/root/PlayerInput") as InputManagerScript
	if events == null:
		events = EventBus.of(self)
	if events != null:
		events.device_left.connect(_on_device_left)


func _process(delta: float) -> void:
	poll(delta)


## Read the input of every player with an open panel and act on new presses
## since the last poll, `delta` seconds after it (a held direction repeats by it). Called every
## frame by _process; tests call it directly.
func poll(delta: float = 0.0) -> void:
	if input == null:
		return
	for player in MAX_PLAYERS:
		if _open[player]:
			_poll_player(player, delta)


## Open `player`'s panel with these controls, in order, and focus the first one
## that can take focus, and capture the player's gameplay input. Returns false
## for a bad index, no controls, or a player with no joined device (such a panel
## could never be driven or closed). Opening a panel that is already open
## replaces it: `closed` is sent for the old one, then `opened` for the new one; a direction held
## through the replacing keeps stepping. `axis` says which directions the panel hears (`Axis`); left
## out, a new panel hears every direction and a replacing one keeps the axis it had.
func open(player: int, controls: Array[Control], axis: int = KEEP_AXIS) -> bool:
	if not _valid(player) or controls.is_empty():
		return false
	if input == null or not input.is_joined(player):
		return false
	var replacing: bool = _open[player]
	if replacing:
		# Replacing the panel keeps its navigator: a panel that opens again with new controls
		# (a list that grew) is still the same panel.
		var navigator: Callable = _navigators[player]
		close(player)
		_navigators[player] = navigator
	_controls[player].clear()
	_controls[player].append_array(controls)
	_open[player] = true
	_focus[player] = NO_FOCUS
	if axis >= 0 and axis < AXES.size():
		_axes[player] = AXES[axis]
	elif not replacing:
		_axes[player] = AXES[Axis.BOTH]
	_prime(player, not replacing)
	input.set_captured(player, true)
	opened.emit(player)
	_focus_first(player)
	return true


## Close `player`'s panel. Returns false if it was not open.
func close(player: int) -> bool:
	if not is_open(player):
		return false
	_open[player] = false
	_focus[player] = NO_FOCUS
	_controls[player].clear()
	_navigators[player] = Callable()
	if input != null:
		input.set_captured(player, false)
	closed.emit(player)
	return true


func is_open(player: int) -> bool:
	return _valid(player) and _open[player]


## The focused control of `player`, or null.
func focused(player: int) -> Control:
	var index: int = focus_index(player)
	if index == NO_FOCUS or not is_instance_valid(_controls[player][index]):
		return null
	return _controls[player][index] as Control


func focus_index(player: int) -> int:
	return _focus[player] if _valid(player) else NO_FOCUS


## Move `player`'s focus one step: +1 to the next control, -1 to the previous. With `wrap`
## (a fresh push) it goes round from the last to the first and back; without (a held repeat) it
## stops at the end. Does nothing if the panel is closed or no control can take focus.
func move_focus(player: int, step: int, wrap: bool = true) -> void:
	if not is_open(player) or step == 0:
		return
	var count: int = _controls[player].size()
	var index: int = _focus[player]
	if index == NO_FOCUS and step < 0 and wrap:
		index = 0
	for _attempt in count:
		index += signi(step)
		if index < 0 or index >= count:
			if not wrap:
				return
			index = posmod(index, count)
		if _can_focus(_controls[player][index]):
			_set_focus(player, index)
			return


## Whether `player`'s move being made now is a held repeat (a navigator asks, so that a repeat
## stops at an edge instead of wrapping round).
func is_repeating(player: int) -> bool:
	return _valid(player) and _steppers[player].is_repeat()



## Give `player`'s open panel a navigator: `navigator.call(control, direction)` (the focused
## control, or null, and a Vector2i step) returns the control to move to, or null to let the
## move go to the previous or next control as usual. A control it returns that is not in the
## panel or cannot take focus counts as null. Cleared when the panel closes; kept when it is
## opened again with new controls. An empty Callable removes it.
func set_navigator(player: int, navigator: Callable) -> void:
	if is_open(player):
		_navigators[player] = navigator


## Move `player`'s focus straight to `control`. False when the panel is closed or `control`
## is not one of its controls or cannot take focus.
func focus(player: int, control: Control) -> bool:
	if not is_open(player) or control == null:
		return false
	var at: int = _controls[player].find(control)
	if at < 0 or not _can_focus(control):
		return false
	_set_focus(player, at)
	return true


## Activate the focused control of `player`, as if the activate button was
## pressed. Does nothing if the panel is closed or nothing is focused. If the
## focused control can no longer take focus, nothing is activated and focus
## moves on to the next usable control instead (the player sees it, then
## presses again).
func activate(player: int) -> void:
	if not is_open(player):
		return
	var control: Control = focused(player)
	if control == null or not _can_focus(control):
		_revalidate(player)
		return
	activated.emit(player, control)


## Ask to go back, as if the cancel button was pressed.
func cancel(player: int) -> void:
	if is_open(player):
		cancelled.emit(player)


func _valid(player: int) -> bool:
	return player >= 0 and player < MAX_PLAYERS


func _poll_player(player: int, delta: float) -> void:
	# The move first, so a button pressed in the same poll lands on the control moved to.
	var step: Vector2i = _steppers[player].poll(input, player, delta, _axes[player])
	if step != Vector2i.ZERO and not _navigate(player, step):
		move_focus(player, -1 if step.x < 0 or step.y < 0 else 1, not _steppers[player].is_repeat())
	var seen: Dictionary = _seen[player]
	for action in WATCHED:
		var count: int = input.get_press_count(player, action)
		var presses: int = count - int(seen[action])
		seen[action] = count
		# An earlier press in this poll may have closed or replaced the panel.
		for _press in presses:
			if not _open[player]:
				break
			if action == ACTIVATE:
				activate(player)
			elif action == CANCEL:
				cancel(player)
			elif action == ALTERNATE:
				_alternate(player)
			elif action == EXTRA:
				_extra(player)
			elif action == PAGE_PREV or action == PAGE_NEXT:
				paged.emit(player, -1 if action == PAGE_PREV else 1)
			elif action == JUMP_PREV or action == JUMP_NEXT:
				jumped.emit(player, -1 if action == JUMP_PREV else 1)
	# After the presses, so a press never lands on a control the player has not
	# seen focused.
	_revalidate(player)


## The second action on the focused control, checked like `activate`.
func _alternate(player: int) -> void:
	var control: Control = focused(player)
	if control == null or not _can_focus(control):
		_revalidate(player)
		return
	alternate.emit(player, control)


## The third action on the focused control, checked like `activate`.
func _extra(player: int) -> void:
	var control: Control = focused(player)
	if control == null or not _can_focus(control):
		_revalidate(player)
		return
	extra.emit(player, control)


## Ask the panel's navigator where `direction` goes; true when it moved the focus.
func _navigate(player: int, direction: Vector2i) -> bool:
	var navigator: Callable = _navigators[player]
	if not navigator.is_valid():
		return false
	var target: Variant = navigator.call(focused(player), direction)
	return target is Control and focus(player, target as Control)


## Remember the press counts now, so presses from before the panel opened (and a
## button still held from then) are not acted on. `with_stepper`: the stepper too, so a direction
## held from then does nothing (not when a panel is replaced: a held direction steps on).
func _prime(player: int, with_stepper: bool) -> void:
	var seen: Dictionary = _seen[player]
	for action in WATCHED:
		seen[action] = input.get_press_count(player, action)
	if with_stepper:
		_steppers[player].prime(input, player)


## If the focused control can no longer take focus (disabled, hidden, freed),
## move focus to the next usable control, or to none.
func _revalidate(player: int) -> void:
	if not is_open(player):
		return
	var index: int = _focus[player]
	if index == NO_FOCUS or _can_focus(_controls[player][index]):
		return
	var count: int = _controls[player].size()
	for step in range(1, count):
		var next: int = (index + step) % count
		if _can_focus(_controls[player][next]):
			_set_focus(player, next)
			return
	_focus[player] = NO_FOCUS


func _focus_first(player: int) -> void:
	for index in _controls[player].size():
		if _can_focus(_controls[player][index]):
			_set_focus(player, index)
			return


func _set_focus(player: int, index: int) -> void:
	if _focus[player] == index:
		return
	_focus[player] = index
	focus_changed.emit(player, _controls[player][index])


## Takes a Variant because a stored control may have been freed since.
func _can_focus(candidate: Variant) -> bool:
	if not is_instance_valid(candidate):
		return false
	var control: Control = candidate
	var shown: bool = control.is_visible_in_tree() if control.is_inside_tree() else control.visible
	if not shown:
		return false
	var disabled: Variant = control.get(&"disabled")
	return disabled != true


func _on_device_left(player: int, _device: int) -> void:
	close(player)
