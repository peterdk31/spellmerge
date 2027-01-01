extends Control
## The radial builder's tree view (owner, 2026-10-31, docs/milestones/M2-builder-tree.md, part
## T5): Y swaps the ring for a tree of the shown staff's whole cycle, in the ring's place. A
## header, then one row per carrier and one per trigger (19 px each), from the plain rows
## `Spells.staff_view` gives each cast (`tree`):
##
## - a carrier row: on a cast's first row the cast number ("#1"), the carrier's own cards as
##   16 px tiles (the slots' tiles: icon and kind bar), its name in the carrier colour, and on
##   a cast's first row that cast's mana share and damage on the right;
## - a trigger row, indented 12 px a payload level with a branch line from its parent: the
##   trigger's tile, a small arrow, the tiles of the first carrier it fires and the trigger
##   card's name in the trigger colour. A payload's further carriers are rows of their own.
##
## - **a relic's grafted cards** (run loop RL7a, `CardGraft`): after a row's own tiles, a tile of each
##   card its holder's relics grafted on that carrier (the row's `grafts`), framed in the relic's gold
##   with the relic's small icon in its corner (`relic_icons`). It is no slot: the marker never stops on
##   it. A cast whose hits can strike its own caster (`caster_wards`, run loop RL7b) shows each such
##   element's warning sign on its first row before its numbers, struck through while a ward the
##   wizard holds covers it (the plan's `wards`; every sign while it holds a self ward, the plan's
##   `passes`, RL7c), rising from its foot in GRAFT_STAGES as a graft does.
##   A graft first shown (a relic just taken) opens in GRAFT_STAGES stepped frames, its tile rising
##   from its foot by whole pixels (the smooth rule, docs/STYLE.md), on a clock of its own that a plan
##   told again or a preview never restarts.
##
## - **a copied spell** (`CopyBase`, docs/milestones/copy-cards.md): after its copy card's tile, a tile of each card that
##   stands for, in a hairline of the copies' colour, opening as a graft does; a row for each trigger it brought along,
##   framed so too. They are no slots: the marker stops on the copy card. A copy card's tile has the small icon of what it
##   became (`CopyBadges`).
##
## - **a note** under a cast that gives mana back (`mana_back`), and a cast whose chain lets more spells go than its cards pay for: what they cost and how many they
##   are, and that a full pool does not pay for the cast, in red (`ChainPrice`).
##
## The row holding the marked slot is banded and that card's tile gets the gold marker frame;
## moving the marker scrolls its row into view. A tree taller than its space scrolls (`scroll_by`:
## the right stick, P1's mouse wheel), with a 2 px bar on its right edge. The timing replay: a
## gold frame steps through the rows, one a `TREE_BEAT`, in the tree's order, and loops. It is
## drawn here in code; nothing is cast. The radial (`radial_builder.gd`) owns it, feeds it the
## shown staff's view and the marked slot, and asks `slot_at` for P1's clicks. Its rows are
## rebuilt only when the staff changes, so drawing allocates nothing new per frame.
##
## Drawn in the flat look (HUD redesign H5b) inside the builder's glass card: a header label over a
## hairline, flat tiles with their kind's colour an accent along the foot and their level's pips,
## the grafts' frames a gold hairline, the marked row a faint fill with a gold bar at its left, the
## replay's frame a gold focus ring, every word in the thin face's roles (`UiText`; the header's
## height follows the Text size).

const WardMarks := preload("res://hud/widgets/ward_marks.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const CopyBadgesScript := preload("res://hud/widgets/copy_badges.gd")
const LevelPips := preload("res://hud/widgets/level_pips.gd")
const NO_CARD: StringName = &""
const NONE: int = -1

const ROW_HEIGHT: float = 19.0
## The header's least height (its label's line and room under it, when more).
const HEADER_HEIGHT: float = 8.0
const INDENT: float = 12.0
## The left gutter where a cast's number sits, so every row's indent lines up.
const GUTTER: float = 15.0
const TILE_SIZE: float = 16.0
const TILE_STEP: float = 17.0
const ARROW_WIDTH: float = 7.0
const BAR_WIDTH: float = 1.0
## Seconds a beat of the timing replay lasts (a first guess, owner 2026-10-31).
const TREE_BEAT: float = 0.4
## The stages a new graft's tile opens in, and the seconds each lasts.
const GRAFT_STAGES: int = 4
const GRAFT_BEAT: float = 0.06
## A grafted tile's relic badge: its size (the relic's 1x icon at one art pixel a pixel: half a layout
## pixel) and its frame's colour (a relic's gold, `LootTier`'s very rare).
const BADGE_SIZE: float = 8.0
const GRAFT_FRAME: Color = Color("#e0a93a")
## Pixels a second the right stick scrolls at full tilt, and one notch of the mouse wheel.
const SCROLL_SPEED: float = 160.0
const WHEEL_STEP: float = ROW_HEIGHT
const HEADER_TEXT: String = "TREE"
const EMPTY_TEXT: String = "No casts"

const OUTLINE: Color = Color("#14121f")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a39fb8")
const RadialMenuScript := preload("res://hud/widgets/radial_menu.gd")
const DIM: Color = RadialMenuScript.DIM
const GOLD: Color = Color("#f2c230")
const WARN: Color = Color("#e0592f")
## The marked row's faint fill, the branches' and the header's hairlines, the scroll bar's track.
const BAND: Color = Color(1.0, 1.0, 1.0, 0.07)
const BRANCH: Color = Color(1.0, 1.0, 1.0, 0.28)
const HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.12)
const TRACK: Color = Color(1.0, 1.0, 1.0, 0.08)

## Set by the radial: the kinds' colours, the spell runtime (icons, kinds).
var kind_colors: Dictionary = {}
var spells: Node = null

## The rows of the shown staff's cycle, each {cast, depth, trigger, slots, name, mana, damage,
## first}: `cast` its cast (0 first), `first` true on a cast's first row; the rest as
## `Spells.cast_tree`, `mana` as a share of the staff's own pool in whole percent.
var _rows: Array[Dictionary] = []
## Per row, the tiles drawn: their slots and their x (from the row's left), the trigger's first.
var _tile_slots: Array[PackedInt32Array] = []
var _tile_x: Array[PackedFloat32Array] = []
## Per row, the x of its first tile and the row it branches from (NONE for none).
var _row_x: PackedFloat32Array = PackedFloat32Array()
var _parent: PackedInt32Array = PackedInt32Array()
## The shown staff's cards by slot, for the tiles' icons and kinds, and their levels by slot (pips).
var _cards: Array[StringName] = []
var _levels: PackedInt32Array = PackedInt32Array()
var _marked: int = NONE
var _scroll: float = 0.0
var _clock: float = 0.0
## Per row, the x of each grafted tile (after the row's own; its `grafts`).
var _graft_x: Array[PackedFloat32Array] = []
## The relics' small icons by relic id (the plan's `relic_icons`).
var _relic_icons: Dictionary = {}
## Each graft ever shown, by "card|relic" (`_graft_key`), and when it first was, on the grafts' own clock
## (`_graft_clock`, stepped by `step`): its stage is from then (`stage_of`). Kept for as long as the view
## lives (one entry a relic's card), so a plan told again mid-opening, or a preview, never restarts it.
var _opened_at: Dictionary = {}
var _graft_clock: float = 0.0
## What the shown staff's copy cards became, on that clock.
var _badges: CopyBadgesScript = CopyBadgesScript.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Show the cycle of a staff view (`Spells.staff_view`), with mana as shares of `max_mana` (the staff's own pool).
func set_plan(plan: Dictionary, max_mana: float) -> void:
	_rows.clear()
	_cards.assign(plan.get("cards", []))
	_levels = PackedInt32Array(plan.get("levels", PackedInt32Array()))
	_relic_icons = plan.get("relic_icons", {})
	_badges.take(plan, _graft_clock)
	var wards: int = int(plan.get("wards", 0))
	# A self ward (run loop RL7c: its spells pass through their caster) covers every element's sign.
	if (int(plan.get("passes", 0)) & RelicBase.PASS_SELF) != 0:
		wards = (1 << RelicBase.WARD_ELEMENTS.size()) - 1
	var casts: Variant = plan.get("casts", [])
	if casts is Array:
		for c in (casts as Array).size():
			var cast: Variant = (casts as Array)[c]
			if not cast is Dictionary:
				continue
			var tree: Variant = (cast as Dictionary).get("tree", [])
			if not tree is Array:
				continue
			# Its warning signs (run loop RL7b): an element its hits can strike its caster with, struck
			# through while a ward covers it; each opens in stages as a graft does, struck or not anew.
			var signs: Array[Dictionary] = []
			var caster_wards: int = int((cast as Dictionary).get("caster_wards", 0))
			for e in RelicBase.WARD_ELEMENTS.size():
				if (caster_wards & (1 << e)) == 0:
					continue
				var struck: bool = (wards & (1 << e)) != 0
				var sign_key: String = "sign|%d|%d|%s" % [c, e, struck]
				if not _opened_at.has(sign_key):
					_opened_at[sign_key] = _graft_clock
				signs.append({"element": RelicBase.WARD_ELEMENTS[e], "struck": struck, "key": sign_key})
			for at in (tree as Array).size():
				var row: Dictionary = (tree as Array)[at]
				# The cards with no slot of their own: a copied spell's, then the relics'.
				var grafts: Array[Dictionary] = []
				var copied: Array = row.get("copied", [])
				for n in copied.size():
					var copy_key: String = "copy|%s|%s|%d" % [row.get("slots", PackedInt32Array()), copied[n], n]
					if not _opened_at.has(copy_key):
						_opened_at[copy_key] = _graft_clock
					grafts.append({"card": StringName(copied[n]), "relic": &"", "key": copy_key})
				for graft: Variant in row.get("grafts", []):
					if not graft is Dictionary:
						continue
					var key: String = _graft_key(graft as Dictionary)
					if not _opened_at.has(key):
						_opened_at[key] = _graft_clock
					grafts.append({"card": StringName((graft as Dictionary).get("card", &"")), "relic": StringName((graft as Dictionary).get("relic", &"")), "key": key})
				_rows.append({
					"cast": c, "first": at == 0, "depth": int(row.get("depth", 0)), "trigger": int(row.get("trigger", NONE)), "trigger_card": StringName(row.get("trigger_card", NO_CARD)),
					"slots": PackedInt32Array(row.get("slots", PackedInt32Array())), "name": str(row.get("name", "")),
					"mana": roundi(float(row.get("mana", 0.0)) / maxf(max_mana, 1.0) * 100.0), "damage": float(row.get("damage", 0.0)),
					"grafts": grafts, "signs": signs if at == 0 else ([] as Array[Dictionary]), "note": false,
				})
			_add_notes(c, cast as Dictionary, max_mana)
	_lay_out()
	_scroll = clampf(_scroll, 0.0, max_scroll())
	_scroll_to_marked()
	queue_redraw()


## Under cast `c`'s rows, what its long chain costs and that no full pool pays for it (`ChainPrice`), if so.
func _add_notes(c: int, cast: Dictionary, max_mana: float) -> void:
	var mana: float = float(cast.get("mana", 0.0))
	var back: float = float(cast.get("mana_back", 0.0))
	for words: String in ["+%s mana back" % _short(back) if back > 0.0 else "", ChainPrice.words(int(cast.get("chain", 0)), float(cast.get("chain_mana", 0.0))), ChainPrice.too_dear(mana, max_mana)] as Array[String]:
		if words != "":
			_rows.append({
				"cast": c, "first": false, "depth": 0, "trigger": NONE, "slots": PackedInt32Array(), "name": words, "mana": 0,
				"damage": 0.0, "grafts": [] as Array[Dictionary], "signs": [] as Array[Dictionary], "note": true, "trigger_card": NO_CARD, "dear": mana > max_mana and not words.ends_with("back"),
			})


## The slot the marker is on: its row is banded, its tile framed, and scrolled into view.
func set_marked(slot: int) -> void:
	if slot == _marked:
		return
	_marked = slot
	_scroll_to_marked()
	queue_redraw()


## Back to the top and the replay's start (the tree opens).
func restart() -> void:
	_scroll = 0.0
	_clock = 0.0
	_scroll_to_marked()
	queue_redraw()


## Advance the replay (and a new graft's opening) and scroll by the right stick's push (`tilt`, -1 to 1
## down).
func step(delta: float, tilt: float) -> void:
	var beat: int = replay_row()
	var stage: int = graft_stage()
	_clock += delta
	_graft_clock += delta
	if graft_stage() != stage or _badges.fading(_graft_clock - delta):
		queue_redraw()
	if absf(tilt) > 0.2:
		scroll_by(tilt * SCROLL_SPEED * delta)
	if replay_row() != beat:
		queue_redraw()


## Scroll by `pixels` (down is positive), kept inside the tree.
func scroll_by(pixels: float) -> void:
	var before: float = _scroll
	_scroll = clampf(_scroll + pixels, 0.0, max_scroll())
	if not is_equal_approx(before, _scroll):
		queue_redraw()


## Mouse wheel notches: up scrolls up.
func wheel(notches: int) -> void:
	scroll_by(float(notches) * WHEEL_STEP)


func scroll() -> float:
	return _scroll


## How far the tree scrolls: 0 when it fits.
func max_scroll() -> float:
	return maxf(header_height() + _rows.size() * ROW_HEIGHT - size.y, 0.0)


## The rows as shown (copies), for tests and the screenshots.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in _rows:
		out.append(row.duplicate())
	return out


## The stage a new graft's tile is drawn at: 1 (its foot) to GRAFT_STAGES (whole).
## The lowest stage of the grafts shown (GRAFT_STAGES: all whole, or none).
func graft_stage() -> int:
	var lowest: int = GRAFT_STAGES
	for row in _rows:
		for graft: Dictionary in row["grafts"]:
			lowest = mini(lowest, stage_of(String(graft["key"])))
		for ward_sign: Dictionary in row["signs"]:
			lowest = mini(lowest, stage_of(String(ward_sign["key"])))
	return lowest


## The stage of the graft known by `key` (`_graft_key`): 1 (its foot) to GRAFT_STAGES (whole).
func stage_of(key: String) -> int:
	var opened: float = _graft_clock - float(_opened_at.get(key, -INF))
	if opened >= GRAFT_BEAT * GRAFT_STAGES:
		return GRAFT_STAGES
	return clampi(int(floorf(opened / GRAFT_BEAT)) + 1, 1, GRAFT_STAGES)


## The middle of grafted tile `graft` of row `row`, in the view's pixels (for tests and screenshots), or
## (-1, -1) when there is none.
func graft_center(row: int, graft: int) -> Vector2:
	if row < 0 or row >= _graft_x.size() or graft < 0 or graft >= _graft_x[row].size():
		return Vector2(-1.0, -1.0)
	return position + Vector2(_graft_x[row][graft], _row_top(row) + 1.0) + Vector2(TILE_SIZE, TILE_SIZE) * 0.5


## The rows holding the marked slot (a slot read by two casts is in both).
func marked_rows() -> PackedInt32Array:
	var out := PackedInt32Array()
	for at in _rows.size():
		if _row_has(at, _marked):
			out.append(at)
	return out


## The row the replay's gold frame is on, or NONE with no rows.
func replay_row() -> int:
	if _rows.is_empty():
		return NONE
	return int(floorf(_clock / TREE_BEAT)) % _rows.size()


## The slot of the tile at `point` (in this node's parent's space: the view's pixels), or NONE.
func slot_at(point: Vector2) -> int:
	var local: Vector2 = point - position
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return NONE
	for at in _rows.size():
		var top: float = _row_top(at)
		if local.y < top or local.y >= top + ROW_HEIGHT:
			continue
		var slots: PackedInt32Array = _tile_slots[at]
		var xs: PackedFloat32Array = _tile_x[at]
		for tile in slots.size():
			if Rect2(xs[tile], top + 1.0, TILE_SIZE, TILE_SIZE).grow(1.0).has_point(local):
				return slots[tile]
	return NONE


## The middle of the first tile showing `slot`, in the view's pixels (for tests and screenshots),
## or (-1, -1) when none is shown.
func tile_center(slot: int) -> Vector2:
	for at in _rows.size():
		var slots: PackedInt32Array = _tile_slots[at]
		var found: int = slots.find(slot)
		if found >= 0:
			return position + Vector2(_tile_x[at][found], _row_top(at) + 1.0) + Vector2(TILE_SIZE, TILE_SIZE) * 0.5
	return Vector2(-1.0, -1.0)


# --- Layout -----------------------------------------------------------------------------

func _row_top(at: int) -> float:
	return header_height() + at * ROW_HEIGHT - _scroll


## The header's height: its label's line and room under it at the Text size now, HEADER_HEIGHT at least.
func header_height() -> float:
	return maxf(HEADER_HEIGHT, ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.LABEL))) + 4.0)


func _row_has(at: int, slot: int) -> bool:
	if slot < 0 or at < 0 or at >= _rows.size():
		return false
	return int(_rows[at]["trigger"]) == slot or (_rows[at]["slots"] as PackedInt32Array).has(slot)


## Where every row's tiles go, and the row each branches from (the nearest row before it one
## level out).
func _lay_out() -> void:
	_tile_slots.clear()
	_tile_x.clear()
	_graft_x.clear()
	_row_x.resize(_rows.size())
	_parent.resize(_rows.size())
	for at in _rows.size():
		var row: Dictionary = _rows[at]
		var depth: int = row["depth"]
		var x: float = GUTTER + depth * INDENT
		_row_x[at] = x
		_parent[at] = NONE
		if depth > 0:
			for before in range(at - 1, -1, -1):
				if int(_rows[before]["depth"]) == depth - 1 and int(_rows[before]["cast"]) == int(row["cast"]):
					_parent[at] = before
					break
		var slots := PackedInt32Array()
		var xs := PackedFloat32Array()
		if int(row["trigger"]) >= 0:
			slots.append(int(row["trigger"]))
			xs.append(x)
			x += TILE_STEP + ARROW_WIDTH
		for slot: int in row["slots"]:
			slots.append(slot)
			xs.append(x)
			x += TILE_STEP
		_tile_slots.append(slots)
		_tile_x.append(xs)
		var graft_xs := PackedFloat32Array()
		for graft in (row["grafts"] as Array).size():
			graft_xs.append(x)
			x += TILE_STEP
		_graft_x.append(graft_xs)


func _scroll_to_marked() -> void:
	var rows_at: PackedInt32Array = marked_rows()
	if rows_at.is_empty():
		return
	var header: float = header_height()
	var top: float = header + rows_at[0] * ROW_HEIGHT
	if top - header < _scroll:
		_scroll = top - header
	elif top + ROW_HEIGHT > _scroll + size.y:
		_scroll = top + ROW_HEIGHT - size.y
	_scroll = clampf(_scroll, 0.0, max_scroll())


# --- Drawing ----------------------------------------------------------------------------

func _notification(what: int) -> void:
	# The Text size changed: the header's height with it, so the rows and the scroll follow.
	if what == NOTIFICATION_THEME_CHANGED:
		_scroll = clampf(_scroll, 0.0, max_scroll())
		queue_redraw()


func _text_width(text: String, role: UiText.Role = UiText.Role.BODY) -> float:
	return UiText.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(role)).x


## `text` in the thin face's `role` with its top left at `at` (on the builder's glass: no outline).
func _text(text: String, at: Vector2, color: Color, role: UiText.Role = UiText.Role.BODY) -> void:
	var font: Font = UiText.font()
	var size: int = UiText.size_of(role)
	draw_string(font, Vector2(roundf(at.x * 2.0) * 0.5, roundf(at.y + font.get_ascent(size))), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## `text`'s top so its line sits in the middle of a row at `top`.
func _row_text_y(top: float, role: UiText.Role) -> float:
	return top + floorf((ROW_HEIGHT - ceilf(UiText.font().get_height(UiText.size_of(role)))) * 0.5)


func _fit(text: String, width: float, role: UiText.Role = UiText.Role.BODY) -> String:
	if width <= 0.0:
		return ""
	if _text_width(text, role) <= width:
		return text
	var cut: String = text
	while cut.length() > 1 and _text_width(cut + "..", role) > width:
		cut = cut.left(cut.length() - 1)
	return cut + ".."


func _draw() -> void:
	var width: float = size.x - BAR_WIDTH - 2.0
	var replay: int = replay_row()
	var header: float = header_height()
	for at in _rows.size():
		var top: float = _row_top(at)
		if top + ROW_HEIGHT < header or top > size.y:
			continue
		var row: Dictionary = _rows[at]
		if _row_has(at, _marked):
			HudArt.flat_tile(self, Rect2(0.0, top, width, ROW_HEIGHT), BAND)
			HudArt.accent_bar(self, Vector2(0.0, top + 1.0), ROW_HEIGHT - 2.0, GOLD, true)
		_draw_branch(at, top)
		var slots: PackedInt32Array = _tile_slots[at]
		var xs: PackedFloat32Array = _tile_x[at]
		var trigger: bool = int(row["trigger"]) >= 0
		var right: float = width - 2.0
		var numbers: String = ""
		var label_y: float = _row_text_y(top, UiText.Role.LABEL)
		if bool(row["first"]):
			_text("#%d" % (int(row["cast"]) + 1), Vector2(2.0, label_y), MUTED, UiText.Role.LABEL)
			numbers = "%d%% %sdmg" % [int(row["mana"]), _short(float(row["damage"]))]
			right -= _text_width(numbers, UiText.Role.LABEL) + 3.0
			_text(numbers, Vector2(width - 1.0 - _text_width(numbers, UiText.Role.LABEL), label_y), WARN if int(row["mana"]) > 100 else MUTED, UiText.Role.LABEL)
			right = _draw_signs(row["signs"], right, top)
		var end_x: float = _row_x[at]
		var grafts: Array = row["grafts"]
		var cut: bool = false
		for tile in slots.size():
			var x: float = xs[tile]
			if x + TILE_SIZE > right:
				end_x = _draw_more(slots.size() - tile + grafts.size(), x, top)
				cut = true
				break
			_draw_tile(slots[tile], Rect2(x, top + 1.0, TILE_SIZE, TILE_SIZE), row["trigger_card"] if tile == 0 else NO_CARD)
			end_x = x + TILE_SIZE
			if trigger and tile == 0:
				_draw_arrow(Vector2(x + TILE_SIZE + 1.0, top + 1.0 + TILE_SIZE * 0.5))
		for graft in grafts.size() if not cut else 0:
			var x: float = _graft_x[at][graft]
			if x + TILE_SIZE > right:
				end_x = _draw_more(grafts.size() - graft, x, top)
				break
			_draw_graft(grafts[graft] as Dictionary, Rect2(x, top + 1.0, TILE_SIZE, TILE_SIZE))
			end_x = x + TILE_SIZE
		var color: Color = kind_colors.get(&"trigger" if trigger else &"carrier", TEXT)
		if bool(row["note"]):
			color = WARN if bool(row["dear"]) else MUTED
		_text(_fit(String(row["name"]), right - end_x - 4.0), Vector2(end_x + 4.0, _row_text_y(top, UiText.Role.BODY)), color)
		if at == replay:
			HudArt.focus_ring(self, Rect2(HudArt.A, top + HudArt.A, width - HudArt.ACCENT, ROW_HEIGHT - HudArt.ACCENT), 1.0)
	# The header over the rows, so a scrolled row slides under it: a darker band with its label over
	# a hairline.
	draw_rect(Rect2(0.0, 0.0, size.x, header), Color(OUTLINE, 0.9))
	_text(HEADER_TEXT, Vector2(2.0, 1.0), HudArt.TEXT_DIM, UiText.Role.LABEL)
	HudArt.hairline(self, Vector2(0.0, header - 1.0), size.x, HAIRLINE)
	if _rows.is_empty():
		_text(EMPTY_TEXT, Vector2(GUTTER, header + 4.0), DIM)
	_draw_bar()


## "+n" at `x` on the row at `top` (`count` tiles that did not fit); returns where it ends.
func _draw_more(count: int, x: float, top: float) -> float:
	_text("+%d" % count, Vector2(x, _row_text_y(top, UiText.Role.LABEL)), DIM, UiText.Role.LABEL)
	return x + _text_width("+%d" % count, UiText.Role.LABEL)


## A grafted card's tile (`graft`: its card, its relic, its key) in `rect`: the card's icon and kind bar in
## the relic's gold frame, the relic's small icon in its top-right corner (a copied spell's card: the copies' frame,
## no relic). While it opens it is drawn up to
## its stage (`stage_of`): its lower part, badge and all, more whole pixel lines each stage.
func _draw_graft(graft: Dictionary, rect: Rect2) -> void:
	var id: StringName = graft.get("card", NO_CARD)
	var shown: Rect2 = rect
	var stage: int = stage_of(String(graft.get("key", "")))
	if stage < GRAFT_STAGES:
		var height: float = roundf(rect.size.y * float(stage) / float(GRAFT_STAGES))
		shown = Rect2(rect.position.x, rect.end.y - height, rect.size.x, height)
	HudArt.flat_tile(self, shown, HudArt.TILE_FILL)
	var icon: Texture2D = spells.call("component_icon", id) if spells != null and id != NO_CARD else null
	if icon != null:
		# The icon's lower part only, while it opens: its source cut as the tile is.
		var share: float = shown.size.y / rect.size.y
		var size: Vector2 = icon.get_size()
		draw_texture_rect_region(icon, shown, Rect2(0.0, size.y * (1.0 - share), size.x, size.y * share))
	var kind: StringName = spells.call("component_kind", id) if spells != null and id != NO_CARD else &""
	HudArt.accent_bar(self, Vector2(rect.position.x + HudArt.A, rect.end.y - HudArt.ACCENT), rect.size.x - HudArt.ACCENT, kind_colors.get(kind, DIM))
	# The relic's gold: a hairline frame just outside the tile, its corners cut, rising with it.
	var relic: StringName = graft.get("relic", &"")
	HudArt.cut_ring(self, shown.grow(HudArt.ACCENT), GRAFT_FRAME if relic != &"" else kind_colors.get(&"copy", DIM))
	if relic == &"":
		return
	# The relic's badge rises with the tile: the part of it the tile has reached.
	var badge := Rect2(rect.end.x - BADGE_SIZE, rect.position.y, BADGE_SIZE, BADGE_SIZE)
	var frame: Rect2 = badge.grow(1.0).intersection(shown.grow(1.0))
	if frame.size.y <= 0.0:
		return
	draw_rect(frame, OUTLINE)
	var inside: Rect2 = badge.intersection(shown)
	if inside.size.y <= 0.0:
		return
	var relic_icon: Texture2D = _relic_icons.get(relic) as Texture2D
	if relic_icon != null:
		var size: Vector2 = relic_icon.get_size()
		var share: float = inside.size.y / badge.size.y
		draw_texture_rect_region(relic_icon, inside, Rect2(0.0, size.y * (1.0 - share), size.x, size.y * share))
	else:
		draw_rect(inside, GRAFT_FRAME)


## The warning signs of a cast's first row (`signs`), right to left from `right`, rising from their
## foot by their stage; returns the room left of them.
func _draw_signs(signs: Array, right: float, top: float) -> float:
	for at in range(signs.size() - 1, -1, -1):
		var ward_sign: Dictionary = signs[at]
		right -= float(WardMarks.WARNING_SIZE.x) + 2.0
		var stage: int = stage_of(String(ward_sign["key"]))
		var hidden: int = roundi(float(WardMarks.WARNING_SIZE.y) * float(GRAFT_STAGES - stage) / float(GRAFT_STAGES))
		var y: float = top + roundf((ROW_HEIGHT - float(WardMarks.WARNING_SIZE.y)) * 0.5)
		WardMarks.draw_warning(self, StringName(ward_sign["element"]), Vector2(right + 1.0, y), bool(ward_sign["struck"]), hidden)
	return right


## The warning signs shown, as [element, struck] by cast's first row in order (for tests).
func signs_shown() -> Array:
	var out: Array = []
	for row in _rows:
		for ward_sign: Dictionary in row["signs"]:
			out.append([ward_sign["element"], ward_sign["struck"]])
	return out


## The key a graft is known by across plans (`_opened_at`): its card and its relic.
static func _graft_key(graft: Dictionary) -> String:
	return "%s|%s" % [str(graft.get("card", "")), str(graft.get("relic", ""))]


## The line from the row's parent: down from under the parent's first tile, then across to it.
func _draw_branch(at: int, top: float) -> void:
	var parent: int = _parent[at]
	if parent == NONE:
		return
	var x: float = _row_x[parent] + TILE_SIZE * 0.5
	var from_y: float = _row_top(parent) + 1.0 + TILE_SIZE
	var mid: float = top + 1.0 + TILE_SIZE * 0.5
	HudArt.hairline(self, Vector2(x, from_y), mid - from_y + HudArt.A, BRANCH, true)
	HudArt.hairline(self, Vector2(x, mid), _row_x[at] - x - 1.0, BRANCH)


func _draw_arrow(tip_from: Vector2) -> void:
	var x: float = roundf(tip_from.x + 1.0)
	var y: float = roundf(tip_from.y)
	draw_rect(Rect2(x, y, 4.0, 1.0), HudArt.TEXT_DIM)
	draw_rect(Rect2(x + 2.0, y - 2.0, 1.0, 5.0), HudArt.TEXT_DIM)
	draw_rect(Rect2(x + 3.0, y - 1.0, 1.0, 3.0), HudArt.TEXT_DIM)


## A slot's tile: a flat tile, its icon, its kind's colour an accent along its foot, its level's
## pips; the marked slot's a gold focus ring round it. `copied`: the card its copy card brought along here, shown in
## its place in the copies' frame (NO_CARD: the slot's own).
func _draw_tile(slot: int, rect: Rect2, copied: StringName = NO_CARD) -> void:
	var id: StringName = copied if copied != NO_CARD else _card_of(slot)
	HudArt.flat_tile(self, rect, HudArt.TILE_FILL)
	var icon: Texture2D = spells.call("component_icon", id) if spells != null and id != NO_CARD else null
	if icon != null:
		draw_texture_rect(icon, rect, false)
	var kind: StringName = spells.call("component_kind", id) if spells != null and id != NO_CARD else &""
	HudArt.accent_bar(self, Vector2(rect.position.x + HudArt.A, rect.end.y - HudArt.ACCENT), rect.size.x - HudArt.ACCENT, kind_colors.get(kind, DIM))
	if copied != NO_CARD:
		HudArt.cut_ring(self, rect.grow(HudArt.ACCENT), kind_colors.get(&"copy", DIM))
	elif id != NO_CARD:
		LevelPips.draw(self, rect.position, CardLevels.level_at(_levels, slot))
		_badges.draw(self, spells, slot, rect, _graft_clock)
	if slot == _marked:
		HudArt.focus_ring(self, rect.grow(HudArt.A), 1.0)


func _draw_bar() -> void:
	var header: float = header_height()
	var total: float = header + _rows.size() * ROW_HEIGHT
	if total <= size.y:
		return
	var track := Rect2(size.x - BAR_WIDTH, header, BAR_WIDTH, size.y - header)
	draw_rect(track, TRACK)
	var share: float = size.y / total
	var height: float = maxf(roundf(track.size.y * share), 4.0)
	var y: float = track.position.y + roundf((track.size.y - height) * (_scroll / maxf(max_scroll(), 1.0)))
	draw_rect(Rect2(track.position.x, y, BAR_WIDTH, height), HudArt.TEXT_MUTED)


func _card_of(slot: int) -> StringName:
	return _cards[slot] if slot >= 0 and slot < _cards.size() else NO_CARD


static func _short(value: float) -> String:
	var rounded: float = snappedf(value, 0.1)
	return str(int(rounded)) if is_equal_approx(rounded, roundf(rounded)) else str(rounded)
