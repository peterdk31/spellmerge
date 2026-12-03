extends "res://tests/support/suite.gd"
## The chests (docs/milestones/run-loop.md, RL3b, "Chests: fewer, bigger, 1 of 3", "Rarity tiers" and
## "Sigils found"): a seat's first chest holds a sigil (from the table's sigil lines only) while the
## seat has taken none, kept on a rejoin and through a snapshot; later chests roll as any; a chest's
## card of any card rolls its tier a tier richer than a drop (never common while a richer card is
## allowed), and deeper (more fights begun) richer still; a roll with no odds (a shop's) picks as it
## always did.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")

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


## Room `room`'s chest from `table` due and rolled.
func _chest(room: int, table: StringName = &"treasure") -> void:
	_world.bus.room_rewards_due.emit(room, table, PackedStringArray(), PackedVector2Array())
	_rewards.step(Fixture.STEP)


## The kinds of seat `seat`'s newest offer's choices.
func _kinds_of_last(seat: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var waiting: Array[Dictionary] = _rewards.waiting_of(seat)
	if waiting.is_empty():
		return out
	for choice: Dictionary in waiting.back()["choices"]:
		out.append(StringName(choice["kind"]))
	return out


func test_every_seats_first_chest_holds_a_sigil() -> void:
	for seed in 40:
		_rewards.free()
		_world.free_all()
		_world = Fixture.new(root)
		_rewards = _make(seed)
		_world.wizard(0)
		_world.wizard(1, Vector2(40, 0))
		_chest(1, [&"treasure", &"challenge", &"secret", &"boss"][seed % 4])
		for seat in 2:
			var kinds: Array[StringName] = _kinds_of_last(seat)
			if kinds.is_empty() or kinds[0] != ItemKinds.SIGIL:
				check(false, "seed %d: seat %d's first chest's first choice is a sigil: %s" % [seed, seat, kinds])
				return
	check(true, "every seat's first chest, every chest table, holds a sigil first")


func test_only_the_first_chest_is_made_to_hold_one() -> void:
	_world.wizard(0)
	var without: int = 0
	for room in 30:
		_chest(room + 1)
		if room > 0 and not _kinds_of_last(0).has(ItemKinds.SIGIL):
			without += 1
	check(without > 0, "later chests roll as any: some hold no sigil (%d of 29)" % without)


func test_a_seat_that_took_a_sigil_is_owed_none_and_a_rejoin_keeps_it() -> void:
	_rewards._took(0, ItemKinds.SIGIL)
	check(_rewards._sigil_given & 1 != 0, "a sigil taken (a shelf's, a chest's) ends the guarantee")
	_rewards._took(1, ItemKinds.CARD)
	check(_rewards._sigil_given & 2 == 0, "another item does not")
	var wizard: Actor = _world.wizard(1, Vector2(40, 0))
	_chest(1)
	check(_rewards._sigil_given & 2 != 0, "seat 1's first chest gave its sigil")
	# Seat 1 leaves and comes back with a new body: its flag is the area's, kept all run.
	var id: int = wizard.id
	wizard.free()
	if _world.table.is_open(id):
		_world.table.close(id)
	_world.wizard(1, Vector2(40, 0))
	_chest(2)
	check(_rewards._sigil_given & 2 != 0, "kept while it was away and as it came back")
	_rewards.begin_run()
	check_equal(_rewards._sigil_given, 0, "a new run owes every seat its sigil again")


func test_a_reroll_of_the_first_chest_keeps_its_sigil() -> void:
	_world.bus.run_stats_ruled.emit([StatChange.make(&"start_reward_rerolls", 5.0)] as Array[StatChange])
	_world.wizard(0)
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	_chest(1)
	var offer: int = int(_rewards.waiting_of(0)[0]["offer"])
	for i in 4:
		_world.bus.reward_reroll_requested.emit(0, offer)
		_world.frames.tick(Fixture.STEP)
		_rewards.step(Fixture.STEP)
		check_equal(_kinds_of_last(0)[0], ItemKinds.SIGIL, "reroll %d: its first choice still a sigil" % i)
	check_equal(_rewards._rerolls[0], 4, "four rerolls spent")


func test_the_guarantee_goes_through_a_snapshot() -> void:
	_world.wizard(0)
	var areas: Dictionary = {"Rewards": _rewards, "Actors": _world.table}
	var snapshot: Snapshot = Snapshot.take(areas)
	_chest(1)
	check(_rewards._sigil_given & 1 != 0, "given")
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	_rewards.rebuild_derived()
	check_equal(_rewards._sigil_given, 0, "the flag is state: restored with the area")
	_chest(1)
	check_equal(_kinds_of_last(0)[0], ItemKinds.SIGIL, "and the first chest after the restore holds its sigil")


## A chest's card rolls a tier richer: over many rolls of a line of any card, no common card while an
## uncommon one is allowed, the shares by the chest's weights; the same roll with no odds (a shop's)
## picks evenly, as it always did.
func test_a_chests_cards_roll_a_tier_richer() -> void:
	var cards: RewardCards = RewardCards.gather(_world.registry.get_all(&"spells"))
	var odds := ChestOdds.new()
	odds.tier_weights = LootRules.tier_weights(0.0, 0, LootRules.CHEST_RICHER)
	for id: StringName in cards.ids:
		odds.tiers.append(_world.spells.component_tier(id))
	var table := RewardTable.new()
	table.id = &"cards"
	table.entries = [RewardEntry.make(ItemKinds.CARD)] as Array[RewardEntry]
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	var rolls: int = 3000
	for seed in rolls:
		var offer := RewardOffer.new()
		RewardRoll.fill(offer, table, 1, Sim.seeded(seed), 0, 0, cards, RewardRoll.PURPOSE, RewardRoll.CARD_PURPOSE, [], null, odds)
		counts[odds.tiers[cards.ids.find(offer.ids[0])]] += 1
	check_equal(counts[LootTier.COMMON], 0, "never a common card from a chest")
	var uncommon: float = float(counts[LootTier.UNCOMMON]) / float(rolls)
	check(absf(uncommon - 0.666) < 0.03, "uncommon by the drops' common weight (%.3f)" % uncommon)
	check(counts[LootTier.FABLED] > 0, "fabled now and then (%d of %d)" % [counts[LootTier.FABLED], rolls])
	var even := 0
	for seed in 200:
		var offer := RewardOffer.new()
		RewardRoll.fill(offer, table, 1, Sim.seeded(seed), 0, 0, cards)
		var sim: Sim = Sim.seeded(seed)
		if offer.ids[0] == cards.ids[sim.chance_int(RewardRoll.CARD_PURPOSE, 0, 0, cards.size())]:
			even += 1
	check_equal(even, 200, "with no odds (a shop's shelf) a card is picked evenly, as before")


func test_a_chest_deeper_in_the_run_rolls_richer() -> void:
	_world.wizard(0)
	check_equal(_rewards._chest_odds(RewardCards.new(), ChestOdds.TIER_PURPOSE).tier_weights, LootRules.tier_weights(0.0, 0, LootRules.CHEST_RICHER), "no fight begun: a tier richer, no depth")
	for room in 5:
		_rewards.loot.filled(room, 1)
		_rewards.loot.begin(room, 1)
	check_equal(_rewards._chest_odds(RewardCards.new(), ChestOdds.TIER_PURPOSE).tier_weights, LootRules.tier_weights(0.0, 5, LootRules.CHEST_RICHER), "five fights begun: the depth's shift too")
