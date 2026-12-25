extends "res://tests/support/suite.gd"
## The registry's scan is quick (#972: on the web it took 1.4 to 1.8 s of the boot, before the menu,
## most of it the rooms, each `.tres` loading its whole scene with its art). A scan now lists the
## files and loads none; a folder loads when it is first asked for, or a few milliseconds a frame
## once the game runs (core/registry/registry.gd). A fresh registry's scan of the game's content is
## within `USUAL` times `SLACK` interpreted-GDScript references (tests/support/wall_clock.gd).
## Loading every folder at the scan, as before, measures 8 to 11 here (printed too), so it
## fails, though a test's game has every resource in the cache already: on the boot's first load the
## old scan cost far more.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# unit-test-alone
const WallClock := preload("res://tests/support/wall_clock.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## A scan in GDScript references, and the slack; and a scan that loads every folder, as before,
## measured 8.1 to 11.1. The usual is CI's runners' (the daily build's), where the scan, the file system's
## work more than the interpreter's, costs about 1.7 times what it does on a quiet 4-core container:
## the old scan, which walked the content twice and opened each directory twice a walk, measured 6.4
## to 6.6 there and 3.6 to 4.0 here (2026-11-28), at the budget's edge. The one walk measures
## 2.3 to 2.4 here, so about 4.0 there.
const USUAL: float = 4.0
const SLACK: float = 1.5
const RUNS: int = 3
## How many scans loading every folder must cost at least, for this test to tell the two apart.
const POWER: float = 1.5


func _scan() -> void:
	var fresh: Node = RegistryScript.new()
	fresh.scan()
	fresh.free()


func _scan_and_load_all() -> void:
	var fresh: Node = RegistryScript.new()
	fresh.scan()
	fresh.get_folders()
	fresh.free()


func test_a_scan_loads_nothing_and_is_quick() -> void:
	var timed: WallClock.Timed = WallClock.against(_scan, WallClock.gdscript_reference, RUNS)
	var all: WallClock.Timed = WallClock.against(_scan_and_load_all, WallClock.gdscript_reference, RUNS)
	print("BENCH: the registry's scan: %.1f GDScript references (%d us; a reference %d us); loading every folder too: %.1f" % [timed.multiple, timed.work_usec, timed.reference_usec, all.multiple])
	check(timed.multiple <= USUAL * SLACK, "a scan took %.1f GDScript references, within %.1f" % [timed.multiple, USUAL * SLACK])
	# The test's own power, against the scan measured on the same runner just before: loading every
	# folder costs 2 to 4 times a scan (8 to 11 against 2.3 to 2.4 here, 5.8 against 1.9 on a fast
	# runner, 5.7 against 2.9 on a busy one, where the scan's file system work grows the most), so a
	# scan that went back to loading them would exceed POWER times this one. Against the
	# fixed budget it failed on a quick runner (5.8 within 6.0) though nothing had regressed.
	check(all.multiple > timed.multiple * POWER, "loading every folder at the scan, as before, costs more than %.1f scans (%.1f against %.1f)" % [POWER, all.multiple, timed.multiple])


func test_a_scan_of_the_game_loads_no_folder() -> void:
	var fresh: Node = own(RegistryScript.new()) as Node
	fresh.scan()
	check(fresh._resources.is_empty(), "a scan registers no folder")
	check(fresh._unloaded.has(&"rooms") and fresh._unloaded.has(&"spells"), "it lists the game's folders, the rooms and spells among them")


func test_the_one_walk_lists_what_the_two_walks_did() -> void:
	var fresh: Node = own(RegistryScript.new()) as Node
	fresh.scan()
	var sounds: PackedStringArray = PackedStringArray()
	RegistryScript._collect_sounds(RegistryScript.DEFAULT_CONTENT_ROOT, RegistryScript.SOUND_EXTENSIONS, false, sounds)
	sounds.sort()
	var walked: PackedStringArray = PackedStringArray()
	for folder: StringName in fresh._order:
		var tres: PackedStringArray = PackedStringArray()
		var seek: bool = String(folder) != RegistryScript.VARIANTS_FOLDER
		RegistryScript._walk_content(RegistryScript.DEFAULT_CONTENT_ROOT.path_join(String(folder)), RegistryScript.SOUND_EXTENSIONS, true, seek, seek and String(folder) == RegistryScript.SOUNDS_FOLDER, tres, walked)
		var before: PackedStringArray = RegistryScript._find_files(RegistryScript.DEFAULT_CONTENT_ROOT.path_join(String(folder)), PackedStringArray(["tres"]), RegistryScript.SOUNDS_FOLDER)
		check(fresh._unloaded[folder] == before, "the scan lists %s's .tres files as `_find_files` does" % folder)
	walked.sort()
	check(not sounds.is_empty() and walked == sounds, "the walk finds the content's sound files as `_collect_sounds` does (%d, %d)" % [walked.size(), sounds.size()])


## A small tree with each case the walk tells apart, made empty under user://, and what it lists.
const WALK_ROOT: String = "user://registry_walk_test"
const WALK_FILES: Array[String] = ["spells/a.tres", "spells/.hidden.tres", "spells/b/c.tres.remap", "spells/b/sounds/zap.ogg", "spells/b/sounds/zap_set.tres", "spells/b/sounds/zap_set/variants/1.ogg", "spells/variants/d.tres", "spells/variants/sounds/no.ogg", "spells/e.ogg", "variants/f.tres", "variants/sounds/no.ogg", "sounds/g.tres", "sounds/hum.ogg"]


func test_the_walk_tells_sounds_and_variants_apart() -> void:
	for file_name: String in WALK_FILES:
		DirAccess.make_dir_recursive_absolute(WALK_ROOT.path_join(file_name.get_base_dir()))
		FileAccess.open(WALK_ROOT.path_join(file_name), FileAccess.WRITE).close()
	var fresh: Node = own(RegistryScript.new()) as Node
	fresh.scan(WALK_ROOT, WALK_ROOT + "/missing")
	check(fresh._unloaded[&"spells"] == PackedStringArray([WALK_ROOT + "/spells/a.tres", WALK_ROOT + "/spells/b/c.tres", WALK_ROOT + "/spells/variants/d.tres"]), "a folder lists its .tres files but those in sounds/ (%s)" % [fresh._unloaded[&"spells"]])
	check(fresh._unloaded[&"variants"] == PackedStringArray([WALK_ROOT + "/variants/f.tres"]), "a top-level variants/ folder lists its .tres files")
	check(fresh._unloaded[&"sounds"] == PackedStringArray([WALK_ROOT + "/sounds/g.tres"]), "a top-level sounds/ folder lists its own .tres files")
	check(fresh.sound_ids() == ([&"g", &"hum", &"zap", &"zap_set"] as Array[StringName]), "sounds are found in sounds/ folders only, never below variants/ (%s)" % [fresh.sound_ids()])
	for file_name: String in WALK_FILES:
		DirAccess.remove_absolute(WALK_ROOT.path_join(file_name))
