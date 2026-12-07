extends Control
## The hint over an item in reach (items I6, docs/milestones/items.md, "What the players see"): one
## per player, over the item the body they drive can take (`item_near_changed`): the `take`
## button's glyph (A; F or Enter on the keyboard) with "Take" and the item's name, and a small tooltip under it: for
## a staff its numbers (slots, cooldown, mana) and its row of cards, for a card its name alone. When
## a take is refused (`item_refused`: no room in its bag) it shakes and goes red for a moment; it
## names no bag (owner, 2026-11-13: the player sees what the item is). Its edge is in the item's tier
## colour from uncommon up (the view's `tier`, `LootTier.colour_of`; docs/milestones/run-loop.md, RL1),
## and the item's name in the words is in that colour too (common keeps the text colour; the owner,
## 2026-12-03: "The colors already shows the rarity. Only show names for the item that is about to
## be picked up."): the hint is the one name label, so loot has no floating label of its own.
##
## Display only: it reads no input (the HUD's panels send A as `item_take_requested`) and sends
## nothing. Its owner places it (`place_over`): over the item's place in the world as the camera
## shows it now. The shake runs on real time (`step`). At an altar (docs/milestones/run-loop.md, RL4)
## it may show a second row: the X glyph (`alternate`) and what X steps A to (`show_item`'s `alt`).
## Over an item with stats (the owner, 2026-12-07) it shows the item card (`hud/widgets/item_card.gd`,
## `show_card`) under its words in place of the tooltip's line: the item's numbers compared with what
## it would replace; its second row then may say what X compares with next ("Compare with RT").
## The card unrolls (`step`), the hint growing upward with it, its lower edge kept over the item.
##
##     hint.bind(input, spells)
##     hint.show_item(player, item, view)    # item -1, or an empty view: hidden
##     hint.show_note(player, NEEDS_KEY)     # words alone, no button (a shut key door, no key)

const InputManagerScript := preload("res://core/input/input_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ItemCardScript := preload("res://hud/widgets/item_card.gd")

## What A is called on the hint: a ground item's, and a shop item's (`BUY`, with its price).
const VERB: String = "Take"
const BUY: String = "Buy"
## A seat's own reward item's words (the owner, 2026-11-19: A at it opens the reward's pick).
const OPEN: String = "Open"
const REWARD_NAME: String = "reward"
## A note's words (`show_note`): at a shut key door with no key of one's own (the owner, 2026-11-19).
const NEEDS_KEY: String = "Needs a key"
## At a Spellmerger's stone (run loop RL6b): A opens the merge menu; with no pair to merge, a note.
const MERGE: String = "Merge"
const MERGER_NAME: String = "cards"
const NOTHING_TO_MERGE: String = "Two copies merge here"
## The item number the stone's hint is shown as (past any item's number: no other hint stacks with it).
const MERGER: int = 1 << 30
## At an Armory stand (run loop RL8): A takes the stand's starter build ("Take Brawler", its play word
## under it); once it is the seat's pick, a note ("Brawler picked"). Shown as item ARMORY (past any
## item's number, apart from the stone's).
const TAKE_BUILD: String = "Take"
const BUILD_PICKED: String = "%s picked"
const ARMORY: int = MERGER + 1
## The item number a note is shown as (it names no item: A does nothing for it; never a real
## item's, so no other hint stacks with it).
const NOTE: int = -2
## The button that takes it (A; F or Enter on the keyboard, never Space, which casts).
const ACTION: StringName = &"take"
## The button of its second row (an altar's next action).
const ALT_ACTION: StringName = &"alternate"
const FONT_SIZE: int = 8
const PAD: float = 3.0
const GAP: float = 3.0
## A card's icon in the tooltip's row, and the gap between two.
const ICON: float = 8.0
const ICON_GAP: float = 1.0
## How far over the item's place the hint's lower edge sits, in screen pixels.
const LIFT: float = 22.0
## The item card's width, and its width in a quarter of a split screen (`set_compact`).
const CARD_WIDTH: float = 150.0
const CARD_WIDTH_COMPACT: float = 118.0
## A refused take: how long it shakes, how far and how fast.
const SHAKE_TIME: float = 0.4
const SHAKE_PIXELS: float = 3.0
const SHAKE_RATE: float = 40.0
const BACK: Color = Color(0.06, 0.06, 0.1, 0.8)
const EDGE: Color = Color(0.85, 0.75, 0.45, 0.9)
const REFUSED: Color = Color(0.9, 0.25, 0.22, 1.0)
const TEXT: Color = Color(0.95, 0.96, 0.98)
const DIM: Color = Color(0.7, 0.72, 0.8)

var _input: InputManagerScript = null
var _spells: SpellsScript = null
var _glyph: ActionGlyphScript = null
var _alt_glyph: ActionGlyphScript = null
## The item card under its words (shown by `show_card`).
var _card: ItemCardScript = null
## The second row's words (empty: no second row).
var _alt: String = ""
var _player: int = 0
## The item shown (-1: none) and its view (`ground_item_changed`'s).
var _item: int = -1
var _view: Dictionary = {}
## The words and the tooltip's line, and the cards' icons, made when the item changes.
var _title: String = ""
## The part of `_title` before the item's name ("Take "), and the colour the rest is drawn in.
var _lead: String = ""
var _name_tint: Color = TEXT
## A shop item's price as shown after its name (" (14)"; empty: none).
var _price: String = ""
var _line: String = ""
var _icons: Array[Texture2D] = []
## True while it shows a note (`show_note`): words alone, no button.
var _note: bool = false
## Seconds of the refused shake left.
var _shake_left: float = 0.0
## The edge it is drawn with now (`edge_of` its view).
var _edge: Color = EDGE
## Where its owner put it, before the shake.
var _placed: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_glyph = ActionGlyphScript.new()
	_glyph.name = "Glyph"
	add_child(_glyph)
	_alt_glyph = ActionGlyphScript.new()
	_alt_glyph.name = "AltGlyph"
	_alt_glyph.visible = false
	add_child(_alt_glyph)
	_card = ItemCardScript.new()
	_card.name = "Card"
	_card.framed = false
	_card.fit_width(CARD_WIDTH)
	add_child(_card)


## Use this input manager (for the glyph) and Spells (the cards' icons); null: the autoloads.
func bind(input: InputManagerScript, spells: SpellsScript) -> void:
	_input = input
	_spells = spells
	_glyph.bind(input)
	_alt_glyph.bind(input)


## Show `view` (the item `item`) for `player`; item -1 or an empty view hides it. `verb` is what A
## does (VERB, or BUY for a shop's item, whose view's `price` follows its name; empty: the name alone,
## a shop's reroll sign's "Reroll shelf"). `alt`: the second row's words beside the X glyph (empty: none).
func show_item(player: int, item: int, view: Dictionary, verb: String = VERB, alt: String = "") -> void:
	var was_item: int = _item
	_player = player
	_item = item if not view.is_empty() else -1
	_view = view if _item >= 0 else {}
	_shake_left = 0.0
	_note = false
	if _item != was_item:
		# Another item (or none): its card, if any, comes with its own show_card.
		_card.reset()
	visible = _item >= 0
	_alt = alt if visible else ""
	if _alt_glyph != null:
		_alt_glyph.visible = _alt != ""
		if _alt != "":
			_alt_glyph.show_action(player, ALT_ACTION)
	if not visible:
		return
	if _glyph != null:
		_glyph.visible = true
		_glyph.show_action(player, ACTION)
	_lead = "" if verb == "" else verb + " "
	_title = _lead + String(view.get("name", ""))
	_name_tint = name_tint_of(view)
	_edge = edge_of(view)
	_price = " (%d)" % int(view["price"]) if view.has("price") else ""
	_title += _price
	_line = tooltip_line(view)
	_icons.clear()
	for id: Variant in view.get("cards", []):
		if StringName(id) != &"" and _spells != null:
			_icons.append(_spells.component_icon_for(StringName(id), ICON))
	_lay_out()
	queue_redraw()


## The edge a hint for `view` is drawn with: its tier's colour from uncommon up (`LootTier`), else EDGE.
static func edge_of(view: Dictionary) -> Color:
	var tier: int = int(view.get("tier", LootTier.COMMON))
	return LootTier.colour_of(tier) if tier > LootTier.COMMON else EDGE


## The colour the item's name is drawn in for `view`: its tier's colour from uncommon up, else TEXT.
static func name_tint_of(view: Dictionary) -> Color:
	var tier: int = int(view.get("tier", LootTier.COMMON))
	return LootTier.colour_of(tier) if tier > LootTier.COMMON else TEXT


## The colour the name is drawn in now (for tests).
func name_tint() -> Color:
	return _name_tint


## Show `words` alone for `player` (no button: A does nothing for it), as item NOTE.
func show_note(player: int, words: String) -> void:
	_edge = EDGE
	_player = player
	_item = NOTE
	_view = {}
	_shake_left = 0.0
	_note = true
	_card.reset()
	visible = true
	_alt = ""
	if _alt_glyph != null:
		_alt_glyph.visible = false
	if _glyph != null:
		_glyph.visible = false
	_title = words
	_price = ""
	_lead = ""
	_name_tint = TEXT
	_line = ""
	_icons.clear()
	_lay_out()
	queue_redraw()


## Show the item card under its words: `subject` (`ItemCardData.subject_of`) compared with `against`
## under `words` (`item_card.gd`'s `show_card`); an empty subject rolls it up.
func show_card(subject: Dictionary, against: Dictionary = {}, words: String = "") -> void:
	_card.show_card(subject, against, words)
	_lay_out()
	queue_redraw()


## Roll its card up (an item with nothing to show on one).
func hide_card() -> void:
	_card.hide_card()


## Its item card (for tests).
func card() -> ItemCardScript:
	return _card


## The card narrower in a quarter of a split screen (`CARD_WIDTH_COMPACT`), else CARD_WIDTH.
func set_compact(compact: bool) -> void:
	var width: float = CARD_WIDTH_COMPACT if compact else CARD_WIDTH
	if _card.card_width() != width:
		_card.fit_width(width)
		_lay_out()
		queue_redraw()


## True while it shows a note (`show_note`).
func is_note() -> bool:
	return _note


## The item shown, -1 for none.
func item() -> int:
	return _item


## The words on it ("Take Wild star") and the tooltip's line of numbers (for tests).
func title() -> String:
	return _title


func line() -> String:
	return _line


## The second row's words beside X ("Sell Spark +2"; empty: none) (for tests).
func alt() -> String:
	return _alt


## True while it shakes red after a refused take.
func is_refused() -> bool:
	return _shake_left > 0.0


## The tooltip's line for `view`: its own `line` (an altar's title, an action's words), else a staff's
## slots, cooldown and mana; nothing for anything else.
static func tooltip_line(view: Dictionary) -> String:
	if view.has("line"):
		return String(view["line"])
	if not view.has("slots"):
		return ""
	return "%d slots  %.2f s  %d mana" % [int(view["slots"]), float(view.get("cooldown", 0.0)), int(view.get("max_mana", 0.0))]


## A take of `item` was refused: shake red (nothing for another item).
func refuse(item: int) -> void:
	if item != _item or _item < 0:
		return
	_shake_left = SHAKE_TIME
	queue_redraw()


## Put it over `point` (screen pixels: the item's place as the camera shows it now), `stack`
## hints up when several players' hints share it.
func place_over(point: Vector2, stack: int = 0) -> void:
	_placed = Vector2(roundf(point.x - size.x * 0.5), roundf(point.y - LIFT - size.y - float(stack) * (size.y + GAP)))
	position = _placed + _shake_offset()


## Real time for the shake; a frame of its card (unrolling, fading), its lower edge kept where it was.
func step(delta: float) -> void:
	if _card.is_moving():
		var was: Vector2 = size
		_card.step()
		_lay_out()
		if size != was:
			_placed -= Vector2(roundf((size.x - was.x) * 0.5), size.y - was.y)
			position = _placed + _shake_offset()
			queue_redraw()
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(_shake_left - delta, 0.0)
	position = _placed + _shake_offset()
	queue_redraw()


func _shake_offset() -> Vector2:
	if _shake_left <= 0.0:
		return Vector2.ZERO
	return Vector2(roundf(sin(_shake_left * SHAKE_RATE) * SHAKE_PIXELS * _shake_left / SHAKE_TIME), 0.0)


## The words on its top row: with the card shown (which names the item) what A does and the price
## ("Take", "Buy (14)"), else its whole title.
func _top_words() -> String:
	if _card.visible and _lead != "":
		return _lead.strip_edges() + _price
	return _title


## The room the button's glyph takes before the words (with its gap); none for a note.
func _glyph_width() -> float:
	if _note:
		return -GAP
	return _glyph.custom_minimum_size.x if _glyph != null else 10.0


func _font() -> Font:
	return get_theme_default_font()


func _lay_out() -> void:
	var font: Font = _font()
	var glyph_width: float = _glyph_width()
	var top_width: float = glyph_width + GAP + font.get_string_size(_top_words(), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var width: float = top_width
	var height: float = float(ActionGlyphScript.GLYPH_HEIGHT)
	if _card.visible:
		# The card in place of the tooltip's line and icons.
		_card.position = Vector2(PAD, PAD + height + GAP)
		width = maxf(width, _card.size.x)
		height += GAP + _card.size.y
	elif _line != "":
		width = maxf(width, font.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		height += GAP + float(FONT_SIZE)
	if not _icons.is_empty() and not _card.visible:
		width = maxf(width, float(_icons.size()) * (ICON + ICON_GAP) - ICON_GAP)
		height += GAP + ICON
	if _alt != "":
		var alt_width: float = _alt_glyph.custom_minimum_size.x if _alt_glyph != null else 10.0
		width = maxf(width, alt_width + GAP + font.get_string_size(_alt, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
		height += GAP + float(ActionGlyphScript.GLYPH_HEIGHT)
	size = Vector2(ceilf(width + PAD * 2.0), ceilf(height + PAD * 2.0))
	if _glyph != null:
		_glyph.position = Vector2(PAD, PAD)
	if _alt_glyph != null:
		_alt_glyph.position = Vector2(PAD, size.y - PAD - float(ActionGlyphScript.GLYPH_HEIGHT))


func _draw() -> void:
	if _item < 0 and not _note:
		return
	var refused: bool = _shake_left > 0.0
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_rect(Rect2(Vector2.ZERO, size), REFUSED if refused else _edge, false, 1.0)
	var font: Font = _font()
	var glyph_width: float = _glyph_width()
	var y: float = PAD + float(ActionGlyphScript.GLYPH_HEIGHT) - 2.0
	var words_at: float = PAD + glyph_width + GAP
	var lead_width: float = font.get_string_size(_lead, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if _lead != "" else 0.0
	if _card.visible:
		# The card names the item: its row says only what A does (and the price).
		draw_string(font, Vector2(words_at, y), _top_words(), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, REFUSED if refused else TEXT)
	else:
		if _lead != "":
			draw_string(font, Vector2(words_at, y), _lead, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, REFUSED if refused else TEXT)
		draw_string(font, Vector2(words_at + lead_width, y), _title.substr(_lead.length()), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, REFUSED if refused else _name_tint)
	y += 2.0
	if _line != "" and not _card.visible:
		y += GAP + float(FONT_SIZE)
		draw_string(font, Vector2(PAD, y - 1.0), _line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, DIM)
	if not _icons.is_empty() and not _card.visible:
		var x: float = PAD
		y += GAP
		for icon: Texture2D in _icons:
			if icon != null:
				draw_texture_rect(icon, Rect2(Vector2(x, y), Vector2(ICON, ICON)), false)
			x += ICON + ICON_GAP
	if _alt != "":
		var alt_width: float = _alt_glyph.custom_minimum_size.x if _alt_glyph != null else 10.0
		var alt_y: float = size.y - PAD - 2.0
		draw_string(font, Vector2(PAD + alt_width + GAP, alt_y), _alt, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, DIM)
