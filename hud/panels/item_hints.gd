extends Control
## Every player's item hint (items I6; one `hud/widgets/item_hint.gd` a player, node Root/ItemHints,
## made by `panels.gd`): it hears which item is in reach of each player's driven body
## (`item_near_changed`) and a refused take (`item_refused`), and each frame puts each hint over its
## item as the camera shows it now, those of players sharing an item stacked. A player's hint hides
## while that player has a menu open (`step`'s `menus`). `item_of(player)` is the item A would take
## (the panels send `item_take_requested`). A shop's item in reach (`shelf_near_changed`, connected
## biomes CB11's follow-up) is shown the same way, "Buy" and its price, when no ground item is in
## reach; `shelf_of(player)` is the one A would buy (`shelf_buy_requested`), and a refused buy
## (`shelf_refused`) shakes it. A seat whose body stands at a shut key door with no key of its own
## (`key_needed_shown`, the owner's of 2026-11-19) is shown "Needs a key" over the door, words alone,
## when neither is in reach.
## A shop's reroll sign in reach comes as a shop item (its view's kind `SHELF_SIGN`): "Reroll shop"
## and its price, A buying the reroll. A seat's own reward item in reach (`reward_near_changed`, the
## owner's of 2026-11-19) is shown "Open reward" when no ground or shop item is; `reward_of(player)`
## is the offer A opens (the panels open its reward menu).
## At an altar (docs/milestones/run-loop.md, RL4; its view's `altar`, `altar_title` and `more`) the hint
## has a list of what A may do there: buy the item (none at a spot standing empty), then each of the
## view's `more` (a reward reroll of the altar, a sale of each card held). Y (`extra`; R on the
## keyboard; the panels call `step_action`) steps to the next, the hint showing what A does now and
## the Y glyph with the next icon beside it; `shelf_action(player)` is what A does (the panels send `shelf_buy_requested`,
## `altar_reroll_requested` or `card_sell_requested`). A refused sale or reroll
## (`card_sell_refused`, `altar_reroll_refused`) shakes it.
## At a Spellmerger's stone (`merger_near_changed`, run loop RL6b) the hint says "Merge cards", when no
## ground, shop or reward item is in reach, or with nothing to merge a note ("Two copies merge here");
## `merger_of(player)` is true while A there opens the seat's merge menu (the panels open it).
## At one of the hub's Armory stands (`armory_near_changed`, run loop RL8) the hint says "Take" and the
## build's name, its play word under it, when nothing above is in reach; once that build is the seat's
## pick (`starter_picked`) a note says so ("Brawler picked"). `armory_of(player)` is the build A takes
## (the panels send `starter_pick_requested`).
## At a hub place (`place_near_changed`, meta progression MP6: the Runekeeper) the hint says "Visit"
## and the place's name, when nothing above is in reach (an Armory stand comes first, but for the stand
## of the seat's own pick, which keeps the Armory's place: there A visits it, meta progression MP11);
## `place_of(player)` is the place A opens the seat's menu of (the panels open it).
## Over a ground item, and a shop's or altar's item to buy, the hint shows the item card (the owner,
## 2026-12-07: stats and comparisons before an item is taken; `item_card_data.gd` makes it from the
## view and the seat's hands, `card_data`, set by `panels.gd`): a staff compared with the hand it would
## go on, and X steps the hand compared with (`cycle`; the owner, 2026-12-07: X does that wherever the
## card shows, an altar's item too), the row showing X, the switch icon and the hand's glyph
## (`ItemHint.compare_entry`); the row then says the verb alone, the card naming the item. The card is
## made again when the seat's staffs or hands change. In a split screen the card is the narrower one
## (`ItemHint.set_compact`).
## Display only: it reads no input.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const MapCoversScript := preload("res://hud/panels/map_covers.gd")

const PLAYER_COUNT: int = 4
## An altar's actions (`shelf_action`'s `what`): buying the item; the others are Rewards' `more` kinds.
const BUY_ACTION: StringName = &"buy"
const REROLL_ACTION: StringName = &"reroll"
const SELL_ACTION: StringName = &"sell"
## The view kind of an altar spot standing empty (Rewards' ALTAR_KIND).
const ALTAR_KIND: StringName = &"altar"
## The words of an altar's other actions.
const REROLL_VERB: String = "Reroll"
const REROLLS_LEFT: String = "%d reward rerolls left"
const SELL_VERB: String = "Sell"
const SELL_LINE: String = "Sell one of your cards for coins"

var _hints: Array[ItemHintScript] = []
## Fades the hints a teammate's open map covers (`panels.gd`'s; null: none are).
var covers: MapCoversScript = null
## What the item cards show (`panels.gd`'s; null: no cards, the tooltip's line as before).
var card_data: ItemCardDataScript = null
## By player: the hand its card compares a staff with (-1: `ItemCardData.default_hand`), what its
## card shows (empty: none), and the version of the seat's hands it was made at.
var _hand: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _subjects: Array[Dictionary] = [{}, {}, {}, {}]
var _card_seen: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By player: where its shown item lies (room pixels).
var _at: PackedVector2Array = PackedVector2Array()
## By player: the ground item in reach and the shop item in reach (-1: none), each with its place and view.
var _ground: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _ground_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ground_view: Array[Dictionary] = [{}, {}, {}, {}]
var _shelf: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _shelf_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _shelf_view: Array[Dictionary] = [{}, {}, {}, {}]
## By player: which of the altar's actions A does now (`_options`' index; 0 the first), and that
## action's `what` and `id`, so the choice stays on it as the list changes (a sale, another spot of the
## same altar); a choice no longer there goes to the one now in its place.
var _choice: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _choice_key: Array[String] = ["", "", "", ""]
## By player: its own reward item in reach (its offer, -1: none) and where it lies.
var _reward: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _reward_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## By player: whether its body is at a Spellmerger's stone, what it may merge there (how many pairs)
## and the stone's place.
var _merger: Array[bool] = [false, false, false, false]
var _merger_pairs: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _merger_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## By player: whether its body is at the Magician's hat with its turn to have, how many cards it may give and
## where it stands.
var _hat: Array[bool] = [false, false, false, false]
var _hat_cards: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _hat_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## By player: whether its body is at a Sendoff's slingshot with a staff to send, and the slingshot's place.
var _sendoff: Array[bool] = [false, false, false, false]
var _sendoff_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## By player: true while its body is at a shut key door with no key, and the door's mouth.
var _needs_key: Array[bool] = [false, false, false, false]
## By player: the build of the Armory stand its body is at (`&""`: none), the stand's place, and the
## build it picked.
var _armory: Array[StringName] = [&"", &"", &"", &""]
var _armory_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _picked: Array[StringName] = [&"", &"", &"", &""]
## By player: the hub place its wizard stands at (`&""`: none) and where its hint sits.
var _place: Array[StringName] = [&"", &"", &"", &""]
var _place_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## Finds a build's name and play word by its id (the HUD's: the registry's `get_resource`); unset,
## the hint shows the id.
var registry: Node = null
## Whether a staff hangs on the hub's rack (kept staffs KS4).
var _rack_hung: bool = false
var _door_at: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at.resize(PLAYER_COUNT)
	for player in PLAYER_COUNT:
		var hint := ItemHintScript.new()
		hint.name = "ItemHint%d" % (player + 1)
		add_child(hint)
		_hints.append(hint)


func bind(events: EventsScript, input: InputManagerScript, spells: SpellsScript) -> void:
	for hint in _hints:
		hint.bind(input, spells)
	if events != null:
		ViewLater.hear(events.item_near_changed, _on_item_near_changed)
		ViewLater.hear(events.item_refused, _on_item_refused)
		ViewLater.hear(events.shelf_near_changed, _on_shelf_near_changed)
		ViewLater.hear(events.shelf_refused, _on_shelf_refused)
		ViewLater.hear(events.reward_near_changed, _on_reward_near_changed)
		ViewLater.hear(events.key_needed_shown, _on_key_needed_shown)
		ViewLater.hear(events.merger_near_changed, _on_merger_near_changed)
		ViewLater.hear(events.card_hat_near_changed, _on_card_hat_near_changed)
		ViewLater.hear(events.sendoff_near_changed, _on_sendoff_near_changed)
		ViewLater.hear(events.card_sell_refused, _on_altar_refused)
		ViewLater.hear(events.altar_reroll_refused, _on_altar_refused)
		ViewLater.hear(events.armory_near_changed, _on_armory_near_changed)
		ViewLater.hear(events.starter_picked, _on_starter_picked)
		ViewLater.hear(events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(events.rack_told, _on_rack_told)


## The item `player`'s A takes now (shown, and no menu of theirs open), -1 for none.
func item_of(player: int) -> int:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _ground[player] < 0:
		return -1
	return _hints[player].item()


## The shop item `player`'s A buys now (shown, no ground item in reach and no menu open), -1 for none.
func shelf_of(player: int) -> int:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _ground[player] >= 0 or _shelf[player] < 0:
		return -1
	return _hints[player].item()


## What `player`'s A does at the shop thing shown (`shelf_of` it): `what` BUY_ACTION (the item `item`),
## or one of the view's `more` (`Rewards.MORE_REROLL` with the altar's `altar`, `Rewards.MORE_SELL`
## with the card's `id` and `level`); empty for none.
func shelf_action(player: int) -> Dictionary:
	if shelf_of(player) < 0:
		return {}
	var options: Array[Dictionary] = _options(player)
	if options.is_empty():
		return {}
	var action: Dictionary = options[clampi(_choice[player], 0, options.size() - 1)].duplicate()
	action["item"] = _shelf[player]
	action["altar"] = int(_shelf_view[player].get("altar", -1))
	return action


## True when Y at the shop thing `player`'s hint shows steps A's action there (an altar of more than
## one action): on a pad the map's button is Y too, so a tap of it there opens no large map.
func steps_action(player: int) -> bool:
	return player >= 0 and player < PLAYER_COUNT and shelf_of(player) >= 0 and _options(player).size() >= 2


## Y at an altar: A's next action there (back to the first after the last). False, nothing done, with
## no altar of more than one action shown.
func step_action(player: int) -> bool:
	if player < 0 or player >= PLAYER_COUNT or shelf_of(player) < 0:
		return false
	var options: Array[Dictionary] = _options(player)
	if options.size() < 2:
		return false
	_choice[player] = (_choice[player] + 1) % options.size()
	_choice_key[player] = _key_of(options[_choice[player]])
	_show(player)
	return true


## X over a staff's card (a ground item's, a shop's or an altar's to buy): the next hand its card
## compares with (`ItemCardData.next_hand`). False, nothing done, with no staff's card shown.
func cycle(player: int) -> bool:
	if player < 0 or player >= PLAYER_COUNT:
		return false
	if not _hints[player].visible or card_data == null or not ItemCardDataScript.compares_hands(_subjects[player]):
		return false
	_hand[player] = ItemCardDataScript.next_hand(_hand_of(player, _subjects[player]))
	_show(player)
	return true


## The hand `player`'s card compares with now (-1 for none).
func compared_hand(player: int) -> int:
	if player < 0 or player >= PLAYER_COUNT or card_data == null:
		return -1
	return _hand_of(player, _subjects[player])


## The reward offer whose item `player`'s A opens now (shown, no ground or shop item in reach and no
## menu open), -1 for none.
func reward_of(player: int) -> int:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _ground[player] >= 0 or _shelf[player] >= 0 or _reward[player] < 0:
		return -1
	return _reward[player]


## True while `player`'s A opens its merge menu at a Spellmerger's stone (shown with a pair to merge,
## no ground, shop or reward item in reach and no menu open).
func merger_of(player: int) -> bool:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _ground[player] >= 0 or _shelf[player] >= 0 or _reward[player] >= 0:
		return false
	return _merger[player] and _merger_pairs[player] > 0


## True while `player`'s A opens its menu at the Magician's hat (shown with a card to give, nothing else in reach
## and no menu open).
func card_hat_of(player: int) -> bool:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _hints[player].item() != ItemHintScript.HAT:
		return false
	return _hat[player] and _hat_cards[player] > 0


## True while `player`'s A opens its menu at a Sendoff's slingshot (shown with a staff to send, nothing else in reach
## and no menu open).
func sendoff_of(player: int) -> bool:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _hints[player].item() != ItemHintScript.SENDOFF:
		return false
	return _sendoff[player]


## The starter build `player`'s A takes now at an Armory stand (shown, not yet its pick, nothing else in
## reach and no menu open), `&""` for none.
func armory_of(player: int) -> StringName:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _hints[player].item() != ItemHintScript.ARMORY:
		return &""
	return _armory[player]


## The hub place whose menu `player`'s A opens now (shown, nothing else in reach and no menu open),
## `&""` for none.
func place_of(player: int) -> StringName:
	if player < 0 or player >= PLAYER_COUNT or not _hints[player].visible or _hints[player].item() != ItemHintScript.PLACE:
		return &""
	return _place[player]


## A place's name for people: its id in words ("Runekeeper").
static func place_name(place: StringName) -> String:
	return String(place).capitalize()


## Player `player`'s hint (for tests).
func hint_of(player: int) -> ItemHintScript:
	return _hints[player]


## Every hint hidden (a run ended).
func clear() -> void:
	for player in PLAYER_COUNT:
		_ground[player] = -1
		_shelf[player] = -1
		_reward[player] = -1
		_merger[player] = false
		_hat[player] = false
		_sendoff[player] = false
		_armory[player] = &""
		_place[player] = &""
		_needs_key[player] = false
		_hand[player] = -1
		_subjects[player] = {}
		_hints[player].show_item(player, -1, {})


## A frame: `menus` holds, by player, whether they have a menu open; `to_screen` turns room pixels
## into this layer's (the camera now). While the screen is split (`views`, connected biomes CB6)
## each player's hint is put where that player's own view shows the item instead (another
## machine's player's, where any view shows it) (`layer` turns the
## screen's pixels into this layer's), and hides while the item is outside that view's cell. Real
## time for the shakes.
func step(delta: float, menus: Array[bool], to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	var split: bool = views != null and views.is_split()
	for player in PLAYER_COUNT:
		var hint: ItemHintScript = _hints[player]
		if card_data != null and card_data.version_of(player) != _card_seen[player]:
			# The seat's staffs or hands changed: its card made again.
			_card_seen[player] = card_data.version_of(player)
			if not _subjects[player].is_empty():
				_show(player)
		hint.set_compact(split)
		hint.visible = (hint.item() >= 0 or hint.is_note()) and not menus[player]
		if not hint.visible:
			continue
		var place: Vector2 = to_screen * _at[player]
		if split:
			# The player's own view; a player of another machine's, the view that shows the item.
			var view: int = views.view_of_seat(player)
			if view < 0:
				view = views.view_showing(_at[player])
			var on_screen: Vector2 = views.to_screen[view] * _at[player] if view >= 0 else Vector2.INF
			hint.visible = view >= 0 and views.cell_holds(view, on_screen, 0.0)
			if not hint.visible:
				continue
			place = layer * on_screen
		var below: int = 0
		for other in player:
			if _hints[other].visible and _hints[other].item() == hint.item() and _at[other] == _at[player]:
				below += 1
		hint.place_over(place, below)
		hint.step(delta)
		if covers != null:
			hint.modulate.a = covers.seen(hint)


func _on_item_near_changed(player: int, item: int, at: Vector2, view: Dictionary) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	if item != _ground[player]:
		_hand[player] = -1
	_ground[player] = item if not view.is_empty() else -1
	_ground_at[player] = at
	_ground_view[player] = view
	_show(player)


func _on_shelf_near_changed(player: int, item: int, at: Vector2, view: Dictionary) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	var was: int = int(_shelf_view[player].get("altar", -1)) if _shelf[player] >= 0 else -1
	if item != _shelf[player]:
		_hand[player] = -1
	_shelf[player] = item if not view.is_empty() else -1
	_shelf_at[player] = at
	_shelf_view[player] = view
	if _shelf[player] < 0 or int(view.get("altar", -1)) != was or was < 0:
		# Another altar (or none): its first action.
		_choice[player] = 0
		_choice_key[player] = ""
	if _ground[player] < 0:
		# A ground item shown stays as it is (its refused shake too).
		_show(player)


func _on_reward_near_changed(player: int, offer: int, at: Vector2) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_reward[player] = offer
	_reward_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0:
		_show(player)


func _on_merger_near_changed(player: int, near: bool, at: Vector2, pairs: Array[Dictionary]) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_merger[player] = near
	_merger_pairs[player] = pairs.size()
	_merger_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0:
		_show(player)


func _on_card_hat_near_changed(player: int, near: bool, at: Vector2, cards: Array[Dictionary]) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_hat[player] = near
	_hat_cards[player] = cards.size()
	_hat_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0 and not _merger[player]:
		_show(player)


func _on_sendoff_near_changed(player: int, near: bool, at: Vector2, staffs: Array[Dictionary], _rack: Array[Dictionary]) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	# Nothing to say of one it has sent its staff from: no hint lies over the staff flying off.
	_sendoff[player] = near and not staffs.is_empty()
	_sendoff_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0 and not _merger[player] and not _hat[player]:
		_show(player)


## Whether `player`'s body stands at a room's own thing with a menu: a Spellmerger's stone, the hat or a slingshot.
func _at_stone(player: int) -> bool:
	return _merger[player] or _hat[player] or _sendoff[player]


func _on_armory_near_changed(player: int, build: StringName, at: Vector2) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_armory[player] = build
	_armory_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0 and not _at_stone(player):
		_show(player)


func _on_place_near_changed(player: int, place: StringName, at: Vector2) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_place[player] = place
	_place_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0 and not _at_stone(player):
		_show(player)


func _on_rack_told(_stands: bool, _at_place: Vector2, staffs: Array[KeptStaff], _takes: PackedInt32Array) -> void:
	if _rack_hung == staffs.is_empty():
		_rack_hung = not staffs.is_empty()
		for player in PLAYER_COUNT:
			if _place[player] == PropBase.PLACE_STAFF_RACK:
				_on_place_near_changed(player, _place[player], _place_at[player])


func _on_starter_picked(player: int, build: StringName) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_picked[player] = build
	if _armory[player] != &"" and _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0 and not _at_stone(player):
		_show(player)


func _on_key_needed_shown(player: int, at: Vector2, needed: bool) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_needs_key[player] = needed
	_door_at[player] = at
	if _ground[player] < 0 and _shelf[player] < 0 and _reward[player] < 0:
		_show(player)


## Player `player`'s hint shows its ground item in reach, else its shop item (or reroll sign), else
## its own reward item, else a Spellmerger's stone, else the Magician's hat, else a Sendoff's slingshot, else a shut key door's "Needs a key", else
## nothing.
func _show(player: int) -> void:
	_subjects[player] = {}
	if _ground[player] >= 0:
		_at[player] = _ground_at[player]
		var subject: Dictionary = _subject_of(player, _ground_view[player])
		_hints[player].show_item(player, _ground[player], _ground_view[player], ItemHintScript.VERB, _compare_more(player, subject), subject.is_empty())
		_put_card(player, subject)
	elif _shelf[player] >= 0:
		_at[player] = _shelf_at[player]
		_show_shelf(player)
	elif _reward[player] >= 0:
		_at[player] = _reward_at[player]
		_hints[player].show_item(player, _reward[player], {"name": ItemHintScript.REWARD_NAME}, ItemHintScript.OPEN)
	elif _merger[player]:
		_at[player] = _merger_at[player]
		if _merger_pairs[player] > 0:
			_hints[player].show_item(player, ItemHintScript.MERGER, {"name": ItemHintScript.MERGER_NAME}, ItemHintScript.MERGE)
		else:
			_hints[player].show_note(player, ItemHintScript.NOTHING_TO_MERGE)
	elif _hat[player]:
		_at[player] = _hat_at[player]
		if _hat_cards[player] > 0:
			_hints[player].show_item(player, ItemHintScript.HAT, {"name": ItemHintScript.HAT_NAME}, ItemHintScript.GIVE)
		else:
			_hints[player].show_note(player, ItemHintScript.NO_CARD)
	elif _sendoff[player]:
		_at[player] = _sendoff_at[player]
		_hints[player].show_item(player, ItemHintScript.SENDOFF, {"name": ItemHintScript.SENDOFF_NAME}, ItemHintScript.SEND)
	elif _armory[player] != &"" and not (_picked[player] == _armory[player] and _place[player] != &""):
		_at[player] = _armory_at[player]
		_show_armory(player)
	elif _place[player] == PropBase.PLACE_STAFF_RACK and not _rack_hung:
		_at[player] = _place_at[player]
		_hints[player].show_note(player, ItemHintScript.RACK_EMPTY)
	elif _place[player] != &"":
		_at[player] = _place_at[player]
		_hints[player].show_item(player, ItemHintScript.PLACE, {"name": place_name(_place[player])}, ItemHintScript.VISIT)
	elif _needs_key[player]:
		_at[player] = _door_at[player]
		_hints[player].show_note(player, ItemHintScript.NEEDS_KEY)
	else:
		_hints[player].show_item(player, -1, {})
	if _subjects[player].is_empty():
		_hints[player].hide_card()


## Player `player`'s Armory stand: "Take" its build, its play word under it; a note once it is the pick.
func _show_armory(player: int) -> void:
	var build_id: StringName = _armory[player]
	var build: StarterBuild = registry.call(&"get_resource", StarterBuild.FOLDER, build_id) as StarterBuild if registry != null else null
	var build_name: String = build.shown_name() if build != null else String(build_id)
	if _picked[player] == build_id:
		_hints[player].show_note(player, ItemHintScript.BUILD_PICKED % build_name)
		return
	_hints[player].show_item(player, ItemHintScript.ARMORY, {"name": build_name, "line": build.play_word if build != null else ""}, ItemHintScript.TAKE_BUILD)


## Player `player`'s shop thing: a sign's "Reroll shop"; an altar's action A does now (`_options`),
## the altar's title under it, X's compare over a staff's card and, with more than one action, Y's.
func _show_shelf(player: int) -> void:
	var view: Dictionary = _shelf_view[player]
	if view.get("kind", &"") == EventsScript.SHELF_SIGN:
		_hints[player].show_item(player, _shelf[player], view, "")
		return
	var options: Array[Dictionary] = _options(player)
	if options.is_empty():
		# An altar spot standing empty with nothing to do there: its title alone.
		_hints[player].show_note(player, String(view.get("name", "")))
		return
	var at: int = clampi(_choice[player], 0, options.size() - 1)
	for index in options.size():
		if _choice_key[player] != "" and _key_of(options[index]) == _choice_key[player]:
			at = index
	_choice[player] = at
	var shown: Dictionary = _option_view(view, options[at])
	# The item's card while A buys it (an altar's other actions show none).
	var subject: Dictionary = _subject_of(player, view) if StringName(options[at].get("what", &"")) == BUY_ACTION else {}
	var more: Array[Dictionary] = _compare_more(player, subject)
	if options.size() > 1:
		more.append(ItemHintScript.next_entry())
	# At an altar the comparison is on the hint's own card (the owner, 2026-12-07: "No need for the
	# extra panel below"): the row names the item, its card no name or tier of its own.
	var at_altar: bool = int(view.get("altar", -1)) >= 0
	_hints[player].show_item(player, _shelf[player], shown, String(shown.get("verb", ItemHintScript.BUY)), more, subject.is_empty() or at_altar)
	_put_card(player, subject, at_altar)


## What `player`'s card shows of the item `view` (`ItemCardData.subject_of`); empty with no card data.
func _subject_of(player: int, view: Dictionary) -> Dictionary:
	if card_data == null:
		return {}
	return card_data.subject_of(player, view)


## The hand `player`'s card compares `subject` with: the one X stepped to, else the default.
func _hand_of(player: int, subject: Dictionary) -> int:
	if card_data == null or not ItemCardDataScript.compares_hands(subject):
		return -1
	return _hand[player] if _hand[player] >= 0 else card_data.default_hand(player, subject)


## The row's entries after A's over a staff's card: X's (`ItemHint.compare_entry`, the hand compared
## now); none for anything else.
func _compare_more(player: int, subject: Dictionary) -> Array[Dictionary]:
	var more: Array[Dictionary] = []
	if card_data != null and ItemCardDataScript.compares_hands(subject):
		more.append(ItemHintScript.compare_entry(_hand_of(player, subject)))
	return more


## `player`'s hint shows `subject`'s card (compared with its hand; `headless`: no name and tier of its
## own, the row naming the item), or rolls its card up for none.
func _put_card(player: int, subject: Dictionary, headless: bool = false) -> void:
	_subjects[player] = subject
	if subject.is_empty():
		_hints[player].hide_card()
		return
	var hand: int = _hand_of(player, subject)
	_hints[player].show_card(subject, card_data.against_of(player, subject, hand), card_data.against_words(player, subject, hand), headless)


## What A may do at player `player`'s shop item or altar spot, in order: buy it (not at an altar spot
## standing empty), then each of the view's `more`.
func _options(player: int) -> Array[Dictionary]:
	var view: Dictionary = _shelf_view[player]
	var out: Array[Dictionary] = []
	if view.get("kind", &"") != ALTAR_KIND:
		out.append({"what": BUY_ACTION})
	for more: Variant in view.get("more", []):
		if more is Dictionary:
			out.append(more)
	return out


## The view the hint shows for `option` at the shop item `view`: the item's own for a buy (the altar's
## title as its line), else the action's words.
static func _option_view(view: Dictionary, option: Dictionary) -> Dictionary:
	var what: StringName = StringName(option.get("what", &""))
	if what == BUY_ACTION:
		var shown: Dictionary = view.duplicate()
		shown["line"] = String(view.get("altar_title", ""))
		return shown
	if what == REROLL_ACTION:
		return {"verb": REROLL_VERB, "name": String(view.get("altar_title", "")), "line": REROLLS_LEFT % int(option.get("count", 0))}
	return {"verb": SELL_VERB, "name": "%s +%d" % [String(option.get("name", "")), int(option.get("coins", 0))], "line": SELL_LINE}


## What names `option` whatever its place in the list: its `what` and `id`.
static func _key_of(option: Dictionary) -> String:
	return "%s|%s" % [option.get("what", &""), option.get("id", &"")]


func _on_altar_refused(player: int, _reason: StringName) -> void:
	if player >= 0 and player < PLAYER_COUNT and _ground[player] < 0 and _shelf[player] >= 0:
		_hints[player].refuse(_shelf[player])


func _on_item_refused(player: int, item: int) -> void:
	if player >= 0 and player < PLAYER_COUNT and _ground[player] >= 0:
		_hints[player].refuse(item)


func _on_shelf_refused(player: int, item: int) -> void:
	if player >= 0 and player < PLAYER_COUNT and _ground[player] < 0 and _shelf[player] >= 0:
		_hints[player].refuse(item)
