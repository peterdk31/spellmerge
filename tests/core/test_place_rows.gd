extends "res://tests/support/suite.gd"
## A hub place's rows (core/base `PlaceRow`, `RowView`; meta progression MP6, docs/milestones/
## meta-progression.md, "The hub's places"): a place's rows are every registry resource that is one
## naming it, in their order; a `MetaEntry` is one: its view says its rank, the next rank's price and
## why it cannot be built (fully built, a need unmet, a deed's alone, too little Runedust), and its
## apply builds the next rank paying from the meta, changing nothing when refused.

const RegistryScript := preload("res://core/registry/registry.gd")


func _entry(ranks: int = 3) -> MetaEntry:
	var entry := MetaEntry.new()
	entry.id = &"test_boon"
	entry.display_name = "Test Boon"
	entry.description = "Does a test's thing."
	entry.place = &"runekeeper"
	entry.ranks = ranks
	entry.costs = PackedInt32Array([10, 20, 30]).slice(0, ranks)
	return entry


func _meta(runedust: int) -> RunMeta:
	var meta := RunMeta.new()
	meta.set_runedust(runedust)
	return meta


func test_the_runekeeper_offers_its_four_boons_in_order() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var ids: Array[StringName] = []
	for row: PlaceRow in PlaceRow.rows_at(registry, &"runekeeper"):
		ids.append(row.row_id())
	check_equal(ids, [&"full_purse", &"rich_dead", &"lucky_find", &"mending_drops"] as Array[StringName], "starting gold, enemy gold, a tier higher, health drops")
	check(PlaceRow.rows_at(registry, &"nowhere").is_empty(), "a place with no rows: none")
	check(PlaceRow.find(registry, &"runekeeper", &"rich_dead") is MetaEntry, "found by its id")
	check(PlaceRow.find(registry, &"armory", &"rich_dead") == null, "only at its own place")


func test_an_entry_s_view_follows_the_meta() -> void:
	var entry: MetaEntry = _entry()
	var view: RowView = entry.view(_meta(25))
	check_equal([view.id, view.title, view.rank, view.top_rank, view.price, view.enabled, view.short, view.done], [&"test_boon", "Test Boon", 0, 3, 10, true, false, false], "a first rank it can pay")
	var meta: RunMeta = _meta(15)
	meta.set_rank(&"test_boon", 1)
	view = entry.view(meta)
	check_equal([view.rank, view.price, view.enabled, view.short, view.why_not], [1, 20, false, true, "Not enough Runedust"], "the next rank's price, short")
	meta.set_rank(&"test_boon", 3)
	view = entry.view(meta)
	check_equal([view.price, view.enabled, view.done, view.why_not], [-1, false, true, "Fully built"], "built to its top")
	var needy: MetaEntry = _entry()
	needy.needs = [&"old_broom_downed"] as Array[StringName]
	check_equal(needy.view(_meta(99)).why_not, "Needs Old Broom Downed", "a need unmet")
	var done: RunMeta = _meta(99)
	done.add(RunMeta.DEEDS, &"old_broom_downed")
	check(needy.view(done).enabled, "a deed done meets it")
	var free: MetaEntry = _entry()
	free.costs = PackedInt32Array()
	free.deed = &"old_broom_downed"
	check_equal(free.view(_meta(99)).why_not, "Unlocked by a deed", "a deed's alone: never bought")


func test_an_entry_s_apply_builds_a_rank_and_pays_or_changes_nothing() -> void:
	var entry: MetaEntry = _entry()
	var meta: RunMeta = _meta(35)
	check_equal(entry.apply(meta, 0), "", "rank 1 built")
	check_equal(entry.apply(meta, 0), "", "rank 2 built")
	check_equal([meta.rank_of(&"test_boon"), meta.runedust], [2, 5], "10 and 20 paid")
	check_equal(entry.apply(meta, 0), "Not enough Runedust", "rank 3 refused")
	check_equal([meta.rank_of(&"test_boon"), meta.runedust], [2, 5], "nothing changed")


func test_the_base_row_does_nothing() -> void:
	var row := PlaceRow.new()
	var meta: RunMeta = _meta(5)
	check(row.apply(meta, 0) != "", "refused")
	check(not row.view(meta).enabled, "never enabled")
	check_equal(meta.runedust, 5, "nothing changed")
