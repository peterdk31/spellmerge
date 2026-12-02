extends "res://tests/support/thread_guard_games.gd"
## (a) of the tick's thread guard (perf plan T4-11c, docs/milestones/perf-t4-11.md; rule R1: the
## tick's thread calls nothing of a node but its script's members): the calls of a node the engine
## refuses on the tick's thread, counted. **Run by hand**, not by the unit runner (its name is no
## `test_*`): every refusal is an engine error in the log, and the runner fails a file whose log
## has one. Once the budgets are empty (T4-11e) nothing is logged, and it is renamed into the PR's
## check.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/support/run.gd -- res://tests/core/tick_thread_refused.gd
##
## It passes or fails by its budgets (`TEST OK` / `TEST FAILED`), whatever the log's errors.
##
## The two games of tests/core/test_tick_thread_guard.gd are played waited **with the engine's
## checks on** (`Tick.waited_checked`). Godot then refuses each call of a node in the tree made from
## the tick's thread, with an error, and the call is not made: an event of the bus (a Node) is not
## sent, a node looked up is null, a place read is zero. So these games go another way from their
## first refusal and prove nothing of the game; they are not compared. What is counted:
##
## - REFUSED: every refused call, by the engine's function and the script's function that called it
##   (tests/support/thread_errors.gd). Each line is a call site T4-11e moves off the tick's thread
##   (a reference kept at set-up, a row read, an event that is no node's). A site that is gone fails
##   until its line is deleted; a new one fails, named with its backtrace.
## - FOLLOWING: the other errors of those games, which follow from a refusal (a null it handed back).
##
## **A lower bound.** What the refused calls kept from happening refuses nothing: the four bots
## never leave the hub (the stone's event is not sent), so that run is its hub's CHECKED_FRAMES
## frames; in the recorded run no event of the bus is heard. The counts beside the names are these
## runs'; only the names are held.

const ThreadErrors := preload("res://tests/support/thread_errors.gd")

## Physics frames of the four-bot run played with the engine's checks on.
const CHECKED_FRAMES: int = 600

## The calls of a node the engine refused on the tick's thread, by game:
## "engine function < script.gd:function".
const REFUSED: Dictionary[String, Array] = {
	GAME: [
		"connect < actor.gd:_listen",  # 3
		"connect < caster.gd:attach",  # 4
		"connect < mover.gd:attach",  # 9
		"emit_signalp < cover.gd:_affect_bodies",  # 2
		"emit_signalp < face.gd:step",  # 6
		"emit_signalp < flow.gd:_enter_biome_room",  # 2
		"emit_signalp < flow.gd:_scale_for",  # 8
		"emit_signalp < flow.gd:_stand_enemy",  # 3
		"emit_signalp < flow.gd:_tell_seen",  # 1
		"emit_signalp < gather_doors.gd:_tell",  # 3
		"emit_signalp < inventory.gd:_say_bag",  # 2
		"emit_signalp < map_teleport.gd:tell",  # 8
		"emit_signalp < rewards.gd:_say_shelf_near",  # 2
		"emit_signalp < rewards.gd:_say_stats",  # 2
		"get_global_position < face.gd:_follow",  # 93
		"get_global_transform < actor.gd:parent_xform_now",  # 6
		"get_material < entities.gd:_write_familiars",  # 301
		"get_node_or_null < tick.gd:of",  # 602
		"is_connected < actor.gd:_listen",  # 3
		"is_connected < caster.gd:attach",  # 4
		"is_connected < mover.gd:attach",  # 9
		"item_rect_changed < creature_look.gd:_hop",  # 3
		"item_rect_changed < face.gd:step",  # 6
		"queue_redraw < creature_look.gd:_hop",  # 3
		"set_position < face.gd:_follow",  # 6
	],
	SMOKE: [
		"emit_signalp < brain.gd:look_harm",  # 659
		"emit_signalp < caster.gd:cast",  # 4
		"emit_signalp < combat.gd:_hit",  # 8
		"emit_signalp < combat.gd:_tell_status",  # 4
		"emit_signalp < hub_rules.gd:count",  # 1
		"emit_signalp < inventory.gd:_say_bag",  # 4
		"emit_signalp < items.gd:_set_near",  # 16
		"emit_signalp < projectile_manager.gd:_send_hit_row",  # 2
		"emit_signalp < projectile_rays.gd:strike",  # 2
		"emit_signalp < prop_state_triggers.gd:_enter",  # 6
		"emit_signalp < rewards.gd:_say_shelf_near",  # 4
		"emit_signalp < rewards.gd:_say_stats",  # 4
		"emit_signalp < spell_casts.gd:_leave",  # 2
		"emit_signalp < spell_casts.gd:_release_winds",  # 2
		"emit_signalp < spell_casts.gd:cast_staff",  # 2
		"emit_signalp < spell_launches.gd:_cast_nova",  # 2
		"emit_signalp < spell_strikes.gd:_send_passed",  # 2
		"emit_signalp < spell_strikes.gd:_touch_floor",  # 16
		"emit_signalp < spray.gd:shoot",  # 16
		"get_material < entities.gd:_write_familiars",  # 600
		"get_node_or_null < tick.gd:of",  # 1200
		"get_script < room_contents.gd:with_role",  # 1200
	],
}
## The other errors of the checked games (what follows from a refused call), by game.
const FOLLOWING: Dictionary[String, Array] = {
	GAME: [
		"entities.gd:_write_familiars: Cannot call method 'set_shader_parameter' on a null value.",  # 301
	],
	SMOKE: [
		"_internal_validate_object < room_contents.gd:with_role: Attempted to push_back an object into a TypedArray, that does not inherit from 'GDScript'.",  # 1200
		"entities.gd:_write_familiars: Cannot call method 'set_shader_parameter' on a null value.",  # 600
		"push_back < room_contents.gd:with_role: Condition \"!_p->typed.validate(value, \"push_back\")\" is true.",  # 1200
	],
}


func test_the_recorded_games_refused_calls_are_counted() -> void:
	if not has_threads():
		return
	var replay: Replay = await replays.record(&"play_requested", 2, 0, Desync.new())
	check(replay != null, "recorded on one thread")
	var errors := ThreadErrors.new()
	replays.waited = true
	replays.waited_checked = true
	OS.add_logger(errors)
	watch_waits()
	await replays.play(replay, 2, Desync.new())
	waits_done()
	OS.remove_logger(errors)
	_hold_errors(GAME, errors)


func test_the_four_bot_runs_refused_calls_are_counted() -> void:
	if not has_threads():
		return
	# On one thread first: the looks' texture pages are made (test_tick_thread_guard.gd's header).
	await play_smoke(false, false, -1, null)
	var errors := ThreadErrors.new()
	OS.add_logger(errors)
	await play_smoke(true, true, CHECKED_FRAMES, null)
	OS.remove_logger(errors)
	_hold_errors(SMOKE, errors)


func _hold_errors(game: String, errors: ThreadErrors) -> void:
	hold("calls refused on the tick's thread", game, errors.refused, REFUSED[game], errors.traces)
	hold("errors following a refused call", game, errors.others, FOLLOWING[game])
	check_equal(errors.nameless, 0, "every error of the checked run names a script's function")
	var worst: PackedStringArray = PackedStringArray()
	for row: Array in errors.refused_by_script():
		worst.append("%s %d" % [row[0], row[1]])
	print("TICK THREAD GUARD: %s, refused calls by script: %s" % [game, ", ".join(worst)])
