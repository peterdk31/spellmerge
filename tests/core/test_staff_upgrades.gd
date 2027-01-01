extends "res://tests/support/suite.gd"
## Growing a staff on the hub's rack (kept staffs KS6, docs/milestones/kept-staffs.md, "Growing a staff"): the ladders as
## the plan has them, a rung for its price, never a unique one, and all given back when undone.

const PLACE: StringName = PropBase.PLACE_STAFF_RACK
## The staff the owner's wand is reached from, and that wand (the plan's table): slots, mana, mana a second, recharge.
const PLAIN: Array = [6, 120.0, 12.0, 0.6]
const WAND: Array = [25, 870.0, 720.0, 0.1]
const GROWS: Array[StringName] = [&"slots", &"max_mana", &"mana_regen", &"cooldown"]

var _registry: Node


func before_each() -> void:
	_registry = root.get_node("Registry")


func _staff(id: StringName, numbers: Array) -> KeptStaff:
	var staff := KeptStaff.new()
	staff.id = id
	staff.numbers = StaffNumbers.new()
	for at in GROWS.size():
		staff.numbers.set(GROWS[at], numbers[at])
	staff.numbers.damage_mult = 2.4
	return staff


func _meta(staff: KeptStaff, heartwood: int) -> RunMeta:
	var meta := RunMeta.new()
	meta.hang(staff)
	meta.set_heartwood(heartwood)
	return meta


func _act(meta: RunMeta, row: StringName, peg: int = 0) -> String:
	return PlaceRow.find(_registry, PLACE, row).apply(meta, peg)


func test_the_ladders_are_sound() -> void:
	var upgrades: StaffUpgrades = StaffUpgrades.of(_registry)
	check_equal(upgrades.problems(), PackedStringArray(), "the file")
	check_equal(upgrades.ladders.map(func(ladder: StaffLadder) -> StringName: return ladder.field), GROWS + ([&"damage_mult"] as Array[StringName]), "these grow")
	var limits: Dictionary = StaffBase.new().ranges()
	for ladder in upgrades.ladders:
		for rung in ladder.rungs:
			check(rung >= limits[String(ladder.field)].x and rung <= limits[String(ladder.field)].y, "%s %s is a staff's" % [ladder.field, rung])
	check_equal(upgrades.ladders[0].rungs[-1], 40.0, "as many slots as the panels show")


func test_the_owner_s_wand_costs_what_the_plan_says() -> void:
	var meta: RunMeta = _meta(_staff(&"moon", PLAIN), 5000)
	for at in GROWS.size():
		var row := StringName("grow_%s" % GROWS[at])
		while (meta.rack[0].numbers.value_of(GROWS[at]) < WAND[at]) if GROWS[at] != &"cooldown" else (meta.rack[0].numbers.cooldown > WAND[at]):
			if _act(meta, row) != "":
				check(false, "%s stopped at %s" % [row, meta.rack[0].numbers])
				return
	check_equal([meta.rack[0].spent, meta.heartwood], [1819, 5000 - 1819], "all of it")
	check_equal(meta.rack[0].numbers.damage_mult, 2.4, "its damage untouched")
	check_equal(_act(meta, UngrowRow.ID), "", "undone")
	check(meta.rack[0].equals(_staff(&"moon", PLAIN)) and meta.heartwood == 5000, "as it was found, every bit given back")
	check_equal(_act(meta, UngrowRow.ID), UngrowRow.NOTHING, "once")


## The owner, 2027-01-01: damage too, "for a lot of Heartwood": any staff passes the best ever found (x2.6), and that alone
## costs more than all the rest of the owner's wand.
func test_damage_grows_past_the_best_found_for_a_lot() -> void:
	var staff: KeptStaff = _staff(&"moon", PLAIN)
	staff.numbers.damage_mult = 1.0
	var meta: RunMeta = _meta(staff, 5000)
	var costs: Dictionary = {}
	while _act(meta, &"grow_damage_mult") == "":
		costs[roundi(meta.rack[0].numbers.damage_mult * 100.0)] = meta.rack[0].spent
	check_equal([costs[240], costs[260], costs[300]], [1505, 1920, 2950], "what the plan says")
	check_equal(_act(meta, &"grow_damage_mult"), GrowRow.TOP, "and there it ends")
	check_equal([meta.rack[0].numbers.slots, meta.rack[0].found_numbers().damage_mult], [6, 1.0], "nothing else of it")
	check_equal(_act(meta, UngrowRow.ID), "", "undone")
	check_equal([meta.rack[0].numbers.damage_mult, meta.heartwood], [1.0, 5000], "as it was found, every bit given back")


## Regression: a rolled staff's 0.30000000000000004 s is the rung 0.3, which cost 25 Heartwood and changed nothing.
func test_a_rolled_number_on_a_rung_goes_to_the_next() -> void:
	for ladder: StaffLadder in StaffUpgrades.of(_registry).ladders:
		for at in ladder.rungs.size():
			for near: float in [snappedf(ladder.rungs[at], 0.05), ladder.rungs[at] + 1e-12, ladder.rungs[at] - 1e-12]:
				if is_equal_approx(near, ladder.rungs[at]):
					check_equal(ladder.next_after(near), at + 1 if at + 1 < ladder.rungs.size() else -1, "%s past %s" % [ladder.field, ladder.rungs[at]])


func test_what_cannot_grow_says_why_and_changes_nothing() -> void:
	for case: Array in [
		[_meta(_staff(&"moon", PLAIN), 5), &"grow_slots", 0, GrowRow.SHORT],
		[_meta(_staff(&"moon", [40, 120.0, 12.0, 0.6]), 5000), &"grow_slots", 0, GrowRow.TOP],
		[_meta(_staff(&"wellspring", PLAIN), 5000), &"grow_slots", 0, GrowRow.FIXED],
		[_meta(_staff(&"moon", PLAIN), 5000), &"grow_slots", 1, GrowRow.NO_STAFF],
		[_meta(_staff(&"moon", PLAIN), 5000), &"grow_slots", -1, GrowRow.NO_STAFF],
		[_meta(_staff(&"moon", PLAIN), 5000), UngrowRow.ID, 7, GrowRow.NO_STAFF],
	]:
		var before: RunMeta = (case[0] as RunMeta).copy()
		check_equal(_act(case[0], case[1], case[2]), case[3], "%s of peg %d" % [case[1], case[2]])
		check(before.equals(case[0]), "nothing changed")
