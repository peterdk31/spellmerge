extends SceneTree
## The host of the unit test suites (tests/support/suite.gd): runs the suite files its user
## arguments name, one after another in this one process, and quits 1 if any failed.
##
##   godot --headless --path . --script res://tests/support/run.gd -- res://tests/a/test_x.gd res://tests/b/test_y.gd
##
## A Godot start compiles the whole game (the autoloads reach nearly every script: seconds), so the
## runner (ci/build/unit_tests.sh) hands one process several small files. Each file still starts on
## a fresh game, as in a process of its own: before every file but the first, what the last one left
## is cleared (the root's children that are not autoloads, the tree's pause and current scene, the
## input map, the time scale) and every autoload is made again (`FreshGame.restart`). Static members
## (caches) stay, as they do between the tests of one file.
##
## Each file is framed in the log, so the runner can give every file its own log and result:
##   SUITE START: res://tests/a/test_x.gd
##   ... the suite's TEST TIME, TEST OK or TEST FAILED lines, and whatever it printed ...
##   SUITE END: res://tests/a/test_x.gd PASS 1234 ms
## A user argument `--shard=K/N` goes to every suite (tests/support/suite.gd, "shards").
## `--detached` (or the environment's `SPELLMERGE_VIEWS_DETACHED=1`) plays every file's game with its
## views detached (tests/support/detached_views.gd, perf plan T4-11h). `--sim-thread` (the game's own
## argument, `SimThreadSetting`; or the environment's `SPELLMERGE_SIM_THREAD=1`, for tools/ptest.sh)
## plays every file's game in the Tick's threaded mode (perf plan T4-11j: its steps on the tick's own
## thread beside the drawn frames, the views detached). The host ends the game's thread before it
## takes a file's game down and before it quits (`Tick.end_thread`: the engine and `FreshGame`
## free the last node first, and the areas after the Tick would go while its steps run).
##
## **Its own user://:** the runner gives every process a data folder of its own (`XDG_DATA_HOME`),
## and what a file saved is cleared before the next (`_clear_user_data`). Godot takes only an
## absolute `XDG_DATA_HOME` (as the XDG rules say): a relative one is passed over for
## `~/.local/share`, so every process at once shares one user:// and one process's clearing deletes
## another's files mid-test (a save written, then gone: test_intro's "the save remembers it", and
## test_net_play's replays, failing only among the others; found 2026-11-19). A host whose user://
## is not under its `XDG_DATA_HOME` (`user_dir_shared`) fails the run at once, before any file and
## before clearing anything, so it never deletes what another process is using and the runner's
## mistake is seen (the owner, 2026-11-19: "a shared user:// should be an error, not a warning").
##
## **Kept members checked:** with the native module loaded, every file runs with the kernels' kept
## members checked at each use (`ShotKernel.set_bind_checked`, native/README.md, "Kept members"): a
## member a kernel kept between its calls that no longer reads as the object's own (an array assigned
## anew without the object's stamp turned) is read again and counted, and a file that counted any
## fails, whatever its tests said.
##
## **Script errors fail:** a script error ends the test it is in and the run goes on, so a file that
## logged any fails too (tests/support/script_errors.gd): its checks may never have been made.

const FreshGame := preload("res://tests/support/fresh_game.gd")
const DetachedViews := preload("res://tests/support/detached_views.gd")
const SuiteScript := preload("res://tests/support/suite.gd")
const NativeScript := preload("res://core/native/native.gd")
const ScriptErrors := preload("res://tests/support/script_errors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## The environment's word for the threaded mode in every file (see the top).
const SIM_THREAD_ENVIRONMENT: String = "SPELLMERGE_SIM_THREAD"
const START: String = "SUITE START: "
const END: String = "SUITE END: "


func _initialize() -> void:
	# Before the autoloads enter the tree (the root joins it after this returns): the game's Tick takes
	# the machine's setting as it enters.
	# The game's own default is threaded (the owner, 2026-12-14); the unit host plays on one thread
	# unless asked (the argument, or the environment), so a file's game is the same on every machine
	# and the threaded suite is a run of its own (tools/ptest.sh with SPELLMERGE_SIM_THREAD=1).
	SimThreadSetting.take(SimThreadSetting.chosen(OS.get_cmdline_user_args(), OS.get_environment(SIM_THREAD_ENVIRONMENT) == "1"))
	# The Registry's checks of the content (1.5 s) only warn, and a test runs each of them on the
	# game's own content (test_validators, test_lore, which says what only warns, test_runs, test_item_kinds,
	# test_meta_content), so no process here says them again.
	RegistryScript._content_checked = true
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	if SimThreadSetting.at_start():
		print("run.gd: the game's Tick runs threaded in every file (SimThreadSetting, perf plan T4-11j)")
	var files: PackedStringArray = PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with(".gd"):
			files.append(arg if arg.begins_with("res://") else "res://" + arg)
	if files.is_empty():
		printerr("run.gd: name the suite files to run (-- res://tests/<area>/test_<name>.gd ...)")
		quit(2)
		return
	var autoloads: Array[String] = _autoload_names()
	if DetachedViews.asked(OS.get_cmdline_user_args(), OS.get_environment(DetachedViews.ENVIRONMENT)):
		DetachedViews.on = true
		print("run.gd: the game's views are detached in every file (tests/support/detached_views.gd)")
		DetachedViews.apply(root)
	if user_dir_shared(OS.get_environment("XDG_DATA_HOME"), OS.get_user_data_dir()):
		printerr("ERROR: run.gd: user:// (%s) is not under XDG_DATA_HOME (%s; Godot takes it only when absolute): it is shared with every other process, which delete each other's files. Give each process an absolute data folder of its own; no suite runs." % [OS.get_user_data_dir(), OS.get_environment("XDG_DATA_HOME")])
		quit(2)
		return
	var failed: int = 0
	for at in files.size():
		if at > 0:
			await _fresh_game(autoloads)
		print(START + files[at])
		var started: int = Time.get_ticks_msec()
		var passed: bool = await _run_file(files[at])
		if not passed:
			failed += 1
		print("%s%s %s %d ms" % [END, files[at], "PASS" if passed else "FAIL", Time.get_ticks_msec() - started])
	_end_tick_thread()
	quit(1 if failed > 0 else 0)


## The game's Tick's thread ended (its steps in hand waited for), before the game is taken down.
func _end_tick_thread() -> void:
	var tick: Node = root.get_node_or_null(^"Tick")
	if tick != null and tick.has_method(&"end_thread"):
		tick.call(&"end_thread")


## Runs the suite in `path`; whether every test passed.
func _run_file(path: String) -> bool:
	var script: Script = load(path) as Script
	if script == null or not script.can_instantiate():
		printerr("TEST FAILED: %s did not load (its error is above)" % path)
		return false
	if not _is_suite(script):
		printerr("TEST FAILED: %s is not a suite (it must extend res://tests/support/suite.gd)" % path)
		return false
	var kernel: Object = NativeScript.shot_kernel() if NativeScript.loaded() else null
	if kernel != null and not kernel.has_method(&"set_bind_checked"):
		kernel = null
	if kernel != null:
		kernel.call(&"set_bind_checked", true)
	var errors: ScriptErrors = ScriptErrors.new()
	OS.add_logger(errors)
	var suite: SuiteScript = script.new() as SuiteScript
	var failures: Array[String] = await suite.run_in(self)
	suite.free()
	OS.remove_logger(errors)
	for said: String in errors.take():
		failures.append(said)
		printerr("TEST FAILED: %s: a script error, so what comes after it never ran: %s" % [path, said])
	if kernel != null:
		var misses: int = kernel.call(&"bind_misses")
		kernel.call(&"set_bind_checked", false)
		if misses > 0:
			printerr("TEST FAILED: %s: a kernel read %d kept members that were not the object's own any more (an array assigned anew with no stamp turned; native/README.md, \"Kept members\")" % [path, misses])
			return false
	return failures.is_empty()


static func _is_suite(script: Script) -> bool:
	var base: Script = script
	while base != null:
		if base == SuiteScript:
			return true
		base = base.get_base_script()
	return false


## What a file left is cleared and every autoload made again, so the next file starts as in a
## process of its own.
func _fresh_game(autoloads: Array[String]) -> void:
	_end_tick_thread()
	paused = false
	current_scene = null
	for child: Node in root.get_children():
		if not autoloads.has(String(child.name)):
			root.remove_child(child)
			child.free()
	Engine.time_scale = 1.0
	InputMap.load_from_project_settings()
	_clear_user_data("user://")
	FreshGame.restart(root)
	# As at a start: the autoloads' deferred calls run before the first test.
	await process_frame


## True when the data folder `xdg_data_home` (the environment's `XDG_DATA_HOME`; empty: none asked)
## was asked for and the user dir `user_dir` (`OS.get_user_data_dir()`) is not in it: Godot passed it
## over (a relative path), and user:// is the one every process shares.
static func user_dir_shared(xdg_data_home: String, user_dir: String) -> bool:
	if xdg_data_home == "":
		return false
	var home: String = xdg_data_home.simplify_path()
	return not (user_dir.simplify_path() + "/").begins_with(home.trim_suffix("/") + "/")


## Every file and folder under `folder` of user:// (what an earlier file saved: settings, replays),
## but Godot's own logs.
static func _clear_user_data(folder: String) -> void:
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return
	for name: String in dir.get_directories():
		if folder == "user://" and name == "logs":
			continue
		_clear_user_data(folder.path_join(name))
		dir.remove(name)
	for name: String in dir.get_files():
		dir.remove(name)


static func _autoload_names() -> Array[String]:
	var names: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var key: String = info["name"]
		if key.begins_with("autoload/"):
			names.append(key.trim_prefix("autoload/"))
	return names
