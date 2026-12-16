extends "res://tests/support/suite.gd"
## `core/save` (`SaveMeta`, meta progression MP1): a save's `[meta]` section. A new save's meta is
## empty; a save from before MP1 reads with its flags and stats and an empty meta (answer 8: no
## grant); ids the registry may no longer have are kept; changes add, never overwrite.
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
