extends RefCounted
## The developer menu's combo (the owner, 2026-12-09: "Everywhere, behind a hidden combo"), pure: a
## hold nobody does by accident. On a gamepad Back and Start (the `inventory` and `pause` actions,
## Select and Start) held together for `HOLD_SECONDS`; on the keyboard one of `KEYS` (F12; F8 on the
## web, whose browsers take F12) held as long. Per seat; it fills once a hold and not again until
## the hold is let go.
##
## **Back's and Start's own presses** (`gate`): on a gamepad, in play with no menu of the seat's open,
## each acts as it is let go, and only when the other was not held meanwhile; so a press of either
## alone still opens its menu (the Select menu, the pause menu), a moment later, and the combo opens
## neither. Within a menu, on the keyboard and on a virtual device (a bot, a test's), they act on the
## press as ever. Why: holding both cannot start at once, so acting on the press would open the
## first's menu (the pause menu stopping everyone) before the combo is known; acting as let go costs
## only the press's length, and only where the press would open a menu.

const HOLD_SECONDS: float = 2.0
const KEYS: Array[Key] = [KEY_F12, KEY_F8]
const SEATS: int = 4
## The two buttons, a bit each.
const PAUSE: int = 1
const SELECT: int = 2
const BOTH: int = PAUSE | SELECT

## By seat: how long its hold has lasted, presses held back until let go, and whether its two
## buttons were held together since both were last up (`_spoiled`, a bit a seat) or its hold filled
## and is not let go yet (`_latched`).
var _held: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _pending: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _spoiled: int = 0
var _latched: int = 0


## Seat `seat`'s presses to act on now, of `pressed` (PAUSE, SELECT bits pressed since the last
## poll), with `held` the bits held now: `pad` for a gamepad's seat, `free` when a press would open a
## menu (in play, no menu of the seat's open). See the class doc.
func gate(seat: int, pad: bool, free: bool, pressed: int, held: int) -> int:
	if seat < 0 or seat >= SEATS:
		return pressed
	var bit: int = 1 << seat
	if (held | pressed) & BOTH == BOTH:
		# Both down together (or one pressed while the other is down): the combo's, never a menu's.
		_spoiled |= bit
	var out: int = 0
	if not pad or not free:
		_pending[seat] = 0
		out = pressed
	elif _spoiled & bit != 0:
		_pending[seat] = 0
	else:
		var waiting: int = _pending[seat] | pressed
		out = waiting & ~held
		_pending[seat] = waiting & held
	if held & BOTH == 0:
		_spoiled &= ~bit
	return out


## Seat `seat` holds the combo now (`holding`) and may open the menu (`may`), `delta` seconds since the
## last call: true once, as the hold fills. A hold that may not open the menu does not fill.
func hold(seat: int, holding: bool, may: bool, delta: float) -> bool:
	if seat < 0 or seat >= SEATS:
		return false
	var bit: int = 1 << seat
	if not holding:
		_latched &= ~bit
		_held[seat] = 0.0
		return false
	if not may or _latched & bit != 0:
		_held[seat] = 0.0
		return false
	_held[seat] += maxf(delta, 0.0)
	if _held[seat] < HOLD_SECONDS:
		return false
	_held[seat] = 0.0
	_latched |= bit
	return true


## True when seat `seat`'s gate and hold, with `held` (PAUSE and SELECT bits) down now and no new
## press, would change nothing: no press waiting, not spoiled, latched or filling, and not both held.
func is_idle(seat: int, held: int) -> bool:
	if seat < 0 or seat >= SEATS:
		return true
	var bit: int = 1 << seat
	return _pending[seat] == 0 and (_spoiled | _latched) & bit == 0 and _held[seat] == 0.0 and held & BOTH != BOTH


## How full seat `seat`'s hold is, 0 to 1.
func share(seat: int) -> float:
	return clampf(_held[seat] / HOLD_SECONDS, 0.0, 1.0) if seat >= 0 and seat < SEATS else 0.0


## Whether `keycode` is one of the keyboard's keys for it.
static func is_key(keycode: int) -> bool:
	return KEYS.has(keycode)
