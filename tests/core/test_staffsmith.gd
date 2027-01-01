extends "res://tests/support/suite.gd"
## The Staffsmith (docs/milestones/staffsmith.md): places for built-in cards at a price that climbs without end, another
## card in a place; which cards may come up, and that undoing it all gives everything back and no card for nothing;
## what is kept of it in the save, in a run's start and in a staff's bytes, and that a staff casts with it.

const SAVE_PATH: String = "user://test_staffsmith.cfg"
const PEG: int = 0

var _registry: Node
var _smith: Staffsmith


func before_each() -> void:
	_registry = root.get_node("Registry")
	_smith = Staffsmith.of(_registry)
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func _staff(run_seed: int = 77, id: StringName = &"moon") -> KeptStaff:
	var staff := KeptStaff.new()
	staff.id = id
	staff.numbers = StaffNumbers.new()
	staff.run_seed = run_seed
	return staff


## The hub with `staff` on the rack and everything unlocked.
func _meta(staff: KeptStaff, heartwood: int = 100000) -> RunMeta:
	var meta := RunMeta.everything()
	meta.hang(staff)
	meta.set_heartwood(heartwood)
	return meta


func _act(meta: RunMeta, row: StringName, at: int = 0, peg: int = PEG) -> String:
	return PlaceRow.find(_registry, Staffsmith.PLACE, row).apply(meta, Staffsmith.arg_of(peg, at))


## `meta`'s staff with `count` places opened.
func _open(meta: RunMeta, count: int) -> KeptStaff:
	for at in count:
		check_equal(_act(meta, OpenPlaceRow.ID), "", "place %d" % at)
	return meta.rack[PEG]


## The rack's own undoing of all that was spent on the staff.
func _undo(meta: RunMeta) -> String:
	return PlaceRow.find(_registry, PropBase.PLACE_STAFF_RACK, UngrowRow.ID).apply(meta, PEG)


func test_his_file_is_sound() -> void:
	check(_smith != null and _smith.problems().is_empty(), "the file: %s" % _smith.problems())
	check_equal(_smith.place, Staffsmith.PLACE, "his place")


func test_each_place_costs_far_more_than_the_one_before_and_none_is_the_last() -> void:
	for at in range(1, StaffNumbers.MOST_BUILT_IN):
		var before: int = _smith.price_of(at - 1)
		check(_smith.price_of(at) >= before * 2 or before > RunMeta.MAX_RUNEDUST, "place %d: %d after %d" % [at, _smith.price_of(at), before])
	check(_smith.price_of(StaffNumbers.MOST_BUILT_IN - 1) > RunMeta.MAX_RUNEDUST, "what is read of a staff is never the limit: the Heartwood is")


func test_a_place_is_paid_for_and_holds_a_card() -> void:
	var meta: RunMeta = _meta(_staff(), _smith.price_of(0) + 1)
	check_equal(_act(meta, OpenPlaceRow.ID), "", "opened")
	var staff: KeptStaff = meta.rack[PEG]
	check_equal([meta.heartwood, staff.spent, staff.draws, staff.places()], [1, _smith.price_of(0), PackedInt32Array([1]), 1], "paid, one card drawn")
	check(staff.numbers.built_in[0] != &"", "a card")
	check(staff.is_from(_staff()) and staff.saved_problem() == "", "the same staff, well made")
	check_equal(_act(meta, OpenPlaceRow.ID), GrowRow.SHORT, "the next costs more")
	check(meta.rack[PEG].equals(staff) and meta.heartwood == 1, "and nothing changed")


func test_another_card_is_another_and_all_of_it_comes_back() -> void:
	var meta: RunMeta = _meta(_staff())
	var spent: int = _open(meta, 2).spent
	for turn in 60:
		var before: Array[StringName] = meta.rack[PEG].numbers.built_in
		spent += _smith.another_price_of(meta.rack[PEG], 1)
		check_equal(_act(meta, AnotherCardRow.ID, 1), "", "another")
		var after: Array[StringName] = meta.rack[PEG].numbers.built_in
		if after[1] == before[1] or after[0] != before[0]:
			check(false, "%s became %s" % [before, after])
	check_equal([meta.rack[PEG].spent, meta.heartwood], [spent, 100000 - spent], "paid")
	check_equal(_undo(meta), "", "as it was found")
	check(meta.heartwood == 100000 and meta.rack[PEG].equals(_staff()), "nothing is wasted, and it is the staff it was")


## The cards in place 0 of a new staff: the first, then `count` others.
func _row_of_cards(meta: RunMeta, count: int) -> Array[StringName]:
	var cards: Array[StringName] = [_open(meta, 1).numbers.built_in[0]]
	for turn in count:
		_act(meta, AnotherCardRow.ID)
		cards.append(meta.rack[PEG].numbers.built_in[0])
	return cards


## With everything given back, draws that went on after an undo would be free without end.
func test_undoing_is_no_way_to_another_card() -> void:
	var meta: RunMeta = _meta(_staff())
	var cards: Array[StringName] = _row_of_cards(meta, 6)
	for count: int in [6, 2, 4]:
		_undo(meta)
		check_equal(_row_of_cards(meta, count), cards.slice(0, count + 1), "the same cards in the same order")
		check_equal(100000 - meta.heartwood, _smith.price_of(0) + count * _smith.another_price_of(meta.rack[PEG], 0), "for the same Heartwood")


func test_a_place_s_row_of_cards_is_its_own() -> void:
	var one: RunMeta = _meta(_staff())
	var other: RunMeta = _meta(_staff())
	_open(one, 2)
	_act(one, AnotherCardRow.ID, 0)
	_act(one, AnotherCardRow.ID, 1)
	_open(other, 2)
	_act(other, AnotherCardRow.ID, 1)
	_act(other, AnotherCardRow.ID, 0)
	check_equal(other.rack[PEG].numbers.built_in, one.rack[PEG].numbers.built_in, "whichever is drawn for first")
	var kinds: Dictionary[StringName, bool] = {}
	for run_seed in range(1, 40):
		kinds[_open(_meta(_staff(run_seed)), 1).numbers.built_in[0]] = true
	check(kinds.size() > 12, "and each staff has its own: %d cards on 39" % kinds.size())


func test_the_cards_that_may_come_up() -> void:
	var ids: Array = _smith.cards_of(_registry).map(func(card: SpellComponent) -> StringName: return card.id)
	for card: StringName in [&"homing", &"plus_two", &"bigger", &"fire", &"water", &"echo", &"penta", &"pierce", &"bounce", &"chain"]:
		check(ids.has(card), "%s may come up" % card)
	for card: StringName in [&"broadside", &"spill", &"outbreak", &"sticky", &"on_hit", &"bolt"]:
		check(not ids.has(card), "%s never comes up" % card)
	var staff: KeptStaff = _open(_meta(_staff()), 1)
	var locked := RunMeta.new()
	for card: SpellComponent in _smith.cards_for(staff, 1, locked, _registry):
		check(ContentPool.is_unlocked(card.id, card.blueprint, locked), "%s is unlocked" % card.id)
	check(_smith.cards_for(staff, 1, locked, _registry).size() < ids.size(), "what the save has not found is left out")


func test_a_card_stands_twice_only_where_two_do_more() -> void:
	var staff: KeptStaff = _staff()
	staff = staff.opened(&"totem", 0).opened(&"water", 0).opened(&"mirror", 0).opened(&"point_blank", 0).opened(&"homing", 0).opened(&"echo", 0)
	var ids: Array = _smith.cards_for(staff, 5, RunMeta.everything(), _registry).map(func(card: SpellComponent) -> StringName: return card.id)
	for once: StringName in [&"totem", &"water", &"mirror", &"point_blank"]:
		check(not ids.has(once), "no second %s" % once)
	check(not ids.has(&"echo"), "not the one there now")
	check(ids.has(&"homing"), "a second Homing")


func test_rarer_cards_come_up_less_often() -> void:
	var drawn := PackedInt32Array([0, 0, 0, 0, 0])
	var staff: KeptStaff = _staff().opened(&"", 0)
	for turn in 1500:
		staff.draws[0] = turn + 1
		drawn[ContentPool.tier_of(_registry.call("get_resource", &"spells", _smith.drawn(staff, 0, null, _registry)) as SpellComponent)] += 1
	var of_tier := PackedInt32Array([0, 0, 0, 0, 0])
	for card: SpellComponent in _smith.cards_of(_registry):
		of_tier[ContentPool.tier_of(card)] += 1
	# How often one card of a tier came up, against one of the commonest.
	var common: float = float(drawn[0]) / of_tier[0]
	for tier in [3, 4]:
		var share: float = float(drawn[tier]) / of_tier[tier] / common
		check(share > 0.1 and share < 0.7, "a card of tier %d: %.2f of a common one's times, %.2f by its weight" % [tier, share, _smith.weights[tier] / _smith.weights[0]])


func test_what_he_will_not_do() -> void:
	for row: Array in [
		[_meta(_staff(1, &"wellspring")), OpenPlaceRow.ID, 0, 0, Staffsmith.FIXED],
		[_meta(_staff()), OpenPlaceRow.ID, 0, 1, GrowRow.NO_STAFF],
		[_meta(_staff()), AnotherCardRow.ID, 0, 0, Staffsmith.NO_PLACE],
		[_meta(_staff(), 0), OpenPlaceRow.ID, 0, 0, GrowRow.SHORT],
	]:
		var before: RunMeta = (row[0] as RunMeta).copy()
		check_equal(_act(row[0], row[1], row[2], row[3]), row[4], "%s" % row[1])
		check((row[0] as RunMeta).equals(before), "nothing changed")
	check(PlaceRow.find(_registry, Staffsmith.PLACE, OpenPlaceRow.ID).apply(_meta(_staff()), -1) != "", "nor with what is no arg")


func test_a_card_the_game_has_lost_leaves_its_place_to_fill_for_nothing() -> void:
	var index: PackedStringArray = RunMeta.index_of(_registry)
	var meta: RunMeta = _meta(_staff())
	var cards: Array[StringName] = _open(meta, 2).numbers.built_in
	index.remove_at(index.find(String(cards[0])))
	var known: RunMeta = meta.known_in(index)
	check_equal(known.rack[PEG].numbers.built_in, [&"", cards[1] if cards[1] != cards[0] else &""] as Array[StringName], "the place stays, empty")
	check(known.rack[PEG].saved_problem() == "" and not known.to_bytes(index).is_empty(), "and goes along")
	known.set_heartwood(0)
	check_equal(_act(known, AnotherCardRow.ID), "", "filled for nothing")
	check(known.rack[PEG].numbers.built_in[0] != &"" and known.rack[PEG].spent == meta.rack[PEG].spent, "with a card")


func test_it_is_in_the_save_and_in_a_run_s_start() -> void:
	var save := SaveFile.new(SAVE_PATH)
	save.hang_staff(_staff())
	save.beat_boss(5, &"old_broom", 1000, 1)
	var meta: RunMeta = _meta(_staff(), 1000)
	_open(meta, 3)
	_act(meta, AnotherCardRow.ID, 1)
	var staff: KeptStaff = meta.rack[PEG]
	check(save.rehang_staff(staff) and save.rehang_staff(staff), "written, and told twice no dearer")
	var kept: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(kept.rack[0].equals(staff), "the same: %s" % kept.rack[0])
	check_equal(kept.heartwood, meta.heartwood, "as much Heartwood as the hub has")
	var index: PackedStringArray = RunMeta.index_of(_registry)
	var back := RunMeta.new()
	var bytes: PackedByteArray = meta.to_bytes(index)
	check_equal(back.decode_at(bytes, 0, index), "", "a run's start read")
	check(back.equals(meta) and RunMeta.new().check_at(bytes, 0) == "", "the same")


## Regression: growing a staff wrote away the save's built-in card this build does not know.
func test_growing_keeps_a_card_this_build_does_not_know() -> void:
	var save := SaveFile.new(SAVE_PATH)
	save.hang_staff(_staff().opened(&"gone_card", 40).opened(&"homing", 95))
	save.beat_boss(5, &"old_broom", 1000, 1)
	var known: RunMeta = RunMeta.new()
	known.hang(save.meta().rack[0])
	known = known.known_in(RunMeta.index_of(_registry))
	check_equal(known.rack[0].numbers.built_in, [&"", &"homing"] as Array[StringName], "the hub has an empty place")
	check(save.rehang_staff(known.rack[0].grown(&"slots", 5.0, 5)), "grown")
	var hung: KeptStaff = save.meta().rack[0]
	check_equal([hung.numbers.built_in, hung.numbers.slots], [[&"gone_card", &"homing"], 5], "the save's card stays")
	check(save.rehang_staff(known.rack[0].redrawn(0, &"fire", 0)), "another drawn for it")
	check_equal(save.meta().rack[0].numbers.built_in, [&"fire", &"homing"] as Array[StringName], "takes its place")


func test_a_record_from_before_him_is_a_staff_without() -> void:
	var record: Dictionary = _staff().to_record()
	record.erase("draws")
	(record["numbers"] as Dictionary).erase("built_in")
	var read: KeptStaff = KeptStaff.of_record(record, {} as Dictionary[StringName, StringName])
	check(read != null and read.equals(_staff()), "as it was")


func test_a_staff_carries_them_wherever_its_numbers_go() -> void:
	var numbers: StaffNumbers = StaffNumbers.new().with_built_in([&"homing", &"", &"fire"] as Array[StringName])
	numbers.name = "Quick Moon staff"
	check(not numbers.same_as(numbers.with_built_in([])) and numbers.with_value(&"slots", 9.0).built_in == numbers.built_in, "told apart, and grown with them")
	var loadout := PlayerLoadout.new()
	check(loadout.add_staff(0, &"moon", [] as Array[StringName]) and loadout.set_staff_rolled(0, numbers), "a loadout takes it")
	var bytes: PackedByteArray = PackedByteArray()
	loadout.encode_into(bytes)
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read")
	check(read.staff_rolled(0).same_as(numbers), "the same")
	for cut in range(1, bytes.size()):
		if PlayerLoadout.new().decode_at(bytes.slice(0, cut), 0) == "":
			check(false, "cut at %d it is refused" % cut)
	var ground := GroundLoadout.new()
	ground.room = &"hub"
	check(ground.add_item(&"staff", &"moon", "", 1, Vector2.ZERO, 0.0, [] as Array[StringName], 1, PackedInt32Array(), [] as Array[StringName], numbers), "and the ground")
	bytes = PackedByteArray()
	ground.encode_into(bytes)
	var lies := GroundLoadout.new()
	check_equal(lies.decode_at(bytes, 0), "", "read")
	check(lies.rolled_of(0).same_as(numbers), "the same")
	check(not loadout.set_staff_rolled(0, numbers.with_built_in([&"no/id"] as Array[StringName])), "what is no id goes nowhere")


func test_a_staff_casts_with_them_after_its_own() -> void:
	var head := ItemKinds.content(ItemKinds.STAFF, &"moon", _registry) as StaffBase
	var own: int = head.built_in.size()
	var stack: ItemStack = ItemStack.of_rolled(head, StaffNumbers.new().with_built_in([&"homing", &"", &"homing"] as Array[StringName]))
	var made: StaffBase = stack.as_staff()
	check_equal(made.built_in.slice(own).map(func(graft: CardGraft) -> StringName: return graft.card), [&"homing", &"homing"], "each, an empty place none")
	check_equal(head.built_in.size(), own, "the content's staff is as it was")
	var spell: CompiledSpell = (root.get_node("Spells").call(&"compile_staff", [&"bolt"] as Array[StringName], made, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase]) as CompiledStaff).casts[0].group.spells[0]
	check_equal(spell.modifier_ids.count(&"homing"), 2, "and both are on its bolt (%s)" % [spell.modifier_ids])


## Regression: a continued run kept a built-in card's old name, which no card has.
func test_a_continued_run_has_a_renamed_card_by_its_name_now() -> void:
	var stack: ItemStack = ItemStack.of_rolled(ItemKinds.content(ItemKinds.STAFF, &"moon", _registry) as StaffBase, StaffNumbers.new().with_built_in([&"scattershot", &"gone_card", &"homing"] as Array[StringName]))
	check(KnownItems.settle(stack, _registry), "a staff still")
	check_equal(stack.rolled.built_in, [&"spray", &"", &"homing"] as Array[StringName], "the new name, and an empty place for one that is gone")


## Regression: a second Point Blank was drawn and paid for, and the shortest of two alike is the same.
func test_every_second_card_that_may_come_up_changes_the_spell() -> void:
	var bolts: Array[StringName] = [&"bolt", &"pulse", &"beam", &"field"]
	for card: SpellComponent in _smith.cards_of(_registry):
		if Staffsmith.is_once(card):
			continue
		var more: bool = false
		for bolt: StringName in bolts:
			more = more or _numbers_with(bolt, card.id, 1) != _numbers_with(bolt, card.id, 2)
		check(more, "a second %s changes nothing" % card.id)


## Every number of the spell of `carrier` from a staff with `count` of `card` built in, but what the cast costs and which cards
## are on it.
func _numbers_with(carrier: StringName, card: StringName, count: int) -> Dictionary:
	var staff := StaffBase.new()
	staff.slots = 4
	var built: Array[CardGraft] = []
	for copy in count:
		built.append(CardGraft.every(card))
	staff.built_in = built
	var made := root.get_node("Spells").call(&"compile_staff", [carrier] as Array[StringName], staff) as CompiledStaff
	var spell: CompiledSpell = made.casts[0].group.spells[0]
	var out: Dictionary = {"wind_up": made.casts[0].group.wind_up, "spells": made.casts[0].group.spells.size(), "stagger": spell.hit.stagger}
	for property: Dictionary in spell.get_property_list():
		var value: Variant = spell.get(property["name"])
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_VECTOR2] and not String(property["name"]).contains("mana"):
			out[property["name"]] = value
	return out
