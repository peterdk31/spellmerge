class_name SimThreadSetting
extends RefCounted
## The "Simulation thread (experimental)" setting (perf plan T4-11j, docs/milestones/perf-t4-11.md;
## the owner's decisions of 2026-12-02, Q2 and Q5): whether this machine runs the tick's steps on a
## thread of their own while the main thread draws (the Tick's threaded mode, core/sim/tick.gd and
## core/sim/README.md, "The tick's thread"). Off by default for everyone until gate 2 and the
## owner's playtest (Q2). A setting of this machine alone, as `native_threads` is: never a
## `SessionRules` field, never in the simulation (no hash, no `InputFrame`): it changes when the
## steps run, never what they compute, and two machines of one online game may differ.
##
## **Three ways to set it**, read once a process, as the game starts (`at_start`): the command-line
## argument (ARGUMENT, `--sim-thread` or `--sim-thread=on`, and `--sim-thread=off`; it wins over the
## save), the settings file (`user://save.cfg`, KEY) and the pause menu's line, which writes the
## file (hud/menus/pause/pause_menu.gd, Performance). So the mode never changes in a run: the menu's
## line takes hold at the next start, and says so.
##
## **Desktop only** (`shown`): the web never starts this thread (its threads are a fixed pool made
## before the game starts, native/README.md, "How many"), so there the menu has no line and the
## setting is never read. One exception, a measurement's (2026-12-03, perf-t4-11.md section 4, "Web
## spike"): the Web Test export started with `TickThread.WEB_SPIKE_ARGUMENT` asks for the thread
## (`at_start`); still no menu line, no save, never a player's.

## The saved setting's key.
const KEY: StringName = &"sim_thread"
## The command-line argument: on alone, or `=on` / `=off`.
const ARGUMENT: String = "--sim-thread"
## Off for everyone until gate 2 (the owner, 2026-12-02, Q2).
const DEFAULT: bool = false

## What `at_start` read, once a process.
static var _read: bool = false
static var _on: bool = false


## Whether this build may have the line and the thread at all: a desktop build with threads.
static func shown() -> bool:
	return TickThread.on_desktop()


## Whether the game asked for the thread as it started: the argument, else the save, read the first
## time it is asked and never again (a choice made since takes hold at the next start). Always
## false where the thread is not `shown`, but for the web's spike (`TickThread.web_spike`).
static func at_start() -> bool:
	if not _read:
		_read = true
		_on = (shown() and chosen(CommandLine.user_arguments(), saved(SaveFile.new()))) or TickThread.web_spike()
	return _on


## What `at_start` answers from now on, as if read so (`on` where the thread is `shown`): the unit
## host's switch for a whole run (tests/support/run.gd, `SPELLMERGE_SIM_THREAD=1`). Never the game's.
static func take(on: bool) -> void:
	_read = true
	_on = on and shown()


## The choice the arguments `args` and the saved choice `saved_on` make together: the last
## ARGUMENT among `args` wins, else the save.
static func chosen(args: PackedStringArray, saved_on: bool) -> bool:
	var on: bool = saved_on
	for arg in args:
		if arg == ARGUMENT or arg == ARGUMENT + "=on":
			on = true
		elif arg == ARGUMENT + "=off":
			on = false
	return on


## The choice kept in `save` (DEFAULT when none).
static func saved(save: SaveFile) -> bool:
	return bool(save.get_setting(KEY, DEFAULT)) if save != null else DEFAULT
