extends RefCounted
## The large map, one a seat (the owner, 2026-12-08: "Tap opens a full map"): the HUD's, polled by
## `panels.gd`. Its job is to tell a tap of the map's button from a hold, and to hold the large map's
## input; the pick on it is `map_picker.gd`'s and the drawing Feel's (`party_map_view.gd`).
##
## - **A tap or a hold of `map`** (Y; M on the keyboard): a press let go within TAP_SECONDS is a tap;
##   longer, a hold. The hold is the small peek, which Feel opens itself from the button held and
##   closes as it is let go, as before, and which picks nothing. A tap opens the large map, if the
##   seat was free for it both as it pressed and as it let go (`poll`'s `free`: in a room, no menu,
##   no pause menu, no boss intro) and the press was not spent elsewhere (`spoil`: on a pad Y also
##   steps an altar's action).
## - **While open** its seat's gameplay input is captured, as a menu's (`InputManager.set_captured`),
##   so its wizard stands still and its sticks are the map's: the d-pad, the left stick (or the arrows
##   and WASD) step the pick by the seat's own menu stepper (`step`, `core/ui_focus/menu_stepper.gd`,
##   primed as the map opens: one rule for every menu, a held push repeating, two arms at once one
##   way). Nobody else stops and nothing waits.
## - **Closed** by B (`back`), by a tap or a hold of `map` begun while it is open (as it is let go, so
##   that press never shows the peek), by a teleport asked (A), and at the moments the seat's
##   inventory closes (`close`: its pause press, a boss's intro, the wizard down or said anew, the run
##   left).
## - **Told to the view** (`map_full_shown`) as it opens and closes.
##
## View only: nothing here reaches the simulation (the teleport is the picker's command).

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")

const SEATS: int = 4
## The map's action (project.godot: Y, M on the keyboard).
const MAP_ACTION: StringName = &"map"
## The longest press that is still a tap, in seconds.
const TAP_SECONDS: float = 0.25

var events: EventsScript = null
var input: InputManagerScript = null
## By seat: open (1); how long the press of `map` under way has been held (-1: none); whether that
## press may open the large map (1) and whether it began with the map open (1); its menu stepper.
var _open: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _held_for: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])
var _press_free: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _press_open: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _steppers: Array[MenuStepperScript] = [MenuStepperScript.new(), MenuStepperScript.new(), MenuStepperScript.new(), MenuStepperScript.new()]


func bind(bus: EventsScript, input_manager: InputManagerScript) -> void:
	events = bus
	input = input_manager


## True while seat `seat`'s large map is open.
func is_open(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and _open[seat] != 0


## Seat `seat`'s poll, `delta` real seconds on: `pressed` says the map's button went down since the
## last poll, `held` that it is down now, `free` that the seat may open the large map now. Opens or
## closes it as the class doc says.
func poll(seat: int, pressed: bool, held: bool, free: bool, delta: float) -> void:
	if seat < 0 or seat >= SEATS:
		return
	if pressed:
		_held_for[seat] = 0.0
		_press_free[seat] = 1 if free else 0
		_press_open[seat] = _open[seat]
	elif _held_for[seat] >= 0.0 and held:
		_held_for[seat] += delta
	if _held_for[seat] < 0.0 or held:
		return
	# Let go (or tapped within one poll).
	var tap: bool = _held_for[seat] <= TAP_SECONDS
	_held_for[seat] = -1.0
	if _press_open[seat] != 0:
		close(seat)
	elif tap and free and _press_free[seat] != 0 and _open[seat] == 0:
		_set_open(seat, true)


## True while seat `seat` has no press of `map` under way (its tap or hold timed): a `poll` with no
## new press then does nothing (hud/README.md, "Work only on change").
func is_idle(seat: int) -> bool:
	return seat < 0 or seat >= SEATS or _held_for[seat] < 0.0


## The press of `map` under way for seat `seat` opens nothing (it was spent: an altar's step).
func spoil(seat: int) -> void:
	if seat >= 0 and seat < SEATS:
		_press_free[seat] = 0


## Close seat `seat`'s large map, if open.
func close(seat: int) -> void:
	if is_open(seat):
		_set_open(seat, false)


## Close every seat's.
func close_all() -> void:
	for seat in SEATS:
		close(seat)


## The step of seat `seat`'s open map this poll, `delta` real seconds on (Vector2i.ZERO: none): its
## menu stepper's (the d-pad, the left stick, the move keys; one way a poll, a held push repeating).
func step(seat: int, delta: float) -> Vector2i:
	if seat < 0 or seat >= SEATS or input == null or _open[seat] == 0:
		return Vector2i.ZERO
	return _steppers[seat].poll(input, seat, delta)


func _set_open(seat: int, open: bool) -> void:
	_open[seat] = 1 if open else 0
	if not open:
		# A press under way as it is closed (by B, a teleport, a boss's intro) opens nothing more.
		_held_for[seat] = -1.0
	if input != null:
		if open:
			# A push already held as it opens steps nothing until it is let go.
			_steppers[seat].prime(input, seat)
		input.set_captured(seat, open)
	if events != null:
		events.map_full_shown.emit(seat, open)
