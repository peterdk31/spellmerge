extends "res://tests/support/relic_rig.gd"
## Relic slots (the owner, 2026-12-07: "2 relic slots for now", up to 10 by meta progression; "Only
## equipped"; gameplay/actor/inventory.gd, "Relic slots"): a relic taken is worn in a free slot, else
## carried in the bag doing nothing; only the worn ones do anything (their wards, grafts and plans);
## a relic is worn and taken off by the inventory's commands, a dropped one comes off; the slots' count
## is the run's rule, carried in a loadout with what they wear, and snapshotted.

const RELICS: StringName = &"relics"
const FIRE: StringName = &"ember_ward"
const FROST: StringName = &"rime_ward"
const SPARK: StringName = &"spark_ward"
const SEED: StringName = &"splitting_seed"
const ImpData := preload("res://content/enemies/ember_imp/ember_imp.tres")

var _refused: Array[String] = []


func before_each() -> void:
	super.before_each()
	_refused.clear()
	_world.bus.inventory_refused.connect(func(_player: int, reason: String) -> void: _refused.append(reason))


func _take(body: Actor, id: StringName) -> void:
	check(body.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)


func _worn(words: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for word in words.split(" ", false):
		out.append(StringName(word) if word != "-" else &"")
	return out


func _bits(elements: Array[StringName]) -> int:
	var out: int = 0
	for element: StringName in elements:
		out |= RelicBase.bit_of(element)
	return out


func test_a_relic_taken_fills_a_free_slot_else_waits_in_the_bag() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	check_equal(inventory.relic_slots(), SessionRules.RELIC_SLOTS, "two slots by default")
	_take(body, FIRE)
	_take(body, FROST)
	_take(body, SPARK)
	check_equal(inventory.worn_relics(), _worn("ember_ward rime_ward"), "the first two worn, in the order taken")
	check_equal(inventory.copies(RELICS), 3, "all three held in the bag")
	check_equal(inventory.worn_count(SPARK), 0, "the third is carried, not worn")
	check_equal(_world.combat.wards_of(body), _bits([&"fire", &"frost"]), "only the worn ones ward")
	check(not inventory.in_use(RELICS, SPARK) and inventory.in_use(RELICS, FIRE), "only a worn relic is in use")
	check(inventory.in_use(&"potions", &"anything"), "a kind that is never worn always is")


func test_wearing_swaps_into_the_bag_and_taking_off_stops_it() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	_take(body, FIRE)
	_take(body, FROST)
	_take(body, SPARK)
	var worn_told: Array[int] = [0]
	inventory.worn_changed.connect(func() -> void: worn_told[0] += 1)
	check_equal(inventory.wear_relic(0, SPARK), Inventory.Refusal.NONE, "the spark ward worn in the first slot")
	check_equal(inventory.worn_relics(), _worn("spark_ward rime_ward"), "the ember ward back in the bag")
	check_equal(_world.combat.wards_of(body), _bits([&"lightning", &"frost"]), "the wards follow at once")
	check(worn_told[0] > 0, "told")
	check_equal(inventory.wear_relic(Inventory.NO_RELIC_SLOT, FIRE), Inventory.Refusal.SLOTS_FULL, "no free slot: refused")
	check_equal(inventory.wear_relic(2, FIRE), Inventory.Refusal.NO_SLOT, "a slot it has not: refused")
	check_equal(inventory.wear_relic(1, SPARK), Inventory.Refusal.NO_ITEM, "its one copy is worn already: refused")
	check_equal(inventory.wear_relic(0, &"nothing"), Inventory.Refusal.NO_ITEM, "one it holds none of: refused")
	check_equal(inventory.worn_relics(), _worn("spark_ward rime_ward"), "nothing refused changed anything")
	check_equal(inventory.wear_relic(0, SPARK), Inventory.Refusal.NONE, "wearing what is worn there changes nothing")
	check_equal(inventory.take_off_relic(1), Inventory.Refusal.NONE, "the rime ward taken off")
	check_equal(_world.combat.wards_of(body), _bits([&"lightning"]), "and frost hurts again")
	check_equal(inventory.take_off_relic(1), Inventory.Refusal.NO_ITEM, "an empty slot: refused")
	check_equal(inventory.take_off_relic(-1), Inventory.Refusal.NO_SLOT, "no slot: refused")
	check_equal(inventory.wear_relic(Inventory.NO_RELIC_SLOT, FIRE), Inventory.Refusal.NONE, "the first free slot")
	check_equal(inventory.worn_relics(), _worn("spark_ward ember_ward"), "worn there")
	check_equal(inventory.copies(RELICS), 3, "nothing came or went")


func test_a_worn_relic_dropped_or_taken_comes_off() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	_take(body, FIRE)
	_take(body, FIRE)
	_take(body, FROST)
	check_equal(inventory.worn_relics(), _worn("ember_ward ember_ward"), "two copies, each its slot")
	check_equal(inventory.drop(RELICS, FIRE), Inventory.Refusal.NONE, "one dropped")
	check_equal(inventory.worn_relics(), _worn("ember_ward -"), "its last slot emptied")
	check(inventory.take(RELICS, FIRE), "the other taken out")
	check_equal(inventory.worn_relics(), _worn("- -"), "none worn")
	check_equal(_world.combat.wards_of(body), 0, "and none wards: the rime ward in the bag does nothing")


## The owner's bug of 2026-12-29: relics past the slots were put on d-pad arms where they could do nothing.
func test_a_relic_is_on_a_d_pad_arm_only_while_worn() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	for id: StringName in [&"glimmer_cape", FIRE, &"thistledown", &"pocket_watch"]:
		_take(body, id)
	check_equal(_arms(inventory), _worn("glimmer_cape - - -"), "of three active relics, the worn one alone has an arm")
	inventory.wear_relic(1, &"thistledown")
	check_equal(_arms(inventory), _worn("glimmer_cape thistledown - -"), "put on, it takes the first free arm")
	check_equal(_refused, ["Relic slots full. Swap in Equipment.", "Relic slots full. Swap in Equipment."] as Array[String], "told of each taken with the slots full")
	inventory.bind_quick(2, RELICS, &"glimmer_cape")
	inventory.wear_relic(0, &"pocket_watch")
	check_equal(_arms(inventory), _worn("- thistledown pocket_watch -"), "swapped, the watch is where the cape was, not on the first free arm")
	inventory.wear_relic(0, FIRE)
	check_equal(_arms(inventory), _worn("- thistledown - -"), "a passive one in its place takes no arm")
	inventory.wear_relic(0, &"pocket_watch")
	check_equal(_arms(inventory), _worn("pocket_watch thistledown - -"), "back in a passive one's place: the first free arm")
	inventory.bind_quick(3, RELICS, &"pocket_watch")
	_take(body, &"pocket_watch")
	inventory.take(RELICS, &"pocket_watch")
	check_equal(_arms(inventory), _worn("- thistledown - pocket_watch"), "one of two copies gone: the worn one keeps its arm")
	inventory.take(RELICS, &"pocket_watch")
	check_equal(_arms(inventory), _worn("- thistledown - pocket_watch"), "none left: it stays on its arm, as any item does")
	_take(body, FROST)
	_take(body, &"pocket_watch")
	check_equal(_arms(inventory), _worn("- thistledown - -"), "taken again with the slots full: not worn, so on no arm")


## A loadout made while unworn relics could be bound (before 2026-12-29) is put right as it is taken; one that
## says nothing of what is worn has its relics worn and put on free arms.
func test_a_loadouts_unworn_relics_are_on_no_arm() -> void:
	for said: bool in [true, false]:
		var loadout := PlayerLoadout.new()
		loadout.add_stack(RELICS, &"glimmer_cape", 1)
		loadout.add_stack(RELICS, &"thistledown", 1)
		loadout.add_stack(RELICS, &"pocket_watch", 1)
		loadout.set_quick(0, RELICS, &"pocket_watch")
		loadout.set_quick(2, RELICS, &"glimmer_cape")
		if said:
			loadout.set_worn(_worn("glimmer_cape thistledown"))
		var body: Actor = _wizard([&"bolt"])
		body.inventory.wear_loadout(loadout, _world.registry)
		check_equal(body.inventory.worn_relics(), _worn("glimmer_cape thistledown"), "two worn")
		check(body.inventory.quick_slot_of(RELICS, &"pocket_watch") == Inventory.NO_QUICK, "the unworn one on no arm")
		check_equal(body.inventory.quick_id(2), &"glimmer_cape", "the worn one where it was bound")
		check_equal(body.inventory.quick_slot_of(RELICS, &"thistledown") != Inventory.NO_QUICK, not said, "worn now, it takes a free arm")
	var full := PlayerLoadout.new()
	for id: StringName in [&"glimmer_cape", &"thistledown", &"pocket_watch", &"singing_glass"]:
		full.add_stack(RELICS, id, 1)
	for arm in 4:
		full.set_quick(arm, RELICS, [&"pocket_watch", &"singing_glass", &"glimmer_cape", &""][arm])
	full.add_stack(&"potions", &"healing", 1)
	full.set_quick(3, &"potions", &"healing")
	var other: Actor = _wizard([&"bolt"])
	other.inventory.wear_loadout(full, _world.registry)
	check_equal(_arms(other.inventory), _worn("thistledown - glimmer_cape healing"), "every arm taken: the unworn leave theirs first, then the worn takes one")


func _arms(inventory: Inventory) -> Array[StringName]:
	var out: Array[StringName] = []
	for slot in Inventory.QUICK_SLOTS:
		out.append(inventory.quick_id(slot))
	return out


func test_only_worn_relics_shape_the_spells() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	_take(body, FIRE)
	_take(body, FROST)
	_take(body, SEED)
	check_equal(inventory.relic_effects().key, "", "the seed in the bag grafts nothing")
	var unworn: int = _shots_of_cast(body)[0]
	check_equal(inventory.wear_relic(1, SEED), Inventory.Refusal.NONE, "the seed worn")
	check_equal(inventory.relic_effects().key, String(SEED), "now it shapes the staffs")
	_world.run(120, false)
	var worn: int = _shots_of_cast(body)[0]
	check(worn > unworn, "its casts split: %d shots, %d without" % [worn, unworn])
	check(inventory.plan_of(0).size() > 0, "the builder's plan is told")


func test_the_slots_are_the_runs_rule_and_kept_in_range() -> void:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = 1
	var hands: Array[StaffBase] = [staff, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	body.sim = Sim.new()
	body.sim.rules.relic_slots = 4
	_world.add(body)
	body.inventory.registry = _world.registry
	var inventory: Inventory = body.inventory
	check_equal(inventory.relic_slots(), 4, "the run's rule: four slots")
	for id: StringName in [FIRE, FROST, SPARK, SEED]:
		_take(body, id)
	check_equal(inventory.worn_relics(), _worn("ember_ward rime_ward spark_ward splitting_seed"), "all four worn")
	inventory.set_relic_slots(2)
	check_equal(inventory.worn_relics(), _worn("ember_ward rime_ward"), "fewer slots take off what was past them")
	check_equal(_world.combat.wards_of(body), _bits([&"fire", &"frost"]), "and what it did")
	inventory.set_relic_slots(0)
	check_equal(inventory.relic_slots(), 1, "never fewer than one")
	inventory.set_relic_slots(99)
	check_equal(inventory.relic_slots(), SessionRules.MOST_RELIC_SLOTS, "never more than the most")
	var rules := SessionRules.new()
	rules.relic_slots = 0
	check_equal(rules.relic_slot_count(), 1, "the rule read within its range")
	var bytes := PackedByteArray()
	rules.relic_slots = 11
	rules.encode_into(bytes)
	check(SessionRules.new().decode_at(bytes, 0) != "", "a header past the most is refused")


func test_a_loadout_carries_what_is_worn() -> void:
	var body: Actor = _wizard([&"bolt"])
	var inventory: Inventory = body.inventory
	_take(body, FIRE)
	_take(body, FROST)
	_take(body, SPARK)
	inventory.take_off_relic(0)
	var loadout: PlayerLoadout = inventory.loadout()
	check(loadout.worn_said(), "it says what is worn")
	check_equal(loadout.worn(), _worn("- rime_ward"), "by slot")
	var bytes := PackedByteArray()
	loadout.encode_into(bytes)
	var back := PlayerLoadout.new()
	check_equal(back.decode_at(bytes, 0), "", "its bytes come back")
	check(back.equals(loadout) and back.worn() == loadout.worn(), "the same")
	var again: Actor = _wizard([&"bolt"], &"", 1, Vector2(300.0, 0.0))
	again.inventory.wear_loadout(loadout, _world.registry)
	check_equal(again.inventory.worn_relics(), _worn("- rime_ward"), "worn as it was")
	check_equal(_world.combat.wards_of(again), _bits([&"frost"]), "and only that wards")
	# A loadout that says nothing of them (written before them, or by hand) wears them in the bag's order.
	var unsaid := PlayerLoadout.new()
	for id: StringName in [SPARK, FIRE, FROST]:
		unsaid.add_stack(RELICS, id, 1)
	check(not unsaid.worn_said(), "it says nothing of them")
	var third: Actor = _wizard([&"bolt"], &"", 2, Vector2(-300.0, 0.0))
	third.inventory.wear_loadout(unsaid, _world.registry)
	check_equal(third.inventory.worn_relics(), _worn("spark_ward ember_ward"), "worn in the bag's order")


func test_the_commands_wear_and_take_off_and_tell_the_hud() -> void:
	var body: Actor = _wizard([&"bolt"])
	_world.run(1)
	_take(body, FIRE)
	_take(body, FROST)
	_take(body, SPARK)
	var told: Array = []
	_world.bus.relics_worn_changed.connect(func(player: int, worn: Array[StringName]) -> void: told.append([player, worn]))
	_world.bus.relic_wear_requested.emit(0, 1, SPARK, body.key())
	_world.run(1)
	check_equal(body.inventory.worn_relics(), _worn("ember_ward spark_ward"), "worn by the command")
	check_equal(told.back(), [0, _worn("ember_ward spark_ward")], "told to the HUD")
	_world.bus.relic_wear_requested.emit(0, -1, FROST, body.key())
	_world.run(1)
	check_equal(_refused, ["Relic slots full. Swap in Equipment.", "Your relic slots are full."] as Array[String], "told of the one taken with no slot; every slot full: refused with words")
	_world.bus.relic_off_requested.emit(0, 0, body.key())
	_world.run(1)
	check_equal(body.inventory.worn_relics(), _worn("- spark_ward"), "taken off by the command")
	_refused.clear()
	_world.bus.relic_off_requested.emit(0, 1, body.key() + 1)
	_world.run(1)
	check_equal(_refused, ["You no longer control that body."] as Array[String], "for another body: refused")
	check_equal(body.inventory.worn_relics(), _worn("- spark_ward"), "and nothing changed")


func test_relics_taken_before_its_start_fill_the_runs_slots() -> void:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = 1
	var hands: Array[StaffBase] = [staff, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	body.sim = Sim.new()
	body.sim.rules.relic_slots = 4
	# Its Inventory before it is ready (the body finds it as a child then).
	var early := body.get_node("Inventory") as Inventory
	early.registry = _world.registry
	for id: StringName in [FIRE, FROST, SPARK]:
		check(early.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken before its start" % id)
	check_equal(early.worn_relics(), _worn("ember_ward rime_ward"), "two worn in the slots it has before its start")
	_world.add(body)
	check_equal(body.inventory.worn_relics(), _worn("ember_ward rime_ward spark_ward -"), "all three worn in the run's four slots")
	check_equal(_world.combat.wards_of(body), _bits([&"fire", &"frost", &"lightning"]), "and all three ward")


## A foe from the real scene at `at`, in the tree.
func _imp(at: Vector2 = Vector2(0.0, 60.0)) -> Actor:
	var body := ImpData.scene.instantiate() as Actor
	body.data = ImpData
	body.position = at
	return _world.add(body)


func test_a_body_no_seat_plays_wears_every_relic_it_carries() -> void:
	# "Foes wear all" (the owner, 2026-12-07): the slot rule is the seats' wizards'.
	var wizard: Actor = _wizard([&"bolt"])
	var imp: Actor = _imp()
	check(wizard.is_seat_body() and not imp.is_seat_body(), "a wizard is a seat's body, an imp is not")
	for body: Actor in [wizard, imp]:
		for id: StringName in [FIRE, FROST, SPARK]:
			_take(body, id)
	check_equal(wizard.inventory.worn_relics(), _worn("ember_ward rime_ward"), "a wizard wears two of its three")
	check_equal(imp.inventory.worn_relics(), _worn("ember_ward rime_ward spark_ward"), "the imp wears all three at two slots")
	check_equal(imp.inventory.relics().size(), 3, "and all three act")
	check_equal(_world.combat.wards_of(imp), _bits([&"fire", &"frost", &"lightning"]), "their wards all stand")
	check_equal(imp.inventory.in_use(RELICS, SPARK), true, "the third is in use")
	imp.inventory.take(RELICS, FIRE, 1)
	check_equal(imp.inventory.worn_relics(), _worn("- rime_ward spark_ward"), "one dropped comes off its slot, the rest stay worn")
	imp.inventory.set_relic_slots(1)
	check_equal(imp.inventory.relics().size(), 2, "a smaller run count takes none of a foe's off")
	check_equal(imp.inventory.wear_relic(Inventory.NO_RELIC_SLOT, &"nothing"), Inventory.Refusal.NO_ITEM, "a refused wear")
	check_equal(imp.inventory.relic_slots(), 3, "grows no slot")


func test_a_loadout_keeps_every_relic_a_foe_wears() -> void:
	var imp: Actor = _imp()
	var ids: Array[StringName] = []
	for _at in SessionRules.MOST_RELIC_SLOTS + 2:
		ids.append(FIRE)
		_take(imp, FIRE)
	check_equal(imp.inventory.worn_count(FIRE), ids.size(), "the imp wears every copy, past the wizard's most")
	var loadout: PlayerLoadout = imp.inventory.loadout()
	check(loadout.worn_said(), "its loadout says its slots")
	check_equal(loadout.worn(), ids, "and loses none")


func test_possession_follows_the_home_seat() -> void:
	# A possessed foe keeps wearing all; a possessed wizard (its seat gone to another body) keeps its slots.
	var wizard: Actor = _wizard([&"possess", &"bolt"])
	var imp: Actor = _imp(Vector2(0.0, 60.0))
	for id: StringName in [FIRE, FROST, SPARK]:
		_take(wizard, id)
		_take(imp, id)
	_world.hold(0, &"staff_1")
	_world.release(0, &"staff_1")
	_world.run(8)
	check(imp.controller == _world.controller(wizard), "the seat drives the imp")
	check_equal(imp.inventory.worn_count(SPARK), 1, "a possessed foe still wears all three")
	_take(imp, SEED)
	check_equal(imp.inventory.relics().size(), 4, "and a relic it takes then")
	check_equal(wizard.inventory.worn_relics(), _worn("ember_ward rime_ward"), "the wizard its seat left keeps its two slots")
	_take(wizard, SEED)
	check_equal(wizard.inventory.worn_count(SEED), 0, "and wears no more")
