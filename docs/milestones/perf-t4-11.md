# T4-11: the tick on its own thread, on the desktop (the plan)

Written 2026-12-02 on main 963a7d99, after T4-10g. **Nothing of it is to be built before the owner's go** (his word to the planning session, 2026-12-02: "Dont implement it yet. Wait for my go"). It is change 4's last item in [perf-plan.md](perf-plan.md) ("4. The tick on its own thread", and item 11 with its "For T4-11" list). The owner's go (2026-12-02): planned here, then built in steps, one PR a step, each by a fresh session whose brief is cut from its step below.

A plan only. Nothing here is built. What was not verified is said where it stands and gathered at the end.

## The answer in short

- **Three rules.** (R1) The tick's thread calls nothing of a node but its script's members, and no engine API that is the main thread's. (R2) The main thread touches the simulation's objects only while the tick's thread is parked. (R3) The tick's thread writes nothing the frame reads: a view is handed over by the main thread, at the close.
- **A tick is cut in three,** in today's order: the **open** (main thread: input frames, commands, the stop), the **steps** (the tick's thread: `Tick.STEPS`), the **close** (main thread: the views' copies, `ViewLater.run`, `TreeLater.run`, the bodies' places, `ticked`). The main thread draws while the steps run. Nothing else moves.
- **The two threads meet only at the open and the close,** with the tick's thread parked. No lock is held while either works; no buffer is shared while both run.
- **The frame draws the last closed tick:** one tick older than today (16.7 ms), always, while the thread is on. That is the price, and the owner's first question.
- **Pacing is the engine's, as today:** the same physics steps ask for the same ticks. A tick that is late is waited for, never skipped, so the game never runs ahead of its picture and nothing is interpolated that is not today.
- **The worth is narrow.** It wins where the tick fits a frame but the tick and the view together do not (the 4p fight: 9.0 + 11.8 ms). It wins nothing in ordinary play and, by the plan's old numbers, little at the stress caps (out of date: section 6a). Three gates say stop or go; the first is a measurement before any code. **That measurement is made (2026-12-02, section 6a):** on the owner's PC, headless, the 4p fight is 3.9 + 5.2 ms, and the tick at the desktop's caps is 13.4 ms, under a frame for the first time. Read there; not decided.
- **Fourteen steps, T4-11a to T4-11n.** None needs `native/` as planned. Two need the owner's eyes, and the first is his machine's numbers.

## 1. The model

### Who owns what

| | The tick's thread (the steps) | The main thread |
|---|---|---|
| Runs | `Tick._run_steps`' loop: every area's step, the bodies by actor id | everything else: the engine's frame, Feel, the HUD, audio, the looks, the drawing, input devices, `net/`, menus, loading |
| Owns while the steps run | the simulation's state: the areas, the actor table, the manager's arrays, the bodies' and components' script members, `sim`, the tick's side of each view (`hit_table`, a view's hand-over source) | the scene tree and every node's built-ins, the detached views (`ActorsView`, `BodyView`, `ShotView`, `hit_view`, `SpellsView`, `CombatView`, `RoomGridView`), Feel's and the HUD's state, the frames service's pending commands |
| Tells the other | events kept by `ViewLater`, tree changes kept by `TreeLater`, the views' copies, `TreeLater.on_main` | `InputFrame`s and commands, taken at the open |

The simulation's bodies stay nodes. Their script members are read and written from the tick's thread; their node built-ins (place, children, name, visibility) only from the main thread. Checked in Godot 4.7.2 (a script outside the repository, a node inside the tree, a `Thread`, the debug build):

| From a thread that is not the main one | Godot 4.7.2 says |
|---|---|
| a script member read or written, a script method called, `get`/`set` by name | allowed, no error (this is what every step and `BodyKernel` do). **Corrected 2026-12-02 (probe 2026-12-02):** by name only for a script's member; `get`/`set` by name of a built-in (`get(&"position")`) is refused as the property is |
| `position`, `global_position` read or written; `visible`, `name` written; `get_children()`, `get_node*()`, `set_meta()`; `add_child`, `remove_child` on a node in the tree | **an error naming the node and the function** ("can only be accessed from the main thread", "caller thread can't call"). **Corrected 2026-12-02 (probe 2026-12-02):** `visible` read is refused too (and `rotation`, `modulate`, `z_index`, `global_transform` read); `name` read is allowed. Also refused: `get_child_count`, `get_child`, `has_node`, `get_meta`, `has_meta`, `add_to_group`, `is_in_group`, `queue_redraw`, `process_mode` written, `set_process`, **`get_script()`**, **`get_material()` and `material`** read or written |
| `get_parent()`, `is_inside_tree()`, `process_mode`, `can_process()`, `queue_free()`, `call_deferred`, `SceneTree.paused` read | no error (not proof they are safe: see below). Confirmed 2026-12-02 (probe 2026-12-02); also `get_tree`, `get_viewport`, `get_path`, `get_index`, `is_node_ready`, `is_processing`, and `Callable.call_deferred` (runs on the main thread a frame later) |
| a node built and filled out of the tree (`new`, `add_child`, its place) | allowed, by Godot's own rule. Confirmed 2026-12-02 (probe 2026-12-02), its signals too |
| a signal emitted | its listeners run on the emitting thread. **Corrected by T4-11c (2026-12-02):** only for an object that is no node; a Node in the tree refuses `emit_signal`, `connect` and `is_connected` with the same error, and the signal is not sent (the bus is a Node: section 6, T4-11c "built") **Widened 2026-12-02 (probe 2026-12-02):** `disconnect`, `get_connections` and `has_signal` of a Node in the tree are refused as well; for an object that is no Node all are allowed and every listener (a Node's script method among them) runs on the emitting thread; a `CONNECT_DEFERRED` listener runs on the main thread ([perf-t4-11-signals.md](perf-t4-11-signals.md)) |
| `WorkerThreadPool` group task started and waited for | works. Confirmed 2026-12-02 (probe 2026-12-02) |
| **Added 2026-12-02 (probe 2026-12-02):** a Node in the tree put into a script-typed container (`Array[Actor].append(node)`, `.assign`, `Dictionary[int, Actor][k] = node`) | **refused:** the typed check asks the node's `get_script()`; the array is left without it (errors), the dictionary's write is a script error that ends its function. `Array[Node2D]` (an engine type) takes it, and so does any container for a node out of the tree |
| **Added 2026-12-02 (probe 2026-12-02):** `Texture2D.get_image()` | no error, but the main thread serves it (headless): it returns at once while the main thread runs, and **not while the main thread is parked** (polled 5 s, at the start and at frame 10; it returned as the main thread went on). Not verified with a window |

- The engine's guard is in debug builds. Not verified: that the release templates leave it out (believed, from the engine's source: the macros are under `DEBUG_ENABLED`). So "no error" is a proof only in the editor binary the tests run, and the release build has no guard at all.
- `RenderingServer`: core/README.md ("The render thread") already says main thread only; the desktop draws on a render thread of its own (`project.godot`, `thread_model.render_thread=2`). The tick's thread makes no call of it.
- Resources: loading is thread-safe by Godot's documentation; a resource changed on one thread while another reads it is not. The simulation changes none in a step (not verified by a scan: T4-11c's guard is the check).
- Physics servers and `Area2D` queries: the simulation uses none (0 found: the hits are the manager's and the room grid's own).
- GDScript on two threads: the same loop of array, dictionary and string work on one thread, then on two at once (four runs, a 24-core machine): 44 to 47 ms alone, 45 to 60 ms each together. So two threads of script mostly run side by side; one of the two was up to 28% slower in two of four runs. The game's own loss is not known before gate 2.

### What a step does today that is the main thread's

Counted by a script of the session's (not in the repository): the simulation's folders, `core/sim` and `core/events`, looks left out, lifecycle functions left out as `tests/core/test_tick_nodes.gd` leaves them. A static count, so it holds lines a step never reaches. **The count at run time is T4-11c's guard.**

| Kind | Count, worst files | In a step today? | How it leaves the tick's thread |
|---|---|---|---|
| The tree changed (`add_child`, `free`, ...) | 41: `flow.gd` 9, `tree_later.gd` 9, `actor.gd` 8, `entities.gd` 7, `biome_world.gd` 6 | No, by `test_tick_nodes.gd` (budgets 0 but the actor kit's 7, which build a body out of the tree: `_find_components`, `_apply_data`) and `test_tick_nodes_game.gd`. The world's are `TreeLater.on_main`'s | Stays as built: `TreeLater` keeps them, the close makes them. A node built out of the tree may be built on the tick's thread |
| Nodes looked up | 45: `actor.gd` 14, `tree_later.gd` 7, `flow.gd` 5 | Some: `get_children()` of a body in the tree (`phases.gd` `_restyle`; `prop_body.gd` `fill`), `get_parent()` in `Actor.die`, `_end_possessions`, `parent_xform_now` | T4-11e: a reference kept at set-up (the body's `_components`, its `_play_parent`), as T4-1 to T4-8 did |
| A node's place read or written | 27: `actor.gd` 25 | In a step only through the fallbacks for a body with no id or outside `views_later` (plain bodies, tests' stand-ins); the rest are the close's (`show_places`) and the frame's | T4-11d (the flag by thread), T4-11e (the fallbacks named and counted at run time) |
| A node named (`.name =`) | 20: `entities.gd` 8, `actor.gd` 7 | Out of the tree as a body is made (legal); any on a body in the tree is an error | T4-11e, from the guard's list |
| A drawn property set | 1: `room_fight.gd` (a resource's `scale`) | No | Nothing |
| The looks stepped by a step | 2 places: `Actor.tick_step` without `looks_later` (decoys, which Entities steps; tests), and a local stop's catch-up (`actor.gd`, `step`, `_hold_shown`) | Yes | T4-11e: a decoy's looks are left for the frame as a stepped body's are; the stop's catch-up becomes a mark in the body's view row that the frame's looks pass plays (the ticks before the stop, then the stop's pose) |
| Events sent | 259 `emit` in the simulation | Yes. The simulation's own listeners are right to run there. Feel, the HUD, audio and the looks hear through `ViewLater` (budget 0, `test_view_listeners.gd`). **No test holds the other listeners:** `net/net_play.gd` hears `hub_changed`, `loading_started`, `loading_finished` and the Tick's `ticked` directly; the bots, the save, the story, the menus were not counted | T4-11c counts every listener of a simulation signal whose script is neither simulation nor a guarded view; T4-11e moves each to `ViewLater.hear`; `ticked` is sent by the close |
| Signals connected in a step | 59: `spells.gd` 30, `player.gd` 16 | Some (a caster installed, a seat taken) | Stays: the simulation's own signals, its own thread. Not verified: that connecting is safe while the main thread reads the same signal's connections (only `test_view_listeners.gd` does, in tests) |
| The four flags | `ViewLater.holding`, `TreeLater.holding`, `Sim.stepping`, `Actor.views_later`: static, set by `Tick.run` | Yes, and main-thread code reads them meanwhile: an event the HUD sends during the steps would be kept, appended to the list the tick's thread appends to | T4-11d: each means "the caller is the tick's thread, in its steps". A relay on the main thread is called at once |
| Other static members | about 55 more in the simulation and `core/sim` (`state_walk.gd` 13, `actor.gd` 6, `caster.gd` 3) | Caches filled at first use (`Caster._cache`, `_trials`, `StateWalk`'s, `SimFresh`'s), scratch (`Actor._due_ids`, `Caster._held_scratch`) | T4-11d: each named in a test as the tick's, the frame's, or made before play; a cache both sides fill is filled before play |
| The tree's pause | `SimArea.is_stepped` reads `get_tree().paused` and `process_mode` at every step; `Tick._show_stop` writes it | Yes (read), in `run` (written) | T4-11b: which areas step is worked out by the main thread, at the open and again after an `on_main`'s work (a world swapped mid-steps changes it, and today's loop sees that at its next step); the steps read that list |
| Input | `Frames.tick`: devices, the viewport's mouse, the seats' pivots, the replay, the commands applied | In `Tick.run`, before the steps | The open, main thread, the tick parked. Unchanged |
| `RenderingServer` | 1: `InfusionTable.publish` | Not verified where it is called from | T4-11e: the close's, or the frame's |
| Loading, instancing | `load` 1 (`carriers.gd`, at start), `instantiate` 4 (`flow.gd` 2, `room_contents.gd`, `prop_body.gd`) | Instancing, yes (a spawn enters play out of the tree) | Allowed out of the tree. `look_of`'s first read of a card from the frame is filled before play (T4-11g) |
| Native | `BodyKernel` reads a body by its instance id and gets and sets a member by name | Yes | Allowed (above). `jobs::for_spans`: a second caller while the pool is busy runs its loop on its own thread (`native/src/jobs.cpp`, `run`), so a step and the frame's draw may both call. **Not verified:** that no kernel object keeps scratch both a step and the draw use (T4-11g checks `ShotKernel`'s members). The pool itself is made at its first wide loop with no lock: T4-11g has the main thread make it first |
| A view written by a step | `HitTable.begin_tick` hands the rows waiting to `hit_view`, in the manager's step; `Actor._open_id` writes the new body's view row; `clear` and `begin_run` of the table, Combat, the runtime and the grid hand over where they are called | The first two, yes | T4-11h (R3): the close hands the hit rows; the row of an id as it opens stays, the one exception (no frame reaches that body before the close); the others run at the open or in `on_main`, on the main thread |
| Deferred calls, timers | 1 `call_deferred` (`flow.gd` `_make_current`, a camera, the frame's) | No (`test_sim_rules.gd` forbids them) | Nothing |

### Alternatives rejected

- **The tick running free, the views double-buffered and swapped under a lock.** Several ticks could close between frames, so `TreeLater.run` (whose `add_child` runs the bodies' `_ready`, their looks' set-up hooks and `SimArea.join` on the main thread) would run while the next tick steps; `ticked`'s listeners (`net/`'s sends and hash checks) want the state of exactly their tick; every kept event and hit row would need a queue a tick. It gains only when the tick is slower than the frame, which is when the game is already slow.
- **A hand-over that parks the tick while the view's scripts run.** Rejected by the owner on 2026-12-01 (T4-10): it overlaps the renderer only.
- **Godot's process thread groups for the bodies.** A group's nodes may be touched from its thread, but the engine then orders the work, not `Tick.STEPS`. One clock stays.
- **A lock a view.** Every reader in the frame would take it; the tick would wait on the frame's passes. Parking at two points costs nothing while both work.

## 2. The hand-over

### Where the threads meet

`Tick.run` becomes three functions in today's order (T4-11b), and `run` calls them one after another on the caller's thread, so every test and the web run today's path.

| Part | Thread | What of today's `run` and `_run_steps` |
|---|---|---|
| The open | main, the tick parked | `frames.tick` (the seats' frames built, the commands applied), `_show_stop`, stopped or held decided, `hold_left` counted down, which areas step |
| The steps | the tick's | the loop over `Tick.STEPS` with the bodies, and nothing else. A held tick has none, so it never leaves the main thread |
| The close | main, the tick parked | `frames.stood()` for a stopped or held tick, the views' hand-overs (`SimArea.hands_views`, `Actor.write_views`, `Actors.hand_view`), `ViewLater.run`, `TreeLater.run`, `show_places` (and `places_moved_past`), `sim.tick += 1`, `ticked` |

With the thread on, `Tick.step_physics` (the engine's physics step, main thread) does this:

1. If a tick is in its steps: **wait** for it, then **close** it.
2. `frames.begin_step` (the live replay's feed pumped and this machine's frames sent, as today), which says how many ticks are due.
3. For each due tick: **open** it, hand its steps to the tick's thread; if another is due after it, wait and close first.
4. Return. The last tick's steps run while the frame is drawn.

**The close is only there, in the physics step.** So it never runs inside a frame's passes (the "For T4-11" rule: `Actor.write_view` and `StaffPosesSeen.copy_from` must not run while the looks pass is open), and the views change exactly when the engine's physics fraction starts again, so the shots' drawing between ticks (`update_draw`, `Engine.get_physics_interpolation_fraction()`) keeps its meaning. A close at a drawn frame's start, for displays faster than 60 Hz, would show a tick sooner but make the shots step back; it is an option of T4-11m, not the design.

**One wait, everywhere.** The main thread waits for the tick only through one function, which also serves `TreeLater.on_main`: the tick's thread asks and parks; the main thread does the work inside its wait, or else at its next physics step's start, then lets it go. While it does the work the tick counts as parked (R2's check passes), and the list of which areas step is worked out again after it. A request made while a frame is drawn waits for that frame: the stall core/sim/README.md already names. `on_main` has one caller, Flow's `_swap_world` (`flow.gd`). Quit, a snapshot, the loading screen and a test all wait through the same function, so the two threads never wait on each other.

### What is copied, and when

- **First (T4-11h to T4-11k): at the close, on the main thread, by the hand-overs as they are.** Every view but the shots' already has its call there (`SimArea.hands_views`, `Actor.write_views`, `Actors.hand_view`); `ShotView.copy_from` joins them (the manager's `hand_views`), and Feel's readers of single shots follow it.
- What that costs the main thread a tick, as measured by T4-10 (GDScript, whole): the bodies' rows 1.15 to 1.33 ms at 204 bodies (5.9 to 6.8 us a body); the shots 80 to 137 us at the cap of 6,000; `SpellsView` 48 us with 64 beams; `Combat.hand_view` 19 to 21 us; `RoomGrid.hand_view` 8 to 10 us; `ActorsView` 4.5 us; the wound rows about 5 us a winding cast; the hit table a swap (6 us) for a frame's first tick, 0.86 us a row for its second and third. About 1.4 to 1.6 ms at the stress crowd, nearly all the bodies' rows; about 0.3 ms at 50 bodies.
- **Then, if gate 2 says the close is too dear (T4-11l): the copies move to the tick's thread.** It fills back buffers after its steps, which no frame reads; the close only swaps (as `HitTable.hand` swaps its columns today). A view keeps its identity and its readers; its arrays change places. What is the frame's own stays the close's work: the tick's seconds added to a body's `_look_time`, and `StaffPosesSeen` put in place.
  - **The bodies' rows become columns** by actor id, written by `Actor.write_view` into the back columns: 204 objects of 40 members cannot be swapped cheaply, and columns can. This is the decision between "a native copy" and "dirty rows": **neither first.** Dirty rows save nothing in a fight (every awake body is stepped). A native copy would read each value off a component by name (about 40 a body), which is not known to be faster than the 6 us it replaces, and needs the three libraries rebuilt. Moving the same GDScript to the thread that has time to spare costs the main thread nothing.
  - **The shots:** `copy_from` as it is, on the tick's thread, into a back `ShotView`'s arrays. A native copy of the slots below `_high` only if the tick's thread itself is short (100 us of 9 ms is not).
  - `ActorsView`, `SpellsView`, `CombatView`, `RoomGridView`: the same, their arrays swapped.
- **The draw log.** A detached view's log grows while no frame takes it (a loading screen, a window not drawn). The close takes it past `ShotDrawLog.MOST_HELD` rows (`ProjectileDraw.take_log`, the frame's side, on the main thread), where the manager's step takes it today while attached.

### Moments

The 60 allowed reads run inside the steps, on the tick's thread, as their events are sent (`ViewLater.hear_at`'s moment): they read the simulation as it is then, which is why they may stay. They are functions of view scripts, and the frame may be writing its view's members meanwhile, so the rule is theirs to keep: a moment reads the simulation and members of its view set only at set-up (its services); it reads no other member of its view, writes none and calls no node built-in. T4-11f adds that to the guard (`tests/support/view_reads.gd`, `moment_problems`). Their kept values are handed to the listener at the close, on the main thread.

Moments that are not moments yet (T4-11f): a cue's shot's tag (`FeelCues.play_cue`) and its caster's anchor (`Spectacle.play_stream_part`) when the cue is played inside a tick, and a lane for a wind-up that ended in the tick it began or was kept through another cast of its staff. Each is handed its values as the event is sent, as `FeelCues.anchor_of` is.

### Laying a biome or a room

Decided 2026-12-02: the places (59 reads) and the walls' set-up readers stay direct reads, on the rule that laying runs only while no frame draws. With the model above that is: **a laying runs on the main thread with the tick parked** (a world swapped, through `TreeLater.on_main`; a run begun at the open). T4-11i makes it hold:

- A debug check in the grid's laying functions (`add_place`, `add_wall`, `cut`, `add_mouth`, `wall_outside`, `set_holes`): called on the main thread, the tick parked, or an error. Not verified: that every caller is already there. `BiomeWorld._lay_now` and Flow's room set-up are in `test_tick_nodes.gd`'s `ON_MAIN` list, which says they run outside the steps or inside `on_main`; how a piece laid as play goes on reaches `_lay_now`, and the manager's `set_walls` and `set_holes`, were not traced. The check finds any that is not.
- The three set-up readers (`MouthLooks._find`, `PartyMapView.floor_of`, `Spectacle._fit_marks`) read at the laying, in the handler of its event (heard at once inside `on_main`), not in the first frame after it: by that frame the steps run again and a door (`lock_doors.gd`, `gather_doors.gd`: `shut_mouth`) may write the room's mark of a mouth's cell.
- `void_edges.gd` reads a wall's byte every frame, whose low bits the solid shots' counts write each tick. It gets **a grid of its own that only a laying writes:** one answer a cell, "a room's wall that is no mouth", kept by the one writer of the marks (`RoomGrid._change_marks`) and read through `RoomGridView`. A door writes mouth cells only, which it leaves out, so no step writes it. A byte a cell (0.75 MB at 750,000 cells), written at layings, never copied.

### Between ticks, snapshots, pausing, loading, quitting, a crash

- **Between ticks** (an id opened or closed by `TreeLater.run` after the hand-over, a seal or a door changed by a set-up outside the steps, rows written by hand): the tick is parked then, so whatever changes the simulation outside the steps hands the views over again at once (the tables already do in `clear`, a run's start and a restore). T4-11h: the close hands over after `TreeLater.run` as well when it opened or closed an id. A node freed meanwhile answers null, as today.
- **Snapshots** are taken and restored on the main thread with the tick parked (`net/` on `ticked`, tests between ticks); the restore's caller hands over last, as T4-10c left it. A debug check says so (T4-11f).
- **Pausing.** The stop is the simulation's state; `Tick._show_stop` writes the tree's pause at the open, on the main thread. A tree paused while the sim is not stopped runs no tick, decided in `step_physics`. A hold runs the open and the close with no steps.
- **The loading screen** (`core/loading`, last autoload): a world is built inside `on_main`, the tick parked for its whole length. Frames go on drawing the loading screen from the views as the last close left them.
- **Quitting.** The Tick has no `_exit_tree` today; T4-11j gives it one, which lets the steps in hand finish through the one wait (an `on_main` asked meanwhile is served, as ever) and then ends the thread. Not verified: what of the tree is already gone when an autoload's `_exit_tree` runs; T4-11j's test quits while the steps are open and while a world is swapped. A run left for the menu is a command (the open).
- **A crash in the tick's thread.** A script error in a step ends that function and the steps go on, as on the main thread today; the error log shows it. A hard crash ends the process, as today. A step that never returns hangs the main thread at its next wait, as today. A thread that will not start (`Thread.start` returns an error): it is started before any view is detached, so the game stays as it is today for the session, one thread and attached, with a warning.

## 3. Determinism and online play

- **The thread changes when the steps run, never what they compute.** The open, the steps and the close are today's code in today's order; the open and the close run with the tick parked; the steps read only what the open wrote and write only the simulation. Input is applied at the open. No step reads real time (`test_sim_rules.gd`).
- **Held by:** `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd` as they are (they call `Tick.run`, one thread), and a new test (T4-11k) that plays the recorded games with the thread on and compares the whole state's hash every tick with a one-thread run.
- **Pacing.** The engine's physics steps ask for ticks as today (`max_physics_steps_per_frame=3`, `Frames.begin_step`); the thread runs them. If the thread falls behind, the main thread waits at its next physics step: the frame takes as long as the tick, as today but without the view's time on top. No tick is skipped; the picture never runs ahead; a frame with no new tick draws the same views again (the shots still by `Engine.get_physics_interpolation_fraction()`, the looks by frame time, as today on a display faster than the tick). **No interpolation is added.** The bodies have none today and get none.
- **Lockstep.** `net/` stays on the main thread and knows nothing of this. A guest's `begin_step` pumps its feed and sends its frames at the physics step, the tick parked; its catch-up ticks (up to 3) are each opened, waited for and closed in turn. The host's order is the open's. Input delay (`NetDelay`) is counted in ticks and is unchanged. **One thing moves:** `ticked` is sent by the close, so the host's `after_tick` sends a tick's frames up to one tick later than today (at the next sync point, not right after the steps). Not measured. T4-11m measures it with `tools/online_pair.sh`; if `D` rises, the fix is the host sending a tick's frames at its open, a change in `net/` and the Tick's signals, planned then.
- **The hash checks** (`NetChecks`, on `ticked`) read the state at the close, parked: the same state as today.

## 4. Platforms and the switch

- **Desktop only.** The web never starts this thread: its build is threaded, but its threads are a fixed pool of workers made before the game starts (native/README.md, "How many"), and a thread asked past them never starts while the main thread waits for it. The web runs `Tick.run` on one thread with every view attached, nothing copied. That path is today's, stays the reference and the fallback, and is what every test runs unless it asks otherwise.
- **Three modes** of the Tick (`core/sim`, a new `tick_thread.gd`): **one thread** (attached; the web, the tests, the fallback); **waited** (the steps on the thread, the main thread waiting for them: no two threads ever run at once, so it is safe from T4-11c on and is what the guard plays; a test's hook parks a step so the main thread can act while the steps are open); **threaded** (the main thread goes on).
- **The switch is a machine setting,** as `native_threads` is: never a `SessionRules` field, since it does not change the game (the hash test is the proof) and two machines of one online game may differ. Off by default until gate 2 and the owner's playtest. Set by a command-line argument, the settings file and, from the day the thread exists (T4-11j), a line of the settings menu marked experimental (the owner, 2026-12-02: "In the menu from the start"). Read once at start: the mode never changes in a run, so the menu's line takes hold at the next start and says so.

## 5. The worth of it

From perf-plan.md's own tables (headless, x86, a cloud container of 4 vCPUs, before T4 and C6 were finished). **Measured again on 2026-12-02 (T4-11a): section 6a,** on the owner's PC, where the 4p fight is S 3.9 + V 5.2 and the desktop's caps S 13.4 a tick. The table below is the old one, kept to read the plan by:

| Scene | The tick S | The view V | Today | With the thread | |
|---|---|---|---|---|---|
| One player, no foe | 1.6 | 4.4 | 6.0 ms | 4.4 + the close | Nothing won; a tick of latency paid |
| The 4p apart equal fight | 9.0 | 11.8 | 20.8 at one tick a frame; 25.6 by the catch-up model (39 fps) | 11.8 + the close | The case it is for |
| The same after changes 1 to 3 (the plan's estimate) | 6.5 | 8.3 | 14.8 | 8.3 + the close | Fits already; the thread buys room for the renderer and slower machines |
| The desktop's caps (200 foes, 6,000 shots) | 24.9 (later runs: 13 to 18 for the timed steps) | 5.5 | 103.9 at three ticks a frame | at most V less a frame | The tick alone does not fit 16.7 ms. A few percent (out of date: measured on 2026-12-02 it fits, section 6a) |

- **11.8 ms is a ceiling, not a forecast.** The close stays on the main thread: the copies (0.3 ms at 50 bodies, 1.4 to 1.6 at 204, until T4-11l), `ViewLater.run` (the views' handlers of a tick's events: not measured apart), `TreeLater.run`, `show_places`. And two threads of script may slow each other (above).
- **The price:** one tick of latency while it is on; the copies; a second way for bugs to hide.

**The gates.**

- **Gate 0, T4-11a, before any code of the thread:** S, V and the close's parts measured on today's main in the 4p fight, in ordinary play and at the desktop's caps, headless by the session and then by the owner on his machine with its GPU. The number to read them by is S + V at or under 12 ms in the 4p fight (a 60 Hz frame less about a quarter for the renderer; the owner may name another). **It decides nothing by itself** (the owner, 2026-12-02, Q4: "Lets discuss this if it happens"): the numbers are in section 6a, they are discussed with him, and nothing else of this plan is built before his word.
- **Gate 1, after T4-11i (the cost):** every view detached on one thread. The whole suite green that way; the per-tick hash equal; the drawn frames' hash trace equal; the close's cost within what T4-10 measured (1.6 ms at 204 bodies) and no pass of the frame slower beyond the spread.
- **Gate 2, after T4-11k (the win):** the 4p fight with the switch on and off, alternating, three runs each, headless and on the owner's machine. Go if the frame's mean and p95 fall by 20% or 3 ms (decided, Q3), the hash is equal every tick, ordinary play is no slower than 0.3 ms a frame, and the error log is empty. Else no-go.
- **Kept on a no-go at gate 1 or 2** (what is built by then, each worth having with no thread): the Tick in three parts, the waited mode and its guard (a step calls nothing of the main thread's), the listeners' guard, the flags by thread, the statics named, the moments' rule, the laying's check, the void's grid, the detached mode as a test of the views. The threaded mode, if built, stays off or is taken out in one PR.

## 6. The steps

One PR a step, each from the latest main, each leaving every test green on one thread. "Start" names files to read first, not all a step touches. No step changes simulation state, a hash or a snapshot; one that would has gone wrong. Fourteen steps, not twelve: the review of this plan split three that were each two PRs.

1. **T4-11a, gate 0: today's numbers.** *The owner's run.*
   - Goal: no game code. S (the tick's steps), V (the frame's view work) and the close's parts apart (the hand-overs, `ViewLater.run`, `TreeLater.run`, `show_places`) measured on today's main in "4p apart equal" and "1p near" (`tests/benchmark/play_frames.gd --only="1p near,4p apart equal"`, bench/benchmark.gd's labels) and at the desktop's caps (the stress benchmark, `--only=desktop`), headless, alternating, three runs. If the close's parts are not timed apart, the PR adds that timing to the benchmark alone (`Tick.profile_steps` is the pattern).
   - Not to touch: anything but `bench/`, `tests/benchmark/` and this file.
   - **Measured 2026-12-02: section 6a** (the tables, the tick's and the view's top costs, gate 0 read and not decided, the other levers). The plain benchmarks and a patch kept out of the tree were enough: the PR adds no timing, and mends the hub storm's start where the hub loads over frames (`tests/benchmark/hub_storm_runner.gd`).
   - Proof: the numbers written beside the old ones (section 6a; section 5 points there). **Then stop and ask:** the session's numbers are headless; the owner runs the same two scenarios on his machine with its GPU, and Q4 is answered before T4-11b starts.
   - Leaves: the numbers, for the owner's word (Q4). Nothing else is built before it.
2. **T4-11b, the Tick in three parts.**
   - Goal: `Tick.run` cut into `open`, `steps` and `close` as section 2's table says, called in order on the caller's thread: no behaviour changed. Which areas step is a list worked out by the main thread (at the open; again after an `on_main`'s work), so the steps' loop reads no tree pause and no `process_mode`.
   - Start: `core/sim/tick.gd` (`run`, `_run_steps`, `step_physics`, `_show_stop`), `core/sim/sim_area.gd` (`is_stepped`), `core/sim/tree_later.gd` (`on_main`).
   - Not to touch: any area's step; `net/`; the views.
   - Proof: `test_tick.gd` (the order of the three parts; a held and a stopped tick; an area turned off inside an `on_main`), `test_world_swaps.gd`, the determinism and snapshot tests; the stress benchmark within its spread.
   - Risk: low. Leaves: the seam the thread is put in.
   - **Built 2026-12-02.** `Tick.open`, `steps` and `close` (core/sim/tick.gd), `run` the three in order; `SimArea.may_step` is the node's half of `is_stepped`, asked at the open and after an `on_main`'s work (`TreeLater.after_main`), and an area's `ticking` is still read in the loop (its own member, no node's). Differed from section 2's table: `frames.stood()` stays where it was, after the hand-overs and the places of a stopped tick, not first in the close (today's order kept); a held tick's close hands nothing over, as before; the steps' four flags are set and ended by `steps`. Leaves for T4-11c: the bodies' step still asks each body `is_inside_tree()` and `can_process()` (the guard's to count, T4-11e's to move); `after_main` must be called by the main thread inside the one wait; `open` builds the steps' order, so an area joined mid-steps is found at the next open, as before. Measured headless on main 30ad008b (the stress run's fixed seed), under the shared lock; before is main's three `core/sim` files. The 4p fight, three runs a side, alternated: the tick 3.71 to 3.91 ms before, 3.73 to 3.80 after (frame 10.11 to 10.62, 10.19 to 10.44): level. The desktop's caps, two sets. The first (three pairs, before then after each time): the tick 12.68 to 13.38 before, 13.01 to 13.57 after, and the frame's p95 64.3, 68.4, 72.3 before, 74.3, 73.0, 73.6 after: every after above every before, with the before runs rising run by run. The second (eight runs in the order A B B A A B B A, so each side is first and last equally): p95 67.0, 66.2, 70.8, 72.6 before and 69.9, 67.6, 74.6, 72.1 after; frame avg 56.8, 55.7, 58.3, 61.2 before and 56.3, 57.6, 58.6, 58.5 after; the tick 12.78, 12.73, 13.18, 13.82 before and 12.95, 13.18, 13.13, 13.10 after; `bodies` 6.70, 6.70, 6.97, 7.32 before and 6.84, 6.79, 6.80, 6.79 after. The sides overlap with no order by side, and the runs get slower as a set goes on, whichever side they are: the first set's p95 was its order, not the change.
3. **T4-11c, the thread, the waited mode and the inventory as a guard.**
   - Goal: `core/sim/tick_thread.gd`: the thread (made once, parked on a semaphore), the one wait, which serves `TreeLater.on_main`, "is the caller the tick's thread in its steps", and a test's hook that parks a step so the main thread can act while the steps are open. The waited mode: `Tick.run` hands the steps to the thread and waits. The guard, `tests/core/test_tick_thread_guard.gd`: the recorded game of `test_tick_nodes_game.gd` and the four-bot smoke run played waited, counting by script and function (a) every engine error of the thread guard (a `Logger`, as `bench/error_log.gd` is) and (b) every listener run on the tick's thread whose script is neither simulation nor a view `test_view_listeners.gd` holds. Budgets: today's counts, each named.
   - Start: `core/sim/tick.gd`, `core/sim/tree_later.gd`, `tests/core/test_tick_nodes_game.gd`, `tests/core/test_view_listeners.gd`, `bench/error_log.gd`, `tests/smoke/four_bot_runner.gd`.
   - Proof: the guard; a test of `on_main` asked from waited steps (served, no deadlock); the suite on one thread as before.
   - Risk: low to middle (the first thread; nothing in the game uses it). Leaves: the guard's list, which is T4-11e's work.
   - **Built 2026-12-02.** `TickThread` (core/sim/tick_thread.gd): `start` (the thread made once, parked on a semaphore), `hand(steps)`, `wait` (the one wait: until the steps are done, calling meanwhile what the tick's thread asks through `ask_main`, the asker parked), `run` (both), `park` (a test's hook, the same hand-over), `in_steps`, `give_up` (a watchdog's: a wait that will not end returns false, the thread left behind), `end` (the steps in hand waited for, then joined; the Tick's `_exit_tree` and its freeing call it). `Tick.waited` (a member, a test's): `run` hands `steps` to the thread and waits; off, no thread is made. `TreeLater.on_main` asked on the tick's thread hands its whole body to the main thread (the kept calls, the work, `after_main`, so `_mark_may_step` is the main thread's). Proof: tests/core/test_tick_thread.gd (eight tests: the order and the thread of each step, `on_main` served from waited steps, a step parked, a hung step given up in 0.2 s and its Tick ended at once, a Tick leaving the tree or freed joins its thread); every wait in a test is under tests/support/watchdog.gd.
     - **Differed from the plan, 1: the engine refuses more than section 1's table says.** "A signal emitted: its listeners run on the emitting thread" holds for an object that is no node. For a **Node in the tree** Godot 4.7.2 refuses `emit_signal`, `connect` and `is_connected` from another thread as it refuses `get_node` (`emit_signalp`: "The caller thread can't call the function"), and the signal is not sent. **The bus (`Events`) is a Node, and so is every area and body:** with the engine's checks on, no event a step sends is heard by anyone, the simulation's own listeners among them. So the waited mode has two forms. `Tick.waited` turns the engine's checks off for the tick's thread (`Thread.set_thread_safety_checks_enabled(false)`, called by that thread; `TickThread.checked`): the main thread is parked for the whole of the steps, so the calls are as safe as on one thread, and **the game computes the same: the state hash is equal at every tick** to the one-thread run (the recorded run's 300 ticks; the four-bot run's about 1,500, the bots winning with an empty log). `Tick.waited_checked` keeps the checks: the game parts at its first refused call (the recorded run at tick 173), which is the inventory below and proves nothing of the game.
     - **Differed, 2: the refused calls are counted by hand, not in the PR's check.** A user `Logger` hears an engine error only when it is also printed (`Engine.print_error_messages` off silences both), and the unit runner fails a file whose log has an `ERROR:` line (ci/build/unit_tests.sh, the owner's). So the guard is two files: tests/core/test_tick_thread_guard.gd (the PR's check, heavy tier, about 50 s: both games on one thread then waited, the hash every tick, nothing logged, (b) the outside listeners by name) and tests/core/tick_thread_refused.gd (by hand, 19 s: both games with the checks on, (a) each refused call by `engine function < script.gd:function`, held by name; it passes or fails by its budgets). When T4-11e has its budgets empty nothing is logged, and it is renamed into the check.
     - **Unsafe even while the main thread waits, left out by the order of the runs:** `Texture2D.get_image()` on the tick's thread never returns while the main thread is parked (headless; traced: a spawned creature's `Actor._set_up` -> `CreatureLook.setup` -> `_put_on_page` -> `TexturePage.regions_of` -> `_image_of`, its first line; the four-bot run hung there at the run's tick 281). A RenderingServer call that answers is the main thread's to serve here. Nothing was routed (the look is T4-11i's): the guard plays each game on one thread first, which makes the texture pages (kept for the game's length), and the waited run reads none. **For T4-11i and T4-11j:** a look's set-up in a step is not only an engine error, it can deadlock against the one wait; not verified on the desktop's separate render thread.
     - **(a) The guard's first counts, the checks on** (a lower bound: a game whose events are refused does less; counts are these runs', the names are held). The recorded run, 300 ticks: 25 call sites, 1,091 refusals. By kind: `get_node_or_null` 602 (`Tick.of` under `Sim.found`, twice a tick: `Cover.step`, `Flow._watch_boss_intro`); `get_material` 301 (`Entities._write_familiars`, each tick, with a script error after it); a node's place read or written 105 (`Face._follow` 99, `Actor.parent_xform_now` 6); `emit_signalp` 39 at 11 sites (`flow.gd` 4 sites 14, `map_teleport.gd` 8, `face.gd` 6, `gather_doors.gd` 3, `rewards.gd` 4, `cover.gd` 2, `inventory.gd` 2); `connect` and `is_connected` 16 each (`Mover.attach` 9, `Caster.attach` 4, `Actor._listen` 3: a body set up in a step); a look redrawn 12 (`CreatureLook._hop`, `Face.step`). The four-bot run, its hub's 600 frames: 22 sites, 3,756 refusals: `get_script` 1,200 (`RoomContents.with_role`, twice a tick, with two errors after each), `get_node_or_null` 1,200 (`Tick.of`), `get_material` 600, `emit_signalp` 756 at 19 sites (`AIBrain.look_harm` 659; then `spell_strikes.gd` 18, `items.gd` 16, `spray.gd` 16, `combat.gd` 12, `rewards.gd` 8, `spell_casts.gd` 6, `prop_state_triggers.gd` 6). Worst scripts over both: `tick.gd` (`of`) 1,802, `room_contents.gd` 1,200, `entities.gd` 901, `brain.gd` 659, `face.gd` 111. 42 distinct sites over both runs, 27 of them an event sent.
     - **(b) The outside listeners run on the tick's thread** (the checks off): the recorded run 1 (`room_entered -> input_manager.gd._on_room_entered`); the four-bot run 5 (that one; the runner's own `room_entered`, `room_cleared`, `spell_cast`, 56 times; `rewards_waiting_changed -> bot.gd._on_rewards_waiting_changed`). `net/`'s three were not in these games (no session).
     - **What T4-11d must know.** `TickThread.in_steps()` is the question (true only on a tick's thread from `hand` to the steps' end, also while the main thread serves its ask); on one thread it is always false, so the four flags still need their own word there. `TickThread.park(work)` in a step runs `work` on the main thread with the steps open: the proof's hook. A static of `TickThread` (`_open`, `_open_id`, `_kept`) is the machinery's, written only with the tick's thread parked.
     - **What T4-11e must know.** Its list is tests/core/tick_thread_refused.gd's two budgets (run it by hand; each new site prints its backtrace). Over 20 sites, so by the plan's rule the brief is cut in two before the session starts; **and its largest part is not in the plan: every event a step sends through a Node.** 27 of the 42 sites are `emit_signalp`, and the count is a lower bound (a fight's events are mostly unsent in a parted game). Moving them site by site does not end: the bus itself must stop being a node the tick's thread calls (its signals on an object that is no Node, or the events kept by the tick's thread and sent at the close), and the same for the bodies' and areas' own signals (`Inventory`, `Rewards`, `Items`, `Combat`): **an owner's question, below.** `Tick.of` (`get_node_or_null("/root/Tick")` under `Sim.found`) is asked twice a tick in steps: a reference kept at set-up. With the checks on, a refused call hands back null or zero and the game goes on wrongly, so T4-11j's "empty error log" is also its proof that the game is the same.
     - **Measured** headless on 3936f1f6 (main e5661a1b merged in; before the review's fixes, which change neither file but one test in the Tick's `_notification`), under the shared lock; before is main's `tick.gd` and `tree_later.gd`; eight runs a benchmark in the order A B B A A B B A (A after). The waited mode is off in the game, so it must cost the same, and does. The 4p fight ("4p apart equal"): the tick 4.20, 4.20, 4.18, 4.23 ms before and 4.54, 4.13, 4.11, 4.16 after (the 4.54 is the set's first run); the frame's avg 10.38, 10.39, 10.34, 10.50 before and 11.28, 10.25, 10.23, 10.33 after; p95 13.69, 13.90, 13.33, 13.58 before and 15.39, 13.36, 13.25, 13.23 after. The desktop's caps: the tick 12.60, 12.55, 13.27, 12.92 before and 13.48, 12.90, 12.57, 12.90 after; `bodies` 6.78, 6.69, 6.93, 6.68 and 6.88, 6.85, 6.73, 6.78; the frame's avg 55.2, 54.9, 59.5, 57.7 before and 59.7, 56.4, 55.1, 56.5 after; p95 64.9, 63.5, 75.0, 66.7 and 71.3, 66.7, 65.9, 65.7. The sides overlap with no order by side. **The hand-over's own cost, for T4-11j** (`tests/benchmark/tick_thread_cost.gd`: a Tick with three empty steps, plain and waited in turns, 20,000 ticks each way, twice): a plain tick 4 to 5 us, a waited one 41 to 42 us: **37 us a tick** (median; mean 39 to 41) for the two posts, the two waits and the thread woken and parked.
     - **The signals, as facts for the owner's question (a spike, 2026-12-02):** [perf-t4-11-signals.md](perf-t4-11-signals.md): the inventory, the probe of every row of section 1's table, option A's size (two PRs, no emit or connect line changed for the bus), and what the non-signal refusals need.
4. **T4-11d, the flags and the statics by thread.**
   - Goal: `ViewLater.holding`, `TreeLater.holding`, `Sim.stepping` and `Actor.views_later` hold only for the tick's thread in its steps (asked of `tick_thread.gd`); a relay or a tree change made by the main thread meanwhile is made at once, never appended to the tick's lists. Every static member of the simulation's folders and `core/sim` is named in a test as the tick's, the frame's, or made before play; a cache both fill is filled before play; a new one fails until named.
   - Start: `core/sim/view_later.gd` (`relay`), `core/sim/tree_later.gd`, `core/sim/sim.gd`, `gameplay/actor/actor.gd` (`views_later`, `_due_ids`), `gameplay/actor/caster.gd` (`_cache`, `_trials`), `tests/core/test_state_declared.gd`.
   - Proof: with T4-11c's hook, a step parked: the main thread sends an event a view hears and frees a node, both made at once, the tick's kept lists whole; the suite. `Actor.set_place` and `ViewLater.relay` timed (hot paths).
   - Risk: low to middle. Leaves: nothing.
   - **Built 2026-12-02.** Each flag stays the Tick's plain word (tests set them by hand; on one thread it holds for whoever asks, as before) and has beside it **whose it is**: `ViewLater.holding_for`, `TreeLater.holding_for`, `Actor.views_later_for`, a thread's id or `ANYONE`. `Tick.run` tells all three (`Tick._flags_for`, the thread's `TickThread.id()`) on the main thread before it hands the steps over and puts them back to anyone's once its wait is over (given up or not), so the tick's thread writes none of them and no other thread finds a flag on and anyone's. `ViewLater.held()` and `TreeLater.held()` are the questions (the flag, and the caller is its thread); `TreeLater`'s four changes and `Actor.enter_play`/`leave_play` ask them, `ViewLater.relay`, `Actor.set_place`, `set_local_place` and `_parent_xform` ask the same written out. `Sim.stepping` has no word of its own: its one reader (`Actor.enter_play`) is behind `TreeLater.held()`. Proof: tests/core/test_tick_flags.gd (five tests, the steps waited: a parked step's main thread sends an event, frees, adds and removes a node and moves a body, each made at once, the tick's kept lists whole and made in order at the close; the flags the tick's thread's in waited steps and anyone's on one thread; `on_main`'s work; steps given up), failing with `_flags_for` taken out; tests/core/test_statics_named.gd (five tests), failing for a static added, a writer left out of a BEFORE line and a game script setting a switch. The guard (test_tick_thread_guard.gd) equal at every tick at the runner's `--fixed-fps 60` (three runs). **Without it the four-bot game is not always the same twice, on main too:** by hand with no fixed fps, main's six files logged a look's `add_child` and `move_child` in a step in 3 runs of 3 (`StaffLook._make_ghosts`, `staff_look.gd:517` and `519`, under `Actor.tick_step`: a site for T4-11e that the fixed-fps runs never reach) and parted in 1 of them (tick 270); this step's parted in 5 of 6 (tick 142 three times, 153, 270: the last "in Spells, Items, actor 2", main's tick), with those errors in some. Not explained: the rate differs on few runs, and why the bots' game depends on the frames was not traced.
     - **Differed from the plan, 1: asked of the flag's own class, not of `tick_thread.gd`.** `TickThread` is asked its id once a tick, by the Tick. A call of it, or a read of a member of it, from the hot paths cost 0.14 us each (GDScript: another class's static is found by name), 0.29 us a move of a body in a step; a member of the flag's own class costs 0.03 to 0.05.
     - **Differed, 2: `on_main`'s work is the steps' own.** The main thread does it in the parked asker's place, so for the whole of `on_main`'s body (the kept calls made, the tree's changes, the work) the flags are the main thread's (`TreeLater.flags_to`, the Tick's `_flags_for`, set for threaded steps): `ViewLater.holding` and `TreeLater.holding` are lifted there as ever, and `Actor.views_later` holds, so a body placed there writes its row alone by its row's kept transform, as on one thread. Without it the work would set the node and read the parent's transform as it is now, which is another sum where the parent has moved in these steps. Not seen to differ: the guard's two games are equal either way (run with `flags_to` never set); it is kept by the reasoning and by its test. Only what the main thread does **beside** the steps (`TickThread.park`, a drawn frame from T4-11j) is made at once.
     - **The hot paths** (tests/benchmark/tick_flags_cost.gd, new: 200,000 calls, the lowest of 7 rounds, the loop taken off; three runs a side in the order A B B A A B, under the shared lock; us a call, before then after). `ViewLater.relay` heard at once 0.67, 0.67, 0.68 and 0.68, 0.68, 0.67; kept 1.07, 1.07, 1.10 and 1.15, 1.11, 1.11 (**+0.01 to +0.08 by pair, about +0.04**: one more member read). `Actor.set_place` setting the node 1.16, 1.17, 1.18 and 1.22, 1.23, 1.19 (+0.03 to +0.05; outside the steps); writing the row alone, the steps' way, 0.72, 0.72, 0.73 and 0.56, 0.57, 0.55 (**0.16 less**: `_read_back` reads its row's transform itself, where it called `_parent_xform`, which asked the flag again; the same sums).
     - **The statics: 70, by kind** (`STATICS` in the test; a new one fails with its file and the fix). **The tick's, 45:** `ViewLater`'s 6, `TreeLater`'s 12, `Sim`'s 2, `TickThread`'s 3 (the hand-over's), `SimFresh`'s 2 and `StateWalk`'s 13 (filled by a walk: a run's start, a snapshot, the hash), `Actors.node_places_read`, `Actor.views_later` and `views_later_for`, `Caster`'s 3, `AIBehaviours._all`. **The frame's, 13:** `SessionRules._machine`, `ProjectileManager._head_mesh`, `ShaderWarmup`'s 3, `InfusionTable`'s 2, `Actor._due_ids` and `_due_seconds`, `EliteLook._rings`, `Face`'s 2, `StaffLook._chevrons`. **Made before play, 12:** `DMath._kernel` and `WallSlide._kernel` (taken as the script loads; `use_native` a test's), `CardLook.PLAIN`, `Carriers._shared` and `_none`, the switches `StaffCompiler.keep_wasted`, `StaffPoses.looks_native`, `Actor.looks_native`, `AIController.think_every` (written by tests alone: no menu sets one, so T4-11g has no static switch to apply at the open), `Actor._NO_CELL_POINTS` and `_NO_CELL_COUNTS`, `Entities.found`.
     - **Differed, 3: no cache had to be filled early or split.** `Caster._cache` and `_trials` are filled only by the simulation (`_install`: a body's set-up, a build's command at the open, a step; `sense_of_build`: `PickUp`'s think), and no view asks a caster for a build: the tick's as they are. `Carriers._shared` is the one cache both sides read and would fill at first use; the Spells autoload's set-up already fills it (`register_bodies` reads every card's carrier), and the test holds it full with the autoloads ready (`FULL_AT_BOOT`).
     - **Eight frame's statics are still written in a step** (`OWED` in the test, each with its step): `InfusionTable.published` and its version (T4-11e: `publish` in a step), `EliteLook._rings` (T4-11e: a look a step steps), `Face._shared` and `_shared_page` (T4-11i: a look set up in a step), `ProjectileManager._head_mesh` and `ShaderWarmup._wanted`, `_wanted_how` (T4-11g: a batch made for a body registered in a step). They could not be filled early inside this step's files. Whoever moves the writer takes the line out of `OWED`.
     - **Measured** headless on 3a25cb91 (main 50232bd9 merged in; before the review's fixes, which change no hot path), under the shared lock; before is main's six files (`core/sim/sim.gd`, `tick.gd`, `tick_thread.gd`, `tree_later.gd`, `view_later.gd`, `gameplay/actor/actor.gd`); eight runs a benchmark in the order A B B A A B B A (A after). The machine was about twice as slow as at T4-11c's runs (other sessions at work), both sides alike. The 4p fight: the tick 7.60, 7.69, 7.79, 7.60 ms before and 7.79, 7.65, 7.70, 7.68 after; `bodies` 4.56, 4.58, 4.63, 4.54 and 4.61, 4.58, 4.60, 4.57; the frame 20.55, 20.99, 21.57, 21.01 and 21.31, 20.74, 21.09, 21.05; p95 25.88, 27.31, 27.71, 26.79 and 27.42, 27.28, 27.10, 26.57. The desktop's caps: the tick 25.53, 25.39, 26.01, 26.55 before and 24.89, 26.61, 26.30, 24.93 after; `bodies` 13.79, 13.64, 13.98, 14.34 and 13.41, 14.26, 14.20, 13.38; p95 135.4, 133.0, 132.3, 136.8 and 130.6, 137.3, 135.8, 128.9. The sides overlap with no order by side.
     - **What later steps must know.** (1) A new reader of a flag on a thread that may not be the steps' asks `held()`; `gameplay/flow` still reads the bare `TreeLater.holding` in four places (`Flow._world_only_outside`, `_finish_intro`, `BiomeWorld.clear`, `_lay_now`), each the simulation's own, right on the tick's thread and inside `on_main` (lifted there). (2) `TreeLater.in_play`, `is_gone`, `waiting` and the kept lists are the tick's: a frame asks none of them (T4-11f's check). (3) **For T4-11j:** `TreeLater.holding`, `Actor.views_later`, `Sim.stepping` and the three `_for` words are written by the tick's thread as its steps begin and end, while a frame may read them: plain values read racily, each answer right either way (a frame that finds the flag off, or on and another thread's, acts at once), but no lock; the hand-over could set them on the main thread instead. `StateWalk`'s and `SimFresh`'s caches are the tick's only while every walk is the main thread's with the tick parked (the hash at `ticked`, a snapshot): a hash moved off the close would share them. `WallSlide._kernel` is one native object both the steps (`walk`) and the looks pass (`looks_due`) call: its own scratch is T4-11g's, with `ShotKernel`'s. (4) The guard run by hand needs `--fixed-fps 60` (above).
5. **T4-11e, a step calls nothing of the main thread's: the guard to 0.**
   - Goal: every entry of T4-11c's guard moved. Known already: the looks a step steps itself (decoys' `tick_step`; the local stop's catch-up, which becomes a mark in the body's view row the frame's looks pass plays); `get_children()` and `get_parent()` of a body in play (`phases.gd`, `prop_body.gd`, `Actor.die`, `_end_possessions`, `parent_xform_now`); names set on a body in the tree; `InfusionTable.publish`; the listeners outside the views (`net_play.gd`'s three, through `ViewLater.hear`). If the guard lists more than about 20, the brief is cut in two by area before the session starts (the actor kit; the rest), not by the session.
   - Start: the guard's output; `gameplay/actor/actor.gd` (`step`, `tick_step`, `die`), `gameplay/ai/entities.gd`, `gameplay/actor/phases.gd`, `gameplay/actor/body_view.gd`.
   - Proof: the guard's budgets 0; `test_tick_nodes.gd`'s actor budgets lowered with it; the stop's pose compared on the looks' nodes with today's; the determinism and snapshot tests.
   - Risk: middle. The stop's pose may show a frame later than today. Leaves: R1 held by a test.
6. **T4-11f, the main thread's check and the moments' rule.**
   - Goal: (1) the debug check of R2, nothing in release, at the simulation's doors (`Events.apply_command`, `Tick.begin_run`, `SimArea.join`, `Sim.chance`, the actor table's open and close of an id, the manager's spawn and `clear`, the runtime's cast, `Snapshot.take` and `restore`): called by the main thread while the steps are open, and not inside an `on_main`'s work, is an error with its stack. (2) The moments' rule in `tests/support/view_reads.gd` (`moment_problems`): a moment and a moments' helper read the simulation and members of their view set only at set-up; they read no other member of the view, write none and call no node built-in. (3) The moments that are not moments yet (a cue's tag and anchor, the lanes' cancelled and kept wind-ups).
   - Start: `tests/support/view_reads.gd`, `gameplay/feel/feel_cues.gd`, `feel_casts.gd`, `feel_hits.gd`, `spectacle.gd`, `lanes.gd`, `core/sim/tick_thread.gd`.
   - Proof: with the hook, each door called from the main thread in a parked step gives its error, and inside an `on_main` none; the view guards with a mutation check of the new rule. **The check is silent in the waited mode by its nature** (the main thread waits there); it has teeth from T4-11j on.
   - Risk: low. Leaves: R2 checked where it can be without a sanitizer.
7. **T4-11g, what the frame and the steps still share.**
   - Goal: `tail_births_on`, `tail_births_cap`, `tail_thin_most` told to the manager at the open; the draw log taken at the close past its bound, never in a step; `register_body`'s resizing of the drawing's arrays and the batch nodes' catch-up at the close; `light_rows` a buffer the frame owns; `look_of` filled for every card before play; a machine setting whose setter writes a simulation object from a menu (`native_threads`, and the static switches found by T4-11d) applied at the open. `ShotKernel`'s members read for scratch a step and the draw share. The native pool is made lazily with no lock (`native/src/jobs.cpp`, `run`): it must be made by the main thread before the tick's thread first steps.
   - Start: `core/projectiles/projectile_draw.gd` (`take_log`, `_lay_end`), `projectile_manager.gd` (`step`, `register_body`, `set_native_threads`), `shot_view.gd`, `native/src/shot_kernel.h` and `jobs.cpp` (read only).
   - Not to touch: `native/`. If the kernel shares scratch, or the pool cannot be made early from GDScript, say so and stop: that is a step of its own with the three libraries rebuilt.
   - Proof: `test_shot_view.gd`, `test_native_kernel.gd`, the view guards (`writes` stays 0); the manager's step and draw timed.
   - Risk: middle (the manager's hot path). Leaves: nothing shared but through the views.
8. **T4-11h, the views detached in the game, on one thread.**
   - Goal: a mode of the game (a test's argument; no menu) in which every view is detached and the tick still runs on the main thread. `ShotView.copy_from` is called by the manager's `hand_views` with the others, and Feel's single-shot readers follow it. R3: a hand-over is the close's. `HitTable.begin_tick` no longer hands rows in the manager's step while a Tick steps it; `clear` and a run's start hand over where they are called, on the main thread; the row a body writes as its id opens stays the one exception. The close hands over again after `TreeLater.run` when an id opened or closed. A debug check: a hand-over called on the tick's thread is an error.
   - Start: `core/sim/tick.gd` (the close), each view's `detach_view` and `hand_view` (`actors.gd`, `projectile_manager.gd`, `hit_table.gd`, `spells.gd`, `combat.gd`, `room_grid.gd`), `tests/core/test_shot_view.gd`, `tests/support/run.gd`.
   - Proof: a test in the PR's check that plays the recorded games attached and detached and compares the hash every tick; the unit suite run detached once locally (`tools/ptest.sh`, said in the PR) with what differed listed.
   - Risk: middle. Whatever T4-10 missed shows here as a wrong picture, not a crash. Leaves: the list of what differed, for T4-11i.
9. **T4-11i, laying, the void's grid, set-up; gate 1.**
   - Goal: section 2's laying rule (the check in the grid's laying functions; the three set-up readers read at the laying's event); the void's own grid through `RoomGridView`; a look's set-up hooks (`face.gd`, `creature_look.gd`, `prop_look.gd`, `boss_presence.gd`, the dummy's full health) run at the close or before the body is in play; a body's shape changed after it is in play asks `seen.retake_shape()`; what T4-11h listed.
   - Start: `core/projectiles/room_grid.gd` (`_change_marks`), `room_grid_view.gd`, `gameplay/feel/void_edges.gd`, `mouth_looks.gd`, `party_map_view.gd`, `spectacle.gd` (`_fit_marks`), `gameplay/flow/biome_world.gd`, `tests/core/test_view_reads_sim.gd` (allowance (d) goes from 4 to 3).
   - Proof: `test_room_grid_view.gd` (the new grid against the wall grid cell by cell through every writer; a door shut leaves it as it was); the detached games' drawn frames' hash trace equal to the attached ones'; gate 1's numbers (`looks_cost.gd --detached`, `spells_view_cost.gd --detached`, the stress benchmark detached).
   - Risk: low. Leaves: every line of "For T4-11" answered but the copies' cost.
10. **T4-11j, the threaded mode, behind the switch.**
    - Goal: section 2's `step_physics`, desktop only, off by default: the machine setting (a command-line argument, the settings file and one line of the settings menu, "Simulation thread (experimental): On / Off", shown on the desktop alone and taking hold at the next start: the owner, 2026-12-02, Q5), read once at start; the thread started before any view is detached, and one thread kept for the session if it will not start; the Tick's `_exit_tree` (new) ends the thread through the one wait.
    - Start: `core/sim/tick_thread.gd`, `core/sim/tick.gd`, `core/settings` (a machine setting, beside `mote_density.gd`; `native_threads` is the manager's member), the settings menu's lines of the machine's settings under `hud/menus/` (its README), `tests/smoke/four_bot_runner.gd`.
    - Proof: the four-bot smoke run threaded with an empty error log and T4-11f's check silent; a test that quits while the steps are open and while an `on_main` is asked; the recorded games threaded, hash equal every tick; the menu's line (it writes the setting, is not shown on the web, and changes nothing in the run it is set in).
    - Risk: high. The first PR in which two threads run at once. Leaves: a build the owner can switch from its menu.
11. **T4-11k, the overlap shaken; gate 2.** *The owner's eyes.*
    - Goal: a test that plays the recorded games threaded many times over and compares the hash every tick with one thread, the main thread made to work or sleep by chance between its sync points (its own dice: view code) so the threads overlap differently each time; any engine error or check fails it. Gate 2 measured.
    - Proof: the test; gate 2's numbers headless; **then stop and ask:** the owner plays with the switch on and off and runs the two scenarios on his machine (Q1, Q3).
    - Risk: middle (a test that fails by chance must name its seed). Leaves: go or no-go.
12. **T4-11l, the copies on the tick's thread** (only if gate 2 shows the close above about 0.5 ms a tick).
    - Goal: back buffers filled after the steps, swapped at the close; the bodies' rows as columns by actor id. What is the frame's stays the close's: the tick's seconds added to `_look_time`, and `StaffPosesSeen` put in place. A reader that kept an array of a view across frames takes it again after a swap (the guard names any). R3's check then allows the back buffers alone. Native only if measured and needed, then with `ci/build/native.sh linux web windows` and the libraries committed.
    - Start: `gameplay/actor/body_view.gd`, `core/projectiles/shot_view.gd`, `hit_table.gd` (`hand`, the pattern), `core/actors/actors_view.gd`, `core/spells/spells_view.gd`.
    - Proof: the views' tests detached (`test_body_view.gd`, `test_shot_view.gd`, `test_actors_view.gd`, `test_spells_view.gd`); `looks_cost.gd` (a detached answer no slower); the close's cost; T4-11k's test.
    - Risk: middle. Leaves: the close a swap.
13. **T4-11m, latency and online.** *The owner's eyes.*
    - Goal: what the owner felt at gate 2; the latency measured (an input to its picture, in frames, switch on and off); `tools/online_pair.sh` with the host threaded, the guest threaded, and both (`D`, the hashes); the host's frames sent at the open if `D` rose; a world's swap watched for the stall `on_main` gives (at most a frame's length more than today: measured, not promised). **An option, only on the owner's word:** a close at the start of a drawn frame for displays faster than 60 Hz (the Tick's `process_priority` set so it runs before Feel; its `_process` is at 0 today). It needs the shots drawn by a fraction of its own, since the engine's counts from the physics step and the shots would step back.
    - Start: `core/sim/tick.gd`, `net/README.md`, `net/net_play.gd` (`after_tick`), `tools/online_pair.sh`, `core/projectiles/projectile_draw.gd` (`update_draw`'s fraction).
    - Proof: the measurements; the online pair's hashes.
    - Risk: middle. What changes here a player feels. Leaves: the default decided (Q2).
14. **T4-11n, the guards' gaps, the docs, the default.**
    - Goal: the guards' four open gaps (a holder handed on whole under a name with no type, a body held as a plain `Node`, a holder in a container, a helper called through a `Callable`): closed, or named with why they cannot be; the READMEs (`core/sim/README.md` "The tick's thread", `core/README.md`, `gameplay/actor/README.md`, AGENTS.md's "One clock" line); the menu's line loses its "experimental" (it is there since T4-11j, Q5); on by default on desktops with four cores or more on the owner's go, Off in the settings the fallback (Q2).
    - Proof: the guards' mutation checks. **The owner's to do** (`ci/` is his): the daily builds' smoke runs threaded on Linux and Windows.
    - Risk: low. Leaves: change 4 done.

| Step | `native/` | The owner's eyes |
|---|---|---|
| T4-11a | no | his machine's numbers, and Q4 |
| T4-11b to T4-11i | no (T4-11g stops and says so if it finds it must) | no |
| T4-11j | no | no (the menu's line, marked experimental: Q5) |
| T4-11k | no | **yes** (the switch on: stutter, input lag) |
| T4-11l | no as planned; yes only if measured and needed | no |
| T4-11m | no | **yes** |
| T4-11n | no | no (the default, on his go: Q2) |

## 6a. T4-11a, gate 0: measured 2026-12-02

Main 42ec3e89 (after T4-10g and the plan's PR). No code of the thread and no game code: the benchmarks as they are, a timing patch kept out of the tree for the parts no benchmark times (as perf-plan.md's section timers were), and four runs of the owner's GPU harness. **Gate 0 is read here, not decided** (Q4: "Lets discuss this if it happens").

### How

- **The machine is not the plan's.** Section 5's old numbers are from a cloud container of 4 vCPUs (perf-plan.md, "How this was measured"). These are from the owner's PC under WSL2: 24 cores, Godot 4.7.2, the committed native module. So old against new mixes a faster machine with the perf plan's changes; no old commit was measured again here to tell them apart.
- **Headless, not under `xvfb-run`:** this machine has no `xvfb-run`, and a window on WSLg would be the slow windowed run the owner ruled out. `--headless` plays the same frames and runs every script, but draws nothing. **Not in any headless number below:** the renderer and the GPU; what hangs on `RenderingServer.frame_pre_draw`, which a headless frame never sends (the spell light's fill, its readers and its whole pre-draw, which read 0.000 in every run; the spawn looks' cut; the texture uploads); the floor's bake (off headless). perf-plan.md had the light's pre-draw at 1.87 ms in the 4p fight on the old machine after F2c.
- **The scenes:** `tests/benchmark/play_frames.gd -- --only="1p near,4p apart equal"` (the fixed clock: one tick a drawn frame, 600 frames measured) and `tests/benchmark/stress.gd -- --only=desktop` (the real clock, 200 foes, 6,000 shots, one room, one view), three plain runs each, one after the other. Then with `--profile` (the tree profile, which changes the order nodes process in: only the split by script is taken from it) three runs of the play scenes and two of the stress, one of them with `--profile-signals`; and three runs each with the timing patch (two tabled, the third said where it fell).
- **The timing patch** (never committed; 87 lines in `tick.gd`, `actor.gd`, `brain.gd`, `spectacle.gd` and `bench/stress_runner.gd`): a clock round the Tick's open and each part of its close, round a body's step and its parts, the brain's parts, the spectacle's parts and the looks pass. Its timers add to what they time (the 4p tick read 4.20 ms with it against 3.90 without), so its numbers are shares, shown as measured and marked "(patch)".
- **Load:** before every run `ps` showed no other Godot; IntelliJ IDEA at about 28% of one core throughout, two other Claude sessions idle (1 to 3%); load average 0.2 to 1.0 through the headless runs.
- **S** is the sum of the Tick's steps (`Tick.step_profile`, the "tick parts" line): the steps' loop alone. **The open** (`frames.tick`) and **the close** (the hand-overs, `ViewLater.run`, `TreeLater.run`, `show_places`) are outside that timer and are given apart. **V** is the frame's own script work: Feel's step, the bodies' looks (`Tick._process`), the shots' drawing (`ProjectileManager._process`), the HUD's panels and the small rest; the benchmark's own runner is left out of it.

### The scenes: S, V, the close, the frame (ms; headless; three runs, lowest to highest)

| | 1p near (no foe) | 4p apart equal (48 foes, 4 views) | The desktop's caps (200 foes, 6,000 shots) |
|---|---|---|---|
| Ticks a drawn frame | 1 (fixed clock) | 1 (fixed clock) | 3.00 (the real clock, at its cap of 3) |
| **S, the tick's steps, a tick** | **0.83** (0.79 to 0.86) | **3.90** (3.80 to 3.98) | **13.39** (13.32 to 13.43) |
| The open (`frames.tick`), a tick (patch) | 0.08 | 0.59, 0.63 | 0.57, 0.64 |
| **The close, a tick (patch; a third run: 0.05, 0.33, 0.74)** | **0.06** | **0.31, 0.32** | **0.64, 0.79** |
| of it: the areas' hand-overs (`hand_views`) | 0.007 | 0.015, 0.018 | 0.11, 0.14 |
| of it: the body rows and the table's view (attached today: no copy) | 0.002 | 0.002 | 0.002, 0.003 |
| of it: `ViewLater.run` | 0.012 | 0.21, 0.22 | 0.34, 0.43 |
| of it: `TreeLater.run` | 0.001 | 0.003 | 0.002, 0.003 |
| of it: `show_places` | 0.034 | 0.080, 0.079 | 0.19, 0.22 |
| Feel's step, a frame | 1.58 (1.58 to 1.59) | 3.91 (3.82 to 4.01) | 7.1, 7.3 (the two `--profile` runs) |
| The bodies' looks, a frame (`--profile`) | 0.11 (0.11 to 0.12) | 0.54 (0.47 to 0.58) | 1.94, 2.02 |
| The shots' drawing, a frame (`--profile`) | 0.01 | 0.43 (0.40 to 0.45) | 1.64, 1.84 |
| The HUD's panels, a frame (`--profile`) | 0.14 (0.13 to 0.16) | 0.25 (0.22 to 0.27) | 0.29, 0.31 |
| The rest (audio, doors, props, coins, nodes not scanned) | 0.07 | 0.09 | 0.09 |
| **V, the view's scripts, a frame** | **1.9** | **5.2** | **about 11.2** (process scripts 11.65 to 11.95, less the runner's 0.55 to 0.65) |
| **S + V** | **2.8** | **9.1** | at 3 ticks a frame: 3 × 13.4 + 11.2 = 51.4 |
| **The frame, mean** | 6.89 (6.88 to 6.89): a floor, see below | **10.33** (10.05 to 10.57) | **60.1** (59.82 to 60.61) |
| **The frame, p95** | 8.14 (7.92 to 8.31) | **13.45** (12.71 to 14.24) | **70.7** (69.82 to 71.43) |
| Scripts a frame (the probe's "process scripts"; with the fixed clock the tick is in it) | 3.03 (2.96 to 3.07) | 10.01 (9.74 to 10.24) | 11.79 process, and 15.85 (15.68 to 16.06) a physics step, three a frame |

Reading the table:

- **The 4p fight's frame adds up:** S 3.90 + the open 0.6 + the close 0.3 + V 5.2 + the benchmark's runner 0.27 + the engine's own 0.33 = 10.6, against 10.33 measured (the parts come from runs with timers on).
- **The 1p frame's 6.9 ms is a floor, not work:** its scripts are 3.0 ms and 3.7 to 3.9 ms a frame pass outside any script with nothing drawn, the same in every run (consistent with the engine's frame delay of 6,900 us, its low-processor sleep's default; not looked into). The 4p frame has only 0.33 ms outside scripts: it is script time. Read ordinary play by its S and V, not its frame.
- **The open is mostly the benchmark's bots,** believed: 0.08 ms with one seat, 0.6 with four seats played by bots through virtual devices, and it is the same 0.6 at the desktop's caps. Not told apart from the frames service's own work (frames built, recorded, commands applied).
- **The close is `ViewLater.run` and `show_places` today.** The views are attached on main, so the copies cost nothing yet. Detached (T4-11h on) they are measured by `tests/benchmark/looks_cost.gd -- --detached` on this machine: **0.34 ms a tick at 54 bodies, 1.17 at 208** (`Actor.write_views` and `Actors.hand_view`; one run each; the spells', the hits' and the shots' copies not timed here). At about 6 us a body that is about 0.6 ms for the 4p fight's 103 bodies (the benchmark's count of bodies in the state; 64 of them step a tick), so the close would be about 0.9 ms there and about 1.9 at the desktop's caps **(estimate: a sum of two measurements)**.
- **At the desktop's caps a physics step is 15.7 to 16.1 ms** (the tick's steps 13.4, its open and close 1.3, the benchmark's top-up of the shots 1.0), three a frame, and V is 11.2: 60 ms a frame, 17 a second. The game is at the cap of 3 ticks a frame: it runs behind real time.
- **The worst frames of the 4p fight** were 15.3 to 23.1 ms, their ticks 3.2 to 7.3 ms (each run's five worst).

### The tick's top costs (ms a tick)

By `Tick.STEPS` (the "tick parts" line; three plain runs, lowest to highest):

| Step | 1p near | 4p apart equal | The desktop's caps |
|---|---|---|---|
| **bodies** (every actor's step and move, in id order) | 0.23 to 0.25 | **2.25 to 2.37** (59%) | **6.96 to 6.98** (52%) |
| **Projectiles** | 0.10 to 0.12 | **0.47 to 0.48** (12%) | **4.65 to 4.76** (35%) |
| of it: the hit pass (of that, the native kernel) | 0.02 to 0.03 (0.000) | 0.37 to 0.38 (0.007) | 4.47 to 4.59 (1.08 to 1.09) |
| of it: the targets' refresh | 0.06 to 0.07 | 0.08 | 0.13 |
| Spells | 0.06 to 0.07 | 0.34 to 0.35 | 0.60 to 0.62 |
| Cover | 0.08 to 0.09 | 0.30 to 0.32 | 0.51 to 0.53 |
| Flow | 0.22 | 0.26 to 0.27 | 0.25 to 0.26 |
| Combat | 0.04 | 0.11 to 0.12 | 0.21 to 0.22 |
| Rewards, Items, Entities, Coop | 0.05 | 0.07 | 0.09 |

Inside the bodies (patch: shares; two runs each, and a third within 0.02 ms of them in the 4p fight and inside their range at the caps; 64 bodies stepped a tick in the 4p fight, 203 to 204 at the caps):

| Part | 4p apart equal | The desktop's caps | What it is |
|---|---|---|---|
| **the controller's think** | **0.89, 0.90** | **3.13, 3.43** | GDScript. Order-bound. Simulation |
| of it: perceive (the staffs read, the ground and the line of fire, threats, harm) | 0.39, 0.39 (2.4 a tick: about 160 us each) | 1.23, 1.36 (10.1 a tick: about 125 us each) | GDScript, mostly calls into other areas (the room grid's long rays are native already; whether the manager's `threat` is was not checked) |
| of it: decide | 0.17 | 0.42, 0.46 | GDScript |
| of it: steer off harm | 0.13, 0.14 | 0.50, 0.53 | GDScript, every think |
| of it: chase | 0.08 | 0.39, 0.45 | GDScript |
| of it: track the target | 0.06, 0.07 | 0.16 | GDScript |
| **the caster's step** (`Caster.step`: Spells' runtime for its staffs) | **0.49, 0.50** | **1.34, 1.45** | GDScript. Order-bound. Simulation |
| **the move** (`Actor.move`: the walk, the room, touches) | **0.54** | **1.09, 1.17** | The walk is native (`BodyKernel`); the rest GDScript. A body alone in shape, but order-bound in the game (perf-plan.md, C2: moving every body after all the steps changes the hash from tick 1) |
| the Mover's step | 0.21 | 0.62, 0.65 | GDScript |
| the rest of the step (health, hurtbox, inventory, holds, phases) | 0.29, 0.30 | 0.83, 0.94 | GDScript |

Inside the hit pass at the desktop's caps (4.5 ms): the kernel 1.08 (native, `ShotKernel`); the hit events' listeners about 0.8 ms a tick (`--profile-signals`, one run: the four named here 2.4 ms a frame at three ticks, 2.8 with every listener and the benchmark's own, the proxies' own cost in it: `ViewLater.relay` of `projectile_impact` 1.42 for 1,445 calls a frame, `SpellHits._on_hit` 0.32, Combat's two 0.49, `SpellHits._on_expired` 0.16); the rest, about 2.5 ms, is the pass's own GDScript round the kernel (129 to 135 hand-backs a tick: the times the kernel stops and hands a shot back to GDScript for work it cannot do; 260 shots a tick whose hits it merges into 90 to 98 merged hits it opens). All of it simulation and order-bound: the events are sent in the shots' order. In the 4p fight the hit pass is 0.37 ms for 37 shots alive and 1.5 hits a tick: the listeners and what a hit starts, not a loop.

What the tick's table says:

- **No single loop holds the tick.** In the 4p fight the dearest function is the brain's perceive at 0.39 ms, a tenth of S; the next (the caster's step, the move) are spread over 64 bodies at 8 us each.
- **Every top cost of the tick is simulation, order-bound and GDScript** but the two kernels already there (the walk, the shots' common and hit kernel). None is data-parallel as the game is written: a body reads the bodies stepped before it.
- **The shot storm is the one place a loop is dear:** the hit pass's GDScript round its kernel, 2.5 ms a tick at 6,000 shots, and its listeners' 0.8.

### The view's top costs (ms a drawn frame; headless: scripts only)

Feel's step by part (`Feel.profile_parts`; the 4p fight three plain runs; the caps one run with the patch, at three ticks a frame):

| Part | 1p near | 4p apart equal | The desktop's caps |
|---|---|---|---|
| **spectacle** (motes, marks, light, shadows, mists) | 0.61 | **1.70 to 1.76** | 1.81 |
| **hits, damage and deaths** (the ticks' hit rows read: `FeelHits`) | 0.02 | 0.24 to 0.25 | **3.74** |
| cover | 0.34 to 0.35 | 0.47 to 0.50 | 0.42 |
| rooms and sound | 0.26 | 0.42 to 0.44 | 0.43 |
| camera and split | 0.14 to 0.16 | 0.35 to 0.37 | 0.16 |
| markers, flashes and beams | 0.09 | 0.34 to 0.36 | 0.45 |
| carriers, statuses, falls, spawns | 0.11 | 0.22 to 0.23 | 0.47 |
| labels and numbers | 0.01 | 0.08 to 0.09 | 0.19 |

Inside the spectacle, and the looks pass (patch: shares; two runs; a third gave the shadows 0.34 in the 4p fight and 0.98 at the caps, the looks' loop 0.44 and 1.95, the rest inside the two):

| Part | 4p apart equal | The desktop's caps | What it is |
|---|---|---|---|
| the mists (each room's parting near a view) | 0.53, 0.54 | 0.06, 0.08 | Native already (`MoteKernel`, a room a thread); what is left is the hand-over in GDScript. Drawing only |
| the shadows (`body_shadows.gd`, `step_in`) | 0.33, 0.60 | 0.86, 0.98 | GDScript (no kernel named in it). A body alone. Drawing only |
| the motes given off (sources, air, kinds' air, the void) | 0.28, 0.29 | 0.15, 0.16 | GDScript (no kernel named in `source_motes.gd` or `air_motes.gd`) asking the pool, whose births are native. Drawing only |
| the light's cues, carried lights, blockers, spot stirs | 0.21, 0.34 | 0.21, 0.22 | GDScript; the blockers call a kernel (`light_blockers.gd`). Drawing only |
| the mote pools' step (the upload) | 0.11, 0.12 | 0.12 | Native kernel and the engine's upload |
| trails, streams, jets | 0.11 | 0.14, 0.15 | The births native (`MoteKernel`) |
| the floor marks | 0.08 | 0.06 | GDScript |
| **the looks pass** (`Actor.step_all_looks`): the loop of `look.step` | **0.41, 0.43** (30 bodies due a frame: 14 us each) | **1.78, 1.89** (190 due: 9.6 us each) | GDScript, node by node (`body_looks.cpp` holds `looks_due` and `pose_looks` alone). A body alone. Drawing only |
| the looks pass: which are due (`BodyKernel.looks_due`), the poses | 0.05 | 0.11, 0.14 | Native already |

The others, not opened further: **the shots' drawing** (0.40 in the 4p fight, 1.64 to 1.84 at 6,000 shots: `ProjectileDraw.update_draw`, its writes native where no shot is solid; drawing only, a row alone); **the HUD's panels** (0.22 to 0.31, GDScript, drawing only); **Feel's cover** (0.47 to 0.50, GDScript, drawing only).

What the view's table says:

- **In the 4p fight the view is spread as thinly as the tick:** the spectacle is a third of it, and inside the spectacle nothing is above 0.6 ms.
- **At the desktop's caps one loop is dear:** Feel's read of the ticks' hit rows, 3.7 ms a frame for about 1,450 impacts (three ticks' worth: at one tick a frame it would be about a third, **estimate**). GDScript, drawing only, a row alone in shape but for the frame's caps (flashes, sounds), which are counted in order.
- **Nothing of the view is simulation:** none of it would have to mirror to the bit or use `DMath`.

### The harness (the web build on the real GPU)

`~/spellmerge-gpu-harness/webstorm.sh` and its `wingpu.sh`: the "Web Test" export in a Windows Chrome with vsync off. **Four runs in all, the cap; no round was repeated.** What they are and are not:

- **They measure the web build:** WASM, the Compatibility renderer through WebGL, the browser's own frame. T4-11's thread is the desktop's alone (section 4). The harness shows the renderer's and the browser's share of a frame on the owner's GPU and how a frame splits there, not the desktop's milliseconds.
- **It cannot run the "4p apart equal" fight.** `webstorm.sh` runs `--storm` alone (one wizard in the hub). `wingpu.sh` takes any page argument the main menu knows, and `--stress` is one, so runs 3 and 4 played the stress fight at the web's caps (four players, 100 foes, 1,000 shots, one room, one view) through `wingpu.sh` under the same lock. The split screen was not measured on a GPU.
- **A desktop run on the real GPU is not supported by the harness** (its `wingpu.sh` serves a web build to Chrome; the windowed d3d12 run under WSLg is the one it replaced). It would take a Windows export copied to the Windows side, started there with `-- --benchmark --only="4p apart equal"`, and its `benchmark.txt` read back: the shipped benchmark's own way, the owner's to run (below).

| Run | What | Frame mean, p95 | Ticks a frame | A physics step's scripts | Process scripts a frame | The rest of the frame (renderer, browser) |
|---|---|---|---|---|---|---|
| 1 | `--storm --seconds=10` | failed at its start: "the hub's rack has no frostfire_cascade" | | | | |
| 2 | `--storm --seconds=10` (cap 1,000), after the fix below | 11.26, 26.15 | 0.65 | 5.94 | 4.13 | 3.29 (renderer CPU 0.47; 95 draw calls at the peak) |
| 3 | `--stress --only=web` | 69.00, 83.92 | 3.00 | 14.55 (S: 11.63) | 17.25 | 8.08 (renderer CPU 1.19; 490 draw calls at the peak) |
| 4 | `--stress --only=web --profile` | 69.72 (the profile's), 85.21 | 3.02 | 14.69 (the Tick 14.05, S: 11.53) | 17.58: Feel 12.62, the looks 2.01, the shots' drawing 1.25, the runner 0.77, the HUD 0.45, audio 0.30 | 7.87 |

- **Run 1 found a fault of the benchmark, fixed in this PR** (`tests/benchmark/hub_storm_runner.gd`, one wait of a tick): where the hub loads over frames (the web export, a window), the runner looked for the rack's staff when the room was entered, and Flow lays a room's items just after (`room_items_placed` follows `room_entered`). Headless the hub loads at once and the run passed, so no test saw it. Found again and the fix checked in a headless Chromium on this machine (`smbot.websmoke`, no window); `--stress --only=web` was tried there first too.
- **The web's 4p stress frame is 69 ms: three ticks of 14.6 ms, 17.3 ms of view scripts, 8 ms of renderer and browser.** The same scene's tick headless on x86 here is 6.46 ms (one run): the WASM tick costs 1.8 times as much.
- **The renderer's and the browser's share is 3.3 ms a frame in the storm and 8 ms in the 4p stress fight** on the owner's GPU through WebGL. That is the part no headless number has, and on the web's renderer, not the desktop's.
- The load average was 4.9 falling to 2.3 as run 2 started (the headless Chromium checks just before it) and 0.8 at run 4.

### Gate 0, read (not decided)

- **Headless on this machine, S + V in the 4p fight is 9.1 ms: under 12, by 2.9.** S 3.90 (3.80 to 3.98) and V 5.2; with the open and the close 10.0; the frame as measured 10.33 mean and 13.45 p95, with the benchmark's runner in it. The plan's gate (section 5) says "at or under 12 ms in the 4p fight there", which these numbers meet. The gate's premise (that under 12 ms the thread has nothing to win) is another matter: the ceiling below is what the numbers give, and what to make of the two is the owner's (Q4).
- **What that number lacks:** the light's pre-draw (1.87 ms on the old machine; not run headless), the renderer and the GPU (the harness has them only for the web: 8 ms a frame in a 4p fight of one view), and the owner's own run of the shipped benchmark on Windows, which the plan asks for and no session can make.
- **What it mixes:** this machine is not the one the plan's 9.0 + 11.8 came from. On the same scene the old machine gave S 8.99 and Feel 8.93; this one gives 3.90 and 3.91.
- **The most a thread could win by these numbers** (the frame as about max(S, V) + the open + the close, in place of S + V + the open + the close):
  - **the 4p fight: 3.9 ms a frame,** the whole of S, since V is the larger: the scripts' 10.0 ms to 6.1, the frame's 10.3 to about 6.4 (38%). Less the copies (about 0.6 ms at the fight's 103 bodies, estimated from the 6 us a body measured), less whatever two threads of script cost each other (not measured in the game), and none of it off the renderer's part. Gate 2's bar is 20% or 3 ms on the owner's machine with its GPU;
  - **1p near: 0.8 ms at most** (S), for a tick of latency: nothing, as the plan said;
  - **the desktop's caps: here the plan's line is out of date.** It had the tick at 24.9 ms, which does not fit a 60 Hz frame alone. Today a tick is 14.7 ms on the mean **(estimate: S 13.4 + the open 0.6 + the close 0.7, which run one after the other)**, and about 15.9 with the body rows' copies (1.17 ms measured at 208 bodies): under 16.7 by about 0.8 ms, before whatever two threads of script cost each other. By the catch-up model a tick that fits on its own thread runs once a frame, so the frame could fall from 60 ms toward 16.7 **(estimate: a model)**. The margin is thin and is the mean's alone: a physics step's worst was 25 to 29 ms in these runs (the benchmark's top-up in it), so some ticks would not fit.
- **The harness's reading:** on the web, where no thread can be, the 4p stress frame is 69 ms at three ticks a frame, and the view's scripts (17.3 ms) alone are past a 60 Hz frame. It says nothing for or against the desktop's thread but this: the renderer's part is real (8 ms there) and is the main thread's with or without the thread.
- **The owner's run still owed** (the plan's "his machine's numbers"): `Spellmerge.exe -- --benchmark --only="1p near,4p apart equal"` on Windows, whose table gives the frame's mean and p95, the simulation's ms and Feel's step with the real renderer.

### Other levers the numbers point at (no latency cost)

Each is a loop moved to a native kernel or an existing kernel widened. The first column is measured; the win is an **estimate** every time, and none was tried.

| The cost (measured: 4p fight; desktop's caps) | What it is | What moving it would take | The win (estimate) |
|---|---|---|---|
| The hit pass's GDScript round its kernel (0.36 a tick; about 2.5 a tick, and 0.8 in its listeners) | Simulation, order-bound: must mirror to the bit, events in the shots' order | Widening `ShotKernel`: more of a hand-back's work done in the kernel before GDScript is called (the wall cut, the merge), the three libraries rebuilt. The listeners stay GDScript | 4p: nothing to speak of. Caps: 1 to 1.5 ms a tick if a hand-back's cost halves |
| Feel's read of the hit rows (0.25 a frame; 3.7 a frame at three ticks) | Drawing only; a row alone but for the frame's caps | A kernel that folds a frame's rows by kind and cell before GDScript plays them (`MoteKernel` is the pattern; `feel_loops.cpp` is there). No mirror to the bit | 4p: 0.1. Caps: 1.5 to 2.5 ms a frame |
| The looks pass's loop (0.41 a frame; 1.8 a frame) | Drawing only; a body alone; sets view-only nodes | Allowed since 2026-11-28 (native/README.md, "Looks set by a kernel"), not done for this loop yet: `look.step` of the common looks set by a kernel, on the calling thread | 4p: 0.2. Caps: 0.9, if half the loop moves |
| The shadows (0.33 to 0.60 a frame; 0.9 a frame) | Drawing only; a body and a light alone | A kernel for `body_shadows.gd`'s `step_in` rows (data-parallel: `jobs::for_spans` would fit) | 4p: 0.2 to 0.4. Caps: 0.5 |
| The brain's perceive (0.39 a tick; 1.2 to 1.4 a tick) | Simulation, order-bound, `DMath`; mostly calls into areas whose loops are native already | Little to move: perf-plan.md's C3 found the same and won about 0.01 ms. A cheaper perceive is a rule's change (think less often: Q4 of perf-plan.md, the owner's), not a kernel | 4p: at most 0.2. Caps: at most 0.6. Doubtful |
| The caster's step (0.49 a tick; 1.3 to 1.45 a tick) | Simulation, order-bound | Not a kernel: an early out in GDScript for a body with no cast in hand (6.5 us a body at the caps, most of them idle) | 4p: 0.1 to 0.2. Caps: 0.5 |
| The mists (0.53 a frame; 0.07) | Native and threaded already | What is left is the hand-over each room, in GDScript | 4p: 0.2 |

- **Together, in the 4p fight: about 1 ms of the 9.1** **(estimate)**: the fight has no dear loop to move, in the tick or in the view. The thread's ceiling there is 3.9 ms.
- **Together, at the desktop's caps: 4 to 6 ms a frame at three ticks a frame** **(estimate)**, most of it in the two hit loops (the tick's hand-backs and Feel's read of the rows).
- **2026-12-02, Feel's read of the hit rows, in GDScript (no kernel):** measured, the desktop's caps, headless, three runs each way, alternated: "hits, damage and deaths" **3.59 ms a frame (3.48 to 3.70) before, 2.49 (2.44 to 2.56) after: 1.10 ms less**; Feel's whole step 7.17 (6.99 to 7.29) to 5.99 (5.91 to 6.14); the 4p fight's part 0.23 to 0.26 before, 0.23 after. What the 3.6 ms was (a probe: about 500 rows a frame, 310 to 340 of them hits on bodies, 130 to 200 walls, 20 to 25 damage): little of it is thrown away by the caps (half the rows stop at their body's one look a frame for a staff, at about 1 us each); the cost is the 210 to 230 impacts a frame that do show, each a cue of one flash walked through `play_cue` (8 us of a shown hit's 12), and only 2 to 3 of them spray motes. So the win is a shorter road for those (`FeelCues.play_impact`), the group, ramp and impact state worked out once, not a fold by kind; the same flashes, motes and sounds in the same order (`tests/gameplay/feel/test_feel_hit_rows_dense.gd`). The row above's estimate (1.5 to 2.5) was high: what is left is the flashes' own writes (about 190 a frame), the hit shares' rolls, the damage rows (0.4) and the reactions and deaths (0.3).
- **Not a lever:** lowering the shot step's thread threshold (`STEP_THREADS_FROM`, 65,536, `native/src/shot_kernel.cpp`). native/README.md ("Threads") measured the threaded step slower below it: 0.008 ms alone against 0.030 at 1,000 shots.
- **The hit pass's cheap levers, done 2026-12-02 (the owner's choice of that day; perf/hit-pass):** measured first, the 2.5 ms round the kernel is mostly events, not hand-back machinery: a tick's 53 to 60 shots at a wall cost 1.45 to 1.74 ms (27 to 29 us each: GDScript's own wall test 0.13 to 0.16, its hit test 0.31 to 0.55, the wall impact's row and listeners 0.42 to 0.53, the shot's end 0.3), the 92 to 112 merged hits sent 1.0 to 1.3 (Combat's `apply` 0.52 to 0.57 of it), the asks of Combat 0.39 to 0.50 (57 to 79 hand-backs), the spent shots' ends 0.20, the kernel entries' looks 0.15 to 0.19; and in the kernel's 1.0 ms each hand-back costs about 6.5 us (its arrays read again), 0.8 ms of it. Done: the kernel cuts a shot at a wall and searches its path (`YIELD_WALL`: 28 us a shot at a wall to 17 in GDScript, about 2 us more in the kernel), and the kernel entries' looks without a call each (1.7 us an entry to 1.3: 0.04 ms). **Before and after, the same benchmark, headless on the owner's PC, the runs alternated one at a time under a lock (ms a tick; two sets of three runs each side, the second on main 3b96e93c, load average 1.0 to 1.1 and 1.2 to 1.8):** the hit pass 4.51 (4.26 to 4.71) to **3.97** (3.91 to 4.05), and 4.23 (4.10 to 4.46) to **3.91** (3.88 to 3.95); Projectiles' step 4.69 to 4.14, and 4.41 to 4.08; the kernel 0.95 to 1.08, and 0.94 to 1.02 (the search moved into it); S 12.94 to 12.58, and 12.77 to 12.35, the bodies' noise in it; the frame's mean at three ticks 58.3 to 57.4, and 56.7 to 55.2, inside its spread. **0.3 to 0.55 ms a tick (the runs differ by as much as the win: 115 to 137 hand-backs a tick), a third of the estimate above.** The 4p fight is as it was within its spread (Projectiles 0.474 to 0.468 a tick, and 0.473 to 0.483; S 3.83 to 3.79, and 3.79 to 3.88; the frame 10.36 to 10.35, and 10.43 to 10.55). Left, with what each costs: the two view relays of `projectile_impact`, which decline every impact on a body (about 0.25 ms a tick; Feel's to change: the walls' impacts are rows of the hit table already); the asks (0.4 to 0.5 ms and half the hand-backs: nearly every new entry is a body's first of the pass, so only Combat's rooms as arrays the kernel reads would spare them); the hand-back's fixed 6.5 us (the contract's `get` of every array a call); the wall's and the hits' own events (Combat's and Spells' work).

### What was not measured, and why

- The frame with a renderer on the desktop (no `xvfb-run` here; no desktop run in the harness): the light's pre-draw, the uploads, the GPU.
- The "4p apart equal" fight on a GPU (the harness has no such mode; none was built).
- The old numbers again on this machine (no old commit was run).
- Inside Spells', Cover's and Flow's steps (0.26 to 0.35 ms each in the 4p fight: below the three dearest).
- The spells', hits' and shots' copies detached; two threads of script in the game.
- The open's split between the frames service and the benchmark's bots.

## 7. Risks, ranked

| | Risk | What would catch it |
|---|---|---|
| 1 | **A race the guards do not see:** the main thread reads or writes a simulation object while the steps run, through a path no scan knows (a `Callable`, a holder in a container, a plain `Node`). GDScript has no thread sanitizer | T4-11f's check at the simulation's doors; T4-11k's hash test with the overlap shaken; the engine's own guard for nodes (debug builds); R3's check that a hand-over is the main thread's; the views' four guards with their gaps closed (T4-11n). None is a proof: a race can pass them all |
| 2 | **The two threads wait on each other** (`on_main` against quit, a snapshot, the loading screen) | The one wait serves `on_main` (T4-11c); T4-11j's test that quits while a world is swapped |
| 3 | **A wrong picture, not a crash:** a view a tick behind, a look set up beside the steps, a body opened between ticks | T4-11h's and T4-11i's detached games on one thread, before two threads run; the owner's playtests |
| 4 | **The game parts between machines or runs** | The determinism and snapshot tests; the threaded hash test; `tools/online_pair.sh` |
| 5 | **It wins too little:** the close, the copies and two threads of script eat the gain | The gates. Gate 0 costs a measurement |
| 6 | **The latency is felt** | The owner, T4-11k and T4-11m, with the switch |
| 7 | **The release build has no guard,** so a bug shows only as a rare crash there | The check of T4-11f kept in the debug smoke runs; the daily four-bot run threaded (the owner's to add: `ci/`) |
| 8 | **Windows and its drivers** (the daily build is the only test there) | The daily's smoke run threaded; the switch off as the fallback |

## 8. "For T4-11", line by line

| The list's line | Answered by |
|---|---|
| Laying is a hand-over point: the places' 59 reads, the walls' set-up readers | T4-11i (the check; the readers read at the laying) |
| `wall_image` and `PartyMapView.floor_of` read a mouth's mark a door may write | T4-11i (read at the laying, the tick parked) |
| `void_edges.gd`: the walls' marks apart from the counts | T4-11i (its own grid, written by layings alone) |
| `ShotView.copy_from` called by nobody; Feel's single-shot readers follow it | T4-11h |
| A hand-over must not run while the looks pass is open | Section 2: the close runs on the main thread, in the physics step, never in a frame's passes; in T4-11l the two things that are the frame's stay the close's |
| The bodies' rows 1.15 to 1.33 ms: a native copy or dirty rows | Decided: neither first. At the close until gate 2, then columns filled on the tick's thread (T4-11l) |
| `ActorsView`'s and `SpellsView`'s buffers given back and taken each copy | T4-11l (arrays kept and swapped) |
| The shots' about 24 arrays: a native copy below `_high` | Decided: not unless the tick's thread is short (T4-11l) |
| The hit table's copy a row at a time for a frame's second and third tick | Stays: 0.25 ms for 300 rows, only in a catch-up frame |
| `Combat.hand_view`, `RoomGrid.hand_view`, the wound rows | Stay (under 40 us together); swapped with the rest in T4-11l |
| The step takes the draw log past `MOST_HELD` while attached; a detached log grows | T4-11g (the close takes it) |
| The drawing writes `tail_births_on`; the frame owns `tail_births_cap`, `tail_thin_most` | T4-11g (told at the open) |
| `register_body` in a step resizes the drawing's arrays; the batch nodes' catch-up reads the manager | T4-11g (at the close) |
| `light_rows` hands out the buffer the batch uploads | T4-11g |
| `look_of` reads a card into `_looks` at the frame's first ask | T4-11g (filled before play) |
| A cue's tag and anchor inside a tick | T4-11f (moments) |
| A lane for a wind-up cancelled in its tick, or kept through another cast | T4-11f |
| An id opened or closed between ticks; a seal or door changed by a set-up; rows written outside a tick | T4-11h (handed over again while parked) |
| After a snapshot restored the caller hands over last | Kept; the check of T4-11f holds where restores run |
| A look's set-up hook reads its component's signal as it is set up | T4-11i |
| A row written as an id opens in the steps is the tick's write | Stays, R3's one exception: no frame reaches that body before the close |
| A step steps the looks itself in two places | T4-11e |
| A body's shape changed after it is in play | T4-11i (`retake_shape`, asked by whoever changes it) |
| The guards' four open gaps | T4-11n |
| `TreeLater.on_main`: the tick's thread hands it over and waits (core/sim/README.md) | T4-11c (the one wait) |
| `ViewLater.run` moves to the main thread's frame (T4-9b) | Section 2: it is the close's |
| Feel's own hand-over of the hit rows | Done by T4-10f (third part); nothing left |

## What was not verified

- That the engine's thread guard is left out of release templates (believed).
- The count at run time of what a step calls that is the main thread's: only the static count above. T4-11c makes it.
- The listeners of simulation signals outside Feel, the HUD, audio, the looks and `net_play.gd`.
- Where `InfusionTable.publish` is called from; that every caller of the grid's laying functions is on the main thread already; the manager's `set_walls` and `set_holes`.
- Whether a kernel object keeps scratch that a step and the frame's draw both use.
- Whether connecting a signal on one thread is safe while another reads its connections.
- Every number in section 5's table is perf-plan.md's, taken before T4 and C6 were finished. T4-11a measured the scenes again and the close's parts apart (section 6a, 2026-12-02): headless, on another machine than the old numbers', with no renderer. What that left out is listed there.
- The two-thread GDScript timing is four runs of one small loop, not the game.
- What `net/` loses when `ticked` is sent at the close.
- Whether the native pool can be made early from GDScript without a native change; what of the tree is gone when an autoload's `_exit_tree` runs; how a piece laid during play reaches `BiomeWorld._lay_now`.
- The reviewer of this plan did not check the table of Godot's answers; it is this session's probe alone.

## Decided by the owner (2026-12-02)

The plan's six questions, answered by the owner in the question selector on 2026-12-02. His words where he gave any.

- **Q1, one tick of added latency while the thread is on: accepted as a constant,** and judged by playing with the switch at T4-11k. The other ways (overlap only when a tick is long; a close at each drawn frame's start for displays faster than 60 Hz) stay options of T4-11m, tried only if the constant is felt.
- **Q2, who gets the thread by default: off for everyone until gate 2 and the playtest;** then on for every desktop machine with four cores or more, with Off in the settings as the fallback.
- **Q3, the number at gate 2: 20% or 3 ms faster.** The 4p fight's frame, mean and p95, on the owner's machine with its GPU, with ordinary play no slower. Below that the work stops with the guards kept and the switch off.
- **Q4, stop at gate 0 if the fight already fits: "Lets discuss this if it happens".** Nothing is decided by a number alone: T4-11a's numbers (section 6a) are read by the owner, and T4-11b does not start before his word.
- **Q5, where the switch is: "In the menu from the start".** One line in the settings menu as soon as the thread exists (T4-11j), marked experimental, beside the command-line argument and the settings file. T4-11n takes the mark off.
- **Q6, online: measure first, at T4-11m.** `net/` is changed (the host sending a tick's frames as the tick opens) only if the guests' input delay rises.
