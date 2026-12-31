extends Node2D
## Every actor's damage numbers, drawn in one place (props W5, docs/milestones/props.md): a child of
## Feel, top level (world space). Each actor's `DamageNumbers` look tells its hits
## (`damage_number_shown`); this keeps one pool of SLOTS numbers for the whole screen and draws them
## all in one `_draw`, so a room of 200 enemies in a storm of hits costs no node or label per number
## (the training dummy's performance fix of 2026-11-02, for every actor). When the pool is full the
## oldest number gives way.
##
## A number's text is written once, at the first step after its hit (a slot reused within the frame
## shows its last hit), and drawn glyph by glyph from a sheet of its font size's glyphs
## (`number_glyphs.gd`, made the first time a size is shown and kept): a whole string drawn is shaped
## and cached by the font as an object of its own, a glyph is not, so a storm makes no object per
## frame; and every glyph, outline and line is a region of the one page (`number_page.gd`), so the numbers of the
## usual sizes are one draw call however they overlap (the performance pass, 2026-11-23: with the screen split
## every view draws every number, and the font's own two textures made a call a change). Each rises from where its actor said for as
## long as it said, fading out, in whole pixels. Numbers one after the other start in three lanes
## (LANES: to the side and a line up from the one before), so the hits of one moment (a multicast)
## stay apart.
## A body's hits of less than SMALL that come one upon another (the Katana's storm, ten a second) are one
## number that counts up, a new one every JOIN seconds, not a heap of 0.4s.
## Its colour says what kind of hit it was: the element's own colour (`ElementBase.tint`, read once
## per element from the registry), white for a plain hit, HEAL_COLOR for a heal; a hit that took
## nothing (`spared`) is dim and struck through. A hit a ward took whole (`NUMBER_WARDED`, run loop
## RL7b) shows the ward's sign (`WARD_SIGN`, a small shield) in its element's colour in place of a
## number, rising as a number does.
##
## **What a body is weak to and resists** (docs/milestones/resistances.md, the owner's "A, the number
## itself" of 2026-12-28): a hit on a weak spot (`NUMBER_WEAK`) is WEAK_SIZE as big with its element's
## sign beside it (a shape, so it is not told by colour alone); a resisted one (`NUMBER_RESISTED`) is
## RESISTED_SIZE as big and dull, with nothing added, so a crowd gets quieter, not louder. Big numbers
## that would come over one another (a crowd hit at once) are moved up over each other (`_make_room`).
##
## The "Damage numbers" setting (`damage_numbers_changed`, the pause menu's) hides them all and
## shows none until it is on again. It is the view's only: nothing in the game reads this, and it
## runs on Feel's real clock (`step`).

## How many numbers may show at once on the whole screen.
const SLOTS: int = 128
## Over the shots and every flash, beside the reaction names.
const Z: int = 22
## The plain text: its font size, outline and outline colour (the dummy's labels').
const FONT_SIZE: int = 8
const OUTLINE: int = 3
const OUTLINE_COLOR: Color = Color(0.078, 0.071, 0.122, 1.0)
## The colours of a plain hit and of a heal (docs/STYLE.md; the heal cue's green).
const PLAIN_COLOR: Color = Color.WHITE
## A hit under SMALL is added to its body's number of the same look not JOIN seconds old, if it was one
## of these too (`_joined`), looked for at most ROOM_BACK numbers back.
const SMALL: float = 1.0
const JOIN: float = 0.3
const NOBODY: int = -1000000
const HEAL_COLOR: Color = Color(0.42, 0.89, 0.42, 1.0)
## How bright a hit that took nothing shows.
const SPARED_ALPHA: float = 0.7
## Where numbers one after the other start, from where their actor said, in pixels of plain text
## (scaled with the text): each lane a line above the one before and to the other side.
const LANES: PackedVector2Array = [Vector2(-5.0, 0.0), Vector2(5.0, -7.0), Vector2(0.0, -14.0)]
## The ward's sign (RL7b), a pixel a character: `X` its element's colour, `o` lighter, `.` none;
## drawn in its outline as the numbers are, a pixel per plain text size.
const WARD_SIGN: PackedStringArray = ["XXXXXXX", "XoooooX", "XoXXXoX", "XoXXXoX", ".XoXoX.", ".XoXoX.", "..XoX..", "...X..."]
## The sign's `.` and `o`, as code points (read with `unicode_at`: no string a pixel).
const SIGN_NONE: int = 46
const SIGN_LIGHT: int = 111
## How much lighter the sign's inner line is.
const WARD_LIGHT: float = 0.45
## A weak spot's number: how big, the gap between its sign and it (pixels of plain text), and how much
## lighter the sign's inner pixels are.
const WEAK_SIZE: float = 1.5
const WEAK_GAP: float = 2.0
const WEAK_LIGHT: float = 0.35
## A resisted hit's number: how big, and how far its colour goes toward DULL.
const RESISTED_SIZE: float = 0.75
const RESISTED_DULL: float = 0.6
const DULL: Color = Color(0.5, 0.48, 0.55, 1.0)
## How many numbers back a new weak spot's looks for one it would stand over, and the most of them it
## is moved up over.
const ROOM_BACK: int = 64
const ROOM_LINES: int = 3
## The registry folder the element cards are in.
const ELEMENT_FOLDER: StringName = &"spells"
## The characters a number is written in (`text_of`).
const GLYPHS: PackedStringArray = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "-"]

const EventsScript := preload("res://core/events/events.gd")
const NumberGlyphsScript := preload("res://gameplay/feel/number_glyphs.gd")
const NumberPageScript := preload("res://gameplay/feel/number_page.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## The bus (Feel's) and the registry the element colours come from (null: every hit plain).
var events: EventsScript = null
var registry: RegistryScript = null:
	set(value):
		registry = value
		_tints.clear()
## The setting: false hides every number and shows no new one.
var shown: bool = true

var _left: PackedFloat32Array = PackedFloat32Array()
var _seconds: PackedFloat32Array = PackedFloat32Array()
var _rise: PackedFloat32Array = PackedFloat32Array()
var _font_size: PackedInt32Array = PackedInt32Array()
var _start: PackedVector2Array = PackedVector2Array()
var _amount: PackedFloat32Array = PackedFloat32Array()
## Whose number of small hits a slot's is (NOBODY: not one), and its element and kind (`_joined`).
var _whose: PackedInt32Array = PackedInt32Array()
var _element: Array[StringName] = []
var _kind: Array[StringName] = []
var _colour: PackedColorArray = PackedColorArray()
## 1 for a number that took nothing (struck through).
var _spared: PackedByteArray = PackedByteArray()
## 1 for a ward's sign in place of a number (RL7b).
var _warded: PackedByteArray = PackedByteArray()
## A weak spot's sign's character codes (whole, and its lighter pixels); 0 for any other number.
var _sign: PackedInt32Array = PackedInt32Array()
var _sign_light: PackedInt32Array = PackedInt32Array()
## 1 for a number whose text is not written yet.
var _new: PackedByteArray = PackedByteArray()
var _text: PackedStringArray = PackedStringArray()
var _width: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
## Numbers showing, and whether a new one waits for its text.
var _live: int = 0
var _fresh: bool = false
## An element's colour by its id, read once from the registry.
var _tints: Dictionary[StringName, Color] = {}
var _font: Font = null
## The glyphs' sheet of each font size shown so far (`number_glyphs.gd`) and the page it is on, kept: the plain,
## the weak and the resisted sizes on one, any other on its own.
var _sheets: Dictionary[int, NumberGlyphsScript] = {}
var _pages: Dictionary[int, NumberPageScript] = {}
## Their sizes, smallest first: the numbers are drawn a size at a time.
var _sizes: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font
	# The sheets' pixels are premultiplied (`number_glyphs.gd`): drawn so, with `_tinted` colours.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend
	# Packed arrays are values: each is sized where it lives.
	_left.resize(SLOTS)
	_left.fill(0.0)
	_seconds.resize(SLOTS)
	_rise.resize(SLOTS)
	_font_size.resize(SLOTS)
	_start.resize(SLOTS)
	_amount.resize(SLOTS)
	_whose.resize(SLOTS)
	_whose.fill(NOBODY)
	_element.resize(SLOTS)
	_kind.resize(SLOTS)
	_colour.resize(SLOTS)
	_spared.resize(SLOTS)
	_warded.resize(SLOTS)
	_sign.resize(SLOTS)
	_sign_light.resize(SLOTS)
	_new.resize(SLOTS)
	_new.fill(0)
	_text.resize(SLOTS)
	_width.resize(SLOTS)
	# The plain sizes' page before the first hit, so the first number of each has its glyphs.
	_make_page(PackedInt32Array([_font_size_of(RESISTED_SIZE), _font_size_of(1.0), _font_size_of(WEAK_SIZE)]))
	if events != null:
		ViewLater.hear(events.damage_number_shown, show_number)
		ViewLater.hear(events.damage_numbers_changed, set_shown)


## Show or hide every number (the setting). Hiding ends the numbers showing.
func set_shown(on: bool) -> void:
	shown = on
	if on:
		return
	_left.fill(0.0)
	_live = 0
	_fresh = false
	queue_redraw()


## A hit's number (`damage_number_shown`; see the bus for each value). It takes the next slot, the
## oldest number when every slot shows one.
func show_number(actor: int, position: Vector2, amount: float, element: StringName, kind: StringName, rise: float, seconds: float, size: float) -> void:
	var warded: bool = kind == EventsScript.NUMBER_WARDED
	if not shown or (amount <= 0.0 and not warded) or seconds <= 0.0:
		return
	if amount < SMALL and _joined(actor, amount, element, kind):
		return
	var slot: int = _next
	_next = (_next + 1) % SLOTS
	_whose[slot] = actor if amount < SMALL and not warded else NOBODY
	_element[slot] = element
	_kind[slot] = kind
	if _left[slot] <= 0.0:
		_live += 1
	_left[slot] = seconds
	_seconds[slot] = seconds
	_rise[slot] = rise
	var weak: bool = kind == EventsScript.NUMBER_WEAK
	var resisted: bool = kind == EventsScript.NUMBER_RESISTED
	size *= WEAK_SIZE if weak else (RESISTED_SIZE if resisted else 1.0)
	_font_size[slot] = _font_size_of(size)
	if not _sheets.has(_font_size[slot]):
		_make_page(PackedInt32Array([_font_size[slot]]))
	_start[slot] = position + LANES[slot % LANES.size()] * size
	_amount[slot] = amount
	_colour[slot] = HEAL_COLOR if kind == EventsScript.NUMBER_HEAL else _tint_of(element)
	if resisted:
		_colour[slot] = _colour[slot].lerp(DULL, RESISTED_DULL)
	_sign[slot] = NumberGlyphsScript.sign_code(element, false) if weak else 0
	_sign_light[slot] = NumberGlyphsScript.sign_code(element, true) if weak else 0
	_spared[slot] = 1 if kind == EventsScript.NUMBER_SPARED else 0
	_warded[slot] = 1 if warded else 0
	_new[slot] = 1
	_fresh = true


## Adds a small hit of `amount` on `actor` to that body's number of small hits, while it is new: false when
## there is none to add it to.
func _joined(actor: int, amount: float, element: StringName, kind: StringName) -> bool:
	for back in range(1, ROOM_BACK + 1):
		var slot: int = posmod(_next - back, SLOTS)
		if _left[slot] <= 0.0 or _whose[slot] != actor or _element[slot] != element or _kind[slot] != kind:
			continue
		if _seconds[slot] - _left[slot] >= JOIN:
			return false
		_amount[slot] += amount
		_new[slot] = 1
		_fresh = true
		return true
	return false


## The font size of text `size` times the plain one.
static func _font_size_of(size: float) -> int:
	return maxi(roundi(float(FONT_SIZE) * size), 1)


## Move the numbers on by `real_delta` seconds (Feel's step): new ones get their text, old ones
## rise, fade and end. Draws again only while any shows.
func step(real_delta: float) -> void:
	if _live == 0:
		return
	if _fresh:
		_write_new()
	for slot in SLOTS:
		if _left[slot] <= 0.0:
			continue
		_left[slot] -= real_delta
		if _left[slot] <= 0.0:
			_left[slot] = 0.0
			_live -= 1
	queue_redraw()


## How many numbers show now (tests).
func live() -> int:
	return _live


## The texts of the numbers showing, oldest slot first (tests).
func shown_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for slot in SLOTS:
		if _left[slot] > 0.0:
			if _warded[slot] == 1:
				texts.append("ward")
			else:
				texts.append(_text[slot] if _new[slot] == 0 else text_of(_amount[slot]))
	return texts


## The colour the number in `slot` is drawn in, before it fades (tests).
func colour_of_slot(slot: int) -> Color:
	return _colour[slot]


## Whether the number in `slot` took nothing (tests).
func is_spared(slot: int) -> bool:
	return _spared[slot] == 1


## Whether the number in `slot` is a ward's sign (tests).
func is_warded(slot: int) -> bool:
	return _warded[slot] == 1


## Whether the number in `slot` has a weak spot's sign beside it (tests).
func has_sign(slot: int) -> bool:
	return _sign[slot] != 0


## The room the number in `slot` takes now, its sign and outline and all (tests; `_make_room`).
func room_of(slot: int) -> Rect2:
	var at: Vector2 = _at_of(slot)
	var before: float = _sign_room(slot)
	return Rect2(at.x - before, at.y - float(_font_size[slot]), _width[slot] + before, float(_font_size[slot] + OUTLINE - 1))


## The slot the next number takes (tests).
func next_slot() -> int:
	return _next


## A number's text: to a tenth (an atom's speck shows 0.3, a bolt 5).
static func text_of(amount: float) -> String:
	return ("%.1f" % amount).trim_suffix(".0")


func _write_new() -> void:
	_fresh = false
	# The oldest first, so each finds its room over those before it.
	for n in SLOTS:
		var slot: int = (_next + n) % SLOTS
		if _new[slot] == 0:
			continue
		_new[slot] = 0
		if _warded[slot] == 1:
			_text[slot] = ""
			_width[slot] = float(WARD_SIGN[0].length() * _sign_scale(slot))
			continue
		_text[slot] = text_of(_amount[slot])
		var width: float = 0.0
		for at in _text[slot].length():
			width += _font.get_char_size(_text[slot].unicode_at(at), _font_size[slot]).x
		_width[slot] = width
		if _sign[slot] != 0:
			_make_room(slot)


## Move the weak spot's number of `slot` up over each it would stand over of the ROOM_BACK before it, at
## most ROOM_LINES of them: the big ones of a crowd hit at once stay readable. The others keep the lanes only.
func _make_room(slot: int) -> void:
	for line in ROOM_LINES:
		var room: Rect2 = room_of(slot)
		var up: float = 0.0
		for back in range(1, ROOM_BACK + 1):
			var other: int = posmod(slot - back, SLOTS)
			if _left[other] > 0.0 and _sign[other] != 0 and _new[other] == 0 and room.intersects(room_of(other)):
				up = room.end.y - room_of(other).position.y
				break
		if up <= 0.0:
			return
		_start[slot].y -= up


## How wide the sign and its gap before `slot`'s number are (0: none).
func _sign_room(slot: int) -> float:
	if _sign[slot] == 0:
		return 0.0
	return _sheets[_font_size[slot]].advance_of(_sign[slot]) + WEAK_GAP


func _tint_of(element: StringName) -> Color:
	if element == &"":
		return PLAIN_COLOR
	if not _tints.has(element):
		var card := registry.get_resource(ELEMENT_FOLDER, element) as ElementBase if registry != null else null
		_tints[element] = Color(card.tint, 1.0) if card != null else PLAIN_COLOR
	return _tints[element]


## The numbers a size at a time, the smallest first (a weak spot's big ones stand over the rest), in slot
## order, each its outlines, then its glyphs (and a spared hit's line), all regions of its size's sheet:
## the same pixels as the font drawing them one by one with each glyph on a whole pixel, in a draw call a
## page (`pages_drawn_now`). A number whose sheet is not drawn yet (the frame its size is first shown)
## waits for it.
func _draw() -> void:
	for size: int in _sizes:
		var page: NumberPageScript = _pages[size]
		if page.ready_now():
			_draw_size(size, _sheets[size], page.get_texture())


func _draw_size(size: int, sheet: NumberGlyphsScript, texture: Texture2D) -> void:
	for slot in SLOTS:
		if _left[slot] <= 0.0 or _new[slot] == 1 or _font_size[slot] != size:
			continue
		var at: Vector2 = _at_of(slot)
		var alpha: float = _alpha_of(slot)
		if _warded[slot] == 1:
			_draw_sign(sheet, texture, slot, at, alpha)
			continue
		var text: String = _text[slot]
		_draw_text(sheet, texture, text, at, true, _tinted(OUTLINE_COLOR, alpha))
		var colour: Color = _tinted(_colour[slot], alpha)
		_draw_text(sheet, texture, text, at, false, colour)
		if _sign[slot] != 0:
			var beside := Vector2(at.x - _sign_room(slot), at.y)
			draw_texture_rect_region(texture, sheet.place_of(_sign[slot], beside), sheet.region_of(_sign[slot], true), _tinted(OUTLINE_COLOR, alpha))
			draw_texture_rect_region(texture, sheet.place_of(_sign[slot], beside), sheet.region_of(_sign[slot], false), colour)
			draw_texture_rect_region(texture, sheet.place_of(_sign_light[slot], beside), sheet.region_of(_sign_light[slot], false), _tinted(_colour[slot].lerp(Color.WHITE, WEAK_LIGHT), alpha))
		if _spared[slot] == 1:
			var y: float = at.y - roundf(float(_font_size[slot]) * 0.35)
			draw_texture_rect_region(texture, Rect2(at.x - 1.0, y - 0.5, _width[slot] + 2.0, 1.0), sheet.white_region(), colour)


## The ward's sign of `slot` (RL7b) with its bottom on the number's line at `at`: its outline first,
## then its pixels, each a region of the sheet's white (so in the same draw call as the numbers).
func _draw_sign(sheet: NumberGlyphsScript, texture: Texture2D, slot: int, at: Vector2, alpha: float) -> void:
	var px: float = float(_sign_scale(slot))
	var top: Vector2 = at + Vector2(0.0, -px * float(WARD_SIGN.size()))
	var white: Rect2 = sheet.white_region()
	var outline: Color = _tinted(OUTLINE_COLOR, alpha)
	for y in WARD_SIGN.size():
		var row: String = WARD_SIGN[y]
		for x in row.length():
			if row.unicode_at(x) != SIGN_NONE:
				draw_texture_rect_region(texture, Rect2(top + Vector2(float(x) - 1.0, float(y) - 1.0) * px, Vector2(3.0, 3.0) * px), white, outline)
	var base: Color = _tinted(_colour[slot], alpha)
	var light: Color = _tinted(_colour[slot].lerp(Color.WHITE, WARD_LIGHT), alpha)
	for y in WARD_SIGN.size():
		var row: String = WARD_SIGN[y]
		for x in row.length():
			var c: int = row.unicode_at(x)
			if c != SIGN_NONE:
				draw_texture_rect_region(texture, Rect2(top + Vector2(float(x), float(y)) * px, Vector2(px, px)), white, light if c == SIGN_LIGHT else base)


## How many layout pixels a pixel of `slot`'s sign is: one at the plain size, more for bigger text.
func _sign_scale(slot: int) -> int:
	return maxi(roundi(float(_font_size[slot]) / float(FONT_SIZE)), 1)


## How many pages the numbers showing now are drawn from: the draw calls they take (for tests).
func pages_drawn_now() -> int:
	var drawn: Dictionary[NumberPageScript, bool] = {}
	for slot in SLOTS:
		if _left[slot] > 0.0 and _new[slot] == 0:
			drawn[_pages[_font_size[slot]]] = true
	return drawn.size()


## The sheets made so far (for tests).
func sheets_made() -> int:
	return _sheets.size()


## One page with a sheet of the glyphs at each of `sizes`.
func _make_page(sizes: PackedInt32Array) -> void:
	var page := NumberPageScript.new(_font, sizes, OUTLINE, GLYPHS)
	page.name = "Glyphs%d" % sizes[0]
	add_child(page)
	for sheet: NumberGlyphsScript in page.sets:
		_sheets[sheet.font_size] = sheet
		_pages[sheet.font_size] = page
		_sizes.append(sheet.font_size)
	_sizes.sort()


## `colour` at `alpha`, premultiplied (the sheets are drawn with a premultiplied blend).
static func _tinted(colour: Color, alpha: float) -> Color:
	return Color(colour.r * alpha, colour.g * alpha, colour.b * alpha, alpha)


## `text`'s glyphs (`outline`: their outlines) from `at` (its baseline's left), each its region of
## `sheet`; the outlines of a number are all drawn before its glyphs, so a glyph's outline never
## covers the one before.
func _draw_text(sheet: NumberGlyphsScript, texture: Texture2D, text: String, at: Vector2, outline: bool, colour: Color) -> void:
	var x: float = at.x
	for i in text.length():
		var code: int = text.unicode_at(i)
		if not sheet.has(code):
			continue
		# On a whole pixel: the sheet holds each glyph as the font draws it there (between pixels the
		# font draws another cut of it, by quarters of a pixel).
		draw_texture_rect_region(texture, sheet.place_of(code, Vector2(roundf(x), at.y)), sheet.region_of(code, outline), colour)
		x += sheet.advance_of(code)


## Slot `slot`'s number's alpha now (it fades as it rises; a spared hit's dimmer).
func _alpha_of(slot: int) -> float:
	var age: float = 1.0 - _left[slot] / _seconds[slot]
	return (1.0 - age * age) * (SPARED_ALPHA if _spared[slot] == 1 else 1.0)


## Where slot `slot`'s number's baseline starts now, on whole pixels.
func _at_of(slot: int) -> Vector2:
	var age: float = 1.0 - _left[slot] / _seconds[slot]
	return (_start[slot] + Vector2(-_width[slot] * 0.5, -_rise[slot] * age)).round()
