extends RefCounted
## The shared radial menu (items I5, docs/milestones/items.md): a ring of places round a hub,
## pointed at with the right stick or P1's mouse, with layers (enter a place, go back) and a hint
## row of button glyphs and verbs. The radial builder (`hud/builder/radial_builder.gd`) is built
## on it (the inventory used it until its tab became a list).
##
## It knows nothing of what the places hold: a host (a Control) owns the entries, says how the
## ring is laid out (`lay_out`: per place an entry number or NONE for a gap, and its width), and
## gets back which entry is pointed at. It draws into its host's canvas, from the host's `_draw`,
## so the host decides what lies over and under the ring; the hint glyphs are the host's children.
##
##     var menu := RadialMenu.new(self)              # the host Control
##     menu.make_hints([&"staff_2", &"back"])        # in the host's _ready, before bind (a second
##                                                   # row from a button on: make_hints(actions, 1))
##     menu.bind(input, player)                      # the PlayerInput node (or null), player 0-3
##     menu.center = ...; menu.hints_at = ...        # where the host lays it out
##     menu.lay_out(entries, widths)                 # the first place sits at the top
##     menu.point_at(menu.pick_on_ring(menu.aim()), clock)
##
## Drawn in the flat "Rail" look (HUD redesign H5b): the thin face in its body role following the
## Text size (`UiText`), words over the game in the thin face's one-pixel outline, the ring and the
## pointer hairlines, the group arcs an accent thin, the hub a glass disc and the hint row slim chips.
##
## Angles are ring angles: 0 is up, clockwise, 0 to TAU. Pointing holds the pointed entry a little
## past its border (`STICKY_ANGLE`), so a wobbling thumb does not flicker between two entries.
## Nothing here allocates per frame but `lay_out`, `set_hints` and the layers.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const NONE: int = -1
## The ring, the hub in its middle and the arcs outside it (px).
const RING_RADIUS: float = 56.0
const HUB_RADIUS: float = 38.0
const ARC_OUT: float = 12.0
## The right stick points past this push.
const POINT_THRESHOLD: float = 0.5
## Hysteresis: the pointed entry stays pointed until the aim is this far (radians) past its
## border, at most STICKY_SHARE of its width, so a neighbour's middle always picks the neighbour.
const STICKY_ANGLE: float = 0.07
const STICKY_SHARE: float = 0.4
## P1's mouse points when it is this far from the ring's middle, up to the arcs and a margin.
const MOUSE_INNER: float = 10.0
const MOUSE_OUTER: float = 90.0
## The pointer line moves when the aim moved more than this (squared length).
const AIM_MOVED: float = 0.002
## The hint row: a glyph, GLYPH_GAP, its verb, VERB_GAP, the next glyph; a button that does
## nothing now is dimmed to DIM_ALPHA (and its verb drawn in DIM), never hidden. A second row
## (`make_hints`' `second_row`) sits ROW_GAP under the first.
const GLYPH_GAP: float = 2.0
const VERB_GAP: float = 6.0
const ROW_GAP: float = 2.0
const DIM_ALPHA: float = 0.4
const LINE: Color = Color("#4a4663")
const OUTLINE: Color = Color("#14121f")
const TEXT: Color = Color("#f4f1ea")
## The dimmest words (an empty slot, a verb that does nothing now): a step lighter than the Stone
## ramp's light, so they read on the light backdrop over bright floors too (the owner, 2026-11-27:
## readability first). The builder and the tree view take it from here.
const DIM: Color = Color("#a39fb8")
const GOLD: Color = Color("#f2c230")
## The thin face's one-pixel outline round words over the game (a size the glyph warm-up makes,
## `GlyphWarmup.THIN_SIZES`), the ring's hairline and the pointer's.
const FLAT_TEXT_OUTLINE: int = 2
const FLAT_RING: Color = Color(1.0, 1.0, 1.0, 0.22)
const FLAT_POINTER: Color = Color(0.949, 0.761, 0.188, 0.8)

## The player 0-3 it is for (`bind`).
var index: int = 0
## The ring's middle and the hint row's top left, in the host's own pixels (set by the host's
## layout); the mouse is read in the same pixels.
var center: Vector2 = Vector2.ZERO
var hints_at: Vector2 = Vector2.ZERO
## The entry pointed at, or NONE. A host that lays the ring out again keeps or drops it by
## writing it; written, it does not pop (`point_at` does) and the host redraws itself.
var pointed: int = NONE

var _host: Control = null
var _input: InputManagerScript = null
## The ring's places: per place its entry (NONE for a gap), its middle angle and its width.
var _entries: PackedInt32Array = PackedInt32Array()
var _angles: PackedFloat32Array = PackedFloat32Array()
var _widths: PackedFloat32Array = PackedFloat32Array()
## When `pointed` was last pointed at (the host's clock), for its pop.
var _pointed_at: float = -1.0
## The aim last drawn, so the pointer line follows the stick.
var _drawn_aim: Vector2 = Vector2.ZERO
## The entries entered, outermost first (`enter`, `back`).
var _path: PackedInt32Array = PackedInt32Array()
## The hint row: per button its glyph, verb, whether it does something now and where its verb sits.
var _hint_actions: Array[StringName] = []
var _hint_glyphs: Array[ActionGlyphScript] = []
var _hint_verbs: Array[String] = []
var _hint_live: Array[bool] = []
var _hint_text_x: PackedFloat32Array = PackedFloat32Array()
## Per button its row (0 or 1) and the first button of the second row (NONE: one row).
var _hint_row: PackedInt32Array = PackedInt32Array()
var _second_row: int = NONE


func _init(host: Control) -> void:
	_host = host


## The hint row's buttons, in order: one glyph each, a child of the host named "Hint_<action>"
## (a button shown twice: "Hint_<action>_<n>", its place). From button `second_row` on, the hints
## make a second row under the first (NONE: one row). Called once, before `bind`.
func make_hints(actions: Array[StringName], second_row: int = NONE) -> void:
	_second_row = second_row
	for action in actions:
		var glyph: ActionGlyphScript = ActionGlyphScript.new()
		glyph.name = "Hint_%s" % action
		if _host.has_node(NodePath(glyph.name)):
			glyph.name = "Hint_%s_%d" % [action, _hint_actions.size()]
		glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
		_host.add_child(glyph)
		_hint_actions.append(action)
		_hint_glyphs.append(glyph)
		_hint_verbs.append("")
		_hint_live.append(true)
		_hint_text_x.append(0.0)
		_hint_row.append(1 if second_row != NONE and _hint_actions.size() > second_row else 0)


## Connect the input manager (null: nothing points, and the glyphs use the autoload) for player
## `player`, and show the hint row's buttons for them.
func bind(input: InputManagerScript, player: int) -> void:
	_input = input
	index = player
	for at in _hint_glyphs.size():
		_hint_glyphs[at].bind(input)
		_hint_glyphs[at].show_action(index, _hint_actions[at])


# --- The ring ---------------------------------------------------------------------------

## Lay the ring out: per place its entry (NONE for a gap) and its share of the ring (any units:
## the shares are scaled to the whole ring). The first entry's middle sits at the top. With no
## width at all the ring is empty.
func lay_out(entries: PackedInt32Array, widths: PackedFloat32Array) -> void:
	assert(entries.size() == widths.size(), "one width a place")
	_entries = entries.duplicate()
	_angles.clear()
	_widths.clear()
	var total: float = 0.0
	for width in widths:
		total += width
	if total <= 0.0:
		_entries.clear()
		return
	var angle: float = 0.0
	var first: float = NAN
	for at in widths.size():
		var width: float = widths[at] / total * TAU
		_widths.append(width)
		_angles.append(angle + width * 0.5)
		if is_nan(first) and _entries[at] != NONE:
			first = angle + width * 0.5
		angle += width
	if is_nan(first):
		first = 0.0
	for at in _angles.size():
		_angles[at] = fposmod(_angles[at] - first, TAU)


## True when the ring has no place.
func is_empty() -> bool:
	return _entries.is_empty()


## The ring's places (copies on write: reading them allocates nothing): their entries (NONE for a
## gap), middle angles and widths, in radians.
func place_entries() -> PackedInt32Array:
	return _entries


func place_angles() -> PackedFloat32Array:
	return _angles


func place_widths() -> PackedFloat32Array:
	return _widths


## How wide (px, on the ring) the first entry's place is; 0 with none.
func place_room() -> float:
	for at in _entries.size():
		if _entries[at] != NONE:
			return _widths[at] * RING_RADIUS
	return 0.0


## The middle angle of entry `entry`'s place (0 when it has none).
func angle_of_entry(entry: int) -> float:
	var at: int = _entries.find(entry) if entry != NONE else NONE
	return _angles[at] if at >= 0 else 0.0


## The direction the stick must point to land on entry `entry` (zero when it is not on the ring).
func direction_to(entry: int) -> Vector2:
	var at: int = _entries.find(entry) if entry != NONE else NONE
	return direction_of(_angles[at]) if at >= 0 else Vector2.ZERO


## The point at ring angle `angle`, `radius` from the middle.
func tile_center(angle: float, radius: float) -> Vector2:
	return center + direction_of(angle) * radius


## The ring angle of a direction: 0 is up, clockwise, 0 to TAU.
static func angle_of(aim: Vector2) -> float:
	return fposmod(atan2(aim.x, -aim.y), TAU)


## The direction of a ring angle (the inverse of `angle_of`).
static func direction_of(angle: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle))


# --- Pointing ---------------------------------------------------------------------------

## Where the player points now: the right stick past `POINT_THRESHOLD`, else P1's mouse on the
## ring (`mouse_aim`), else zero.
func aim() -> Vector2:
	var stick: Vector2 = _input.menu_aim(index) if _input != null else Vector2.ZERO
	return stick if stick.length() >= POINT_THRESHOLD else mouse_aim()


## The right stick with how far it is pushed (0 to 1 past the dead zone), for pickers that read
## the push.
func stick_tilt() -> Vector2:
	return _input.menu_tilt(index) if _input != null else Vector2.ZERO


## P1's mouse as a pointing direction, or zero (other players, the mouse off the ring).
func mouse_aim() -> Vector2:
	if not uses_mouse():
		return Vector2.ZERO
	var offset: Vector2 = _host.get_local_mouse_position() - center
	var length: float = offset.length()
	return offset / length if length > MOUSE_INNER and length < MOUSE_OUTER else Vector2.ZERO


## P1's mouse from the ring's middle, in ring radii (1 on the ring), or zero (other players, the
## mouse off the ring and its arcs). For pickers that read how far out it is.
func mouse_reach() -> Vector2:
	if not uses_mouse():
		return Vector2.ZERO
	var offset: Vector2 = _host.get_local_mouse_position() - center
	return offset / RING_RADIUS if offset.length() < MOUSE_OUTER else Vector2.ZERO


## True when this player is on the keyboard and mouse (P1), and the host is in the tree.
func uses_mouse() -> bool:
	return _input != null and _input.device_of(index) == InputManagerScript.KEYBOARD and _host.is_inside_tree()


## Follow `aim` with the pointer line; true when it moved enough to redraw.
func follow(aim_now: Vector2) -> bool:
	if aim_now.distance_squared_to(_drawn_aim) <= AIM_MOVED:
		return false
	_drawn_aim = aim_now
	return true


## The aim the pointer line shows.
func drawn_aim() -> Vector2:
	return _drawn_aim


## The entry the ring has in direction `aim_now`, or NONE (zero aims at nothing).
func pick_on_ring(aim_now: Vector2) -> int:
	if aim_now == Vector2.ZERO:
		return NONE
	return pick_among(_entries, _angles, _widths, angle_of(aim_now))


## The entry at `angle` among places (their entries, NONE for a gap, middles and widths, in
## radians), or NONE; the pointed entry holds `STICKY_ANGLE` past its border. Pickers that lay
## places out their own way pick with this too.
func pick_among(entries: PackedInt32Array, angles: PackedFloat32Array, widths: PackedFloat32Array, angle: float) -> int:
	var picked: int = NONE
	for at in entries.size():
		var off: float = absf(fposmod(angle - angles[at] + PI, TAU) - PI)
		var half: float = widths[at] * 0.5
		if entries[at] != NONE and entries[at] == pointed:
			half += minf(STICKY_ANGLE, widths[at] * STICKY_SHARE)
		if off <= half:
			picked = entries[at]
			if picked == pointed:
				break
	return picked


## Point at `entry` (NONE lets go) at the host's clock `now`; true when that changed what is
## pointed at.
func point_at(entry: int, now: float) -> bool:
	if entry == pointed:
		return false
	pointed = entry
	_pointed_at = now
	return true


## Seconds since the pointed entry was pointed at, by the host's clock `now`.
func pointed_for(now: float) -> float:
	return now - _pointed_at


# --- Layers -----------------------------------------------------------------------------

## Enter entry `entry` (a sector whose own ring the host lays out next): pointing starts afresh.
## Like writing `pointed`, entering and going back do not pop; the host lays out and redraws.
func enter(entry: int) -> void:
	_path.append(entry)
	pointed = NONE


## Go back out one layer, pointing at the entry that was entered; false at the first layer.
func back() -> bool:
	if _path.is_empty():
		return false
	pointed = _path[_path.size() - 1]
	_path.resize(_path.size() - 1)
	return true


## Back to the first layer, pointing at nothing.
func leave_layers() -> void:
	_path.clear()
	pointed = NONE


## How many layers in (0: the first ring).
func depth() -> int:
	return _path.size()


## The entry entered last, or NONE on the first ring.
func entered() -> int:
	return _path[_path.size() - 1] if not _path.is_empty() else NONE


# --- The hint row -----------------------------------------------------------------------

## Lay the hint row out at `hints_at` for what the buttons do now: each button's verb and whether
## it does something (dimmed when not). Both as long as the row's buttons. `actions`, when given
## (as long too), are the buttons to show now in the places `make_hints` made (a keyboard presses
## another button for a place than a pad).
func set_hints(verbs: Array[String], live: Array[bool], actions: Array[StringName] = []) -> void:
	assert(verbs.size() == _hint_glyphs.size() and live.size() == _hint_glyphs.size(), "a verb and a flag a button")
	assert(actions.is_empty() or actions.size() == _hint_glyphs.size(), "a button a place")
	_hint_verbs.assign(verbs)
	_hint_live.assign(live)
	var x: float = hints_at.x
	var row_height: float = hint_row_height()
	for at in _hint_glyphs.size():
		var glyph: ActionGlyphScript = _hint_glyphs[at]
		if not actions.is_empty() and actions[at] != _hint_actions[at]:
			_hint_actions[at] = actions[at]
			glyph.show_action(index, actions[at])
		if at == _second_row:
			x = hints_at.x
		var top: float = hints_at.y + _hint_row[at] * (row_height + ROW_GAP)
		glyph.position = Vector2(x, top + floorf((row_height - glyph.custom_minimum_size.y) * 0.5))
		glyph.modulate.a = 1.0 if _hint_live[at] else DIM_ALPHA
		x += glyph.custom_minimum_size.x + GLYPH_GAP
		_hint_text_x[at] = x
		x += text_width(_hint_verbs[at]) + VERB_GAP


## The hint row's verbs, as shown (copies).
func hint_verbs() -> Array[String]:
	return _hint_verbs.duplicate()


## Whether each hint is live (lit) or dimmed, in the order of `hint_verbs` (for tests).
func hint_live() -> Array[bool]:
	return _hint_live.duplicate()


## The hint rows' place, from their first glyph to the end of their longest row's last verb.
func hints_rect() -> Rect2:
	var width: float = 0.0
	for at in _hint_verbs.size():
		if at == _hint_verbs.size() - 1 or at + 1 == _second_row:
			width = maxf(width, _hint_text_x[at] + text_width(_hint_verbs[at]) - hints_at.x)
	return Rect2(hints_at, Vector2(width, hint_height()))


## The hint rows' height: a slim chip's at the text size now, a row.
func hint_height() -> float:
	var rows: int = 2 if _second_row != NONE and _second_row < _hint_glyphs.size() else 1
	return hint_row_height() * rows + ROW_GAP * (rows - 1)


## One hint row's height: a slim chip's at the text size now.
func hint_row_height() -> float:
	return ActionGlyphScript.slim_height()


# --- Drawing (from the host's _draw) ------------------------------------------------------

## The ring's line.
func draw_ring_line() -> void:
	_host.draw_arc(center, RING_RADIUS, 0.0, TAU, 96, FLAT_RING, HudArt.A)


## The pointer line, from the hub towards the ring, where the aim last drawn points.
func draw_pointer() -> void:
	if _drawn_aim != Vector2.ZERO:
		_host.draw_line(center + _drawn_aim * (HUB_RADIUS + 2.0), center + _drawn_aim * (RING_RADIUS - 11.0), FLAT_POINTER, HudArt.A)


## An arc outside the ring round each run of neighbouring places whose entries share a group:
## `group_of(entry)` names an entry's group, `colors` holds each group's colour. A gap ends a run.
func draw_group_arcs(group_of: Callable, colors: Dictionary) -> void:
	var start: int = 0
	while start < _entries.size():
		if _entries[start] == NONE:
			start += 1
			continue
		var group: Variant = group_of.call(_entries[start])
		var end: int = start
		while end + 1 < _entries.size() and _entries[end + 1] != NONE and group_of.call(_entries[end + 1]) == group:
			end += 1
		var from: float = _angles[start] - _widths[start] * 0.5 + 0.03
		var to: float = _angles[end] + _widths[end] * 0.5 - 0.03
		if to < from:
			to += TAU
		_host.draw_arc(center, RING_RADIUS + ARC_OUT, from - PI * 0.5, to - PI * 0.5, 24, colors.get(group, LINE), HudArt.ACCENT)
		start = end + 1


## The hub: a disc of menu glass (`HudArt.GLASS_MENU`) with its light edge a hairline (the host
## writes in it).
func draw_hub() -> void:
	_host.draw_circle(center, HUB_RADIUS, Color(HudArt.INK, HudArt.GLASS_MENU))
	_host.draw_arc(center, HUB_RADIUS, 0.0, TAU, 72, HudArt.EDGE_TOP, HudArt.A)


## The hint row's verbs (the glyphs draw themselves).
func draw_hints() -> void:
	var row_height: float = hint_row_height()
	var y: float = hints_at.y + floorf((row_height - text_height()) * 0.5)
	for at in _hint_verbs.size():
		draw_text(_hint_verbs[at], Vector2(_hint_text_x[at], y + _hint_row[at] * (row_height + ROW_GAP)), TEXT if _hint_live[at] else DIM)


## The width of `text` in the thin face's body role at the Text size now.
func text_width(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x


## The height of a line of the words (`text_width`'s font and size), whole layout pixels.
func text_height() -> float:
	return ceilf(_font().get_height(_font_size()))


## Draw `text` with its top left at `at` (or centred on `at.x`), on the host, in an outline.
func draw_text(text: String, at: Vector2, color: Color, centered: bool = false) -> void:
	var font: Font = _font()
	var size: int = _font_size()
	var x: float = at.x - (text_width(text) * 0.5 if centered else 0.0)
	var baseline: Vector2 = Vector2(x, at.y + font.get_ascent(size))
	# On the picture's pixels: the thin face's advances are half a layout pixel (its own).
	baseline = Vector2(roundf(baseline.x * 2.0) * 0.5, roundf(baseline.y))
	_host.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, FLAT_TEXT_OUTLINE, OUTLINE)
	_host.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _font() -> Font:
	return UiText.font()


func _font_size() -> int:
	return UiText.size_of(UiText.Role.BODY)
