extends "res://tests/support/suite.gd"
## The run's pool with the core set alone (meta progression MP4, docs/milestones/meta-progression.md,
## "The pool filter"; core/base/content_pool.gd): every card, relic and sigil but the core set is
## given a blueprint rule here, in the test (the content's own lock lines come with MP9, the owner's
## word of 2026-12-16), and every roll site, played over many seeds, finds no locked id: every reward
## table's lines, a clear's offers and their rerolls, the foes' cards, the staff rolls and the elites'
## staffs. A blueprint built or a deed done unlocks its item; a meta of everything leaves every site as
## it was, roll for roll; the Tick makes the pool at a run's start and a restore makes it again (derived,
## never hashed). The rules are taken off again after each test.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")

## The core set (answers 11 and 20): the starter builds' cards, 2 relics and 2 sigils.
const CORE_CARDS: Array[StringName] = [&"bolt", &"dash", &"fire", &"hammer", &"katana", &"rune", &"second_chance", &"shield", &"zap"]
const CORE_RELICS: Array[StringName] = [&"ember_ward", &"splitting_seed"]
const CORE_SIGILS: Array[StringName] = [&"cast_when_hurt", &"staff_souls"]
## A relic unlocked by a deed here, not a blueprint.
const DEED_RELIC: StringName = &"big_bang"
const DEED: StringName = &"test_won_once"
## The seeds each site is played over.
const SEEDS: int = 60

var _world: Fixture
## Each item given a rule here, and the rule it had (null).
var _locked: Dictionary = {}
var _rewards: RewardsScript
## Every reward_rolled's choices, and every loot_drop_requested's card.
var _rolled: Array = []
var _dropped: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_lock_all_but_the_core(_world.registry)
	_rolled.clear()
	_dropped.clear()
	_world.bus.reward_rolled.connect(func(_player: int, _offer: int, choices: Array[Dictionary], _here: bool) -> void: _rolled.append(choices))
	_world.bus.loot_drop_requested.connect(func(stack: ItemStack, _place: Vector2, _room: int) -> void: _dropped.append(stack.id))


func after_each() -> void:
	for item: Resource in _locked:
		item.set(&"blueprint", _locked[item])
	_locked.clear()
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


## Every card, relic and sigil of `registry` but the core set given a blueprint rule (DEED_RELIC's
## naming DEED), each kept to be taken off.
func _lock_all_but_the_core(registry: Object) -> void:
	for kind: StringName in ContentPool.KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in registry.call(&"get_all", folder):
				var id := StringName(str(item.get(&"id")))
				if not ItemKinds.is_content(kind, item) or _core(id):
					continue
				_locked[item] = item.get(&"blueprint")
				var rule := BlueprintRule.new()
				if id == DEED_RELIC:
					rule.deed = DEED
				item.set(&"blueprint", rule)


static func _core(id: StringName) -> bool:
	return CORE_CARDS.has(id) or CORE_RELICS.has(id) or CORE_SIGILS.has(id)


## The pool of a new save's run (nothing built, no deed done).
func _core_pool() -> ContentPool:
	return ContentPool.of(_world.registry, RunMeta.new())


## A sim seeded `seed` whose run's meta is a new save's.
func _core_sim(seed: int) -> Sim:
	var sim: Sim = Sim.seeded(seed)
	sim.meta = RunMeta.new()
	return sim


## Fails for each card, relic or sigil `offer` (and its staffs) holds that is not in the core set.
func _check_offer(offer: RewardOffer, where: String) -> void:
	for choice in offer.size():
		if ContentPool.KINDS.has(offer.kinds[choice]):
			check(_core(offer.ids[choice]), "%s offers only unlocked items, not %s" % [where, offer.ids[choice]])
		var stack: ItemStack = offer.stack_of(choice)
		if stack != null:
			_check_ids(stack.cards + stack.sigils, "%s's staff" % where)


func _check_ids(ids: Array, where: String) -> void:
	for id: Variant in ids:
		if StringName(id) == &"":
			continue
		check(_core(id), "%s holds only unlocked items, not %s" % [where, id])


func test_a_new_save_s_pool_is_the_core_set_alone() -> void:
	var pool: ContentPool = _core_pool()
	var cards: Array[StringName] = pool.cards().ids.duplicate()
	cards.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	check_equal(cards, CORE_CARDS, "the starter builds' cards")
	var relics: Array[StringName] = []
	for relic: RelicBase in pool.relics():
		relics.append(relic.id)
	check_equal(relics, CORE_RELICS, "two relics")
	var sigils: Array[StringName] = []
	for sigil: SigilBase in pool.sigils():
		sigils.append(sigil.id)
	check_equal(sigils, CORE_SIGILS, "two sigils")
	check(not pool.allows(ItemKinds.CARD, &"frost") and not pool.allows(ItemKinds.RELIC, DEED_RELIC) and pool.allows(ItemKinds.CARD, &"fire") and pool.allows(ItemKinds.COIN, &"coin"), "a locked item is not allowed; the core set and what no meta locks are")
	check(not pool.is_whole(), "something is locked")
	var core: Array[StringName] = []
	core.append_array(CORE_CARDS + CORE_RELICS + CORE_SIGILS)
	core.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	check_equal(_world.registry.core_set(), core, "the registry's core set is worked out from the rules")
	var unfound: Array[StringName] = pool.blueprints_unfound()
	check(unfound.has(&"frost") and not unfound.has(DEED_RELIC) and not unfound.has(&"fire"), "the blueprints still to find: the locked items with no deed")
	check_equal(unfound.size(), _locked.size() - 1, "every locked item but the deed's")


func test_a_blueprint_built_or_a_deed_done_unlocks_its_item() -> void:
	var meta := RunMeta.new()
	meta.add(RunMeta.BLUEPRINTS, &"frost")
	var found: ContentPool = ContentPool.of(_world.registry, meta)
	check(not found.allows(ItemKinds.CARD, &"frost") and not found.blueprints_unfound().has(&"frost"), "a blueprint found is no longer to find, but locked till built")
	meta.set_rank(&"frost", 1)
	meta.add(RunMeta.DEEDS, DEED)
	var pool: ContentPool = ContentPool.of(_world.registry, meta)
	check(pool.allows(ItemKinds.CARD, &"frost") and pool.cards().ids.has(&"frost"), "a blueprint built: in the pool")
	check(pool.allows(ItemKinds.RELIC, DEED_RELIC), "a deed done: its item in the pool")
	var relics: Array[StringName] = []
	for relic: RelicBase in pool.relics():
		relics.append(relic.id)
	check(relics.has(DEED_RELIC), "among the run's relics")


func test_a_meta_of_everything_leaves_every_site_as_it_was() -> void:
	var pool: ContentPool = ContentPool.of(_world.registry, RunMeta.everything())
	check(pool.is_whole(), "nothing locked")
	var all: RewardCards = ContentPool.whole(_world.registry).cards()
	check_equal(pool.cards().ids, all.ids, "every card, in the registry's order")
	var rules := _world.registry.get_resource(StaffRoll.FOLDER, &"rare") as StaffRollRules
	check(is_same(pool.kept(rules.cards, ItemKinds.CARD), rules.cards), "a list kept whole is the list itself")
	var shelf := _world.registry.get_resource(&"rewards", &"shelf") as RewardTable
	check(is_same(pool.table(shelf), shelf), "a table kept whole is the table itself")
	check(not is_same(_core_pool().table(shelf), shelf) and _core_pool().table(shelf).entries.size() < shelf.entries.size(), "the core set's leaves its locked lines out")
	check_equal(shelf.entries.size(), _core_pool().table(shelf).entries.size() + _locked_lines(shelf), "only those")


## The lines of `table` naming a locked item.
func _locked_lines(table: RewardTable) -> int:
	var count: int = 0
	for entry: RewardEntry in table.entries:
		if entry != null and entry.id != &"" and ContentPool.KINDS.has(entry.kind) and not _core(entry.id):
			count += 1
	return count


func test_every_reward_table_rolls_only_unlocked_items() -> void:
	var tables: Array[Resource] = _world.registry.get_all(&"rewards")
	check(tables.size() >= 5, "the reward tables (%d)" % tables.size())
	var locked_seen: bool = false
	for found: Resource in tables:
		var table := found as RewardTable
		for roll in SEEDS:
			var sim: Sim = _core_sim(roll + 1)
			var pool: ContentPool = sim.pool_of(_world.registry)
			var offer := RewardOffer.new()
			RewardRoll.fill(offer, pool.table(table), RewardRoll.MOST, sim, 0, roll, pool.cards())
			StaffLines.roll_into(offer, 0, _world.registry, sim, StaffLines.SHOP_PURPOSE, roll, 0)
			_check_offer(offer, "the table '%s'" % table.id)
			# The same roll from the whole content: what the check would have caught.
			var whole: ContentPool = ContentPool.whole(_world.registry)
			var open := RewardOffer.new()
			RewardRoll.fill(open, whole.table(table), RewardRoll.MOST, Sim.seeded(roll + 1), 0, roll, whole.cards())
			for choice in open.size():
				locked_seen = locked_seen or (ContentPool.KINDS.has(open.kinds[choice]) and not _core(open.ids[choice]))
	check(locked_seen, "the whole content's rolls do offer locked items, so the check means something")


func test_a_clear_and_a_reroll_offer_only_unlocked_items() -> void:
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = _core_sim(11)
	root.add_child(_rewards)
	_world.wizard(0)
	for room in SEEDS:
		for table: StringName in [&"treasure", &"boss", &"challenge"]:
			_world.bus.room_cleared.emit(&"test_room", room)
			_world.bus.room_rewards_due.emit(room, table, PackedVector2Array())
			_rewards.step(Fixture.STEP)
	check(_rolled.size() >= SEEDS, "the clears rolled (%d)" % _rolled.size())
	for choices: Array in _rolled:
		for choice: Dictionary in choices:
			if ContentPool.KINDS.has(choice["kind"]):
				check(_core(choice["id"]), "a clear offers only unlocked items, not %s" % choice["id"])


func test_foes_drop_only_unlocked_cards() -> void:
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = _core_sim(5)
	root.add_child(_rewards)
	_world.wizard(0)
	for room in SEEDS:
		var enemies: Array[StringName] = [IMP.id, IMP.id, IMP.id]
		_world.bus.run_room_filled.emit(room, enemies, 1.0, 1, 0, 0.0, [] as Array[StringName], [], 3.0)
		_world.bus.room_fight_begun.emit(room, PackedInt32Array([0]))
		for i in enemies.size():
			var foe := Actor.new()
			foe.data = IMP
			foe.home_room = room
			foe.events = _world.bus
			foe.combat = _world.combat
			foe.projectiles = _world.projectiles
			foe.spells = _world.spells
			foe.actors = _world.table
			foe.sim = Sim.seeded(7)
			root.add_child(foe)
			foe.ticking = false
			_world.bus.enemy_died.emit(0, foe, Vector2(40.0 * i, 0.0), -1)
			foe.free()
	check(_dropped.size() >= SEEDS, "the foes dropped cards (%d)" % _dropped.size())
	_check_ids(_dropped, "the foes' drops")


func test_staff_rolls_and_elites_staffs_take_only_unlocked_items() -> void:
	var rules: Dictionary = RunScript.elite_rules(_world.registry)
	check_equal(rules.size(), EliteStaffs.TIER_RULES.size(), "every roll tier's rules")
	var pool: ContentPool = _core_pool()
	var made: int = 0
	for id: StringName in rules:
		for roll in SEEDS * 4:
			var stack: ItemStack = StaffRoll.roll(rules[id], StaffRoll.dice_of(Sim.seeded(roll + 1), &"test_staff", 0, roll), pool)
			if stack != null:
				made += 1
				_check_ids(stack.cards + stack.sigils, "a staff rolled by '%s'" % id)
	check(made > 0, "staffs were rolled")
	for room in SEEDS:
		var sim: Sim = _core_sim(room + 1)
		for row: Variant in EliteStaffs.rows_of(rules, RunScript.elite_builder(_world.registry, pool.cards()), sim, room, 9, 0, StaffRecipe.STYLES[room % 2], pool):
			var stack: ItemStack = StaffRow.stack_of(row as Array, _world.registry)
			if stack != null:
				check(stack.cards.any(func(id: StringName) -> bool: return id != &""), "an elite's staff holds a build of a new save's cards")
				_check_ids(stack.cards + stack.sigils, "an elite's staff")


func test_the_cheat_code_still_gives_every_card_and_relic() -> void:
	check_equal(Inventory.dev_cards(_world.registry).size(), ContentPool.whole(_world.registry).cards().size(), "every card, locked or not")
	check(Inventory.dev_relics(_world.registry).has(DEED_RELIC), "and every relic")


func test_the_tick_makes_the_pool_at_a_run_s_start_and_a_restore_makes_it_again() -> void:
	var frames: FramesScript = root.get_node("Frames") as FramesScript
	var tick: TickScript = root.get_node("Tick") as TickScript
	frames.hold_meta(RunMeta.new())
	tick.begin_run()
	frames.hold_meta(null)
	var pool: ContentPool = tick.sim.content_pool
	check(pool != null and pool.source == tick.registry, "made from the run's meta and the registry")
	check(pool != null and not pool.allows(ItemKinds.CARD, &"frost") and pool.allows(ItemKinds.CARD, &"fire"), "the held meta's: a new save's core set")
	check(is_same(tick.sim.pool_of(tick.registry), pool), "a roll site reads that one")
	var sim := Sim.new()
	sim.meta_content = tick.registry
	sim.meta = RunMeta.new()
	sim.rule_meta()
	var snapshot: Snapshot = Snapshot.take({"Sim": sim})
	check(snapshot.problems.is_empty(), "the sim's snapshot has no problems: %s" % [snapshot.problems])
	var before: int = SimHash.of(sim)
	sim.meta = RunMeta.everything()
	sim.rule_meta()
	check(sim.content_pool.is_whole(), "another meta, another pool")
	snapshot.restore({"Sim": sim})
	check(not sim.content_pool.is_whole() and sim.content_pool.cards().ids == _core_pool().cards().ids, "the restored meta's pool made again (rebuild_derived), equal to the one before")
	check_equal(SimHash.of(sim), before, "the pool is no part of the hash")
	tick.begin_run()
	check(tick.sim.content_pool.is_whole(), "the next run's meta (everything) leaves nothing out")
