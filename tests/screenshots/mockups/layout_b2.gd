extends "res://tests/screenshots/mockups/layout_view.gd"
## MOCKUP ONLY. Layout B2, B refined (the owner, 2026-12-21: "I like B. But more refined ... You can
## move the selection around with the stick (or mouseclick / drag) ... Don't fill the whole screen for
## a single player, instead move the menu to the center of the screen for 1p. If there are multiple
## players keep it in the corners"). One spatial panel, sized to what it holds:
##
## - **What is worn** on top: the four staffs, each a tile (its button, head, name, cards and its sigil
##   socket), the relic slots (the run's, the rest locked) and the four quick slots; under them **the
##   bag** as a grid of cells, ordered by kind (staffs, cards, relics, potions, sigils, currency), its
##   empty cells drawn so its room shows.
## - **One cursor** moves freely over all of it with the stick or the d-pad, a bag cell up into a slot
##   and back. **A picks up** what is under it (it rides the cursor) and **A puts it down**: on a slot
##   it fits, it is worn (what was there goes to the bag); on a bag cell, it moves. Carried, the slots it
##   fits are outlined, and over one the popover compares it with what is there.
## - **The mouse:** click to pick up and put down, drag and drop, right-click for the popover's
##   actions, the wheel scrolls the bag.
## - **No LB / RB filter:** the bag is one grid in kind order, and the four staff buttons are free to
##   do more: on a staff, RB / RT / LB / LT equip it to that slot at once.
## - **Where:** one player, centred, the game round it; two to four, each in its seat's corner.
##
## State (`show_state`, layout "B2"): `cursor` (a slot's key "hand0", "socket0", "relic1", "quick2", or
## "bag5"), `carry` (the bag cell carried, -1 none), `mouse` (true: the pointer drags it), `drop`.

## A cell's size and the gap between two (a whole view's; a quarter's).
const CELL_WIDE: float = 20.0
const CELL_QUARTER: float = 16.0
const GAP: float = 2.0
const BAG_ROWS: int = 3
const RELIC_COLUMNS: int = 5
const HAND_NAMES_B3: Array[String] = ["RB", "RT", "LB", "LT"]
const ORDER: Array[StringName] = [&"staffs", &"cards", &"relics", &"potions", &"sigils", &"currency"]

## The carried item's look and where it rides (the "over" op draws it), and the pointer's tip.
var _carried: Dictionary = {}
var _pointer: Vector2 = Vector2(-1.0, -1.0)
## B3 (the owner's second round): a slot chosen first, sigil sockets along the tiles' tops, worn items
## dropped straight from their slots, no one-press equip on the staff buttons.
var _b3: bool = false
## B3: the slot chosen (its key; "" none) and the kinds of item that fit it.
var _choosing: String = ""


func _c() -> float:
	return CELL_QUARTER if _compact else CELL_WIDE


func _layout_more() -> bool:
	if not ["B2", "B3"].has(String(_state.get("layout", ""))):
		return false
	_b3 = String(_state.get("layout", "")) == "B3"
	_choosing = String(_state.get("choose", "")) if _b3 else ""
	_carried = {}
	_pointer = Vector2(-1.0, -1.0)
	var c: float = _c()
	var pad: float = 4.0 if _compact else 6.0
	var label: float = _line(UiText.Role.LABEL)
	var tile := Vector2(c * 3.0, c * 2.0 + 4.0)
	if _b3:
		# B3 (the owner: "The staff sockets does not need to show the cards"): the button, the staff
		# and its sockets only.
		tile = Vector2(c * 2.0 + 8.0, c * 1.5 + 6.0)
	var staffs_width: float = tile.x * 4.0 + GAP * 3.0
	# B3: the quick slots a 2 x 2 block of cells beside the staffs (the owner: "can be condensed more").
	var quick_block: float = 2.0 * (c + GAP) - GAP if _b3 else 0.0
	var relics_width: float = float(RELIC_COLUMNS) * (c + GAP) - GAP
	var inner_width: float = staffs_width + 8.0 + relics_width + (quick_block + 8.0 if _b3 else 0.0)
	var quick_height: float = label + 3.0 + c
	var equip_height: float = tile.y + 4.0 + quick_height
	if _b3:
		equip_height = maxf(tile.y, 2.0 * (c + GAP) - GAP)
	var bag_height: float = label + 3.0 + float(BAG_ROWS) * (c + GAP)
	var height: float = pad + label + 4.0 + label + 3.0 + equip_height + 5.0 + bag_height + 3.0 + ActionRowScript.height() + pad
	var width: float = inner_width + pad * 2.0
	var margin: float = _margin()
	var panel := Rect2(Vector2.ZERO, Vector2(width, height))
	if not _compact:
		panel.position = ((size - panel.size) * 0.5).floor()
	else:
		# Its seat's corner: the quarter's side away from the middle of the view.
		panel.position.x = margin if position.x <= 0.0 else size.x - margin - width
		panel.position.y = margin if position.y <= 0.0 else size.y - margin - height
	_glass(panel)
	_op("seat", {"at": panel.position + Vector2(3.0, 4.0)})
	var x: float = panel.position.x + pad
	var y: float = panel.position.y + pad
	_text(Vector2(x + 8.0, y), "EQUIPMENT", UiText.Role.LABEL, HudArt.TEXT)
	var told: Dictionary = _state.get("stats", {})
	var health: String = "HP %d/%d   MANA %d/%d" % [int(told.get("health", 100.0)), int(told.get("max_health", 100.0)), int(told.get("mana", 100.0)), int(told.get("max_mana", 100.0))]
	_text(Vector2(x, y), health, UiText.Role.LABEL, HudArt.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, inner_width)
	y += label + 4.0
	var relics: Array = model.relics()
	var quick_x: float = x + staffs_width + 8.0
	var relics_x: float = x + staffs_width + 8.0 + (quick_block + 8.0 if _b3 else 0.0)
	_text(Vector2(x, y), "STAFFS", UiText.Role.LABEL, HudArt.TEXT_DIM)
	if _b3:
		_text(Vector2(quick_x, y), "QUICK", UiText.Role.LABEL, HudArt.TEXT_DIM)
	_text(Vector2(relics_x, y), "RELICS %d/%d" % [relics.size(), model.most_relics()], UiText.Role.LABEL, HudArt.TEXT_DIM)
	_hair(Vector2(x, y + label + 1.0), inner_width)
	y += label + 3.0
	var items: Array[Dictionary] = bag_in_order()
	var carry: int = int(_state.get("carry", NONE))
	var carried: Dictionary = items[carry] if carry >= 0 and carry < items.size() else {}
	var fits: Array[String] = _fits(carried)
	var cursor: String = String(_state.get("cursor", ""))
	var chosen: Dictionary = _slot_of(_choosing)
	# The staffs.
	for hand in HANDS:
		var box := Rect2(x + float(hand) * (tile.x + GAP), y, tile.x, tile.y)
		_staff_tile(hand, box, fits.has("hand"), fits.has("socket"))
	# The relic slots, the run's then the locked.
	var most: int = mini(model.most_relics(), RELIC_COLUMNS * 2)
	for at in most:
		var cell := Rect2(relics_x + float(at % RELIC_COLUMNS) * (c + GAP), y + float(at / RELIC_COLUMNS) * (c + GAP), c, c)
		_rect(cell, CELL_FILL)
		if at < relics.size():
			_slot_rects["relic%d" % at] = cell
			_tex(relics[at] as Texture2D, cell.grow(-2.0))
			if fits.has("relic"):
				_op("target", {"rect": cell})
		else:
			_op("lock", {"rect": cell})
	if _b3:
		_quick_block(quick_x, y, fits.has("quick"))
	# The quick slots, under the staffs (B2).
	var quick_y: float = y + tile.y + 4.0
	if not _b3:
		_text(Vector2(x, quick_y), "QUICK SLOTS", UiText.Role.LABEL, HudArt.TEXT_DIM)
	quick_y += label + 3.0
	for arm in (0 if _b3 else ARMS):
		var cell := Rect2(x + float(arm) * (tile.x + GAP), quick_y, c, c)
		_slot_rects["quick%d" % arm] = cell
		_rect(cell, CELL_FILL)
		var shown: Dictionary = model.quick(arm)
		_tex(shown["icon"] as Texture2D, cell.grow(-2.0))
		if fits.has("quick"):
			_op("target", {"rect": cell})
		var said: String = (ARM_SHORT[arm] if _compact else ARM_LABELS[arm]) + ("  x%d" % int(shown["count"]) if int(shown["count"]) > 0 else "")
		_text(Vector2(cell.end.x + 3.0, cell.position.y + floorf((c - label) * 0.5)), said, UiText.Role.LABEL, HudArt.TEXT_MUTED)
	if not _compact and not _b3:
		var stats_y: float = y + 2.0 * (c + GAP) + 4.0
		_text(Vector2(relics_x, stats_y), "COINS %d   KEYS %d" % [model.coins(), model.keys()], UiText.Role.LABEL, HudArt.TEXT_MUTED)
	y += equip_height + 5.0
	# The bag: one grid in kind order, its room's empty cells drawn.
	_text(Vector2(x, y), "BAG" if chosen.is_empty() else "BAG: %s" % _choose_words(chosen), UiText.Role.LABEL, HudArt.TEXT_DIM if chosen.is_empty() else HudArt.GOLD)
	_hair(Vector2(x, y + label + 1.0), inner_width)
	y += label + 3.0
	var columns: int = int(floorf((inner_width + GAP) / (c + GAP)))
	for at in columns * BAG_ROWS:
		var cell := Rect2(x + float(at % columns) * (c + GAP), y + float(at / columns) * (c + GAP), c, c)
		_slot_rects["bag%d" % at] = cell
		_rect(cell, CELL_FILL if at < items.size() else Color(1.0, 1.0, 1.0, 0.025))
		if at >= items.size():
			continue
		if at == carry:
			# Its cell while it is carried: empty, outlined.
			_op("more", {"shape": "ghost", "rect": cell})
			continue
		_item_icon(items[at], cell)
		if not chosen.is_empty():
			if _fits_slot(items[at], chosen):
				_op("target", {"rect": cell})
			else:
				# Dimmed: it does not fit the slot chosen.
				_rect(cell, Color(HudArt.INK, 0.72))
	y += float(BAG_ROWS) * (c + GAP) + 3.0
	# The slim bar: the buttons that work anywhere (the popover has the rest).
	if bool(_state.get("mouse", false)):
		_op("more", {"shape": "mouse_hints", "at": Vector2(x, y), "width": inner_width})
	elif _b3:
		var bar_b3: Array[Dictionary] = [ActionRowScript.entry(&"accept", "Choose / pick up"), ActionRowScript.entry(&"back", "Back" if not chosen.is_empty() else ("Cancel" if not carried.is_empty() else "Close"))]
		_action_line(bar_b3, Vector2(x, y))
	else:
		var bar: Array[Dictionary] = [ActionRowScript.entry(&"staff_1"), ActionRowScript.entry(&"staff_2"), ActionRowScript.entry(&"staff_3"), ActionRowScript.entry(&"staff_4", "Equip to that slot" if not _compact else "Equip"), ActionRowScript.entry(&"back", "Close")]
		_action_line(bar, Vector2(x, y))
	# The cursor and what it carries.
	var at_rect: Rect2 = _slot_rects.get(cursor, Rect2())
	if not chosen.is_empty() and int(chosen["kind"]) == Slots.Kind.HAND:
		# The staffs on the other hands can come too (a swap), as today's list offers them.
		for hand in HANDS:
			if hand != int(chosen["at"]) and Slots.is_filled(model.mirror, Slots.slot(Slots.Kind.HAND, hand)):
				_op("target", {"rect": _slot_rects.get("hand%d" % hand, Rect2())})
	if not chosen.is_empty():
		var lit: Rect2 = _slot_rects.get(_choosing, Rect2())
		_rect(lit, Color(HudArt.GOLD, 0.14))
		_op("target", {"rect": lit.grow(1.0)})
	if at_rect.size.x > 0.0 and not bool(_state.get("mouse", false)):
		_ring(at_rect.grow(1.0))
	if bool(_state.get("quiet", false)):
		_over.queue_redraw()
		return false
	if not carried.is_empty() and at_rect.size.x > 0.0:
		_carried = carried
		if bool(_state.get("mouse", false)):
			_pointer = at_rect.get_center() + Vector2(c * 0.15, c * 0.2)
		else:
			_pointer = Vector2(-1.0, -1.0)
		# A cell's size, lifted above and right of the cursor (the mouse: under the pointer's tip).
		var lift: Vector2 = Vector2(c * 0.35, -c * 0.35) if not bool(_state.get("mouse", false)) else Vector2(-c * 0.1, -c * 0.1)
		_carried["rect"] = Rect2(at_rect.get_center() - Vector2(c, c) * 0.5 + lift, Vector2(c, c))
	_over.queue_redraw()
	return _popover_b2(cursor, at_rect, items, carried, Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0))


## The bag's items not worn, in kind order.
func bag_in_order() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bag in ORDER:
		out.append_array(model.bag_items(bag))
	return out


## The kinds of slot `carried` fits ("hand", "relic", "quick", "socket"), as `Slots.candidates` offers
## them: a staff a hand, a relic a relic slot (and a quick slot when it has a use), a potion a quick
## slot, a sigil a staff's socket.
func _fits(carried: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if carried.is_empty():
		return out
	var bag: StringName = StringName(carried["bag"])
	match bag:
		&"staffs":
			out.append("hand")
		&"relics":
			out.append("relic")
			if model.registry() != null and ItemKinds.usable(bag, StringName(carried["id"]), model.registry()):
				out.append("quick")
		&"potions":
			out.append("quick")
		&"sigils":
			out.append("socket")
	return out


## B3's quick slots: a 2 x 2 block of cells, each its item's icon, its d-pad arm's arrow and its count.
func _quick_block(at_x: float, at_y: float, target: bool) -> void:
	var c: float = _c()
	var label: float = _line(UiText.Role.LABEL)
	# Up and Right on top, Left and Down under them (each marked with its arrow).
	var places: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	for arm in ARMS:
		var cell := Rect2(at_x + float(places[arm].x) * (c + GAP), at_y + float(places[arm].y) * (c + GAP), c, c)
		_slot_rects["quick%d" % arm] = cell
		_rect(cell, CELL_FILL)
		var shown: Dictionary = model.quick(arm)
		_tex(shown["icon"] as Texture2D, cell.grow(-3.0))
		_op("more", {"shape": "arm", "rect": cell, "arm": arm})
		if int(shown["count"]) > 1:
			_text(Vector2(cell.position.x, cell.end.y - label + 1.0), str(int(shown["count"])), UiText.Role.LABEL, HudArt.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, c - 1.0)
		if target:
			_op("target", {"rect": cell})


## Whether bag item `item` fits slot `slot` (B3's highlight): its kind, and a sigil not on that staff.
func _fits_slot(item: Dictionary, slot: Dictionary) -> bool:
	if not _fits(item).has(_kind_word(slot)):
		return false
	if int(slot["kind"]) == Slots.Kind.SIGIL:
		var number: int = model.mirror.on_hand(int(slot["at"]))
		return number != NONE and not model.mirror.sigils_of(number).has(StringName(item["id"]))
	if int(slot["kind"]) == Slots.Kind.RELIC or int(slot["kind"]) == Slots.Kind.QUICK:
		# Not what the slot holds already (as `Slots.candidates`).
		var held: Variant = Slots.held(model.mirror, slot)
		return not (held is StringName and StringName(held) == StringName(item["id"]))
	return true


## What the bag's header says while slot `slot` is chosen.
func _choose_words(slot: Dictionary) -> String:
	match int(slot["kind"]):
		Slots.Kind.HAND:
			return "STAFFS FOR %s" % HAND_NAMES_B3[int(slot["at"])]
		Slots.Kind.RELIC:
			return "RELICS FOR SLOT %d" % (int(slot["at"]) + 1)
		Slots.Kind.QUICK:
			return "ITEMS FOR %s" % ARM_LABELS[int(slot["at"])]
	return "SIGILS FOR THIS STAFF"


## The kind of slot `slot` is, as `_fits` names it.
static func _kind_word(slot: Dictionary) -> String:
	match int(slot.get("kind", NONE)):
		Slots.Kind.HAND:
			return "hand"
		Slots.Kind.RELIC:
			return "relic"
		Slots.Kind.QUICK:
			return "quick"
		Slots.Kind.SIGIL:
			return "socket"
	return ""


func _staff_tile(hand: int, box: Rect2, target: bool, socket_target: bool) -> void:
	var c: float = _c()
	var label: float = _line(UiText.Role.LABEL)
	var shown: Dictionary = model.hand_row(hand)
	_slot_rects["hand%d" % hand] = box
	_rect(box, Color(1.0, 1.0, 1.0, 0.04))
	if target:
		_op("target", {"rect": box})
	_glyph(HAND_ACTIONS[hand], box.position + (Vector2(2.0, box.size.y - c * 0.5 - 2.0 - 5.0) if _b3 else Vector2(2.0, 2.0)))
	var sigils: Array = shown["sigils"]
	var socket := Rect2(box.end.x - c * 0.5 - 3.0, box.position.y + 2.0, c * 0.5, c * 0.5)
	if _b3:
		# B3: a row of sockets along its top edge, one a sigil slot (`Slots.rows`), each a stop.
		var rows: Array[Array] = Slots.rows(model.mirror)
		var sockets: int = (rows[1 + hand] as Array).size() - 1 if rows.size() > 1 + hand else 0
		var side: float = c * 0.5
		for at in sockets:
			var one := Rect2(box.end.x - 3.0 - float(sockets - at) * (side + 2.0) + 2.0, box.position.y + 2.0, side, side)
			_slot_rects["socket%d_%d" % [hand, at]] = one
			_op("socket", {"rect": one, "filled": at < sigils.size()})
			if socket_target:
				_op("target", {"rect": one.grow(1.5)})
			if at < sigils.size():
				_tex(sigils[at] as Texture2D, Rect2(one.get_center() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
		socket = Rect2(box.end.x - 3.0 - float(sockets) * (side + 2.0), box.position.y + 2.0, float(sockets) * (side + 2.0), side)
	else:
		# Its sigil socket at the top right.
		_slot_rects["socket%d" % hand] = socket
		_op("socket", {"rect": socket, "filled": not sigils.is_empty()})
		if socket_target and int(shown["number"]) != NONE:
			_op("target", {"rect": socket.grow(1.5)})
		if not sigils.is_empty():
			_tex(sigils[0] as Texture2D, Rect2(socket.get_center() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)))
	if _b3:
		# B3: its button beside the staff, the sockets above; no name, no cards (the popover has them).
		var big := Rect2(box.end.x - c - 3.0, box.end.y - c - 2.0, c, c)
		_rect(big, CELL_FILL)
		_staff_head(shown["head"] as Texture2D, big)
		return
	var head := Rect2(box.position.x + 2.0, box.position.y + 13.0, c, c)
	_rect(head, CELL_FILL)
	_staff_head(shown["head"] as Texture2D, head)
	var words_x: float = head.end.x + 3.0
	if not _compact:
		_text(Vector2(box.position.x + 20.0, box.position.y + 2.0 + floorf((10.0 - label) * 0.5)), _fit(String(shown["name"]).replace(" staff", ""), box.end.x - socket.size.x - 6.0 - box.position.x - 20.0, UiText.Role.LABEL), UiText.Role.LABEL, HudArt.TEXT)
	var cards: Array = shown["cards"]
	var per_line: int = int(floorf((box.end.x - 2.0 - words_x + 1.0) / 9.0))
	for at in mini(cards.size(), per_line * 2):
		_tex(cards[at] as Texture2D, Rect2(words_x + float(at % per_line) * 9.0, head.position.y + float(at / per_line) * 9.0 + 1.0, 8.0, 8.0))


func _item_icon(item: Dictionary, cell: Rect2) -> void:
	var label: float = _line(UiText.Role.LABEL)
	if item.get("head") != null:
		_staff_head(item["head"] as Texture2D, cell)
	else:
		_tex(item["icon"] as Texture2D, cell.grow(-2.0))
	if int(item["count"]) > 1:
		_text(Vector2(cell.position.x, cell.end.y - label + 1.0), str(int(item["count"])), UiText.Role.LABEL, HudArt.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, cell.size.x - 1.0)


## The popover by the cursor: what is under it, or (carried) what is carried, compared with the slot it
## is over; its buttons.
func _popover_b2(cursor: String, anchor: Rect2, items: Array[Dictionary], carried: Dictionary, room: Rect2) -> bool:
	if anchor.size.x <= 0.0:
		return false
	var data: Dictionary = {}
	var actions: Array[Dictionary] = []
	var mouse: bool = bool(_state.get("mouse", false))
	if not carried.is_empty():
		var slot: Dictionary = _slot_of(cursor)
		var fits_here: bool = _fits(carried).has(_kind_word(slot))
		if fits_here and int(slot["kind"]) == Slots.Kind.SIGIL and model.mirror.on_hand(int(slot["at"])) == NONE:
			fits_here = false
		if slot.is_empty():
			data = model.popover_of_row(carried)
			actions.append(ActionRowScript.entry(&"accept", "Put down"))
		elif not fits_here:
			# It fits no slot of this kind: only back.
			data = model.popover_of_row(carried)
		elif int(slot["kind"]) == Slots.Kind.HAND:
			data = model.popover_of_row(carried, int(slot["at"]))
			var swap: bool = Slots.is_filled(model.mirror, slot)
			actions.append(ActionRowScript.entry(&"accept", "Put down: swap" if swap else "Put down: equip", ActionRowScript.Icon.NONE, HAND_ACTIONS[int(slot["at"])]))
			if not (model.hand_row(int(slot["at"]))["cards"] as Array).is_empty():
				actions.append(ActionRowScript.entry(&"extra", "Equip + move cards", ActionRowScript.Icon.NONE, HAND_ACTIONS[int(slot["at"])]))
		else:
			data = model.popover_of_row(carried, 0, int(slot["at"]) if int(slot["kind"]) == Slots.Kind.RELIC else NONE)
			actions.append(ActionRowScript.entry(&"accept", "Put down: wear" if int(slot["kind"]) == Slots.Kind.RELIC else "Put down: equip"))
		actions.append(ActionRowScript.entry(&"back", "Cancel"))
	elif cursor.begins_with("bag") and _b3 and not _choosing.is_empty():
		# B3, a slot chosen: the item under the cursor goes into it with A.
		var at: int = int(cursor.substr(3))
		if at >= items.size():
			return false
		var slot: Dictionary = _slot_of(_choosing)
		var item: Dictionary = items[at]
		if not _fits_slot(item, slot):
			# Dimmed: it doesn't go there.
			data = model.popover_of_row(item)
		elif int(slot["kind"]) == Slots.Kind.HAND:
			data = model.popover_of_row(item, int(slot["at"]))
			actions.append(ActionRowScript.entry(&"accept", "Swap" if Slots.is_filled(model.mirror, slot) else "Equip", ActionRowScript.Icon.NONE, HAND_ACTIONS[int(slot["at"])]))
			if not (model.hand_row(int(slot["at"]))["cards"] as Array).is_empty():
				actions.append(ActionRowScript.entry(&"extra", "Equip + move cards", ActionRowScript.Icon.NONE, HAND_ACTIONS[int(slot["at"])]))
		else:
			data = model.popover_of_row(item, 0, int(slot["at"]) if int(slot["kind"]) == Slots.Kind.RELIC else NONE)
			actions.append(ActionRowScript.entry(&"accept", "Wear" if int(slot["kind"]) == Slots.Kind.RELIC else "Equip"))
		actions.append(ActionRowScript.entry(&"back", "Back to the slot"))
	elif cursor.begins_with("bag"):
		var at: int = int(cursor.substr(3))
		if at >= items.size():
			return false
		var item: Dictionary = items[at]
		var staff: bool = int(item["number"]) != NONE and not _b3
		data = model.popover_of_row(item, 0 if staff else NONE)
		if StringName(item["bag"]) == &"relics":
			data["note"] = model.card_data.relic_words(index)
		actions.append(ActionRowScript.entry(&"accept", "Pick up"))
		if staff:
			actions.append(ActionRowScript.entry(&"staff_1", "Equip"))
			if not (model.hand_row(0)["cards"] as Array).is_empty():
				actions.append(ActionRowScript.entry(&"extra", "Equip + move cards", ActionRowScript.Icon.NONE, &"staff_1"))
		if ModelScript.Rows.can_drop(item):
			actions.append(ActionRowScript.entry(&"alternate", DROP_VERB))
		actions.append(ActionRowScript.entry(&"back", "Close"))
	else:
		var slot: Dictionary = _slot_of(cursor)
		if slot.is_empty():
			return false
		data = model.popover_of_held(slot)
		if _b3:
			# B3: A chooses from the bag; a worn thing is dropped straight from its slot.
			actions.append(ActionRowScript.entry(&"accept", "Choose from the bag"))
			if Slots.is_filled(model.mirror, slot):
				actions.append(ActionRowScript.entry(&"extra", "Unequip"))
				# Only what is worn drops from its slot: a staff or a relic (a socket's sigil and a quick
				# slot's item are the bag's; today a sigil on a staff can't be dropped).
				if int(slot["kind"]) == Slots.Kind.HAND or int(slot["kind"]) == Slots.Kind.RELIC:
					actions.append(ActionRowScript.entry(&"alternate", DROP_VERB))
				if int(slot["kind"]) == Slots.Kind.HAND:
					# The owner's rule (2026-12-21), new: today a dropped staff keeps its cards.
					data["note"] = "Dropped: its cards and sigils go to the bag"
			actions.append(ActionRowScript.entry(&"back", "Close"))
			if data.is_empty():
				data = {"title": "Empty slot", "seat": index}
		else:
			actions.append(ActionRowScript.entry(&"accept", "Pick up"))
			actions.append(ActionRowScript.entry(&"alternate", "Unequip"))
			actions.append(ActionRowScript.entry(&"back", "Close"))
	if data.is_empty():
		return false
	if not mouse:
		data["actions"] = actions
	_popover.fit_width(PopoverScript.MAX_WIDTH if not _compact else floorf(size.x * 0.55))
	var beside: Rect2 = anchor
	if not carried.is_empty():
		# Beside the carried item, which rides above the cell.
		beside = anchor.merge(_carried.get("rect", anchor) as Rect2)
	_popover.show_popover(data, beside, room)
	return true


## The slot a cursor key names ({} for a bag cell).
static func _slot_of(key: String) -> Dictionary:
	if key.begins_with("socket") and key.contains("_"):
		var parts: PackedStringArray = key.substr(6).split("_")
		return Slots.slot(Slots.Kind.SIGIL, parts[0].to_int(), parts[1].to_int())
	for kind: Array in [["hand", Slots.Kind.HAND], ["relic", Slots.Kind.RELIC], ["quick", Slots.Kind.QUICK], ["socket", Slots.Kind.SIGIL]]:
		if key.begins_with(String(kind[0])):
			return Slots.slot(int(kind[1]), int(key.substr(String(kind[0]).length())))
	return {}


func _draw_more(made: Dictionary) -> void:
	match String(made.get("shape", "")):
		"ghost":
			HudArt.dashed_tile(self, made["rect"], HudArt.TEXT_DIM, Color(HudArt.TEXT_DIM, 0.5))
		"arm":
			_draw_arm(made["rect"], int(made["arm"]))
		"mouse_hints":
			_draw_mouse_hints(made["at"], float(made["width"]))


## A quick cell's d-pad arm: a small arrow in its top left corner pointing that way.
func _draw_arm(cell: Rect2, arm: int) -> void:
	var at: Vector2 = cell.position + Vector2(2.5, 2.5)
	var colour: Color = HudArt.TEXT_MUTED
	var points: PackedVector2Array
	match arm:
		0:
			points = PackedVector2Array([at + Vector2(1.5, 0.0), at + Vector2(3.0, 2.0), at + Vector2(0.0, 2.0)])
		1:
			points = PackedVector2Array([at + Vector2(3.0, 1.5), at + Vector2(1.0, 0.0), at + Vector2(1.0, 3.0)])
		2:
			points = PackedVector2Array([at + Vector2(1.5, 2.5), at + Vector2(0.0, 0.5), at + Vector2(3.0, 0.5)])
		_:
			points = PackedVector2Array([at + Vector2(0.0, 1.5), at + Vector2(2.0, 0.0), at + Vector2(2.0, 3.0)])
	draw_colored_polygon(points, colour)


## The mouse's buttons in words, each after a small mouse with the button lit.
func _draw_mouse_hints(at: Vector2, width: float) -> void:
	var font: Font = _font()
	var size_of: int = UiText.size_of(UiText.Role.LABEL)
	var hints: Array = [["left", "Click: pick up / put down"], ["left", "Drag: move"], ["right", "Right-click: actions"], ["wheel", "Wheel: scroll"]]
	var x: float = at.x
	var y: float = at.y + 1.0
	for hint: Array in hints:
		_draw_mouse(Vector2(x, y), String(hint[0]))
		x += 8.0
		var words: String = String(hint[1])
		draw_string(font, Vector2(x, y + font.get_ascent(size_of)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of, HudArt.TEXT_MUTED)
		x += _width_of(words, UiText.Role.LABEL) + 8.0
		if x > at.x + width:
			break


func _draw_mouse(at: Vector2, lit: String) -> void:
	var body := Rect2(at, Vector2(5.0, 7.0))
	draw_rect(body, HudArt.CHIP_FILL)
	draw_rect(body, HudArt.CHIP_EDGE, false, HudArt.A)
	draw_rect(Rect2(at.x + 2.25, at.y, HudArt.A, 3.0), HudArt.CHIP_EDGE)
	match lit:
		"left":
			draw_rect(Rect2(at.x + HudArt.A, at.y + HudArt.A, 1.75, 2.5), HudArt.GOLD)
		"right":
			draw_rect(Rect2(at.x + 2.75, at.y + HudArt.A, 1.75, 2.5), HudArt.GOLD)
		"wheel":
			draw_rect(Rect2(at.x + 2.0, at.y + 0.5, 1.0, 2.0), HudArt.GOLD)


## Over everything: the carried item (lifted, with its shadow) and the mouse's pointer.
func _draw_over() -> void:
	super._draw_over()
	if _carried.is_empty():
		return
	var rect: Rect2 = _carried["rect"]
	_over.draw_rect(Rect2(rect.position + Vector2(1.5, 2.0), rect.size), Color(0.0, 0.0, 0.0, 0.35))
	_over.draw_rect(rect, Color(HudArt.INK, 0.85))
	if _carried.get("head") != null:
		StaffHeadScript.draw(_over, _carried["head"] as Texture2D, rect, index)
	elif _carried.get("icon") != null:
		_over.draw_texture_rect(_carried["icon"] as Texture2D, rect.grow(-2.0), false)
	HudArt.focus_ring(_over, rect.grow(1.0), 1.0)
	if _pointer.x >= 0.0:
		var tip: Vector2 = _pointer
		var points := PackedVector2Array([tip, tip + Vector2(0.0, 9.0), tip + Vector2(2.5, 6.5), tip + Vector2(4.5, 10.0), tip + Vector2(6.0, 9.25), tip + Vector2(4.0, 6.0), tip + Vector2(7.0, 6.0)])
		_over.draw_colored_polygon(points, HudArt.TEXT)
		var outline := points.duplicate()
		outline.append(tip)
		_over.draw_polyline(outline, HudArt.INK, HudArt.A)
