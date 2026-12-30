extends RefCounted
## The runs of the build-steering bench before anybody walks them (tests/bots/build_odds.gd): each seed's map, made as
## `Run` makes it (gameplay/run/run.gd, `_on_run_begun`: the definition the pool and the seed leave, `ChamberGenerator`,
## `EliteRolls`), and what the foes of a room leave. A map is made once and walked by every build and player.
##
## **What is reckoned, since nobody fights** (docs/milestones/build-steering.md, "What it takes for granted"): every
## foe of a room falls and all it leaves is picked up. A foe's coins are rolled between its `coins` and `coins_most`
## here, not by its body. An elite's spoils are its own rules (`EliteSpoils`, `EliteDrops.drawn`) on the staffs
## `EliteRolls` gave it, with dice of the bench's.

const RunScript := preload("res://gameplay/run/run.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const RUN: StringName = &"chambers"
const COIN_PURPOSE: StringName = &"bench_coins"
const SPOILS_PURPOSE: StringName = &"bench_spoils"

var registry: Node = null
var variant: Variants.Variant = null
var pool: ContentPool = null
var meta: RunMeta = null
var players: int = 1
## The share of a room's coins that is picked up.
var coin_share: float = 1.0
var content: RunContent = null
var definition: RunDefinition = null
var _rules: Dictionary = {}
var _builder: StaffBuilder = null
var _plans: Dictionary[int, Plan] = {}


## One seed's run.
class Plan:
	extends RefCounted
	var sim: Sim = null
	var map: ChamberMap = null
	var levels: Array[ChamberRules] = []
	var rolls: EliteRolls = null
	## By room, made as it is first asked for.
	var spoils: Dictionary[int, Array] = {}
	var coins: Dictionary[int, int] = {}


func _init(of_registry: Node, of_variant: Variants.Variant, of_meta: RunMeta, of_players: int) -> void:
	registry = of_registry
	variant = of_variant
	meta = of_meta
	players = of_players
	pool = ContentPool.of(registry, meta)
	content = registry.call(&"run_content")
	content.cards = pool.cards()
	definition = variant.definition_of(registry.call(&"get_resource", &"runs", RUN) as RunDefinition).for_pool(content, pool)
	_rules = RunScript.elite_rules(registry)
	_builder = RunScript.elite_builder(registry, content.cards)


## The run of `seed_value` (null, with an error: no map).
func plan_of(seed_value: int) -> Plan:
	if _plans.has(seed_value):
		return _plans[seed_value]
	var made := Plan.new()
	made.sim = sim_of(seed_value)
	var played: RunDefinition = definition.for_sim(content, made.sim)
	made.map = ChamberGenerator.generate(played, content, registry.call(&"run_shapes", played), made.sim, players)
	if not made.map.is_made():
		push_error("build_maps: no map of seed %d: %s" % [seed_value, "; ".join(made.map.not_made)])
		return null
	made.levels = played.chambers
	made.rolls = EliteRolls.new(_rules, _builder, content.enemies, made.sim, pool)
	_plans[seed_value] = made
	return made


## Every build and player has walked `seed_value`'s run.
func forget(seed_value: int) -> void:
	_plans.erase(seed_value)


## The dice of `seed_value`'s run, with the save's meta.
func sim_of(seed_value: int) -> Sim:
	var sim: Sim = Sim.seeded(seed_value)
	sim.meta = meta
	sim.meta_content = registry
	sim.content_pool = pool
	sim.meta_ruling = MetaEffects.of(meta, pool)
	return sim


## The coins each player gets of the foes of `room`: theirs, and an elite's pile.
func coins_of(plan: Plan, room: int) -> int:
	if plan.coins.has(room):
		return plan.coins[room]
	var total: int = 0
	var at: int = 0
	for id: StringName in plan.map.enemies_of(room):
		var data: EnemyBase = _enemy(id)
		if data != null and plan.sim.chance(COIN_PURPOSE, room, at) < data.coin_drop_chance:
			total += floori(plan.sim.chance_range(COIN_PURPOSE, room, at + 1, float(data.coins), float(maxi(data.coins, data.coins_most)) + 1.0))
		at += 2
	var spoils: EliteSpoils = RewardsScript.SPOILS
	total += (spoils_of(plan, room).filter(func(stack: ItemStack) -> bool: return stack.kind == ItemKinds.CARD).size()) * spoils.pile(1.0)
	plan.coins[room] = roundi(float(total) * coin_share)
	return plan.coins[room]


## What the elites of `room` leave: a card each, or now and then a staff whole.
func spoils_of(plan: Plan, room: int) -> Array:
	if plan.spoils.has(room):
		return plan.spoils[room]
	var out: Array = []
	var spoils: EliteSpoils = RewardsScript.SPOILS
	var map: ChamberMap = plan.map
	for rows: Array in plan.rolls.staffs_of(map.enemies_of(room), map.elites_of(room), room, map.row_of(room), map.biome_of(room) + 1):
		if rows.is_empty() or out.size() >= spoils.most_a_room:
			continue
		var die: float = plan.sim.chance(SPOILS_PURPOSE, room, out.size() * 2)
		var pick: float = plan.sim.chance(SPOILS_PURPOSE, room, out.size() * 2 + 1)
		if spoils.leaves_staff(die):
			out.append(StaffRow.stack_of(rows[mini(floori(pick * float(rows.size())), rows.size() - 1)], registry))
			continue
		var cards: Array[StringName] = []
		for row: Array in rows:
			for card: String in row[StaffRow.CARDS]:
				if card != "":
					cards.append(StringName(card))
		var drawn: StringName = EliteDrops.drawn(cards, spoils, _tier_of, pick)
		if drawn != &"":
			out.append(ItemStack.card(drawn))
	plan.spoils[room] = out
	return out


func _tier_of(card: StringName) -> int:
	return ContentPool.tier_of(registry.call(&"get_resource", &"spells", card) as Resource)


func _enemy(id: StringName) -> EnemyBase:
	for enemy: EnemyBase in content.enemies:
		if enemy.id == id:
			return enemy
	return null
