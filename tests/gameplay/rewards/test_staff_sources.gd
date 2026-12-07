extends "res://tests/support/suite.gd"
## Where staffs come from (docs/milestones/run-loop.md, RL5b, "Rolled staffs"; gameplay/rewards/
## staff_lines.gd): a chest line naming a roll tier gives a rolled staff (`staff_roll_chest`, keyed by
## the seat, counted; a chest's reroll rolls its staffs anew under `staff_roll_reroll`, keyed by the
## seat and counted apart, so a reroll never shifts the seat's later chests), taken into the picker's
## inventory with its numbers; the staff and sigil altar sells rolled staffs (`staff_roll_shop`, keyed
## by the room) priced by their worth (`StaffLines.price_of`, times `price_scale`), its first spot a
## sigil; a chest's, a shop's and an elite's rolls never shift each other; the same seed the same
## staffs.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const FAR: Vector2 = Vector2(0, 4000)
const STAFF_ALTAR: String = "Staff, sigil and relic altar"
## A whole shop's spots (content/rewards/shelf.tres's altars).
const SHOP_SPOTS: PackedVector2Array = [Vector2(0, 0), Vector2(32, 0), Vector2(64, 0), Vector2(96, 0), Vector2(128, 0), Vector2(160, 0), Vector2(192, 0), Vector2(224, 0), Vector2(256, 0), Vector2(288, 0)]

var _world: Fixture
var _rewards: RewardsScript


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = _make(7)


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _make(seed: int) -> RewardsScript:
	var made := RewardsScript.new()
	made.events = _world.bus
	made.actors = _world.table
	made.projectiles = _world.projectiles
	made.spells = _world.spells
	made.registry = _world.registry
	made.sim = Sim.seeded(seed)
	root.add_child(made)
	return made


## A fresh world and area on `seed`, with seat 0's wizard.
func _fresh(seed: int) -> Actor:
	_rewards.free()
	_world.free_all()
	_world = Fixture.new(root)
	_rewards = _make(seed)
	return _world.wizard(0, Vector2(-400, 0))


func _chest(room: int, table: StringName = &"boss") -> void:
	_world.bus.room_rewards_due.emit(room, table, PackedVector2Array())
	_rewards.step(Fixture.STEP)


func _open_shop(room: int) -> void:
	_world.bus.special_room_opened.emit(room, RoomKind.FILL_SHOP, &"shelf", Rect2(), SHOP_SPOTS, FAR)


## Seat 0's offers' rolled staffs, oldest first, as rows (`StaffRow`).
func _chest_staffs() -> Array:
	var out: Array = []
	for offer: RewardOffer in _rewards._offers:
		for choice in offer.size():
			if offer.stack_of(choice) != null:
				out.append(StaffRow.of(offer.stack_of(choice)))
	return out


## Every shop's rolled staffs, in the order stocked, as rows.
func _shop_staffs() -> Array:
	var out: Array = []
	for stack: ItemStack in _rewards.altars.item_stacks:
		if stack != null:
			out.append(StaffRow.of(stack))
	return out


func _rules(id: StringName) -> StaffRollRules:
	return _world.registry.get_resource(StaffRoll.FOLDER, id) as StaffRollRules


func test_a_chest_s_staff_line_gives_a_staff_rolled_by_its_tier() -> void:
	var body: Actor = _world.wizard(0, Vector2(-400, 0))
	var offer: RewardOffer = null
	var choice: int = -1
	for room in 40:
		_chest(room + 1)
		var last: RewardOffer = _rewards._offers.back()
		for at in last.size():
			if last.kinds[at] == ItemKinds.STAFF:
				offer = last
				choice = at
		if offer != null:
			break
	check(offer != null, "a boss chest offers a staff in 40 tries")
	if offer == null:
		return
	var stack: ItemStack = offer.stack_of(choice)
	check(stack != null and stack.rolled != null, "its staff line (%s) rolled a staff" % offer.ids[choice])
	# The first staff rolled for seat 0: the tier's rules with the run's dice, staff_roll_chest by seat.
	var want: ItemStack = StaffRoll.roll(_rules(offer.ids[choice]), StaffRoll.dice_of(_rewards.sim, StaffLines.CHEST_PURPOSE, 0, 0))
	check(stack.rolled.same_as(want.rolled), "rolled under staff_roll_chest, keyed by the seat, counted")
	check_equal(_rewards._staff_rolls[0], 1, "one staff counted")
	var view: Dictionary = _rewards.waiting_of(0).back()["choices"][choice]
	check_equal(view["name"], stack.shown_name(), "its view names it by its roll")
	check_equal(view["tier"], LootTier.of(stack, _world.registry, _world.spells), "and carries its tier, by its worth")
	check(view["head"] == stack.staff.head and int(view["slots"]) == stack.rolled.slots, "its look and numbers")
	check(String(view["description"]).contains("slots"), "its numbers in words: %s" % view["description"])
	var before: int = body.inventory.rolled_staffs().size()
	_world.bus.reward_pick_requested.emit(0, offer.number, choice)
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	var held: PackedInt32Array = body.inventory.rolled_staffs()
	check_equal(held.size(), before + 1, "taken into the wizard's inventory")
	if held.size() > before:
		var got: ItemStack = body.inventory.staff(held[held.size() - 1])
		check(got.rolled.same_as(stack.rolled) and got.cards == stack.cards and got.sigils == stack.sigils, "with its numbers, cards and sigils")


func test_a_chest_s_reroll_rolls_its_staffs_anew_counted_apart() -> void:
	var body: Actor = _world.wizard(0, Vector2(-400, 0))
	body.inventory.add(ItemStack.of(ItemKinds.REROLL, RerollBase.REWARD, 20))
	_chest(1)
	var offer: RewardOffer = _rewards._offers.back()
	var chest_counted: int = _rewards._staff_rolls[0]
	var made: int = 0
	var first_checked: bool = false
	for reroll in 20:
		_world.bus.reward_reroll_requested.emit(0, offer.number)
		_world.frames.tick(Fixture.STEP)
		_rewards.step(Fixture.STEP)
		for choice in offer.size():
			if offer.kinds[choice] == ItemKinds.STAFF:
				var stack: ItemStack = offer.stack_of(choice)
				check(stack != null, "a rerolled staff choice holds its staff")
				if stack != null and not first_checked:
					# The seat's first rerolled staff: staff_roll_reroll, keyed by the seat, its own count 0.
					var want: ItemStack = StaffRoll.roll(_rules(offer.ids[choice]), StaffRoll.dice_of(_rewards.sim, StaffLines.REROLL_PURPOSE, 0, 0))
					check(stack.rolled.same_as(want.rolled), "rolled under staff_roll_reroll, keyed by the seat, counted from 0")
					first_checked = true
				made += 1
	check(made > 0, "some reroll offers a staff")
	check_equal(_rewards._staff_rerolls[0], made, "each counted on the seat's reroll count")
	check_equal(_rewards._staff_rolls[0], chest_counted, "the chest's count untouched, so the next chest's staffs never shift")


func test_the_staff_and_sigil_altar_sells_rolled_staffs_priced_by_their_worth() -> void:
	var body: Actor = _world.wizard(0, Vector2(-400, 0))
	var found: int = -1
	for room in 40:
		_open_shop(room)
		found = _rewards.altars.item_stacks.find_custom(func(stack: ItemStack) -> bool: return stack != null)
		if found >= 0:
			break
	check(found >= 0, "a shop sells a staff in 40 tries")
	if found < 0:
		return
	var stack: ItemStack = _rewards.altars.item_stacks[found]
	var room: int = _rewards.altars.item_rooms[found]
	var altar: int = _rewards.altars.altar_of(_rewards.altars.item_numbers[found])
	check_equal(_rewards.altars.title_of(altar, _world.registry.get_resource(&"rewards", &"shelf") as RewardTable), STAFF_ALTAR, "on the staff and sigil altar")
	var tier: StringName = _rewards.altars.item_ids[found]
	var want: ItemStack = StaffRoll.roll(_rules(tier), StaffRoll.dice_of(_rewards.sim, StaffLines.SHOP_PURPOSE, room, 0))
	check(stack.rolled.same_as(want.rolled), "the run's first shop staff: staff_roll_shop, keyed by the room")
	var price: int = StaffLines.price_of(stack, _rewards._cards())
	check_equal(_rewards.altars.item_prices[found], price, "priced by its worth")
	check_equal(_rewards.price_for(0, _rewards.altars.item_numbers[found]), price, "times the buyer's price_scale (1)")
	var number: int = _rewards.altars.item_numbers[found]
	body.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, price))
	Actor.set_local_place_of(body, _rewards.altars.item_at[found])
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	_world.bus.shelf_buy_requested.emit(0, number)
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	var held: PackedInt32Array = body.inventory.rolled_staffs()
	check_equal(held.size(), 1, "bought into the buyer's inventory")
	if held.size() == 1:
		check(body.inventory.staff(held[0]).rolled.same_as(stack.rolled), "with its numbers")
	check_equal(_rewards.coins_of(0), 0, "for its price")


func test_a_staff_s_price_rises_with_its_worth() -> void:
	var cards: RewardCards = _rewards._cards()
	var low := StaffNumbers.new()
	low.slots = 2
	low.max_mana = 50.0
	low.mana_regen = 5.0
	low.cooldown = 1.5
	low.wind_up = 0.5
	low.first_wait = 1.0
	low.spread = 10.0
	low.damage_mult = StaffRoll.SCALE[&"damage_mult"].x
	var high := StaffNumbers.new()
	high.slots = 12
	high.max_mana = 300.0
	high.mana_regen = 40.0
	high.cooldown = 0.05
	high.damage_mult = StaffRoll.SCALE[&"damage_mult"].y
	var head := _world.registry.get_resource(&"wizard", &"curl") as StaffBase
	check_equal(StaffLines.price_of(ItemStack.of_rolled(head, low), cards), StaffLines.PRICE_LOW, "worth nothing: the lowest price")
	check_equal(StaffLines.price_of(ItemStack.of_rolled(head, high), cards), StaffLines.PRICE_HIGH, "best at everything: the highest")
	var with_card: ItemStack = ItemStack.of_rolled(head, low, [&"bolt"] as Array[StringName])
	with_card.sigils.append(&"cast_on_kill")
	check_equal(StaffLines.price_of(with_card, cards), StaffLines.PRICE_LOW + Altars.card_price(cards.complexities[cards.ids.find(&"bolt")]) + StaffLines.SIGIL_PRICE, "a card and a sigil on it add theirs")


func test_the_three_sources_never_shift_each_other() -> void:
	# A chest's staffs are the same whether or not shops were stocked first, and a shop's whatever chests
	# were rolled before: each source rolls under its own purpose and count.
	_fresh(21)
	for room in 12:
		_chest(room + 1)
	var chests_alone: Array = _chest_staffs()
	for room in 12:
		_open_shop(100 + room)
	var shops_after: Array = _shop_staffs()
	_fresh(21)
	for room in 12:
		_open_shop(100 + room)
	var shops_alone: Array = _shop_staffs()
	for room in 12:
		_chest(room + 1)
	check(not chests_alone.is_empty() and not shops_alone.is_empty(), "both sources rolled staffs (%d, %d)" % [chests_alone.size(), shops_alone.size()])
	check_equal(_chest_staffs(), chests_alone, "the chests' staffs, shops stocked first or not")
	check_equal(shops_after, shops_alone, "the shops' staffs, chests rolled first or not")
	# An elite's roll is its own purpose's: the same room and count under the other two give others.
	var rules: StaffRollRules = _rules(&"rare")
	var elite: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(_rewards.sim, EliteStaffs.PURPOSE, 3, 0))
	var chest: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(_rewards.sim, StaffLines.CHEST_PURPOSE, 3, 0))
	var shop: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(_rewards.sim, StaffLines.SHOP_PURPOSE, 3, 0))
	check(not elite.rolled.same_as(chest.rolled) and not elite.rolled.same_as(shop.rolled) and not chest.rolled.same_as(shop.rolled), "three purposes, three staffs")


func test_the_same_seed_gives_the_same_staffs_and_a_snapshot_keeps_them() -> void:
	_fresh(4)
	for room in 8:
		_chest(room + 1)
		_open_shop(50 + room)
	var first: Array = [_chest_staffs(), _shop_staffs()]
	var snapshot: Snapshot = Snapshot.take({"rewards": _rewards})
	check_equal(snapshot.problems, PackedStringArray(), "nothing it cannot save")
	_fresh(4)
	for room in 8:
		_chest(room + 1)
		_open_shop(50 + room)
	check_equal([_chest_staffs(), _shop_staffs()], first, "the same seed: the same staffs")
	# One more chest and shop past the snapshot, as an uninterrupted run rolls them.
	_chest(9)
	_open_shop(58)
	var going_on: Array = [_chest_staffs(), _shop_staffs()]
	_rewards.altars.clear()
	_rewards._offers.clear()
	_rewards._staff_rolls.fill(0)
	_rewards.altars._staff_rolls = 0
	check_equal(snapshot.restore({"rewards": _rewards}), PackedStringArray(), "restored")
	check_equal([_chest_staffs(), _shop_staffs()], first, "through a snapshot")
	_chest(9)
	_open_shop(58)
	check_equal([_chest_staffs(), _shop_staffs()], going_on, "the staff counts restored: the next ones the same")
