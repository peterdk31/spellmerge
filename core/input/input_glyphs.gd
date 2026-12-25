extends RefCounted
## Which button shows an action, for each kind of controller: the data behind every
## "press this" glyph. Pure lookup, no state and no nodes.
##
## A player's glyph kind (`PlayerInput.glyph_kind(player)`) says what they hold: the keyboard,
## the keyboard with the mouse aiming, or a gamepad of one family. `glyph(kind, action)`
## answers with a Dictionary the drawing widget (`hud/widgets/action_glyph.gd`) reads:
##
##     {"shape": Shape.FACE, "label": "X", "color": Color(...)}
##
## The buttons are the first binding of each action in project.godot, per family. Godot
## numbers face buttons by place (bottom, right, left, top), so one action sits on the same
## place on every pad and only the label changes: Xbox A/B/X/Y, PlayStation cross, circle,
## square, triangle, Switch B/A/Y/X. The glyph shows what is printed on the pad.

## What the player holds.
enum Kind { KEYBOARD, KEYBOARD_MOUSE, XBOX, PLAYSTATION, SWITCH, GAMEPAD }
## How a glyph is drawn: a key cap with its label, a round face button with a letter, a
## round PlayStation button with a symbol (label is `cross`, `circle`, `square` or
## `triangle`), a shoulder button (a bumper, or Start and Back), a trigger, or the mouse with
## its left button lit, or the d-pad with one arm lit (label `up`, `right`, `down` or `left`) or
## none (label `all`: the whole d-pad, `DPAD`), or a thumbstick (label `L` or `R`: `LEFT_STICK`,
## `RIGHT_STICK`). The mouse's label is `LMB`, `RMB`, or `aim` (no button lit: the mouse moved).
enum Shape { KEY, FACE, SYMBOL, SHOULDER, MOUSE, TRIGGER, DPAD, STICK }

const FACE_GREEN: Color = Color(0.36, 0.72, 0.4)
const FACE_RED: Color = Color(0.86, 0.3, 0.3)
const FACE_BLUE: Color = Color(0.3, 0.52, 0.9)
const FACE_YELLOW: Color = Color(0.92, 0.76, 0.25)
const PLAIN: Color = Color(0.82, 0.84, 0.88)
const PS_CROSS: Color = Color(0.5, 0.65, 0.95)
const PS_CIRCLE: Color = Color(0.92, 0.4, 0.4)
const PS_SQUARE: Color = Color(0.88, 0.55, 0.8)
const PS_TRIANGLE: Color = Color(0.4, 0.8, 0.65)

const NO_GLYPH: Dictionary = {"shape": Shape.KEY, "label": "?", "color": PLAIN}

const _KEYS: Dictionary = {
	&"staff_1": "Space", &"staff_2": "J", &"staff_3": "K", &"staff_4": "Q", &"accept": "Enter", &"back": "E",
	&"alternate": "X", &"pause": "Esc", &"join": "Enter",
	&"move_up": "W", &"move_down": "S", &"move_left": "A", &"move_right": "D", &"page_prev": "Z", &"page_next": "C",
	&"extra": "R", &"kind_prev": "PgUp", &"kind_next": "PgDn", &"take": "F", &"inventory": "Tab", &"map": "M",
	&"quick_up": "1", &"quick_right": "2", &"quick_down": "3", &"quick_left": "4", &"dpad": "1-4",
	&"left_stick": "WASD", &"dpad_move": "WASD",
}
## Not an action: the whole d-pad (all four `quick_*` arms), for a hint such as the map's "Move
## teleport target"; on the keyboard the four keys, "1-4".
const DPAD: StringName = &"dpad"
## Not actions: the sticks and the d-pad as a whole for moving, for hints such as "move" and "aim"
## (a menu's "d-pad: move", play's "left stick: move", "right stick: aim"). On the keyboard the left
## stick and the moving d-pad are the move keys, "WASD" (the arrows move too), and the right stick is
## the mouse (`aim`), with or without the mouse aiming now: the mouse is how the keyboard aims. Unlike
## `DPAD` (the four quick slots, "1-4" on the keyboard), `DPAD_MOVE` is the d-pad as arrows.
const LEFT_STICK: StringName = &"left_stick"
const RIGHT_STICK: StringName = &"right_stick"
const DPAD_MOVE: StringName = &"dpad_move"
## The d-pad arms' labels, by action.
const _ARMS: Dictionary = {&"quick_up": "up", &"quick_right": "right", &"quick_down": "down", &"quick_left": "left", &"dpad": "all"}

## Name fragments (lower case) of a gamepad's name, per family.
## Browsers name a pad like "Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)",
## so the vendor ids (Microsoft 045e, Sony 054c, Nintendo 057e) are matched too.
const _XBOX_NAMES: Array[String] = ["xbox", "x-box", "xinput", "microsoft", "vendor: 045e"]
const _PLAYSTATION_NAMES: Array[String] = ["playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "vendor: 054c"]
const _SWITCH_NAMES: Array[String] = ["nintendo", "switch", "joy-con", "joycon", "pro controller", "vendor: 057e"]


## The family of a gamepad from the name the system gives it (`Input.get_joy_name`).
static func kind_of_pad(joy_name: String) -> int:
	var lower: String = joy_name.to_lower()
	for fragment in _XBOX_NAMES:
		if lower.contains(fragment):
			return Kind.XBOX
	for fragment in _PLAYSTATION_NAMES:
		if lower.contains(fragment):
			return Kind.PLAYSTATION
	for fragment in _SWITCH_NAMES:
		if lower.contains(fragment):
			return Kind.SWITCH
	return Kind.GAMEPAD


static func is_pad(kind: int) -> bool:
	return kind >= Kind.XBOX


## How to draw `action` for `kind`; NO_GLYPH for an action with no button.
static func glyph(kind: int, action: StringName) -> Dictionary:
	if kind == Kind.KEYBOARD_MOUSE and action == &"staff_2":
		return {"shape": Shape.MOUSE, "label": "LMB", "color": PLAIN}
	if kind == Kind.KEYBOARD_MOUSE and action == &"staff_3":
		return {"shape": Shape.MOUSE, "label": "RMB", "color": PLAIN}
	if action == RIGHT_STICK and not is_pad(kind):
		return {"shape": Shape.MOUSE, "label": "aim", "color": PLAIN}
	if not is_pad(kind):
		if _KEYS.has(action):
			return {"shape": Shape.KEY, "label": _KEYS[action], "color": PLAIN}
		return NO_GLYPH
	match action:
		&"accept", &"join", &"take":
			return _face(kind, 0)
		&"back":
			return _face(kind, 1)
		&"alternate":
			return _face(kind, 2)
		&"extra", &"map":
			return _face(kind, 3)
		&"kind_prev":
			return {"shape": Shape.DPAD, "label": "left", "color": PLAIN}
		&"kind_next":
			return {"shape": Shape.DPAD, "label": "right", "color": PLAIN}
		&"quick_up", &"quick_right", &"quick_down", &"quick_left", &"dpad":
			return {"shape": Shape.DPAD, "label": _ARMS[action], "color": PLAIN}
		&"dpad_move":
			return {"shape": Shape.DPAD, "label": "all", "color": PLAIN}
		&"left_stick":
			return {"shape": Shape.STICK, "label": "L", "color": PLAIN}
		&"right_stick":
			return {"shape": Shape.STICK, "label": "R", "color": PLAIN}
		&"pause":
			var start: String = "Options" if kind == Kind.PLAYSTATION else ("+" if kind == Kind.SWITCH else "Menu")
			return {"shape": Shape.SHOULDER, "label": start, "color": PLAIN}
		&"inventory":
			var select: String = "Create" if kind == Kind.PLAYSTATION else ("-" if kind == Kind.SWITCH else "View")
			return {"shape": Shape.SHOULDER, "label": select, "color": PLAIN}
		&"page_prev", &"staff_3":
			return _bumper(kind, false)
		&"page_next", &"staff_1":
			return _bumper(kind, true)
		&"staff_2":
			return _trigger(kind, true)
		&"staff_4":
			return _trigger(kind, false)
	return NO_GLYPH


## A bumper: LB / RB, L1 / R1, L / R.
static func _bumper(kind: int, right: bool) -> Dictionary:
	var label: String = "R1" if kind == Kind.PLAYSTATION else ("R" if kind == Kind.SWITCH else "RB")
	if not right:
		label = "L1" if kind == Kind.PLAYSTATION else ("L" if kind == Kind.SWITCH else "LB")
	return {"shape": Shape.SHOULDER, "label": label, "color": PLAIN}


## A trigger: LT / RT, L2 / R2, ZL / ZR.
static func _trigger(kind: int, right: bool) -> Dictionary:
	var label: String = "R2" if kind == Kind.PLAYSTATION else ("ZR" if kind == Kind.SWITCH else "RT")
	if not right:
		label = "L2" if kind == Kind.PLAYSTATION else ("ZL" if kind == Kind.SWITCH else "LT")
	return {"shape": Shape.TRIGGER, "label": label, "color": PLAIN}


## A face button by place: 0 bottom, 1 right, 2 left, 3 top (Godot's JoyButton 0 to 3).
static func _face(kind: int, place: int) -> Dictionary:
	if kind == Kind.PLAYSTATION:
		var symbols: Array[String] = ["cross", "circle", "square", "triangle"]
		var colors: Array[Color] = [PS_CROSS, PS_CIRCLE, PS_SQUARE, PS_TRIANGLE]
		return {"shape": Shape.SYMBOL, "label": symbols[place], "color": colors[place]}
	if kind == Kind.SWITCH:
		var letters: Array[String] = ["B", "A", "Y", "X"]
		return {"shape": Shape.FACE, "label": letters[place], "color": PLAIN}
	var xbox_letters: Array[String] = ["A", "B", "X", "Y"]
	var xbox_colors: Array[Color] = [FACE_GREEN, FACE_RED, FACE_BLUE, FACE_YELLOW]
	return {"shape": Shape.FACE, "label": xbox_letters[place], "color": xbox_colors[place]}
