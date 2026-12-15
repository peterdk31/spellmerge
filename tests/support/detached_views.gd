extends RefCounted
## The game with its views detached (perf plan T4-11h, docs/milestones/perf-t4-11.md): a test's mode,
## never a menu's, a setting's or a run's rule. Every view the frame reads (the actor table's and
## the bodies' rows, the shots', the hit rows', the spell runtime's, Combat's, the room grid's)
## holds copies of its own, filled by the close's hand-overs alone (`Tick.detach_views`), while the
## tick still runs on the main thread: what a frame drawn beside the tick's own thread will see.
##
## **The switch** (`on`): the unit host turns it on for a whole run with `--detached` after the
## files, or the environment's `SPELLMERGE_VIEWS_DETACHED=1` (tools/ptest.sh and the unit runner
## pass no arguments of their own: `SPELLMERGE_VIEWS_DETACHED=1 tools/ptest.sh`). A test may set it
## for its own games (tests/core/test_views_detached_game.gd) and puts it back after.
##
## **Where it holds:** the game's own autoloads, as they are made (`apply`: by tests/support/run.gd
## before the first file and by tests/support/fresh_game.gd after each fresh game, which
## tests/support/replay_run.gd's runs make too). A view a test makes itself (its own manager, table
## or Combat, stepped by hand) is left as the test made it: it has no close to hand it over.

const TickScript := preload("res://core/sim/tick.gd")

## The environment's word for a whole run (see the class doc).
const ENVIRONMENT: String = "SPELLMERGE_VIEWS_DETACHED"
## The unit host's argument.
const ARGUMENT: String = "--detached"

## Whether the game's views are detached as each game is made.
static var on: bool = false
## Whether the detached game's bodies' rows are written into their back rows at the steps' end and
## swapped in at the close, as the threaded mode writes them (`Tick.rows_on_steps`, perf plan T4-11l),
## on whichever thread runs the steps.
static var back_rows: bool = false


## Whether the unit host's arguments or the environment ask for the views detached.
static func asked(args: PackedStringArray, environment: String) -> bool:
	return args.has(ARGUMENT) or environment == "1"


## The game's views under `root` are detached when the switch is on (the game's Tick, once every
## autoload is made and joined).
static func apply(root: Window) -> void:
	if not on:
		return
	var tick: TickScript = root.get_node_or_null(^"Tick") as TickScript
	if tick != null:
		tick.detach_views()
		tick.rows_on_steps = back_rows


## What is not detached of the game's views under `root` (empty: all are): a test's check that
## nothing put a view back (a run's start, a snapshot, a relink).
static func attached_left(root: Window) -> PackedStringArray:
	var out := PackedStringArray()
	var actors: Object = root.get_node_or_null(^"Actors")
	if actors != null and not (actors.get(&"view") as ActorsView).detached:
		out.append("the actor table's (ActorsView)")
	var projectiles: Object = root.get_node_or_null(^"Projectiles")
	if projectiles != null:
		if not (projectiles.get(&"shot_view") as ShotView).detached:
			out.append("the shots' (ShotView)")
		if not ((projectiles.call(&"grid") as RoomGrid).view as RoomGridView).detached:
			out.append("the room grid's (RoomGridView)")
	var spells: Object = root.get_node_or_null(^"Spells")
	if spells != null and not (spells.get(&"view") as SpellsView).detached:
		out.append("the spell runtime's (SpellsView)")
	var combat: Object = root.get_node_or_null(^"Combat")
	if combat != null and not (combat.get(&"view") as CombatView).detached:
		out.append("Combat's (CombatView)")
	return out
