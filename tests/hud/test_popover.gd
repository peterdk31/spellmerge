extends "res://tests/support/suite.gd"
## The popover and what it shows (the owner's answers of 2026-12-21; hud/widgets/popover.gd,
## staff_base_stats.gd, item_popover_data.gd): a staff's base stats from its StaffBase and rolled
## numbers only, never its cards, each better one way, said by sign, arrow and colour and never by
## words; the popover placed beside its anchor and kept on the screen, its actions one a line (A's
## first), unrolling and fading in over frames, a change while shown easing, never jumping; and its
## inline form in a host's frame.

const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

const CRYSTAL: StaffBase = preload("res://content/wizard/staffs/crystal/crystal.tres")
const ROOM := Rect2(0.0, 0.0, 640.0, 360.0)
const ANCHOR := Rect2(10.0, 10.0, 60.0, 12.0)
const FRAME: float = 1.0 / 60.0


func _row(rows: Array[Dictionary], key: StringName) -> Dictionary:
	for row: Dictionary in rows:
		if row["key"] == key:
			return row
	return {}


func _staff(slots: int, draw: int, mult: float, cooldown: float, wind_up: float, max_mana: float, regen: float, spread: float) -> StaffBase:
	var staff := StaffBase.new()
	staff.slots = slots
	staff.draw = draw
	staff.damage_mult = mult
	staff.cooldown = cooldown
	staff.wind_up = wind_up
	staff.max_mana = max_mana
	staff.mana_regen = regen
	staff.spread = spread
	return staff


## A popover in the tree (its action rows find the input manager there).
func _made() -> PopoverScript:
	var popover: PopoverScript = own(PopoverScript.new()) as PopoverScript
	root.add_child(popover)
	return popover


func _steps(popover: PopoverScript, frames: int) -> void:
	for _frame in frames:
		popover.step(FRAME)


## Every base stat in its order, from the staff's own fields.
func test_base_stats_are_the_staffs_own() -> void:
	var stats: Dictionary = StatsScript.of_staff(CRYSTAL)
	check_equal(stats.size(), StatsScript.STATS.size(), "one a base stat")
	for field: StringName in [&"slots", &"draw", &"damage_mult", &"cooldown", &"wind_up", &"max_mana", &"mana_regen", &"spread"]:
		check_equal(float(stats[field]), float(CRYSTAL.get(field)), "its own %s" % field)
	var keys: Array[StringName] = []
	for row: Dictionary in StatsScript.compare(stats, {}):
		keys.append(row["key"])
	check_equal(keys, [&"slots", &"draw", &"damage_mult", &"cooldown", &"wind_up", &"max_mana", &"mana_regen", &"spread"] as Array[StringName], "in the owner's order")
	check(StatsScript.of_staff(null).is_empty(), "no staff, no stats")


## A rolled staff's numbers stand in for its StaffBase's; draw stays the base's; damage a factor.
func test_a_rolled_staffs_numbers_are_its_base_stats() -> void:
	var stats: Dictionary = StatsScript.of_staff(CRYSTAL, StaffNumbers.of_base(CRYSTAL).with_damage(1.35))
	check_equal(float(stats[&"damage_mult"]), 1.35, "the roll's damage factor")
	check_equal(float(stats[&"draw"]), float(CRYSTAL.draw), "the base's draw")
	check_equal(String(_row(StatsScript.compare(stats, {}), &"damage_mult")["value"]), "1.35×", "shown as a factor")


## Only the staff: a plan's cards and casts never reach the base stats.
func test_cards_never_reach_the_base_stats() -> void:
	var bare: Dictionary = StatsScript.of_plan({"staff": CRYSTAL})
	var loaded: Dictionary = StatsScript.of_plan({"staff": CRYSTAL, "casts": [{"damage": 40.0, "mana": 30.0}], "cards": [&"fire", &"bolt"]})
	check_equal(loaded, bare, "the same with cards on it")
	check(StatsScript.of_plan({}).is_empty(), "no plan, no stats")


## Each stat better one way, said by its sign and way (arrow, colour), never in words; compared as
## shown.
func test_each_base_stat_is_better_one_way_by_sign_and_arrow() -> void:
	var new_one: Dictionary = StatsScript.of_staff(_staff(6, 2, 1.2, 0.4, 0.1, 120.0, 12.0, 3.0))
	var held: Dictionary = StatsScript.of_staff(_staff(5, 1, 1.0, 0.5, 0.0, 100.0, 12.04, 5.0))
	var rows: Array[Dictionary] = StatsScript.compare(new_one, held)
	var expected: Dictionary = {
		&"slots": [StatsScript.BETTER, "+1"], &"draw": [StatsScript.BETTER, "+1"], &"damage_mult": [StatsScript.BETTER, "+0.2×"],
		&"cooldown": [StatsScript.BETTER, "-0.1s"], &"wind_up": [StatsScript.WORSE, "+0.1s"], &"max_mana": [StatsScript.BETTER, "+20"],
		&"mana_regen": [StatsScript.SAME, ""], &"spread": [StatsScript.BETTER, "-2°"],
	}
	for key: StringName in expected:
		var row: Dictionary = _row(rows, key)
		check_equal([int(row["way"]), String(row["delta"])], expected[key], "%s: its way and signed difference" % key)
		check(not row.has("words"), "%s: no words" % key)
	check_equal(StatsScript.tally(rows), {"better": 6, "worse": 1}, "the tally")
	for row: Dictionary in StatsScript.compare(new_one, {}):
		check_equal(int(row["way"]), StatsScript.NONE, "%s: nothing to compare, no arrow" % row["key"])


## An item's popover: a staff's base stats against the other's and its cards' strip; anything else its
## icon and words; no comparison words.
func test_an_items_data() -> void:
	var subject: Dictionary = {"kind": ItemKinds.STAFF, "name": "Keen Crystal staff", "tier": LootTier.RARE, "stats": StatsScript.of_staff(CRYSTAL), "card_icons": [null, null], "levels": PackedInt32Array([1, 2]), "sigil_icons": []}
	var data: Dictionary = ItemPopoverData.of_item(subject, StatsScript.of_staff(_staff(3, 1, 1.0, 0.5, 0.0, 100.0, 10.0, 3.0)), "", 1)
	check_equal(String(data["title"]), "Keen Crystal staff", "its name")
	check_equal(data["title_colour"], LootTier.colour_of(LootTier.RARE), "in its tier's colour")
	check_equal(int(_row(data["rows"], &"slots")["way"]), StatsScript.BETTER, "compared with the other staff")
	check_equal((data["strips"] as Array).size(), 1, "its cards' strip")
	check_equal(String(data["note"]), "", "no words for a staff")
	var relic: Dictionary = ItemPopoverData.of_item({"kind": ItemKinds.RELIC, "name": "Ember Ward", "description": "Burns.", "icon": null}, {}, "slot free")
	check_equal(String(relic["description"]), "Burns.", "a relic's words")
	check(not relic.has("rows"), "no stats")
	check_equal(String(relic["note"]), "slot free", "what it would replace")
	check(ItemPopoverData.of_item({}).is_empty(), "nothing: nothing")


## Beside its anchor: to the right where it fits, else the left, kept inside its room.
func test_it_sits_beside_its_anchor_and_stays_on_screen() -> void:
	var right: Dictionary = PopoverScript.placed(Vector2(120.0, 100.0), Rect2(100.0, 50.0, 80.0, 12.0), ROOM, 4.0)
	check_equal(int(right["side"]), PopoverScript.RIGHT, "room on the right")
	check_equal((right["rect"] as Rect2).position, Vector2(184.0, 50.0), "beside it, level with its top")
	var left: Dictionary = PopoverScript.placed(Vector2(120.0, 100.0), Rect2(500.0, 300.0, 120.0, 12.0), ROOM, 4.0)
	check_equal(int(left["side"]), PopoverScript.LEFT, "no room on the right: the left")
	check_equal((left["rect"] as Rect2).position, Vector2(376.0, 260.0), "moved up to stay in the room")
	var squeezed: Dictionary = PopoverScript.placed(Vector2(200.0, 100.0), Rect2(20.0, 0.0, 280.0, 12.0), Rect2(0.0, 0.0, 320.0, 180.0), 4.0)
	check(Rect2(0.0, 0.0, 320.0, 180.0).encloses(squeezed["rect"] as Rect2), "no room either side: over the anchor, on the screen")
	var wide: Dictionary = PopoverScript.placed(Vector2(400.0, 100.0), Rect2(20.0, 0.0, 40.0, 12.0), Rect2(0.0, 0.0, 320.0, 180.0), 4.0)
	check_equal((wide["rect"] as Rect2).position.x, 0.0, "wider than its room: from its left edge")


## Smooth: it unrolls and fades in over frames, its actions one a line shown as it unrolls to them,
## then it rolls up and hides.
func test_it_unrolls_with_its_actions_and_rolls_up() -> void:
	var popover: PopoverScript = _made()
	var actions: Array[Dictionary] = [ActionRowScript.entry(&"accept", "Equip"), ActionRowScript.entry(&"extra", "Equip + move cards"), ActionRowScript.entry(&"back", "Back")]
	popover.fit_width(200.0)
	popover.show_popover({"title": "Keen Crystal staff", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), {}), "actions": actions}, ANCHOR, ROOM)
	check(popover.is_open() and popover.visible, "shown")
	check(popover.modulate.a < 0.01, "not in one jump")
	check_equal(popover.actions().size(), 3, "its actions")
	check_equal(StringName(popover.actions()[0][ActionRowScript.LayerScript.ENTRY_ACTION]), &"accept", "A's first")
	popover.step(FRAME)
	check(popover.modulate.a > 0.0 and popover.modulate.a < 1.0, "fading in")
	check(popover.height_now() < popover.full_height(), "unrolling")
	_steps(popover, 30)
	check(not popover.is_moving(), "settled")
	check_equal(popover.modulate.a, 1.0, "fully in")
	check_equal(popover.height_now(), popover.full_height(), "unrolled")
	var body: Node = popover.get_node("Body")
	check_equal(body.get_child_count(), 3, "an action row a line")
	for line: Node in body.get_children():
		check((line as CanvasItem).visible, "%s shown, unrolled" % line.name)
	check(not popover.compact(), "wide: full labels")
	popover.hide_popover()
	popover.step(FRAME)
	check(popover.visible, "rolling up, still seen")
	_steps(popover, 30)
	check(not popover.visible, "hidden once rolled up")
	popover.fit_width(120.0)
	check(popover.compact(), "a quarter: short labels")


## Shown again while it rolls up, it eases on from where it is; told more while open, its height and
## place ease to the new ones.
func test_a_change_while_shown_never_jumps() -> void:
	var popover: PopoverScript = _made()
	var short: Dictionary = {"title": "Keen Crystal staff", "actions": [ActionRowScript.entry(&"accept", "Equip")] as Array[Dictionary]}
	popover.show_popover(short, ANCHOR, ROOM)
	_steps(popover, 30)
	var low: float = popover.height_now()
	popover.hide_popover()
	_steps(popover, 3)
	var fading: float = popover.modulate.a
	check(fading > 0.0 and fading < 1.0, "rolling up")
	popover.show_popover(short, ANCHOR, ROOM)
	check_equal(popover.modulate.a, fading, "shown again: on from where it was, not from nothing")
	_steps(popover, 30)
	var tall: Dictionary = short.duplicate()
	tall["title"] = "Star staff"
	tall["rows"] = StatsScript.compare(StatsScript.of_staff(CRYSTAL), {})
	popover.show_popover(tall, Rect2(10.0, 60.0, 60.0, 12.0), ROOM)
	check_equal(popover.title(), "Star staff", "told the new one")
	check_equal(popover.height_now(), low, "its height not in one jump")
	check_equal(popover.position.y, 10.0, "nor its place")
	var body: CanvasItem = popover.get_node("Body") as CanvasItem
	popover.step(FRAME)
	check(body.modulate.a < 1.0 and body.modulate.a > 0.0, "its contents fade out first, never swapped in one jump")
	check(popover.position.y > 10.0 and popover.position.y < 60.0, "easing down to its new anchor")
	var alphas: Array[float] = []
	var heights: Array[float] = []
	for _frame in 60:
		popover.step(FRAME)
		alphas.append(body.modulate.a)
		heights.append(popover.height_now())
	check(alphas.min() == 0.0, "faded out to change: %s" % [alphas.slice(0, 8)])
	check(popover.full_height() > low, "more to show")
	for at in range(1, heights.size()):
		check(heights[at] - heights[at - 1] < popover.full_height() - low, "its height eases taller, never one jump")
	check(not popover.is_moving(), "and arrives")
	check_equal(body.modulate.a, 1.0, "faded in again")
	check_equal(popover.position.y, 60.0, "level with its new anchor")


## Regression (review): placed in a room too short for it all, it leaves its strips out (its stats,
## words and actions stay) rather than spill past its room.
func test_a_short_room_leaves_the_strips_out() -> void:
	var popover: PopoverScript = _made()
	var strip: Dictionary = {"label": "After", "icons": [null, null, null], "marks": PackedInt32Array()}
	var data: Dictionary = {"title": "Keen Crystal staff", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), {}), "strips": [strip, strip] as Array[Dictionary], "actions": [ActionRowScript.entry(&"accept", "Equip")] as Array[Dictionary]}
	popover.show_popover(data, ANCHOR, ROOM)
	check(not popover.strips_left_out(), "room enough: its strips")
	var roomy: float = popover.full_height()
	popover.reset()
	var short := Rect2(0.0, 0.0, 640.0, roomy - 10.0)
	popover.show_popover(data, ANCHOR, short)
	check(popover.strips_left_out(), "too short: its strips left out")
	check(popover.full_height() <= short.size.y, "it fits: %s in %s" % [popover.full_height(), short.size.y])


## A late staff's two dozen cards go on under the first ones, never past its edge; a short staff's stay in one row.
func test_a_long_row_of_cards_goes_on_below() -> void:
	var popover: PopoverScript = _made()
	var heights: Array[float] = []
	for count: int in [6, 24, 64]:
		var icons: Array = []
		icons.resize(count)
		popover.show_popover({"title": "Staff", "strips": [{"label": "", "icons": icons, "right": [null, null]}] as Array[Dictionary]}, ANCHOR, Rect2(0.0, 0.0, 300.0, 400.0))
		var inner: float = popover._width - popover._pad() * 2.0
		var columns: int = PopoverScript._strip_columns(popover._strips()[0], inner)
		var rows: int = PopoverScript._strip_rows(popover._strips()[0], inner)
		check(columns * rows >= count and columns * (rows - 1) < count, "%d cards in %d rows of %d" % [count, rows, columns])
		check(columns * (PopoverScript.ICON + PopoverScript.ICON_GAP) <= inner, "within its edge")
		heights.append(popover.full_height())
		popover.reset()
	check(heights[2] > heights[1] and heights[1] >= heights[0], "taller for it (%s)" % [heights])


## Inline: in its host's frame, as wide as told, no glass or actions of its own; `measure` says a
## height without showing it.
func test_the_inline_form() -> void:
	var popover: PopoverScript = _made()
	popover.inline = true
	popover.fit_width(150.0)
	popover.position = Vector2(4.0, 20.0)
	var data: Dictionary = {"title": "Keen Crystal staff", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), {}), "actions": [ActionRowScript.entry(&"accept", "Take")] as Array[Dictionary]}
	var measured: float = popover.measure(data)
	check(not popover.visible, "measured, not shown")
	popover.show_popover(data)
	_steps(popover, 30)
	check_equal(popover.popover_width(), 150.0, "as wide as told")
	check_equal(popover.full_height(), measured, "as tall as measured")
	check_equal(popover.position, Vector2(4.0, 20.0), "where its host put it")
	check_equal(popover.get_node("Body").get_child_count(), 0, "no actions of its own: its host's row says them")
	popover.reset()
	check(not popover.visible and not popover.is_open(), "reset: gone at once")
