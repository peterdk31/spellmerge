extends Control
## THROWAWAY MOCKUP (shots/hud-style-mockups only, never merged): the HUD's new look the owner asked
## for on 2026-12-07 ("more modern and sharp": clean flat panels, and the HUD's text at the screen's
## resolution), drawn in code over the real game so three styles (`Style`) can be compared on the
## same five screens (`Screen`). Laid out in picture pixels (1280x720, scale 1): every line and edge
## is one picture pixel, the text is drawn at the screen's own resolution (`FontMode`: Departure Mono
## at 11 px, or the game's own pixel face drawn one art pixel to a picture pixel), and only the art
## (card icons, staff heads) is drawn at the picture's scale, as today, on a child layer at 2x.
##
## Three passes, so the art sits on the panels and the words on the art: this node draws the shapes,
## `_art` (scale 2) the icons, `_words` the text; each runs `_render` with `_pass` set and the
## helpers draw only in their own pass. No rules, no events: fixed loadouts.

const StaffHead := preload("res://hud/widgets/staff_head.gd")
const CardKinds := preload("res://hud/widgets/card_kinds.gd")
const DEPARTURE_PATH: String = "res://tests/screenshots/mock/fonts/DepartureMono-Regular.otf"

enum Style { MINIMAL, GLASS, ACCENT }
enum Screen { PLAY, PAUSE, EQUIPMENT, HINT, RADIAL, FONTS }
enum FontMode { DEPARTURE, PIXEL }
enum Pass { SHAPES, ART, TEXT }
enum Role { SMALL, BODY, BIG, TITLE }

const OUTLINE: Color = Color("#14121f")
const INK: Color = Color(0.078, 0.071, 0.122)
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const DIM: Color = Color("#6d6987")
const GOLD: Color = Color("#f2c230")
const GOLD_LIGHT: Color = Color("#fff3a6")
const BETTER: Color = Color("#6fd46a")
const WORSE: Color = Color("#e0592f")
const HEALTH: Color = Color("#e04545")
const HEALTH_BOSS: Color = Color("#e0592f")
const MANA: Color = Color("#6f86f0")
const PLAYERS: Array[Color] = [Color("#7fc0f0"), Color("#f59ab8"), Color("#8fd46a"), Color("#c99af0")]
const FACE_COLORS: Dictionary = {"A": Color("#4caf50"), "B": Color("#e0453a"), "X": Color("#3f7fe0"), "Y": Color("#f2c230")}
const HANDS: Array[String] = ["RB", "RT", "LB", "LT"]

var style: Style = Style.GLASS
var screen: Screen = Screen.PLAY
var font_mode: FontMode = FontMode.DEPARTURE
## Where the ground item is, in picture pixels (the HINT screen).
var hint_at: Vector2 = Vector2(640, 400)

var _spells: Node = null
var _pass: Pass = Pass.SHAPES
var _c: CanvasItem = null
var _art: Control = null
var _words: Control = null
var _departure: FontFile = null
var _pixel: FontFile = null

var _seats: Array[Dictionary] = []
var _hands: Array[Dictionary] = []
var _bag: Array[Dictionary] = []
var _relics: Array[Dictionary] = []
var _quick: Array[Dictionary] = []
var _ground: Dictionary = {}


func setup(spells: Node) -> void:
	_spells = spells
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)
	_departure = _make_departure()
	_pixel = _make_pixel_native()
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
			_play(true)
		Screen.PAUSE:
			_play(true)
			_pause()
		Screen.EQUIPMENT:
			_equipment()
		Screen.HINT:
			_play(false)
			_hint()
		Screen.RADIAL:
			_radial()
		Screen.FONTS:
			_fonts()


# --- Fonts ------------------------------------------------------------------------------

func _make_departure() -> FontFile:
	var file := FontFile.new()
	file.load_dynamic_font(DEPARTURE_PATH)
	file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	file.hinting = TextServer.HINTING_NONE
	file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	file.generate_mipmaps = false
	file.fixed_size = 11
	file.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	file.allow_system_fallback = false
	return file


## The game's own pixel face (art/ui/fonts/text.png) drawn one art pixel to a picture pixel: a font
## size here is a face of the sheet, at its own size, never doubled (PixelFont draws each art pixel
## as half a layout pixel, so two picture pixels at the HUD's 2x).
func _make_pixel_native() -> FontFile:
	var sheet: Image = PixelFont.SHEET
	var data: Dictionary = PixelFont.METRICS.data
	var pad: int = int(data["pad"])
	var chars: String = data["chars"]
	var file := FontFile.new()
	file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	file.generate_mipmaps = false
	file.allow_system_fallback = false
	file.hinting = TextServer.HINTING_NONE
	file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	for face: Dictionary in data["faces"]:
		var fs: int = int(face["size"])
		var page: Image = sheet.get_region(Rect2i(0, int(face["top"]), sheet.get_width(), int(face["height"])))
		var cell_height: int = int(face["cell_height"])
		var gap: int = int(face["gap"])
		var glyphs: Array = face["glyphs"]
		file.set_cache_ascent(0, fs, float(face["ascent"]) + 1.0)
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
				file.set_glyph_offset(0, cache, code, Vector2(float(floori(float(gap) * 0.5) - pad), float(-(int(face["ascent"]) + pad))))
				file.set_glyph_size(0, cache, code, cell.size)
				file.set_glyph_uv_rect(0, cache, code, cell)
				file.set_glyph_texture_idx(0, cache, code, 0)
	return file


func _font() -> Font:
	return _departure if font_mode == FontMode.DEPARTURE else _pixel


func _size(role: Role) -> int:
	if font_mode == FontMode.DEPARTURE:
		return 22 if role == Role.TITLE else 11
	match role:
		Role.SMALL:
			return 6
		Role.BODY:
			return 7
		Role.BIG:
			return 9
	return 12


## A line's height for `role`, in picture pixels.
func lh(role: Role) -> float:
	if font_mode == FontMode.DEPARTURE:
		return 24.0 if role == Role.TITLE else 12.0
	return ceilf(_font().get_height(_size(role)))


func tw(words: String, role: Role = Role.BODY) -> float:
	if role == Role.SMALL:
		words = words.to_upper()
	return _font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(role)).x


## `words` with its line's top-left at `at` (align 1 centred on at.x, 2 ending at at.x); its width.
## SMALL is the small caps: upper case at the body's size, quieter. Over the bare game (`bare`) the
## text keeps a one-pixel outline; on a panel a one-pixel hard shadow.
func say(words: String, at: Vector2, role: Role = Role.BODY, color: Color = TEXT, align: int = 0, bare: bool = false) -> float:
	if role == Role.SMALL:
		words = words.to_upper()
	var width: float = _font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(role)).x
	if _pass != Pass.TEXT:
		return width
	var x: float = at.x
	if align == 1:
		x -= roundf(width * 0.5)
	elif align == 2:
		x -= width
	var font: Font = _font()
	var fs: int = _size(role)
	var baseline: Vector2 = Vector2(x, at.y + font.get_ascent(fs)).round()
	if font_mode == FontMode.DEPARTURE and role == Role.TITLE:
		baseline.y = at.y + 18.0
	elif font_mode == FontMode.DEPARTURE:
		baseline.y = at.y + 9.0
	if bare or style == Style.MINIMAL:
		if font_mode == FontMode.PIXEL:
			_c.draw_string_outline(font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 1, OUTLINE)
		else:
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
				_c.draw_string(font, baseline + d, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OUTLINE)
	else:
		_c.draw_string(font, baseline + Vector2(1, 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(OUTLINE, 0.85))
	_c.draw_string(font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return width


# --- Shapes -----------------------------------------------------------------------------

func box(r: Rect2, color: Color) -> void:
	if _pass == Pass.SHAPES and r.size.x > 0.0 and r.size.y > 0.0:
		_c.draw_rect(Rect2(r.position.round(), r.size.round()), color)


## A rect with its corners cut by one pixel (the fill of a glass panel).
func cut_box(r: Rect2, color: Color) -> void:
	box(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), color)
	box(Rect2(r.position.x, r.position.y + 1, r.size.x, r.size.y - 2), color)
	box(Rect2(r.position.x + 1, r.end.y - 1, r.size.x - 2, 1), color)


func hair(at: Vector2, width: float, color: Color) -> void:
	box(Rect2(at, Vector2(width, 1)), color)


func vhair(at: Vector2, height: float, color: Color) -> void:
	box(Rect2(at, Vector2(1, height)), color)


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


## A panel in the style: none (MINIMAL), dark glass with a light edge and a stepped shadow (GLASS),
## a dark slab with an accent bar on its `bar` side, -1 left, 1 right, 0 top (ACCENT). `accent`
## is whose it is (a player's colour, gold for a menu).
func panel(r: Rect2, accent: Color, bar: int = -1, strong: bool = false) -> void:
	match style:
		Style.MINIMAL:
			return
		Style.GLASS:
			box(Rect2(r.position.x + 2, r.end.y, r.size.x - 4, 2), Color(0, 0, 0, 0.30))
			box(Rect2(r.position.x + 4, r.end.y + 2, r.size.x - 8, 2), Color(0, 0, 0, 0.14))
			cut_box(r, Color(INK, 0.86 if strong else 0.70))
			hair(Vector2(r.position.x + 1, r.position.y), r.size.x - 2, Color(1, 1, 1, 0.22))
			hair(Vector2(r.position.x + 1, r.end.y - 1), r.size.x - 2, Color(1, 1, 1, 0.07))
			vhair(Vector2(r.position.x, r.position.y + 1), r.size.y - 2, Color(1, 1, 1, 0.12))
			vhair(Vector2(r.end.x - 1, r.position.y + 1), r.size.y - 2, Color(1, 1, 1, 0.12))
			var run: float = minf(32.0, r.size.x * 0.5)
			if bar > 0:
				hair(Vector2(r.end.x - 1 - run, r.position.y), run, accent)
			else:
				hair(Vector2(r.position.x + 1, r.position.y), run, accent)
		Style.ACCENT:
			box(r, Color(INK, 0.92 if strong else 0.82))
			match bar:
				-1:
					box(Rect2(r.position, Vector2(3, r.size.y)), accent)
				1:
					box(Rect2(Vector2(r.end.x - 3, r.position.y), Vector2(3, r.size.y)), accent)
				_:
					box(Rect2(r.position, Vector2(r.size.x, 2)), accent)


## A small-caps section label and, in MINIMAL and ACCENT, a hairline after it to `width`.
func section(words: String, at: Vector2, width: float, accent: Color = GOLD) -> void:
	var color: Color = accent if style == Style.ACCENT else MUTED
	var used: float = say(words, at, Role.SMALL, color)
	if style != Style.GLASS:
		hair(Vector2(at.x + used + 8, at.y + floorf(lh(Role.SMALL) * 0.5)), width - used - 8, Color(TEXT, 0.16))


## A line filled to `share`: MINIMAL a thin line on a faint track with a hard shadow, GLASS a flat
## fill in a dark track, ACCENT the same with a tick each tenth.
func meter(r: Rect2, share: float, color: Color, ticks: bool = true) -> void:
	var fill := Rect2(r.position, Vector2(roundf(r.size.x * clampf(share, 0.0, 1.0)), r.size.y))
	match style:
		Style.MINIMAL:
			box(Rect2(r.position + Vector2(1, 1), r.size), Color(OUTLINE, 0.8))
			box(r, Color(TEXT, 0.16))
			box(fill, color)
		Style.GLASS:
			box(r, Color(0, 0, 0, 0.55))
			box(fill, color)
		Style.ACCENT:
			box(r.grow(1), Color(OUTLINE, 0.9))
			box(r, Color(0, 0, 0, 0.6))
			box(fill, color)
			if ticks and r.size.y >= 4.0:
				for i in range(1, 10):
					var x: float = r.position.x + roundf(r.size.x * float(i) / 10.0)
					vhair(Vector2(x, r.position.y), r.size.y, Color(OUTLINE, 0.55))


## A button's glyph, flat: a face button a disc in its colour with its letter, any other a keycap
## of its word. Top-left at `at`, one line tall; returns its width.
func chip(word: String, at: Vector2, active: bool = false) -> float:
	var h: float = lh(Role.BODY) + 4.0
	if FACE_COLORS.has(word):
		var d: float = h
		var c: Vector2 = at + Vector2(d, d) * 0.5
		if _pass == Pass.SHAPES:
			_c.draw_circle(c + Vector2(0, 1), d * 0.5, Color(OUTLINE, 0.8))
			_c.draw_circle(c, d * 0.5, FACE_COLORS[word])
		_say_plain(word, Vector2(c.x, at.y + 2.0), INK, 1)
		return d
	var w: float = tw(word) + 8.0
	var r := Rect2(at, Vector2(w, h))
	match style:
		Style.MINIMAL:
			_ring(r, Color(TEXT, 0.9 if active else 0.45))
			_say_plain(word, at + Vector2(4, 2), GOLD if active else TEXT, 0, true)
		Style.GLASS:
			cut_box(r, Color(1, 1, 1, 0.18 if active else 0.10))
			hair(Vector2(r.position.x + 1, r.position.y), r.size.x - 2, Color(1, 1, 1, 0.3))
			if active:
				_ring(r, GOLD)
			_say_plain(word, at + Vector2(4, 2), TEXT)
		Style.ACCENT:
			box(r, GOLD if active else Color(TEXT, 0.85))
			_say_plain(word, at + Vector2(4, 2), INK)
	return w


## Text with no outline or shadow (inside a chip).
func _say_plain(words: String, at: Vector2, color: Color, align: int = 0, outline: bool = false) -> void:
	if _pass != Pass.TEXT:
		return
	var font: Font = _font()
	var fs: int = _size(Role.BODY)
	var x: float = at.x
	if align == 1:
		x -= roundf(tw(words) * 0.5)
	var baseline := Vector2(x, at.y + (9.0 if font_mode == FontMode.DEPARTURE else font.get_ascent(fs))).round()
	if outline:
		_c.draw_string(font, baseline + Vector2(1, 1), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OUTLINE)
	_c.draw_string(font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _ring(r: Rect2, color: Color) -> void:
	hair(r.position, r.size.x, color)
	hair(Vector2(r.position.x, r.end.y - 1), r.size.x, color)
	vhair(Vector2(r.position.x, r.position.y + 1), r.size.y - 2, color)
	vhair(Vector2(r.end.x - 1, r.position.y + 1), r.size.y - 2, color)


## The focused row's mark over `r`.
func focus(r: Rect2) -> void:
	match style:
		Style.MINIMAL:
			box(Rect2(r.position, Vector2(2, r.size.y)), GOLD)
			hair(Vector2(r.position.x, r.end.y - 1), r.size.x, Color(GOLD, 0.5))
		Style.GLASS:
			cut_box(r, Color(1, 1, 1, 0.07))
			_ring(r, Color(GOLD, 0.9))
		Style.ACCENT:
			box(r, Color(GOLD, 0.13))
			box(Rect2(r.position, Vector2(3, r.size.y)), GOLD)


## A slot's tile (an item's cell): MINIMAL a faint ring, GLASS a faint cell, ACCENT a dark cell.
func cell(r: Rect2, focused: bool = false, empty: bool = false) -> void:
	match style:
		Style.MINIMAL:
			_ring(r, Color(TEXT, 0.12 if empty else 0.25))
		Style.GLASS:
			cut_box(r, Color(1, 1, 1, 0.04 if empty else 0.08))
		Style.ACCENT:
			box(r, Color(0, 0, 0, 0.35 if empty else 0.5))
	if focused:
		_ring(r.grow(1), GOLD)


## Hints: [button, words] pairs from `at` along a row; returns the width.
func hints(at: Vector2, pairs: Array, bare: bool = false) -> float:
	var x: float = at.x
	for pair: Array in pairs:
		x += chip(pair[0], Vector2(x, at.y)) + 5.0
		x += say(pair[1], Vector2(x, at.y + 2.0), Role.BODY, TEXT if not bare else TEXT, 0, bare) + 16.0
	return x - at.x


func backdrop(alpha: float) -> void:
	box(Rect2(0, 0, 1280, 720), Color(INK, alpha))


# --- The data ---------------------------------------------------------------------------

func _build_data() -> void:
	_seats = [
		{"hp": 84, "max": 100, "stagger": 0.35, "coins": 37, "keys": 1, "staffs": [[&"dash"], [&"fire", &"bolt"], [&"plus_two", &"bolt", &"homing", &"frost"], [&"atom", &"chain", &"pierce"]], "next": [0, 1, 2, 0], "mana": [1.0, 0.72, 0.4, 0.9], "cool": [0.0, 0.0, 0.6, 0.0]},
		{"hp": 61, "max": 100, "stagger": 0.0, "coins": 12, "keys": 0, "staffs": [[&"dash"], [&"frost", &"spray"], [&"bolt", &"bounce", &"bounce"], []], "next": [0, 0, 1, 0], "mana": [1.0, 0.5, 0.85, 0.0], "cool": [0.0, 0.3, 0.0, 0.0]},
		{"hp": 100, "max": 100, "stagger": 0.62, "coins": 54, "keys": 2, "staffs": [[&"leap"], [&"swing", &"fire"], [&"beam", &"lightning"], [&"on_hit", &"pulse", &"bigger"]], "next": [0, 1, 0, 2], "mana": [1.0, 1.0, 0.3, 0.66], "cool": [0.0, 0.0, 0.0, 0.0]},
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
	_ground = _bag[1]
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


# --- 1. Play: the corner panels and the boss bar ---------------------------------------

func _play(with_boss: bool) -> void:
	for seat in 4:
		_corner_panel(seat)
	if with_boss:
		_boss_bar()


func _corner_panel(seat: int) -> void:
	var data: Dictionary = _seats[seat]
	var right: bool = seat % 2 == 1
	var bottom: bool = seat >= 2
	var pad: float = 0.0 if style == Style.MINIMAL else 10.0
	var inner_w: float = 236.0
	var row_h: float = 22.0
	var staffs: Array = data["staffs"]
	var rows: int = 0
	for cards: Array in staffs:
		if not cards.is_empty():
			rows += 1
	var hp_h: float = [3.0, 5.0, 6.0][style]
	var content_h: float = lh(Role.BODY) + 6.0 + hp_h + 4.0 + 8.0 + maxf(rows * row_h - 4.0, 56.0)
	var w: float = inner_w + pad * 2.0 + (4.0 if style == Style.ACCENT else 0.0)
	var h: float = content_h + pad * 2.0
	var margin: float = 14.0
	var x: float = (1280.0 - margin - w) if right else margin
	var y: float = (720.0 - margin - h) if bottom else margin
	var accent: Color = PLAYERS[seat]
	panel(Rect2(x, y, w, h), accent, 1 if right else -1)
	var ox: float = x + pad + (4.0 if style == Style.ACCENT and not right else 0.0)
	var oy: float = y + pad
	if style == Style.MINIMAL:
		# The seat's mark: a short corner of two hairlines in its colour, on the panel's outer corner.
		var cx: float = (x + w + 6.0) if right else (x - 6.0)
		var cy: float = (y + h + 6.0) if bottom else (y - 6.0)
		box(Rect2(cx - (16.0 if right else 0.0), cy - (1.0 if bottom else 0.0), 16, 1), accent)
		box(Rect2(cx - (1.0 if right else 0.0), cy - (16.0 if bottom else 0.0), 1, 16), accent)
	# The header: the seat, its coins and keys.
	var tag: String = "P%d" % (seat + 1)
	if style == Style.ACCENT:
		var tag_w: float = tw(tag) + 8.0
		box(Rect2(ox, oy, tag_w, lh(Role.BODY) + 2.0), accent)
		_say_plain(tag, Vector2(ox + 4.0, oy + 1.0), INK)
	else:
		say(tag, Vector2(ox, oy), Role.SMALL, accent)
	var hx: float = ox + inner_w
	var coins: String = str(int(data["coins"]))
	hx -= say(coins, Vector2(hx, oy), Role.BODY, TEXT, 2)
	box(Rect2(hx - 9.0, oy + 3.0, 6, 6), GOLD)
	box(Rect2(hx - 8.0, oy + 4.0, 2, 2), GOLD_LIGHT)
	hx -= 18.0
	if int(data["keys"]) > 0:
		hx -= say(str(int(data["keys"])), Vector2(hx, oy), Role.BODY, TEXT, 2)
		_key_icon(Vector2(hx - 11.0, oy + 2.0))
	oy += lh(Role.BODY) + 6.0
	# Health: the line, its number in a fixed cell.
	var line_w: float = inner_w - 64.0
	var share: float = float(data["hp"]) / float(data["max"])
	meter(Rect2(ox, oy, line_w, hp_h), share, HEALTH)
	var num_y: float = oy + floorf(hp_h * 0.5) - floorf(lh(Role.BODY) * 0.5)
	var nx: float = ox + line_w + 8.0
	nx += say(str(int(data["hp"])), Vector2(nx, num_y), Role.BODY, TEXT)
	say("/%d" % int(data["max"]), Vector2(nx, num_y), Role.BODY, DIM)
	oy += hp_h + 2.0
	# Stagger: a thin gold line under the health.
	var stagger_h: float = 1.0 if style == Style.MINIMAL else 2.0
	if float(data["stagger"]) > 0.0:
		box(Rect2(ox, oy, roundf(line_w * float(data["stagger"])), stagger_h), GOLD)
	oy += 2.0 + 8.0
	# The staff rows, and the quick cross beside them.
	var rows_top: float = oy
	for hand in 4:
		var cards: Array = staffs[hand]
		if cards.is_empty():
			continue
		var cw: float = chip(HANDS[hand], Vector2(ox, oy))
		var cool: float = float(data["cool"][hand])
		if cool > 0.0:
			box(Rect2(ox, oy, roundf(cw * cool), lh(Role.BODY) + 4.0), Color(INK, 0.55))
		var cx: float = ox + 30.0
		var next: int = int(data["next"][hand])
		for at in cards.size():
			var r := Rect2(cx + at * 16.0, oy, 14, 14)
			if style == Style.ACCENT:
				box(r, Color(0, 0, 0, 0.35))
			card_icon(cards[at], r)
			if at == next:
				box(Rect2(r.position.x, r.end.y + 1.0, 14, 2), GOLD)
			else:
				box(Rect2(r.position.x, r.end.y + 1.0, 14, 1), Color(kind_color(cards[at]), 0.7))
		var mana_w: float = 136.0
		meter(Rect2(cx, oy + 18.0, mana_w, 2), float(data["mana"][hand]), MANA, false)
		oy += row_h
	_quick_cross(Vector2(ox + inner_w - 58.0, rows_top - 2.0), seat)


func _key_icon(at: Vector2) -> void:
	box(Rect2(at + Vector2(0, 1), Vector2(5, 5)), GOLD)
	box(Rect2(at + Vector2(1, 2), Vector2(3, 3)), INK)
	box(Rect2(at + Vector2(5, 3), Vector2(5, 1)), GOLD)
	box(Rect2(at + Vector2(8, 4), Vector2(1, 2)), GOLD)


## The quick slots as a cross of four cells, 18 a cell, each its item and count.
func _quick_cross(at: Vector2, seat: int) -> void:
	var places: Array[Vector2] = [Vector2(20, 0), Vector2(40, 20), Vector2(20, 40), Vector2(0, 20)]
	for slot in 4:
		var r := Rect2(at + places[slot], Vector2(18, 18))
		var entry: Dictionary = _quick[(slot + seat) % 4]
		cell(r, false, entry.is_empty())
		if entry.is_empty():
			continue
		icon(entry["icon"] as Texture2D, r.grow(-1))
		if int(entry["count"]) > 1 and font_mode == FontMode.PIXEL:
			say(str(int(entry["count"])), r.end - Vector2(4, 8), Role.SMALL, TEXT, 0, true)
		elif int(entry["count"]) > 1:
			say(str(int(entry["count"])), r.end - Vector2(5, 10), Role.BODY, TEXT, 0, true)
	box(Rect2(at + Vector2(27, 27), Vector2(4, 4)), Color(TEXT, 0.3))


func _boss_bar() -> void:
	var w: float = 520.0
	var bar_h: float = [4.0, 6.0, 8.0][style]
	var x: float = 640.0 - w * 0.5
	var y: float = 18.0
	var pad: float = 0.0 if style == Style.MINIMAL else 10.0
	var h: float = lh(Role.BODY) + 6.0 + bar_h + 6.0
	panel(Rect2(x - pad, y - pad, w + pad * 2.0, h + pad * 2.0), HEALTH_BOSS, 0)
	say("The Old Broom", Vector2(x, y), Role.SMALL, TEXT)
	say("62%", Vector2(x + w, y), Role.BODY, TEXT, 2)
	say("Boss", Vector2(x + w - 40.0, y), Role.SMALL, DIM, 2)
	var by: float = y + lh(Role.BODY) + 6.0
	meter(Rect2(x, by, w, bar_h), 0.62, HEALTH_BOSS)
	for mark: float in [0.66, 0.33]:
		var mx: float = x + roundf(w * mark)
		box(Rect2(mx, by - 2.0, 1, bar_h + 4.0), Color(TEXT, 0.35 if mark > 0.62 else 0.85))
	var sy: float = by + bar_h + 3.0
	box(Rect2(x, sy, roundf(w * 0.4), 2), GOLD)
	box(Rect2(x + roundf(w * 0.8), sy - 1.0, 1, 4), TEXT)


# --- 2. The pause menu's Gameplay tab ---------------------------------------------------

const TABS: Array[String] = ["Graphics", "Performance", "Audio", "Interface", "Gameplay"]


func _pause() -> void:
	backdrop(0.55 if style != Style.MINIMAL else 0.72)
	var r := Rect2(352, 196, 576, 282)
	panel(r, GOLD, 0, true)
	var x: float = r.position.x + 28.0
	var y: float = r.position.y + 22.0
	var right: float = r.end.x - 28.0
	say("Settings", Vector2(x, y), Role.TITLE, TEXT)
	say("P1", Vector2(right, y + (8.0 if font_mode == FontMode.DEPARTURE else 4.0)), Role.SMALL, PLAYERS[0], 2)
	y += lh(Role.TITLE) + 16.0
	# The tabs: LB and RB at the row's ends, the words between, the open one marked.
	chip("LB", Vector2(x, y - 2.0))
	var rb_w: float = tw("RB") + 8.0
	chip("RB", Vector2(right - rb_w, y - 2.0))
	var words_w: float = 0.0
	for tab: String in TABS:
		words_w += tw(tab.to_upper()) + 20.0
	var tx: float = roundf(r.get_center().x - words_w * 0.5) + 10.0
	for tab: String in TABS:
		var open: bool = tab == "Gameplay"
		var tab_w: float = tw(tab.to_upper())
		if open:
			match style:
				Style.MINIMAL:
					hair(Vector2(tx, y + lh(Role.BODY) + 4.0), tab_w, GOLD)
				Style.GLASS:
					var pill := Rect2(tx - 6.0, y - 4.0, tab_w + 12.0, lh(Role.BODY) + 8.0)
					cut_box(pill, Color(1, 1, 1, 0.10))
					hair(Vector2(pill.position.x + 1, pill.end.y - 1), pill.size.x - 2, GOLD)
				Style.ACCENT:
					box(Rect2(tx - 6.0, y + lh(Role.BODY) + 3.0, tab_w + 12.0, 2), GOLD)
		say(tab, Vector2(tx, y), Role.SMALL, (GOLD if style == Style.MINIMAL else TEXT) if open else DIM)
		tx += tab_w + 20.0
	y += lh(Role.BODY) + 10.0
	hair(Vector2(x, y), right - x, Color(TEXT, 0.12))
	y += 18.0
	var rows: Array = [["Enemy telegraphs", "Off", "Draws the lane where an enemy's wind-up will strike."], ["Boss telegraphs", "On", "Draws the lane where a boss's wind-up will strike."]]
	for at in rows.size():
		var row: Array = rows[at]
		var row_r := Rect2(x - 10.0, y - 8.0, right - x + 20.0, lh(Role.BODY) + 16.0)
		var focused: bool = at == 0
		if focused:
			focus(row_r)
		say(row[0], Vector2(x + 4.0, y), Role.BODY, GOLD if focused and style == Style.MINIMAL else TEXT)
		var value: String = row[1]
		var vx: float = right - 4.0
		if focused:
			vx -= say(">", Vector2(vx, y), Role.BODY, GOLD, 2) + 8.0
		vx -= say(value, Vector2(vx, y), Role.BODY, TEXT, 2)
		if focused:
			say("<", Vector2(vx - 8.0, y), Role.BODY, GOLD, 2)
		y += row_r.size.y + 4.0
	y += 6.0
	say(rows[0][2], Vector2(x + 4.0, y), Role.BODY, MUTED)
	var foot_y: float = r.end.y - 22.0 - lh(Role.BODY)
	hair(Vector2(x, foot_y - 12.0), right - x, Color(TEXT, 0.12))
	hints(Vector2(x, foot_y), [["A", "Change"], ["B", "Back"]])
	say("LB / RB  tabs", Vector2(right, foot_y + 2.0), Role.SMALL, DIM, 2)


# --- 3. The Equipment screen, layout A -------------------------------------------------

const NUMBERS: Array = [["Damage", "damage", true], ["Delay", "delay", false], ["Mana", "mana", false], ["Spread", "spread", false], ["Slots", "slots", true]]


func _equipment() -> void:
	backdrop(0.84)
	var left := Rect2(28, 28, 600, 560)
	var right := Rect2(652, 28, 600, 560)
	var x: float = left.position.x + (0.0 if style == Style.MINIMAL else 20.0)
	var y: float = left.position.y + (0.0 if style == Style.MINIMAL else 18.0)
	var lw: float = left.size.x - (0.0 if style == Style.MINIMAL else 40.0)
	panel(left, PLAYERS[0], -1, true)
	say("Equipment", Vector2(x + (4.0 if style == Style.ACCENT else 0.0), y), Role.TITLE, TEXT)
	say("P1", Vector2(x + lw, y + (8.0 if font_mode == FontMode.DEPARTURE else 4.0)), Role.SMALL, PLAYERS[0], 2)
	y += lh(Role.TITLE) + 16.0
	section("Staffs", Vector2(x, y), lw)
	y += lh(Role.SMALL) + 8.0
	for hand in 4:
		var staff: Dictionary = _hands[hand]
		var row := Rect2(x - 8.0, y - 4.0, lw + 16.0, 44.0)
		if hand == 0:
			focus(row)
		chip(HANDS[hand], Vector2(x + 2.0, y + 9.0), hand == 0)
		var tile := Rect2(x + 40.0, y, 36, 36)
		cell(tile, false, staff.is_empty())
		if staff.is_empty():
			say("Empty hand", Vector2(x + 88.0, y + 2.0), Role.BODY, DIM)
			say("A  choose a staff from the bag", Vector2(x + 88.0, y + 20.0), Role.SMALL, DIM)
		else:
			staff_icon((staff["base"] as StaffBase).head, tile.grow(-2), 0)
			say(staff["name"], Vector2(x + 88.0, y + 2.0), Role.BODY, TEXT)
			var sx: float = x + 88.0
			for pair: Array in [["Dmg", str(int(staff["damage"]))], ["Dly", secs(staff["delay"])], ["Mana", str(int(staff["mana"]))]]:
				sx += say(pair[0], Vector2(sx, y + 20.0), Role.SMALL, MUTED) + 5.0
				sx += say(pair[1], Vector2(sx, y + 20.0), Role.BODY, TEXT) + 14.0
			var cx: float = x + 340.0
			for at in (staff["cards"] as Array).size():
				var r := Rect2(cx + at * 18.0, y + 2.0, 16, 16)
				card_icon(staff["cards"][at], r)
				box(Rect2(r.position.x, r.end.y + 1.0, 16, 1), Color(kind_color(staff["cards"][at]), 0.8))
			_socket(Vector2(x + lw - 14.0, y + 18.0), hand == 1)
		y += 48.0
	y += 10.0
	section("Relics  2/10", Vector2(x, y), lw)
	y += lh(Role.SMALL) + 8.0
	for at in 10:
		var r := Rect2(x + at * 40.0, y, 34, 34)
		if at < _relics.size():
			cell(r)
			icon(_relics[at]["icon"] as Texture2D, r.grow(-1))
		else:
			cell(r, false, true)
			_lock(r.get_center())
	y += 42.0
	say("Only worn relics work. 8 more slots unlock in the hub.", Vector2(x, y), Role.BODY, MUTED)
	y += lh(Role.BODY) + 18.0
	section("Quick slots", Vector2(x, y), lw)
	y += lh(Role.SMALL) + 8.0
	var dirs: Array[String] = ["Up", "Right", "Down", "Left"]
	for at in 4:
		var qx: float = x + at * 148.0
		var r := Rect2(qx, y, 30, 30)
		var entry: Dictionary = _quick[at]
		cell(r, false, entry.is_empty())
		if not entry.is_empty():
			icon(entry["icon"] as Texture2D, r.grow(-1))
			if int(entry["count"]) > 1:
				say(str(int(entry["count"])), r.end - Vector2(6, 11), Role.BODY, TEXT, 0, true)
		say(dirs[at], Vector2(qx + 38.0, y + 1.0), Role.SMALL, DIM)
		say(String(entry.get("name", "Empty")).replace(" Potion", "").replace("Small Healing", "Sm. Heal"), Vector2(qx + 38.0, y + 15.0), Role.BODY, TEXT if not entry.is_empty() else DIM)
	y += 48.0
	section("Wizard", Vector2(x, y), lw)
	y += lh(Role.SMALL) + 10.0
	var stats: Array = [["Health", "84 / 100"], ["Speed", "100%"], ["Power", "110%"], ["Coins", "37"], ["Haste", "100%"], ["Keys", "1"]]
	for at in stats.size():
		var sx: float = x + (at % 2) * 300.0
		var sy: float = y + floorf(at / 2.0) * (lh(Role.BODY) + 8.0)
		say(stats[at][0], Vector2(sx, sy), Role.BODY, MUTED)
		say(stats[at][1], Vector2(sx + 260.0, sy), Role.BODY, TEXT, 2)
		if style != Style.ACCENT:
			hair(Vector2(sx, sy + lh(Role.BODY) + 3.0), 260.0, Color(TEXT, 0.06))
	# The right column: the hand's candidates, then the comparison card.
	panel(right, GOLD, -1, true)
	x = right.position.x + (0.0 if style == Style.MINIMAL else 20.0)
	y = right.position.y + (0.0 if style == Style.MINIMAL else 18.0)
	var rw: float = right.size.x - (0.0 if style == Style.MINIMAL else 40.0)
	var cw: float = chip("RB", Vector2(x + (4.0 if style == Style.ACCENT else 0.0), y + 4.0), true)
	say("Hand: choose a staff", Vector2(x + cw + 10.0 + (4.0 if style == Style.ACCENT else 0.0), y + 6.0), Role.BODY, TEXT)
	hints(Vector2(x + rw - 100.0, y + 4.0), [["View", "Bag"]])
	y += lh(Role.TITLE) + 16.0
	section("In the bag", Vector2(x, y), rw)
	y += lh(Role.SMALL) + 8.0
	for at in _bag.size():
		var entry: Dictionary = _bag[at]
		var row := Rect2(x - 8.0, y - 4.0, rw + 16.0, 40.0)
		if at == 1:
			focus(row)
		var tile := Rect2(x + 4.0, y, 32, 32)
		cell(tile, false, entry.has("empty"))
		var name_color: Color = TEXT
		if entry.has("empty"):
			say("-", Vector2(tile.get_center().x, y + 10.0), Role.BODY, DIM, 1)
			say("Empty hand", Vector2(x + 48.0, y + 2.0), Role.BODY, TEXT)
			say("Unequip RB", Vector2(x + 48.0, y + 18.0), Role.SMALL, DIM)
		else:
			staff_icon((entry["base"] as StaffBase).head, tile.grow(-2), 0)
			if int(entry["tier"]) > 0:
				name_color = LootTier.colour_of(int(entry["tier"]))
			say(entry["name"], Vector2(x + 48.0, y + 2.0), Role.BODY, name_color)
			for c in (entry["cards"] as Array).size():
				card_icon(entry["cards"][c], Rect2(x + 48.0 + c * 14.0, y + 17.0, 12, 12))
			var better: int = 0
			var worse: int = 0
			for number: Array in NUMBERS:
				var v: int = _verdict(number, float(entry[number[1]]), float(_hands[0][number[1]]))
				better += 1 if v > 0 else 0
				worse += 1 if v < 0 else 0
			var vx: float = x + rw - 4.0
			if worse > 0:
				vx -= say("%d worse" % worse, Vector2(vx, y + 8.0), Role.BODY, WORSE, 2)
				_arrow(Vector2(vx - 8.0, y + 14.0), false, WORSE)
				vx -= 24.0
			if better > 0:
				vx -= say("%d better" % better, Vector2(vx, y + 8.0), Role.BODY, BETTER, 2)
				_arrow(Vector2(vx - 8.0, y + 14.0), true, BETTER)
		y += 44.0
	y += 14.0
	var card := Rect2(x, y, rw, 250.0)
	_compare_card(card, _bag[1], _hands[0], "vs Maul staff (RB)", false, false)
	hints(Vector2(28.0, 610.0), [["A", "Equip"], ["B", "Back"], ["X", "Unequip"], ["RB", "Jump to hand"]], style == Style.MINIMAL)


func _socket(c: Vector2, filled: bool) -> void:
	if _pass != Pass.SHAPES:
		return
	var points := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0), c + Vector2(0, -8)])
	if filled:
		_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), Color("#e08ad8"))
	_c.draw_polyline(points, Color(TEXT, 0.5), 1.0)


func _lock(c: Vector2) -> void:
	c = c.round()
	var color: Color = Color(TEXT, 0.22)
	box(Rect2(c + Vector2(-5, -1), Vector2(10, 7)), color)
	box(Rect2(c + Vector2(-4, -6), Vector2(1, 5)), color)
	box(Rect2(c + Vector2(3, -6), Vector2(1, 5)), color)
	box(Rect2(c + Vector2(-3, -7), Vector2(6, 1)), color)


func _arrow(c: Vector2, up: bool, color: Color) -> void:
	if _pass != Pass.SHAPES:
		return
	var tip: float = -4.0 if up else 4.0
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, tip), c + Vector2(-4, -tip), c + Vector2(4, -tip)]), color)


static func _verdict(row: Array, new: float, old: float) -> int:
	if is_equal_approx(new, old):
		return 0
	return 1 if (new > old) == bool(row[2]) else -1


static func _number_words(key: String, value: float) -> String:
	match key:
		"delay":
			return secs(value)
		"spread":
			return "%d°" % int(value)
	return str(int(value))


static func _delta_words(key: String, new: float, old: float) -> String:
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


## The stats and comparison card of `cand` against `cur` in `r` (its own panel when `own_panel`):
## the name in its tier's colour and the tier's word, what it is compared with, each number with an
## arrow and words, its cards. Returns the height used.
func _compare_card(r: Rect2, cand: Dictionary, cur: Dictionary, against: String, compact: bool, own_panel: bool) -> float:
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	if not own_panel:
		if style == Style.GLASS:
			hair(Vector2(x, y), w, Color(TEXT, 0.12))
		section("Compared", Vector2(x, y + (8.0 if style == Style.GLASS else 0.0)), w)
		y += lh(Role.SMALL) + (18.0 if style == Style.GLASS else 10.0)
	var tier: int = int(cand.get("tier", 0))
	var tint: Color = LootTier.colour_of(tier) if tier > 0 else TEXT
	say(cand["name"], Vector2(x, y), Role.BIG if font_mode == FontMode.PIXEL else Role.BODY, tint)
	if tier > 0:
		say(LootTier.name_of(tier), Vector2(x + w, y), Role.SMALL, tint, 2)
	y += lh(Role.BODY) + 4.0
	say(against, Vector2(x, y), Role.BODY, MUTED)
	y += lh(Role.BODY) + 10.0
	var value_x: float = x + (64.0 if compact else 96.0)
	var arrow_x: float = value_x + (52.0 if compact else 72.0)
	for row: Array in NUMBERS:
		var key: String = row[1]
		var new: float = float(cand[key])
		say(row[0], Vector2(x, y), Role.SMALL, MUTED)
		say(_number_words(key, new), Vector2(value_x, y), Role.BODY, TEXT)
		var old: float = float(cur[key])
		var v: int = _verdict(row, new, old)
		if v == 0:
			say("= same", Vector2(arrow_x + 12.0, y), Role.BODY, DIM)
		else:
			var color: Color = BETTER if v > 0 else WORSE
			_arrow(Vector2(arrow_x + 4.0, y + 6.0), v > 0, color)
			var words: String = _delta_words(key, new, old)
			if not compact:
				words += ", better" if v > 0 else ", worse"
			say(words, Vector2(arrow_x + 12.0, y), Role.BODY, color)
		if style == Style.MINIMAL and not compact:
			hair(Vector2(x, y + lh(Role.BODY) + 3.0), w, Color(TEXT, 0.06))
		y += lh(Role.BODY) + 8.0
	y += 2.0
	say("Cards", Vector2(x, y + 2.0), Role.SMALL, MUTED)
	for c in (cand["cards"] as Array).size():
		var cr := Rect2(value_x + c * 18.0, y, 16, 16)
		card_icon(cand["cards"][c], cr)
		box(Rect2(cr.position.x, cr.end.y + 1.0, 16, 1), Color(kind_color(cand["cards"][c]), 0.8))
	y += 22.0
	return y - r.position.y


# --- 4. The item hint over a staff on the ground ---------------------------------------

func _hint() -> void:
	var w: float = 320.0
	var pad: float = 14.0
	var body_h: float = lh(Role.BODY) * 9.0 + 4.0 * 2.0 + 10.0 + 8.0 * 5.0 + 24.0
	var h: float = pad * 2.0 + (lh(Role.BODY) + 4.0) + 12.0 + body_h + 12.0 + (lh(Role.BODY) + 4.0)
	var x: float = clampf(roundf(hint_at.x - w * 0.5), 16.0, 1280.0 - 16.0 - w)
	var y: float = roundf(hint_at.y - 40.0 - h)
	var r := Rect2(x, y, w, h)
	panel(r, GOLD, 0, true)
	var ix: float = x + (0.0 if style == Style.MINIMAL else pad)
	var iy: float = y + (0.0 if style == Style.MINIMAL else pad)
	var iw: float = w - (0.0 if style == Style.MINIMAL else pad * 2.0)
	if style == Style.MINIMAL:
		# No panel: the words sit on a light local shade so the floor stays calm under them.
		pass
	hints(Vector2(ix, iy), [["A", "Take"]], style == Style.MINIMAL)
	say("Price  free", Vector2(ix + iw, iy + 2.0), Role.SMALL, DIM, 2, style == Style.MINIMAL)
	iy += lh(Role.BODY) + 4.0 + 8.0
	hair(Vector2(ix, iy), iw, Color(GOLD, 0.7) if style != Style.ACCENT else Color(TEXT, 0.12))
	iy += 10.0
	iy += _compare_card(Rect2(ix, iy, iw, body_h), _ground, _hands[0], "vs Maul staff (RB)", true, true)
	hair(Vector2(ix, iy), iw, Color(TEXT, 0.12))
	iy += 8.0
	hints(Vector2(ix, iy), [["X", "Compare with RT"]], style == Style.MINIMAL)
	# A thin leader from the card down to the item.
	vhair(Vector2(roundf(hint_at.x), r.end.y + 4.0), maxf(0.0, hint_at.y - r.end.y - 14.0), Color(GOLD, 0.6))


# --- 5. The radial builder -------------------------------------------------------------

const RING: Array[StringName] = [&"atom", &"beam", &"black_hole", &"bolt", &"dash", &"decoy", &"field", &"leap", &"pool", &"portal", &"pulse", &"rune", &"slam", &"spray", &"swing", &"wall",
	&"fire", &"frost", &"lightning", &"mend", &"oil", &"storm", &"void", &"water",
	&"bigger", &"blast", &"bounce", &"chain", &"echo", &"faster", &"homing", &"nova", &"orbit", &"pierce", &"plus_two", &"plus_three", &"return", &"shield", &"slow",
	&"burst", &"double", &"scatter", &"triple", &"on_hit", &"on_kill", &"on_cast", &"on_expire", &"timer"]


func _radial() -> void:
	for seat in range(1, 4):
		_corner_panel(seat)
	# P1's quarter: a light shade, the staff column left, the ring right.
	var q := Rect2(0, 0, 640, 360)
	match style:
		Style.MINIMAL:
			box(q, Color(INK, 0.62))
		Style.GLASS:
			box(q, Color(INK, 0.45))
		Style.ACCENT:
			box(q, Color(INK, 0.5))
	var col := Rect2(14, 14, 236, 332)
	panel(col, PLAYERS[0], -1, true)
	var x: float = col.position.x + (0.0 if style == Style.MINIMAL else 12.0)
	var y: float = col.position.y + (0.0 if style == Style.MINIMAL else 12.0)
	var cw: float = col.size.x - (0.0 if style == Style.MINIMAL else 24.0)
	say("P1", Vector2(x, y), Role.SMALL, PLAYERS[0])
	say("Builder", Vector2(x + 24.0, y), Role.SMALL, MUTED)
	y += lh(Role.SMALL) + 6.0
	meter(Rect2(x, y, cw, 3), 0.84, HEALTH, false)
	meter(Rect2(x, y + 5.0, cw, 2), 0.9, MANA, false)
	y += 16.0
	var tx: float = x
	for hand in 4:
		tx += chip(HANDS[hand], Vector2(tx, y), hand == 1) + 6.0
	y += lh(Role.BODY) + 14.0
	var slots: Array[StringName] = [&"fire", &"bolt", &"atom"]
	for at in 20:
		var r := Rect2(x + (at % 5) * 44.0, y + floorf(at / 5.0) * 34.0, 30, 30)
		if at == 2:
			r = r
		cell(r, at == 2, at >= slots.size())
		if at < slots.size():
			card_icon(slots[at], r.grow(-1))
			box(Rect2(r.position.x, r.end.y + 1.0, r.size.x, 1), Color(kind_color(slots[at]), 0.9))
	y += 4.0 * 34.0 + 6.0
	say("Slot 3 of 20", Vector2(x, y), Role.SMALL, MUTED)
	y += lh(Role.SMALL) + 4.0
	say("Cog staff", Vector2(x, y), Role.BODY, TEXT)
	y += lh(Role.BODY) + 6.0
	hair(Vector2(x, y), cw, Color(TEXT, 0.12))
	y += 8.0
	say("20 slots   1000000 mana", Vector2(x, y), Role.BODY, MUTED)
	y += lh(Role.BODY) + 2.0
	say("+1000000/s   delay 0s", Vector2(x, y), Role.BODY, MUTED)
	# The ring.
	var c := Vector2(448, 166)
	var outer: float = 128.0
	var hub_r: float = 74.0
	if _pass == Pass.SHAPES:
		match style:
			Style.MINIMAL:
				_c.draw_arc(c, outer + 10.0, 0.0, TAU, 160, Color(TEXT, 0.14), 1.0, false)
				_c.draw_arc(c, hub_r, 0.0, TAU, 120, Color(TEXT, 0.2), 1.0, false)
			Style.GLASS:
				_c.draw_circle(c, outer + 16.0, Color(INK, 0.5))
				_c.draw_arc(c, outer + 16.0, 0.0, TAU, 180, Color(1, 1, 1, 0.16), 1.0, false)
				_c.draw_circle(c, hub_r, Color(INK, 0.7))
				_c.draw_arc(c, hub_r, 0.0, TAU, 120, Color(1, 1, 1, 0.2), 1.0, false)
			Style.ACCENT:
				_c.draw_circle(c, outer + 16.0, Color(INK, 0.72))
				_c.draw_circle(c, hub_r, Color(0, 0, 0, 0.55))
				_c.draw_arc(c, hub_r, -PI * 0.5 - 0.5, -PI * 0.5 + 0.5, 40, GOLD, 3.0, false)
	var count: int = RING.size()
	var pointed: int = 0
	for at in count:
		var angle: float = -PI * 0.5 + TAU * float(at) / float(count)
		var dir := Vector2(cos(angle), sin(angle))
		var color: Color = kind_color(RING[at])
		if at == pointed:
			continue
		var p: Vector2 = (c + dir * outer).round()
		box(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(color, 0.85))
		if style != Style.MINIMAL:
			box(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(TEXT, 0.25))
	# Icons of the cards near the pointer, small, so the ring says what is next.
	for step: int in [-3, -2, -1, 1, 2, 3]:
		var at: int = (pointed + step + count) % count
		var angle: float = -PI * 0.5 + TAU * float(at) / float(count)
		var p: Vector2 = (c + Vector2(cos(angle), sin(angle)) * (outer - 20.0)).round()
		card_icon(RING[at], Rect2(p - Vector2(6, 6), Vector2(12, 12)))
	var top: Vector2 = c + Vector2(0, -outer)
	var pick := Rect2(top - Vector2(18, 18), Vector2(36, 36))
	match style:
		Style.MINIMAL:
			_ring(pick, GOLD)
		Style.GLASS:
			cut_box(pick, Color(INK, 0.9))
			_ring(pick, GOLD)
		Style.ACCENT:
			box(pick, Color(INK, 0.95))
			_ring(pick, GOLD)
			box(Rect2(pick.position.x, pick.end.y - 2.0, pick.size.x, 2), GOLD)
	card_icon(RING[pointed], pick.grow(-2))
	say("20", Vector2(pick.end.x + 4.0, pick.position.y + 2.0), Role.BODY, TEXT, 0, true)
	var hy: float = c.y - 40.0
	say("Atom", Vector2(c.x, hy), Role.BIG if font_mode == FontMode.PIXEL else Role.BODY, TEXT, 1)
	hy += lh(Role.BODY) + 4.0
	say("Carrier", Vector2(c.x, hy), Role.SMALL, CardKinds.COLORS[&"carrier"], 1)
	hy += lh(Role.SMALL) + 8.0
	for pair: Array in [["Dmg", "0.3"], ["Mana", "0.6"], ["Delay", "0.02s"]]:
		var lw: float = tw(String(pair[0]).to_upper())
		say(pair[0], Vector2(c.x - 6.0, hy), Role.SMALL, MUTED, 2)
		say(pair[1], Vector2(c.x + 2.0, hy), Role.BODY, TEXT)
		hy += lh(Role.BODY) + 3.0
		if lw < 0.0:
			break
	hints(Vector2(272, 330), [["RT", "Put in"], ["LT", "Undo"], ["Y", "Tree"], ["B", "Close"]], true)


# --- The fonts compared ----------------------------------------------------------------

func _fonts() -> void:
	backdrop(0.9)
	var lines: Array[String] = ["Keen Crystal staff   Uncommon", "DMG 25   +18 more, better   DLY 0.15s", "Enemy telegraphs: Off    84/100    62%"]
	var y: float = 40.0
	var keep_mode: FontMode = font_mode
	# Today: the pixel face at size 8 on the 2x layout grid (two picture pixels an art... one art pixel a picture pixel, cap 11).
	say_label("TODAY: the game's pixel face, size 8 on the 2x layout grid (cap 11 px, 2 px strokes)", Vector2(40, y))
	y += 22.0
	if _pass == Pass.ART:
		var f: Font = PixelFont.font()
		for at in lines.size():
			_c.draw_string(f, Vector2(20.0, (y + at * 22.0) * 0.5 + 6.0).round(), lines[at], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TEXT)
		_c.draw_string(f, Vector2(20.0, (y + 3 * 22.0) * 0.5 + 12.0).round(), "Settings", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT)
	y += 4.0 * 22.0 + 30.0
	font_mode = FontMode.PIXEL
	say_label("A: the same face drawn one art pixel to a picture pixel (body face 7, labels 6, titles 12)", Vector2(40, y))
	y += 22.0
	for at in lines.size():
		say(lines[at], Vector2(40, y), Role.BODY, TEXT)
		y += 16.0
	say("SMALL CAPS LABEL  HEALTH  QUICK SLOTS", Vector2(40, y), Role.SMALL, MUTED)
	y += 14.0
	say("Settings", Vector2(40, y), Role.TITLE, TEXT)
	y += 40.0
	font_mode = FontMode.DEPARTURE
	say_label("B: Departure Mono 11 px (OFL-1.1, Helena Zhang), titles at 22 px (2x)", Vector2(40, y))
	y += 22.0
	for at in lines.size():
		say(lines[at], Vector2(40, y), Role.BODY, TEXT)
		y += 16.0
	say("SMALL CAPS LABEL  HEALTH  QUICK SLOTS", Vector2(40, y), Role.SMALL, MUTED)
	y += 16.0
	say("Settings", Vector2(40, y), Role.TITLE, TEXT)
	font_mode = keep_mode


func say_label(words: String, at: Vector2) -> void:
	var keep_mode: FontMode = font_mode
	font_mode = FontMode.DEPARTURE
	say(words, at, Role.BODY, GOLD)
	hair(at + Vector2(0, 15), 1200.0, Color(TEXT, 0.12))
	font_mode = keep_mode
