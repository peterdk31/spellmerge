extends "res://tests/support/suite.gd"
## Tests for the fights' drops (docs/milestones/run-loop.md, RL3a, "Drops" and "Rarity tiers";
## gameplay/rewards/loot.gd, core/base/loot_rules.gd, core/base/loot_lean.gd): the tiers fall by their
## weights over many seeds and a card is of the tier rolled; a fight of N foes with P players drops
## exactly P cards whatever the order of its deaths; adds and bosses drop none; the lean prefers the
## party's element; two seeds give two drops, one seed the same, through a snapshot too; a drop lies
## where its foe fell (Items) and the first seat in a tick takes it; at most LOOT_LYING_MOST lie.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const ItemsScript := preload("res://gameplay/items/items.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const ROOM: int = 3

var _world: Fixture
var _rewards: RewardsScript
var _items: ItemsScript
## Every loot_drop_requested [id, place, room].
var _drops: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = _make(7)
	_items = ItemsScript.new()
	_items.events = _world.bus
	_items.actors = _world.table
	_items.projectiles = _world.projectiles
	_items.spells = _world.spells
	_items.registry = _world.registry
	_items.frames = _world.frames
	root.add_child(_items)
	_drops.clear()
	_world.bus.loot_drop_requested.connect(func(stack: ItemStack, place: Vector2, room: int) -> void: _drops.append([stack.id, place, room]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_items.free()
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


## Room `room` filled with `foes` imps at loot scale `loot_scale`, and its fight begun with the seats
## `seats`.
func _fight(room: int, foes: int, seats: PackedInt32Array, loot_scale: float = 1.0) -> void:
	var enemies: Array[StringName] = []
	for i in foes:
		enemies.append(IMP.id)
	_world.bus.run_room_filled.emit(room, enemies, 1.0, 1, 0, 0.0, [] as Array[StringName], [], loot_scale)
	_world.bus.room_fight_begun.emit(room, seats)


## A foe of `data` of home room `home`, in the tree on the world's services.
func _foe(data: EnemyBase, home: int, is_add: bool = false) -> Actor:
	var foe := Actor.new()
	foe.data = data
	foe.home_room = home
	foe.is_add = is_add
	foe.events = _world.bus
	foe.combat = _world.combat
	foe.projectiles = _world.projectiles
	foe.spells = _world.spells
	foe.actors = _world.table
	foe.sim = Sim.seeded(7)
	root.add_child(foe)
	foe.ticking = false
	return foe


func _kill(foe: Actor, at: Vector2) -> void:
	_world.bus.enemy_died.emit(0, foe, at, -1)
	foe.free()


## The cards as the registry has them, and each one's tier.
func _cards() -> RewardCards:
	return RewardCards.gather(_world.registry.get_all(ItemKinds.content_of(ItemKinds.CARD)[0]))


func _tiers(cards: RewardCards) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id: StringName in cards.ids:
		out.append(_world.spells.component_tier(id))
	return out


func test_the_tiers_fall_by_their_weights() -> void:
	var weights: PackedFloat64Array = LootRules.tier_weights(0.0)
	check_equal(weights, LootRules.FIGHT_WEIGHTS, "no luck: the table's weights")
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	var sim: Sim = Sim.seeded(5)
	var rolls: int = 20000
	for i in rolls:
		counts[LootRules.tier_of(weights, sim.chance(Loot.TIER_PURPOSE, i % 17, i))] += 1
	var total: float = 0.0
	for weight: float in weights:
		total += weight
	for tier in counts.size():
		var share: float = float(counts[tier]) / float(rolls)
		var wanted: float = weights[tier] / total
		check(absf(share - wanted) < 0.012, "tier %d falls by its weight (%.4f, wanted %.4f)" % [tier, share, wanted])
	var lucky: PackedFloat64Array = LootRules.tier_weights(1.0)
	check_equal(lucky[0], weights[0], "luck leaves common as it is")
	check(lucky[4] / lucky[3] > weights[4] / weights[3], "and lifts each rarer tier more")
	check_equal(LootRules.tier_of(LootRules.tier_weights(-1.0), 0.999), LootTier.COMMON, "no luck at all: only common")


## RL3b (the owner, 2026-12-03): deeper rooms shift a few points from common toward rare and up,
## drops and chests alike, at most DEPTH_SHIFT_MOST; a chest a tier richer; the total kept.
func test_deeper_rooms_shift_the_tiers_up() -> void:
	var total: float = 0.0
	for weight: float in LootRules.FIGHT_WEIGHTS:
		total += weight
	var deep: PackedFloat64Array = LootRules.tier_weights(0.0, 8)
	check(absf(deep[LootTier.COMMON] - 60.6) < 0.001 and absf(deep[LootTier.UNCOMMON] - 23.0) < 0.001, "eight fights in: 6 points off common, uncommon as it is: %s" % [deep])
	check(absf(deep[LootTier.RARE] - 11.2) < 0.001 and absf(deep[LootTier.VERY_RARE] - 3.7) < 0.001 and absf(deep[LootTier.FABLED] - 1.5) < 0.001, "shared to rare, very rare and fabled: %s" % [deep])
	check_equal(LootRules.tier_weights(0.0, 30), deep, "never more than the most")
	var last: float = LootRules.FIGHT_WEIGHTS[LootTier.COMMON] + 1.0
	for depth in 9:
		var weights: PackedFloat64Array = LootRules.tier_weights(0.0, depth)
		var sum: float = 0.0
		for weight: float in weights:
			sum += weight
		check(absf(sum - total) < 0.001, "depth %d keeps the total" % depth)
		check(weights[LootTier.COMMON] < last, "depth %d: less common than the depth before" % depth)
		last = weights[LootTier.COMMON]
	var chest: PackedFloat64Array = LootRules.tier_weights(0.0, 0, LootRules.CHEST_RICHER)
	check_equal(LootRules.tier_of(LootRules.tier_weights(-1.0, 0, LootRules.CHEST_RICHER), 0.5), LootTier.COMMON, "no luck at all in a chest: nothing weighs, common")
	var wanted := PackedFloat64Array([0.0, 66.6, 23.0, 7.0, 3.4])
	for tier in wanted.size():
		check(absf(chest[tier] - wanted[tier]) < 0.001, "a chest a tier richer: every weight a tier up, fabled keeping very rare's: %s" % [chest])


func test_a_deeper_rooms_drop_rolls_by_its_depth() -> void:
	var cards: RewardCards = _cards()
	var tiers: PackedInt32Array = _tiers(cards)
	var held: Array[StringName] = []
	for seed in 200:
		var loot := Loot.new()
		for room in 8:
			loot.filled(room, 1)
			loot.begin(room, 1)
		var sim: Sim = Sim.seeded(seed)
		check_equal(loot.depth_of(7), 7, "seven fights before the room's")
		var rolled: int = LootRules.tier_of(LootRules.tier_weights(0.0, 7), sim.chance(Loot.TIER_PURPOSE, 7, 0))
		var id: StringName = loot.card(7, sim, cards, tiers, LootLean.weigh(cards, held, 7, 2.0), 0.0)
		var wanted: int = rolled
		while wanted > LootTier.COMMON and not tiers.has(wanted):
			wanted -= 1
		if tiers[cards.ids.find(id)] != wanted:
			check_equal(tiers[cards.ids.find(id)], wanted, "seed %d: %s is of the tier rolled at depth 7" % [seed, id])
			return
	check(true, "a deep room's card is of the tier its depth's weights roll")


func test_a_card_is_of_the_tier_rolled() -> void:
	var cards: RewardCards = _cards()
	var tiers: PackedInt32Array = _tiers(cards)
	check(cards.size() > 20, "the real cards (%d)" % cards.size())
	var held: Array[StringName] = []
	for seed in 300:
		var loot := Loot.new()
		var sim: Sim = Sim.seeded(seed)
		var rolled: int = LootRules.tier_of(LootRules.FIGHT_WEIGHTS, sim.chance(Loot.TIER_PURPOSE, ROOM, 0))
		var id: StringName = loot.card(ROOM, sim, cards, tiers, LootLean.weigh(cards, held, 0, 2.0), 0.0)
		var tier: int = tiers[cards.ids.find(id)]
		var wanted: int = rolled
		while wanted > LootTier.COMMON and not tiers.has(wanted):
			wanted -= 1
		if tier != wanted:
			check_equal(tier, wanted, "seed %d: %s is of the tier rolled" % [seed, id])
			return
	check(true, "every card is of the tier rolled")


func test_a_tier_with_no_card_falls_lower_then_higher() -> void:
	var cards := RewardCards.new()
	cards.ids = [&"a", &"b"] as Array[StringName]
	cards.kinds = [&"modifier", &"modifier"] as Array[StringName]
	cards.complexities = PackedInt32Array([2, 3])
	var weights := PackedFloat64Array([1.0, 1.0])
	for seed in 50:
		var id: StringName = Loot.new().card(ROOM, Sim.seeded(seed), cards, PackedInt32Array([LootTier.UNCOMMON, LootTier.RARE]), weights, 0.0)
		if id == &"":
			check(false, "seed %d: no common card, yet a card drops" % seed)
			return
	check(true, "with no common card every roll still gives a card (the next higher)")


func test_a_fight_drops_exactly_one_card_a_player_whatever_the_order() -> void:
	for foes: int in [1, 2, 3, 5, 9]:
		for players in range(1, 5):
			for seed in 6:
				var loot := Loot.new()
				var sim: Sim = Sim.seeded(seed * 31 + foes)
				loot.filled(ROOM, foes)
				loot.begin(ROOM, players)
				var dropped: int = 0
				for i in foes:
					dropped += loot.draw(ROOM, sim)
				if dropped != players:
					check_equal(dropped, players, "%d foes, %d players, seed %d" % [foes, players, seed])
					return
				check_equal(loot.draw(ROOM, sim), 0, "nothing left past the last foe")
	var once := Loot.new()
	once.filled(ROOM, 2)
	once.begin(ROOM, 4)
	once.begin(ROOM, 1)
	check_equal(once.due_of(ROOM), 4, "a room's budget is frozen as its fight begins")
	check_equal(Loot.new().draw(ROOM, Sim.seeded(1)), 0, "a room with no fight begun drops nothing")


func test_the_area_drops_one_card_a_present_player_and_lays_them() -> void:
	_world.wizard(0)
	_world.wizard(1, Vector2(300, 0))
	_world.wizard(2, Vector2(300, 100))
	_fight(ROOM, 4, PackedInt32Array([0, 1, 2]))
	_world.bus.room_fight_begun.emit(ROOM, PackedInt32Array([0]))
	for i in 4:
		_kill(_foe(IMP, ROOM), Vector2(40.0 * i, 60.0))
	check_equal(_drops.size(), 3, "three players present: three cards (%s)" % [_drops])
	for drop: Array in _drops:
		check_equal(drop[2], ROOM, "each from the foe's home room")
	check_equal(_items.lying().size(), 3, "each lies on the ground")
	_kill(_foe(IMP, ROOM), Vector2.ZERO)
	check_equal(_drops.size(), 3, "a foe past the room's count drops none")


## Open-world OW2 (decision 10): a side fight's loot scale (1.5 in the crypt, `run_room_filled`)
## multiplies its card budget, rounded; the room beside it keeps its own.
func test_a_side_fights_card_budget_is_scaled() -> void:
	_world.wizard(0)
	_world.wizard(1, Vector2(300, 0))
	_fight(ROOM, 5, PackedInt32Array([0, 1]), 1.5)
	check_equal(_rewards.loot.scale_of(ROOM), 1.5, "the room's loot scale as the run filled it")
	check_equal(_rewards.loot.due_of(ROOM), 3, "two players at 1.5: three cards")
	_fight(ROOM + 1, 5, PackedInt32Array([0, 1]))
	check_equal(_rewards.loot.due_of(ROOM + 1), 2, "a fight on the way: one card a player")
	for i in 5:
		_kill(_foe(IMP, ROOM), Vector2(40.0 * i, 60.0))
	check_equal(_drops.size(), 3, "the side fight drops its scaled budget (%s)" % [_drops])


## Open-world OW2: a side fight's cards roll their tiers a step richer (`LootRules.richer_of`), as a
## chest's do, at the room's depth; a room at scale 1 rolls as before.
func test_a_side_fights_cards_roll_a_tier_richer() -> void:
	check_equal(LootRules.richer_of(1.0), 0, "scale 1: as any fight")
	check_equal(LootRules.richer_of(1.5), 1, "a side fight: one step")
	var cards: RewardCards = _cards()
	var tiers: PackedInt32Array = _tiers(cards)
	var held: Array[StringName] = []
	var richer: int = 0
	var plain: int = 0
	for seed in 300:
		var loot := Loot.new()
		loot.filled(ROOM, 1, 1.5)
		loot.filled(ROOM + 1, 1)
		var sim: Sim = Sim.seeded(seed)
		var rolled: int = LootRules.tier_of(LootRules.tier_weights(0.0, 0, 1), sim.chance(Loot.TIER_PURPOSE, ROOM, 0))
		var id: StringName = loot.card(ROOM, sim, cards, tiers, LootLean.weigh(cards, held, 0, 2.0), 0.0)
		var wanted: int = rolled
		while wanted > LootTier.COMMON and not tiers.has(wanted):
			wanted -= 1
		if tiers[cards.ids.find(id)] != wanted:
			check_equal(tiers[cards.ids.find(id)], wanted, "seed %d: %s is of the tier a step richer" % [seed, id])
			return
		richer += 1 if wanted > LootTier.COMMON else 0
		var other: StringName = loot.card(ROOM + 1, Sim.seeded(seed), cards, tiers, LootLean.weigh(cards, held, 0, 2.0), 0.0)
		plain += 1 if tiers[cards.ids.find(other)] > LootTier.COMMON else 0
	check(richer > plain, "a side fight's cards are rarer: %d of 300 above common, %d on the way" % [richer, plain])


## A chamber run's rooms (docs/milestones/chamber-runs.md, the owner's answer 1): at loot scale 0 the
## foes drop no cards, and the tiers a chest reads of the room are any room's.
func test_a_room_of_loot_scale_0_drops_no_cards() -> void:
	var loot := Loot.new()
	loot.filled(ROOM, 6, 0.0)
	check_equal(loot.scale_of(ROOM), 0.0, "a scale of 0 is kept")
	check_equal(LootRules.richer_of(loot.scale_of(ROOM)), 0, "no tier richer")
	loot.begin(ROOM, roundi(4.0 * loot.scale_of(ROOM)))
	var sim: Sim = Sim.seeded(1)
	for foe in 6:
		check_equal(loot.draw(ROOM, sim), 0, "foe %d drops none" % foe)
	loot.filled(ROOM, 6, 0.5)
	check_equal(loot.scale_of(ROOM), 1.0, "a scale between is still any room's")


func test_adds_bosses_and_foes_of_no_room_drop_none() -> void:
	_world.wizard(0)
	_fight(ROOM, 1, PackedInt32Array([0]))
	_kill(_foe(IMP, ROOM, true), Vector2.ZERO)
	var boss: EnemyBase = IMP.duplicate() as EnemyBase
	boss.boss = true
	_kill(_foe(boss, ROOM), Vector2.ZERO)
	_kill(_foe(IMP, RoomGrid.NO_PLACE), Vector2.ZERO)
	check(_drops.is_empty(), "an add, a boss and a foe of no fight drop no card")
	check_equal(_rewards.loot.left_of(ROOM), 1, "nor draw on the room's count")
	_kill(_foe(IMP, ROOM), Vector2.ZERO)
	check_equal(_drops.size(), 1, "the room's own foe drops its card")


func test_a_foe_draws_on_its_home_rooms_budget_wherever_it_dies() -> void:
	_world.wizard(0)
	_fight(1, 1, PackedInt32Array([0]))
	_fight(2, 1, PackedInt32Array([]))
	var foe: Actor = _foe(IMP, 1)
	foe.room = 2
	_kill(foe, Vector2.ZERO)
	check_equal(_drops.size(), 1, "its home room's card")
	check_equal(_drops[0][2], 1, "from room 1")


func test_the_lean_prefers_the_partys_element() -> void:
	var cards: RewardCards = _cards()
	var tiers: PackedInt32Array = _tiers(cards)
	var fire: int = cards.ids.find(&"fire")
	check(fire >= 0, "the fire card is a card")
	var weights: PackedFloat64Array = LootLean.weigh(cards, [&"bolt", &"fire", &"fire"] as Array[StringName], 0, 2.0)
	var plain: PackedFloat64Array = LootLean.weigh(cards, [] as Array[StringName], 0, 2.0)
	check(weights[fire] > plain[fire], "fire weighs more for a party of fire")
	check_equal(LootLean.weigh(cards, [&"fire"] as Array[StringName], 0, 0.0)[fire], 1.0, "no lean: every card alike")
	var picks: Array[int] = [0, 0]
	# A party of fire alone (no carrier: no modifier wanted, so only fire is lifted).
	var held_by: Array = [[] as Array[StringName], [&"fire", &"fire", &"frost"] as Array[StringName]]
	for party in 2:
		for seed in 3000:
			var loot := Loot.new()
			if loot.card(ROOM, Sim.seeded(seed), cards, tiers, LootLean.weigh(cards, held_by[party], 0, 2.0), 0.0) == &"fire":
				picks[party] += 1
	check(float(picks[1]) > float(picks[0]) * 1.8, "fire falls more often for a party of fire (%d against %d of 3000)" % [picks[1], picks[0]])


func test_two_seeds_give_two_drops_and_one_seed_the_same_through_a_snapshot() -> void:
	var first: Array = _fought(11)
	check_equal(_fought(11), first, "the same seed drops the same")
	check(_fought(12) != first, "another seed drops others")
	_rewards.free()
	_rewards = _make(13)
	_world.wizard(0)
	_world.wizard(1, Vector2(300, 0))
	_drops.clear()
	_fight(ROOM, 6, PackedInt32Array([0, 1, 2, 3]))
	for i in 2:
		_kill(_foe(IMP, ROOM), Vector2.ZERO)
	var areas: Dictionary = {"Rewards": _rewards}
	var snapshot: Snapshot = Snapshot.take(areas)
	var before: int = _drops.size()
	for i in 4:
		_kill(_foe(IMP, ROOM), Vector2.ZERO)
	var on: Array = _drops.slice(before)
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	_drops.resize(before)
	for i in 4:
		_kill(_foe(IMP, ROOM), Vector2.ZERO)
	check_equal(_drops.slice(before), on, "the budget and the loot counters are state: the same after a restore")
	check_equal(_drops.size(), 4, "four players' cards in all")


## The cards a fresh Rewards area seeded `seed` drops for a fight of 5 foes and 4 players.
func _fought(seed: int) -> Array:
	_rewards.free()
	_rewards = _make(seed)
	_drops.clear()
	_fight(ROOM, 5, PackedInt32Array([0, 1, 2, 3]))
	for i in 5:
		_kill(_foe(IMP, ROOM), Vector2.ZERO)
	var ids: Array = []
	for drop: Array in _drops:
		ids.append(drop[0])
	return ids


func test_a_drop_is_shared_and_the_first_seat_in_a_tick_takes_it() -> void:
	var near: Vector2 = Vector2(100, 100)
	_world.wizard(0, near + Vector2(4, 0))
	_world.wizard(1, near + Vector2(-4, 0))
	_world.bus.loot_drop_requested.emit(ItemStack.card(&"bolt"), near, ROOM)
	var lying: Array[GroundItem] = _items.lying()
	check_equal(lying.size(), 1, "laid")
	var item: int = lying[0].number
	check(lying[0].at.distance_to(near) <= ItemsScript.DROP_STEPS[0] + 0.01, "a step from where the foe fell")
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var held: Array[int] = [_world.wizards[0].inventory.count_of(bag, &"bolt"), _world.wizards[1].inventory.count_of(bag, &"bolt")]
	Actor.set_local_place_of(_world.wizards[0], lying[0].at)
	Actor.set_local_place_of(_world.wizards[1], lying[0].at)
	# The commands go into the seats' frames, as in the game (the fixture's frames are not in the tree),
	# and apply as the tick starts, seat by seat: seat 1 asking first changes nothing.
	_world.bus.command_sink = Callable(_world.frames, &"_on_command")
	_world.bus.item_take_requested.emit(1, item)
	_world.bus.item_take_requested.emit(0, item)
	_world.frames.tick(Fixture.STEP)
	_items.step(Fixture.STEP)
	check(_items.lying().is_empty(), "taken")
	check_equal(_world.wizards[0].inventory.count_of(bag, &"bolt"), held[0] + 1, "by the lower seat, first in the tick")
	check_equal(_world.wizards[1].inventory.count_of(bag, &"bolt"), held[1], "the other gets none")


func test_at_most_the_cap_of_drops_lie() -> void:
	var gone: Array[int] = []
	_world.bus.ground_item_changed.connect(func(item: int, _at: Vector2, view: Dictionary) -> void:
		if view.is_empty():
			gone.append(item))
	for i in ItemsScript.LOOT_LYING_MOST + 3:
		_world.bus.loot_drop_requested.emit(ItemStack.card(&"bolt"), Vector2(40.0 * float(i % 16), 40.0 * floorf(float(i) / 16.0)), ROOM)
	check_equal(_items.lying().size(), ItemsScript.LOOT_LYING_MOST, "the cap holds")
	check_equal(gone, [0, 1, 2], "the oldest went first, each said gone")


## The cap is a biome's (open-world OW10a, "The ground across a world"): drops filling one biome
## never take another's, the biome a drop lies in by its position among the areas Flow told.
func test_the_cap_of_drops_is_a_biomes() -> void:
	var gone: Array[int] = []
	_world.bus.ground_item_changed.connect(func(item: int, _at: Vector2, view: Dictionary) -> void:
		if view.is_empty():
			gone.append(item))
	var areas: Array[Rect2] = [Rect2(-100.0, -100.0, 1000.0, 1000.0), Rect2(5000.0, -100.0, 1000.0, 1000.0)]
	_world.bus.biome_areas_told.emit(areas)
	for i in ItemsScript.LOOT_LYING_MOST:
		_world.bus.loot_drop_requested.emit(ItemStack.card(&"bolt"), Vector2(40.0 * float(i % 16), 40.0 * floorf(float(i) / 16.0)), ROOM)
	check_equal(_items.biome_of(Vector2(20.0, 20.0)), 0, "the first biome")
	check_equal(_items.biome_of(Vector2(5020.0, 20.0)), 1, "the second")
	for i in 3:
		_world.bus.loot_drop_requested.emit(ItemStack.card(&"bolt"), Vector2(5040.0 + 40.0 * float(i), 40.0), ROOM)
	check_equal(gone, [] as Array[int], "drops in another biome take none of the first's")
	check_equal(_items.lying().size(), ItemsScript.LOOT_LYING_MOST + 3, "both biomes' drops lie")
	_world.bus.loot_drop_requested.emit(ItemStack.card(&"bolt"), Vector2(400.0, 400.0), ROOM)
	check_equal(gone, [0], "a drop past the first biome's cap takes its oldest")
	_world.bus.biome_areas_told.emit([] as Array[Rect2])


## Fewer foes than the room was filled with (`room_foes_changed`: a wanderer came for some): they give the whole budget.
func test_a_room_whose_foes_changed_still_gives_its_cards() -> void:
	var enemies: Array[StringName] = [IMP.id, IMP.id, IMP.id, IMP.id, IMP.id]
	_world.bus.run_room_filled.emit(ROOM, enemies, 1.0, 1, 0, 0.0, [] as Array[StringName], [], 1.0)
	_world.bus.room_foes_changed.emit(ROOM, 2)
	_rewards.loot.begin(ROOM, 3)
	var given: int = 0
	for foe in 2:
		given += _rewards.loot.draw(ROOM, _rewards.sim)
	check_equal(given, 3, "two foes give the room's three cards")
	_world.bus.room_foes_changed.emit(ROOM, 5)
	check_equal(_rewards.loot.draw(ROOM, _rewards.sim), 0, "and once it has begun nothing more changes")
