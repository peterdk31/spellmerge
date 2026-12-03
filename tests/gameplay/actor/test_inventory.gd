extends "res://tests/support/suite.gd"
## Tests for the inventory (items I3, gameplay/actor/inventory.gd): it takes the staffs the body
## was made with, numbered by button; bags and their capacity in copies; cards stack, staffs are
## numbered; a staff on a hand goes into the Caster when its cards change, and one in the bag is
## never installed; every change is counted and said; its player loadout (items I4) and a wizard
## made from one; its bags' capacities from the run's rules; every actor has one, and a body with no
## Caster has no hands (items I8).
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

const CARDS: StringName = &"cards"
const STAFFS: StringName = &"staffs"

var _world: Fixture
var _staff: StaffBase
## Every bag_changed and staff_changed of the wizard's inventory.
var _bags_said: Array[StringName] = []
var _staffs_said: Array[int] = []


func before_each() -> void:
	_world = Fixture.new(root, true)
	_staff = StaffBase.new()
	_staff.id = &"test"
	_staff.slots = 3
	_bags_said.clear()
	_staffs_said.clear()


func after_each() -> void:
	_world.free_all()


## A wizard holding `_staff` on RB and LB (RT and LT empty), RB with `bolt`, and the card bag `bag`.
func _wizard(bag: Dictionary = {&"bolt": 2, &"fire": 1}) -> Actor:
	var hands: Array[StaffBase] = [_staff, null, _staff, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	PlayerController.seat_wizard(body, 0, null, [[&"bolt"], [], [], []], hands, bag)
	_world.add(body)
	body.inventory.bag_changed.connect(func(bag_name: StringName) -> void: _bags_said.append(bag_name))
	body.inventory.staff_changed.connect(func(number: int) -> void: _staffs_said.append(number))
	return body


func _ids(words: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for word in words.split(" ", false):
		out.append(StringName(word) if word != "-" else &"")
	return out


func test_it_takes_the_start_staffs_numbered_by_their_button() -> void:
	var inventory: Inventory = _wizard().inventory
	check_equal(inventory.numbers(), PackedInt32Array([0, 2]), "RB's and LB's staffs, numbered by their buttons")
	check_equal(inventory.hands(), PackedInt32Array([0, Inventory.NO_STAFF, 2, Inventory.NO_STAFF]), "RT and LT empty")
	check_equal(inventory.cards_of(0), _ids("bolt - -"), "with their start cards, as long as the staff's slots")
	check_equal(inventory.staff(2).staff, _staff, "the staff itself")
	check_equal(inventory.copies(STAFFS), 0, "a staff on a hand is out of the staff bag")


func test_cards_stack_and_staffs_get_the_next_number() -> void:
	var inventory: Inventory = _wizard().inventory
	check(inventory.add(ItemStack.card(&"bolt", 3)), "more bolts")
	check_equal(inventory.count_of(CARDS, &"bolt"), 5, "join the bolts' stack")
	check_equal(inventory.stacks_in(CARDS).size(), 2, "still two stacks")
	check(inventory.add(ItemStack.of_staff(_staff, _ids("fire"))), "a staff into the bag")
	check(inventory.add(ItemStack.of_staff(_staff)), "and another")
	check_equal(inventory.numbers(), PackedInt32Array([0, 2, 4, 5]), "numbered on from the hands', after them")
	check_equal(inventory.hand_of(4), -1, "on no hand")
	check_equal(inventory.copies(STAFFS), 2, "two staffs in the bag")
	check_equal(_staffs_said, [4, 5] as Array[int], "each new staff is said")


func test_a_bag_has_a_capacity_counted_in_copies() -> void:
	var inventory: Inventory = _wizard().inventory
	check_equal(inventory.capacity_of(CARDS), Inventory.UNLIMITED, "no limit at the start")
	inventory.set_capacity(CARDS, 4)
	check(inventory.add(ItemStack.card(&"rune", 1)), "the fourth copy fits")
	check(not inventory.has_room(ItemStack.card(&"rune", 1)), "a fifth does not")
	check(not inventory.add(ItemStack.card(&"bolt", 1)), "so it is refused")
	check_equal(inventory.copies(CARDS), 4, "and nothing changed")
	inventory.set_capacity(STAFFS, 1)
	check(inventory.add(ItemStack.of_staff(_staff)), "one staff in a bag of one")
	check(not inventory.add(ItemStack.of_staff(_staff)), "a second is refused")


## A bag's capacity is one of the run's rules (items I4): an inventory takes its bags' at its start.
func test_the_bags_capacities_are_the_runs_rules() -> void:
	var hands: Array[StaffBase] = [_staff, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, Fixture.NO_CARDS, null, false, hands)
	PlayerController.seat_wizard(body, 0, null, Fixture.NO_CARDS, hands, {&"bolt": 2})
	body.sim = Sim.new()
	body.sim.rules.bag_cards = 3
	body.sim.rules.bag_staffs = 1
	_world.add(body)
	var inventory: Inventory = body.inventory
	check_equal(inventory.capacity_of(CARDS), 3, "the card bag holds what the rules say")
	check_equal(inventory.capacity_of(STAFFS), 1, "the staff bag too")
	check_equal(inventory.capacity_of(&"relics"), Inventory.UNLIMITED, "a bag whose rule is 0 has no limit")
	check(inventory.add(ItemStack.card(&"fire", 1)) and not inventory.add(ItemStack.card(&"fire", 1)), "and it is held to it")


## The player loadout (items I4): everything it holds, and a wizard made from it holds the same.
func test_its_record_is_everything_it_holds() -> void:
	var first: Actor = _wizard()
	var inventory: Inventory = first.inventory
	inventory.add(ItemStack.of_staff(_staff, _ids("fire")))
	check_equal(inventory.set_cards(2, _ids("- bolt")), Inventory.Refusal.NONE, "LB's staff built")
	var lamp := ItemStack.new()
	lamp.kind = ItemKinds.RELIC
	lamp.id = &"lamp"
	inventory.add(lamp)
	var loadout: PlayerLoadout = inventory.loadout()
	check_equal(loadout.bags(), [CARDS, &"relics"] as Array[StringName], "the bags that hold something counted")
	check_equal(loadout.stack_ids(CARDS), _ids("bolt fire"), "the card bag's stacks")
	check_equal(loadout.stack_counts(CARDS), PackedInt32Array([1, 1]), "less the bolt LB's staff took")
	check_equal(loadout.staff_numbers(), PackedInt32Array([0, 2, 4]), "every staff by its number: the hands', then the bag's")
	check_equal(loadout.staff_id(4), &"test", "each the staff it is")
	check_equal(loadout.staff_cards(2), _ids("- bolt -"), "with its cards by slot")
	check_equal(loadout.hands(), inventory.hands(), "and the hands")
	# A wizard made from it, the staffs found in a registry.
	var registry := _Staffs.new()
	registry.staff = _staff
	var body: Actor = Fixture.WizardScene.instantiate() as Actor
	PlayerController.seat_loadout(body, 0, loadout, registry)
	PlayerController.of(body).frames = _world.frames
	PlayerController.of(body).registry = _world.registry
	_world.add(body)
	var again: Inventory = body.inventory
	check(again.loadout().equals(loadout), "holds the same: its loadout is the first's")
	check_equal(again.numbers(), PackedInt32Array([0, 2, 4]), "the staffs under their numbers")
	check_equal(again.hand_of(4), -1, "the bag's staff in the bag")
	check_equal(again.count_of(CARDS, &"bolt"), 1, "the cards counted as they were, none given twice")
	check(again.cards_given, "nobody fills its card bag again")
	check_equal(body.caster.empty_hands, 0b1010, "its Caster holds the hands' staffs")
	check_equal(body.caster.cards_of(2), _ids("- bolt -"), "with their cards")
	check_equal(body.caster.cards_of(0), _ids("bolt - -"), "RB's too")
	check_equal(again.staff(4).mana, _staff.max_mana, "a staff's pool starts full")
	check(again.add(ItemStack.of_staff(_staff)) and again.numbers()[3] == 5, "the next staff counts on from the highest number")
	registry.free()


## A staff the registry has none of is left out (other content: the replay's content hash guards
## it), its hand empty; an empty loadout is a player with nothing.
func test_a_record_of_unknown_staffs_or_of_nothing() -> void:
	var loadout := PlayerLoadout.new()
	loadout.add_staff(0, &"no_such_staff", _ids("bolt"))
	loadout.add_staff(1, &"test", _ids("fire"))
	loadout.set_hands(PackedInt32Array([0, 1]))
	var registry := _Staffs.new()
	registry.staff = _staff
	var body: Actor = Fixture.WizardScene.instantiate() as Actor
	PlayerController.seat_loadout(body, 0, loadout, registry)
	check_equal(body.get_node("Inventory").call("hands"), PackedInt32Array([-1, 1, -1, -1]), "only the staff it knows, on its hand")
	body.free()
	var bare: Actor = Fixture.WizardScene.instantiate() as Actor
	PlayerController.seat_loadout(bare, 0, PlayerLoadout.new(), registry)
	PlayerController.of(bare).frames = _world.frames
	PlayerController.of(bare).registry = _world.registry
	_world.add(bare)
	check(bare.inventory.numbers().is_empty() and bare.inventory.copies(CARDS) == 0, "a wizard of an empty loadout holds nothing")
	check_equal(bare.caster.empty_hands, 0b1111, "every hand empty")
	registry.free()


## A registry that has one staff, `staff`, under its id in `wizard`.
class _Staffs:
	extends Node
	var staff: StaffBase

	func get_resource(folder: StringName, id: StringName) -> Resource:
		return staff if folder == &"wizard" and staff != null and id == staff.id else null


func test_take_refuses_more_than_it_holds() -> void:
	var inventory: Inventory = _wizard().inventory
	check(not inventory.take(CARDS, &"fire", 2), "two fires from one")
	check_equal(inventory.count_of(CARDS, &"fire"), 1, "nothing taken")
	check(inventory.take(CARDS, &"fire"), "one fire")
	check_equal(inventory.stacks_in(CARDS).size(), 1, "an empty stack goes")


func test_a_staff_on_a_hand_goes_into_the_caster() -> void:
	var body := _wizard()
	_world.fake.installed.clear()
	check_equal(body.inventory.set_cards(2, _ids("fire bolt")), Inventory.Refusal.NONE, "LB's staff built")
	check_equal(body.caster.cards_of(2), _ids("fire bolt -"), "the Caster holds its cards")
	check(_world.fake.installed.has(Vector2i(body.id, 2)), "installed on LB")
	check_equal([body.inventory.count_of(CARDS, &"bolt"), body.inventory.count_of(CARDS, &"fire")], [1, 0], "counted")
	check(_bags_said.has(CARDS) and _staffs_said.has(2), "and said")


func test_a_staff_edited_in_the_bag_is_not_installed_in_the_caster() -> void:
	var body := _wizard()
	var inventory: Inventory = body.inventory
	check(inventory.add(ItemStack.of_staff(_staff)), "a staff into the bag")
	var before: Array = []
	for at in Inventory.HANDS:
		before.append(body.caster.cards_of(at))
	_world.fake.installed.clear()
	check_equal(inventory.set_card(4, 1, &"fire"), Inventory.Refusal.NONE, "its slot set")
	check_equal(inventory.cards_of(4), _ids("- fire -"), "the bag's staff holds it")
	check(_world.fake.installed.is_empty(), "nothing was installed")
	var after: Array = []
	for at in Inventory.HANDS:
		after.append(body.caster.cards_of(at))
	check_equal(after, before, "no hand's staff changed")
	check_equal(inventory.count_of(CARDS, &"fire"), 0, "the card is counted all the same")
	check(not inventory.plan_of(4).is_empty(), "the builder can still see it")


func test_every_refusal_changes_nothing() -> void:
	var body := _wizard({&"bolt": 1})
	var inventory: Inventory = body.inventory
	check_equal(inventory.set_cards(1, _ids("bolt")), Inventory.Refusal.NO_STAFF, "an empty hand's number")
	check_equal(inventory.set_card(0, 3, &"bolt"), Inventory.Refusal.NO_SLOT, "a slot past the staff's")
	check_equal(inventory.set_cards(0, _ids("bolt bolt bolt bolt")), Inventory.Refusal.NO_SLOT, "more cards than slots")
	check_equal(inventory.set_cards(0, _ids("bolt bolt bolt")), Inventory.Refusal.NO_CARD, "more bolts than it has")
	check_equal(inventory.set_card(0, 1, &"rune"), Inventory.Refusal.NO_CARD, "a card it has none of")
	check_equal(inventory.cards_of(0), _ids("bolt - -"), "the staff is as it was")
	check_equal(body.caster.cards_of(0), _ids("bolt - -"), "and so is the Caster's")
	check_equal(inventory.count_of(CARDS, &"bolt"), 1, "and the bag")
	check(_staffs_said.is_empty(), "nothing was said")


## Items I6: a card given back that the full card bag has no room for drops at the body's feet
## (`item_drop_requested`), so a staff can always be emptied; what fits stays in the bag.
func test_cards_given_back_past_the_capacity_drop_at_the_feet() -> void:
	var body := _wizard({&"bolt": 2, &"fire": 1})
	var inventory: Inventory = body.inventory
	check_equal(inventory.set_cards(0, _ids("bolt bolt fire")), Inventory.Refusal.NONE, "three in")
	inventory.set_capacity(CARDS, 2)
	var dropped: Array = []
	_world.bus.item_drop_requested.connect(func(actor: int, stack: ItemStack) -> void: dropped.append([actor, stack.kind, stack.id, stack.count]))
	check_equal(inventory.set_cards(0, [] as Array[StringName]), Inventory.Refusal.NONE, "emptied all the same")
	check_equal(inventory.cards_of(0), _ids("- - -"), "the staff is empty")
	check_equal(body.caster.cards_of(0), _ids("- - -"), "and so is the Caster's")
	check_equal(inventory.copies(CARDS), 2, "the bag is full")
	check_equal(inventory.count_of(CARDS, &"bolt"), 2, "a bolt fitted in the room left")
	check_equal(dropped, [[body.id, ItemKinds.CARD, &"bolt", 1], [body.id, ItemKinds.CARD, &"fire", 1]], "the cards past its room went to the ground, a copy each, in the staff's order")


## Items I6: a staff picked up goes on the first free hand, filling its Caster's hand with its
## cards and the mana it kept; the hands that hold one are not free.
func test_a_staff_goes_on_a_free_hand() -> void:
	var body := _wizard()
	var inventory: Inventory = body.inventory
	check_equal(inventory.free_hand(), 1, "RT is the first free hand")
	var other := StaffBase.new()
	other.id = &"other"
	other.slots = 2
	other.max_mana = 50.0
	var stack := ItemStack.of_staff(other, _ids("fire"))
	stack.mana = 20.0
	var hands_said: Array[int] = []
	inventory.hands_changed.connect(func() -> void: hands_said.append(1))
	check(not inventory.put_on_hand(stack, 0), "RB holds a staff already")
	check(inventory.put_on_hand(stack, 1), "onto RT")
	check_equal(inventory.hands(), PackedInt32Array([0, 4, 2, Inventory.NO_STAFF]), "numbered on from the hands")
	check(body.caster.holds(1), "the Caster's RT holds it")
	check_equal(body.caster.staff_of(1), other, "the staff itself")
	check_equal(body.caster.cards_of(1), _ids("fire -"), "with its cards")
	check_equal(body.caster.mana_of(1), 20.0, "and the mana it kept")
	check_equal(inventory.count_of(CARDS, &"fire"), 1, "its cards were never the bag's")
	check_equal(hands_said.size(), 1, "the hands were said")
	check_equal(inventory.free_hand(), 3, "LT is free next")
	check(not inventory.put_on_hand(ItemStack.card(&"bolt"), 3), "a card goes on no hand")


## Regression (review): a kind that does not stack is a stack a copy, whatever count it came with.
func test_a_kind_that_does_not_stack_is_a_stack_a_copy() -> void:
	var inventory: Inventory = _wizard().inventory
	var three := ItemStack.of_staff(_staff)
	three.count = 3
	check(inventory.add(three), "three staffs at once")
	check_equal(inventory.stacks_in(STAFFS).size(), 3, "three stacks")
	check_equal(inventory.numbers(), PackedInt32Array([0, 2, 4, 5, 6]), "each with its number")
	check(inventory.stacks_in(STAFFS).all(func(stack: ItemStack) -> bool: return stack.count == 1), "each one copy")


## Regression (review): taking staffs takes as many stacks as asked, and says each staff gone.
func test_taking_staffs_takes_each_and_says_it_gone() -> void:
	var inventory: Inventory = _wizard().inventory
	inventory.add(ItemStack.of_staff(_staff))
	inventory.add(ItemStack.of_staff(_staff))
	_staffs_said.clear()
	check(inventory.take(STAFFS, &"test", 2), "both staffs")
	check_equal(inventory.copies(STAFFS), 0, "the bag is empty")
	check_equal(_staffs_said, [4, 5] as Array[int], "each said gone")
	check(inventory.staff(4) == null and inventory.plan_of(4).is_empty(), "and no longer owned")


## Regression (review): a hand the Caster no longer holds refuses, and nothing is counted.
func test_a_hand_the_caster_lost_refuses_and_counts_nothing() -> void:
	var body := _wizard()
	body.caster.empty_hands |= 1 << 2
	check_equal(body.inventory.set_cards(2, _ids("bolt")), Inventory.Refusal.NO_STAFF, "refused")
	check_equal(body.inventory.count_of(CARDS, &"bolt"), 2, "the bolt stays in the bag")


func test_the_dev_bag_is_every_card_the_registry_finds() -> void:
	var registry: Node = root.get_node("Registry")
	var bag: Dictionary = Inventory.dev_cards(registry)
	var cards: int = 0
	for id: StringName in registry.call("get_ids", &"spells"):
		if registry.call("get_resource", &"spells", id) is SpellComponent:
			cards += 1
	check_equal(bag.size(), cards, "every card")
	check(bag.values().all(func(copies: Variant) -> bool: return int(copies) == Inventory.DEV_COPIES), "DEV_COPIES of each")


## Items I8: every actor has an inventory (the actor adds one when its scene has none), and hands
## are a Caster's: a body that cannot cast keeps a staff in its bag and has no hand to put it on.
func test_every_actor_has_an_inventory_and_one_with_no_caster_has_no_hands() -> void:
	var body := Actor.new()
	body.add_child(Health.new())
	_world.add(body)
	check(body.inventory != null, "an actor made with no Inventory has one")
	check(body.inventory.at_rest(), "untouched, it is as made")
	check_equal(body.inventory.free_hand(), -1, "with no Caster, no hand is free")
	var stack := ItemStack.of_staff(_staff)
	check(not body.inventory.put_on_hand(stack, 0), "a staff goes on no hand")
	check(PickupRule.take(body.inventory, stack), "a pickup puts it in the bag")
	check_equal(body.inventory.hands(), PackedInt32Array([-1, -1, -1, -1]), "every hand empty")
	var number: int = body.inventory.numbers()[0]
	check_equal(body.inventory.set_hand(number, 0), Inventory.Refusal.NO_HAND, "and no hand takes it from the bag")
	check(not body.inventory.at_rest(), "it is no longer as made")


## Card levels (run loop RL6a): two stacks of one card at different levels never join; a card is put
## in, taken out and counted at its level; the Caster holds the levels; a card given back keeps its.
func test_cards_at_different_levels_never_join() -> void:
	var inventory: Inventory = _wizard({&"bolt": 2}).inventory
	check(inventory.add(ItemStack.card(&"bolt", 1, 2)), "a level 2 bolt taken")
	check(inventory.add(ItemStack.card(&"bolt", 2, 2)), "two more")
	check(inventory.add(ItemStack.card(&"bolt", 1, 1)), "and a level 1 one")
	var stacks: Array[ItemStack] = inventory.stacks_in(CARDS)
	check_equal(stacks.size(), 2, "two stacks: one a level")
	check_equal([stacks[0].level, stacks[0].count, stacks[1].level, stacks[1].count], [1, 3, 2, 3], "each its own count")
	check_equal([inventory.count_of(CARDS, &"bolt", 1), inventory.count_of(CARDS, &"bolt", 2), inventory.count_of(CARDS, &"bolt", 3), inventory.count_of(CARDS, &"bolt")], [3, 3, 0, 6], "counted by level, or of any")
	check(not inventory.take(CARDS, &"bolt", 4, 2), "no fourth level 2 bolt to take")
	check(inventory.take(CARDS, &"bolt", 1, 2) and inventory.count_of(CARDS, &"bolt", 2) == 2 and inventory.count_of(CARDS, &"bolt", 1) == 3, "a take at a level leaves the other")
	check(inventory.take(CARDS, &"bolt", 4) and inventory.count_of(CARDS, &"bolt") == 1, "a take of any level takes in bag order")
	check(not ItemStack.card(&"bolt", 1, 1).joins(ItemStack.card(&"bolt", 1, 2)) and ItemStack.card(&"bolt", 1, 2).joins(ItemStack.card(&"bolt", 5, 2)), "a stack joins by kind, id and level")
	check_equal(ItemStack.card(&"bolt", 1, 2).copy().level, 2, "a copy keeps its level")


func test_a_card_is_put_in_and_given_back_at_its_level() -> void:
	var body: Actor = _wizard({&"fire": 1})
	var inventory: Inventory = body.inventory
	inventory.add(ItemStack.card(&"bolt", 1, 2))
	check_equal(inventory.set_cards(2, _ids("fire bolt"), PackedInt32Array([1, 3])), Inventory.Refusal.NO_CARD, "no level 3 bolt held: refused")
	check_equal(inventory.levels_of(2), PackedInt32Array([1, 1, 1]), "nothing changed")
	check_equal(inventory.set_cards(2, _ids("fire bolt"), PackedInt32Array([1, 2])), Inventory.Refusal.NONE, "a level 2 bolt put in")
	check_equal(inventory.levels_of(2), PackedInt32Array([1, 2, 1]), "the staff holds its level")
	check_equal(body.caster.levels_of(2), PackedInt32Array([1, 2, 1]), "and its Caster")
	check_equal(inventory.count_of(CARDS, &"bolt", 2), 0, "the copy taken from its level's stack")
	check_equal(inventory.plan_of(2).get("levels"), PackedInt32Array([1, 2, 1]), "the builder's plan tells it")
	check_equal(inventory.set_card(2, 2, &"fire"), Inventory.Refusal.NO_CARD, "one slot at a time: no second fire")
	check_equal(inventory.set_card(2, 0, &""), Inventory.Refusal.NONE, "the fire taken out")
	check_equal(inventory.levels_of(2), PackedInt32Array([1, 2, 1]), "the other slots keep their levels")
	check_equal(inventory.set_cards(2, [] as Array[StringName]), Inventory.Refusal.NONE, "emptied")
	check_equal([inventory.count_of(CARDS, &"bolt", 2), inventory.count_of(CARDS, &"bolt", 1)], [1, 0], "the level 2 bolt given back at its level")
	var dropped: Array = []
	_world.bus.item_drop_requested.connect(func(_actor: int, stack: ItemStack) -> void: dropped.append([stack.id, stack.level]))
	check_equal(inventory.drop(CARDS, &"bolt", 3), Inventory.Refusal.NO_ITEM, "no level 3 bolt to drop")
	check_equal(inventory.drop(CARDS, &"bolt", 2), Inventory.Refusal.NONE, "the level 2 bolt dropped")
	check_equal(dropped, [[&"bolt", 2]], "at its level")


func test_a_loadout_carries_the_cards_levels() -> void:
	var inventory: Inventory = _wizard({&"fire": 1}).inventory
	inventory.add(ItemStack.card(&"bolt", 2, 3))
	inventory.add(ItemStack.card(&"fire", 1, 2))
	check_equal(inventory.set_cards(2, _ids("bolt"), PackedInt32Array([3])), Inventory.Refusal.NONE, "a level 3 bolt on LB")
	var loadout: PlayerLoadout = inventory.loadout()
	check_equal(loadout.stack_levels(CARDS), PackedInt32Array([1, 3, 2]), "the bag's stacks' levels")
	check_equal(loadout.staff_levels(2), PackedInt32Array([3, 1, 1]), "LB's cards' levels")
	check_equal(loadout.staff_levels(0), PackedInt32Array(), "RB's at the first: nothing written")
	var registry := _Staffs.new()
	registry.staff = _staff
	var body: Actor = Fixture.WizardScene.instantiate() as Actor
	PlayerController.seat_loadout(body, 0, loadout, registry)
	PlayerController.of(body).frames = _world.frames
	PlayerController.of(body).registry = _world.registry
	_world.add(body)
	check(body.inventory.loadout().equals(loadout), "a wizard made from it holds the same")
	check_equal([body.inventory.count_of(CARDS, &"bolt", 3), body.inventory.count_of(CARDS, &"fire", 2)], [1, 1], "its cards at their levels")
	check_equal(body.caster.levels_of(2), PackedInt32Array([3, 1, 1]), "its Caster's hand too")
	registry.free()


## Cards moved between slots keep their levels and change nothing in the bag (run loop RL6a).
func test_cards_moved_between_slots_keep_their_levels() -> void:
	var inventory: Inventory = _wizard({}).inventory
	inventory.add(ItemStack.card(&"bolt", 1, 2))
	inventory.add(ItemStack.card(&"fire", 1, 3))
	check_equal(inventory.set_cards(2, _ids("bolt fire"), PackedInt32Array([2, 3])), Inventory.Refusal.NONE, "both in")
	check_equal(inventory.set_cards(2, _ids("fire - bolt"), PackedInt32Array([3, 1, 2])), Inventory.Refusal.NONE, "swapped round")
	check_equal(inventory.levels_of(2), PackedInt32Array([3, 1, 2]), "each kept its level")
	check_equal(inventory.copies(CARDS), 0, "nothing taken from or given to the bag")
	check_equal(inventory.set_cards(2, _ids("fire - bolt"), PackedInt32Array([3, 1, 1])), Inventory.Refusal.NO_CARD, "a level the slot's card is not at, and none in the bag: refused")
	check_equal(inventory.levels_of(2), PackedInt32Array([3, 1, 2]), "nothing changed")
