class_name SimThreadSetting
extends RefCounted
## The "Simulation thread (experimental)" setting (perf plan T4-11j, docs/milestones/perf-t4-11.md;
## the owner's decisions of 2026-12-02, Q2 and Q5): whether this machine runs the tick's steps on a
## thread of their own while the main thread draws (the Tick's threaded mode, core/sim/tick.gd and
## core/sim/README.md, "The tick's thread"). On by default since the owner's word of 2026-12-14
## ("turn the simulation thread on by default if it helps": the web's frame 12% less, its p95 22%;
## the desktop's 4p fight 32% less); `--sim-thread=off` and the menu's line turn it off. A setting of this machine alone, as `native_threads` is: never a
## `SessionRules` field, never in the simulation (no hash, no `InputFrame`): it changes when the
## steps run, never what they compute, and two machines of one online game may differ.
##
## **Three ways to set it**, read once a process, as the game starts (`at_start`): the command-line
## argument (ARGUMENT, `--sim-thread` or `--sim-thread=on`, and `--sim-thread=off`; it wins over the
## save), the settings file (`SettingsFile`, `user://settings.cfg`, KEY) and the pause menu's line, which writes the
## file (hud/menus/pause/pause_menu.gd, Performance). So the mode never changes in a run: the menu's
## line takes hold at the next start, and says so.
##
## **The desktop and the web** (`shown`: any build with threads; the web's since the owner's word of
## 2026-12-03, "allow me to test the thread in a browser"). On the web the save is the browser's
## (`user://`), a reload is the next start, and the thread's start is bounded: one that does not
## start leaves the game on one thread for the session (core/sim/tick_thread.gd, "The web").

## The saved setting's key.
const KEY: StringName = &"sim_thread"
## The command-line argument: on alone, or `=on` / `=off`.
const ARGUMENT: String = "--sim-thread"
## On for everyone (the owner, 2026-12-14; it was off until then, the owner's Q2 of 2026-12-02).
const DEFAULT: bool = true

## What `at_start` read, once a process.
static var _read: bool = false
static var _on: bool = false


## Whether this build may have the line and the thread at all: any build with threads (the web's too).
static func shown() -> bool:
	return TickThread.available()


## Whether the game asked for the thread as it started: the argument, else the settings file (off under
## a test script, `CommandLine.scripted`: the game's default is for players), read the first
## time it is asked and never again (a choice made since takes hold at the next start). Always
## false where the thread is not `shown`.
static func at_start() -> bool:
	if not _read:
		_read = true
		_on = shown() and start_choice(CommandLine.user_arguments(), CommandLine.scripted(), saved(SettingsFile.new()))
	return _on


## What `at_start` answers from now on, as if read so (`on` where the thread is `shown`): the unit
## host's switch for a whole run (tests/support/run.gd, `SPELLMERGE_SIM_THREAD=1`). Never the game's.
static func take(on: bool) -> void:
	_read = true
	_on = on and shown()


## The choice at a start: the arguments `args`, else the saved choice `saved_on`, but under a test
## script (`under_script`: a smoke, a benchmark's script, a tool) one thread: what it measures and
## checks stays as it was, and it settles and ends no thread it did not ask for.
static func start_choice(args: PackedStringArray, under_script: bool, saved_on: bool) -> bool:
	return chosen(args, false if under_script else saved_on)


## The choice the arguments `args` and the saved choice `saved_on` make together: the last
## ARGUMENT among `args` wins, else the settings file.
static func chosen(args: PackedStringArray, saved_on: bool) -> bool:
	var on: bool = saved_on
	for arg in args:
		if arg == ARGUMENT or arg == ARGUMENT + "=on":
			on = true
		elif arg == ARGUMENT + "=off":
			on = false
	return on


## The choice kept in `settings` (DEFAULT when none).
static func saved(settings: SettingsFile) -> bool:
	return bool(settings.get_setting(KEY, DEFAULT)) if settings != null else DEFAULT
