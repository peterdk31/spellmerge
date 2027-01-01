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
## shows it now. The shake runs on real time (`step`).
## Its top is one row of what the buttons do (`hud/widgets/action_row.gd`; the owner, 2026-12-07: "as
## little text as possible for the actions"): A and its verb first, then `show_item`'s `more` entries
## beside it: over a staff's card X (`alternate`) with the switch icon and the glyph of the hand it is
## compared with now (`compare_entry`), at an altar (docs/milestones/run-loop.md, RL4) Y (`extra`)
## with the next icon, stepping what A does there (`next_entry`). A change of the row cross-fades.
## Over an item with stats (the owner, 2026-12-07) it shows the popover, inline (`hud/widgets/popover.gd`,
## the owner's of 2026-12-21: "the ground/shop hints use the same popover"; `show_card`), under its row
## in place of the tooltip's line: a staff's base stats compared with what it would replace, its
## cards; anything else its icon and description; the popover names the item, so the row then says
## the verb alone ("Take", "Buy (14)"; `show_item`'s `named` false). It unrolls (`step`), the hint
## growing upward with it, its lower edge kept over the item.
## In the flat look (HUD redesign H5a, the "Rail" hint of the mockups): a glass card (`HudArt.glass`)
## with its accent stretch along its top in the tier's colour (gold for common; the whole top red while
## a take is refused, its words red too: never by colour alone, as the shake says it), a hairline
## along the popover's top, its words in the thin face (`UiText`), following the Text size.
##
##     hint.bind(input, spells)
##     hint.show_item(player, item, view)    # item -1, or an empty view: hidden
##     hint.show_note(player, NEEDS_KEY)     # words alone, no button (a shut key door, no key)

const InputManagerScript := preload("res://core/input/input_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")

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
## At a hub place (meta progression MP6, the Runekeeper's): A opens the seat's place menu ("Visit
## Runekeeper"). Shown as item PLACE (past any item's number, apart from the stone's and the stand's).
const VISIT: String = "Visit"
const PLACE: int = ARMORY + 1
## At the Magician's hat in his card trick (docs/milestones/magician.md): A opens the seat's menu of its bag's
## cards; with none there, a note. Shown as item HAT.
const GIVE: String = "Give"
const HAT_NAME: String = "a card"
const NO_CARD: String = "No card in your bag"
const HAT: int = PLACE + 1
## At a Sendoff's slingshot (kept staffs KS3): A opens the seat's menu of its staffs. Shown as item SENDOFF.
const SEND: String = "Send home"
const SENDOFF_NAME: String = "a staff"
const SENDOFF: int = HAT + 1
## At the hub's rack with no staff on it (kept staffs KS4).
const RACK_EMPTY: String = "Staffs you send home hang here"
## The item number a note is shown as (it names no item: A does nothing for it; never a real
## item's, so no other hint stacks with it).
const NOTE: int = -2
## The button that takes it (A; F or Enter on the keyboard, never Space, which casts).
const ACTION: StringName = &"take"
## The button that steps the hand a staff's card is compared with (X), and the one that steps what A
## does at an altar (Y; R on the keyboard).
const COMPARE_ACTION: StringName = &"alternate"
const NEXT_ACTION: StringName = &"extra"
## The tooltip line's role in the thin face.
const ROLE: UiText.Role = UiText.Role.BODY
const PAD: float = 4.0
const GAP: float = 3.0
## A card's icon in the tooltip's row, and the gap between two.
const ICON: float = 8.0
const ICON_GAP: float = 1.0
## How far over the item's place the hint's lower edge sits, in screen pixels.
const LIFT: float = 22.0
## The popover's width, and its width in a quarter of a split screen (`set_compact`).
const CARD_WIDTH: float = 150.0
const CARD_WIDTH_COMPACT: float = 118.0
## A refused take: how long it shakes, how far and how fast.
const SHAKE_TIME: float = 0.4
const SHAKE_PIXELS: float = 3.0
const SHAKE_RATE: float = 40.0
## Its glass's opacity, and its accent's colour for a common item (the menus' gold).
const GLASS: float = HudArt.GLASS_MENU
const EDGE: Color = HudArt.GOLD
const REFUSED: Color = Color(0.9, 0.25, 0.22, 1.0)
## The hairline between its row and its popover.
const HAIRLINE: Color = HudArt.EDGE_SIDE
const TEXT: Color = HudArt.TEXT
const DIM: Color = HudArt.TEXT_MUTED

var _input: InputManagerScript = null
var _spells: SpellsScript = null
## Its row of what the buttons do.
var _row: ActionRowScript = null
## The popover under its row, inline (shown by `show_card`), and the width it was last given (`set_compact`).
var _card: PopoverScript = null
var _card_width: float = CARD_WIDTH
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
## True once the text size changed: laid out again at its next step.
var _stale: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_row = ActionRowScript.new()
	_row.name = "Actions"
	_row.position = Vector2(PAD, PAD)
	add_child(_row)
	_card = PopoverScript.new()
	_card.name = "Card"
	_card.inline = true
	# The rule over it spans the hint's whole box (`_draw`), not just the popover's width.
	_card.own_rule = false
	_card.fit_width(_card_width)
	add_child(_card)


## Use this input manager (for the glyph) and Spells (the cards' icons); null: the autoloads.
func bind(input: InputManagerScript, spells: SpellsScript) -> void:
	_input = input
	_spells = spells
	_row.bind(input)
	_card.bind(input)


## Show `view` (the item `item`) for `player`; item -1 or an empty view hides it. `verb` is what A
## does (VERB, or BUY for a shop's item, whose view's `price` follows; empty: the name alone, a shop's
## reroll sign's "Reroll shop"). `named`: the item's name follows the verb (false while its card,
## which names it, shows: "Take", "Buy (14)"). `more`: the row's entries after A's (`compare_entry`,
## `next_entry`).
func show_item(player: int, item: int, view: Dictionary, verb: String = VERB, more: Array[Dictionary] = [], named: bool = true) -> void:
	var was_item: int = _item
	var was_shown: bool = _item >= 0 or _note
	_player = player
	_item = item if not view.is_empty() else -1
	_view = view if _item >= 0 else {}
	_shake_left = 0.0
	_row.refused = false
	_note = false
	if _item != was_item:
		# Another item (or none): its popover, if any, comes with its own show_card.
		_card.reset()
	visible = _item >= 0
	if not visible:
		_row.show_entries(player, [], false)
		return
	var shown_name: String = String(view.get("name", "")) if named or verb == "" else ""
	_price = " (%d)" % int(view["price"]) if view.has("price") else ""
	# With no name the price follows the verb in its colour; else the name's, in the tier's.
	_lead = verb + _price if shown_name == "" else ("" if verb == "" else verb + " ")
	var named_words: String = shown_name + _price if shown_name != "" else ""
	_title = _lead + named_words
	_name_tint = name_tint_of(view)
	_edge = edge_of(view)
	var entries: Array[Dictionary] = [ActionRowScript.entry(ACTION, _lead, ActionRowScript.Icon.NONE, &"", named_words, _name_tint)]
	entries.append_array(more)
	_row.show_entries(player, entries, was_shown)
	_line = tooltip_line(view)
	_icons.clear()
	for id: Variant in view.get("cards", []):
		if StringName(id) != &"" and _spells != null:
			_icons.append(_spells.component_icon_for(StringName(id), ICON))
	_lay_out()
	queue_redraw()


## The row's entry for X over a staff: the switch icon, then the glyph of the hand compared now
## (`hand` 0 to 3: RB, RT, LB, LT, the staffs' cast buttons).
static func compare_entry(hand: int) -> Dictionary:
	return ActionRowScript.entry(COMPARE_ACTION, "", ActionRowScript.Icon.SWITCH, ItemCardDataScript.hand_action(hand))


## The row's entry for Y at an altar with more than one action: the next icon (Y steps what A does).
static func next_entry() -> Dictionary:
	return ActionRowScript.entry(NEXT_ACTION, "", ActionRowScript.Icon.NEXT)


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
	var was_shown: bool = visible and (_item >= 0 or _note)
	visible = true
	_row.refused = false
	_row.show_entries(player, [ActionRowScript.entry(&"", words)], was_shown)
	_title = words
	_price = ""
	_lead = ""
	_name_tint = TEXT
	_line = ""
	_icons.clear()
	_lay_out()
	queue_redraw()


## Show the popover under its row: `subject` (`ItemCardData.subject_of`) compared with the base stats
## `against`, `words` under its name (`ItemPopoverData.of_item`); an empty subject rolls it up.
## `headless`: no name and tier of its own (at an altar, where the row names the item).
func show_card(subject: Dictionary, against: Dictionary = {}, words: String = "", headless: bool = false) -> void:
	if subject.is_empty():
		_card.hide_popover()
		return
	var data: Dictionary = ItemPopoverData.of_item(subject, against, words, _player)
	data["headless"] = headless
	_card.show_popover(data)
	_lay_out()
	queue_redraw()


## Roll its popover up (an item with nothing to show on one).
func hide_card() -> void:
	_card.hide_popover()


## Its popover (for tests).
func card() -> PopoverScript:
	return _card


## The popover narrower in a quarter of a split screen (`CARD_WIDTH_COMPACT`), else CARD_WIDTH.
func set_compact(compact: bool) -> void:
	var width: float = CARD_WIDTH_COMPACT if compact else CARD_WIDTH
	# Asked every frame: the width it was given, never the card's own (0 until it shows something).
	if _card_width != width:
		_card_width = width
		_card.fit_width(width)
		_lay_out()
		queue_redraw()


## True while it shows a note (`show_note`).
func is_note() -> bool:
	return _note


## The item shown, -1 for none.
func item() -> int:
	return _item


## The words of its A ("Take", "Take Wild star" with no card) and the tooltip's line of numbers (for tests).
func title() -> String:
	return _title


func line() -> String:
	return _line


## Its row of what the buttons do (for tests).
func row() -> ActionRowScript:
	return _row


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
	_row.refused = true
	queue_redraw()


## Put it over `point` (screen pixels: the item's place as the camera shows it now), `stack`
## hints up when several players' hints share it.
func place_over(point: Vector2, stack: int = 0) -> void:
	_placed = Vector2(roundf(point.x - size.x * 0.5), roundf(point.y - LIFT - size.y - float(stack) * (size.y + GAP)))
	position = _placed + _shake_offset()


## Real time for the shake and the popover's unroll; a frame of its row (cross-fading), its lower
## edge kept where it was.
func step(delta: float) -> void:
	if _card.is_moving() or _row.is_moving() or _stale:
		_stale = false
		var was: Vector2 = size
		_card.step(delta)
		_row.step()
		_lay_out()
		# The rule over the card fades with it.
		queue_redraw()
		if size != was:
			_placed -= Vector2(roundf((size.x - was.x) * 0.5), size.y - was.y)
			position = _placed + _shake_offset()
			queue_redraw()
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(_shake_left - delta, 0.0)
	_row.refused = _shake_left > 0.0
	position = _placed + _shake_offset()
	queue_redraw()


func _shake_offset() -> Vector2:
	if _shake_left <= 0.0:
		return Vector2.ZERO
	return Vector2(roundf(sin(_shake_left * SHAKE_RATE) * SHAKE_PIXELS * _shake_left / SHAKE_TIME), 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_stale = true


func _font() -> Font:
	return UiText.font()


## The tooltip line's height (the body role's line).
func _line_height() -> float:
	return ceilf(_font().get_height(UiText.size_of(ROLE)))


func _lay_out() -> void:
	var font: Font = _font()
	var width: float = _row.width_now()
	var height: float = ActionRowScript.height()
	if _card.visible:
		# The popover in place of the tooltip's line and icons.
		_card.position = Vector2(PAD, PAD + height + GAP)
		width = maxf(width, _card.popover_width())
		height += GAP + _card.height_now()
	elif _line != "":
		width = maxf(width, font.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(ROLE)).x)
		height += GAP + _line_height()
	if not _icons.is_empty() and not _card.visible:
		width = maxf(width, float(_icons.size()) * (ICON + ICON_GAP) - ICON_GAP)
		height += GAP + ICON
	size = Vector2(ceilf(width + PAD * 2.0), ceilf(height + PAD * 2.0))


func _draw() -> void:
	if _item < 0 and not _note:
		return
	var refused: bool = _shake_left > 0.0
	# Its glass, the accent along its top in the tier's colour (the whole top red while refused).
	var box := Rect2(Vector2.ZERO, size)
	HudArt.glass(self, box, GLASS, 0, REFUSED if refused else _edge, size.x if refused else 0.0)
	if _card.visible:
		# The hairline over the popover, across the whole box, as the popover fades.
		HudArt.hairline(self, Vector2(PAD, _card.position.y), size.x - PAD * 2.0, Color(HAIRLINE, HAIRLINE.a * _card.modulate.a))
	var font: Font = _font()
	var font_size: int = UiText.size_of(ROLE)
	var y: float = PAD + ActionRowScript.height()
	if _line != "" and not _card.visible:
		y += GAP
		draw_string(font, Vector2(PAD, y + font.get_ascent(font_size)).round(), _line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DIM)
		y += _line_height()
	if not _icons.is_empty() and not _card.visible:
		var x: float = PAD
		y += GAP
		for icon: Texture2D in _icons:
			if icon != null:
				draw_texture_rect(icon, Rect2(Vector2(x, y), Vector2(ICON, ICON)), false)
			x += ICON + ICON_GAP
