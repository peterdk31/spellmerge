extends "res://tests/support/suite.gd"
## Every static member of the simulation is named with whose it is (perf plan T4-11d,
## docs/milestones/perf-t4-11.md; core/sim/README.md, "Static members"). A static belongs to no
## object, so with the tick on its own thread nothing but its name says which thread writes it. Each
## `static var` of the simulation's scripts (`SimSource.paths()`: StateWalk.FOLDERS without the
## view's folders) and of `core/sim/` is in STATICS as one of three kinds:
##
## - TICK, **the tick's:** the simulation's own. Written in the tick's steps, or by the main thread
##   while the tick is parked (the open, the close, a run's start, a snapshot, `TreeLater.on_main`);
##   never read or written by a drawn frame.
## - FRAME, **the frame's:** the main thread's. Never read or written by a step.
## - BEFORE, **made before play:** filled before any tick steps and only read after, by either.
##   Its entry lists the functions that write it (a set-up, a test's switch: none of them called in
##   play), and the scan holds every write to those; one filled at first use (a cache both sides
##   would fill) is also in FULL_AT_BOOT, checked full once the game's autoloads are ready.
##
## What the tests check: every static is named and no name is stale; a BEFORE static is written
## only in its declaration and its listed functions, and by no game script through its class's
## name; FULL_AT_BOOT's are full as this test starts; OWED's are FRAME entries.
##
## **What the scan does not see:** a write through `self.`, an alias of the script (a `preload`
## constant in lower case), `set()` by name or a reference taken first (`var all := _all`); and a
## function's own variable of a static's name hides the static to that function's end. FULL_AT_BOOT
## says a cache is full as this file starts, in a process of its own (the unit runner's way), and
## not who filled it.
##
## **What no test checks:** that a TICK or FRAME static's kind is true. The kind is what was read
## in the code as it was named (who calls the functions that write it); a new static fails here
## until its author has traced the same. A frame's static still written in a step today (a look
## set up or stepped there) is in OWED with the step of
## the plan that moves it.

const SimSource := preload("res://tests/support/sim_source.gd")

const TICK: String = "the tick's"
const FRAME: String = "the frame's"
const BEFORE: String = "made before play"

## Besides the simulation's folders: the simulation's tools.
const MORE_FOLDERS: Array[String] = ["res://core/sim"]

## "file:member" to [kind, who writes it and when; for BEFORE also the functions that may write it].
const STATICS: Dictionary[String, Array] = {
	# gameplay/actor: what the looks ask Feel for.
	"res://gameplay/actor/snuffing.gd:_elements": [TICK, "the one element of the hit that puts a light out, as `_list` hands it over; filled anew at each and read at once"],
	"res://gameplay/actor/look_cues.gd:_cues": [FRAME, "written by `ask` (a body's look as it is drawn, `show_pose`), read by `play` (Feel's frame), both on the main thread; made once"],
	"res://gameplay/actor/look_cues.gd:_actors": [FRAME, "as `_cues`"],
	"res://gameplay/actor/look_cues.gd:_at": [FRAME, "as `_cues`"],
	"res://gameplay/actor/look_cues.gd:_way": [FRAME, "as `_cues`"],
	"res://gameplay/actor/look_cues.gd:_size": [FRAME, "as `_cues`"],
	"res://gameplay/actor/look_cues.gd:_count": [FRAME, "as `_cues`; set to 0 by `play` and `clear`"],
	"res://gameplay/actor/gusts.gd:_count": [FRAME, "written by `blow` (a body's look as it is drawn, `show_pose`), read by `Felt` (other looks), on the main thread"],
	"res://gameplay/actor/gusts.gd:_at": [FRAME, "as `_count`"],
	"res://gameplay/actor/gusts.gd:_reach": [FRAME, "as `_count`"],
	"res://gameplay/actor/gusts.gd:_breaths": [FRAME, "written by `draw_in` (a body's look as it hears its phase, through `ViewLater`), read by `Felt` (props' looks), on the main thread"],
	"res://gameplay/actor/gusts.gd:_drawn_to": [FRAME, "as `_breaths`"],
	"res://gameplay/actor/gusts.gd:_drawn_from": [FRAME, "as `_breaths`"],
	"res://gameplay/actor/gusts.gd:_drawn_for": [FRAME, "as `_breaths`"],
	# core/sim: the flags and the lists of the steps.
	"res://core/sim/view_later.gd:holding": [TICK, "the Tick's word: set at the open, lifted by `run` (the close, or `on_main`'s body on the main thread, the tick parked)"],
	"res://core/sim/view_later.gd:holding_for": [TICK, "set by `Tick.run` around steps handed to the tick's own thread: the main thread's, that thread parked (and `on_main`'s body, the same)"],
	"res://core/sim/view_later.gd:apart": [TICK, "set by a sender round its send in the steps (the projectile manager, Spells), put back after it"],
	"res://core/sim/view_later.gd:kept_total": [TICK, "counted as a call is kept"],
	"res://core/sim/view_later.gd:_calls": [TICK, "appended by a kept relay (held: the tick's thread alone), emptied by `run`"],
	"res://core/sim/view_later.gd:_args": [TICK, "as `_calls`"],
	"res://core/sim/view_later.gd:_owners": [TICK, "as `_calls`"],
	"res://core/sim/view_later.gd:_next": [TICK, "`run`'s"],
	"res://core/sim/tree_later.gd:holding": [TICK, "the Tick's word: set by `Tick.steps`, lifted by `run`"],
	"res://core/sim/tree_later.gd:holding_for": [TICK, "as `ViewLater.holding_for`"],
	"res://core/sim/tree_later.gd:on_main_running": [TICK, "`on_main`'s body: the main thread's, the tick parked"],
	"res://core/sim/tree_later.gd:on_main_calls": [TICK, "as `on_main_running`"],
	"res://core/sim/tree_later.gd:after_main": [TICK, "set by `Tick.steps` as they begin and end"],
	"res://core/sim/tree_later.gd:flags_to": [TICK, "as `ViewLater.holding_for`"],
	"res://core/sim/tree_later.gd:slice_over": [FRAME, "set and lifted by the Tick on the main thread round a wait it may leave (`_settle_a_slice`), read there alone by a `Sliced` work"],
	"res://core/sim/tree_later.gd:picture": [FRAME, "set by the HUD's journey as it is drawn, on the main thread; read there alone, between two slices of a wait the Tick may leave and by Feel's frame"],
	"res://core/sim/tree_later.gd:_in_slice": [FRAME, "set and lifted by a `Sliced` work round each slice, on the main thread, the tick parked; null outside it"],
	"res://core/sim/tree_later.gd:_kinds": [TICK, "appended by a kept change (held: the tick's thread alone), emptied by `run`"],
	"res://core/sim/tree_later.gd:_nodes": [TICK, "as `_kinds`"],
	"res://core/sim/tree_later.gd:_parents": [TICK, "as `_kinds`"],
	"res://core/sim/tree_later.gd:_entering": [TICK, "as `_kinds`"],
	"res://core/sim/tree_later.gd:_leaving": [TICK, "as `_kinds`"],
	"res://core/sim/tree_later.gd:_gone": [TICK, "as `_kinds`"],
	"res://core/sim/tree_later.gd:frees_owed": [FRAME, "the threaded mode's switch, set by the Tick on the main thread as it decides its mode and ends it; read by `free_node` on the main thread only (a step's free is held, kept for the close, before it is read)"],
	"res://core/sim/tree_later.gd:_owed": [FRAME, "appended by `free_node` on the main thread outside the steps (threaded), emptied by `free_owed` (the Tick's settle, after a close, the steps parked)"],
	"res://core/sim/tree_later.gd:_running": [TICK, "set and lifted by `run` (the close's, or an `on_main`'s), on the main thread, the tick parked"],
	"res://core/sim/tree_later.gd:ticking": [TICK, "the Tick's word (open-world OW10a): set by the Tick as a tick opens, lifted at its close and as the Tick leaves, on the main thread; read by `lay`, on any thread in the steps"],
	"res://core/sim/tree_later.gd:_layings": [TICK, "appended by `lay` while a tick is under way (its steps), made and emptied by `run_layings` at the close (the main thread, the tick parked), dropped as the Tick leaves"],
	"res://core/sim/sim.gd:stepping": [TICK, "set by `Tick.steps` as they begin and end; read where `TreeLater.held` said yes"],
	"res://core/sim/sim.gd:_still": [TICK, "made by `found` only where no Tick is in the tree (a test's node); the game makes none"],
	"res://core/sim/tick.gd:rate": [TICK, "set only by `take_rate`: a run's start (`_hand_rules`) and the tick's open after `settle` (`step_physics`, a restored run's rate), on the main thread, the tick parked"],
	"res://core/sim/tick.gd:DT": [TICK, "as `rate`"],
	"res://core/sim/tick.gd:_engine_at_tuned": [TICK, "as `rate`"],
	"res://core/sim/tick.gd:paces_engine": [BEFORE, "a test's switch (tests/support/suite.gd)", []],
	"res://core/sim/tick.gd:_game": [BEFORE, "the Tick autoload, as it enters and leaves the tree: `of` reads it, so a step looks up no node (perf plan T4-11e)", ["_enter_tree", "_exit_tree"]],
	"res://core/sim/sim.gd:doors_watched": [TICK, "R2's check (`SimDoors.watch`): written by the main thread at a hand-over's two ends, the tick's thread parked; read by whoever calls a door, which is how a frame's call is found"],
	"res://core/sim/sim_doors.gd:watched": [TICK, "as `Sim.doors_watched`"],
	"res://core/sim/sim_doors.gd:told": [BEFORE, "a test's sink for the check's problems; invalid in the game", []],
	"res://core/sim/sim_doors.gd:writing_back": [TICK, "set and lifted by `Tick._write_back_rows` around a back buffer's writer alone, on the tick's thread at the steps' end; read by `SimDoors.handed` on that same thread (no frame reads a back buffer, so R3 stands down for that call)"],
	"res://core/sim/sim_doors.gd:found": [TICK, "counted by `SimDoors.called` as it finds a call wrong (any thread's: a count for a person, never read by the game)"],
	"res://core/sim/tick_row.gd:on": [FRAME, "the developer menu's switch, set and read on the main thread only: the Tick asks it as a drawn frame's further physics step comes (`Tick`, before a tick is asked of the row)"],
	"res://core/sim/tick_thread.gd:_open_id": [TICK, "the hand-over's: written by the main thread at its two ends, the tick's thread parked; read by any thread"],
	"res://core/sim/tick_thread.gd:_open": [TICK, "as `_open_id`"],
	"res://core/sim/tick_thread.gd:_kept": [TICK, "the main thread's as a thread starts and ends, the tick's thread parked"],
	# core/sim: the simulation's tools, each a cache by script filled at first use by a walk, and a
	# walk is the main thread's with the tick parked (a run's start, a snapshot, the hash at `ticked`).
	"res://core/sim/sim_fresh.gd:_refs": [TICK, "filled by `renew` (an area's `begin_run`)"],
	"res://core/sim/sim_fresh.gd:_keeps": [TICK, "as `_refs`"],
	"res://core/sim/snapshot.gd:_kinds": [TICK, "what a copy's kernel was told of each script: a copy is made on the main thread between two ticks, the tick parked"],
	"res://core/sim/snapshot.gd:by_gdscript": [BEFORE, "a test's switch (tests/support/snapshot_same.gd, tests/core/test_native_state_copy.gd)", []],
	"res://core/sim/state_form.gd:_numbers": [FRAME, "what a state written for another machine, or read from one, found out about a script: `StateWriter`, `StateReader` and `Snapshot.restore`, on the main thread; no step asks"],
	"res://core/sim/state_form.gd:_scripts": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_looked": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_makes": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_copies": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_looks_through": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_declared": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_names": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_inside": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_ready_to": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_may_be": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_adds": [FRAME, "as `_numbers`"],
	"res://core/sim/state_form.gd:_of_scene": [FRAME, "as `_numbers`"],
	"res://core/sim/state_writer.gd:_left": [FRAME, "packings whose writer was let go, on the main thread; no step reads it"],
	"res://core/sim/state_walk.gd:_members": [TICK, "a walk's plan of a script (`_plan`)"],
	"res://core/sim/state_walk.gd:_member_names": [TICK, "as `_members`"],
	"res://core/sim/state_walk.gd:_how": [TICK, "as `_members`"],
	"res://core/sim/state_walk.gd:_what": [TICK, "a walk's names (`identity`)"],
	"res://core/sim/state_walk.gd:_named": [TICK, "as `_what`"],
	"res://core/sim/state_walk.gd:_plain": [TICK, "a walk's"],
	"res://core/sim/state_walk.gd:_frozen": [TICK, "as `_members`"],
	"res://core/sim/state_walk.gd:_frozen_hashes": [TICK, "a walk's"],
	"res://core/sim/state_walk.gd:_idles": [TICK, "as `_members`"],
	"res://core/sim/state_walk.gd:_rests": [TICK, "a walk's"],
	"res://core/sim/state_walk.gd:_places": [TICK, "a walk's"],
	"res://core/sim/state_walk.gd:_by_actor_mask": [TICK, "as `_members`"],
	"res://core/sim/state_walk.gd:_enters": [TICK, "a walk's"],
	"res://core/sim/state_walk.gd:_kernel": [BEFORE, "the native module's kernel, taken as the script loads", []],
	"res://core/sim/state_walk.gd:_handed": [TICK, "as `_members`"],
	"res://core/sim/dmath.gd:_kernel": [BEFORE, "the native module's kernel, taken as the script loads; a test's switch", ["use_native"]],
	"res://core/sim/dmath.gd:_fan_kernel": [BEFORE, "as `_kernel`", ["use_native"]],
	"res://core/actors/drawn_places.gd:between": [FRAME, "bodies drawn between ticks or at their last: written by the performance overlay's F4, the fixed clock (bench/fixed_steps.gd) and tests, read by `follow` in the Tick's frame (`_process`); no step reads it"],
	"res://gameplay/actor/parts_picture.gd:_pictures": [FRAME, "a kind's picture, laid as a copy's look is dressed (`CopyLook._copy_look`, heard after the steps through `ViewLater`)"],
	"res://core/sim/session_rules.gd:_machine": [FRAME, "this machine's settings: the menus', and copied by Frames at a run's start, on the main thread (`Tick.begin_run`)"],
	# core/
	"res://core/actors/actors.gd:doors_watched": [TICK, "as `Sim.doors_watched`"],
	"res://core/projectiles/projectile_manager.gd:doors_watched": [TICK, "as `Sim.doors_watched`"],
	"res://core/actors/actors.gd:node_places_read": [TICK, "counted by the simulation's read of a plain node's place (`node_place`)"],
	"res://core/projectiles/projectile_manager.gd:_head_mesh": [FRAME, "the shots' mesh, made with the first batch node as a manager is ready (`ProjectileBatchNodes.make_first`); a body's batch nodes are made outside the steps (`ProjectileManager._catch_up_batches`)"],
	"res://core/projectiles/native_pool.gd:pool_made": [BEFORE, "the native module's pool of threads, made by the main thread as the first manager takes its kernel (`ProjectileManager.set_native`)", ["make"]],
	"res://core/projectiles/shader_warmup.gd:warmed": [FRAME, "the loading screen's"],
	"res://core/projectiles/shader_warmup.gd:_wanted": [FRAME, "`want`: an area's set-up, a card body's batches fitted outside the steps (`ProjectileBatches.fit_drawing`)"],
	"res://core/projectiles/shader_warmup.gd:_wanted_how": [FRAME, "as `_wanted`"],
	"res://core/projectiles/wall_slide.gd:_kernel": [BEFORE, "the native module's kernel, taken as the script loads; a test's switch", ["use_native"]],
	"res://core/projectiles/room_grid.gd:_rim": [BEFORE, "the eight ways round a circle, worked out as the script loads (`_rim_points`) and only read after", []],
	"res://core/projectiles/room_grid.gd:_relay_kernel": [BEFORE, "the native module's kernel for the layers' writers (the relay, #1255), taken as the script loads; a test's switch", ["use_native_relay"]],
	"res://core/spells/card_look.gd:PLAIN": [BEFORE, "a constant look, made as the script loads", []],
	"res://core/spells/carriers/carriers.gd:_shared": [BEFORE, "every carrier, made at first use: the Spells autoload's set-up reads every card's (`register_bodies`), so before play (FULL_AT_BOOT)", ["of", "exists", "ids"]],
	"res://gameplay/player/staff_claws.gd:_none": [BEFORE, "an empty array made as the script loads, only read", []],
	"res://core/spells/carriers/carriers.gd:_none": [BEFORE, "made as the script loads", []],
	"res://core/spells/infusion_table.gd:published": [FRAME, "`publish`: the shaders' table, read by Feel's light; published as the Spells autoload is ready (`register_bodies`, its one caller in the game), on the main thread before play, never in a step"],
	"res://core/spells/infusion_table.gd:published_version": [FRAME, "as `published`"],
	"res://core/spells/staff_compiler.gd:keep_wasted": [BEFORE, "a test's switch (tests/core/test_card_rules.gd)", []],
	"res://core/spells/staff_compiler.gd:test_level": [BEFORE, "a test's switch (tests/support/card_level.gd, tests/core/test_card_levels.gd)", []],
	"res://core/spells/staff_poses.gd:looks_native": [BEFORE, "a test's switch", []],
	# gameplay/
	"res://gameplay/actor/actor.gd:views_later": [TICK, "the Tick's word: set by `Tick.steps` as they begin and end"],
	"res://gameplay/actor/actor.gd:views_later_for": [TICK, "as `ViewLater.holding_for`"],
	"res://gameplay/actor/actor.gd:_due_ids": [FRAME, "the looks pass's scratch (`step_all_looks`)"],
	"res://gameplay/actor/actor.gd:_due_seconds": [FRAME, "as `_due_ids`"],
	"res://gameplay/actor/actor.gd:_stops_ticked": [TICK, "counted by a step that meets a local stop not yet shown (`step`), taken at the tick's end (`_hand_stops`, the main thread, the tick parked) and by a marked body's id closing (`_close_id`, `_unmark_stop`: the close's, or a step's)"],
	"res://gameplay/actor/actor.gd:_stop_ids": [FRAME, "filled at a tick's end by the main thread (`_hand_stops`, with `show_places`), emptied by the looks pass (`_play_stops`)"],
	"res://gameplay/actor/body_part.gd:_opaque": [FRAME, "a look's cache by texture, filled as Feel asks where a boss is drawn (`DrawnBosses.step`, in the frame)"],
	"res://gameplay/actor/body_sweep.gd:sweeping": [FRAME, "the sweeping bodies drawn: one enters and leaves it with its body's place in the tree, on the main thread (at the tick's close, the tick parked, or outside the steps); read by Feel's strokes (`SweepLook`) and the props' looks (`PropLook`) as they are drawn, by no step"],
	"res://gameplay/actor/body_lamp.gd:lit": [TICK, "a lamp enters and leaves it with its body's place in the tree: at the tick's close on the main thread, the tick parked, as `_joins`, or outside the steps; the frame reads it"],
	"res://gameplay/actor/actor.gd:_joins": [TICK, "counted as a body joins its parent (`_enter_tree`): at the tick's close on the main thread, the tick parked (a body added in the steps joins there, `TreeLater.add`), or between ticks"],
	"res://gameplay/actor/actor.gd:_play_parent_xforms": [TICK, "filled by a body entering play in a step (`parent_xform_now`: the tick's thread, its value asked of the main thread through the one wait), taken again by `keep_play_parents` (the Tick's close, the main thread, the tick parked) and `keep_play_parent` (Flow's world shown: outside the steps or inside the one wait)"],
	"res://gameplay/actor/actor.gd:play_parent_asks": [TICK, "counted by `parent_xform_now` in a step"],
	"res://gameplay/actor/actor.gd:looks_native": [BEFORE, "a test's switch", []],
	"res://gameplay/actor/actor.gd:_NO_CELL_POINTS": [BEFORE, "an empty array, never written", []],
	"res://gameplay/actor/actor.gd:_NO_CELL_COUNTS": [BEFORE, "an empty array, never written", []],
	"res://gameplay/actor/caster.gd:_cache": [TICK, "every compiled staff: filled by `_install` (a body's set-up, a build's command at the open, a step); no view asks for a build"],
	"res://gameplay/actor/caster.gd:_trials": [TICK, "the builds an AI tried (`sense_of_build`: `PickUp` alone, in its think)"],
	"res://gameplay/actor/caster.gd:_held_scratch": [TICK, "`_as_held`'s scratch (`at_rest`: a walk's, a step's)"],
	"res://gameplay/actor/caster.gd:_near": [TICK, "the foes near a copying staff (`_nearest_spell`'s scratch: in a step), emptied after"],
	"res://gameplay/actor/caster.gd:_near_at": [TICK, "as `_near`"],
	"res://gameplay/actor/caster.gd:_near_radii": [TICK, "as `_near`"],
	"res://gameplay/actor/prop_fire.gd:_made": [FRAME, "a fire's material by its height, made as a prop's look is first dressed with it (`PropLook._draw_layer`): as the look is set up, drawn, or hears its state through `ViewLater`, on the main thread"],
	"res://gameplay/actor/elite_look.gd:_rings": [FRAME, "a look's cache by texture frame, filled as the look steps: in the frame's looks pass, or a step by hand (no Tick's step steps a look, perf plan T4-11e)"],
	"res://gameplay/actor/face.gd:_shared": [FRAME, "a look's shared sheets, made by the first face set up (on the main thread: a body entering play in a step has its looks set up at the close, `Actor._set_up_looks`, T4-11i)"],
	"res://gameplay/actor/face.gd:_eyes_measured": [FRAME, "the eyes' boxes in a sheet, measured by the first drawn frame that asks (`eyes_box`, the status looks)"],
	"res://gameplay/actor/face.gd:_shared_page": [FRAME, "as `_shared`"],
	"res://gameplay/actor/staff_springs.gd:native": [BEFORE, "a test's switch", []],
	"res://gameplay/actor/staff_springs.gd:_kernel": [FRAME, "the native module's kernel, asked for as a look first steps its springs (`kernel`): in the frame's looks pass, or a step by hand (as `elite_look.gd:_rings`)"],
	"res://gameplay/actor/staff_springs.gd:_asked": [FRAME, "as `_kernel`"],
	"res://gameplay/ai/ai.gd:think_every": [BEFORE, "a test's switch (tests/gameplay/ai/ai_fixture.gd)", []],
	"res://gameplay/ai/behaviours.gd:_all": [TICK, "the behaviours, made by the first brain set up (`AIBrain` alone asks)"],
	"res://gameplay/ai/behaviours/across_bed.gd:_shares": [TICK, "scratch of `FloorLends.crossed` (DERIVED), one for every AI: a brain's decision in a step alone asks"],
	"res://gameplay/ai/behaviours/across_bed.gd:_numbers": [TICK, "as `_shares`"],
	"res://gameplay/ai/behaviours/stand_among.gd:_who": [TICK, "scratch of its look at the friends near (DERIVED), one for every AI: a brain's decision in a step alone asks"],
	"res://gameplay/ai/behaviours/stand_among.gd:_far": [TICK, "as `_who`"],
	"res://gameplay/ai/behaviours/stand_among.gd:_at": [TICK, "as `_who`"],
	"res://gameplay/ai/behaviours/stand_among.gd:_aims": [TICK, "as `_who`"],
	"res://gameplay/ai/behaviours/stand_among.gd:_wide": [TICK, "as `_who`"],
	"res://gameplay/actor/room_lights.gd:_ids": [TICK, "scratch of its searches (DERIVED), one for every body: a brain's decision and a body's own step alone ask"],
	"res://gameplay/actor/room_lights.gd:_dial": [TICK, "as `_ids`: filled anew by `dial`, which a brain's stand asks (gameplay/ai/stands.gd)"],
	"res://gameplay/actor/room_lights.gd:_hours": [TICK, "as `_dial`"],
	"res://gameplay/actor/snuffing.gd:_ids": [TICK, "scratch of its search (DERIVED), one for every body: a brain's decision in a step alone asks"],
	"res://gameplay/ai/entities.gd:found": [BEFORE, "the Entities autoload, as it enters and leaves the tree", ["_enter_tree", "_exit_tree"]],
	"res://gameplay/ai/ways.gd:_shared": [TICK, "the way-finding's scratch (DERIVED, stamped per ask), made by the first ask: `AIWays.toward`, asked only by a brain's decision in a step"],
	"res://gameplay/ai/ways.gd:looked": [TICK, "the cells the last ask looked at, written by `AIWays.toward` (a step's); read by tests and the benchmark"],
	"res://gameplay/ai/ways.gd:asks": [TICK, "counted by `AIWays.toward` (a step's); read by the benchmark"],
	"res://gameplay/ai/ways.gd:ways_on": [BEFORE, "a benchmark's switch (tests/benchmark/ai_ways.gd)", []],
	"res://gameplay/ai/ways.gd:_kernel": [BEFORE, "the native module's kernel, taken as the script loads; a test's and the benchmark's switch", ["use_native"]],
	"res://gameplay/player/staff_look.gd:_chevrons": [FRAME, "the reticle's shapes, baked at its first `_draw`"],
	"res://gameplay/player/staff_morph.gd:_profiles": [FRAME, "each staff sheet's frames' outlines, scanned at a frame's first `StaffMorph.profile`: asked only as staffs are drawn: Feel's stand-ins (`StandIns._draw_ghosts`, `StandInGhosts.copy_row`) and a staff's form in the looks' pass (`StaffForms._morph`, from `StaffLook` and `SoulLook`)"],
	"res://gameplay/player/staff_morph.gd:_images": [FRAME, "the sheets' images `_profiles` is scanned from, kept by the same scan"],
}

## BEFORE statics filled at first use: full once the game's autoloads are ready, so no step and no
## frame is the first to fill them.
const FULL_AT_BOOT: Array[String] = [
	"res://core/spells/carriers/carriers.gd:_shared",
	"res://gameplay/ai/entities.gd:found",
	"res://core/sim/tick.gd:_game",
]

## FRAME statics a step still writes today, each with the step of the plan that moves the writer
## off the tick's thread (docs/milestones/perf-t4-11.md). Until then they are filled by both sides;
## nothing in the game runs the steps on a thread before T4-11j.
const OWED: Dictionary[String, String] = {
}

## An assignment, plain or compound (`=`, `+=`, `|=`, `<<=`), as a pattern: never `==`.
const ASSIGNS: String = "(?:[-+*/%|&^]|<<|>>|\\*\\*)?=(?!=)"
## The methods that change an array or a dictionary in place.
const CHANGERS: String = "append|append_array|push_back|push_front|insert|clear|resize|erase|remove_at|pop_back|pop_front|pop_at|assign|merge|fill|sort|sort_custom|reverse|shuffle|set"


## Every script scanned: the simulation's and the tools'.
func _paths() -> PackedStringArray:
	var out: PackedStringArray = SimSource.paths()
	for folder in MORE_FOLDERS:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				out.append(folder + "/" + file)
	return out


## Each `static var` of `path` (an inner class's too), as "path:member".
func _statics_of(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var declared := RegEx.create_from_string("^\\s*static var (\\w+)")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var found: RegExMatch = declared.search(line)
		if found != null:
			out.append("%s:%s" % [path, found.get_string(1)])
	return out


func test_every_static_member_is_named_with_whose_it_is() -> void:
	var found := PackedStringArray()
	for path in _paths():
		found.append_array(_statics_of(path))
	for key in found:
		check(STATICS.has(key), "%s: a static member nobody named. Say whose it is in STATICS (tests/core/test_statics_named.gd): the tick's (only the simulation writes it: in a step, or on the main thread with the tick parked), the frame's (no step reads or writes it) or made before play (filled before any tick, read-only after: list its writers). One both a step and a frame would fill at first use is filled before play, or split in two (core/sim/README.md, \"Static members\")" % key)
	for key: String in STATICS:
		check(found.has(key), "%s is named in STATICS and is no static member (renamed, or gone?); take its line out" % key)
		var entry: Array = STATICS[key]
		check([TICK, FRAME, BEFORE].has(entry[0]), "%s: its kind is TICK, FRAME or BEFORE" % key)
		check_equal(entry.size(), 3 if entry[0] == BEFORE else 2, "%s: [kind, who writes it], and for BEFORE the functions that may write it" % key)
	print("STATICS: %d named: %d the tick's, %d the frame's (%d still written in a step, OWED), %d made before play" % [STATICS.size(), _count(TICK), _count(FRAME), OWED.size(), _count(BEFORE)])


func _count(kind: String) -> int:
	var n: int = 0
	for key: String in STATICS:
		if STATICS[key][0] == kind:
			n += 1
	return n


func test_a_static_made_before_play_is_written_only_by_its_listed_functions() -> void:
	for key: String in STATICS:
		var entry: Array = STATICS[key]
		if entry[0] != BEFORE or entry.size() < 3:
			continue
		var path: String = key.substr(0, key.rfind(":"))
		var member: String = key.substr(key.rfind(":") + 1)
		for write: Array in _writes_in(path, member):
			check((entry[2] as Array).has(write[1]), "%s:%d: %s writes `%s`, which is made before play (STATICS) and only %s may write it. A static filled at first use in play is filled by both threads: fill it at set-up, or name it the tick's or the frame's if only one side ever asks (core/sim/README.md, \"Static members\")" % [path, write[0], write[1], member, "its declaration" if (entry[2] as Array).is_empty() else "its declaration and %s" % ", ".join(entry[2] as Array)])


func test_no_game_script_writes_a_static_made_before_play_through_its_class() -> void:
	# A switch set through its class's name (`AIController.think_every = 1`) is a test's: a game
	# script that sets one sets it in play.
	var names := PackedStringArray()
	for key: String in STATICS:
		if STATICS[key][0] == BEFORE:
			names.append(key.substr(key.rfind(":") + 1))
	var written := RegEx.create_from_string("\\b[A-Z]\\w*\\.(%s)\\s*(\\[.*\\]\\s*)?%s" % ["|".join(names), ASSIGNS])
	var changed := RegEx.create_from_string("\\b[A-Z]\\w*\\.(%s)(\\[.*\\])?\\.(%s)\\(" % ["|".join(names), CHANGERS])
	var paths := PackedStringArray()
	for folder: String in ["res://core", "res://gameplay", "res://hud", "res://net", "res://content", "res://bench"]:
		_game_scripts(folder, paths)
	check(paths.size() > 300, "the game's scripts were found (%d)" % paths.size())
	for path in paths:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			var code: String = SimSource.code_of(lines[at])
			var found: RegExMatch = written.search(code)
			if found == null:
				found = changed.search(code)
			if found != null:
				check(false, "%s:%d writes the static `%s` through its class; it is made before play (tests/core/test_statics_named.gd, STATICS), so only a test sets it: a setting the game changes is a rule of the run or is applied at the tick's open" % [path, at + 1, found.get_string(1)])


func test_a_static_filled_at_first_use_is_full_once_the_game_is_up() -> void:
	# The autoloads are ready before any test runs, and no tick has stepped: as before play.
	for key in FULL_AT_BOOT:
		check(STATICS.has(key) and STATICS[key][0] == BEFORE, "%s: FULL_AT_BOOT names a BEFORE entry of STATICS" % key)
		var script: Script = load(key.substr(0, key.rfind(":"))) as Script
		var value: Variant = script.get(key.substr(key.rfind(":") + 1))
		var full: bool = value != null
		if value is Dictionary:
			full = not (value as Dictionary).is_empty()
		elif value is Array:
			full = not (value as Array).is_empty()
		check(full, "%s is empty with the game's autoloads ready: whoever asks first in play fills it, a step or a frame. Fill it in a set-up (an autoload's `_ready`)" % key)


func test_what_is_owed_is_a_frames_static() -> void:
	for key: String in OWED:
		check(STATICS.has(key) and STATICS[key][0] == FRAME, "%s: OWED names a FRAME entry of STATICS (a frame's static a step still writes)" % key)
		check(String(OWED[key]).begins_with("T4-11"), "%s: OWED says which step of the plan moves its writer" % key)


## Each line of `path` that writes the static `member`, as [line (1-based), function]: an
## assignment to it or to an entry of it, or a call that changes it in place; not its declaration,
## and not a function's own variable of that name.
func _writes_in(path: String, member: String) -> Array[Array]:
	var out: Array[Array] = []
	var header := RegEx.create_from_string("^\\s*(?:static\\s+)?func\\s+(\\w+)\\s*\\(")
	var assigned := RegEx.create_from_string("(?<![\\w.])%s\\s*(\\[.*\\]\\s*)?%s" % [member, ASSIGNS])
	var changed := RegEx.create_from_string("(?<![\\w.])%s(\\[.*\\])?\\.(%s)\\(" % [member, CHANGERS])
	var local := RegEx.create_from_string("^\\s+(var|for)\\s+%s\\b" % member)
	var function: String = "(members)"
	# A function's own variable of the same name hides the static to its end.
	var hidden: bool = false
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	for at in lines.size():
		var code: String = SimSource.code_of(lines[at])
		var named: RegExMatch = header.search(code)
		if named != null:
			function = named.get_string(1)
			hidden = false
			continue
		if code.contains("static var %s" % member):
			continue
		if local.search(code) != null:
			hidden = true
		if not hidden and (assigned.search(code) != null or changed.search(code) != null):
			out.append([at + 1, function])
	return out


func _game_scripts(folder: String, out: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") and not file.begins_with("test_"):
			out.append(folder + "/" + file)
	for sub in DirAccess.get_directories_at(folder):
		_game_scripts(folder + "/" + sub, out)
