extends Control
## THROWAWAY MOCKUP, round two (shots/hud-style-mockups only, never merged). The owner, 2026-12-07,
## on round one: "On the right track. You are free to move things around as well." Two variations
## built on round one's glass panels (V2), each rethinking where things sit:
##
## - `Look.RAIL`: glass, tightened. Floating panels on an 8 px rhythm; health first with its number
##   at the line's end; staff rows with the next cast framed; quick slots and the purse in a footer;
##   menus as centred glass cards with segmented choices; a comparison as a grid of deltas.
## - `Look.DOCK`: glass docked to the screen's edges. Corner panels flush in their corners, health as a
##   big number; each staff a tile (its next card, its casts as pips, its mana along the tile's foot);
##   the boss bar hangs from the top edge; menus are sheets docked to an edge (the pause menu a left
##   sheet with a tab rail); a comparison as paired bars with words.
##
## Text is the HUD's own thin face (tools/thin_font_art.py: one-pixel strokes, named by cap height in
## picture pixels), drawn at the 1280x720 picture's pixels. Button prompts are flat chips. A corner
## panel says whose it is by the seat's corner mark (an L in the player's colour, on the panel's outer
## corner) with the seat's number of pips beside it, never a "P1" tag.
##
## Three passes, as round one: this node the shapes, `_art` (scale 2) the icons, `_words` the text.

const StaffHead := preload("res://hud/widgets/staff_head.gd")
const CardKinds := preload("res://hud/widgets/card_kinds.gd")
const THIN_PNG: String = "res://tests/screenshots/mock/fonts/thin.png"
const THIN_JSON: String = "res://tests/screenshots/mock/fonts/thin.json"

enum Look { RAIL, DOCK }
enum Screen { PLAY, PAUSE, EQUIPMENT, EQUIPMENT_QUARTERS, HINT, RADIAL }
enum Pass { SHAPES, ART, TEXT }
## Text roles, by the thin face's cap height.
const LABEL: int = 6
const BODY: int = 7
const NUM: int = 8
const SUB: int = 11
const TITLE: int = 14

const INK: Color = Color(0.078, 0.071, 0.122)
const OUTLINE: Color = Color("#14121f")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const DIM: Color = Color("#6d6987")
const GOLD: Color = Color("#f2c230")
const GOLD_LIGHT: Color = Color("#fff3a6")
const BETTER: Color = Color("#6fd46a")
const WORSE: Color = Color("#e0592f")
const HEALTH: Color = Color("#e04545")
const BOSS: Color = Color("#e0592f")
const MANA: Color = Color("#6f86f0")
const PLAYERS: Array[Color] = [Color("#7fc0f0"), Color("#f59ab8"), Color("#8fd46a"), Color("#c99af0")]
const FACE_COLORS: Dictionary = {"A": Color("#4caf50"), "B": Color("#e0453a"), "X": Color("#3f7fe0"), "Y": Color("#f2c230")}
const HANDS: Array[String] = ["RB", "RT", "LB", "LT"]

var look: Look = Look.RAIL
var screen: Screen = Screen.PLAY
var hint_at: Vector2 = Vector2(640, 400)

var _spells: Node = null
var _pass: Pass = Pass.SHAPES
var _c: CanvasItem = null
var _art: Control = null
var _words: Control = null
var _font: FontFile = null
var _metrics: Dictionary = {}

var _seats: Array[Dictionary] = []
var _hands: Array[Dictionary] = []
var _bag: Array[Dictionary] = []
var _relics: Array[Dictionary] = []
var _quick: Array[Dictionary] = []


func setup(spells: Node) -> void:
	_spells = spells
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)
	_font = _make_thin()
	_build_data()
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.size = Vector2(640, 360)
	_art.scale = Vector2(2, 2)
	add_child(_art)
	_art.draw.connect(_draw_pass.bind(Pass.ART, _art))
	_words = Control.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.size = Vector2(1280, 720)
	add_child(_words)
	_words.draw.connect(_draw_pass.bind(Pass.TEXT, _words))
	refresh()


func refresh() -> void:
	queue_redraw()
	if _art != null:
		_art.queue_redraw()
		_words.queue_redraw()


func _draw() -> void:
	_draw_pass(Pass.SHAPES, self)


func _draw_pass(which: Pass, target: CanvasItem) -> void:
	_pass = which
	_c = target
	match screen:
		Screen.PLAY:
			_play([0, 1, 2, 3], true)
		Screen.PAUSE:
			# Over a second mock drawing PLAY under it (the shot's), so the backdrop dims all of it.
			_pause()
		Screen.EQUIPMENT:
			_equipment()
		Screen.EQUIPMENT_QUARTERS:
			for seat in 4:
				_equipment_quarter(seat, Rect2(Vector2(640.0 * (seat % 2), 360.0 * (seat / 2)), Vector2(640, 360)))
		Screen.HINT:
			_play([0, 1, 2, 3], false)
			_hint()
		Screen.RADIAL:
			_play([1, 2, 3], false)
			_radial()


# --- The thin face ----------------------------------------------------------------------

func _make_thin() -> FontFile:
	var sheet: Image = Image.load_from_file(THIN_PNG)
	_metrics = JSON.parse_string(FileAccess.get_file_as_string(THIN_JSON))
	var pad: int = int(_metrics["pad"])
	var chars: String = _metrics["chars"]
	var file := FontFile.new()
	file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	file.generate_mipmaps = false
	file.allow_system_fallback = false
	file.hinting = TextServer.HINTING_NONE
	file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	for face: Dictionary in _metrics["faces"]:
		var fs: int = int(face["size"])
		var page: Image = sheet.get_region(Rect2i(0, int(face["top"]), sheet.get_width(), int(face["height"])))
		var cell_height: int = int(face["cell_height"])
		var gap: int = int(face["gap"])
		var glyphs: Array = face["glyphs"]
		file.set_cache_ascent(0, fs, float(face["ascent"]))
		file.set_cache_descent(0, fs, float(face["descent"]))
		for outline: int in range(0, 3):
			var cache := Vector2i(fs, outline)
			file.set_texture_image(0, cache, 0, page)
			for i: int in chars.length():
				var code: int = chars.unicode_at(i)
				var glyph: Array = glyphs[i]
				var cell := Rect2(float(glyph[0]), float(int(glyph[1]) + outline * cell_height), float(glyph[2]), float(cell_height))
				if outline == 0:
					file.set_glyph_advance(0, fs, code, Vector2(float(int(glyph[3]) + gap), 0.0))
				file.set_glyph_offset(0, cache, code, Vector2(float(-pad), float(-(int(face["ascent"]) + pad))))
				file.set_glyph_size(0, cache, code, cell.size)
				file.set_glyph_uv_rect(0, cache, code, cell)
				file.set_glyph_texture_idx(0, cache, code, 0)
	return file


func _face(fs: int) -> Dictionary:
	for face: Dictionary in _metrics["faces"]:
		if int(face["size"]) == fs:
			return face
	return {}


## A line's height for a size: its ascent and descent and a pixel.
func lh(fs: int) -> float:
	var face: Dictionary = _face(fs)
	return float(int(face["ascent"]) + int(face["descent"]) + 1)


func tw(words: String, fs: int = BODY) -> float:
	if fs == LABEL:
		words = words.to_upper()
	return _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## `words` with its line's top at `at.y` (align 0 left, 1 centred, 2 right of at.x); its width.
## LABEL is the small caps (upper case). On a panel a one-pixel hard shadow; bare on the game an
## outline (the sheet's).
func say(words: String, at: Vector2, fs: int = BODY, color: Color = TEXT, align: int = 0, bare: bool = false) -> float:
	if fs == LABEL:
		words = words.to_upper()
	var width: float = _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if _pass != Pass.TEXT:
		return width
	var x: float = at.x
	if align == 1:
		x -= floorf(width * 0.5)
	elif align == 2:
		x -= width
	var baseline := Vector2(x, at.y + float(_face(fs)["ascent"])).round()
	if bare:
		_c.draw_string_outline(_font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 1, OUTLINE)
	else:
		_c.draw_string(_font, baseline + Vector2(1, 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(OUTLINE, 0.9))
	_c.draw_string(_font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return width


func _plain(words: String, at: Vector2, fs: int, color: Color, align: int = 0) -> void:
	if _pass != Pass.TEXT:
		return
	var x: float = at.x
	if align == 1:
		x -= floorf(tw(words, fs) * 0.5)
	_c.draw_string(_font, Vector2(x, at.y + float(_face(fs)["ascent"])).round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


# --- Shapes -----------------------------------------------------------------------------

func box(r: Rect2, color: Color) -> void:
	if _pass == Pass.SHAPES and r.size.x > 0.0 and r.size.y > 0.0:
		_c.draw_rect(Rect2(r.position.round(), r.size.round()), color)


func cut_box(r: Rect2, color: Color) -> void:
	box(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), color)
	box(Rect2(r.position.x, r.position.y + 1, r.size.x, r.size.y - 2), color)
	box(Rect2(r.position.x + 1, r.end.y - 1, r.size.x - 2, 1), color)


func hair(at: Vector2, width: float, color: Color) -> void:
	box(Rect2(at, Vector2(width, 1)), color)


func vhair(at: Vector2, height: float, color: Color) -> void:
	box(Rect2(at, Vector2(1, height)), color)


func ring(r: Rect2, color: Color) -> void:
	hair(r.position, r.size.x, color)
	hair(Vector2(r.position.x, r.end.y - 1), r.size.x, color)
	vhair(Vector2(r.position.x, r.position.y + 1), r.size.y - 2, color)
	vhair(Vector2(r.end.x - 1, r.position.y + 1), r.size.y - 2, color)


func icon(texture: Texture2D, r: Rect2) -> void:
	if _pass == Pass.ART and texture != null:
		_c.draw_texture_rect(texture, Rect2(r.position * 0.5, r.size * 0.5), false)


func staff_icon(head: Texture2D, r: Rect2, seat: int) -> void:
	if _pass == Pass.ART and head != null:
		StaffHead.draw(_c, head, Rect2(r.position * 0.5, r.size * 0.5), seat)


func card_icon(id: StringName, r: Rect2) -> void:
	if _pass == Pass.ART and _spells != null:
		icon(_spells.call("component_icon_for", id, r.size.x * 0.5) as Texture2D, r)


func kind_color(id: StringName) -> Color:
	if _spells == null:
		return DIM
	return CardKinds.COLORS.get(_spells.call("component_kind", id), DIM)


## A glass panel: dark see-through fill, a one-pixel light edge (brighter on top), a two-step hard
## shadow under it. `open` names the sides that meet the screen's edge (docked): no edge or cut there.
func glass(r: Rect2, strong: bool = false, open: String = "") -> void:
	var fill := Color(INK, 0.88 if strong else 0.74)
	if not open.contains("b"):
		box(Rect2(r.position.x + 2, r.end.y, r.size.x - 4, 2), Color(0, 0, 0, 0.30))
		box(Rect2(r.position.x + 4, r.end.y + 2, r.size.x - 8, 2), Color(0, 0, 0, 0.13))
	if open == "":
		cut_box(r, fill)
	else:
		box(r, fill)
	if not open.contains("t"):
		hair(Vector2(r.position.x + 1, r.position.y), r.size.x - 2, Color(1, 1, 1, 0.20))
	if not open.contains("b"):
		hair(Vector2(r.position.x + 1, r.end.y - 1), r.size.x - 2, Color(1, 1, 1, 0.07))
	if not open.contains("l"):
		vhair(Vector2(r.position.x, r.position.y + 1), r.size.y - 2, Color(1, 1, 1, 0.11))
	if not open.contains("r"):
		vhair(Vector2(r.end.x - 1, r.position.y + 1), r.size.y - 2, Color(1, 1, 1, 0.11))


## The seat's mark: an L two pixels thick in the player's colour with its corner at `corner`, its arms
## going (dx, dy), and the seat's number of pips (1-4) along the horizontal arm past its end. Says the
## seat by its colour and its pips, never by colour alone.
func seat_mark(seat: int, corner: Vector2, dx: float, dy: float) -> void:
	var color: Color = PLAYERS[seat]
	var arm: float = 12.0
	box(Rect2(Vector2(corner.x if dx > 0 else corner.x - arm, corner.y if dy > 0 else corner.y - 2.0), Vector2(arm, 2)), color)
	box(Rect2(Vector2(corner.x if dx > 0 else corner.x - 2.0, corner.y if dy > 0 else corner.y - arm), Vector2(2, arm)), color)
	for pip in seat + 1:
		var px: float = corner.x + dx * (arm + 3.0 + pip * 4.0) - (2.0 if dx < 0 else 0.0)
		box(Rect2(Vector2(px, corner.y if dy > 0 else corner.y - 2.0), Vector2(2, 2)), color)


func meter(r: Rect2, share: float, color: Color, gaps: Array = []) -> void:
	box(r, Color(0, 0, 0, 0.55))
	box(Rect2(r.position, Vector2(roundf(r.size.x * clampf(share, 0.0, 1.0)), r.size.y)), color)
	for mark: float in gaps:
		box(Rect2(r.position.x + roundf(r.size.x * mark), r.position.y, 2, r.size.y), Color(INK, 0.95))


## A flat button chip: a face button a disc in its colour with its letter, any other a keycap of its
## word. One line tall at its top-left `at`; returns its width.
func chip(word: String, at: Vector2, active: bool = false, fs: int = BODY) -> float:
	var h: float = lh(fs) + 3.0
	if FACE_COLORS.has(word):
		var c: Vector2 = at + Vector2(h, h) * 0.5
		if _pass == Pass.SHAPES:
			_c.draw_circle(c + Vector2(0, 1), h * 0.5, Color(OUTLINE, 0.8))
			_c.draw_circle(c, h * 0.5, FACE_COLORS[word])
		_plain(word, Vector2(c.x + 1.0, at.y + 2.0), fs, INK, 1)
		return h
	var w: float = tw(word, fs) + 7.0
	var r := Rect2(at, Vector2(w, h))
	cut_box(r, Color(1, 1, 1, 0.22) if active else Color(1, 1, 1, 0.12))
	hair(Vector2(r.position.x + 1, r.position.y), r.size.x - 2, Color(1, 1, 1, 0.32))
	if active:
		hair(Vector2(r.position.x + 1, r.end.y - 1), r.size.x - 2, GOLD)
	_plain(word, at + Vector2(4, 2), fs, TEXT)
	return w


func hints(at: Vector2, pairs: Array, bare: bool = false, align_right: bool = false) -> float:
	var total: float = 0.0
	for pair: Array in pairs:
		total += (lh(BODY) + 3.0 if FACE_COLORS.has(pair[0]) else tw(pair[0]) + 7.0) + 5.0 + tw(pair[1]) + 14.0
	var x: float = at.x - (total - 14.0 if align_right else 0.0)
	for pair: Array in pairs:
		x += chip(pair[0], Vector2(x, at.y)) + 5.0
		x += say(pair[1], Vector2(x, at.y + 2.0), BODY, TEXT, 0, bare) + 14.0
	return total


func focus_row(r: Rect2) -> void:
	cut_box(r, Color(1, 1, 1, 0.07))
	box(Rect2(r.position, Vector2(2, r.size.y)), GOLD)


func cell(r: Rect2, focused: bool = false, empty: bool = false) -> void:
	cut_box(r, Color(1, 1, 1, 0.04 if empty else 0.09))
	if focused:
		ring(r.grow(1), GOLD)


func arrow(c: Vector2, up: bool, color: Color) -> void:
	if _pass != Pass.SHAPES:
		return
	var tip: float = -3.0 if up else 3.0
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, tip), c + Vector2(-3, -tip), c + Vector2(3, -tip)]), color)


func section(words: String, at: Vector2, width: float) -> void:
	var used: float = say(words, at, LABEL, MUTED)
	hair(Vector2(at.x + used + 6.0, at.y + 3.0), width - used - 6.0, Color(TEXT, 0.12))


## A segmented choice: each option a cell, the chosen one lit with a gold foot.
func segments(options: Array, chosen: int, right: Vector2, focused: bool) -> void:
	var widths: Array[float] = []
	var total: float = 0.0
	for option: String in options:
		var w: float = tw(option) + 16.0
		widths.append(w)
		total += w
	var x: float = right.x - total
	for at in options.size():
		var r := Rect2(x, right.y, widths[at], lh(BODY) + 6.0)
		if at == chosen:
			cut_box(r, Color(1, 1, 1, 0.18 if focused else 0.12))
			hair(Vector2(r.position.x + 1, r.end.y - 1), r.size.x - 2, GOLD if focused else Color(TEXT, 0.5))
		else:
			ring(r, Color(1, 1, 1, 0.08))
		say(options[at], Vector2(r.position.x + 8.0, r.position.y + 3.0), BODY, TEXT if at == chosen else DIM)
		x += widths[at]


func backdrop(alpha: float, r: Rect2 = Rect2(0, 0, 1280, 720)) -> void:
	box(r, Color(INK, alpha))


# --- The data ---------------------------------------------------------------------------

func _build_data() -> void:
	_seats = [
		{"hp": 84, "max": 100, "stagger": 0.35, "coins": 37, "keys": 1, "staffs": [[&"dash"], [&"fire", &"bolt"], [&"plus_two", &"bolt", &"homing", &"frost"], [&"atom", &"chain", &"pierce"]], "next": [0, 1, 1, 0], "mana": [1.0, 0.72, 0.4, 0.9], "cool": [0.0, 0.0, 0.6, 0.0]},
		{"hp": 61, "max": 100, "stagger": 0.0, "coins": 12, "keys": 0, "staffs": [[&"dash"], [&"frost", &"spray"], [&"bolt", &"bounce", &"bounce"], []], "next": [0, 0, 0, 0], "mana": [1.0, 0.5, 0.85, 0.0], "cool": [0.0, 0.3, 0.0, 0.0]},
		{"hp": 100, "max": 100, "stagger": 0.62, "coins": 54, "keys": 2, "staffs": [[&"leap"], [&"swing", &"fire"], [&"beam", &"lightning"], [&"on_hit", &"pulse", &"bigger"]], "next": [0, 0, 0, 1], "mana": [1.0, 1.0, 0.3, 0.66], "cool": [0.0, 0.0, 0.0, 0.0]},
		{"hp": 23, "max": 100, "stagger": 0.1, "coins": 3, "keys": 0, "staffs": [[&"dash"], [&"bolt", &"fire"], [], []], "next": [0, 1, 0, 0], "mana": [1.0, 0.2, 0.0, 0.0], "cool": [0.0, 0.8, 0.0, 0.0]},
	]
	var brawler: StarterBuild = load("res://content/starter_builds/brawler/brawler.tres") as StarterBuild
	var warden: StarterBuild = load("res://content/starter_builds/warden/warden.tres") as StarterBuild
	var crystal: StaffBase = load("res://content/wizard/staffs/crystal/crystal.tres") as StaffBase
	var star: StaffBase = load("res://content/wizard/staffs/star/star.tres") as StaffBase
	_hands = [
		_staff(brawler.staffs[1].staff, brawler.staffs[1].cards, "Maul staff", 0),
		_staff(warden.staffs[1].staff, warden.staffs[1].cards, "Haunt staff", 0),
		_staff(brawler.staffs[0].staff, brawler.staffs[0].cards, "Curl staff", 0),
		{},
	]
	_bag = [
		{"empty": true, "name": "Empty hand"},
		_staff(crystal, [&"fire", &"bolt", &"bolt", &"plus_two"] as Array[StringName], "Keen Crystal staff", 1),
		_staff(warden.staffs[0].staff, warden.staffs[0].cards, "Curl staff", 0),
		_staff(star, [&"frost", &"spray"] as Array[StringName], "Star staff", 0),
	]
	_relics = [
		_item(load("res://content/relics/ember_ward/ember_ward.tres") as ItemContent),
		_item(load("res://content/relics/splitting_seed/splitting_seed.tres") as ItemContent),
	]
	_quick = [
		_item(load("res://content/potions/healing/healing.tres") as ItemContent, 2),
		_item(load("res://content/potions/vigor/vigor.tres") as ItemContent, 1),
		_item(load("res://content/potions/small_healing/small_healing.tres") as ItemContent, 3),
		{},
	]


func _staff(base: StaffBase, cards: Array[StringName], shown: String, tier: int) -> Dictionary:
	var damage: float = 0.0
	var mana: float = 0.0
	if _spells != null:
		var view: Dictionary = _spells.call("staff_view", cards, base)
		for cast: Dictionary in view.get("casts", []):
			damage += float(cast.get("damage", 0.0))
			mana += float(cast.get("mana", 0.0))
	return {"name": shown, "base": base, "cards": cards, "damage": roundf(damage), "mana": roundf(mana),
		"delay": base.cooldown, "spread": base.spread, "slots": base.slots, "tier": tier}


func _item(content: ItemContent, count: int = 1) -> Dictionary:
	if content == null:
		return {}
	return {"name": content.display_name, "icon": content.icon, "count": count}


static func secs(value: float) -> String:
	var words: String = ("%.2f" % value).rstrip("0").rstrip(".")
	return (words if words != "" else "0") + "s"


# --- 1. Play ------------------------------------------------------------------------------

func _play(seats: Array, with_boss: bool) -> void:
	for seat: int in seats:
		if look == Look.RAIL:
			_rail_panel(seat)
		else:
			_dock_panel(seat)
	if with_boss:
		if look == Look.RAIL:
			_rail_boss()
		else:
			_dock_boss()


func _staff_count(data: Dictionary) -> int:
	var rows: int = 0
	for cards: Array in data["staffs"]:
		rows += 0 if cards.is_empty() else 1
	return rows


## RAIL: a floating glass panel. Health first, its number at the line's end; the staff rows, the next
## cast framed in gold and the staff's mana under its cards; a footer with the quick slots and the purse.
func _rail_panel(seat: int) -> void:
	var data: Dictionary = _seats[seat]
	var right: bool = seat % 2 == 1
	var bottom: bool = seat >= 2
	var pad: float = 10.0
	var inner: float = 208.0
	var row_h: float = 20.0
	var h: float = pad + 16.0 + 8.0 + _staff_count(data) * row_h + 4.0 + 20.0 + pad - 4.0
	var w: float = inner + pad * 2.0
	var x: float = 1280.0 - 12.0 - w if right else 12.0
	var y: float = 720.0 - 12.0 - h if bottom else 12.0
	glass(Rect2(x, y, w, h))
	seat_mark(seat, Vector2(x + w if right else x, y + h if bottom else y), -1.0 if right else 1.0, -1.0 if bottom else 1.0)
	var ox: float = x + pad
	var oy: float = y + pad + 2.0
	var line_w: float = inner - 56.0
	meter(Rect2(ox, oy + 2.0, line_w, 6), float(data["hp"]) / float(data["max"]), HEALTH)
	if float(data["stagger"]) > 0.0:
		box(Rect2(ox, oy + 10.0, roundf(line_w * float(data["stagger"])), 2), GOLD)
	var nx: float = ox + inner
	nx -= say("/%d" % int(data["max"]), Vector2(nx, oy + 2.0), LABEL, DIM, 2)
	say(str(int(data["hp"])), Vector2(nx - 2.0, oy), NUM, TEXT, 2)
	oy += 16.0 + 8.0
	for hand in 4:
		var cards: Array = data["staffs"][hand]
		if cards.is_empty():
			continue
		var cw: float = chip(HANDS[hand], Vector2(ox, oy))
		var cool: float = float(data["cool"][hand])
		if cool > 0.0:
			box(Rect2(ox, oy, cw, roundf((lh(BODY) + 3.0) * cool)), Color(INK, 0.7))
		var cx: float = ox + 28.0
		for at in cards.size():
			var r := Rect2(cx + at * 17.0, oy - 1.0, 14, 14)
			card_icon(cards[at], r)
			if at == int(data["next"][hand]):
				ring(r.grow(1), GOLD)
		meter(Rect2(cx, oy + 15.0, inner - 28.0, 1), float(data["mana"][hand]), MANA)
		oy += row_h
	oy += 2.0
	hair(Vector2(ox, oy), inner, Color(TEXT, 0.08))
	oy += 5.0
	var arrows: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for slot in 4:
		var r := Rect2(ox + slot * 22.0, oy, 16, 16)
		var entry: Dictionary = _quick[(slot + seat) % 4]
		cell(r, false, entry.is_empty())
		_dpad_tick(r, arrows[slot])
		if not entry.is_empty():
			icon(entry["icon"] as Texture2D, r)
			if int(entry["count"]) > 1:
				say(str(int(entry["count"])), r.end - Vector2(4, 8), BODY, TEXT, 0, true)
	var px: float = ox + inner
	px -= say(str(int(data["coins"])), Vector2(px, oy + 4.0), BODY, TEXT, 2)
	_coin(Vector2(px - 9.0, oy + 5.0))
	px -= 22.0
	if int(data["keys"]) > 0:
		px -= say(str(int(data["keys"])), Vector2(px, oy + 4.0), BODY, TEXT, 2)
		_key(Vector2(px - 12.0, oy + 5.0))


## A quick slot's d-pad direction: a two-pixel tick on the cell's side it maps to.
func _dpad_tick(r: Rect2, dir: Vector2) -> void:
	var c: Vector2 = r.get_center()
	if dir.y != 0.0:
		box(Rect2(c.x - 2.0, (r.position.y - 3.0) if dir.y < 0.0 else (r.end.y + 1.0), 4, 2), Color(TEXT, 0.45))
	else:
		box(Rect2((r.position.x - 3.0) if dir.x < 0.0 else (r.end.x + 1.0), c.y - 2.0, 2, 4), Color(TEXT, 0.45))


func _coin(at: Vector2) -> void:
	box(Rect2(at + Vector2(1, 0), Vector2(4, 6)), GOLD)
	box(Rect2(at + Vector2(0, 1), Vector2(6, 4)), GOLD)
	box(Rect2(at + Vector2(2, 1), Vector2(1, 2)), GOLD_LIGHT)


func _key(at: Vector2) -> void:
	box(Rect2(at + Vector2(0, 0), Vector2(5, 5)), GOLD)
	box(Rect2(at + Vector2(1, 1), Vector2(3, 3)), INK)
	box(Rect2(at + Vector2(5, 2), Vector2(5, 1)), GOLD)
	box(Rect2(at + Vector2(8, 3), Vector2(1, 2)), GOLD)


## DOCK: a panel flush in its corner (open on the screen's sides). Health as a big number with its
## line; each staff a tile: its button, its next card, its casts as pips (the next gold), its mana along
## the tile's foot, a recharge as a shade falling from the top. The quick slots a 2x2 block beside.
func _dock_panel(seat: int) -> void:
	var data: Dictionary = _seats[seat]
	var right: bool = seat % 2 == 1
	var bottom: bool = seat >= 2
	var w: float = 246.0
	var h: float = 84.0
	var x: float = 1280.0 - w if right else 0.0
	var y: float = 720.0 - h if bottom else 0.0
	var open: String = ("r" if right else "l") + ("b" if bottom else "t")
	glass(Rect2(x, y, w, h), false, open)
	# The seat's colour along the screen's edge, the mark's pips beside the inner corner.
	box(Rect2(x, y + h - 2.0 if bottom else y, w, 2), Color(PLAYERS[seat], 0.9))
	seat_mark(seat, Vector2(x + 2.0 if right else x + w - 2.0, y + 2.0 if bottom else y + h - 2.0), 1.0 if right else -1.0, 1.0 if bottom else -1.0)
	var ox: float = x + 14.0
	var oy: float = y + (12.0 if not bottom else 8.0)
	# Health: the number big, its line beside it, the stagger under the line, the purse right.
	var nw: float = say(str(int(data["hp"])), Vector2(ox, oy), TITLE, TEXT)
	say("/%d" % int(data["max"]), Vector2(ox + nw + 3.0, oy + 7.0), LABEL, DIM)
	var lx: float = ox + 72.0
	var line_w: float = w - 28.0 - 72.0
	meter(Rect2(lx, oy + 3.0, line_w, 5), float(data["hp"]) / float(data["max"]), HEALTH)
	if float(data["stagger"]) > 0.0:
		box(Rect2(lx, oy + 10.0, roundf(line_w * float(data["stagger"])), 2), GOLD)
	var px: float = lx + line_w
	px -= say(str(int(data["coins"])), Vector2(px, oy + 14.0), BODY, TEXT, 2)
	_coin(Vector2(px - 9.0, oy + 14.0))
	px -= 20.0
	if int(data["keys"]) > 0:
		px -= say(str(int(data["keys"])), Vector2(px, oy + 14.0), BODY, TEXT, 2)
		_key(Vector2(px - 12.0, oy + 14.0))
	oy += 28.0
	for hand in 4:
		var cards: Array = data["staffs"][hand]
		var r := Rect2(ox + hand * 40.0, oy, 36, 36)
		cut_box(r, Color(1, 1, 1, 0.04 if cards.is_empty() else 0.09))
		_plain(HANDS[hand], r.position + Vector2(3, 2), LABEL, MUTED if not cards.is_empty() else DIM)
		if cards.is_empty():
			continue
		var next: int = int(data["next"][hand])
		card_icon(cards[next], Rect2(r.position + Vector2(17, 3), Vector2(16, 16)))
		var pips_w: float = cards.size() * 4.0 - 1.0
		for at in cards.size():
			box(Rect2(r.position.x + floorf((36.0 - pips_w) * 0.5) + at * 4.0, r.position.y + 24.0, 3, 3), GOLD if at == next else Color(TEXT, 0.35))
		box(Rect2(r.position.x + 2.0, r.end.y - 4.0, 32, 2), Color(0, 0, 0, 0.55))
		box(Rect2(r.position.x + 2.0, r.end.y - 4.0, roundf(32.0 * float(data["mana"][hand])), 2), MANA)
		var cool: float = float(data["cool"][hand])
		if cool > 0.0:
			box(Rect2(r.position.x, r.position.y, r.size.x, roundf(r.size.y * cool)), Color(INK, 0.6))
	for slot in 4:
		var q := Rect2(ox + 166.0 + (slot % 2) * 20.0 + (0.0 if slot != 0 else 0.0), oy + floorf(slot / 2.0) * 20.0, 17, 17)
		var entry: Dictionary = _quick[(slot + seat) % 4]
		cell(q, false, entry.is_empty())
		if not entry.is_empty():
			icon(entry["icon"] as Texture2D, q.grow(-0.5))
			if int(entry["count"]) > 1:
				say(str(int(entry["count"])), q.end - Vector2(4, 8), BODY, TEXT, 0, true)


func _rail_boss() -> void:
	var w: float = 540.0
	var x: float = 640.0 - w * 0.5
	var y: float = 12.0
	glass(Rect2(x, y, w, 40), false)
	var ix: float = x + 12.0
	var iw: float = w - 24.0
	say("The Old Broom", Vector2(ix, y + 8.0), SUB, TEXT)
	say("62%", Vector2(ix + iw, y + 10.0), NUM, TEXT, 2)
	meter(Rect2(ix, y + 26.0, iw, 6), 0.62, BOSS, [0.33, 0.66])
	box(Rect2(ix, y + 34.0, roundf(iw * 0.4), 2), GOLD)
	box(Rect2(ix + roundf(iw * 0.8), y + 33.0, 1, 4), TEXT)


func _dock_boss() -> void:
	var w: float = 600.0
	var x: float = 640.0 - w * 0.5
	glass(Rect2(x, 0, w, 44), false, "t")
	box(Rect2(x, 0, w, 2), Color(BOSS, 0.9))
	say("The Old Broom", Vector2(640, 9), SUB, TEXT, 1)
	say("62%", Vector2(x + w - 14.0, 11), NUM, TEXT, 2)
	say("Boss", Vector2(x + 14.0, 12), LABEL, DIM)
	meter(Rect2(x + 14.0, 28, w - 28.0, 6), 0.62, BOSS, [0.33, 0.66])
	box(Rect2(x + 14.0, 36, roundf((w - 28.0) * 0.4), 2), GOLD)
	box(Rect2(x + 14.0 + roundf((w - 28.0) * 0.8), 35, 1, 4), TEXT)


# --- 2. The pause menu, Gameplay tab ------------------------------------------------------

const TABS: Array[String] = ["Graphics", "Performance", "Audio", "Interface", "Gameplay"]
const ROWS: Array = [["Enemy telegraphs", ["Off", "On"], 0, "Draw the lane where an enemy's wind-up will strike."], ["Boss telegraphs", ["Off", "On"], 1, "Draw the lane where a boss's wind-up will strike."]]


func _pause() -> void:
	if look == Look.RAIL:
		_rail_pause()
	else:
		_dock_pause()


func _rail_pause() -> void:
	backdrop(0.6)
	var r := Rect2(360, 214, 560, 236)
	glass(r, true)
	hair(Vector2(r.position.x + 1, r.position.y), 40, GOLD)
	var x: float = r.position.x + 24.0
	var right: float = r.end.x - 24.0
	var y: float = r.position.y + 20.0
	say("Paused", Vector2(x, y), LABEL, MUTED)
	seat_mark(0, Vector2(right - 28.0, y + 2.0), 1.0, 1.0)
	y += 12.0
	say("Settings", Vector2(x, y), TITLE, TEXT)
	y += 30.0
	chip("LB", Vector2(x, y - 3.0))
	var rb: float = tw("RB") + 7.0
	chip("RB", Vector2(right - rb, y - 3.0))
	var tx: float = x + 40.0
	var gap: float = (right - rb - 16.0 - tx)
	var words: float = 0.0
	for tab: String in TABS:
		words += tw(tab, LABEL)
	gap = (gap - words) / float(TABS.size() - 1)
	for tab: String in TABS:
		var open: bool = tab == "Gameplay"
		var tab_w: float = say(tab, Vector2(tx, y), LABEL, TEXT if open else DIM)
		if open:
			box(Rect2(tx, y + 11.0, tab_w, 2), GOLD)
		tx += tab_w + gap
	y += 14.0
	hair(Vector2(x, y), right - x, Color(TEXT, 0.1))
	y += 14.0
	for at in ROWS.size():
		var row: Array = ROWS[at]
		var focused: bool = at == 0
		var row_r := Rect2(x - 10.0, y - 6.0, right - x + 20.0, lh(BODY) + 18.0)
		if focused:
			focus_row(row_r)
		say(row[0], Vector2(x + 4.0, y + 3.0), BODY, TEXT)
		segments(row[1], int(row[2]), Vector2(right - 4.0, y - 1.0), focused)
		y += row_r.size.y + 4.0
	y += 4.0
	say(ROWS[0][3], Vector2(x + 4.0, y), BODY, MUTED)
	hints(Vector2(x, r.end.y - 30.0), [["A", "Change"], ["B", "Back"]])


func _dock_pause() -> void:
	backdrop(0.5)
	var r := Rect2(0, 0, 460, 720)
	glass(r, true, "ltb")
	box(Rect2(0, 0, 2, 720), GOLD)
	var x: float = 32.0
	var y: float = 40.0
	say("Paused", Vector2(x, y), LABEL, MUTED)
	seat_mark(0, Vector2(r.end.x - 40.0, y + 2.0), 1.0, 1.0)
	y += 12.0
	say("Settings", Vector2(x, y), TITLE, TEXT)
	y += 40.0
	# The tab rail: the tabs down the left, LB and RB above them.
	var rail_x: float = x
	chip("LB", Vector2(rail_x, y))
	chip("RB", Vector2(rail_x + 28.0, y))
	var ty: float = y + 26.0
	for tab: String in TABS:
		var open: bool = tab == "Gameplay"
		var tr := Rect2(rail_x - 8.0, ty - 5.0, 120, lh(BODY) + 10.0)
		if open:
			cut_box(tr, Color(1, 1, 1, 0.08))
			box(Rect2(tr.position, Vector2(2, tr.size.y)), GOLD)
		say(tab, Vector2(rail_x + 2.0, ty), BODY, TEXT if open else DIM)
		ty += 24.0
	vhair(Vector2(rail_x + 124.0, y), 24.0 * TABS.size() + 26.0, Color(TEXT, 0.1))
	var cx: float = rail_x + 140.0
	var right: float = r.end.x - 28.0
	var cy: float = y + 21.0
	for at in ROWS.size():
		var row: Array = ROWS[at]
		var focused: bool = at == 0
		var row_r := Rect2(cx - 8.0, cy - 6.0, right - cx + 16.0, 50.0)
		if focused:
			focus_row(row_r)
		say(row[0], Vector2(cx + 4.0, cy), BODY, TEXT)
		segments(row[1], int(row[2]), Vector2(right - 4.0, cy + 16.0), focused)
		cy += 56.0
	cy += 6.0
	_wrap(ROWS[0][3], Vector2(cx + 4.0, cy), right - cx - 8.0, MUTED)
	hair(Vector2(x, 660.0), right - x, Color(TEXT, 0.1))
	hints(Vector2(x, 674.0), [["A", "Change"], ["B", "Back"]])


func _wrap(words: String, at: Vector2, width: float, color: Color) -> void:
	var line: String = ""
	var y: float = at.y
	for word: String in words.split(" "):
		var next: String = word if line == "" else line + " " + word
		if tw(next) > width and line != "":
			say(line, Vector2(at.x, y), BODY, color)
			y += lh(BODY) + 3.0
			line = word
		else:
			line = next
	if line != "":
		say(line, Vector2(at.x, y), BODY, color)


# --- 3. Equipment, layout A ---------------------------------------------------------------

const NUMBERS: Array = [["Damage", "damage", true, "Dmg"], ["Delay", "delay", false, "Dly"], ["Mana", "mana", false, "Mana"], ["Spread", "spread", false, "Spr"], ["Slots", "slots", true, "Slots"]]


func _equipment() -> void:
	backdrop(0.86)
	if look == Look.RAIL:
		var left := Rect2(32, 56, 592, 584)
		var right := Rect2(656, 56, 592, 584)
		say("Equipment", Vector2(52, 22), TITLE, TEXT)
		seat_mark(0, Vector2(32, 18), 1.0, 1.0)
		hints(Vector2(1248, 26), [["View", "Bag"], ["B", "Back"]], true, true)
		glass(left, true)
		glass(right, true)
		_slots_column(left.grow(-16), 0, false)
		_candidates_column(right.grow(-16), false)
		hints(Vector2(40, 662), [["A", "Equip"], ["X", "Unequip"], ["RB", "Jump to hand"]], true)
	else:
		var bar := Rect2(0, 0, 1280, 52)
		glass(bar, true, "ltr")
		box(Rect2(0, 50, 1280, 2), Color(PLAYERS[0], 0.9))
		say("Equipment", Vector2(32, 18), TITLE, TEXT)
		seat_mark(0, Vector2(8, 8), 1.0, 1.0)
		hints(Vector2(1248, 18), [["A", "Equip"], ["X", "Unequip"], ["RB", "Jump"], ["B", "Back"]], false, true)
		var left := Rect2(0, 52, 560, 668)
		var right := Rect2(560, 52, 720, 668)
		glass(left, true, "lb")
		box(right, Color(INK, 0.5))
		_slots_column(Rect2(28, 72, 512, 640), 0, false)
		_candidates_column(Rect2(588, 72, 664, 640), false)


func _slots_column(r: Rect2, seat: int, compact: bool) -> void:
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var row_h: float = 30.0 if compact else 52.0
	var tile: float = 22.0 if compact else 42.0
	section("Staffs", Vector2(x, y), w)
	y += lh(LABEL) + 8.0
	for hand in 4:
		var staff: Dictionary = _hands[hand]
		var focused: bool = hand == 0
		if focused:
			focus_row(Rect2(x - 8.0, y - 4.0, w + 16.0, row_h))
		chip(HANDS[hand], Vector2(x + 4.0, y + floorf((tile - lh(BODY) - 3.0) * 0.5)), focused)
		var t := Rect2(x + 34.0, y, tile, tile)
		cell(t, false, staff.is_empty())
		var tx: float = t.end.x + 10.0
		if staff.is_empty():
			say("Empty hand", Vector2(tx, y + (3.0 if compact else 4.0)), BODY, DIM)
			if not compact:
				say("A  choose a staff from the bag", Vector2(tx, y + 19.0), LABEL, DIM)
		else:
			staff_icon((staff["base"] as StaffBase).head, t.grow(-1), seat)
			say(staff["name"], Vector2(tx, y + (1.0 if compact else 6.0)), BODY if compact else NUM, TEXT)
			var sx: float = tx
			var sy: float = y + (13.0 if compact else 24.0)
			for pair: Array in [["Dmg", str(int(staff["damage"]))], ["Dly", secs(staff["delay"])], ["Mana", str(int(staff["mana"]))]]:
				sx += say(pair[0], Vector2(sx, sy + 1.0), LABEL, MUTED) + 4.0
				sx += say(pair[1], Vector2(sx, sy), BODY, TEXT) + 10.0
			if not compact:
				var cx: float = x + w - 22.0 - (staff["cards"] as Array).size() * 17.0
				for at in (staff["cards"] as Array).size():
					card_icon(staff["cards"][at], Rect2(cx + at * 17.0, y + 13.0, 16, 16))
				_socket(Vector2(x + w - 8.0, y + 21.0), hand == 1)
		y += row_h + 4.0
	y += 8.0
	section("Relics  2 / 10", Vector2(x, y), w)
	y += lh(LABEL) + 8.0
	var side: float = 20.0 if compact else 30.0
	var step: float = side + (4.0 if compact else 6.0)
	for at in (6 if compact else 10):
		var cr := Rect2(x + at * step, y, side, side)
		if at < _relics.size():
			cell(cr)
			icon(_relics[at]["icon"] as Texture2D, cr)
		else:
			cell(cr, false, true)
			_lock(cr.get_center())
	if compact:
		say("+4", Vector2(x + 6.0 * step + 2.0, y + 6.0), LABEL, DIM)
	y += side + 6.0
	if not compact:
		say("Worn relics work. 8 more slots open in the hub.", Vector2(x, y), BODY, MUTED)
		y += lh(BODY) + 14.0
	else:
		y += 4.0
	section("Quick slots", Vector2(x, y), w)
	y += lh(LABEL) + 8.0
	var names: Array[String] = ["Up", "Right", "Down", "Left"]
	var qstep: float = w / 4.0
	for at in 4:
		var qx: float = x + at * qstep
		var qr := Rect2(qx, y, side, side)
		var entry: Dictionary = _quick[at]
		cell(qr, false, entry.is_empty())
		if not entry.is_empty():
			icon(entry["icon"] as Texture2D, qr)
			if int(entry["count"]) > 1:
				say(str(int(entry["count"])), qr.end - Vector2(4, 8), BODY, TEXT, 0, true)
		say(names[at], Vector2(qx + side + 6.0, y + (0.0 if not compact else 1.0)), LABEL, DIM)
		if not compact:
			say(String(entry.get("name", "Empty")).replace(" Potion", "").replace("Small Healing", "Sm. heal"), Vector2(qx + side + 6.0, y + 13.0), BODY, TEXT if not entry.is_empty() else DIM)
	y += side + 16.0
	if compact:
		return
	section("Wizard", Vector2(x, y), w)
	y += lh(LABEL) + 10.0
	var stats: Array = [["Health", "84 / 100"], ["Speed", "100%"], ["Power", "110%"], ["Coins", "37"], ["Haste", "100%"], ["Keys", "1"]]
	var half: float = floorf((w - 24.0) * 0.5)
	for at in stats.size():
		var sx: float = x + (at % 2) * (half + 24.0)
		var sy: float = y + floorf(at / 2.0) * (lh(BODY) + 8.0)
		say(stats[at][0], Vector2(sx, sy), BODY, MUTED)
		say(stats[at][1], Vector2(sx + half, sy), BODY, TEXT, 2)
		hair(Vector2(sx, sy + lh(BODY) + 3.0), half, Color(TEXT, 0.06))


func _candidates_column(r: Rect2, compact: bool) -> void:
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var cw: float = chip("RB", Vector2(x, y - 2.0), true)
	say("Choose a staff for this hand", Vector2(x + cw + 8.0, y), BODY, TEXT)
	y += lh(BODY) + 12.0
	section("In the bag", Vector2(x, y), w)
	y += lh(LABEL) + 8.0
	var row_h: float = 26.0 if compact else 46.0
	var tile: float = 20.0 if compact else 38.0
	for at in _bag.size():
		var entry: Dictionary = _bag[at]
		if at == 1:
			focus_row(Rect2(x - 8.0, y - 4.0, w + 16.0, row_h))
		var t := Rect2(x + 4.0, y, tile, tile)
		cell(t, false, entry.has("empty"))
		var tx: float = t.end.x + 10.0
		if entry.has("empty"):
			say("Empty hand", Vector2(tx, y + 2.0), BODY, TEXT)
			if not compact:
				say("Unequip RB", Vector2(tx, y + 16.0), LABEL, DIM)
		else:
			staff_icon((entry["base"] as StaffBase).head, t.grow(-1), 0)
			var tier: int = int(entry["tier"])
			say(entry["name"], Vector2(tx, y + (2.0 if compact else 5.0)), BODY if compact else NUM, LootTier.colour_of(tier) if tier > 0 else TEXT)
			if not compact:
				for c in (entry["cards"] as Array).size():
					card_icon(entry["cards"][c], Rect2(tx + c * 16.0, y + 20.0, 14, 14))
			var better: int = 0
			var worse: int = 0
			for number: Array in NUMBERS:
				var v: int = _verdict(number, float(entry[number[1]]), float(_hands[0][number[1]]))
				better += 1 if v > 0 else 0
				worse += 1 if v < 0 else 0
			var vx: float = x + w - 4.0
			if worse > 0:
				vx -= say("%d worse" % worse, Vector2(vx, y + (2.0 if compact else 12.0)), BODY, WORSE, 2)
				arrow(Vector2(vx - 7.0, y + (6.0 if compact else 16.0)), false, WORSE)
				vx -= 20.0
			if better > 0:
				vx -= say("%d better" % better, Vector2(vx, y + (2.0 if compact else 12.0)), BODY, BETTER, 2)
				arrow(Vector2(vx - 7.0, y + (6.0 if compact else 16.0)), true, BETTER)
		y += row_h + 4.0
	y += 10.0
	_compare(Rect2(x, y, w, r.end.y - y), _bag[1], _hands[0], "vs Maul staff, on RB", compact)


func _socket(c: Vector2, filled: bool) -> void:
	if _pass != Pass.SHAPES:
		return
	if filled:
		_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color("#e08ad8"))
	_c.draw_polyline(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0), c + Vector2(0, -7)]), Color(TEXT, 0.45), 1.0)


func _lock(c: Vector2) -> void:
	c = c.round()
	var color := Color(TEXT, 0.2)
	box(Rect2(c + Vector2(-4, -1), Vector2(8, 6)), color)
	box(Rect2(c + Vector2(-3, -5), Vector2(1, 4)), color)
	box(Rect2(c + Vector2(2, -5), Vector2(1, 4)), color)
	box(Rect2(c + Vector2(-2, -6), Vector2(4, 1)), color)


static func _verdict(row: Array, new: float, old: float) -> int:
	if is_equal_approx(new, old):
		return 0
	return 1 if (new > old) == bool(row[2]) else -1


static func _value(key: String, value: float) -> String:
	match key:
		"delay":
			return secs(value)
		"spread":
			return "%d°" % int(value)
	return str(int(value))


static func _delta(key: String, new: float, old: float) -> String:
	var diff: float = new - old
	var sign: String = "+" if diff > 0.0 else "-"
	var amount: String = secs(absf(diff)) if key == "delay" else (("%d°" % int(absf(diff))) if key == "spread" else str(int(absf(diff))))
	var word: String = ""
	match key:
		"damage":
			word = "more" if diff > 0.0 else "less"
		"delay":
			word = "slower" if diff > 0.0 else "faster"
		"mana":
			word = "costlier" if diff > 0.0 else "cheaper"
		"spread":
			word = "wider" if diff > 0.0 else "tighter"
		"slots":
			word = "more" if diff > 0.0 else "fewer"
	return "%s%s %s" % [sign, amount, word]


## The comparison: the name in its tier's colour, what it is compared with, then each number. RAIL a
## grid (label, value, arrow and words); DOCK paired bars (the current in grey, the offered in its
## verdict's colour) with the words. Returns the height used.
func _compare(r: Rect2, cand: Dictionary, cur: Dictionary, against: String, compact: bool) -> float:
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var tier: int = int(cand.get("tier", 0))
	var tint: Color = LootTier.colour_of(tier) if tier > 0 else TEXT
	say(cand["name"], Vector2(x, y), NUM if not compact else BODY, tint)
	if tier > 0:
		var badge: String = LootTier.name_of(tier)
		var bw: float = tw(badge, LABEL) + 8.0
		ring(Rect2(x + w - bw, y - 1.0, bw, lh(LABEL) + 4.0), Color(tint, 0.6))
		say(badge, Vector2(x + w - bw + 4.0, y + 1.0), LABEL, tint)
	y += lh(NUM) + 3.0
	say(against, Vector2(x, y), BODY, MUTED)
	y += lh(BODY) + (8.0 if compact else 12.0)
	var gap: float = 6.0 if compact else 8.0
	if look == Look.RAIL:
		var value_x: float = x + (46.0 if compact else 72.0)
		var delta_x: float = value_x + (44.0 if compact else 60.0)
		for row: Array in NUMBERS:
			var key: String = row[1]
			var new: float = float(cand[key])
			var old: float = float(cur[key])
			say(row[3] if compact else row[0], Vector2(x, y + 1.0), LABEL, MUTED)
			say(_value(key, new), Vector2(value_x, y), BODY, TEXT)
			var v: int = _verdict(row, new, old)
			if v == 0:
				say("same", Vector2(delta_x + 10.0, y), BODY, DIM)
			else:
				var color: Color = BETTER if v > 0 else WORSE
				arrow(Vector2(delta_x + 3.0, y + 4.0), v > 0, color)
				say(_delta(key, new, old) + ("" if compact else (", better" if v > 0 else ", worse")), Vector2(delta_x + 10.0, y), BODY, color)
			y += lh(BODY) + gap
	else:
		var bar_x: float = x + (46.0 if compact else 72.0)
		var bar_w: float = (88.0 if compact else 160.0)
		var words_x: float = bar_x + bar_w + 12.0
		var tops: Dictionary = {"damage": 30.0, "delay": 0.5, "mana": 30.0, "spread": 10.0, "slots": 8.0}
		for row: Array in NUMBERS:
			var key: String = row[1]
			var new: float = float(cand[key])
			var old: float = float(cur[key])
			var v: int = _verdict(row, new, old)
			var color: Color = BETTER if v > 0 else (WORSE if v < 0 else TEXT)
			say(row[3] if compact else row[0], Vector2(x, y + 1.0), LABEL, MUTED)
			var top: float = float(tops[key])
			box(Rect2(bar_x, y + 1.0, bar_w, 3), Color(0, 0, 0, 0.5))
			box(Rect2(bar_x, y + 1.0, roundf(bar_w * clampf(old / top, 0.0, 1.0)), 3), Color(TEXT, 0.35))
			box(Rect2(bar_x, y + 5.0, bar_w, 3), Color(0, 0, 0, 0.5))
			box(Rect2(bar_x, y + 5.0, roundf(bar_w * clampf(new / top, 0.0, 1.0)), 3), color if v != 0 else Color(TEXT, 0.7))
			var words: String = _value(key, new) + "  " + ("same" if v == 0 else _delta(key, new, old))
			if v != 0:
				arrow(Vector2(words_x + 3.0, y + 4.0), v > 0, color)
			say(words, Vector2(words_x + (10.0 if v != 0 else 0.0), y), BODY, color if v != 0 else DIM)
			y += lh(BODY) + gap
		if not compact:
			box(Rect2(bar_x, y, 8, 3), Color(TEXT, 0.35))
			say("now", Vector2(bar_x + 12.0, y - 2.0), LABEL, DIM)
			box(Rect2(bar_x + 48.0, y, 8, 3), BETTER)
			say("offered", Vector2(bar_x + 60.0, y - 2.0), LABEL, DIM)
			y += 14.0
	y += 2.0
	say("Cards", Vector2(x, y + 3.0), LABEL, MUTED)
	var cx: float = x + (46.0 if compact else 72.0)
	for c in (cand["cards"] as Array).size():
		var cr := Rect2(cx + c * 18.0, y, 16, 16)
		card_icon(cand["cards"][c], cr)
		box(Rect2(cr.position.x, cr.end.y + 1.0, 16, 1), Color(kind_color(cand["cards"][c]), 0.8))
	y += 22.0
	return y - r.position.y


## One seat's Equipment screen in its quarter (four players): the slots left, the bag and a brief
## comparison right, the hints along the foot.
func _equipment_quarter(seat: int, q: Rect2) -> void:
	var inner: Rect2 = q.grow(-8)
	if look == Look.RAIL:
		backdrop(0.8, q)
		glass(inner, true)
	else:
		backdrop(0.93, q)
		box(Rect2(q.position.x, q.position.y if seat < 2 else q.end.y - 2.0, q.size.x, 2), Color(PLAYERS[seat], 0.9))
	var right: bool = seat % 2 == 1
	var bottom: bool = seat >= 2
	var mark_at := Vector2(inner.end.x if right else inner.position.x, inner.end.y if bottom else inner.position.y)
	seat_mark(seat, mark_at, -1.0 if right else 1.0, -1.0 if bottom else 1.0)
	var x: float = inner.position.x + 14.0
	var y: float = inner.position.y + 12.0
	say("Equipment", Vector2(x + (0.0 if right else 0.0), y), SUB, TEXT)
	y += 22.0
	_slots_column(Rect2(x, y, 286, 260), seat, true)
	_candidates_column(Rect2(x + 316.0, y - 22.0, inner.size.x - 330.0 - 14.0, 300), true)
	hints(Vector2(x, inner.end.y - 22.0), [["A", "Equip"], ["X", "Unequip"], ["B", "Back"]])


# --- 4. The item hint ---------------------------------------------------------------------

func _hint() -> void:
	var w: float = 296.0
	var h: float = 214.0
	var item: Vector2 = hint_at.round()
	if look == Look.RAIL:
		var x: float = clampf(item.x - floorf(w * 0.5), 16.0, 1264.0 - w)
		var y: float = item.y - 36.0 - h
		var r := Rect2(x, y, w, h)
		glass(r, true)
		hair(Vector2(x + 1, y), 40, GOLD)
		var ix: float = x + 14.0
		var iy: float = y + 12.0
		_compare(Rect2(ix, iy, w - 28.0, h), _bag[1], _hands[0], "vs Maul staff, on RB", true)
		hair(Vector2(ix, r.end.y - 30.0), w - 28.0, Color(TEXT, 0.1))
		var used: float = hints(Vector2(ix, r.end.y - 22.0), [["A", "Take"]])
		hints(Vector2(r.end.x - 14.0, r.end.y - 22.0), [["X", "Compare RT"]], false, true)
		if used < 0.0:
			return
		vhair(Vector2(item.x, r.end.y + 4.0), item.y - r.end.y - 16.0, Color(GOLD, 0.6))
	else:
		# Docked to the item: a card beside it, its notch pointing at the item, the prompt on its top.
		var x: float = item.x + 28.0
		var y: float = item.y - floorf(h * 0.5) - 20.0
		if x + w > 1264.0:
			x = item.x - 28.0 - w
		var r := Rect2(x, y, w, h + 20.0)
		glass(r, true)
		if _pass == Pass.SHAPES:
			var left_side: bool = x > item.x
			var nx: float = r.position.x if left_side else r.end.x
			var d: float = -8.0 if left_side else 8.0
			var ny: float = item.y - 10.0
			_c.draw_colored_polygon(PackedVector2Array([Vector2(nx, ny - 8.0), Vector2(nx + d, ny), Vector2(nx, ny + 8.0)]), Color(INK, 0.88))
		var top := Rect2(x, y, w, 30)
		cut_box(top, Color(1, 1, 1, 0.07))
		hints(Vector2(x + 12.0, y + 8.0), [["A", "Take"]])
		say("Free", Vector2(r.end.x - 12.0, y + 10.0), LABEL, DIM, 2)
		_compare(Rect2(x + 14.0, y + 42.0, w - 28.0, h), _bag[1], _hands[0], "vs Maul staff, on RB", true)
		hints(Vector2(x + 14.0, r.end.y - 24.0), [["X", "Compare RT"]])


# --- 5. The radial builder -----------------------------------------------------------------

const RING: Array[StringName] = [&"atom", &"beam", &"black_hole", &"bolt", &"dash", &"decoy", &"field", &"leap", &"pool", &"portal", &"pulse", &"rune", &"slam", &"spray", &"swing", &"wall",
	&"fire", &"frost", &"lightning", &"mend", &"oil", &"storm", &"void", &"water",
	&"bigger", &"blast", &"bounce", &"chain", &"echo", &"faster", &"homing", &"nova", &"orbit", &"pierce", &"plus_two", &"plus_three", &"return", &"shield", &"slow",
	&"burst", &"double", &"scatter", &"triple", &"on_hit", &"on_kill", &"on_cast", &"on_expire", &"timer"]


func _radial() -> void:
	var q := Rect2(0, 0, 640, 360)
	backdrop(0.5, q)
	var col: Rect2
	if look == Look.RAIL:
		col = Rect2(12, 12, 232, 336)
		glass(col, true)
		seat_mark(0, col.position, 1.0, 1.0)
	else:
		col = Rect2(0, 0, 244, 360)
		glass(col, true, "lt")
		box(Rect2(0, 0, 244, 2), Color(PLAYERS[0], 0.9))
	var x: float = col.position.x + 14.0
	var y: float = col.position.y + 14.0
	var cw: float = col.size.x - 28.0
	say("Builder", Vector2(x + 18.0, y), LABEL, MUTED)
	y += 14.0
	meter(Rect2(x, y, cw, 3), 0.84, HEALTH)
	meter(Rect2(x, y + 5.0, cw, 2), 0.9, MANA)
	y += 16.0
	var tx: float = x
	for hand in 4:
		tx += chip(HANDS[hand], Vector2(tx, y), hand == 1) + 5.0
	y += lh(BODY) + 12.0
	var slots: Array[StringName] = [&"fire", &"bolt", &"atom"]
	for at in 20:
		var r := Rect2(x + (at % 5) * 41.0, y + floorf(at / 5.0) * 34.0, 30, 30)
		cell(r, at == 2, at >= slots.size())
		if at < slots.size():
			card_icon(slots[at], r.grow(-1))
			box(Rect2(r.position.x, r.end.y + 1.0, r.size.x, 1), Color(kind_color(slots[at]), 0.9))
	y += 4.0 * 34.0 + 4.0
	say("Slot 3 of 20", Vector2(x, y), LABEL, MUTED)
	say("Cog staff", Vector2(x + cw, y - 1.0), BODY, TEXT, 2)
	y += 16.0
	hair(Vector2(x, y), cw, Color(TEXT, 0.1))
	y += 8.0
	# The pointed card's numbers here, beside the slot they would go in (the ring's hub stays clear).
	say("Atom", Vector2(x, y), NUM, TEXT)
	say("Carrier", Vector2(x + cw, y + 1.0), LABEL, CardKinds.COLORS[&"carrier"], 2)
	y += 16.0
	var sx: float = x
	for pair: Array in [["Dmg", "0.3"], ["Mana", "0.6"], ["Delay", "0.02s"]]:
		sx += say(pair[0], Vector2(sx, y + 1.0), LABEL, MUTED) + 4.0
		sx += say(pair[1], Vector2(sx, y), BODY, TEXT) + 12.0
	# The ring.
	var c := Vector2(446, 168)
	var outer: float = 124.0
	if _pass == Pass.SHAPES:
		_c.draw_circle(c, outer + 18.0, Color(INK, 0.62))
		_c.draw_arc(c, outer + 18.0, 0.0, TAU, 180, Color(1, 1, 1, 0.14), 1.0, false)
		_c.draw_arc(c, outer - 34.0, 0.0, TAU, 160, Color(1, 1, 1, 0.08), 1.0, false)
	var count: int = RING.size()
	for at in count:
		if at == 0:
			continue
		var angle: float = -PI * 0.5 + TAU * float(at) / float(count)
		var p: Vector2 = (c + Vector2(cos(angle), sin(angle)) * outer).round()
		box(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(kind_color(RING[at]), 0.85))
	for step: int in [-2, -1, 1, 2]:
		var at: int = (step + count) % count
		var angle: float = -PI * 0.5 + TAU * float(at) / float(count)
		var p: Vector2 = (c + Vector2(cos(angle), sin(angle)) * (outer - 18.0)).round()
		card_icon(RING[at], Rect2(p - Vector2(6, 6), Vector2(12, 12)))
	var pick := Rect2(c + Vector2(-18, -outer - 18.0), Vector2(36, 36))
	cut_box(pick, Color(INK, 0.95))
	ring(pick, GOLD)
	card_icon(RING[0], pick.grow(-2))
	say("x20", Vector2(pick.end.x + 5.0, pick.position.y + 3.0), BODY, TEXT, 0, true)
	# The hub: what the pointed card is, big, and what the trigger does.
	say("Atom", Vector2(c.x, c.y - 18.0), SUB, TEXT, 1)
	say("Carrier", Vector2(c.x, c.y + 2.0), LABEL, CardKinds.COLORS[&"carrier"], 1)
	say("RT put in", Vector2(c.x, c.y + 18.0), LABEL, DIM, 1)
	hints(Vector2(632, 330), [["RT", "Put in"], ["LT", "Undo"], ["Y", "Tree"], ["B", "Close"]], true, true)
