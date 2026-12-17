extends "res://tests/support/suite.gd"
## Tests for the long bench's spending at the hub (bench/bots/bot_spend.gd, its strategy
## bench/bots/bot_spend.tres; meta progression MP15) and its tally (tests/bots/meta_bench.gd): with the
## game's content, a ready islet is raised first; then the first place of the strategy's order with a
## row it can pay for gets the purchase, its cheapest row; nothing it cannot pay for, nothing at a place
## not in its order (the pact stone), no toggle of a perk already unlocked; each act it names is one the
## row itself takes. Buying everything Runedust buys is counted by the rows' own interface. A farming
## bot asks a shrine's pile first (`bot.gd`, `choice_order`).

const SpendScript := preload("res://bench/bots/bot_spend.gd")
const MetaBenchScript := preload("res://tests/bots/meta_bench.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const SPEND: Resource = preload("res://bench/bots/bot_spend.tres")

var _registry: Node
var _spend: SpendScript


func before_each() -> void:
	_registry = root.get_node("Registry")
	_spend = SPEND as SpendScript


## A hub's meta with `runedust`, and the islets of `islets` raised (their folk rescued).
static func _meta(runedust: int, islets: Array[StringName] = []) -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(runedust)
	for id: StringName in islets:
		meta.add(RunMeta.ISLETS, id)
	return meta


## Applies what the strategy picks to `meta` through its row, as Progression does; the pick.
func _buy(meta: RunMeta) -> Dictionary:
	var next: Dictionary = _spend.pick(meta, _registry)
	if next.is_empty():
		return next
	var row: PlaceRow = PlaceRow.find(_registry, next["place"], next["row"])
	check(row != null, "the act names a row at its place (%s %s)" % [next["place"], next["row"]])
	if row != null:
		check_equal(row.apply(meta, 0), "", "the row takes the act it names (%s)" % next["row"])
	return next


func test_nothing_to_buy_with_no_runedust() -> void:
	check(_spend.pick(_meta(0), _registry).is_empty(), "a new save buys nothing")
	check(_spend.pick(null, _registry).is_empty(), "no meta, nothing")


func test_a_ready_islet_is_raised_first() -> void:
	var meta := _meta(500)
	meta.add(RunMeta.FOLK, &"scribe")
	var next: Dictionary = _buy(meta)
	check(not next.is_empty() and PlaceRow.find(_registry, next["place"], next["row"]) is IsletBase, "the rescued Scribe's islet is raised before anything is bought")
	check_equal(int(next.get("price", -1)), 0, "free")
	check(meta.has(RunMeta.ISLETS, &"scribe_islet"), "raised")
	check_equal(meta.runedust, 500, "for nothing")


func test_the_order_and_the_cheapest() -> void:
	# The Scribe's islet raised: the tome comes before the Runekeeper in the strategy's order.
	var meta := _meta(15, [&"scribe_islet"] as Array[StringName])
	meta.add(RunMeta.FOLK, &"scribe")
	var next: Dictionary = _buy(meta)
	check_equal(next.get("place", &""), &"tome", "the tome before the Runekeeper")
	check_equal(int(next.get("price", 0)), 15, "a stat's first rank, 15")
	check_equal(meta.runedust, 0, "paid")
	meta.set_runedust(12)
	next = _buy(meta)
	check_equal(next.get("place", &""), &"runekeeper", "the tome too dear (15): the next place in order with a row it can pay for")
	check_equal(int(next.get("price", 0)), 10, "a boon's first rank, its cheapest")
	check(_spend.pick(meta, _registry).is_empty(), "2 Runedust left buys nothing")


func test_a_found_blueprint_first() -> void:
	var meta := _meta(40, [&"wright_islet"] as Array[StringName])
	meta.add(RunMeta.FOLK, &"wright")
	var rows: Array[PlaceRow] = PlaceRow.rows_at(_registry, &"blueprint_table")
	check(not rows.is_empty(), "the blueprint table has rows")
	if rows.is_empty():
		return
	meta.add(RunMeta.BLUEPRINTS, rows[0].row_id())
	var next: Dictionary = _buy(meta)
	check_equal(next.get("place", &""), &"blueprint_table", "a found blueprint is built first")
	check_equal(next.get("row", &""), rows[0].row_id(), "the one found")
	check(not _spend.pick(meta, _registry).get("place", &"") == &"blueprint_table", "built, never again")


func test_no_pact_and_no_toggle() -> void:
	var meta := _meta(1000, [&"binder_islet", &"steward_islet"] as Array[StringName])
	meta.add(RunMeta.FOLK, &"binder")
	meta.add(RunMeta.FOLK, &"steward")
	var places: Dictionary[StringName, int] = {}
	for act in 200:
		var next: Dictionary = _buy(meta)
		if next.is_empty():
			break
		places[next["place"]] = int(places.get(next["place"], 0)) + 1
	check(not places.has(&"pact_stone"), "never a pact: the pact stone is not in the order")
	check(places.has(&"perk_satchel"), "perks bought")
	check(meta.ids(RunMeta.PACTS_ON).is_empty(), "no pact on")
	check(_spend.pick(meta, _registry).is_empty(), "with everything it buys bought, nothing more: an unlocked perk is never toggled")


func test_the_plan_counts_everything_runedust_buys() -> void:
	var all: Dictionary = MetaBenchScript.plan(RunMeta.new(), _registry)
	var acts: Dictionary = all["acts"]
	check(int(all["cost"]) > 1000, "everything Runedust buys is over a thousand (the plan's about 1,725): %d" % int(all["cost"]))
	check_equal(int(acts.get(&"tome", 0)), 12, "the tome: four stats of three ranks")
	check_equal(int(acts.get(&"runekeeper", 0)), 12, "the Runekeeper: four boons of three ranks")
	check(int(acts.get(&"blueprint_table", 0)) > 80, "every blueprint that drops is built")
	var full: RunMeta = RunMeta.new()
	var bought: Dictionary = MetaBenchScript.plan(full, _registry)
	check_equal(int(bought["cost"]), int(all["cost"]), "the plan changes nothing it is given")
	check(full.ids(RunMeta.BLUEPRINTS).is_empty(), "the meta it was given is unchanged")


func test_a_farmer_asks_the_pile_first() -> void:
	var choices: Array = [{"kind": ItemKinds.CARD}, {"kind": ItemKinds.RELIC}, {"kind": MetaRules.PILE_KIND}]
	check_equal(BotScript.choice_order(choices, false), PackedInt32Array([0, 1, 2]), "as offered")
	check_equal(BotScript.choice_order(choices, true), PackedInt32Array([2, 0, 1]), "the pile first, then as offered")
	check_equal(BotScript.choice_order([{"kind": ItemKinds.CARD}], true), PackedInt32Array([0]), "no pile: as offered")
