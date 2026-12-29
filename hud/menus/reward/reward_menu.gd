extends Control
## A seat's reward menu (connected biomes CB10, decisions 16 and 17; DESIGN rules 3 and 4; the cards
## by the owner's redesign of 2026-11-19): the oldest of the seat's offers not yet picked
## (`rewards_waiting_changed`), "Pick 1 of 3" over a row of cards, one a choice (`reward_card.gd`:
## its icon, its name and what it does, as the Rewards area's view says), side by side as
## `reward_layout.gd` lays them out in the room it is given (`room`: its seat's quarter of the view
## while several play, the whole view for one), so 1 to 4 or more choices stay readable in a quarter
## of the screen (past what fits, the row scrolls). Left and right move the focus along the row
## (UIFocus on its HORIZONTAL axis, so up and down and a diagonal's other half do nothing), repeating
## while held, a fresh press at an end wrapping round and a held repeat stopping there (the owner,
## 2026-12-16). The card focused is remembered per seat until the run ends (`run_started`,
## `run_ended`): it opens again on the card it closed on when it opens on the same offer (a refused
## pick, a B and a return), else on the first. `accept` on a card sends the command
## `reward_pick_requested(seat, offer, choice)` and closes it; `back` closes it with nothing sent,
## the offer left unspent. `hud/panels/panels.gd` opens it for its seat (nodes Root/Reward1 to
## Root/Reward4), never by itself (the owner, 2026-11-19: a present player's reward lies as an item
## in the room): on the seat's A at its own reward item (`reward_near_changed`; `open_menu(offer)`),
## and on the seat's A with no menu open and nothing else for A while it has an offer waiting that
## lies nowhere (one rolled while it was away: `waiting_away`, the
## unspent icon on its corner panel says so; `open_menu()`, the oldest such). It is that seat's
## alone and pauses nothing (pillar 2); the view is told as it opens and closes (`reward_menu_shown`). It closes by itself when the offer it shows is gone. A pick
## the Rewards area refuses (`reward_refused`: no room in the bag, a heal while down) opens it again
## on that offer, its title saying so. Display and intent only: what a pick gives is the Rewards
## area's, told back by `rewards_waiting_changed`. **Y** (`extra`; R on the keyboard) on it sends the command
## `reward_reroll_requested(seat, offer)` (a reward reroll spent, the owner's of 2026-11-19; on Y since
## the owner's of 2026-12-07, X being the item card's everywhere); the
## new choices (`reward_rerolled`) are turned over onto its cards, and a refusal
## (`reward_reroll_refused`: none held) shows in its title (NO_REROLL_TEXT), nothing else changing.
##
## Smooth (docs/STYLE.md): it unrolls from its top over OPEN_FRAMES frames as it opens and rolls up
## as it closes; the focused card stands up LIFT pixels, one a frame (the one left sinks back alike),
## the gold rim slides from card to card over MOVE_FRAMES frames and a scrolled row slides along;
## everything by whole pixels, one step a drawn frame (`step`, called by `panels.gd` each frame).
## A reroll rolls it up over OPEN_FRAMES frames, turns the cards over to the new
## choices there and unrolls it again, never in one jump (a reroll of another count of choices closes
## it and opens it again on the new ones).
##
## Under the row, the focused choice's popover, inline (`hud/widgets/popover.gd`; the owner's of
## 2026-12-07: stats and comparisons before an item is taken, and of 2026-12-21: "The reward menu ...
## use the same popover", base stats only): a staff's base stats compared with the staff it would
## replace (the hand it would go on, `ItemCardData.default_hand`), made by `card_data` (`panels.gd`'s;
## none, no popover); brief (its card above shows the item's icon and description). **X**
## (`alternate`) over a staff steps the hand it is compared with (`ItemCardData.next_hand`), as it does
## over the item hint's (the owner, 2026-12-07); a choice newly focused starts at its default hand.
## Room is kept for the tallest choice's popover (on any hand), so the menu's height never jumps as
## the focus moves; it eases from one choice's to the next.
##
## Its row of what the buttons do (`hud/widgets/action_row.gd`, as few words as may be): A "Take",
## over a staff's card X with the switch icon and the hand's glyph, Y the reroll icon (two arrows
## chasing round) while the seat holds a reward reroll (its currency bag, `bag_changed`; none, no Y),
## and B "Close"; it cross-fades as the
## focus moves on to a choice with other actions. It runs along the menu's bottom over a hairline, as
## every Rail menu's prompts do (the owner, 2026-12-08: "Move to the bottom").
##
## In the flat look (HUD redesign H5a, a "Rail" menu): a glass card (`HudArt.glass` at `GLASS_MENU`)
## with the seat's colour along its top and its seat mark and pips at its top left (whose it is, by its
## pips as well as its colour), the title after the mark in the thin face's sub-title role, the cards
## keeping their outlines (in their tier's colour, `reward_card.gd`), and the gold focus ring
## (`HudArt.focus_ring`) sliding from card to card and easing in and out. It follows the Text size: an
## open menu is laid out again on NOTIFICATION_THEME_CHANGED.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const LayoutScript := preload("res://hud/menus/reward/reward_layout.gd")
const CardScript := preload("res://hud/menus/reward/reward_card.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

const TITLE_TEXT: String = "Pick 1 of %d"
## Its title after a pick was refused (`reward_refused`: a full bag, a heal while down).
const REFUSED_TEXT: String = "Can't take that now"
## Its title after Y with no reward reroll held (`reward_reroll_refused`).
const NO_REROLL_TEXT: String = "No reward rerolls"
## The action row's words: A's and B's (Y's is the reroll icon; the owner, 2026-12-07).
const TAKE_WORD: String = "Take"
const CLOSE_WORD: String = "Close"
## The buttons: A picks, X steps the hand compared, Y rerolls, B closes.
const PICK_ACTION: StringName = &"accept"
const COMPARE_ACTION: StringName = &"alternate"
const REROLL_ACTION: StringName = &"extra"
const CLOSE_ACTION: StringName = &"back"
## Its title's role in the thin face.
const TITLE_ROLE: UiText.Role = UiText.Role.SUB
## The air under the title's line.
const TITLE_LEADING: float = 3.0
## The air between the row of cards and the item card under it.
const DETAIL_GAP: float = 3.0
## The air over the action row along its bottom (its hairline in the middle of it).
const ACTIONS_GAP: float = 3.0
## Frames to unroll (or roll up), to slide the rim to the next card, and to slide the row.
const OPEN_FRAMES: int = 4
## A drawn frame's seconds, for the popover's ease (this menu steps a frame at a time).
const FRAME: float = 1.0 / 60.0
const MOVE_FRAMES: int = 4
const SCROLL_FRAMES: int = 4

const OUTLINE: Color = Color("#14121f")
const ARROW: Color = Color("#d4d0e0")
const TITLE: Color = HudArt.TEXT
const HAIRLINE: Color = HudArt.EDGE_SIDE
## Where the seat's mark sits in the glass's top left, and the air between it and the title.
const MARK_AT: Vector2 = Vector2(3.0, 4.0)
const MARK_GAP: float = 4.0

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## Makes the focused choice's item card (`panels.gd`'s); null: no item card.
var card_data: ItemCardDataScript = null
## The room it lays its cards out in and is centred on (view pixels; `panels.gd` sets it before
## opening it). With no area, the viewport's.
var room: Rect2 = Rect2()

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
var _layout: LayoutScript = LayoutScript.new()
## Clips the row to the cards in view; the row holds the cards and slides inside it.
var _strip: Control = null
var _row: Control = null
var _cursor: Control = null
var _cards: Array[CardScript] = []
## The item card under the row, and what it shows of each choice (`ItemCardData.subject_of`).
var _detail: PopoverScript = null
var _subjects: Array[Dictionary] = []
## The version of the seat's hands its subjects were made at (`ItemCardData.version_of`).
var _card_seen: int = 0
## The hand X stepped the focused staff's card to (-1: its default, `ItemCardData.default_hand`).
var _hand: int = -1
## Its row of what the buttons do, along its bottom.
var _actions: ActionRowScript = null
var _title: String = ""
var _focused: int = -1
var _open: bool = false
## The seat's offers waiting, oldest first (`rewards_waiting_changed`), and the one shown (-1: none).
var _offers: Array[Dictionary] = []
var _shown: int = -1
## The menu wants to open again (a refused pick, another count of rerolled choices) on offer
## `_wanted`: the panels open it when they may.
var _wants_open: bool = false
var _wanted: int = -1
## The offer whose pick was last sent, until the Rewards area answers (it goes, or is refused): A at
## its item meanwhile opens nothing (online the answer comes a few frames later).
var _sent: int = -1
## The offer whose pick was refused, shown with REFUSED_TEXT the next time it opens (-1: none).
var _refused: int = -1
## The new choices of the offer shown, rerolled and not yet turned over onto the cards (empty: none).
var _rerolled: Array[Dictionary] = []
## Rolled up for a reroll: it unrolls again once the cards are turned over.
var _rerolling: bool = false
## Y sent and not yet answered (`reward_rerolled` or `reward_reroll_refused`): A, X and Y wait, so a
## pick never takes a choice not yet shown and a double press never spends two.
var _reroll_pending: bool = false
## The reward rerolls its seat holds (its currency bag, `bag_changed`): none, no Y in the action row.
var _rerolls: int = 0
## The offer it last closed on and the card focused then, opened on again (-1: none; the owner,
## 2026-12-16: menus remember focus per seat until the run ends).
var _remembered_offer: int = -1
var _remembered_card: int = -1
## Its whole height, and how far it has unrolled: 0 (rolled up) to OPEN_FRAMES.
var _full_height: float = 0.0
var _unrolled: int = 0
## The rim's slide: from, to and the frames taken of MOVE_FRAMES.
var _rim_from: Rect2 = Rect2()
var _rim_to: Rect2 = Rect2()
var _rim_frame: int = MOVE_FRAMES
## The row's slide (its x in the strip): from, to and the frames taken of SCROLL_FRAMES.
var _first: int = 0
var _row_from: float = 0.0
var _row_to: float = 0.0
var _row_frame: int = SCROLL_FRAMES
## The focus ring's strength (0 to 1), easing in as it opens and out as it closes, a step a frame.
var _ring: float = 0.0
## Its room is too low for all its staffs' cards say: they are `tight` (`reward_card.gd`), and the popover under them
## leaves their name out.
var _tight: bool = false
## The title's line (as tall as its face, and its air), measured as it lays out.
var _title_height: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.clip_contents = true
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	_row = Control.new()
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(_row)
	_cursor = Control.new()
	_cursor.name = "Rim"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(_draw_rim)
	_row.add_child(_cursor)
	_detail = PopoverScript.new()
	_detail.name = "Detail"
	_detail.inline = true
	add_child(_detail)
	_actions = ActionRowScript.new()
	_actions.name = "Actions"
	add_child(_actions)


## Connect to the event bus and the focus service (called once by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript) -> void:
	_events = events
	_ui_focus = ui_focus
	_actions.bind(ui_focus.input if ui_focus != null else null)
	_detail.bind(ui_focus.input if ui_focus != null else null)
	if _events != null:
		ViewLater.hear(_events.rewards_waiting_changed, _on_rewards_waiting_changed)
		ViewLater.hear(_events.reward_refused, _on_reward_refused)
		ViewLater.hear(_events.reward_rerolled, _on_reward_rerolled)
		ViewLater.hear(_events.reward_reroll_refused, _on_reward_reroll_refused)
		ViewLater.hear(_events.bag_changed, _on_bag_changed)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.focus_changed.connect(_on_focus_changed)
		_ui_focus.alternate.connect(_on_alternate)
		_ui_focus.extra.connect(_on_extra)


func is_open() -> bool:
	return _open


## How many of the seat's offers wait (the unspent count).
func waiting() -> int:
	return _offers.size()


## The offer it wants to open again on (`wants_open`).
func wanted() -> int:
	return _wanted


## How many of the seat's offers wait lying nowhere (no reward item in a room: opened from anywhere).
func waiting_away() -> int:
	var count: int = 0
	for offer: Dictionary in _offers:
		if not bool(offer.get("lying", false)):
			count += 1
	return count


## True while it wants to open again on an offer the seat still has (a refused pick, a reroll of
## another count of choices) and has not since.
func wants_open() -> bool:
	return _wants_open and _offer_of(_wanted) >= 0


## Open it for its seat (closing any other panel of theirs), laid out in `room`, on its offer number
## `offer` (its reward item's), or with -1 on its oldest offer lying nowhere. False with no such
## offer, already open, or the seat has no device.
func open_menu(offer: int = -1) -> bool:
	var at: int = _offer_of(offer) if offer >= 0 and offer != _sent else (_first_away() if offer < 0 else -1)
	if visible and not _open and at >= 0:
		# Still rolling up: it opens again once rolled up (the panels ask each frame), never by a jump.
		_wants_open = true
		_wanted = int(_offers[at].get("offer", -1))
		return false
	_wants_open = false
	if _open or _ui_focus == null or at < 0:
		return false
	_ui_focus.close(index)
	_fill(_offers[at])
	visible = true
	var controls: Array[Control] = []
	for card: CardScript in _cards:
		controls.append(card)
	if not _ui_focus.open(index, controls, UIFocusScript.Axis.HORIZONTAL):
		visible = false
		_shown = -1
		return false
	_refused = -1
	_rerolled = []
	_rerolling = false
	_reroll_pending = false
	_open = true
	_unrolled = 0
	_ring = 0.0
	_hand = -1
	_lay_out()
	var again: int = _remembered_card if _shown == _remembered_offer and _remembered_card < _cards.size() else 0
	_ui_focus.focus(index, _cards[maxi(again, 0)])
	_focused = maxi(_ui_focus.focus_index(index), 0)
	_settle()
	_show_detail()
	_tell(true)
	return true


## Close it if it is open (the offer stays unspent); it rolls up over OPEN_FRAMES frames.
func close_menu() -> bool:
	if not _open or _ui_focus == null:
		return false
	return _ui_focus.close(index)


## One frame of its looks: unrolling or rolling up, the cards standing up or sinking, the rim and
## the row sliding (`panels.gd` calls it every frame; tests call it directly). It is laid out as it
## opens: a seat joining or leaving while it is open moves it the next time it opens.
func step() -> void:
	if not visible:
		return
	if _open and not _rerolled.is_empty():
		_rerolling = true
	var target: int = OPEN_FRAMES if _open and not _rerolling else 0
	if _unrolled != target:
		_unrolled += signi(target - _unrolled)
		_apply_height()
	if _open and _rerolling and _unrolled == 0:
		# Rolled up for a reroll: the cards turn over to the new choices, and it unrolls again.
		_turn_over()
		return
	if not _open and _unrolled == 0:
		# Rolled up (or closed before it unrolled at all): it hides.
		visible = false
		return
	for at in _cards.size():
		var card: CardScript = _cards[at]
		var lift: int = clampi(card.lift + (1 if at == _focused else -1), 0, CardScript.LIFT)
		if lift != card.lift:
			card.lift = lift
			card.queue_redraw()
	var ring_to: float = _ring_target()
	if _ring != ring_to:
		_ring = move_toward(_ring, ring_to, 1.0 / float(MOVE_FRAMES))
		_cursor.queue_redraw()
	if _rim_frame < MOVE_FRAMES:
		_rim_frame += 1
		_cursor.queue_redraw()
	if _row_frame < SCROLL_FRAMES:
		_row_frame += 1
		_row.position.x = _row_x()
	if card_data != null and _open and card_data.version_of(index) != _card_seen:
		# The seat's staffs or hands changed while it is open: its cards' comparisons made again.
		_fill_subjects(_choices_shown())
		_show_detail()
	# A frame of the popover's own ease (this menu steps a drawn frame at a time).
	_detail.step(FRAME)
	_actions.step()


## True while any of its looks is still changing (for tests and screenshots).
func is_moving() -> bool:
	if not visible:
		return false
	if not _open or _rerolling or not _rerolled.is_empty() or _unrolled != OPEN_FRAMES or _ring != _ring_target() or _rim_frame < MOVE_FRAMES or _row_frame < SCROLL_FRAMES or _detail.is_moving() or _actions.is_moving():
		return true
	for at in _cards.size():
		if _cards[at].lift != (CardScript.LIFT if at == _focused else 0):
			return true
	return false


## The focus ring's strength it eases to: full while open and still, none while it rolls up.
func _ring_target() -> float:
	return 1.0 if _open and not _rerolling and _rerolled.is_empty() else 0.0


func _notification(what: int) -> void:
	# The text size changed: an open menu laid out again where it stands.
	if what == NOTIFICATION_THEME_CHANGED and _open and not _cards.is_empty():
		_lay_out()
		_settle()
		_show_detail()


## Its cards, in order (for tests and screenshots).
func cards() -> Array[CardScript]:
	return _cards.duplicate()


## The card focused (-1: none), and the first in view of a scrolling row.
func focused_card() -> int:
	return _focused


func first_in_view() -> int:
	return _first


## Its title as shown.
func title_text() -> String:
	return _title


## Its layout (for tests).
func layout() -> LayoutScript:
	return _layout


## The gold rim's rect now (in the row's space, for tests).
func rim_rect() -> Rect2:
	return _rim_now()


## The number of the offer it shows (-1 for none).
func shown_offer() -> int:
	return _shown


## The popover under its row (for tests and screenshots).
func detail() -> PopoverScript:
	return _detail


## Its row of what the buttons do (for tests and screenshots).
func actions() -> ActionRowScript:
	return _actions


## The hand the focused staff's card is compared with now (-1: none).
func compared_hand() -> int:
	if card_data == null or _focused < 0 or _focused >= _subjects.size():
		return -1
	return _hand_of(_subjects[_focused])


## The height it has when fully unrolled.
func full_height() -> float:
	return _full_height


## One card a choice of `offer`.
func _fill(offer: Dictionary) -> void:
	for card: CardScript in _cards:
		_row.remove_child(card)
		card.queue_free()
	_cards.clear()
	_shown = int(offer.get("offer", -1))
	var choices: Array = offer.get("choices", [])
	_title = REFUSED_TEXT if _shown == _refused else TITLE_TEXT % choices.size()
	for choice in choices.size():
		var made: CardScript = CardScript.new()
		made.name = "Choice%d" % choice
		made.show_choice(choices[choice] as Dictionary)
		_row.add_child(made)
		_cards.append(made)
	_row.move_child(_cursor, -1)
	_focused = -1
	_first = 0
	_detail.reset()
	_fill_subjects(choices)


## What the item card shows of each of `choices` (none without card data).
func _fill_subjects(choices: Array) -> void:
	_card_seen = card_data.version_of(index) if card_data != null else 0
	_subjects.clear()
	for choice: Variant in choices:
		_subjects.append(card_data.subject_of(index, choice as Dictionary) if card_data != null and choice is Dictionary else {})


## The choices its cards show now.
func _choices_shown() -> Array:
	var out: Array = []
	for card: CardScript in _cards:
		out.append(card.choice)
	return out


## The item card shows the focused choice's (compared with the hand X stepped to, else the one it
## would go on), or rolls up; the action row follows.
func _show_detail() -> void:
	_show_actions()
	if _focused < 0 or _focused >= _subjects.size() or _subjects[_focused].is_empty():
		_detail.hide_popover()
		return
	_detail.show_popover(_detail_data(_subjects[_focused], _hand_of(_subjects[_focused])))


## The popover's data for `subject` compared on `hand`: brief (its card above shows its icon,
## description and cards).
func _detail_data(subject: Dictionary, hand: int) -> Dictionary:
	var data: Dictionary = ItemPopoverData.of_item(subject, card_data.against_of(index, subject, hand) if card_data != null else {}, card_data.against_words(index, subject, hand) if card_data != null else "", index)
	data.erase("icon")
	data.erase("description")
	data.erase("strips")
	# Over it a tight card says the staff's name and tier already.
	data["headless"] = _tight and String(subject.get("kind", "")) == String(ItemKinds.STAFF)
	return data


## The hand `subject`'s card is compared with: the one X stepped to, else its default (-1: none).
func _hand_of(subject: Dictionary) -> int:
	if card_data == null or not ItemCardDataScript.compares_hands(subject):
		return -1
	return _hand if _hand >= 0 else card_data.default_hand(index, subject)


## The action row: A takes, X steps the hand over a staff's card, Y rerolls; cross-fading once open.
func _show_actions() -> void:
	var entries: Array[Dictionary] = [ActionRowScript.entry(PICK_ACTION, TAKE_WORD)]
	var subject: Dictionary = _subjects[_focused] if _focused >= 0 and _focused < _subjects.size() else {}
	var hand: int = _hand_of(subject)
	if hand >= 0:
		entries.append(ActionRowScript.entry(COMPARE_ACTION, "", ActionRowScript.Icon.SWITCH, ItemCardDataScript.hand_action(hand)))
	if _rerolls > 0:
		entries.append(ActionRowScript.entry(REROLL_ACTION, "", ActionRowScript.Icon.REROLL))
	entries.append(ActionRowScript.entry(CLOSE_ACTION, CLOSE_WORD))
	_actions.show_entries(index, entries, _open and _unrolled > 0)


## The room the action row takes along its bottom, its gap over it included.
func _actions_room() -> float:
	return ACTIONS_GAP + ActionRowScript.height()


## The room the item card takes under the row: the tallest choice's card on any hand it may be
## compared with, and the gap; none for no card.
func _detail_room() -> float:
	var tallest: float = 0.0
	for subject: Dictionary in _subjects:
		if subject.is_empty():
			continue
		if card_data == null:
			tallest = maxf(tallest, _detail.measure(_detail_data(subject, -1)))
			continue
		var hands: Array[int] = [card_data.default_hand(index, subject)]
		if ItemCardDataScript.compares_hands(subject):
			hands = [0, 1, 2, 3]
		for hand: int in hands:
			tallest = maxf(tallest, _detail.measure(_detail_data(subject, hand)))
	return DETAIL_GAP + tallest if tallest > 0.0 else 0.0


## The cards turned over to the rerolled choices (`_rerolled`), laid out again, the focus kept on
## the card it was on.
func _turn_over() -> void:
	var choices: Array[Dictionary] = _rerolled
	_rerolled = []
	_rerolling = false
	if choices.size() != _cards.size():
		# Another count of choices: closed and opened again on the new ones (from the waiting list).
		close_menu()
		_wants_open = true
		_wanted = _shown
		return
	for at in choices.size():
		_cards[at].show_choice(choices[at])
	_fill_subjects(choices)
	_hand = -1
	_title = TITLE_TEXT % choices.size()
	_lay_out()
	_settle()
	_show_detail()


## Its room moved to `next` (its seat's quarter sliding, `panels.gd`): while open it moves with it
## by as much, its cards as they are; closed, it lays out there when it next opens.
func move_room(next: Rect2) -> void:
	if visible and room.has_area():
		position += next.position - room.position
	room = next


## Lay its cards out in its room and centre it there.
func _lay_out() -> void:
	var space: Rect2 = room
	if not space.has_area():
		space = Rect2(Vector2.ZERO, PictureGrid.layout_of(get_viewport() if is_inside_tree() else null))
	# Too tall for the room: first the staffs' cards tight (the popover under them lists every number), then fewer
	# cards in view, each wider, so their words take fewer lines.
	var most: int = _cards.size()
	var card_height: float = 0.0
	var detail_room: float = 0.0
	_title_height = ceilf(UiText.font().get_height(UiText.size_of(TITLE_ROLE))) + TITLE_LEADING
	_tight = false
	while true:
		_layout.fit(_cards.size(), space.size.x, most)
		card_height = 0.0
		for card: CardScript in _cards:
			card.tight = _tight
			card_height = maxf(card_height, card.fit_width(_layout.card_width))
		_detail.fit_width(_layout.menu_width() - LayoutScript.EDGE * 2.0)
		detail_room = _detail_room()
		if LayoutScript.EDGE * 2.0 + _title_height + card_height + detail_room + _actions_room() <= space.size.y - 2.0 * LayoutScript.MARGIN:
			break
		if not _tight and card_data != null and _cards.any(func(card: CardScript) -> bool: return card.strong() != ""):
			_tight = true
			continue
		if _layout.shown <= 1 or _layout.card_width >= LayoutScript.CARD_MAX:
			break
		most = _layout.shown - 1
	for at in _cards.size():
		var card: CardScript = _cards[at]
		card.position = Vector2(float(at) * _layout.pitch(), 0.0)
		card.size = Vector2(_layout.card_width, card_height)
		card.lift = 0
	_cursor.position = Vector2.ZERO
	_cursor.size = Vector2(maxf(float(_cards.size()) * _layout.pitch(), 1.0), card_height)
	var top: float = LayoutScript.EDGE + _title_height
	_strip.position = Vector2(_layout.row_left(), top)
	_strip.size = Vector2(_layout.row_width(), card_height)
	_row.size = _cursor.size
	_detail.position = Vector2(LayoutScript.EDGE, top + card_height + DETAIL_GAP)
	var width: float = _layout.menu_width()
	_actions.position = Vector2(LayoutScript.EDGE, top + card_height + detail_room + ACTIONS_GAP)
	_full_height = top + card_height + detail_room + _actions_room() + LayoutScript.EDGE
	var at: Vector2 = (space.get_center() - Vector2(width, _full_height) * 0.5).round()
	# Kept inside its room (its top left first, should it be bigger than the room).
	at = at.min(space.end - Vector2(width, _full_height)).max(space.position)
	position = at
	size = Vector2(width, 0.0)
	_apply_height()


## Put the rim, the row and the focused card where they rest now (no slide: it is opening).
func _settle() -> void:
	_rim_to = _card_rect(maxi(_focused, 0))
	_rim_from = _rim_to
	_rim_frame = MOVE_FRAMES
	_row_to = -float(_first) * _layout.pitch()
	_row_from = _row_to
	_row_frame = SCROLL_FRAMES
	_row.position.x = _row_to
	for at in _cards.size():
		_cards[at].lift = CardScript.LIFT if at == _focused else 0
	_cursor.queue_redraw()


func _apply_height() -> void:
	size = Vector2(size.x, roundf(_full_height * float(_unrolled) / float(OPEN_FRAMES)))
	queue_redraw()


## Card `at`'s frame standing up, in the row's space.
func _card_rect(at: int) -> Rect2:
	if at < 0 or at >= _cards.size():
		return Rect2()
	var card: CardScript = _cards[at]
	return Rect2(card.position, Vector2(card.size.x, card.size.y - float(CardScript.LIFT)))


func _rim_now() -> Rect2:
	var t: float = float(_rim_frame) / float(MOVE_FRAMES)
	var at: Vector2 = _rim_from.position.lerp(_rim_to.position, t).round()
	var wide: Vector2 = _rim_from.size.lerp(_rim_to.size, t).round()
	return Rect2(at, wide)


func _row_x() -> float:
	return roundf(lerpf(_row_from, _row_to, float(_row_frame) / float(SCROLL_FRAMES)))


func _focus_on(at: int) -> void:
	if at == _focused:
		return
	var was: int = _focused
	_focused = at
	# A choice newly focused is compared with its own default hand.
	_hand = -1
	_show_detail()
	if was < 0 or not _open:
		_settle()
		return
	_rim_from = _rim_now()
	_rim_to = _card_rect(at)
	_rim_frame = 0
	var first: int = _layout.first_for(at, _first)
	if first != _first:
		_first = first
		_row_from = _row.position.x
		_row_to = -float(_first) * _layout.pitch()
		_row_frame = 0
	_cursor.queue_redraw()


## Where its title starts: after the seat's mark and its pips.
func _title_x() -> float:
	var seat: int = index % HudArt.PLAYERS.size()
	return MARK_AT.x + HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * float(seat) + HudArt.PIP + MARK_GAP


func _draw() -> void:
	# The glass with the seat's colour along its top and its mark at the top left, a hairline over the
	# action row along its bottom, the title after the mark; the cards keep their own outlines.
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(size.x, _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, MARK_AT, Vector2.ONE, seat, ramp[HudArt.LIGHT])
	HudArt.hairline(self, Vector2(LayoutScript.EDGE, _actions.position.y - floorf(ACTIONS_GAP * 0.5) - HudArt.A), size.x - LayoutScript.EDGE * 2.0, HAIRLINE)
	var font: Font = UiText.font()
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var x: float = _title_x()
	var baseline: Vector2 = Vector2(x, LayoutScript.EDGE + floorf((_title_height - TITLE_LEADING - font.get_height(title_size)) * 0.5) + font.get_ascent(title_size)).round()
	draw_string(font, baseline, _title, HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - x - LayoutScript.EDGE, 1.0), title_size, TITLE)
	if _layout.scrolls:
		var middle: float = _strip.position.y + floorf(_strip.size.y * 0.5)
		_draw_arrow(Vector2(LayoutScript.EDGE + 1.0, middle), -1)
		_draw_arrow(Vector2(size.x - LayoutScript.EDGE - 2.0, middle), 1)


## A small arrow, 3 px deep, its point at `tip` toward `way` (-1 left, 1 right), in an outline one
## art pixel wide, as it sits on the game.
func _draw_arrow(tip: Vector2, way: int) -> void:
	for depth in 3:
		var back: float = tip.x - float(way * depth)
		draw_rect(Rect2(Vector2(back, tip.y - float(depth)), Vector2(1.0, float(depth * 2 + 1))).grow(HudArt.A), OUTLINE)
	for depth in 3:
		var column: float = tip.x - float(way * depth)
		draw_rect(Rect2(Vector2(column, tip.y - float(depth)), Vector2(1.0, float(depth * 2 + 1))), ARROW)


func _draw_rim() -> void:
	if _focused < 0:
		return
	# On the card's outermost art pixel: the strip clips anything past the card.
	HudArt.focus_ring(_cursor, _rim_now().grow(-HudArt.A), _ring)


func _on_rewards_waiting_changed(player: int, offers: Array[Dictionary]) -> void:
	if player != index:
		return
	_offers = offers.duplicate()
	if _offer_of(_sent) < 0:
		_sent = -1
	if _offers.is_empty():
		_wants_open = false
	if _open and _offer_of(_shown) < 0:
		# The offer it showed was picked or went (a run's start): the menu goes with it.
		close_menu()


## Where offer number `offer` is among the seat's waiting offers (-1: not there).
func _offer_of(offer: int) -> int:
	for at in _offers.size():
		if int(_offers[at].get("offer", -1)) == offer:
			return at
	return -1


## Where the seat's oldest offer lying nowhere is among its waiting offers (-1: none).
func _first_away() -> int:
	for at in _offers.size():
		if not bool(_offers[at].get("lying", false)):
			return at
	return -1


func _on_reward_refused(player: int, offer: int) -> void:
	if player == index:
		_refused = offer
		_wants_open = true
		_wanted = offer
		_sent = -1


func _on_reward_rerolled(player: int, offer: int, choices: Array[Dictionary]) -> void:
	if player == index and _open and offer == _shown:
		_rerolled = choices.duplicate()
		_reroll_pending = false


func _on_reward_reroll_refused(player: int, offer: int) -> void:
	if player == index and _open and offer == _shown:
		_reroll_pending = false
		_title = NO_REROLL_TEXT
		queue_redraw()


## X: over a staff's card, the next hand it is compared with (the class doc).
func _on_alternate(player: int, _control: Control) -> void:
	if player != index or not _open or _busy() or _focused < 0 or _focused >= _subjects.size():
		return
	var hand: int = _hand_of(_subjects[_focused])
	if hand < 0:
		return
	_hand = ItemCardDataScript.next_hand(hand)
	_show_detail()


## Y: spend a reward reroll on the offer shown (the class doc).
func _on_extra(player: int, _control: Control) -> void:
	if player != index or not _open or _busy() or _events == null:
		return
	_reroll_pending = true
	UiSounds.send(_events, UiSounds.CHOOSE)
	_events.reward_reroll_requested.emit(index, _shown)


## True while a reroll is asked, or its cards still turn over: A, X and Y wait.
func _busy() -> bool:
	return _reroll_pending or _rerolling or not _rerolled.is_empty()


## The seat's currency bag changed: the reward rerolls it holds (Y shows only while it holds one).
func _on_bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, _capacity: int, _levels: PackedInt32Array) -> void:
	if player != index or bag != ItemKinds.bag_of(ItemKinds.COIN):
		return
	var at: int = ids.find(RerollBase.REWARD)
	var held: int = counts[at] if at >= 0 and at < counts.size() else 0
	if held == _rerolls:
		return
	_rerolls = held
	if _open:
		_show_actions()


## A run's start or end: the card it remembers is forgotten (the owner, 2026-12-16).
func _on_run_started(_players: int) -> void:
	_forget()


func _on_run_ended(_victory: bool) -> void:
	_forget()


func _forget() -> void:
	_remembered_offer = -1
	_remembered_card = -1


## The number of reward rerolls it knows its seat holds (for tests).
func rerolls() -> int:
	return _rerolls


func _on_closed(player: int) -> void:
	if player != index or not _open:
		return
	_remembered_offer = _shown
	_remembered_card = _focused
	_tell(false)
	# It rolls up (`step`) and hides once rolled up; nothing in it can be focused meanwhile.
	_open = false
	_shown = -1


## The view is told its offer's menu opened or closed (the chest it lies in opens with it).
func _tell(open: bool) -> void:
	if _events != null:
		_events.reward_menu_shown.emit(index, _shown, open)


func _on_focus_changed(player: int, control: Control) -> void:
	if player == index and _open:
		_focus_on(_cards.find(control as CardScript))


func _on_activated(player: int, control: Control) -> void:
	if player != index or not _open:
		return
	var choice: int = _cards.find(control as CardScript)
	if choice < 0 or _busy():
		return
	UiSounds.send(_events, UiSounds.CHOOSE)
	if _events != null:
		_sent = _shown
		_events.reward_pick_requested.emit(index, _shown, choice)
	close_menu()


func _on_cancelled(player: int) -> void:
	if player == index and _open:
		close_menu()
