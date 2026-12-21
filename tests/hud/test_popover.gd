extends "res://tests/support/suite.gd"
## The popover and what it shows (the owner, 2026-12-21: "The comparisons should only compare base
## stats", "it should be easy to transfer cards from one staff to a new one", "popovers should be added
## as a ui element"; hud/widgets/popover.gd, staff_base_stats.gd, card_move.gd): a staff's base stats
## from its StaffBase and rolled numbers only, never its cards, each better one way with words; the
## cards "Equip + move cards" would move, in order, the rest to the bag; the popover placed beside its
## anchor and flipped to stay in its room, unrolling and fading in over frames, its ring sliding.

const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")
const CardMoveScript := preload("res://hud/widgets/card_move.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")

const CRYSTAL: StaffBase = preload("res://content/wizard/staffs/crystal/crystal.tres")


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


## Every base stat in its order, from the staff's own fields.
func test_base_stats_are_the_staffs_own() -> void:
	var stats: Dictionary = StatsScript.of_staff(CRYSTAL)
	check_equal(stats.size(), StatsScript.STATS.size(), "one a base stat")
	check_equal(float(stats[&"slots"]), float(CRYSTAL.slots), "its slots")
	check_equal(float(stats[&"draw"]), float(CRYSTAL.draw), "its draw")
	check_equal(float(stats[&"damage_mult"]), CRYSTAL.damage_mult, "its damage factor")
	check_equal(float(stats[&"cooldown"]), CRYSTAL.cooldown, "its cooldown")
	check_equal(float(stats[&"wind_up"]), CRYSTAL.wind_up, "its own wind-up")
	check_equal(float(stats[&"max_mana"]), CRYSTAL.max_mana, "its pool")
	check_equal(float(stats[&"mana_regen"]), CRYSTAL.mana_regen, "its regen")
	check_equal(float(stats[&"spread"]), CRYSTAL.spread, "its spread")
	var keys: Array[StringName] = []
	for row: Dictionary in StatsScript.compare(stats, {}):
		keys.append(row["key"])
	check_equal(keys, [&"slots", &"draw", &"damage_mult", &"cooldown", &"wind_up", &"max_mana", &"mana_regen", &"spread"] as Array[StringName], "in the owner's order")
	check(StatsScript.of_staff(null).is_empty(), "no staff, no stats")


## A rolled staff's numbers stand in for its StaffBase's; draw stays the base's.
func test_a_rolled_staffs_numbers_are_its_base_stats() -> void:
	var rolled: StaffNumbers = StaffNumbers.of_base(CRYSTAL).with_damage(1.35)
	var stats: Dictionary = StatsScript.of_staff(CRYSTAL, rolled)
	check_equal(float(stats[&"damage_mult"]), 1.35, "the roll's damage factor")
	check_equal(float(stats[&"draw"]), float(CRYSTAL.draw), "the base's draw")
	check_equal(String(_row(StatsScript.compare(stats, {}), &"damage_mult")["value"]), "1.35×", "shown as a factor")


## Only the staff: a plan's cards and casts never reach the base stats.
func test_cards_never_reach_the_base_stats() -> void:
	var bare: Dictionary = StatsScript.of_plan({"staff": CRYSTAL})
	var loaded: Dictionary = StatsScript.of_plan({"staff": CRYSTAL, "casts": [{"damage": 40.0, "mana": 30.0}], "cards": [&"fire", &"bolt"]})
	check_equal(loaded, bare, "the same with cards on it")
	check(not loaded.has(&"damage") and not loaded.has(&"mana"), "no worked-out damage or mana")
	check(StatsScript.of_plan({}).is_empty(), "no plan, no stats")


## Each stat better one way, said in words beside the arrow, never colour alone.
func test_each_base_stat_is_better_one_way_in_words() -> void:
	var new_one: Dictionary = StatsScript.of_staff(_staff(6, 2, 1.2, 0.4, 0.1, 120.0, 12.0, 3.0))
	var held: Dictionary = StatsScript.of_staff(_staff(5, 1, 1.0, 0.5, 0.0, 100.0, 12.0, 5.0))
	var rows: Array[Dictionary] = StatsScript.compare(new_one, held)
	check_equal(int(_row(rows, &"slots")["way"]), ItemStatsScript.BETTER, "more slots are better")
	check_equal(String(_row(rows, &"slots")["words"]), "+1 more", "said as more")
	check_equal(int(_row(rows, &"draw")["way"]), ItemStatsScript.BETTER, "more draw is better")
	check_equal(int(_row(rows, &"damage_mult")["way"]), ItemStatsScript.BETTER, "a bigger factor is better")
	check_equal(String(_row(rows, &"damage_mult")["words"]), "+0.2× more", "said as a factor")
	check_equal(int(_row(rows, &"cooldown")["way"]), ItemStatsScript.BETTER, "a shorter cooldown is better")
	check_equal(String(_row(rows, &"cooldown")["words"]), "-0.1s faster", "said as faster")
	check_equal(int(_row(rows, &"wind_up")["way"]), ItemStatsScript.WORSE, "a longer wind-up is worse")
	check_equal(String(_row(rows, &"wind_up")["words"]), "+0.1s slower", "said as slower")
	check_equal(int(_row(rows, &"max_mana")["way"]), ItemStatsScript.BETTER, "a bigger pool is better")
	check_equal(int(_row(rows, &"mana_regen")["way"]), ItemStatsScript.SAME, "the same regen")
	check_equal(int(_row(rows, &"spread")["way"]), ItemStatsScript.BETTER, "a tighter spread is better")
	check_equal(String(_row(rows, &"spread")["words"]), "-2° tighter", "said as tighter")
	for row: Dictionary in rows:
		check(String(row["words"]) != "", "%s: always words" % row["key"])
	check_equal(StatsScript.tally(rows), {"better": 6, "worse": 1}, "the tally")
	for row: Dictionary in StatsScript.compare(new_one, {}):
		check_equal(int(row["way"]), ItemStatsScript.NONE, "%s: nothing to compare, no arrow" % row["key"])


## Equip + move cards: the old cards in order as many as fit, the rest to the bag, empties skipped.
func test_moving_cards_keeps_their_order_and_bags_the_rest() -> void:
	var moved: Dictionary = CardMoveScript.plan([&"fire", &"", &"bolt", &"bolt", &"plus_two"], 3)
	check_equal(moved["onto"], [&"fire", &"bolt", &"bolt"] as Array[StringName], "in order, as many as fit")
	check_equal(moved["to_bag"], [&"plus_two"] as Array[StringName], "the rest to the bag")
	var roomy: Dictionary = CardMoveScript.plan([&"fire"], 6)
	check_equal(roomy["onto"], [&"fire"] as Array[StringName], "all fit")
	check((roomy["to_bag"] as Array).is_empty(), "nothing to the bag")
	check_equal(CardMoveScript.plan([&"fire"], 0)["to_bag"], [&"fire"] as Array[StringName], "no slots: all to the bag")


## Beside its anchor: to the right where it fits, else the left, kept inside its room.
func test_it_sits_beside_its_anchor_and_flips_to_stay_on_screen() -> void:
	var room := Rect2(0.0, 0.0, 640.0, 360.0)
	var right: Dictionary = PopoverScript.placed(Vector2(120.0, 100.0), Rect2(100.0, 50.0, 80.0, 12.0), room, 4.0)
	check_equal(int(right["side"]), PopoverScript.RIGHT, "room on the right")
	check_equal((right["rect"] as Rect2).position, Vector2(184.0, 50.0), "beside it, level with its top")
	var left: Dictionary = PopoverScript.placed(Vector2(120.0, 100.0), Rect2(500.0, 300.0, 120.0, 12.0), room, 4.0)
	check_equal(int(left["side"]), PopoverScript.LEFT, "no room on the right: the left")
	check_equal((left["rect"] as Rect2).position, Vector2(376.0, 260.0), "moved up to stay in the room")
	var squeezed: Dictionary = PopoverScript.placed(Vector2(200.0, 100.0), Rect2(20.0, 0.0, 280.0, 12.0), Rect2(0.0, 0.0, 320.0, 180.0), 4.0)
	check(room.encloses(squeezed["rect"] as Rect2), "never off the screen")
	check_equal((squeezed["rect"] as Rect2).end.x, 320.0, "pushed in from the edge with more room")


## Smooth: it unrolls and fades in over frames, its ring slides, then it rolls up and hides.
func test_it_unrolls_and_its_ring_slides() -> void:
	var popover: PopoverScript = own(PopoverScript.new()) as PopoverScript
	var actions: Array[Dictionary] = [{"word": "Equip"}, {"word": "Equip + move cards"}, {"word": "Swap hands", "enabled": false}]
	popover.fit_width(200.0)
	popover.show_popover({"title": "Keen Crystal staff", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), {}), "actions": actions}, Rect2(10.0, 10.0, 60.0, 12.0), Rect2(0.0, 0.0, 640.0, 360.0))
	check(popover.is_open() and popover.visible, "shown")
	check(popover.modulate.a < 0.01, "not in one jump")
	popover.step(1.0 / 60.0)
	check(popover.modulate.a > 0.0 and popover.modulate.a < 1.0, "fading in")
	for _frame in 30:
		popover.step(1.0 / 60.0)
	check(not popover.is_moving(), "settled")
	check_equal(popover.modulate.a, 1.0, "fully in")
	check(not popover.compact(), "wide: full labels")
	popover.focus_action(1)
	check(popover.is_moving(), "the ring slides, not jumps")
	for _frame in 30:
		popover.step(1.0 / 60.0)
	check_equal(popover.focused_action(), 1, "the second action focused")
	check(not popover.is_moving(), "the ring arrived")
	popover.hide_popover()
	popover.step(1.0 / 60.0)
	check(popover.visible, "rolling up, still seen")
	for _frame in 30:
		popover.step(1.0 / 60.0)
	check(not popover.visible, "hidden once rolled up")
	popover.fit_width(120.0)
	check(popover.compact(), "a quarter: short labels")


## Shown again while it rolls up, it eases on from where it is; told more while open, its height eases.
func test_a_change_while_shown_never_jumps() -> void:
	var popover: PopoverScript = own(PopoverScript.new()) as PopoverScript
	var room := Rect2(0.0, 0.0, 640.0, 360.0)
	var anchor := Rect2(10.0, 10.0, 60.0, 12.0)
	var short: Dictionary = {"title": "Keen Crystal staff", "actions": [{"word": "Equip"}] as Array[Dictionary]}
	popover.show_popover(short, anchor, room)
	for _frame in 30:
		popover.step(1.0 / 60.0)
	var low: float = popover.full_height()
	popover.hide_popover()
	for _frame in 3:
		popover.step(1.0 / 60.0)
	var fading: float = popover.modulate.a
	check(fading > 0.0 and fading < 1.0, "rolling up")
	popover.show_popover(short, anchor, room)
	check_equal(popover.modulate.a, fading, "shown again: on from where it was, not from nothing")
	for _frame in 30:
		popover.step(1.0 / 60.0)
	var tall: Dictionary = short.duplicate()
	tall["rows"] = StatsScript.compare(StatsScript.of_staff(CRYSTAL), {})
	popover.show_popover(tall, anchor, room)
	check(popover.full_height() > low, "more to show")
	check(popover.is_moving(), "its height eases to the new one")
	for _frame in 60:
		popover.step(1.0 / 60.0)
	check(not popover.is_moving(), "and arrives")


## No actions: nothing to focus, and a focus asked out of range is clamped.
func test_its_focus_stays_within_its_actions() -> void:
	var popover: PopoverScript = own(PopoverScript.new()) as PopoverScript
	popover.show_popover({"title": "Ember Ward"}, Rect2(10.0, 10.0, 60.0, 12.0), Rect2(0.0, 0.0, 640.0, 360.0))
	popover.focus_action(3)
	check_equal(popover.focused_action(), 0, "no actions: the first")
	popover.show_popover({"title": "Ember Ward", "actions": [{"word": "Wear"}, {"word": "Drop"}] as Array[Dictionary]}, Rect2(10.0, 10.0, 60.0, 12.0), Rect2(0.0, 0.0, 640.0, 360.0))
	popover.focus_action(99)
	check_equal(popover.focused_action(), 1, "past the last: the last")
	popover.focus_action(-1)
	check_equal(popover.focused_action(), 0, "before the first: the first")
