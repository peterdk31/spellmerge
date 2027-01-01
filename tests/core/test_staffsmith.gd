extends "res://tests/support/suite.gd"
## The Staffsmith (docs/milestones/staffsmith.md): places for built-in cards at a price that climbs without end, another
## card in a place, the last place taken out; which cards may come up, and that none comes by another way than paying;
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
	check_equal([meta.heartwood, staff.spent, staff.burned, staff.rolls, staff.places()], [1, _smith.price_of(0), 0, 1, 1], "paid, one card drawn")
	check(staff.numbers.built_in[0] != &"" and staff.wood == staff.numbers.built_in, "a card, and the wood knows it")
	check(staff.is_from(_staff()) and staff.saved_problem() == "", "the same staff, well made")
	check_equal(_act(meta, OpenPlaceRow.ID), GrowRow.SHORT, "the next costs more")
	check(meta.rack[PEG].equals(staff) and meta.heartwood == 1, "and nothing changed")


func test_another_card_is_another_and_its_price_is_gone() -> void:
	var meta: RunMeta = _meta(_staff())
	var spent: int = _open(meta, 2).spent
	var burned: int = 0
	for turn in 60:
		var before: Array[StringName] = meta.rack[PEG].numbers.built_in
		burned += _smith.another_price_of(meta.rack[PEG], 1)
		check_equal(_act(meta, AnotherCardRow.ID, 1), "", "another")
		var after: Array[StringName] = meta.rack[PEG].numbers.built_in
		if after[1] == before[1] or after[0] != before[0]:
			check(false, "%s became %s" % [before, after])
	check_equal([meta.rack[PEG].spent, meta.rack[PEG].burned, meta.heartwood], [spent, burned, 100000 - spent - burned], "paid apart")
	check_equal(_undo(meta), "", "as it was found")
	check_equal([meta.heartwood, meta.rack[PEG].places()], [100000 - burned, 0], "its places give their price back, the other cards theirs not")


func test_the_wood_remembers() -> void:
	var meta: RunMeta = _meta(_staff())
	var cards: Array[StringName] = _open(meta, 3).numbers.built_in
	check_equal([_act(meta, ClosePlaceRow.ID), _act(meta, ClosePlaceRow.ID)], ["", ""], "two taken out")
	check_equal(meta.rack[PEG].numbers.built_in, cards.slice(0, 1), "the last ones")
	check_equal(meta.heartwood, 100000 - _smith.price_of(0), "their price back")
	check_equal(_open(meta, 2).numbers.built_in, cards, "built again: the same cards")
	_undo(meta)
	check_equal(_open(meta, 3).numbers.built_in, cards, "nor is starting over a way to others")
	check_equal(meta.rack[PEG].rolls, 3, "three were drawn in all")


func test_the_same_dice_whatever_is_done_in_between() -> void:
	var one: RunMeta = _meta(_staff())
	var other: RunMeta = _meta(_staff())
	_open(one, 1)
	_act(one, AnotherCardRow.ID)
	_open(other, 1)
	_act(other, ClosePlaceRow.ID)
	_open(other, 1)
	_act(other, AnotherCardRow.ID)
	check_equal(other.rack[PEG].wood, one.rack[PEG].wood, "a reload or a detour changes no card")
	var kinds: Dictionary[StringName, bool] = {}
	for run_seed in range(1, 40):
		kinds[_open(_meta(_staff(run_seed)), 1).numbers.built_in[0]] = true
	check(kinds.size() > 12, "and each staff has its own: %d cards on 39" % kinds.size())


func test_the_cards_that_may_come_up() -> void:
	var ids: Array = _smith.cards_of(_registry).map(func(card: SpellComponent) -> StringName: return card.id)
	for card: StringName in [&"homing", &"plus_two", &"bigger", &"fire", &"water", &"echo", &"penta"]:
		check(ids.has(card), "%s does something on most" % card)
	for card: StringName in [&"broadside", &"spill", &"outbreak", &"sticky", &"on_hit", &"bolt"]:
		check(not ids.has(card), "%s never comes up" % card)
	var staff: KeptStaff = _open(_meta(_staff()), 1)
	var locked := RunMeta.new()
	for card: SpellComponent in _smith.cards_for(staff, 1, locked, _registry):
		check(ContentPool.is_unlocked(card.id, card.blueprint, locked), "%s is unlocked" % card.id)
	check(_smith.cards_for(staff, 1, locked, _registry).size() < ids.size(), "what the save has not found is left out")


func test_a_card_stands_twice_only_where_two_do_more() -> void:
	var staff: KeptStaff = _staff()
	staff.wood = [&"totem", &"fire", &"homing"] as Array[StringName]
	staff.numbers = staff.numbers.with_built_in(staff.wood.slice(0, 2))
	var ids: Array = _smith.cards_for(staff, 1, RunMeta.everything(), _registry).map(func(card: SpellComponent) -> StringName: return card.id)
	check_equal([ids.has(&"totem"), ids.has(&"fire"), ids.has(&"homing")], [false, false, true], "no second totem, not the one there now, a second Homing")
	check(_smith.cards_for(staff, 2, RunMeta.everything(), _registry).any(func(card: SpellComponent) -> bool: return card.id == &"fire"), "a second Fire in another place")


func test_rarer_cards_come_up_less_often() -> void:
	var drawn := PackedInt32Array([0, 0, 0, 0, 0])
	var staff: KeptStaff = _staff()
	for turn in 400:
		staff.rolls = turn
		drawn[ContentPool.tier_of(_registry.call("get_resource", &"spells", _smith.drawn(staff, 0, null, _registry)) as SpellComponent)] += 1
	check(drawn[0] > drawn[3] and drawn[1] > drawn[4] and drawn[0] + drawn[1] > 250, "by tier: %s" % drawn)


func test_what_he_will_not_do() -> void:
	for row: Array in [
		[_meta(_staff(1, &"wellspring")), OpenPlaceRow.ID, 0, 0, Staffsmith.FIXED],
		[_meta(_staff()), OpenPlaceRow.ID, 0, 1, GrowRow.NO_STAFF],
		[_meta(_staff()), AnotherCardRow.ID, 0, 0, Staffsmith.NO_PLACE],
		[_meta(_staff()), ClosePlaceRow.ID, 0, 0, Staffsmith.NO_PLACE],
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
	check(known.rack[PEG].numbers.built_in[0] != &"" and known.rack[PEG].burned == 0, "with a card")


func test_it_is_in_the_save_and_in_a_run_s_start() -> void:
	var save := SaveFile.new(SAVE_PATH)
	save.hang_staff(_staff())
	save.beat_boss(5, &"old_broom", 1000, 1)
	var meta: RunMeta = _meta(_staff(), 1000)
	_open(meta, 3)
	_act(meta, AnotherCardRow.ID, 1)
	_act(meta, ClosePlaceRow.ID)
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
	check_equal([hung.numbers.built_in, hung.wood, hung.numbers.slots], [[&"gone_card", &"homing"], [&"gone_card", &"homing"], 5], "the save's card stays")
	check(save.rehang_staff(known.rack[0].redrawn(0, &"fire", 0)), "another drawn for it")
	check_equal(save.meta().rack[0].numbers.built_in, [&"fire", &"homing"] as Array[StringName], "takes its place")


## Regression: a place taken out gave back what one costs now, not what was paid.
func test_a_place_gives_back_what_was_paid_for_it() -> void:
	var staff: KeptStaff = _staff().opened(&"homing", 7).grown(&"slots", 5.0, 60)
	var meta: RunMeta = _meta(staff, 0)
	check_equal(_act(meta, ClosePlaceRow.ID), "", "taken out")
	check_equal([meta.heartwood, meta.rack[PEG].spent, meta.rack[PEG].place_prices.size()], [7, 60, 0], "the 7 it cost then")


func test_a_record_from_before_him_is_a_staff_without() -> void:
	var record: Dictionary = _staff().to_record()
	for member: String in ["wood", "place_prices", "rolls", "burned"]:
		record.erase(member)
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
