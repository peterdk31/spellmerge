extends "res://tests/support/suite.gd"
## Tests for the Sendoff (kept staffs KS3, docs/milestones/kept-staffs.md): a staff sent home leaves the run with its
## numbers and sigils, its cards staying behind; whoever has none left in hand gets a walking stick that can cast; one
## a seat and slingshot; a full rack asks which comes down; four send in one tick.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const CARDS: StringName = &"cards"
const SLING: Vector2 = Vector2.ZERO
const FAR: Vector2 = Vector2(-400, 0)
const SEED: int = 3

var _world: Fixture
var _rewards: RewardsScript
## [player, staff, instead, at] of each staff sent, [player, reason] of each refused, and by seat the last said near.
var _sent: Array = []
var _refused: Array = []
var _near: Dictionary = {}


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(SEED)
	_rewards.sim.meta = RunMeta.new()
	root.add_child(_rewards)
	_sent.clear()
	_refused.clear()
	_near.clear()
	_world.bus.staff_sent_home.connect(func(player: int, staff: KeptStaff, instead: KeptStaff, at: Vector2) -> void: _sent.append([player, staff, instead, at]))
	_world.bus.staff_send_refused.connect(func(player: int, reason: StringName) -> void: _refused.append([player, reason]))
	_world.bus.sendoff_near_changed.connect(func(player: int, near: bool, _at: Vector2, staffs: Array[Dictionary], rack: Array[Dictionary]) -> void: _near[player] = [near, staffs, rack])


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


func _wizard(seat: int, at: Vector2) -> Actor:
	return _world.wizard(seat, at, Fixture.NO_CARDS, _world.registry.get_resource(&"wizard", &"curl") as StaffBase)


func _open(room: int = 5, at: Vector2 = SLING) -> void:
	_world.bus.special_room_opened.emit(room, RoomKind.FILL_SENDOFF, &"", Rect2(), PackedVector2Array(), at)
	_tick()


func _send(seat: int, number: int, instead: int = Sendoffs.NONE) -> void:
	_world.bus.staff_send_requested.emit(seat, number, instead)
	_tick()


## `body` with no card but those it is given, and the one staff on hand 0 holding `row`.
func _only(body: Actor, row: Array[StringName]) -> int:
	var bag: Inventory = body.inventory
	var first: int = bag.hands()[0]
	for number: int in bag.numbers():
		bag.set_cards(number, [] as Array[StringName])
		if number != first:
			bag.give_up(number)
	for stack: ItemStack in bag.stacks_in(CARDS):
		bag.take(CARDS, stack.id, stack.count, stack.level)
	for id: StringName in row:
		bag.add(ItemStack.card(id))
	check_equal(bag.set_cards(first, row), Inventory.Refusal.NONE, "the staff holds %s" % [row])
	return first


func _rack(count: int) -> void:
	for at in count:
		var numbers := StaffNumbers.new()
		numbers.name = "Old %s" % char(65 + at)
		var hung := KeptStaff.new()
		hung.id = &"curl"
		hung.numbers = numbers
		hung.run_seed = at + 1
		check(_rewards.sim.meta.hang(hung), "hung %d" % at)


func test_a_staff_goes_home_with_its_sigils_and_its_cards_stay() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	var numbers: PackedInt32Array = one.inventory.numbers()
	check(numbers.size() >= 2, "two staffs to begin with")
	var gone: ItemStack = one.inventory.staff(numbers[0])
	var bolts: int = one.inventory.count_of(CARDS, &"bolt")
	one.inventory.set_cards(numbers[0], [&"bolt"] as Array[StringName])
	_send(0, numbers[0])
	check_equal(_refused, [], "not refused")
	check_equal(_sent.size(), 1, "sent")
	if _sent.size() != 1:
		return
	var kept: KeptStaff = _sent[0][1]
	check_equal([kept.id, kept.sigils, kept.run_seed, kept.spent], [gone.id, gone.sigils, SEED, 0], "the staff itself, of this run")
	check(kept.numbers.same_as(gone.numbers()), "its numbers as they were")
	check_equal([_sent[0][0], _sent[0][2], _sent[0][3]], [0, null, SLING], "by seat 0, in no other's place, at the slingshot")
	check(not one.inventory.numbers().has(numbers[0]), "gone from its holder")
	check_equal(one.inventory.numbers().size(), numbers.size() - 1, "no stick for who still holds a staff")
	check(one.inventory.count_of(CARDS, &"bolt") >= bolts, "its card in the bag")


## Regression: the slingshot's menu showed a staff without the cards the Staffsmith built into it.
func test_the_menu_is_told_the_cards_built_in() -> void:
	var one: Actor = _wizard(0, SLING)
	var built: Array[StringName] = [&"homing"]
	var number: int = one.inventory.hands()[0]
	check_equal(one.inventory.renumber(number, one.inventory.staff(number).numbers().with_built_in(built)), Inventory.Refusal.NONE, "one built in")
	_rack(RunMeta.MOST_SENT)
	var hung: Array[KeptStaff] = _rewards.sim.meta.rack
	hung[0] = hung[0].opened(&"homing", 40)
	_open()
	var told: Array = _near[0]
	for views: Array in [[told[1].filter(func(view: Dictionary) -> bool: return view["number"] == number)], [told[2].filter(func(view: Dictionary) -> bool: return not (view["numbers"] as StaffNumbers).built_in.is_empty())]]:
		check_equal(views[0].size(), 1, "told")
		if views[0].size() == 1:
			check_equal((views[0][0]["staff"] as StaffBase).built_in.map(func(graft: CardGraft) -> StringName: return graft.card), [&"homing"], "%s with its card" % [views[0][0]["name"]])


func test_the_last_staff_leaves_a_stick_that_casts_its_cards() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	var number: int = _only(one, [&"fire", &"bolt", &"double", &"frost"] as Array[StringName])
	_send(0, number)
	var held: ItemStack = one.inventory.staff(one.inventory.hands()[0])
	check(held != null and held.id == Sendoffs.STICK.id, "a walking stick in the same hand")
	if held == null:
		return
	check_equal(held.cards, [&"bolt", &"fire", &"double", &"frost"] as Array[StringName], "one that casts first, then the others in order")
	check(one.caster.holds(0), "its caster holds it")


func test_what_does_not_fit_on_the_stick_stays_in_the_bag() -> void:
	var cards: Array[StringName] = [&"fire", &"bolt", &"double", &"frost", &"bolt"]
	var row: Dictionary = Sendoffs.stick_cards(cards, PackedInt32Array([1, 3, 1, 1, 1]), [] as Array[ItemStack], func(row_of: Array[StringName], _levels: PackedInt32Array) -> bool: return row_of[0] == &"bolt")
	check_equal(row["cards"], [&"bolt", &"fire", &"double", &"frost"] as Array[StringName], "as many as it has slots")
	check_equal([row["levels"], row["new"]], [PackedInt32Array([3, 1, 1, 1]), false], "at their levels")


func test_who_has_no_spell_at_all_is_given_a_bolt() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	_send(0, _only(one, [&"fire"] as Array[StringName]))
	check_equal(one.inventory.cards_of(one.inventory.hands()[0]), [&"bolt", &"fire", &"", &""] as Array[StringName], "a new Bolt, then its own")


## The stick would stop for good at a cast it cannot pay for: what comes after it stays in the bag.
func test_a_cast_it_cannot_pay_for_stays_behind() -> void:
	var pays := func(row_of: Array[StringName], _levels: PackedInt32Array) -> bool: return not row_of.has(&"double")
	var row: Dictionary = Sendoffs.stick_cards([&"bolt", &"fire", &"double", &"frost"] as Array[StringName], PackedInt32Array([1, 2, 1, 1]), [] as Array[ItemStack], pays)
	check_equal([row["cards"], row["levels"]], [[&"bolt", &"fire"] as Array[StringName], PackedInt32Array([1, 2])], "all before it")
	check(_rewards._stick_casts([&"bolt", &"bolt"] as Array[StringName], PackedInt32Array([1, 1])), "two cheap ones")


## A bag with room for fewer cards than the staff held: what it dropped is not on the stick, which casts all the same.
func test_a_full_bag_still_leaves_a_stick_that_casts() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	var number: int = _only(one, [&"fire", &"frost", &"double"] as Array[StringName])
	one.inventory.set_capacity(CARDS, 1)
	_send(0, number)
	var held: ItemStack = one.inventory.staff(one.inventory.hands()[0])
	check(held != null and held.cards[0] == &"bolt", "a new Bolt, though the bag is full")
	check_equal(one.inventory.copies(CARDS) + 4 - held.cards.count(&""), 2, "the Bolt and the one card the bag had room for")


func test_a_spell_in_the_bag_goes_on_the_stick_before_a_new_one() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	var number: int = _only(one, [] as Array[StringName])
	one.inventory.add(ItemStack.card(&"fire"))
	one.inventory.add(ItemStack.card(&"bolt", 1, 2))
	_send(0, number)
	var stick: int = one.inventory.hands()[0]
	check_equal([one.inventory.cards_of(stick)[0], one.inventory.levels_of(stick)[0]], [&"bolt", 2], "the bag's own, at its level")
	check_equal(one.inventory.count_of(CARDS, &"bolt"), 0, "none made")


func test_refused_and_nothing_changed() -> void:
	var one: Actor = _wizard(0, FAR)
	_open()
	var numbers: PackedInt32Array = one.inventory.numbers()
	_send(0, numbers[0])
	one.set_place(SLING)
	_tick()
	_send(0, 9999)
	check_equal(_refused, [[0, Sendoffs.REFUSED_REACH], [0, Sendoffs.REFUSED_NO_STAFF]], "out of reach, then a staff it has not")
	check_equal(one.inventory.numbers(), numbers, "it holds what it held")
	_send(0, numbers[0])
	_send(0, numbers[1])
	check_equal(_refused[-1], [0, Sendoffs.REFUSED_SENT], "one a player at one slingshot")
	check_equal(_sent.size(), 1, "one sent")
	check_equal(_near[0], [true, [], []], "and its menu is told so")
	_open(6, SLING + Vector2(0, 200))
	one.set_place(SLING + Vector2(0, 200))
	_tick()
	_send(0, numbers[1])
	check_equal(_sent.size(), 2, "another slingshot takes another")


func test_a_full_rack_asks_which_comes_down() -> void:
	var one: Actor = _wizard(0, SLING)
	var two: Actor = _wizard(1, SLING)
	_rack(RunMeta.MOST_SENT)
	_open()
	check_equal((_near[0][2] as Array).size(), RunMeta.MOST_SENT, "the rack is shown")
	_send(0, one.inventory.numbers()[0])
	check_equal(_refused, [[0, Sendoffs.REFUSED_FULL]], "no place named")
	_send(0, one.inventory.numbers()[0], 3)
	check_equal((_sent[0][2] as KeptStaff).numbers.name, "Old D", "the fourth comes down")
	var hung: Array = _near[1][2]
	check_equal([hung[3]["name"], hung[-1]["peg"]], ["Old E", RunMeta.MOST_SENT], "the other is shown the rack as it hangs now")
	_send(1, two.inventory.numbers()[0], 3)
	check_equal(_refused[-1], [1, Sendoffs.REFUSED_FULL], "one pressed before seeing it takes down no other")
	_send(1, two.inventory.numbers()[0], 4)
	check_equal((_sent[1][2] as KeptStaff).numbers.name, "Old E", "but the one on the peg it names")
	check_equal(_rewards.sendoffs.rack(_rewards.sim.meta).size(), RunMeta.MOST_SENT, "still full, never over")
	check_equal(_rewards.sim.meta.rack.size(), RunMeta.MOST_SENT, "the run's start is not changed")


## The staffs bosses' falls hung there (`KeptStaff.given`) have hooks of their own.
func test_a_given_staff_takes_no_room_and_never_comes_down() -> void:
	var one: Actor = _wizard(0, SLING)
	check(_rewards.sim.meta.hang(KeptStaff.given(load("res://content/wizard/staffs/crown/crown.tres") as StaffBase)), "the Crown hangs there")
	_rack(RunMeta.MOST_SENT)
	_open()
	check_equal((_near[0][2] as Array).size(), RunMeta.MOST_SENT, "full, and the Crown not among those that may come down")
	_send(0, one.inventory.numbers()[0], 0)
	check_equal(_refused, [[0, Sendoffs.REFUSED_FULL]], "nor by name")
	_send(0, one.inventory.numbers()[0], 1)
	check_equal(_sent.size(), 1, "another does")


func test_a_given_staff_leaves_room_for_the_last_one_sent() -> void:
	var one: Actor = _wizard(0, SLING)
	check(_rewards.sim.meta.hang(KeptStaff.given(load("res://content/wizard/staffs/crown/crown.tres") as StaffBase)), "the Crown hangs there")
	_rack(RunMeta.MOST_SENT - 1)
	_open()
	_send(0, one.inventory.numbers()[0])
	check_equal(_sent.size(), 1, "one more goes home and none comes down")


func test_four_send_in_one_tick_and_alike_ones_are_told_apart() -> void:
	var bodies: Array[Actor] = []
	for seat in 4:
		bodies.append(_wizard(seat, SLING + Vector2(seat * 6, 0)))
	_open()
	for seat in 4:
		_world.bus.staff_send_requested.emit(seat, bodies[seat].inventory.numbers()[0], Sendoffs.NONE)
	_tick()
	check_equal(_sent.size(), 4, "nobody waits")
	for a in _sent.size():
		for b in a:
			check(not (_sent[a][1] as KeptStaff).is_from(_sent[b][1]), "%d and %d are two staffs" % [a, b])


func test_it_is_kept_by_a_saved_run_and_told_again_after_a_restore() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	_send(0, one.inventory.numbers()[0])
	var record: Dictionary = RunKeep.write(_rewards.sendoffs)
	var back := Sendoffs.new()
	check_equal(RunKeep.read(record, back, "sendoffs"), "", "read back")
	check(back.sent.size() == 1 and back.sent[0].equals(_sent[0][1]) and back.has_sent(0, 0), "with what was sent, and by whom")
	_near.clear()
	_rewards.rebuild_derived()
	check_equal(_near[0][0], true, "near, said again")


## Gone on with in a new map (an update took a room away) the run knows what it sent, and its slingshots are gone.
func test_a_new_map_keeps_what_was_sent() -> void:
	var one: Actor = _wizard(0, SLING)
	_open()
	_send(0, one.inventory.numbers()[0])
	var made := RunCheckpoint.new()
	made.run = "run"
	check_equal(made.keep(&"rewards", _rewards), "", "kept")
	var read := RunCheckpoint.new()
	check_equal(read.decode(made.encode()), "", "read")
	read.moved = true
	var back := RewardsScript.new()
	check_equal(read.give_back(&"rewards", back), "", "given back")
	check_equal([back.sendoffs.sent.size(), back.sendoffs.down, back.sendoffs.sling_rooms.size()], [1, PackedInt32Array([Sendoffs.NONE]), 0], "the staff sent, no slingshot")
	back.free()


## A staff taken along from the rack is home already (kept staffs KS4).
func test_a_staff_from_the_rack_stays() -> void:
	var one: Actor = _wizard(0, SLING)
	var lent: ItemStack = one.inventory.staff(one.inventory.numbers()[0])
	lent.peg = 4
	check(one.inventory.add(lent), "one lent to it")
	var number: int = StaffRack.number_of(4, one.inventory)
	_open()
	check_equal((_near[0][1] as Array).map(func(view: Dictionary) -> bool: return view["home"]).count(true), 1, "said of that one")
	_send(0, number)
	check_equal([_refused, _sent], [[[0, Sendoffs.REFUSED_HOME]], []], "refused, and why")
	check(one.inventory.numbers().has(number), "still held")
