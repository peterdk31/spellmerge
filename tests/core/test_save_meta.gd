extends "res://tests/support/suite.gd"
## `core/save` (`SaveMeta`, meta progression MP1): a save's `[meta]` section. A new save's meta is
## empty; a save from before MP1 reads with its flags and stats and an empty meta (answer 8: no
## grant); ids the registry may no longer have are kept; changes add, never overwrite. The fully
## unlocked save (MP4b, answer 29): `MetaContent` is told by its methods, `SaveMeta.everything` owns
## every one of a registry (a later kind too, with no list), and on the game's content it leaves
## nothing locked.
const RegistryScript := preload("res://core/registry/registry.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const SLOTS: String = "user://test_save_meta_slot_"
const SAVE_PATH: String = "user://test_save_meta.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func test_a_new_saves_meta_is_empty() -> void:
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.is_empty(), "nothing kept")
	check_equal([meta.version, meta.runedust, meta.ranks().size()], [0, 0, 0], "no version, no dust, no ranks")
	for kind: StringName in SaveMeta.SETS:
		check_equal(meta.ids(kind), [] as Array[StringName], "no %s" % kind)


func test_a_save_from_before_the_meta_reads_as_new_with_its_flags_and_stats() -> void:
	var old: ConfigFile = ConfigFile.new()
	old.set_value(SaveFile.SECTION, "world_lower_vaults", true)
	old.set_value(SaveFile.STATS_SECTION, SaveFile.RUNS, 7)
	old.set_value(SaveFile.STATS_SECTION, SaveFile.WINS, 2)
	check_equal(old.save(SAVE_PATH), OK, "the old save is written")
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.has_flag(&"world_lower_vaults"), "its flag kept")
	check_equal([save.runs(), save.wins()], [7, 2], "its stats kept")
	var meta: SaveMeta = save.meta()
	check(meta.is_empty(), "no grant")
	check_equal(meta.version, 0, "no meta version")


func test_each_change_is_kept_and_read_back() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_runedust(40), "dust written")
	check(save.raise_meta_rank(&"full_purse", 2), "a rank written")
	for kind: StringName in SaveMeta.SETS:
		check(save.add_meta_id(kind, StringName("%s_one" % kind)), "%s written" % kind)
	check(not save.is_new(), "the meta makes it old")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check_equal(meta.version, SaveMeta.VERSION, "this version written")
	check_equal(meta.runedust, 40, "the dust")
	check_equal(meta.rank_of(&"full_purse"), 2, "the rank")
	check_equal(meta.rank_of(&"never_built"), 0, "an entry never built")
	for kind: StringName in SaveMeta.SETS:
		var id: StringName = StringName("%s_one" % kind)
		check(meta.has(kind, id), "%s read back" % kind)
		check_equal(meta.ids(kind), [id] as Array[StringName], "only that in %s" % kind)


func test_changes_add_and_never_overwrite() -> void:
	var hub: SaveFile = SaveFile.new(SAVE_PATH)
	var codex: SaveFile = SaveFile.new(SAVE_PATH)
	hub.add_runedust(50)
	codex.add_runedust(10)
	hub.add_runedust(-25)
	hub.add_meta_id(SaveMeta.DEEDS, &"first_win")
	codex.add_meta_id(SaveMeta.DEEDS, &"no_hit_boss")
	codex.add_meta_id(SaveMeta.DEEDS, &"first_win")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check_equal(meta.runedust, 35, "each change added to the other's")
	check_equal(meta.ids(SaveMeta.DEEDS), [&"first_win", &"no_hit_boss"] as Array[StringName], "both deeds, each once")


func test_two_writers_never_lower_a_rank() -> void:
	var first: SaveFile = SaveFile.new(SAVE_PATH)
	var second: SaveFile = SaveFile.new(SAVE_PATH)
	first.raise_meta_rank(&"full_purse", 2)
	second.raise_meta_rank(&"full_purse", 1)
	second.raise_meta_rank(&"tome_health", 1)
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check_equal(meta.rank_of(&"full_purse"), 2, "the lower rank, written last, leaves the higher")
	check_equal(meta.rank_of(&"tome_health"), 1, "and the other writer's entry is kept")


func test_an_id_added_keeps_entries_of_a_later_shape() -> void:
	var later: ConfigFile = ConfigFile.new()
	later.set_value(SaveMeta.SECTION, String(SaveMeta.MILESTONES), ["reactions_5", {"page": "foes", "at": 10}])
	check_equal(later.save(SAVE_PATH), OK, "the later save is written")
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.MILESTONES, &"foes_5"), "an id added")
	check_equal(save.meta().ids(SaveMeta.MILESTONES), [&"reactions_5", &"foes_5"] as Array[StringName], "the ids this version knows")
	var back: ConfigFile = ConfigFile.new()
	back.load(SAVE_PATH)
	check_equal((back.get_value(SaveMeta.SECTION, String(SaveMeta.MILESTONES)) as Array).size(), 3, "the entry it does not know is kept")


func test_runedust_never_goes_below_zero() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	save.add_runedust(5)
	save.add_runedust(-20)
	check_equal(save.meta().runedust, 0, "a payment beyond the balance stops at 0")


func test_a_rank_is_never_lowered() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	save.raise_meta_rank(&"tome_health", 3)
	save.raise_meta_rank(&"tome_health", 1)
	check_equal(save.meta().rank_of(&"tome_health"), 3, "a late or repeated change leaves the higher rank")
	check(not save.raise_meta_rank(&"tome_health", 0), "rank 0 is not a change")
	check(not save.raise_meta_rank(&"", 1), "an empty id is not a change")


func test_an_unknown_kind_or_empty_id_changes_nothing() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(not save.add_meta_id(&"not_a_set", &"x"), "an unknown set is refused")
	check(not save.add_meta_id(SaveMeta.FOLK, &""), "an empty id is refused")
	check(save.meta().is_empty(), "nothing kept")
	check(not FileAccess.file_exists(SAVE_PATH), "nothing written")


func test_unknown_ids_are_kept() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	save.add_meta_id(SaveMeta.BLUEPRINTS, &"a_card_since_deleted")
	save.raise_meta_rank(&"an_entry_since_removed", 1)
	save.add_meta_id(SaveMeta.BLUEPRINTS, &"fire")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"a_card_since_deleted"), "an id the registry no longer has is kept")
	check_equal(meta.rank_of(&"an_entry_since_removed"), 1, "a removed entry's rank is kept")
	check(meta.has(SaveMeta.BLUEPRINTS, &"fire"), "and the rest beside it")


func test_a_save_with_the_removed_quick_hand_loads_and_ignores_it() -> void:
	# The Quick Hand modifier card was removed (the owner, 2026-12-21: "Remove it"; Faster Casting
	# covers it). A save that found its blueprint, ranked it or saw it in the codex still loads: the save
	# keeps the id, and a run's meta, read against the registry, knows nothing of it.
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	check(registry.get_resource(&"spells", &"quick_hand") == null, "the registry has no Quick Hand")
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"quick_hand"), "its blueprint written")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"quick_hand"), "seen")
	check(save.raise_meta_rank(&"quick_hand", 2), "ranked")
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"faster_casting"), "a card that stays beside it")
	check(save.raise_meta_rank(&"faster_casting", 1), "and its rank")
	var read: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(read.has(SaveMeta.BLUEPRINTS, &"quick_hand"), "the save keeps the id")
	var run := RunMeta.new()
	for id: StringName in read.ranks():
		run.set_rank(id, mini(read.rank_of(id), RunMeta.MAX_RANK))
	for kind: StringName in SaveMeta.SETS:
		if RunMeta.SETS.has(kind):
			for id: StringName in read.ids(kind):
				run.add(kind, id)
	var known: RunMeta = run.known_in(RunMeta.index_of(registry))
	check_equal(known.rank_of(&"quick_hand"), 0, "a run knows no rank of it")
	check(not known.has(RunMeta.BLUEPRINTS, &"quick_hand"), "nor its blueprint")
	check_equal(known.rank_of(&"faster_casting"), 1, "the card beside it kept")
	check(ContentPool.of(registry, known) != null, "a run's pool made from it (it rolls only the registry's cards)")


func test_a_later_version_is_not_lowered_and_its_keys_kept() -> void:
	var later: ConfigFile = ConfigFile.new()
	later.set_value(SaveMeta.SECTION, SaveMeta.VERSION_KEY, SaveMeta.VERSION + 1)
	later.set_value(SaveMeta.SECTION, "a_later_key", 9)
	check_equal(later.save(SAVE_PATH), OK, "the later save is written")
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	save.add_runedust(3)
	check_equal(save.meta().version, SaveMeta.VERSION + 1, "the later version kept")
	var back: ConfigFile = ConfigFile.new()
	back.load(SAVE_PATH)
	check_equal(back.get_value(SaveMeta.SECTION, "a_later_key", 0), 9, "a key this version does not know is kept")


func test_values_of_the_wrong_type_read_as_nothing() -> void:
	var broken: ConfigFile = ConfigFile.new()
	broken.set_value(SaveMeta.SECTION, SaveMeta.RUNEDUST, "lots")
	broken.set_value(SaveMeta.SECTION, SaveMeta.RANKS, [1, 2])
	broken.set_value(SaveMeta.SECTION, String(SaveMeta.DEEDS), 5)
	broken.set_value(SaveMeta.SECTION, String(SaveMeta.FOLK), ["scribe", 4, "", "scribe"])
	check_equal(broken.save(SAVE_PATH), OK, "the broken save is written")
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	var meta: SaveMeta = save.meta()
	check_equal([meta.runedust, meta.ranks().size()], [0, 0], "no dust, no ranks")
	check_equal(meta.ids(SaveMeta.DEEDS), [] as Array[StringName], "no deeds")
	check_equal(meta.ids(SaveMeta.FOLK), [&"scribe"] as Array[StringName], "the one good id, once")
	check(save.add_runedust(4) and save.raise_meta_rank(&"full_purse", 1), "a change over a broken value")
	var again: SaveMeta = save.meta()
	check_equal([again.runedust, again.rank_of(&"full_purse")], [4, 1], "starts from nothing")


## A content type of a later step (a folk, say): meta content by having `MetaContent`'s three
## methods, and nothing else (`SaveMeta.everything` names no type).
class LaterKind extends Resource:
	var id: StringName = &""

	func meta_id() -> StringName:
		return id

	func top_rank() -> int:
		return 0

	func meta_sets() -> Array[StringName]:
		return [SaveMeta.FOLK]


## A registry of the test's own: folders of fixtures (`get_folders`, `get_all`, `get_resource`,
## `get_ids`), as `SaveMeta.everything` and `ContentPool.of` read one.
class Fixtures extends RefCounted:
	var folders: Dictionary = {}

	func get_folders() -> Array[StringName]:
		var out: Array[StringName] = []
		out.assign(folders.keys())
		return out

	func get_all(folder: StringName) -> Array[Resource]:
		var out: Array[Resource] = []
		out.assign(folders.get(folder, []))
		return out

	func get_ids(folder: StringName) -> Array[StringName]:
		var out: Array[StringName] = []
		for res: Resource in get_all(folder):
			out.append(StringName(str(res.get(&"id"))))
		return out

	func get_resource(folder: StringName, id: StringName) -> Resource:
		for res: Resource in get_all(folder):
			if StringName(str(res.get(&"id"))) == id:
				return res
		return null



func _entry(id: StringName, ranks: int) -> MetaEntry:
	var entry := MetaEntry.new()
	entry.id = id
	entry.ranks = ranks
	return entry


func _deed(id: StringName) -> DeedRule:
	var deed := DeedRule.new()
	deed.id = id
	return deed


func _relic(id: StringName, locked: bool) -> RelicBase:
	var relic := RelicBase.new()
	relic.id = id
	relic.blueprint = BlueprintRule.new() if locked else null
	return relic


func _fixtures() -> Fixtures:
	var fixtures := Fixtures.new()
	fixtures.folders[&"meta"] = [_entry(&"full_purse", 3), _entry(&"tome_health", 1), _deed(&"first_win")]
	fixtures.folders[ItemKinds.content_of(ItemKinds.RELIC)[0]] = [_relic(&"locked_relic", true), _relic(&"core_relic", false)]
	var later := LaterKind.new()
	later.id = &"scribe"
	fixtures.folders[&"folk"] = [later]
	fixtures.folders[&"props"] = [Resource.new()]
	return fixtures


func test_what_is_meta_content_is_told_by_its_methods() -> void:
	check(MetaContent.is_one(_entry(&"full_purse", 3)), "an entry")
	check(MetaContent.is_one(_deed(&"first_win")), "a deed")
	check(MetaContent.is_one(_relic(&"locked_relic", true)), "an item with a blueprint rule")
	check(not MetaContent.is_one(_relic(&"core_relic", false)), "not an item of the core set")
	check(not MetaContent.is_one(Resource.new()), "not any other resource")
	check(not MetaContent.is_one(null), "not nothing")
	check_equal([MetaContent.top_rank_of(_entry(&"a", 3)), MetaContent.top_rank_of(_deed(&"b")), MetaContent.top_rank_of(_relic(&"c", true))], [3, 0, 1], "built to its last rank, not built, built once")
	check_equal(MetaContent.sets_of(_deed(&"b")), [SaveMeta.DEEDS] as Array[StringName], "a deed is done")
	check_equal(MetaContent.sets_of(_relic(&"c", true)), [SaveMeta.BLUEPRINTS] as Array[StringName], "a blueprint is found")


func test_everything_owns_every_meta_content_and_nothing_else() -> void:
	var meta: SaveMeta = SaveMeta.everything(_fixtures())
	check_equal(meta.runedust, SaveMeta.UNLOCKED_RUNEDUST, "999 Runedust")
	check_equal(meta.ranks(), {&"full_purse": 3, &"tome_health": 1, &"locked_relic": 1} as Dictionary[StringName, int], "every entry at its top rank, every blueprint built")
	check_equal(meta.ids(SaveMeta.DEEDS), [&"first_win"] as Array[StringName], "every deed done")
	check_equal(meta.ids(SaveMeta.BLUEPRINTS), [&"locked_relic"] as Array[StringName], "every blueprint found")
	check_equal(meta.ids(SaveMeta.FOLK), [&"scribe"] as Array[StringName], "a later kind, by being `MetaContent`")
	check(meta.rank_of(&"core_relic") == 0, "the core set is no meta")
	var none: SaveMeta = SaveMeta.everything(null)
	check_equal([none.runedust, none.ranks().size()], [SaveMeta.UNLOCKED_RUNEDUST, 0], "no registry: only the dust")


func test_added_to_a_used_save_it_adds_and_never_lowers() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	save.add_runedust(10)
	save.raise_meta_rank(&"full_purse", 5)
	save.add_meta_id(SaveMeta.DEEDS, &"other_deed")
	check(save.add_meta(SaveMeta.everything(_fixtures())), "written")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check_equal(meta.runedust, 10 + SaveMeta.UNLOCKED_RUNEDUST, "the dust added")
	check_equal(meta.rank_of(&"full_purse"), 5, "a higher rank kept")
	check_equal(meta.ids(SaveMeta.DEEDS), [&"other_deed", &"first_win"] as Array[StringName], "the deeds added to")


func test_an_unlocked_slot_is_a_new_save_with_everything_and_the_intro_seen() -> void:
	var slots := SaveSlots.new(SLOTS)
	var old: SaveFile = slots.create(0)
	old.record_run("The Crypt", 3, false)
	old.add_runedust(40)
	var made: SaveFile = slots.create_unlocked(0, _fixtures())
	check(made != null, "written")
	var save: SaveFile = slots.open(0)
	check_equal([save.runs(), save.meta().runedust], [0, SaveMeta.UNLOCKED_RUNEDUST], "the old save overwritten, not added to")
	check(save.has_flag(SaveSlots.INTRO_SEEN), "the intro seen")
	check_equal(SaveSlots.INTRO_SEEN, FlowScript.INTRO_SEEN, "the intro's flag is Flow's own")
	check(slots.summary(0).unlocked, "its card says it is unlocked")
	check(not slots.summary(1).unlocked, "an empty slot's does not")
	check(slots.create_unlocked(SaveSlots.NONE, _fixtures()) == null, "no slot, no save")
	check(slots.create_unlocked(2, null) == null and not slots.is_used(2), "no registry: no save of nothing")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)


## The game's content (answer 29): a fully unlocked save leaves nothing of the registry locked. Read
## as a run reads it (`Run.meta_now`'s way), its pool is whole, every entry is at its top rank, every
## deed done, and every set a content type names is one a save keeps and a run carries. A locked relic
## is added, as no card or item has a blueprint rule yet.
func test_a_fully_unlocked_save_leaves_nothing_of_the_registry_locked() -> void:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	check(registry.add(ItemKinds.content_of(ItemKinds.RELIC)[0], _relic(&"test_locked_relic", true)), "a locked relic added")
	var kept: SaveMeta = SaveMeta.everything(registry)
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta(kept), "written")
	var read: SaveMeta = save.meta()
	var run := RunMeta.new()
	for id: StringName in read.ranks():
		run.set_rank(id, mini(read.rank_of(id), RunMeta.MAX_RANK))
	for kind: StringName in SaveMeta.SETS:
		if RunMeta.SETS.has(kind):
			for id: StringName in read.ids(kind):
				run.add(kind, id)
	var pool: ContentPool = ContentPool.of(registry, run.known_in(RunMeta.index_of(registry)))
	check(pool.is_whole(), "no card, relic or sigil left locked")
	check(pool.allows(ItemKinds.RELIC, &"test_locked_relic"), "the locked relic unlocked")
	var seen: int = 0
	for folder: StringName in registry.get_folders():
		for content: Resource in registry.get_all(folder):
			if not MetaContent.is_one(content):
				continue
			seen += 1
			var id: StringName = MetaContent.id_of(content)
			check_equal(read.rank_of(id), MetaContent.top_rank_of(content), "'%s' at its top rank" % id)
			for kind: StringName in MetaContent.sets_of(content):
				check(SaveMeta.SETS.has(kind) and RunMeta.SETS.has(kind), "'%s' names the set '%s', which a save keeps and a run carries" % [id, kind])
				check(read.has(kind, id), "'%s' is in %s" % [id, kind])
	check(seen >= 2, "the meta content was walked (%d)" % seen)
	check_equal(read.runedust, SaveMeta.UNLOCKED_RUNEDUST, "and 999 Runedust")


func test_a_renamed_id_reads_as_its_new_name() -> void:
	# The Decoy carrier card became the Totem modifier (the owner, 2026-12-17): a save that found its
	# blueprint, ranked it or saw it holds the Totem's.
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"decoy"), "the old id written")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"decoy"), "and seen")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"totem"), "the new one seen too")
	check(save.raise_meta_rank(&"decoy", 1), "a rank under the old id")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"totem") and not meta.has(SaveMeta.BLUEPRINTS, &"decoy"), "its blueprint is the Totem's")
	check_equal(meta.ids(SaveMeta.CODEX_SEEN), [&"totem"] as Array[StringName], "seen once, as the Totem")
	check_equal(meta.rank_of(&"totem"), 1, "its rank is the Totem's")


func test_an_old_save_with_the_slam_reads_it_as_the_hammer() -> void:
	# The Slam carrier card was renamed the Hammer (the owner, 2026-12-18): a save that found its
	# blueprint, ranked it or saw it in the codex holds the Hammer's.
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"slam"), "the Slam's blueprint written")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"slam"), "and seen")
	check(save.raise_meta_rank(&"slam", 2), "a rank under the old id")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"hammer") and not meta.has(SaveMeta.BLUEPRINTS, &"slam"), "its blueprint is the Hammer's")
	check_equal(meta.ids(SaveMeta.CODEX_SEEN), [&"hammer"] as Array[StringName], "seen as the Hammer")
	check_equal(meta.rank_of(&"hammer"), 2, "its rank is the Hammer's")
	check_equal(meta.rank_of(&"slam"), 0, "the old id holds none")


func test_a_removed_carrier_card_reads_as_the_card_it_was_made_of() -> void:
	# The Shard and Scattershot carrier cards were taken out (the owner, 2026-12-17): a save that held
	# them holds the Bolt's and the Spray's, and still loads.
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"scattershot"), "the Scattershot's blueprint written")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"shard"), "the Shard seen")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"scattershot"), "the Scattershot seen")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"spray"), "the Spray seen too")
	check(save.raise_meta_rank(&"shard", 2), "a rank under the Shard")
	check(save.raise_meta_rank(&"scattershot", 1), "and under the Scattershot")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"spray") and not meta.has(SaveMeta.BLUEPRINTS, &"scattershot"), "its blueprint is the Spray's")
	check_equal(meta.ids(SaveMeta.CODEX_SEEN), [&"bolt", &"spray"] as Array[StringName], "each seen once, under the card it was made of")
	check_equal(meta.rank_of(&"bolt"), 2, "the Shard's rank is the Bolt's")
	check_equal(meta.rank_of(&"spray"), 1, "the Scattershot's the Spray's")
	check_equal(meta.rank_of(&"shard") + meta.rank_of(&"scattershot"), 0, "the old ids hold none")


func test_the_swing_reads_as_the_katana() -> void:
	# The Swing card became the Katana (the owner, 2026-12-18: "Rename swing into katana"): a save
	# that found its blueprint, ranked it or saw it holds the Katana's.
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.add_meta_id(SaveMeta.BLUEPRINTS, &"swing"), "the old id written")
	check(save.add_meta_id(SaveMeta.CODEX_SEEN, &"swing"), "and seen")
	check(save.raise_meta_rank(&"swing", 2), "a rank under the old id")
	var meta: SaveMeta = SaveFile.new(SAVE_PATH).meta()
	check(meta.has(SaveMeta.BLUEPRINTS, &"katana") and not meta.has(SaveMeta.BLUEPRINTS, &"swing"), "its blueprint is the Katana's")
	check_equal(meta.ids(SaveMeta.CODEX_SEEN), [&"katana"] as Array[StringName], "seen as the Katana")
	check_equal(meta.rank_of(&"katana"), 2, "its rank is the Katana's")
