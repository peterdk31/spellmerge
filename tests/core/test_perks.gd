extends "res://tests/support/suite.gd"
## Perks (meta progression MP14, docs/milestones/meta-progression.md, "Perks: unlocks in groups"; core/
## base `PerkBase`, `PerkRow`, `PerkSatchel`): a perk is a row of the perk satchel that a seat buys (its
## price, growing with each perk of its group already unlocked; kept as built and set at once) or that a
## deed unlocks, then sets or takes off; one perk a group is set, a set taking its rivals off (the last
## change wins); the perks set and unlocked are the run's, one a group (`ContentPool.perks_on`), their
## effects joining the ruling after the entries' and before the pacts'; every perk of the content is
## valid, its id is no other content's and the Unlocked save has it.

const RegistryScript := preload("res://core/registry/registry.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


## A perk of its own in `group`: `cost` Runedust or `deed`, raising `stat` by 1.
func _made(id: StringName, group: StringName, cost: int = 10, deed: StringName = &"", stat: StringName = &"start_keys") -> PerkBase:
	var perk := PerkBase.new()
	perk.id = id
	perk.group = group
	perk.description = "A test's perk."
	perk.cost = cost
	perk.deed = deed
	var effect := StatEffect.new()
	effect.change = StatChange.make(stat, 1.0)
	perk.effects.append(effect)
	return perk


## The satchel's rows of `perks` (a fake registry of them), by id.
func _rows(perks: Array[PerkBase], step: int = 5) -> Dictionary[StringName, PlaceRow]:
	var registry := FakeRegistry.new()
	registry.perks = perks
	var satchel := PerkSatchel.new()
	satchel.place = PerkBase.PLACE
	satchel.price_step = step
	var out: Dictionary[StringName, PlaceRow] = {}
	for row: PlaceRow in satchel.rows(registry):
		out[row.row_id()] = row
	return out


func test_a_perk_is_bought_and_set_then_taken_off() -> void:
	var rows: Dictionary[StringName, PlaceRow] = _rows([_made(&"perk_a", &"pathfinder")] as Array[PerkBase])
	var row: PlaceRow = rows[&"perk_a"]
	var meta := RunMeta.new()
	meta.set_runedust(9)
	check_equal(row.view(meta).why_not, "Not enough Runedust", "short of its price")
	check_equal(row.apply(meta, 0), "Not enough Runedust", "refused")
	meta.set_runedust(25)
	var view: RowView = row.view(meta)
	check_equal([view.price, view.enabled, view.detail], [10, true, "Pathfinder: A test's perk."], "10 Runedust, its group named")
	check_equal(row.apply(meta, 0), "", "bought")
	check_equal([meta.rank_of(&"perk_a"), meta.runedust, meta.ids(RunMeta.PERKS_ON)], [1, 15, [&"perk_a"]], "built at rank 1, paid, and set at once")
	view = row.view(meta)
	check_equal([view.price, view.note, view.act_word], [-1, PerkRow.SET_TEXT, PerkRow.UNSET_WORD], "set: no price, A takes it off")
	check_equal(row.apply(meta, 0), "", "taken off")
	check_equal([meta.ids(RunMeta.PERKS_ON), meta.runedust], [[], 15], "off, nothing paid")
	check_equal(row.view(meta).act_word, PerkRow.SET_WORD, "off: A sets it")
	check_equal(row.apply(meta, 0), "", "set again")
	check_equal([meta.ids(RunMeta.PERKS_ON), meta.runedust], [[&"perk_a"], 15], "set, free")


func test_one_perk_a_group_the_last_change_wins() -> void:
	var rows: Dictionary[StringName, PlaceRow] = _rows([_made(&"perk_a", &"pathfinder"), _made(&"perk_b", &"pathfinder"), _made(&"perk_c", &"greed")] as Array[PerkBase])
	var meta := RunMeta.new()
	for id: StringName in [&"perk_a", &"perk_b", &"perk_c"]:
		meta.set_rank(id, 1)
	check_equal(rows[&"perk_a"].apply(meta, 0), "", "A set")
	check_equal(rows[&"perk_c"].apply(meta, 0), "", "C set, in another group")
	check_equal(rows[&"perk_b"].apply(meta, 0), "", "B set, in A's group")
	check_equal(meta.ids(RunMeta.PERKS_ON), [&"perk_b", &"perk_c"] as Array[StringName], "B took A's place; C kept")
	check_equal(rows[&"perk_a"].apply(meta, 0), "", "A set again")
	check_equal(meta.ids(RunMeta.PERKS_ON), [&"perk_a", &"perk_c"] as Array[StringName], "the last change wins")
	# Bought: set at once, its rival taken off.
	meta.remove(RunMeta.PERKS_ON, &"perk_a")
	meta.set_rank(&"perk_b", 0)
	meta.set_runedust(100)
	meta.add(RunMeta.PERKS_ON, &"perk_a")
	check_equal(rows[&"perk_b"].apply(meta, 0), "", "B bought")
	check_equal(meta.ids(RunMeta.PERKS_ON), [&"perk_b", &"perk_c"] as Array[StringName], "bought is set, A taken off")


func test_a_group_s_price_grows_with_each_perk_of_it_unlocked() -> void:
	var rows: Dictionary[StringName, PlaceRow] = _rows([_made(&"perk_a", &"pathfinder"), _made(&"perk_b", &"pathfinder"), _made(&"perk_c", &"pathfinder"), _made(&"perk_d", &"pathfinder"), _made(&"perk_e", &"greed")] as Array[PerkBase])
	var meta := RunMeta.new()
	meta.set_runedust(1000)
	var paid: Array[int] = []
	for id: StringName in [&"perk_c", &"perk_a", &"perk_d", &"perk_b", &"perk_e"]:
		var before: int = meta.runedust
		check_equal(rows[id].apply(meta, 0), "", "%s bought" % id)
		paid.append(before - meta.runedust)
	check_equal(paid, [10, 15, 20, 25, 10] as Array[int], "10, 15, 20, 25 in a group, whichever comes first; another group's from 10")


func test_a_rival_unlocked_by_its_deed_counts_for_the_price() -> void:
	var rows: Dictionary[StringName, PlaceRow] = _rows([_made(&"perk_a", &"grit", 0, &"run_won"), _made(&"perk_b", &"grit")] as Array[PerkBase])
	var meta := RunMeta.new()
	check_equal(rows[&"perk_b"].view(meta).price, 10, "no rival unlocked: its cost")
	meta.add(RunMeta.DEEDS, &"run_won")
	check_equal(rows[&"perk_b"].view(meta).price, 15, "a rival unlocked free by its deed: one step more")


func test_a_deed_s_perk_is_unlocked_by_its_deed_alone() -> void:
	var rows: Dictionary[StringName, PlaceRow] = _rows([_made(&"perk_a", &"grit", 0, &"run_won")] as Array[PerkBase])
	var perk: PerkBase = (rows[&"perk_a"] as PerkRow).perk
	var meta := RunMeta.new()
	meta.set_runedust(500)
	check_equal(rows[&"perk_a"].apply(meta, 0), PerkRow.DEED_TEXT, "not for sale")
	check_equal(perk.top_rank(), 0, "owned whole by its deed, not built")
	meta.add(RunMeta.DEEDS, &"run_won")
	check(perk.is_unlocked(meta), "the deed done unlocks it")
	check_equal(rows[&"perk_a"].apply(meta, 0), "", "set")
	check(perk.is_set(meta), "set")


func test_the_run_s_perks_are_set_and_unlocked_one_a_group() -> void:
	var registry := FakeRegistry.new()
	registry.perks = [_made(&"perk_a", &"pathfinder"), _made(&"perk_b", &"pathfinder", 10, &"", &"hollow_reveal"), _made(&"perk_c", &"greed", 10, &"", &"special_reveal"), _made(&"perk_d", &"grit")] as Array[PerkBase]
	var meta := RunMeta.new()
	for id: StringName in [&"perk_a", &"perk_b", &"perk_c"]:
		meta.set_rank(id, 1)
		meta.add(RunMeta.PERKS_ON, id)
	# perk_d set but locked: plays as off.
	meta.add(RunMeta.PERKS_ON, &"perk_d")
	var pool: ContentPool = ContentPool.of(registry, meta)
	var on: Array[StringName] = []
	for perk: PerkBase in pool.perks_on():
		on.append(perk.id)
	check_equal(on, [&"perk_a", &"perk_c"] as Array[StringName], "the first of a group named twice, none locked")
	var changes: Array[StatChange] = StatsSection.changes_of(MetaEffects.of(meta, pool))
	check_equal([RunStats.whole_of(&"start_keys", changes), RunStats.whole_of(&"hollow_reveal", changes), RunStats.whole_of(&"special_reveal", changes)], [1, 0, 1], "their effects in the ruling")


func test_a_perk_s_change_comes_before_a_pact_s() -> void:
	var registry := FakeRegistry.new()
	var perk: PerkBase = _made(&"perk_a", &"greed", 10, &"", &"coin_drop_scale")
	registry.perks = [perk] as Array[PerkBase]
	var pact := PactBase.new()
	pact.id = &"pact_a"
	pact.cost = 5
	var halve := StatEffect.new()
	halve.change = StatChange.make(&"coin_drop_scale", 0.5, StatChange.How.TIMES)
	pact.effects.append(halve)
	registry.pacts = [pact] as Array[PactBase]
	var meta := RunMeta.new()
	meta.set_rank(&"perk_a", 1)
	meta.add(RunMeta.PERKS_ON, &"perk_a")
	meta.set_rank(&"pact_a", 1)
	meta.add(RunMeta.PACTS_ON, &"pact_a")
	var changes: Array[StatChange] = StatsSection.changes_of(MetaEffects.of(meta, ContentPool.of(registry, meta)))
	check(is_equal_approx(RunStats.value_of(&"coin_drop_scale", changes), 1.0), "(1 + 1) × 0.5: the perk's + first, then the pact's ×")


func test_a_perk_s_problems() -> void:
	check_equal(_made(&"perk_a", &"grit").problems(), PackedStringArray(), "a whole perk: none")
	check_equal(_made(&"perk_a", &"").problems().size(), 1, "no group")
	check_equal(_made(&"perk_a", &"grit", 0).problems().size(), 1, "no cost and no deed")
	var idle: PerkBase = _made(&"perk_a", &"grit")
	idle.effects.clear()
	check_equal(idle.problems().size(), 1, "nothing it does")


func test_every_perk_of_the_content_is_valid_and_its_id_is_its_own() -> void:
	var registry: RegistryScript = _registry()
	var perks: Array[PerkBase] = PerkBase.all_of(registry)
	var ids: Array[StringName] = []
	for perk: PerkBase in perks:
		ids.append(perk.id)
	check_equal(ids, [&"cartographer", &"dowsing_rod", &"fences_eye", &"lucky_start", &"mergers_thumb", &"pocket_key", &"quick_hands", &"second_wind", &"spare_rune", &"warded_start"] as Array[StringName], "the first ten, found under perks")
	var groups: Dictionary[StringName, int] = {}
	for perk: PerkBase in perks:
		groups[perk.group] = int(groups.get(perk.group, 0)) + 1
	check_equal(groups, {&"pathfinder": 4, &"greed": 3, &"grit": 3} as Dictionary[StringName, int], "three groups: four Pathfinders, three each of Greed and Grit")
	var elsewhere: Dictionary[StringName, StringName] = {}
	for folder: StringName in registry.get_folders():
		if folder == PerkBase.FOLDER:
			continue
		for id: StringName in registry.get_ids(folder):
			elsewhere[id] = folder
	for perk: PerkBase in perks:
		check_equal(perk.problems(), PackedStringArray(), "%s has no problems" % perk.id)
		check(perk.icon != null, "%s has its icon" % perk.id)
		check(not elsewhere.has(perk.id), "%s is no other content's id (%s)" % [perk.id, elsewhere.get(perk.id, &"")])
		if perk.deed != &"":
			check(registry.get_resource(RegistryScript.META_FOLDER, perk.deed) is DeedRule, "%s's deed '%s' is in content/meta/deeds" % [perk.id, perk.deed])
	var rows: Array[PlaceRow] = PlaceRow.rows_at(registry, PerkBase.PLACE)
	check_equal(rows.size(), perks.size(), "the satchel lists every perk")
	for row: PlaceRow in rows:
		check(row is PerkRow, "%s: a perk's row" % row.row_id())
	var satchel: PlaceRows = null
	for resource: Resource in registry.get_all(PerkBase.FOLDER):
		if resource is PerkSatchel:
			satchel = resource as PlaceRows
	check(satchel != null and satchel.place == PerkBase.PLACE and satchel.look != null, "the satchel's file: its place and its look")


func test_the_unlocked_save_has_every_perk() -> void:
	var registry: RegistryScript = _registry()
	var everything: SaveMeta = SaveMeta.everything(registry)
	var meta := RunMeta.new()
	for id: StringName in everything.ranks():
		meta.set_rank(id, everything.rank_of(id))
	for id: StringName in everything.ids(SaveMeta.DEEDS):
		meta.add(RunMeta.DEEDS, id)
	for perk: PerkBase in PerkBase.all_of(registry):
		check(perk.is_unlocked(meta), "%s is unlocked in the Unlocked save" % perk.id)
		check(not perk.is_set(meta), "%s not set: a landing sets none" % perk.id)


## A registry of perks and pacts only (`get_all`, `get_resource`), for the satchel and `ContentPool.of`.
class FakeRegistry:
	extends RefCounted
	var perks: Array[PerkBase] = []
	var pacts: Array[PactBase] = []

	func get_all(folder: StringName) -> Array:
		if folder == PerkBase.FOLDER:
			return perks
		return pacts if folder == PactBase.FOLDER else []

	func get_resource(folder: StringName, id: StringName) -> Resource:
		var list: Array = get_all(folder)
		for found: Resource in list:
			if found.get(&"id") == id:
				return found
		return null
