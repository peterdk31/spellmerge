extends "res://tests/support/suite.gd"
## What a boss leaves beside its chest (gameplay/rewards/boss_staffs.gd; the owner, 2026-12-29: "Everyone picks 1 of
## 3, empty"): each player an offer of three staffs of their own, no card and no sigil on them, each best at another
## number and told so by its name; better in a later place; one picked is taken and the others gone; a reward reroll
## rolls all three anew; and no other roll shifts by them.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const ROOM: int = 6
const SPOTS: PackedVector2Array = [Vector2(0, 0), Vector2(40, 0), Vector2(80, 0), Vector2(120, 0)]

var _world: Fixture
var _rewards: RewardsScript


func after_each() -> void:
	_free()


func _free() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	if _world != null:
		_world.free_all()
		_world = null


func _start(seed: int, players: int = 1) -> void:
	_free()
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(seed)
	root.add_child(_rewards)
	for seat in players:
		_world.wizard(seat, Vector2(-400 + 40 * seat, 0))


## The boss of room `room`, of the run's `place`th place, falls: its chest and its staffs, as Flow says them.
func _boss_falls(room: int, place: int) -> void:
	_world.bus.run_place_told.emit(room, place)
	_world.bus.room_rewards_due.emit(room, &"boss", SPOTS)
	_world.bus.room_staffs_due.emit(room, SPOTS)
	_rewards.step(Fixture.STEP)


func _picks() -> Array[RewardOffer]:
	return _rewards._offers.filter(func(offer: RewardOffer) -> bool: return offer.table == BossStaffs.TABLE)


static func _rows(offer: RewardOffer) -> Array:
	return offer.stacks.map(func(stack: ItemStack) -> Array: return StaffRow.of(stack) if stack != null and stack.staff != null else [])


func test_each_player_gets_a_pick_of_three_empty_staffs_beside_the_chest() -> void:
	_start(3, 4)
	_boss_falls(ROOM, 1)
	check_equal(_rewards._offers.size(), 8, "a chest and a pick each")
	var picks: Array[RewardOffer] = _picks()
	check_equal(picks.size(), 4, "one pick a player")
	var seen: Array = []
	for at in picks.size():
		var offer: RewardOffer = picks[at]
		check_equal(offer.seat, at, "its own")
		check(offer.lying and offer.at == SPOTS[at], "lying at its spot")
		check_equal(offer.size(), BossStaffs.COUNT, "three staffs")
		check(not seen.has(_rows(offer)), "not another player's")
		seen.append(_rows(offer))
		for stack: ItemStack in offer.stacks:
			check(stack.cards.all(func(card: StringName) -> bool: return card == &"") and (stack.sigils.is_empty() or stack.staff.unique), "empty")


func test_the_three_are_unlike_and_say_what_each_is_best_at() -> void:
	var words: Dictionary[StringName, bool] = {}
	for seed in 60:
		_start(seed)
		for place in [1, 3, 5] as Array[int]:
			var offer := RewardOffer.new()
			BossStaffs.roll_into(offer, _rewards._sim(), 0, ROOM + place, place, _world.registry)
			var heads: Dictionary[StringName, bool] = {}
			var firsts: Dictionary[StringName, bool] = {}
			var builds: Dictionary[Array, bool] = {}
			for stack: ItemStack in offer.stacks:
				heads[stack.staff.id] = true
				builds[[stack.rolled.slots, stack.rolled.damage_mult, stack.rolled.cooldown]] = true
				var word := StringName(stack.shown_name().get_slice(" ", 0))
				firsts[word] = true
				words[word] = true
			check_equal(heads.size(), 3, "seed %d, place %d: three heads" % [seed, place])
			check_equal(firsts.size(), 3, "seed %d, place %d: three words (%s)" % [seed, place, firsts.keys()])
			# Not three that are all the best at everything a player feels most (as they once were).
			check_equal(builds.size(), 3, "seed %d, place %d: slots, damage and cooldown differ (%s)" % [seed, place, builds.keys()])
			# What the first is named for is better on it than on the two others.
			var rules := _world.registry.get_resource(StaffRoll.FOLDER, offer.ids[0]) as StaffRollRules
			for stack: ItemStack in offer.stacks:
				var field: StringName = _field_of(rules, stack)
				if field == &"":
					check(stack.staff.unique, "only a unique staff has no such word")
					continue
				for other: ItemStack in offer.stacks:
					if other != stack and not other.staff.unique:
						check(StaffRoll.quality_on(stack.rolled.value_of(field), StaffRoll.GROWTH.range_at(field, place, rules.range_of(field))) > StaffRoll.quality_on(other.rolled.value_of(field), StaffRoll.GROWTH.range_at(field, place, rules.range_of(field))), "seed %d, place %d: %s has the best %s (%s, %s)" % [seed, place, stack.shown_name(), field, stack.rolled, other.rolled])
	check(words.size() >= 5, "over many bosses every kind comes (%s)" % [words.keys()])


static func _field_of(rules: StaffRollRules, stack: ItemStack) -> StringName:
	for field: String in rules.words:
		if stack.shown_name().begins_with(str(rules.words[field]) + " "):
			return StringName(field)
	return &""


## Regression (2027-01-01): the card said "Wind-up 0.45s" and the numbers under it 0s, as the view had no wind-up.
func test_an_offered_staff_is_shown_with_every_number_it_was_rolled_with() -> void:
	_start(4)
	for place in [1, 3, 5] as Array[int]:
		var offer := RewardOffer.new()
		BossStaffs.roll_into(offer, _rewards._sim(), 0, ROOM + place, place, _world.registry)
		for stack: ItemStack in offer.stacks:
			var view: Dictionary = _rewards._staff_view(stack)
			for field: StringName in StaffNumbers.FIELDS:
				check_equal(float(view.get(String(field), -1.0)), stack.rolled.value_of(field), "%s's %s" % [stack.shown_name(), field])


func test_a_later_boss_leaves_better_ones() -> void:
	_start(11)
	var before: float = 0.0
	for place in range(1, 6):
		var worth: float = 0.0
		for room in 40:
			var offer := RewardOffer.new()
			BossStaffs.roll_into(offer, _rewards._sim(), 0, room, place, _world.registry)
			for stack: ItemStack in offer.stacks:
				worth += StaffRoll.value(stack.rolled)
		check(worth > before, "place %d: %s after %s" % [place, worth, before])
		before = worth


## How often each rare kind lay in 1200 picks of the `place`th place, left by `boss`.
func _rare_found(place: int, boss: StringName) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	for room in 1200:
		var offer := RewardOffer.new()
		BossStaffs.roll_into(offer, _rewards._sim(), room % 4, room, place, _world.registry, boss)
		check_equal(offer.size(), BossStaffs.COUNT, "three still")
		var rare: Array[ItemStack] = offer.stacks.filter(func(stack: ItemStack) -> bool: return stack.staff.unique)
		check(rare.size() <= 1, "one at the most")
		for stack: ItemStack in rare:
			found[stack.staff.id] = found.get(stack.staff.id, 0) + 1
	return found


func _total(found: Dictionary[StringName, int]) -> int:
	return found.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func test_a_unique_staff_lies_there_one_time_in_five_whatever_the_place() -> void:
	_start(21)
	var tier := _world.registry.get_resource(StaffRoll.FOLDER, BossStaffs.TIER) as StaffRollRules
	for place in range(1, 6):
		var found: Dictionary[StringName, int] = _rare_found(place, &"")
		check(absf(_total(found) / 1200.0 - tier.rare_chance) < 0.04, "place %d: %s of 1200, the one chance %s" % [place, found, tier.rare_chance])
		for id: StringName in _world.registry.get_ids(StaffRoll.FOLDER):
			var kind := _world.registry.get_resource(StaffRoll.FOLDER, id) as StaffRollRules
			if kind.boss_from > 0:
				check_equal(found.has(kind.heads[0].id), place >= kind.boss_from, "place %d: %s from place %d on" % [place, id, kind.boss_from])


func test_a_boss_leaves_its_own_more_often_and_others_still() -> void:
	_start(22)
	var found: Dictionary[StringName, int] = _rare_found(3, &"last_mourner")
	var own: float = float(found.get(&"last_word", 0)) / float(_total(found))
	# Half the time its own, and its share of the other half among the five whose place has come.
	check(absf(own - 0.6) < 0.1, "its own %s of the time (%s)" % [own, found])
	check(found.has(&"wellspring") and found.has(&"broomstick"), "the others too (%s)" % found)


func test_the_boss_that_fell_is_known_to_its_pick_and_kept() -> void:
	_start(23)
	var loot: Object = _rewards.loot
	check_equal(loot.call("boss_of", ROOM), &"", "none fell there")
	loot.call("set_boss", ROOM, &"old_broom")
	check_equal(loot.call("boss_of", ROOM), &"old_broom", "known")
	check_equal(loot.call("saved_problem"), "", "a save of it is whole")
	var body := own(Actor.new()) as Actor
	body.data = _world.registry.get_resource(&"bosses", &"last_mourner") as EnemyBase
	body.room = ROOM + 1
	_rewards.call("_on_enemy_died", 0, body, Vector2.ZERO, -1)
	check_equal(loot.call("boss_of", ROOM + 1), &"last_mourner", "noted as it falls")
	body.data = _world.registry.get_resource(&"bosses", &"cane") as EnemyBase
	_rewards.call("_on_enemy_died", 0, body, Vector2.ZERO, -1)
	check_equal(loot.call("boss_of", ROOM + 1), &"last_mourner", "a boss's partner that falls after it is no boss")
	# A save from before bosses were kept: filled, none known.
	loot.set("_bosses", [] as Array[StringName])
	check_equal(loot.call("saved_problem"), "", "an older save is taken")
	check_equal(loot.call("boss_of", ROOM), &"", "no boss known in it")


## A staff's power is a sigil (the owner, 2027-01-01): the boss leaves it with that on it, and nowhere else is it found.
func test_the_last_word_and_the_good_leg_come_with_their_sigil() -> void:
	_start(24)
	var with: Dictionary[StringName, Array] = {}
	for room in 400:
		for boss: StringName in [&"last_mourner", &"crutch"] as Array[StringName]:
			var offer := RewardOffer.new()
			BossStaffs.roll_into(offer, _rewards._sim(), room % 4, room, 5, _world.registry, boss)
			for stack: ItemStack in offer.stacks:
				if with.has(stack.staff.id):
					check_equal(stack.sigils, with[stack.staff.id], "%s: always the same" % stack.staff.id)
				with[stack.staff.id] = stack.sigils
	check_equal(with.get(&"last_word"), [&"last_word"] as Array[StringName], "the Last Word's")
	check_equal(with.get(&"good_leg"), [&"travel_light"] as Array[StringName], "the Good Leg's")
	for id: StringName in with:
		check(id in [&"last_word", &"good_leg"] or with[id].is_empty(), "%s comes with none" % id)
	for table: RewardTable in _world.registry.get_all(&"rewards").filter(func(content: Resource) -> bool: return content is RewardTable):
		for entry: RewardEntry in table.entries:
			check(not entry.id in [&"last_word", &"travel_light"], "%s gives none" % table.id)
	for rules: StaffRollRules in _world.registry.get_all(StaffRoll.FOLDER).filter(func(content: Resource) -> bool: return content is StaffRollRules):
		check(rules.boss_from > 0 or not (rules.sigils.has(&"last_word") or rules.sigils.has(&"travel_light")), "no staff rolled by %s has one" % rules.id)


## What lies beside it is what would lie there without it: a chance of its own shifts no other roll.
func test_the_two_beside_a_unique_staff_are_as_without_it() -> void:
	_start(21)
	var tier := _world.registry.get_resource(StaffRoll.FOLDER, BossStaffs.TIER) as StaffRollRules
	var was: float = tier.rare_chance
	for room in 20:
		var rows: Array = []
		for chance: float in [0.0, 1.0]:
			tier.rare_chance = chance
			var offer := RewardOffer.new()
			BossStaffs.roll_into(offer, _rewards._sim(), 0, room, 4, _world.registry)
			check_equal(offer.stacks[2].staff.unique, chance == 1.0, "one by its chance")
			rows.append(_rows(offer).slice(0, 2))
		check_equal(rows[0], rows[1], "the same two")
	tier.rare_chance = was


func test_one_is_taken_and_the_others_are_gone() -> void:
	_start(5)
	_boss_falls(ROOM, 2)
	var offer: RewardOffer = _picks()[0]
	var want: StaffNumbers = offer.stack_of(1).rolled
	var body := _world.table.node_of(0) as Actor
	_world.bus.reward_pick_requested.emit(0, offer.number, 1)
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	check(_picks().is_empty(), "the pick is gone")
	check_equal(_rewards._offers.size(), 1, "the chest still lies")
	var held: Array[StaffNumbers] = []
	for number: int in body.inventory.rolled_staffs():
		held.append(body.inventory.staff(number).rolled)
	for stack: ItemStack in body.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.STAFF)):
		held.append(stack.rolled)
	check(held.any(func(numbers: StaffNumbers) -> bool: return numbers != null and numbers.same_as(want)), "the wizard has the one it picked")


func test_a_reward_reroll_rolls_three_new_ones() -> void:
	_start(5)
	_boss_falls(ROOM, 2)
	var offer: RewardOffer = _picks()[0]
	var before: Array = _rows(offer)
	_rewards._give(0, ItemKinds.REROLL, RerollBase.REWARD, 1)
	_world.bus.reward_reroll_requested.emit(0, offer.number)
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	check_equal(offer.size(), BossStaffs.COUNT, "three again")
	check(_rows(offer) != before, "others")


## A seat's chests roll as they would with no boss's staffs between them.
func test_no_other_roll_shifts_by_them() -> void:
	var with_them: Array = []
	var without: Array = []
	for pick: bool in [true, false] as Array[bool]:
		_start(9)
		for room in 8:
			_world.bus.room_rewards_due.emit(room + 1, &"secret", SPOTS)
			if pick:
				_world.bus.room_staffs_due.emit(room + 1, SPOTS)
			_rewards.step(Fixture.STEP)
		for offer: RewardOffer in _rewards._offers:
			if offer.table != BossStaffs.TABLE:
				(with_them if pick else without).append([offer.kinds, offer.ids, offer.counts, _rows(offer)])
	check_equal(with_them, without, "the same chests")


## The party moves on with the pick still lying: it waits on its seat's corner panel, as a chest does.
func test_left_behind_it_waits() -> void:
	_start(5)
	_world.bus.room_rewards_due.emit(ROOM, &"boss", SPOTS)
	_world.bus.room_staffs_due.emit(ROOM, SPOTS)
	_world.bus.chamber_left.emit(ROOM)
	_rewards.step(Fixture.STEP)
	check_equal(_rewards._offers.size(), 2, "both rolled")
	for offer: RewardOffer in _rewards._offers:
		check(not offer.lying, "%s waits, lying nowhere" % offer.table)
