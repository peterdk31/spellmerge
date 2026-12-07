extends Control
## THROWAWAY MOCKUP (shots/equipment-mockups only, never merged): the Equipment screen the owner
## asked for on 2026-12-07, drawn in code with the HUD's own pieces (HudArt, StaffHead, ActionGlyph,
## the theme's font, the card and item icons) so the layouts can be compared. Three layouts
## (`Layout`), each at a full screen (640x360 layout pixels) and at one seat's quarter (320x180),
## plus the stats/comparison card alone (`draw_compare_card`, the ground item's hint).
## No rules, no events: it shows a fixed loadout (the Brawler's and the Warden's starter staffs).

const HudArt := preload("res://hud/widgets/hud_art.gd")
const StaffHead := preload("res://hud/widgets/staff_head.gd")
const ActionGlyph := preload("res://hud/widgets/action_glyph.gd")
const CardKinds := preload("res://hud/widgets/card_kinds.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const MeterLine := preload("res://hud/widgets/meter_line.gd")

enum Layout { ROWS, FIGURE, BANDS, HINT }

const FONT_SIZE: int = 8
const LINE: float = 9.0
const OUTLINE: Color = Color("#14121f")
const TILE: Color = Color("#2b2840")
const RULE: Color = Color("#4a4663")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const DIM: Color = Color("#6d6987")
const GOLD: Color = Color("#f2c230")
const BETTER: Color = Color("#6fd46a")
const WORSE: Color = Color("#e0592f")
const SHADE_QUARTER: Color = Color(0.078, 0.071, 0.122, 0.62)
const SHADE_FULL: Color = Color(0.078, 0.071, 0.122, 0.86)
const HAND_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
const HAND_WORDS: Array[String] = ["RB", "RT", "LB", "LT"]
const QUICK_ACTIONS: Array[StringName] = [&"quick_up", &"quick_right", &"quick_down", &"quick_left"]
const RELIC_SLOTS: int = 10
const RELICS_OPEN: int = 2

var seat: int = 0
var region: Rect2 = Rect2(0, 0, 640, 360)
var layout: Layout = Layout.ROWS
## Which hand's slot is chosen (its candidate list open), and which candidate is focused.
var focus_hand: int = 0
var focus_candidate: int = 1

var _spells: Node = null
var _input: Node = null
## The loadout: hands (a staff entry or {}), the bag's staffs, relics, quick slots, sigils, stats.
var hands: Array[Dictionary] = []
var bag_staffs: Array[Dictionary] = []
var relics: Array[Dictionary] = []
var bag_relics: Array[Dictionary] = []
var quick: Array[Dictionary] = []
var bag_sigils: Array[Dictionary] = []

var _placing: bool = false
var _glyphs: Array[ActionGlyph] = []
var _glyph_at: int = 0


func setup(spells: Node, input: Node) -> void:
	_spells = spells
	_input = input
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_loadout()
	_placing = true
	_glyph_at = 0
	_render()
	_placing = false
	queue_redraw()


func _draw() -> void:
	_glyph_at = 0
	_render()


func _render() -> void:
	match layout:
		Layout.ROWS:
			if region.size.x > 400.0:
				_rows_full()
			else:
				_rows_quarter()
		Layout.FIGURE:
			if region.size.x > 400.0:
				_figure_full()
			else:
				_figure_quarter()
		Layout.BANDS:
			if region.size.x > 400.0:
				_bands_full()
			else:
				_bands_quarter()
		Layout.HINT:
			_hint_card()


# --- The loadout ------------------------------------------------------------------------

func _build_loadout() -> void:
	var brawler: StarterBuild = load("res://content/starter_builds/brawler/brawler.tres") as StarterBuild
	var warden: StarterBuild = load("res://content/starter_builds/warden/warden.tres") as StarterBuild
	var crystal: StaffBase = load("res://content/wizard/staffs/crystal/crystal.tres") as StaffBase
	var star: StaffBase = load("res://content/wizard/staffs/star/star.tres") as StaffBase
	hands = [
		_staff(brawler.staffs[1].staff, brawler.staffs[1].cards, null, "Maul staff", 0),
		_staff(warden.staffs[1].staff, warden.staffs[1].cards, warden.staffs[1].sigils[0], "Haunt staff", 0),
		_staff(brawler.staffs[0].staff, brawler.staffs[0].cards, null, "Curl staff", 0),
		{},
	]
	bag_staffs = [
		_staff(crystal, [&"fire", &"bolt", &"bolt", &"plus_two"] as Array[StringName], null, "Keen Crystal staff", 1),
		_staff(warden.staffs[0].staff, warden.staffs[0].cards, null, "Curl staff", 0),
		_staff(star, [&"frost", &"spray"] as Array[StringName], null, "Star staff", 0),
	]
	relics = [
		_item(load("res://content/relics/ember_ward/ember_ward.tres") as ItemContent),
		_item(load("res://content/relics/splitting_seed/splitting_seed.tres") as ItemContent),
	]
	bag_relics = [_item(load("res://content/relics/echoing_bell/echoing_bell.tres") as ItemContent)]
	quick = [
		_item(load("res://content/potions/healing/healing.tres") as ItemContent, 2),
		_item(load("res://content/potions/vigor/vigor.tres") as ItemContent, 1),
		_item(load("res://content/potions/small_healing/small_healing.tres") as ItemContent, 3),
		{},
	]
	bag_sigils = [_item(load("res://content/sigils/cast_on_kill/cast_on_kill.tres") as ItemContent)]


func _staff(base: StaffBase, cards: Array[StringName], sigil: Resource, shown: String, tier: int) -> Dictionary:
	var damage: float = 0.0
	var mana: float = 0.0
	if _spells != null:
		var view: Dictionary = _spells.call("staff_view", cards, base)
		for cast: Dictionary in view.get("casts", []):
			damage += float(cast.get("damage", 0.0))
			mana += float(cast.get("mana", 0.0))
	return {"name": shown, "base": base, "cards": cards, "sigil": sigil, "damage": roundf(damage), "mana": roundf(mana),
		"delay": base.cooldown, "spread": base.spread, "slots": base.slots, "tier": tier}


func _item(content: ItemContent, count: int = 1) -> Dictionary:
	if content == null:
		return {}
	return {"name": content.display_name, "icon": content.icon, "description": content.description, "count": count, "tier": int(content.get("tier")) if content.get("tier") != null else 0}


func short_name(entry: Dictionary) -> String:
	return String(entry.get("name", "Empty")).replace(" Potion", "").replace("Small Healing", "Sm. Heal")


func candidates() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"empty": true, "name": "Empty hand"}]
	list.append_array(bag_staffs)
	return list


func focused_candidate() -> Dictionary:
	return candidates()[focus_candidate]


# --- Shared pieces ----------------------------------------------------------------------

func _font() -> Font:
	return get_theme_default_font()


func tw(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func txt(text: String, at: Vector2, color: Color = TEXT, align: int = 0) -> void:
	if _placing:
		return
	var x: float = at.x
	if align == 1:
		x -= tw(text) * 0.5
	elif align == 2:
		x -= tw(text)
	var baseline: Vector2 = Vector2(x, at.y + _font().get_ascent(FONT_SIZE)).round()
	draw_string_outline(_font(), baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 2, OUTLINE)
	draw_string(_font(), baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func rect(r: Rect2, color: Color) -> void:
	if not _placing:
		draw_rect(r, color)


## A glyph of `action` with its top left at `at`; returns its width.
func glyph(action: StringName, at: Vector2, right: bool = false) -> float:
	if _placing:
		var made: ActionGlyph = ActionGlyph.new()
		add_child(made)
		made.bind(_input)
		made.show_action(seat, action)
		made.position = at.round()
		if right:
			made.position.x -= made.custom_minimum_size.x
		_glyphs.append(made)
		return made.custom_minimum_size.x
	var known: ActionGlyph = _glyphs[_glyph_at]
	_glyph_at += 1
	return known.custom_minimum_size.x


func heading(text: String, at: Vector2, width: float) -> void:
	txt(text, at, GOLD)
	if not _placing:
		HudArt.rule(self, at + Vector2(tw(text) + 4.0, 4.0), width - tw(text) - 4.0, RULE)


## A slot's tile: a quiet fill, a gold edge round the focused one (ART4).
func slot(r: Rect2, focused: bool, filled: bool = true) -> void:
	if _placing:
		return
	draw_rect(HudArt.inside_cut(r), TILE if filled else OUTLINE)
	if focused:
		HudArt.tile(self, r, HudArt.SPARK[HudArt.LIGHT], HudArt.SPARK[HudArt.BASE])


func staff_tile(r: Rect2, entry: Dictionary, focused: bool) -> void:
	slot(r, focused, not entry.is_empty())
	if _placing:
		return
	if entry.is_empty() or entry.has("empty"):
		txt("-", Vector2(r.get_center().x, r.get_center().y - 5.0), DIM, 1)
		return
	StaffHead.draw(self, (entry["base"] as StaffBase).head, r.grow(-1.0), seat)


func icon_tile(r: Rect2, entry: Dictionary, focused: bool) -> void:
	slot(r, focused, not entry.is_empty())
	if _placing:
		return
	if entry.is_empty():
		txt("-", Vector2(r.get_center().x, r.get_center().y - 5.0), DIM, 1)
		return
	var icon: Texture2D = entry["icon"] as Texture2D
	if icon != null:
		var side: float = minf(16.0, r.size.x - 2.0)
		draw_texture_rect(icon, Rect2((r.get_center() - Vector2(side, side) * 0.5).round(), Vector2(side, side)), false)
	if int(entry.get("count", 1)) > 1:
		var number: String = str(int(entry["count"]))
		var badge := Rect2(r.end - Vector2(tw(number) + 2.0, 8.0), Vector2(tw(number) + 2.0, 8.0))
		draw_rect(badge, OUTLINE)
		txt(number, badge.position + Vector2(1.0, -1.0), TEXT)


## A locked relic slot: a dashed edge and a small padlock.
func locked_tile(r: Rect2) -> void:
	if _placing:
		return
	draw_rect(HudArt.inside_cut(r), Color(OUTLINE, 0.7))
	HudArt.dashed_tile(self, r, HudArt.STONE[HudArt.SHADOW], HudArt.STONE[HudArt.SHADOW])
	var c: Vector2 = r.get_center().round()
	draw_rect(Rect2(c + Vector2(-3, -1), Vector2(6, 5)), HudArt.STONE[HudArt.BASE])
	draw_rect(Rect2(c + Vector2(-2, -4), Vector2(1, 3)), HudArt.STONE[HudArt.BASE])
	draw_rect(Rect2(c + Vector2(1, -4), Vector2(1, 3)), HudArt.STONE[HudArt.BASE])
	draw_rect(Rect2(c + Vector2(-2, -4), Vector2(4, 1)), HudArt.STONE[HudArt.BASE])
	draw_rect(Rect2(c + Vector2(-0.5, 1), Vector2(1, 2)), OUTLINE)


## The sigil socket: a small diamond, filled with the sigil's icon or empty and dashed.
func socket(c: Vector2, sigil: Resource, focused: bool = false) -> void:
	if _placing:
		return
	var r := Rect2(c - Vector2(6, 6), Vector2(12, 12))
	var points := PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)])
	draw_colored_polygon(points, OUTLINE)
	var inner := PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
	draw_colored_polygon(inner, TILE if sigil != null else Color("#1d1a2c"))
	if sigil != null:
		var icon: Texture2D = sigil.get("icon") as Texture2D
		if icon != null:
			draw_texture_rect(icon, r.grow(-2.0), false)
	else:
		draw_polyline(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0), c + Vector2(0, -5)]), HudArt.STONE[HudArt.SHADOW], 0.5)
	if focused:
		draw_polyline(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0), c + Vector2(0, -8)]), GOLD, 1.0)


## A row of a staff's cards as small icons from `at`, at most `width` wide; returns its height.
func card_strip(at: Vector2, cards: Array, side: float, width: float) -> float:
	if _placing:
		return side
	var x: float = at.x
	var y: float = at.y
	for id: StringName in cards:
		if x + side > at.x + width:
			x = at.x
			y += side + 2.0
		var r := Rect2(Vector2(x, y), Vector2(side, side))
		draw_rect(r, TILE)
		var icon: Texture2D = _spells.call("component_icon_for", id, side) as Texture2D
		if icon != null:
			draw_texture_rect(icon, r, false)
		var kind: StringName = _spells.call("component_kind", id)
		draw_rect(Rect2(r.position.x, r.end.y, side, 1.0), CardKinds.COLORS.get(kind, DIM))
		x += side + 1.0
	return y - at.y + side


func arrow(c: Vector2, up: bool, color: Color) -> void:
	if _placing:
		return
	var tip: float = -3.0 if up else 3.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, tip), c + Vector2(-3, -tip), c + Vector2(3, -tip)]), color)


static func secs(value: float) -> String:
	var words: String = ("%.2f" % value).rstrip("0").rstrip(".")
	return (words if words != "" else "0") + "s"


## The numbers compared, in order: [label, key, higher is better, short label].
const NUMBERS: Array = [["Damage", "damage", true, "DMG"], ["Delay", "delay", false, "DLY"], ["Mana", "mana", false, "MANA"], ["Spread", "spread", false, "SPR"], ["Slots", "slots", true, "SLOT"]]


static func number_words(key: String, value: float) -> String:
	match key:
		"delay":
			return secs(value)
		"spread":
			return "%d°" % int(value)
	return str(int(value))


## +1 better, -1 worse, 0 the same, of `new` against `old` for NUMBERS row `row`.
static func verdict(row: Array, new: float, old: float) -> int:
	if is_equal_approx(new, old):
		return 0
	var higher: bool = new > old
	return 1 if higher == bool(row[2]) else -1


static func delta_words(row: Array, new: float, old: float) -> String:
	var key: String = row[1]
	var diff: float = new - old
	var sign: String = "+" if diff > 0.0 else "-"
	var size: String = secs(absf(diff)) if key == "delay" else (("%d°" % int(absf(diff))) if key == "spread" else str(int(absf(diff))))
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
	return "%s%s %s" % [sign, size, word]


## The stats/comparison card of `cand` against `cur` (either may be {}) in `r`: the name in its tier
## colour, what it is compared with, each number with an arrow (green up better, red down worse) and
## words, its cards, its sigil socket. Returns the height used.
func compare_card(r: Rect2, cand: Dictionary, cur: Dictionary, against: String, compact: bool = false) -> float:
	var x: float = r.position.x + 3.0
	var y: float = r.position.y + 2.0
	if not _placing:
		draw_rect(r, Color(OUTLINE, 0.82))
		HudArt.rule(self, r.position, r.size.x, GOLD if not cand.is_empty() else RULE)
		HudArt.drop_shadow(self, r)
	if cand.is_empty() or cand.has("empty"):
		txt("Empty hand", Vector2(x, y), TEXT)
		y += LINE
		txt("Takes " + String(cur.get("name", "the staff")) + " off into the bag", Vector2(x, y), MUTED)
		y += LINE + 2.0
		if not cur.is_empty():
			for row: Array in NUMBERS:
				txt(row[0], Vector2(x, y), MUTED)
				txt("-", Vector2(x + 44.0, y), DIM)
				y += LINE
		return y - r.position.y
	var tier: int = int(cand.get("tier", 0))
	var tint: Color = LootTier.colour_of(tier) if tier > 0 else TEXT
	txt(String(cand["name"]), Vector2(x, y), tint)
	if tier > 0:
		txt(LootTier.name_of(tier), Vector2(r.end.x - 3.0, y), tint, 2)
	y += LINE
	if against != "":
		txt(against, Vector2(x, y), MUTED)
		y += LINE + 1.0
	var value_x: float = x + (34.0 if compact else 42.0)
	var arrow_x: float = value_x + 30.0
	for row: Array in NUMBERS:
		var key: String = row[1]
		var new: float = float(cand[key])
		txt(String(row[3] if compact else row[0]), Vector2(x, y), MUTED)
		txt(number_words(key, new), Vector2(value_x, y), TEXT)
		if not cur.is_empty():
			var old: float = float(cur[key])
			var v: int = verdict(row, new, old)
			if v == 0:
				txt("= same", Vector2(arrow_x, y), DIM)
			else:
				arrow(Vector2(arrow_x + 3.0, y + 5.0), v > 0, BETTER if v > 0 else WORSE)
				var words: String = delta_words(row, new, old)
				if not compact:
					words += ", better" if v > 0 else ", worse"
				txt(words, Vector2(arrow_x + 9.0, y), BETTER if v > 0 else WORSE)
		y += LINE
	y += 2.0
	var strip_x: float = x
	if not compact:
		txt("Cards", Vector2(x, y + 1.0), MUTED)
		strip_x = value_x
	var used: float = card_strip(Vector2(strip_x, y + 1.0), cand["cards"], 8.0, r.end.x - strip_x - 22.0)
	socket(Vector2(r.end.x - 11.0, y + 5.0), cand.get("sigil"))
	y += maxf(used, 10.0) + 4.0
	return y - r.position.y


## The hint row: [action, verb] pairs from `at`.
func hints(at: Vector2, pairs: Array) -> void:
	var x: float = at.x
	for pair: Array in pairs:
		var w: float = glyph(pair[0], Vector2(x, at.y))
		txt(String(pair[1]), Vector2(x + w + 2.0, at.y + 1.0), TEXT)
		x += w + 2.0 + tw(String(pair[1])) + 8.0


func title(at: Vector2, words: String, right_end: float) -> void:
	if not _placing:
		HudArt.corner_mark(self, at - Vector2(3, 2), HudArt.player_ramp(seat))
	txt(words, at + Vector2(6, 1), TEXT)
	glyph(&"inventory", Vector2(right_end - tw("Inventory") - 3.0, at.y), true)
	txt("Inventory", Vector2(right_end - tw("Inventory"), at.y + 1.0), MUTED)


func stat_lines(at: Vector2, width: float, columns: int) -> float:
	var stats: Array = [["Health", "84 / 100"], ["Power", "110%"], ["Haste", "100%"], ["Speed", "100%"], ["Coins", "37"], ["Keys", "1"]]
	var col_w: float = width / columns
	var rows: int = ceili(float(stats.size()) / columns)
	for i in stats.size():
		var cx: float = at.x + (i / rows) * col_w
		var cy: float = at.y + (i % rows) * LINE
		txt(String(stats[i][0]), Vector2(cx, cy), MUTED)
		txt(String(stats[i][1]), Vector2(cx + col_w - 6.0, cy), TEXT, 2)
	return rows * LINE


func health_line(r: Rect2) -> void:
	if not _placing:
		HudArt.meter(self, r, 0.84, MeterLine.HEALTH_COLOR, MeterLine.HEALTH_SHADE)


func against_words() -> String:
	var cur: Dictionary = hands[focus_hand]
	return ("vs %s (%s)" % [cur["name"], HAND_WORDS[focus_hand]]) if not cur.is_empty() else "%s is empty" % HAND_WORDS[focus_hand]


func staff_numbers_line(entry: Dictionary) -> String:
	if entry.is_empty():
		return "A: choose a staff"
	return "%d dmg  %s  %d mana" % [int(entry["damage"]), secs(float(entry["delay"])), int(entry["mana"])]


## A candidate's tiny verdict: how many numbers are better and worse than the hand's.
func tally(cand: Dictionary, cur: Dictionary, at: Vector2) -> void:
	if cand.has("empty") or cur.is_empty():
		return
	var up: int = 0
	var down: int = 0
	for row: Array in NUMBERS:
		var v: int = verdict(row, float(cand[row[1]]), float(cur[row[1]]))
		up += 1 if v > 0 else 0
		down += 1 if v < 0 else 0
	var x: float = at.x
	if up > 0:
		arrow(Vector2(x + 3.0, at.y + 5.0), true, BETTER)
		txt(str(up), Vector2(x + 7.0, at.y), BETTER)
		x += 16.0
	if down > 0:
		arrow(Vector2(x + 3.0, at.y + 5.0), false, WORSE)
		txt(str(down), Vector2(x + 7.0, at.y), WORSE)


# --- A) Rows + side list ----------------------------------------------------------------

func _rows_full() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_FULL)
	title(o + Vector2(14, 8), "EQUIPMENT", o.x + 626.0)
	var lx: float = o.x + 14.0
	var lw: float = 300.0
	var y: float = o.y + 24.0
	heading("Staffs", Vector2(lx, y), lw)
	y += LINE + 2.0
	for hand in 4:
		var entry: Dictionary = hands[hand]
		var focused: bool = hand == focus_hand
		if focused and not _placing:
			draw_rect(Rect2(lx - 3.0, y - 2.0, lw + 6.0, 30.0), Color(GOLD, 0.10))
			HudArt.rule(self, Vector2(lx - 3.0, y + 27.5), lw + 6.0, GOLD)
		glyph(HAND_ACTIONS[hand], Vector2(lx, y + 7.0))
		staff_tile(Rect2(lx + 18.0, y, 24.0, 24.0), entry, focused)
		if entry.is_empty():
			txt("Empty hand", Vector2(lx + 48.0, y + 2.0), DIM)
			txt("A: choose a staff from the bag", Vector2(lx + 48.0, y + 2.0 + LINE), DIM)
		else:
			txt(String(entry["name"]), Vector2(lx + 48.0, y), TEXT)
			var nx: float = lx + 48.0
			for row: Array in [NUMBERS[0], NUMBERS[1], NUMBERS[2]]:
				var words: String = "%s %s" % [row[3], number_words(row[1], float(entry[row[1]]))]
				txt(words, Vector2(nx, y + LINE + 1.0), MUTED)
				nx += tw(words) + 8.0
			card_strip(Vector2(lx + 150.0, y + 1.0), entry["cards"], 8.0, 120.0)
			txt("Sigil", Vector2(lx + lw - 27.0, y + 6.0), DIM, 2)
			socket(Vector2(lx + lw - 16.0, y + 11.0), entry["sigil"])
		y += 32.0
	y += 2.0
	heading("Relics  %d/%d" % [RELICS_OPEN, RELIC_SLOTS], Vector2(lx, y), lw)
	y += LINE + 3.0
	for i in RELIC_SLOTS:
		var r := Rect2(lx + i * 23.0, y, 20.0, 20.0)
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	y += 23.0
	txt("Only worn relics work. 8 more slots unlock in the hub.", Vector2(lx, y), DIM)
	y += LINE + 6.0
	heading("Quick slots", Vector2(lx, y), lw)
	y += LINE + 3.0
	for i in 4:
		var qx: float = lx + i * 76.0
		var w: float = glyph(QUICK_ACTIONS[i], Vector2(qx, y + 5.0))
		icon_tile(Rect2(qx + w + 3.0, y, 20.0, 20.0), quick[i], false)
		txt(short_name(quick[i]), Vector2(qx + w + 26.0, y + 6.0), MUTED if not quick[i].is_empty() else DIM)
	y += 28.0
	heading("Wizard", Vector2(lx, y), lw)
	y += LINE + 2.0
	health_line(Rect2(lx, y, 140.0, 3.0))
	y += 6.0
	stat_lines(Vector2(lx, y), lw, 2)
	# The right: the chosen slot's candidates and the card.
	var rx: float = o.x + 340.0
	var rw: float = 286.0
	var ry: float = o.y + 24.0
	var gw: float = glyph(HAND_ACTIONS[focus_hand], Vector2(rx, ry - 1.0))
	txt("hand: choose a staff", Vector2(rx + gw + 3.0, ry), GOLD)
	if not _placing:
		HudArt.rule(self, Vector2(rx, ry + LINE + 1.0), rw, RULE)
	ry += LINE + 4.0
	var list: Array[Dictionary] = candidates()
	for i in list.size():
		var cand: Dictionary = list[i]
		var focused: bool = i == focus_candidate
		if focused and not _placing:
			draw_rect(Rect2(rx - 2.0, ry - 1.0, rw + 4.0, 20.0), Color(GOLD, 0.10))
		staff_tile(Rect2(rx, ry, 18.0, 18.0), cand, focused)
		txt(String(cand["name"]), Vector2(rx + 24.0, ry + 1.0), (LootTier.colour_of(int(cand.get("tier", 0))) if int(cand.get("tier", 0)) > 0 else TEXT) if not cand.has("empty") else MUTED)
		if cand.has("empty"):
			txt("unequip", Vector2(rx + 24.0, ry + LINE), DIM)
		else:
			card_strip(Vector2(rx + 24.0, ry + LINE + 1.0), cand["cards"], 7.0, 90.0)
			tally(cand, hands[focus_hand], Vector2(rx + rw - 34.0, ry + 5.0))
		ry += 21.0
	ry += 4.0
	compare_card(Rect2(rx, ry, rw, 112.0), focused_candidate(), hands[focus_hand], against_words())
	hints(Vector2(o.x + 14.0, o.y + 344.0), [[&"accept", "Equip"], [&"back", "Back"], [&"alternate", "Unequip"], [&"dpad", "Move"], [&"staff_1", "Jump to hand"]])


func _rows_quarter() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_QUARTER)
	if not _placing:
		HudArt.corner_mark(self, o + Vector2(2, 2), HudArt.player_ramp(seat))
	txt("EQUIPMENT", o + Vector2(10, 3), TEXT)
	var lx: float = o.x + 6.0
	var y: float = o.y + 15.0
	for hand in 4:
		var entry: Dictionary = hands[hand]
		var focused: bool = hand == focus_hand
		if focused and not _placing:
			draw_rect(Rect2(lx - 2.0, y - 1.0, 146.0, 18.0), Color(GOLD, 0.12))
		glyph(HAND_ACTIONS[hand], Vector2(lx, y + 3.0))
		staff_tile(Rect2(lx + 16.0, y, 16.0, 16.0), entry, focused)
		txt(String(entry.get("name", "Empty")), Vector2(lx + 35.0, y), TEXT if not entry.is_empty() else DIM)
		if not entry.is_empty():
			card_strip(Vector2(lx + 35.0, y + LINE), entry["cards"], 7.0, 80.0)
			socket(Vector2(lx + 136.0, y + 8.0), entry["sigil"])
		y += 19.0
	y += 1.0
	txt("Relics", Vector2(lx, y + 4.0), GOLD)
	for i in 4:
		var r := Rect2(lx + 34.0 + i * 15.0, y, 14.0, 14.0)
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	txt("+6", Vector2(lx + 96.0, y + 3.0), DIM)
	y += 17.0
	for i in 4:
		var qx: float = lx + i * 36.0
		var w: float = glyph(QUICK_ACTIONS[i], Vector2(qx, y + 2.0))
		icon_tile(Rect2(qx + w + 1.0, y, 14.0, 14.0), quick[i], false)
	y += 17.0
	health_line(Rect2(lx, y, 70.0, 3.0))
	txt("84/100  Pow 110%", Vector2(lx + 74.0, y - 3.0), MUTED)
	# Right: list and card.
	var rx: float = o.x + 160.0
	var rw: float = 154.0
	var ry: float = o.y + 4.0
	var gw: float = glyph(HAND_ACTIONS[focus_hand], Vector2(rx, ry - 1.0))
	txt("choose", Vector2(rx + gw + 3.0, ry), GOLD)
	ry += LINE + 3.0
	var list: Array[Dictionary] = candidates()
	for i in list.size():
		var cand: Dictionary = list[i]
		var focused: bool = i == focus_candidate
		if focused and not _placing:
			draw_rect(Rect2(rx - 1.0, ry - 1.0, rw + 2.0, 14.0), Color(GOLD, 0.12))
		staff_tile(Rect2(rx, ry, 12.0, 12.0), cand, focused)
		txt(String(cand["name"]), Vector2(rx + 15.0, ry + 1.0), TEXT if not cand.has("empty") else MUTED)
		tally(cand, hands[focus_hand], Vector2(rx + rw - 30.0, ry + 1.0))
		ry += 14.0
	ry += 2.0
	compare_card(Rect2(rx, ry, rw, o.y + 166.0 - ry), focused_candidate(), hands[focus_hand], against_words(), true)
	hints(Vector2(o.x + 6.0, o.y + 168.0), [[&"accept", "Equip"], [&"back", "Back"], [&"alternate", "Unequip"]])


# --- B) Wizard figure -------------------------------------------------------------------

## The wizard's body as it is shown in play (the floating staff on show) drawn big at `c`.
func body(c: Vector2, side: float) -> void:
	if _placing:
		return
	var shown: StaffBase = hands[0]["base"] as StaffBase
	draw_colored_polygon(_ellipse(c + Vector2(0, side * 0.55), Vector2(side * 0.32, side * 0.08)), Color(OUTLINE, 0.6))
	draw_set_transform(c, 0.0, Vector2(side / 16.0, side / 16.0))
	var source: Rect2 = StaffHead.source_of(shown.head, seat)
	draw_texture_rect_region(shown.head, Rect2(Vector2(-8, -8), Vector2(16, 16)), source)
	draw_set_transform(Vector2.ZERO)


static func _ellipse(c: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var a: float = TAU * i / 20.0
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return points


## A hand's place on the figure: LB/LT on the left, RB/RT on the right, as the pad has them.
const FIGURE_SIDES: Array[int] = [1, 1, -1, -1]
const FIGURE_ROWS: Array[int] = [0, 1, 0, 1]


func _figure_hand(c: Vector2, hand: int, compact: bool) -> void:
	var entry: Dictionary = hands[hand]
	var focused: bool = hand == focus_hand
	var right: bool = FIGURE_SIDES[hand] > 0
	var tile: float = 16.0 if compact else 26.0
	var r := Rect2(c - Vector2(tile, tile) * 0.5, Vector2(tile, tile))
	staff_tile(r, entry, focused)
	var gx: float = r.end.x + 3.0 if right else r.position.x - 3.0
	var gw: float = glyph(HAND_ACTIONS[hand], Vector2(gx, c.y - 5.0), not right)
	var tx: float = r.end.x + gw + 7.0 if right else r.position.x - gw - 7.0
	var align: int = 0 if right else 2
	if compact:
		if not entry.is_empty():
			socket(Vector2(tx + (5.0 if right else -5.0), c.y), entry.get("sigil"), false)
		return
	txt(String(entry.get("name", "Empty hand")), Vector2(tx, c.y - 13.0), (GOLD if focused else TEXT) if not entry.is_empty() else DIM, align)
	txt(staff_numbers_line(entry), Vector2(tx, c.y - 4.0), MUTED, align)
	if not entry.is_empty():
		var strip_w: float = entry["cards"].size() * 9.0
		var sx: float = tx if right else tx - strip_w
		card_strip(Vector2(sx, c.y + 6.0), entry["cards"], 8.0, 100.0)
		var sock_x: float = (sx + strip_w + 10.0) if right else (sx - 10.0)
		socket(Vector2(sock_x, c.y + 10.0), entry["sigil"])
	if focused and not _placing:
		var line_y: float = c.y + 18.0
		var x0: float = tx if right else tx - 110.0
		HudArt.rule(self, Vector2(x0, line_y), 110.0, GOLD)


func _figure_full() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_FULL)
	title(o + Vector2(14, 8), "EQUIPMENT", o.x + 626.0)
	var c: Vector2 = o + Vector2(210, 132)
	# The relics as a halo over the body: two lit, the rest locked.
	for i in RELIC_SLOTS:
		var a: float = PI * 1.12 + PI * 0.76 * float(i) / (RELIC_SLOTS - 1)
		var at: Vector2 = c + Vector2(cos(a) * 84.0, sin(a) * 70.0 - 4.0)
		var r := Rect2((at - Vector2(9, 9)).round(), Vector2(18, 18))
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	txt("Relics 2/10", c + Vector2(0, -98), GOLD, 1)
	txt("8 unlock in the hub", c + Vector2(0, -42), DIM, 1)
	body(c + Vector2(0, 4), 64.0)
	# The hands at the pad's shoulders.
	for hand in 4:
		var at: Vector2 = c + Vector2(FIGURE_SIDES[hand] * 64.0, 0.0 + FIGURE_ROWS[hand] * 44.0)
		_figure_hand(at, hand, false)
	# The belt: the quick slots as the d-pad's cross.
	var belt: Vector2 = c + Vector2(0, 104)
	var offsets: Array[Vector2] = [Vector2(0, -19), Vector2(21, 0), Vector2(0, 19), Vector2(-21, 0)]
	for i in 4:
		var r := Rect2((belt + offsets[i] - Vector2(9, 9)).round(), Vector2(18, 18))
		icon_tile(r, quick[i], false)
	glyph(&"dpad", belt - Vector2(5, 5))
	txt("Quick slots", belt + Vector2(36, -4), MUTED)
	# Stats under the figure.
	health_line(Rect2(o.x + 20.0, o.y + 300.0, 120.0, 3.0))
	stat_lines(Vector2(o.x + 20.0, o.y + 306.0), 330.0, 3)
	# The card and the list on the right.
	var rx: float = o.x + 420.0
	var rw: float = 206.0
	var ry: float = o.y + 26.0
	var gw: float = glyph(HAND_ACTIONS[focus_hand], Vector2(rx, ry - 1.0))
	txt("hand: choose a staff", Vector2(rx + gw + 3.0, ry), GOLD)
	ry += LINE + 4.0
	var list: Array[Dictionary] = candidates()
	var tx: float = rx
	for i in list.size():
		staff_tile(Rect2(tx, ry, 22.0, 22.0), list[i], i == focus_candidate)
		tx += 26.0
	txt("%d of %d" % [focus_candidate + 1, list.size()], Vector2(rx + rw, ry + 7.0), MUTED, 2)
	ry += 28.0
	compare_card(Rect2(rx, ry, rw, 118.0), focused_candidate(), hands[focus_hand], against_words(), true)
	hints(Vector2(o.x + 14.0, o.y + 344.0), [[&"accept", "Equip"], [&"back", "Back"], [&"alternate", "Unequip"], [&"dpad", "Move round"], [&"staff_1", "Jump to hand"]])


func _figure_quarter() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_QUARTER)
	if not _placing:
		HudArt.corner_mark(self, o + Vector2(2, 2), HudArt.player_ramp(seat))
	txt("EQUIPMENT", o + Vector2(10, 3), TEXT)
	var c: Vector2 = o + Vector2(78, 76)
	for i in 6:
		var a: float = PI * 1.18 + PI * 0.64 * float(i) / 5.0
		var at: Vector2 = c + Vector2(cos(a) * 44.0, sin(a) * 40.0 - 2.0)
		var r := Rect2((at - Vector2(6, 6)).round(), Vector2(12, 12))
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	body(c + Vector2(0, 2), 28.0)
	for hand in 4:
		var at: Vector2 = c + Vector2(FIGURE_SIDES[hand] * 38.0, -4.0 + FIGURE_ROWS[hand] * 22.0)
		_figure_hand(at, hand, true)
	var belt: Vector2 = c + Vector2(0, 62)
	var offsets: Array[Vector2] = [Vector2(0, -12), Vector2(13, 0), Vector2(0, 12), Vector2(-13, 0)]
	for i in 4:
		icon_tile(Rect2((belt + offsets[i] - Vector2(6, 6)).round(), Vector2(12, 12)), quick[i], false)
	var rx: float = o.x + 160.0
	var rw: float = 154.0
	var ry: float = o.y + 4.0
	var gw: float = glyph(HAND_ACTIONS[focus_hand], Vector2(rx, ry - 1.0))
	txt(String(hands[focus_hand]["name"]), Vector2(rx + gw + 3.0, ry), GOLD)
	ry += LINE + 3.0
	var list: Array[Dictionary] = candidates()
	for i in list.size():
		staff_tile(Rect2(rx + i * 17.0, ry, 15.0, 15.0), list[i], i == focus_candidate)
	ry += 18.0
	compare_card(Rect2(rx, ry, rw, o.y + 166.0 - ry), focused_candidate(), hands[focus_hand], against_words(), true)
	hints(Vector2(o.x + 6.0, o.y + 168.0), [[&"accept", "Equip"], [&"back", "Back"]])


# --- C) Bands: four hand columns, a live preview in place ---------------------------------

## One hand's column: the glyph, the head, the name, its numbers (each with the candidate's
## change in place while choosing), its cards and its socket.
func _band_column(r: Rect2, hand: int, compact: bool) -> void:
	var entry: Dictionary = hands[hand]
	var focused: bool = hand == focus_hand
	var preview: Dictionary = focused_candidate() if focused else {}
	var shown: Dictionary = entry
	if focused and not preview.has("empty"):
		shown = preview
	if not _placing:
		if focused:
			draw_rect(r, Color(GOLD, 0.08))
			HudArt.rule(self, r.position, r.size.x, GOLD)
			HudArt.rule(self, Vector2(r.position.x, r.end.y), r.size.x, GOLD)
		else:
			HudArt.rule(self, r.position, r.size.x, RULE)
	var x: float = r.position.x + 3.0
	var y: float = r.position.y + 3.0
	var gw: float = glyph(HAND_ACTIONS[hand], Vector2(x, y))
	var tile: float = 14.0 if compact else 22.0
	staff_tile(Rect2(x + gw + 3.0, y - 1.0, tile, tile), shown, focused)
	if focused and not entry.is_empty() and not preview.has("empty") and not compact:
		txt("was", Vector2(r.end.x - 21.0, y + 2.0), DIM, 2)
		staff_tile(Rect2(r.end.x - 19.0, y, 16.0, 16.0), entry, false)
	y += tile + 2.0
	if shown.is_empty() or (focused and preview.has("empty")):
		txt("Empty hand", Vector2(x, y), DIM)
		txt("A: choose", Vector2(x, y + LINE), DIM)
		return
	var name: String = String(shown["name"])
	var limit: float = r.size.x - 6.0
	if tw(name) > limit:
		while tw(name + "..") > limit and name.length() > 3:
			name = name.left(name.length() - 1)
		name += ".."
	var tier: int = int(shown.get("tier", 0))
	txt(name, Vector2(x, y), (LootTier.colour_of(tier) if tier > 0 else TEXT))
	y += LINE + 1.0
	var rows: Array = NUMBERS if not compact else [NUMBERS[0], NUMBERS[1], NUMBERS[2]]
	for row: Array in rows:
		var key: String = row[1]
		txt(String(row[3]), Vector2(x, y), MUTED)
		var value: String = number_words(key, float(shown[key]))
		var vx: float = x + (24.0 if compact else 30.0)
		txt(value, Vector2(vx, y), TEXT)
		if focused and not entry.is_empty() and preview != entry:
			var v: int = verdict(row, float(shown[key]), float(entry[key]))
			var ax: float = vx + tw(value) + 3.0
			if v != 0:
				arrow(Vector2(ax + 3.0, y + 5.0), v > 0, BETTER if v > 0 else WORSE)
				if not compact:
					txt(delta_words(row, float(shown[key]), float(entry[key])), Vector2(ax + 8.0, y), BETTER if v > 0 else WORSE)
		y += LINE
	y += 2.0
	var used: float = card_strip(Vector2(x, y), shown["cards"], 6.0 if compact else 8.0, r.size.x - 22.0)
	socket(Vector2(r.end.x - 9.0, y + 4.0), shown.get("sigil"))
	y += used + 2.0


func _bands_full() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_FULL)
	title(o + Vector2(14, 8), "EQUIPMENT", o.x + 626.0)
	# Band 1: the four hands, in the pad's order left to right (LT LB | RB RT).
	var order: Array[int] = [3, 2, 0, 1]
	var bx: float = o.x + 14.0
	var bw: float = 150.0
	var top: float = o.y + 26.0
	heading("Hands", Vector2(bx, top - 2.0), 612.0)
	for i in 4:
		_band_column(Rect2(bx + i * (bw + 4.0), top + LINE + 1.0, bw, 112.0), order[i], false)
	# The candidate strip under the focused hand's column, a carousel.
	var col: int = order.find(focus_hand)
	var sy: float = top + LINE + 118.0
	var cx: float = bx + col * (bw + 4.0)
	var list: Array[Dictionary] = candidates()
	txt("From the bag", Vector2(bx, sy + 5.0), GOLD)
	var lx: float = maxf(cx, bx + 70.0)
	glyph(&"dpad", Vector2(lx - 14.0, sy + 4.0))
	for i in list.size():
		staff_tile(Rect2(lx + i * 26.0, sy, 22.0, 22.0), list[i], i == focus_candidate)
	var note: String = "%d of %d: %s, A to equip" % [focus_candidate + 1, list.size(), String(focused_candidate()["name"])]
	txt(note, Vector2(lx + list.size() * 26.0 + 6.0, sy + 6.0), MUTED)
	# Band 2: relics. Band 3: quick slots. Band 4: the wizard.
	var y: float = sy + 32.0
	heading("Relics 2/10", Vector2(bx, y), 300.0)
	heading("Quick slots", Vector2(bx + 316.0, y), 296.0)
	y += LINE + 3.0
	for i in RELIC_SLOTS:
		var r := Rect2(bx + i * 30.0, y, 20.0, 20.0)
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	for i in 4:
		var qx: float = bx + 316.0 + i * 75.0
		var w: float = glyph(QUICK_ACTIONS[i], Vector2(qx, y + 5.0))
		icon_tile(Rect2(qx + w + 2.0, y, 20.0, 20.0), quick[i], false)
		txt(short_name(quick[i]), Vector2(qx + w + 25.0, y + 6.0), MUTED if not quick[i].is_empty() else DIM)
	y += 24.0
	txt("Ember Ward, Splitting Seed. 8 slots unlock in the hub.", Vector2(bx, y), DIM)
	y += LINE + 6.0
	heading("Wizard", Vector2(bx, y), 612.0)
	y += LINE + 2.0
	health_line(Rect2(bx, y + 3.0, 100.0, 3.0))
	stat_lines(Vector2(bx + 112.0, y), 420.0, 3)
	hints(Vector2(o.x + 14.0, o.y + 344.0), [[&"accept", "Equip"], [&"back", "Back"], [&"alternate", "Unequip"], [&"dpad", "Move"], [&"staff_1", "Jump to hand"]])


func _bands_quarter() -> void:
	var o: Vector2 = region.position
	rect(region, SHADE_QUARTER)
	if not _placing:
		HudArt.corner_mark(self, o + Vector2(2, 2), HudArt.player_ramp(seat))
	txt("EQUIPMENT", o + Vector2(10, 3), TEXT)
	var order: Array[int] = [3, 2, 0, 1]
	var bx: float = o.x + 4.0
	var bw: float = 76.0
	for i in 4:
		_band_column(Rect2(bx + i * (bw + 2.0), o.y + 14.0, bw, 80.0), order[i], true)
	var col: int = order.find(focus_hand)
	var sy: float = o.y + 99.0
	var list: Array[Dictionary] = candidates()
	var lx: float = clampf(bx + col * (bw + 2.0), bx + 14.0, o.x + 316.0 - list.size() * 17.0)
	glyph(&"dpad", Vector2(lx - 13.0, sy + 2.0))
	for i in list.size():
		staff_tile(Rect2(lx + i * 17.0, sy, 15.0, 15.0), list[i], i == focus_candidate)
	var y: float = sy + 20.0
	txt("Relics", Vector2(bx, y + 2.0), GOLD)
	for i in 5:
		var r := Rect2(bx + 32.0 + i * 15.0, y, 14.0, 14.0)
		if i < relics.size():
			icon_tile(r, relics[i], false)
		else:
			locked_tile(r)
	for i in 4:
		var qx: float = bx + 150.0 + i * 41.0
		var w: float = glyph(QUICK_ACTIONS[i], Vector2(qx, y + 2.0))
		icon_tile(Rect2(qx + w + 1.0, y, 14.0, 14.0), quick[i], false)
	y += 18.0
	health_line(Rect2(bx, y + 3.0, 60.0, 3.0))
	txt("84/100   Power 110%   Haste 100%", Vector2(bx + 66.0, y), MUTED)
	hints(Vector2(o.x + 6.0, o.y + 168.0), [[&"accept", "Equip"], [&"back", "Back"], [&"alternate", "Unequip"]])


# --- The ground item's card ----------------------------------------------------------------

## Set by the shot: where the item lies on screen (layout pixels).
var hint_at: Vector2 = Vector2(320, 200)


func _hint_card() -> void:
	var cand: Dictionary = bag_staffs[0]
	var w: float = 180.0
	var r := Rect2(Vector2(hint_at.x - w * 0.5, hint_at.y - 150.0).round(), Vector2(w, 0))
	# The take row over the card, as the item hint has it.
	var gw: float = glyph(&"take", Vector2(r.position.x + 3.0, r.position.y - 13.0))
	txt("Take", Vector2(r.position.x + gw + 6.0, r.position.y - 12.0), TEXT)
	var against: String = "vs %s (%s)" % [hands[0]["name"], HAND_WORDS[0]]
	r.size.y = 80.0
	compare_card(r, cand, hands[0], against, true)
	var y: float = r.end.y + 2.0
	glyph(&"alternate", Vector2(r.position.x + 3.0, y))
	txt("Compare with RT", Vector2(r.position.x + 18.0, y + 1.0), MUTED)
