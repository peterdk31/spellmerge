extends "res://tests/support/suite.gd"
## Blueprints' data and the core set's lock (meta progression MP9, docs/milestones/meta-progression.md,
## "Blueprints", "The pool filter", "the core set"; the owner's answer 39, "Lock in MP9"): the content
## locks every card, relic and sigil but the core set (the starter builds' 8 cards, the handful of 5 a first run
## finds, Ember Ward and Splitting Seed, `staff_souls` and `cast_when_hurt`), 118 items but for two that come on a boss's staff alone (`last_word`, `travel_light`), each by a line in its own file, 4 of
## them by the plan's deeds; a new save's pools are the core set; the drops' blueprints (the Old Broom 2,
## the Bound Three 1, the crypt's elites 1 at 0.05); the blueprint table's rows (`BlueprintTable`,
## `BlueprintRow`): one for each blueprint that drops, priced by tier (6, 8, 12, 20, 30) or its own cost,
## listed once found and until built, built with Runedust at rank 1, which unlocks it in the pools.

const RegistryScript := preload("res://core/registry/registry.gd")

## Unlocked from the start though no part of the core set: in no table, each only on the staff a boss leaves (content/staff_rolls),
## which would come without it were it locked.
const ON_A_BOSS_S_STAFF: Array[StringName] = [&"last_word", &"travel_light"]
const CORE: Array[StringName] = [&"bigger", &"bolt", &"cast_when_hurt", &"dash", &"echo", &"ember_ward", &"faster_casting", &"fire", &"hammer", &"homing", &"katana", &"plus_two", &"rune", &"shield", &"splitting_seed", &"staff_souls", &"zap"]
## The plan's deeds ("Balance": the first set) and what each unlocks.
const DEEDS: Dictionary = {&"big_bang": &"old_broom_downed", &"penta": &"four_wizards_won", &"possess": &"ten_reactions", &"portal": &"every_build_won"}
const PLACE: StringName = &"blueprint_table"

var _registry: RegistryScript


func before_each() -> void:
	_registry = root.get_node("Registry") as RegistryScript


## Every card, relic and sigil of the content with its kind: [kind, item].
func _items() -> Array:
	var out: Array = []
	for kind: StringName in ContentPool.KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in _registry.get_all(folder):
				if ItemKinds.is_content(kind, item):
					out.append([kind, item])
	return out


## `ids` without those no run rolls by itself (ON_A_BOSS_S_STAFF), each of which must be there.
func _rolled(ids: Array[StringName]) -> Array[StringName]:
	for id: StringName in ON_A_BOSS_S_STAFF:
		check(ids.has(id), "%s: unlocked" % id)
	return ids.filter(func(id: StringName) -> bool: return not ON_A_BOSS_S_STAFF.has(id))


func test_the_content_locks_all_but_the_core_set() -> void:
	check_equal(_rolled(_registry.core_set()), CORE, "the core set: the starter builds' cards, the handful, 2 relics, 2 sigils")
	var locked: Dictionary = {&"card": 0, &"relic": 0, &"sigil": 0}
	var by_deed: Dictionary = {}
	for row: Array in _items():
		var item: Resource = row[1]
		var rule := item.get(&"blueprint") as BlueprintRule
		if rule == null:
			continue
		locked[row[0]] = int(locked[row[0]]) + 1
		check_equal(rule.cost, 0, "%s: its tier's price" % item.get(&"id"))
		if rule.deed != &"":
			by_deed[StringName(str(item.get(&"id")))] = rule.deed
	check_equal(locked, {&"card": 96, &"relic": 12, &"sigil": 10}, "96 cards, 12 relics, 10 sigils start locked: 118 items")
	check_equal(by_deed, DEEDS, "4 by the plan's deeds; the other 114 by blueprints")
	for item_id: StringName in DEEDS:
		check(_registry.get_resource(RegistryScript.META_FOLDER, DEEDS[item_id]) is DeedRule, "the deed %s is data in content/meta/deeds/" % DEEDS[item_id])
	check_equal(_registry.validate_meta(), PackedStringArray(), "every rule's deed exists; the meta content is sound")


func test_a_new_save_s_pools_are_the_core_set_and_everything_is_everything() -> void:
	var pool: ContentPool = ContentPool.of(_registry, RunMeta.new())
	var ids: Array[StringName] = []
	ids.append_array(pool.cards().ids)
	for relic: RelicBase in pool.relics():
		ids.append(relic.id)
	for sigil: SigilBase in pool.sigils():
		ids.append(sigil.id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	check_equal(_rolled(ids), CORE, "a new save's run rolls from the core set alone")
	check_equal(pool.blueprints_unfound().size(), 114, "114 blueprints to find (the 4 deed items are not found)")
	check(not pool.blueprints_unfound().has(&"portal") and pool.blueprints_unfound().has(&"frost"), "a deed's item has no blueprint to find")
	var whole: ContentPool = ContentPool.of(_registry, RunMeta.everything())
	check(whole.is_whole() and whole.blueprints_unfound().is_empty(), "a meta of everything (tests, bots): nothing locked, nothing to find")
	var deeds := RunMeta.new()
	deeds.add(RunMeta.DEEDS, &"old_broom_downed")
	check(ContentPool.of(_registry, deeds).allows(ItemKinds.RELIC, &"big_bang"), "the Old Broom downed: the Big Bang in the pools")


func test_the_drops_give_blueprints() -> void:
	var pool: ContentPool = ContentPool.of(_registry, RunMeta.new())
	var broom: MetaDrops = pool.drops_for(&"old_broom")
	check(broom != null and broom.blueprints == 2 and broom.blueprint_chance == 1.0, "the Old Broom: 2 blueprints, always (answer 24)")
	var three: MetaDrops = pool.drops_for(&"bound_three")
	check(three != null and three.blueprints == 1 and three.at_room_clear(), "the Bound Three: 1, at its lair's clear")
	var elites: MetaDrops = pool.elite_drops_for([&"crypt"] as Array[StringName])
	check(elites != null and elites.blueprints == 1 and is_equal_approx(elites.blueprint_chance, 0.05), "the crypt's elites: 1 at a chance of 0.05 (answer 35)")
	var none := MetaDrops.new()
	none.id = &"none"
	none.enemy = &"x"
	check(none.problems().size() == 1 and none.problems()[0].contains("drop nothing"), "a drops file with neither dust nor blueprints: %s" % [none.problems()])
	none.blueprints = 1
	check_equal(none.problems(), PackedStringArray(), "blueprints alone are a drop")
	none.blueprint_chance = 0.0
	check_equal(none.problems().size(), 1, "a blueprint chance of 0 is not one")


func test_a_blueprint_s_price_is_its_tier_s_or_its_own() -> void:
	var rules := MetaRules.new()
	check_equal([rules.blueprint_price(0, 0), rules.blueprint_price(1, 0), rules.blueprint_price(2, 0), rules.blueprint_price(3, 0), rules.blueprint_price(4, 0)], [6, 8, 12, 20, 30], "common 6 to fabled 30")
	check_equal(rules.blueprint_price(2, 5), 5, "its own cost above 0 instead")
	check_equal(rules.blueprint_price(9, 0), 30, "a tier past fabled clamped")
	var content: MetaRules = BlueprintTable.rules_of(_registry)
	check_equal(content.blueprint_prices, PackedInt32Array([6, 8, 12, 20, 30]), "the content's prices (content/meta/meta_rules.tres)")
	rules.blueprint_prices = PackedInt32Array([1, 2])
	check(rules.problems().size() == 1 and rules.problems()[0].contains("blueprint prices"), "a price for each tier: %s" % [rules.problems()])


func test_the_table_has_a_row_for_each_blueprint_that_drops() -> void:
	var rows: Array[PlaceRow] = PlaceRow.rows_at(_registry, PLACE)
	check_equal(rows.size(), 114, "one row a blueprint (the deeds' items are not built there)")
	var last: int = -1
	var ok: bool = true
	for row: PlaceRow in rows:
		var blueprint := row as BlueprintRow
		check(blueprint != null and blueprint.row_place() == PLACE, "a BlueprintRow at the table")
		if blueprint == null:
			continue
		ok = ok and blueprint.row_order() >= last
		last = blueprint.row_order()
		check_equal(blueprint.price, MetaRules.new().blueprint_price(blueprint.tier, 0), "%s priced by its tier" % blueprint.item_id)
	check(ok, "cheaper first: by tier, then id")
	var frost := PlaceRow.find(_registry, PLACE, &"frost") as BlueprintRow
	check(frost != null and frost.kind == ItemKinds.CARD and frost.icon != null and frost.title != "", "a card's row: its name, icon and kind")
	check(PlaceRow.find(_registry, PLACE, &"portal") == null and PlaceRow.find(_registry, PLACE, &"fire") == null, "no row for a deed's item or the core set")


func test_a_found_blueprint_is_listed_and_built_with_runedust() -> void:
	var row := PlaceRow.find(_registry, PLACE, &"frost") as BlueprintRow
	var meta := RunMeta.new()
	check(not row.shown(meta), "not found: not listed")
	check_equal(row.apply(meta, 0), "You haven't found its blueprint yet", "nor built")
	meta.add(RunMeta.BLUEPRINTS, &"frost")
	check(row.shown(meta), "found: listed")
	var view: RowView = row.view(meta)
	check(not view.enabled and view.short and view.price == row.price and view.why_not == "Not enough Runedust", "too little Runedust: its price shown short")
	meta.set_runedust(row.price + 3)
	view = row.view(meta)
	check(view.enabled and view.done_verb == "Built" and view.rank == 0 and view.top_rank == 1, "enough: it can be built")
	var before: RunMeta = meta.copy()
	check_equal(row.apply(meta, 0), "", "built")
	check_equal(meta.runedust, 3, "its price paid")
	check_equal(meta.rank_of(&"frost"), 1, "built at rank 1")
	check(not row.shown(meta) and row.view(meta).done, "built: no longer listed")
	check_equal(row.apply(meta, 0), "Built", "never built twice")
	check(not ContentPool.of(_registry, before).allows(ItemKinds.CARD, &"frost"), "found, not built: locked (answer 6)")
	check(ContentPool.of(_registry, meta).allows(ItemKinds.CARD, &"frost"), "built: in the pools from the next run")
	check(not row.shown(RunMeta.everything()), "a meta of everything has nothing to build")


func test_the_table_s_place_is_the_wright_s_and_has_its_look() -> void:
	var table := _registry.get_resource(RegistryScript.META_FOLDER, PLACE) as BlueprintTable
	check(table != null and table.place == PLACE and table.look != null, "content/meta/blueprint_table.tres: the place and its look")
	var wright: Resource = _registry.get_resource(&"folk", &"wright")
	check(wright != null and wright.get(&"place") == PLACE, "the Wright keeps the blueprint table (MP8)")
	check(table.look.get_width() == 144 and table.look.get_height() == 104, "its look at 2x detail (72 × 52 world pixels)")
