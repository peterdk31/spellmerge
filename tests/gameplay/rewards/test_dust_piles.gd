extends "res://tests/support/suite.gd"
## Runedust's data and drops (meta progression MP5b, docs/milestones/meta-progression.md, "The
## currency: Runedust, a choice"): the whole-number scale (`MetaRules`: basis points, floors in a
## written order, the party's factors 2 / 1 / 0.67 / 0.5, the streak and its cap, the pacts' shares as
## the ruling's `dust` section); the content's drops and rules indexed in the run's pool and checked by
## the meta validator; the Rewards area's piles (gameplay/rewards/dust_piles.gd): the Old Broom's pile
## where it fell, the crypt's elites' 5 at a chance of 0.1 (the same on the same seed), the Bound
## Three's 15 once at its lair's clear where its last body fell, an add's none; a pile taken whole by the
## first standing wizard's feet (`dust_taken`), shared; gone with its world; a dev run's none; said
## again after a restore; lost, never gathered, as the run's outcome is decided (MP5d).

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const EventsScript := preload("res://core/events/events.gd")

## Each place of the run in order: its mini boss, then its bosses.
const PLACES: Array[Array] = [
	[&"bound_three", &"old_broom"], [&"spade", &"last_mourner"], [&"fishing_rod", &"castaway"], [&"rake", &"shears"],
	[&"snuffer", &"crutch", &"lightning_rod", &"favourite"],
]

var _world: Fixture
var _rewards: RewardsScript
## Every dust_taken [seat, amount] and dust_pile_changed [pile, at, amount, lying].
var _taken: Array = []
var _said: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = _make(7)
	_taken.clear()
	_said.clear()
	_world.bus.dust_taken.connect(func(seat: int, amount: int) -> void: _taken.append([seat, amount]))
	_world.bus.dust_pile_changed.connect(func(pile: int, at: Vector2, amount: int, lying: bool) -> void: _said.append([pile, at, amount, lying]))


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


## A body of enemy id `id` (the imp's data otherwise; an elite with `elite`, an add with `add`) of the
## fight room `room`, dying at `at` (Combat's `enemy_died`), then freed.
func _dies(id: StringName, at: Vector2, room: int = RoomGrid.NO_PLACE, elite: bool = false, add: bool = false) -> void:
	var body := Actor.new()
	body.data = IMP.duplicate() as EnemyBase
	body.data.id = id
	body.data.coins = 0
	body.home_room = room
	body.is_add = add
	if elite:
		body.elite_card = &"fire"
	_world.bus.enemy_died.emit(0, body, at, -1)
	body.free()


func _lying() -> Array:
	var out: Array = []
	for i in _rewards.dust.numbers.size():
		out.append([_rewards.dust.at[i], _rewards.dust.amounts[i]])
	return out


# --- The scale ---------------------------------------------------------------------------------

func test_the_scale_is_whole_numbers_with_floors_in_order() -> void:
	var rules := MetaRules.new()
	check_equal(MetaRules.dropped_pile(15, 0), 15, "a pile at no pact is its own")
	check_equal(MetaRules.dropped_pile(15, 7500), 26, "× 1.75 floored (26.25)")
	check_equal(MetaRules.dropped_pile(5, -20000), 0, "a scale never below nothing")
	check_equal([rules.party_bp(1), rules.party_bp(2), rules.party_bp(3), rules.party_bp(4), rules.party_bp(9)], [20000, 10000, 6667, 5000, 5000], "the party's factors: two piles' worth shared by the seats")
	check_equal([rules.shrine_pile(20, 0, 1, 0), rules.shrine_pile(20, 0, 2, 0), rules.shrine_pile(20, 0, 3, 0), rules.shrine_pile(20, 0, 4, 0)], [40, 20, 13, 10], "a shrine's pile by players (13.334 floored)")
	# Floors in the written order: scale, then party, then streak.
	var scaled: int = MetaRules.dropped_pile(20, 7500)
	var party: int = MetaRules.times(scaled, rules.party_bp(3))
	check_equal([scaled, party, MetaRules.times(party, rules.streak_bp(1))], [35, 23, 28], "scale 35, party 23 (23.33), streak 28 (28.75)")
	check_equal(rules.shrine_pile(20, 7500, 3, 1), 28, "the shrine's pile is the three floors in that order")
	check_equal([rules.streak_bp(0), rules.streak_bp(2), rules.streak_bp(10)], [10000, 15000, 20000], "the streak rises 25% a pile, to × 2")
	check_equal([rules.depth_pile(20, 0), rules.depth_pile(20, 1)], [20, 30], "a room kind's pile grows by half a biome deeper")
	var ruling := MetaRuling.new()
	check_equal(DustSection.shares_of(ruling), 0, "no pact: no dust section, no shares (MP13 fills it)")
	check_equal(DustSection.shares_of(null), 0, "no ruling: none")


# --- The data ----------------------------------------------------------------------------------

func test_the_content_s_drops_and_rules_are_in_the_run_s_pool() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var pool: ContentPool = ContentPool.of(registry, RunMeta.new())
	var broom: MetaDrops = pool.drops_for(&"old_broom")
	check(broom != null and broom.dust == 20 and broom.chance == 1.0 and not broom.at_room_clear(), "the Old Broom: 20, always, at its death")
	var three: MetaDrops = pool.drops_for(&"bound_three")
	check(three != null and three.dust == 15 and three.at_room_clear(), "the Bound Three: 15, once, at its lair's clear")
	var elites: MetaDrops = pool.elite_drops_for([&"crypt"] as Array[StringName])
	check(elites != null and elites.dust == 5 and is_equal_approx(elites.chance, 0.1), "the crypt's elites: 5 at a chance of 0.1")
	for item: Resource in registry.get_all(&"enemies"):
		var foe := item as EnemyBase
		if foe == null or foe.biomes.is_empty():
			continue
		var paid: MetaDrops = pool.elite_drops_for(foe.biomes)
		check(paid != null and paid.dust == 5 and is_equal_approx(paid.chance, 0.1) and paid.blueprints == 1 and is_equal_approx(paid.blueprint_chance, 0.05), "an elite %s pays as any elite does, whatever biome it fights in" % foe.id)
	check(pool.elite_drops_for([&"sky"] as Array[StringName]) == null, "no elites' drops of a biome with none")
	check(pool.drops_for(&"ember_imp") == null, "a common foe drops none of its own")
	check_equal(pool.meta_rules().dust_party_bp, PackedInt32Array([20000, 10000, 6667, 5000]), "the content's rules (content/meta/meta_rules.tres)")
	check(pool.meta_rules() == registry.get_resource(RegistryScript.META_FOLDER, &"meta_rules"), "read from the content, not the defaults")
	check(ContentPool.empty().meta_rules() != null and ContentPool.empty().drops_for(&"old_broom") == null, "no content: the defaults, no drops")
	check_equal(registry.validate_meta(), PackedStringArray(), "the meta content (drops and rules too) is sound")


## The owner, 2027-01-02: "The mini boss always drops some". Every mini boss's pile is sure and more than the place's
## before it, and each of its place's bosses drops more still (`PLACES`).
func test_every_mini_boss_drops_a_sure_pile_and_its_boss_a_bigger_one() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var pool: ContentPool = ContentPool.of(registry, RunMeta.new())
	var foes: Array[EnemyBase] = []
	foes.assign(registry.get_all(&"bosses").filter(func(item: Resource) -> bool: return item is EnemyBase and (item as EnemyBase).boss))
	for foe: EnemyBase in foes:
		check(foe.is_mini_boss() == PLACES.any(func(place: Array) -> bool: return place[0] == foe.id), "%s stands in PLACES as what it is" % foe.id)
	var before: int = 0
	for place: Array in PLACES:
		var least: int = before
		for id: StringName in place:
			var drops: MetaDrops = pool.drops_for(id)
			check(drops != null and drops.chance == 1.0, "%s always drops Runedust" % id)
			if drops == null:
				continue
			check(drops.dust > least, "%s drops more than what stands before it" % id)
			if id == place[0]:
				before = drops.dust
				least = drops.dust


func test_a_drops_file_is_checked() -> void:
	var bad := MetaDrops.new()
	bad.id = &"bad"
	bad.enemy = &"old_broom"
	bad.elites_of = &"crypt"
	bad.dust = 0
	bad.chance = 1.5
	bad.when = &"later"
	check_equal(bad.problems().size(), 4, "both a foe and elites, no dust, a chance past 1, no such time: %s" % "; ".join(bad.problems()))
	var twice := MetaDrops.new()
	twice.id = &"twice"
	twice.enemy = &"old_broom"
	twice.dust = 3
	var first := MetaDrops.new()
	first.id = &"first"
	first.enemy = &"old_broom"
	first.dust = 3
	var problems: PackedStringArray = MetaValidator.problems([first, twice, MetaRules.new(), MetaRules.new()] as Array[Resource], [] as Array[StringName], [] as Array[StringName], [] as Array[Resource])
	check_equal(problems.size(), 2, "one foe in two files, and two rules files: %s" % "; ".join(problems))


# --- The piles ---------------------------------------------------------------------------------

func test_a_boss_drops_its_pile_where_it_fell_and_a_wizard_takes_it() -> void:
	_world.wizard(0, Vector2(-200, 0))
	_world.wizard(1, Vector2(200, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2(60, 40))
	check_equal(_lying(), [[Vector2(60, 40), 20]], "20 where it fell")
	check_equal(_said, [[0, Vector2(60, 40), 20, true]], "said to the look")
	_rewards.step(Fixture.STEP)
	check(_taken.is_empty(), "nobody near: it lies")
	_dies(&"old_broom", Vector2(203, 4))
	_rewards.step(Fixture.STEP)
	check_equal(_taken, [[1, 20]], "the first wizard whose feet reach a pile takes it whole")
	check_equal(_lying(), [[Vector2(60, 40), 20]], "the one nobody reaches lies there still")
	check(_said.back() == [1, Vector2(203, 4), 20, false], "the taken one said gone")
	_rewards.step(Fixture.STEP)
	check_equal(_taken.size(), 1, "taken once")


func test_the_run_s_pact_shares_scale_a_dropped_pile() -> void:
	var section := DustSection.new()
	section.shares_bp = 7500
	_rewards.sim.meta_ruling._sections[DustSection.ID] = section
	_dies(&"old_broom", Vector2.ZERO)
	check_equal(_lying(), [[Vector2.ZERO, 35]], "× 1.75, floored (MP13's pacts' hook)")


func test_elites_drop_rarely_and_the_same_on_the_same_seed() -> void:
	for i in 100:
		_dies(&"ember_imp", Vector2(i, 0), RoomGrid.NO_PLACE, true)
	var dropped: int = _rewards.dust.numbers.size()
	check(dropped >= 2 and dropped <= 25, "about one elite in ten drops a pile (%d of 100)" % dropped)
	for amount: int in _rewards.dust.amounts:
		check_equal(amount, 5, "5 each")
	check_equal(_rewards.dust.rolls, 100, "a roll each, counted")
	var first: PackedVector2Array = _rewards.dust.at.duplicate()
	_rewards.free()
	_rewards = _make(7)
	for i in 100:
		_dies(&"ember_imp", Vector2(i, 0), RoomGrid.NO_PLACE, true)
	check_equal(_rewards.dust.at, first, "the same seed, the same piles")
	_dies(&"ember_imp", Vector2.ZERO)
	_dies(&"old_broom", Vector2.ZERO, RoomGrid.NO_PLACE, false, true)
	check_equal(_rewards.dust.rolls, 100, "a foe that is no elite rolls nothing; an add drops nothing")


func test_a_mini_boss_of_several_bodies_pays_once_at_its_lair_s_clear() -> void:
	_dies(&"bound_three", Vector2(10, 10), 4)
	check(_lying().is_empty(), "nothing as its first body falls (it bursts into its pieces)")
	_dies(&"flare_staff", Vector2(20, 10), RoomGrid.NO_PLACE, false, true)
	_dies(&"ember_imp", Vector2(99, 99), 6)
	_world.bus.burst_paid.emit(1, _data(&"bound_three"), 0, Vector2(30, 10))
	_dies(&"rime_staff", Vector2(77, 77), RoomGrid.NO_PLACE, false, true)
	_world.bus.room_cleared.emit(&"lair", 6)
	_rewards.step(Fixture.STEP)
	check(_lying().is_empty(), "another room's clear pays nothing")
	_world.bus.room_cleared.emit(&"lair", 4)
	check(_lying().is_empty(), "due at its clear, laid at the step")
	_rewards.step(Fixture.STEP)
	check_equal(_lying(), [[Vector2(30, 10), 15]], "15, once, where the last piece of its burst fell (an add dying after moves nothing)")
	_world.bus.room_cleared.emit(&"lair", 4)
	_rewards.step(Fixture.STEP)
	check_equal(_lying().size(), 1, "and never again")


func _data(id: StringName) -> EnemyBase:
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.id = id
	return data


func test_a_new_world_and_a_run_s_start_take_the_piles_up() -> void:
	_dies(&"old_broom", Vector2.ZERO)
	_dies(&"bound_three", Vector2.ZERO, 2)
	_world.bus.room_entered.emit(&"next", EventsScript.FIRST_ROOM)
	check(_lying().is_empty() and _said.back()[3] == false, "a new world: the old one's piles are gone, said gone")
	_world.bus.room_cleared.emit(&"lair", 2)
	_rewards.step(Fixture.STEP)
	check(_lying().is_empty(), "nor does an old world's lair pay")
	_dies(&"old_broom", Vector2.ZERO)
	_rewards.begin_run()
	check(_lying().is_empty() and _rewards.dust.next == 0, "a run's start: gone, the area a fresh one's")


func test_a_dev_run_offers_no_runedust() -> void:
	_dies(&"old_broom", Vector2.ZERO)
	_dies(&"bound_three", Vector2.ZERO, 2)
	_world.bus.dev_run_marked.emit()
	check(_lying().is_empty() and _said.back()[3] == false, "marked: what lies is taken up")
	_world.bus.room_cleared.emit(&"lair", 2)
	_rewards.step(Fixture.STEP)
	_dies(&"old_broom", Vector2.ZERO)
	_dies(&"ember_imp", Vector2.ZERO, RoomGrid.NO_PLACE, true)
	check(_lying().is_empty(), "nothing waits or drops any more")
	_rewards.begin_run()
	_dies(&"old_broom", Vector2.ZERO)
	check_equal(_lying().size(), 1, "the next run is no dev run unless Progression says so")


## MP5d (the owner's answer of 2026-12-16, "No, they're lost"): a pile still on the floor or waiting for
## its lair's clear as the run's outcome is decided (its departure begins) is gone, said gone, never taken nor gathered; a
## wizard standing on it then takes nothing, and nothing more drops until the next run.
func test_late_piles_are_lost_at_the_run_s_outcome() -> void:
	var wizard: Actor = _world.wizard(0, Vector2(-200, 0))
	for victory: bool in [true, false]:
		_rewards.begin_run()
		_taken.clear()
		wizard.position = Vector2(-200, 0)
		_world.frames.tick(Fixture.STEP)
		_dies(&"old_broom", Vector2(60, 40))
		_dies(&"bound_three", Vector2(10, 10), 4)
		_world.bus.run_outcome_decided.emit(victory)
		check(_lying().is_empty() and _said.back() == [_rewards.dust.next - 1, Vector2(60, 40), 20, false], "%s: the pile lying is said gone" % victory)
		_world.bus.room_cleared.emit(&"lair", 4)
		_dies(&"old_broom", Vector2(-200, 0))
		wizard.position = Vector2(60, 40)
		_world.frames.tick(Fixture.STEP)
		_rewards.step(Fixture.STEP)
		check(_lying().is_empty() and _taken.is_empty(), "%s: nothing waits, drops or is taken after it" % victory)
	_rewards.begin_run()
	_dies(&"old_broom", Vector2.ZERO)
	check_equal(_lying().size(), 1, "the next run drops again")


func test_a_restore_says_the_piles_again() -> void:
	_dies(&"old_broom", Vector2(5, 5))
	_said.clear()
	_rewards.rebuild_derived()
	check_equal(_said, [[0, Vector2(5, 5), 20, true]], "every pile lying said again")
	var copy: DustPiles = _rewards.dust
	_rewards._said_piles[9] = true
	_said.clear()
	_rewards.rebuild_derived()
	check(_said.has([9, Vector2.ZERO, 0, false]), "one said that no longer lies: said gone")
	check(copy == _rewards.dust, "the same piles")


## MP5d (the owner, 2026-12-16: "they should simply have a bigger box"): every walk-over pickup takes
## one shared reach (`PickupReach.WALK_OVER`, 18 px), and a wizard 16 px from a pile (past the old 12)
## takes it.
func test_every_walk_over_pickup_shares_the_bigger_reach() -> void:
	check_equal([RewardsScript.COIN_REACH, DustPiles.REACH, PickupRule.WALK_REACH, LockDoors.KEY_REACH], [PickupReach.WALK_OVER, PickupReach.WALK_OVER, PickupReach.WALK_OVER, PickupReach.WALK_OVER], "coins, piles, ground coins and keys share the one reach")
	check(PickupReach.WALK_OVER >= 18.0, "1.5 times a pile's old 12, 1.8 times a coin's old 10")
	_world.wizard(0, Vector2(16, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2.ZERO)
	_rewards.step(Fixture.STEP)
	check_equal(_taken, [[0, 20]], "taken from 16 px away")


## The owner, 2027-01-02, on a pile coming along through a door: "No, you have to pick it up".
func test_a_pile_is_never_given_to_who_leaves_it() -> void:
	_world.wizard(1, Vector2(-200, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2(60, 40))
	_world.bus.chamber_left.emit(4)
	_rewards.step(Fixture.STEP)
	check(_taken.is_empty(), "nobody has it")


## The chests of a boss's room come after its pile: it is laid again beside them, its blueprints round it.
func test_a_pile_never_lies_under_a_chest() -> void:
	_world.wizard(1, Vector2(-200, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2(60, 40))
	var chests := PackedVector2Array([Vector2(50, 40), Vector2(80, 40), Vector2(110, 40), Vector2(140, 40)])
	_world.bus.room_rewards_due.emit(0, &"boss", chests)
	_rewards.step(Fixture.STEP)
	check_equal(_rewards.dust.amounts, PackedInt32Array([20]), "one pile still")
	var at: Vector2 = _rewards.dust.at[0]
	check(_rewards._offers.any(func(offer: RewardOffer) -> bool: return offer.lying), "the chest lies there")
	for offer: RewardOffer in _rewards._offers:
		check(at.distance_to(offer.at) >= RewardsScript.CLEAR_FLOOR, "apart from it (%s)" % at)
	check(at.distance_to(Vector2(60, 40)) <= 120.0, "and near where the boss fell")
	check_equal(_lying().size(), 1, "the look is told of one")


func test_a_pile_lies_out_of_the_walls_and_pits_and_from_behind_a_pillar() -> void:
	var grid: RoomGrid = _world.projectiles.grid()
	grid.add_wall(Rect2(100, -200, 32, 400))
	grid.add_wall(Rect2(-16, 20, 32, 32))
	for fell: Vector2 in [Vector2(110, 0), Vector2(95, 30), Vector2(0, 10), Vector2(0, 36)]:
		var at: Vector2 = _rewards._seen_spot(fell)
		for wall: Rect2 in [Rect2(100, -200, 32, 400), Rect2(-16, 20, 32, 32)]:
			check(at.distance_to(at.clamp(wall.position, wall.end)) >= RewardsScript.CLEAR_FLOOR - 8.0, "%s: clear of %s (%s)" % [fell, wall, at])
		check(at.distance_to(fell) < 130.0, "%s: near it (%s)" % [fell, at])
	check(_rewards._seen_spot(Vector2(95, 30)).x < 100.0, "on the side of the wall its foe fell on")
