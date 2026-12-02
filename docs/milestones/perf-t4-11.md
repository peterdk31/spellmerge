# T4-11: the tick on its own thread, on the desktop (the plan)

Written 2026-12-02 on main 963a7d99, after T4-10g. It is change 4's last item in [perf-plan.md](perf-plan.md) ("4. The tick on its own thread", and item 11 with its "For T4-11" list). The owner's go (2026-12-02): planned here, then built in steps, one PR a step, each by a fresh session whose brief is cut from its step below.

A plan only. Nothing here is built. What was not verified is said where it stands and gathered at the end.

## The answer in short

- **Two rules.** (R1) The tick's thread calls nothing of a node but its script's members, and no engine API that is the main thread's. (R2) The main thread touches the simulation's objects only while the tick's thread is parked.
- **A tick is cut in three,** in today's order: the **open** (main thread: input frames, commands, the stop), the **steps** (the tick's thread: `Tick.STEPS`), the **close** (main thread: the views' copies, `ViewLater.run`, `TreeLater.run`, the bodies' places, `ticked`). The main thread draws while the steps run. Nothing else moves.
- **The two threads meet only at the open and the close,** with the tick's thread parked. No lock is held while either works; no buffer is shared while both run.
- **The frame draws the last closed tick:** one tick older than today (16.7 ms at 60 Hz), always, while the thread is on. That is the price, and the owner's first question.
- **Pacing is the engine's, as today:** the same physics steps ask for the same ticks. A tick that is late is waited for, never skipped, so the game never runs ahead of its picture and nothing is interpolated that is not today.
- **The worth is narrow.** It wins where the tick fits a frame but the tick and the view together do not (the 4p fight: 9.0 + 11.8 ms). It wins nothing in ordinary play and little at the stress caps. Three gates say stop or go; the first is a measurement before any code.
- **Ten steps, T4-11a to T4-11j.** None needs `native/` as planned. Two need the owner's eyes.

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
| a script member read or written, a script method called, `get`/`set` by name | allowed, no error (this is what every step and `BodyKernel` do) |
| `position`, `global_position` read or written; `visible`, `name` written; `get_children()`, `get_node*()`, `set_meta()`; `add_child`, `remove_child` on a node in the tree | **an error naming the node and the function** ("can only be accessed from the main thread", "caller thread can't call") |
| `get_parent()`, `is_inside_tree()`, `process_mode`, `can_process()`, `queue_free()`, `call_deferred`, `SceneTree.paused` read | no error (not proof they are safe: see below) |
| a node built and filled out of the tree (`new`, `add_child`, its place) | allowed, by Godot's own rule |
| a signal emitted | its listeners run on the emitting thread |
| `WorkerThreadPool` group task started and waited for | works |

- The engine's guard is in debug builds. Not verified: that the release templates leave it out (believed, from the engine's source: the macros are under `DEBUG_ENABLED`). So "no error" is a proof only in the editor binary the tests run, and the release build has no guard at all.
- `RenderingServer`: core/README.md ("The render thread") already says main thread only; the desktop draws on a render thread of its own (`project.godot`, `thread_model.render_thread=2`). The tick's thread makes no call of it.
- Resources: loading is thread-safe by Godot's documentation; a resource changed on one thread while another reads it is not. The simulation changes none in a step (not verified by a scan: T4-11a's guard is the check).
- Physics servers and `Area2D` queries: the simulation uses none (0 found: the hits are the manager's and the room grid's own).
- GDScript on two threads: the same loop of array, dictionary and string work on one thread, then on two at once (four runs, a 24-core machine): 44 to 47 ms alone, 45 to 60 ms each together. So two threads of script mostly run side by side; one of the two was up to 28% slower in two of four runs. The game's own loss is not known before gate 2.

### What a step does today that is the main thread's

Counted by a script of the session's (not in the repository): the simulation's folders, `core/sim` and `core/events`, looks left out, lifecycle functions left out as `tests/core/test_tick_nodes.gd` leaves them. A static count, so it holds lines a step never reaches. **The count at run time is T4-11a's first job.**

| Kind | Count, worst files | In a step today? | How it leaves the tick's thread |
|---|---|---|---|
| The tree changed (`add_child`, `free`, ...) | 41: `flow.gd` 9, `tree_later.gd` 9, `actor.gd` 8, `entities.gd` 7, `biome_world.gd` 6 | No, by `test_tick_nodes.gd` (budgets 0 but the actor kit's 7, which build a body out of the tree: `_find_components`, `_apply_data`) and `test_tick_nodes_game.gd`. The world's are `TreeLater.on_main`'s | Stays as built: `TreeLater` keeps them, the close makes them. A node built out of the tree may be built on the tick's thread |
| Nodes looked up | 45: `actor.gd` 14, `tree_later.gd` 7, `flow.gd` 5 | Some: `get_children()` of a body in the tree (`phases.gd` `_restyle`; `prop_body.gd` `fill`), `get_parent()` in `Actor.die`, `_end_possessions`, `parent_xform_now` | T4-11c: a reference kept at set-up (the body's `_components`, its `_play_parent`), as T4-1 to T4-8 did |
| A node's place read or written | 27: `actor.gd` 25 | In a step only through the fallbacks for a body with no id or outside `views_later` (plain bodies, tests' stand-ins); the rest are the close's (`show_places`) and the frame's | T4-11b (the flag by thread), T4-11c (the fallbacks named and counted at run time) |
| A node named (`.name =`) | 20: `entities.gd` 8, `actor.gd` 7 | Out of the tree as a body is made (legal); any on a body in the tree is an error | T4-11c, from the guard's list |
| A drawn property set | 1: `room_fight.gd` (a resource's `scale`) | No | Nothing |
| The looks stepped by a step | 2 places: `Actor.tick_step` without `looks_later` (decoys, which Entities steps; tests), and a local stop's catch-up (`actor.gd`, `step`, `_hold_shown`) | Yes | T4-11c: a decoy's looks are left for the frame as a stepped body's are; the stop's catch-up becomes a mark in the body's view row that the frame's looks pass plays (the ticks before the stop, then the stop's pose) |
| Events sent | 259 `emit` in the simulation | Yes. The simulation's own listeners are right to run there. Feel, the HUD, audio and the looks hear through `ViewLater` (budget 0, `test_view_listeners.gd`). **No test holds the other listeners:** `net/net_play.gd` hears `hub_changed`, `loading_started`, `loading_finished` and the Tick's `ticked` directly; the bots, the save, the story, the menus were not counted | T4-11a counts every listener of a simulation signal whose script is neither simulation nor a guarded view; T4-11c moves each to `ViewLater.hear`; `ticked` is sent by the close |
| Signals connected in a step | 59: `spells.gd` 30, `player.gd` 16 | Some (a caster installed, a seat taken) | Stays: the simulation's own signals, its own thread. Not verified: that connecting is safe while the main thread reads the same signal's connections (only `test_view_listeners.gd` does, in tests) |
| The four flags | `ViewLater.holding`, `TreeLater.holding`, `Sim.stepping`, `Actor.views_later`: static, set by `Tick.run` | Yes, and main-thread code reads them meanwhile: an event the HUD sends during the steps would be kept, appended to the list the tick's thread appends to | T4-11b: each means "the caller is the tick's thread, in its steps". A relay on the main thread is called at once |
| Other static members | about 55 more in the simulation and `core/sim` (`state_walk.gd` 13, `actor.gd` 6, `caster.gd` 3) | Caches filled at first use (`Caster._cache`, `_trials`, `StateWalk`'s, `SimFresh`'s), scratch (`Actor._due_ids`, `Caster._held_scratch`) | T4-11b: each named in a test as the tick's, the frame's, or made before play; a cache both sides fill is filled before play |
| The tree's pause | `SimArea.is_stepped` reads `get_tree().paused` and `process_mode` at every step; `Tick._show_stop` writes it | Yes (read), in `run` (written) | T4-11a: which areas step is worked out at the open, on the main thread; the steps read that |
| Input | `Frames.tick`: devices, the viewport's mouse, the seats' pivots, the replay, the commands applied | In `Tick.run`, before the steps | The open, main thread, the tick parked. Unchanged |
| `RenderingServer` | 1: `InfusionTable.publish` | Not verified where it is called from | T4-11c: the close's, or the frame's |
| Loading, instancing | `load` 1 (`carriers.gd`, at start), `instantiate` 4 (`flow.gd` 2, `room_contents.gd`, `prop_body.gd`) | Instancing, yes (a spawn enters play out of the tree) | Allowed out of the tree. `look_of`'s first read of a card from the frame is filled before play (T4-11d) |
| Native | `BodyKernel` reads a body by its instance id and gets and sets a member by name | Yes | Allowed (above). `jobs::for_spans`: a second caller while the pool is busy runs its loop on its own thread (`native/src/jobs.cpp`, `run`), so a step and the frame's draw may both call. **Not verified:** that no kernel object keeps scratch both a step and the draw use (T4-11d checks `ShotKernel`'s members) |
| Deferred calls, timers | 1 `call_deferred` (`flow.gd` `_make_current`, a camera, the frame's) | No (`test_sim_rules.gd` forbids them) | Nothing |

### Alternatives rejected

- **The tick running free, the views double-buffered and swapped under a lock.** Several ticks could close between frames, so `TreeLater.run` (whose `add_child` runs the bodies' `_ready`, their looks' set-up hooks and `SimArea.join` on the main thread) would run while the next tick steps; `ticked`'s listeners (`net/`'s sends and hash checks) want the state of exactly their tick; every kept event and hit row would need a queue a tick. It gains only when the tick is slower than the frame, which is when the game is already slow.
- **A hand-over that parks the tick while the view's scripts run.** Rejected by the owner on 2026-12-01 (T4-10): it overlaps the renderer only.
- **Godot's process thread groups for the bodies.** A group's nodes may be touched from its thread, but the engine then orders the work, not `Tick.STEPS`. One clock stays.
- **A lock a view.** Every reader in the frame would take it; the tick would wait on the frame's passes. Parking at two points costs nothing while both work.

## 2. The hand-over

### Where the threads meet

`Tick.run` today is: frames, stop, steps, the views' hand-overs, `ViewLater.run`, `TreeLater.run`, `show_places`, `sim.tick += 1`, `ticked`. It becomes three functions in the same order (T4-11a), and `run` calls them one after another on the caller's thread, so every test and the web run today's path.

With the thread on, `Tick.step_physics` (the engine's physics step, main thread) does this:

1. If a tick is in its steps: **wait** for it, then **close** it.
2. `frames.begin_step` (the live replay's feed pumped and this machine's frames sent, as today), which says how many ticks are due.
3. For each due tick: **open** it, hand its steps to the tick's thread; if another is due after it, wait and close first.
4. Return. The last tick's steps run while the frame is drawn.

And `Tick._process` (first in the frame, `PRIORITY` -1000): if the steps are done, **close**. So a display faster than 60 Hz shows a tick as soon as a frame starts after it, and a hand-over never runs inside a frame's passes (the "For T4-11" rule: `Actor.write_view` and `StaffPosesSeen.copy_from` must not run while the looks pass is open; both are the close's, on the thread that runs the pass).

**One wait, everywhere.** The main thread waits for the tick only through one function, which also serves `TreeLater.on_main`: the tick's thread asks and parks, the main thread does the work at its next sync point or inside its wait, then lets it go. Quit, a snapshot, the loading screen and a test all wait through it, so the two threads never wait on each other.

### What is copied, and when

- **First (T4-11e to T4-11g): at the close, on the main thread, by the hand-overs as they are.** Every view but the shots' already has its call there (`SimArea.hands_views`, `Actor.write_views`, `Actors.hand_view`); `ShotView.copy_from` joins them (the manager's `hand_views`), and Feel's readers of single shots follow it.
- What that costs the main thread a tick, as measured by T4-10 (GDScript, whole): the bodies' rows 1.15 to 1.33 ms at 204 bodies (5.9 to 6.8 us a body); the shots 80 to 137 us at the cap of 6,000; `SpellsView` 48 us with 64 beams; `Combat.hand_view` 19 to 21 us; `RoomGrid.hand_view` 8 to 10 us; `ActorsView` 4.5 us; the wound rows about 5 us a winding cast; the hit table a swap (6 us) for a frame's first tick, 0.86 us a row for its second and third. About 1.4 to 1.6 ms at the stress crowd, nearly all the bodies' rows; about 0.3 ms at 50 bodies.
- **Then, if gate 2 says the close is too dear (T4-11h): the copies move to the tick's thread.** It fills back buffers after its steps; the close only swaps (as `HitTable.hand` swaps its columns today). A view keeps its identity and its readers; its arrays change places.
  - **The bodies' rows become columns** by actor id, written by `Actor.write_view` into the back columns: 204 objects of 40 members cannot be swapped cheaply, and columns can. This is the decision between "a native copy" and "dirty rows": **neither first.** Dirty rows save nothing in a fight (every awake body is stepped). A native copy would read each value off a component by name (about 40 a body), which is not known to be faster than the 6 us it replaces, and needs the three libraries rebuilt. Moving the same GDScript to the thread that has time to spare costs the main thread nothing.
  - **The shots:** `copy_from` as it is, on the tick's thread, into a back `ShotView`'s arrays. A native copy of the slots below `_high` only if the tick's thread itself is short (100 us of 9 ms is not).
  - `ActorsView`, `SpellsView`, `CombatView`, `RoomGridView`: the same, their arrays swapped.
- **The draw log.** A detached view's log grows while no frame takes it (a loading screen, a window not drawn). The close takes it past `ShotDrawLog.MOST_HELD` rows (`ProjectileDraw.take_log`, the frame's side, on the main thread), where the manager's step takes it today while attached.

### Moments

The 60 allowed reads run inside the steps, on the tick's thread, as their events are sent (`ViewLater.hear_at`'s moment): they read the simulation as it is then, which is why they may stay. They are functions of view scripts, so the rule is theirs to keep: a moment reads the simulation and its view's services set once at set-up; it writes no member of its view and calls no node built-in. T4-11d adds that to the guard (`tests/support/view_reads.gd`, `moment_problems`). Their kept values are handed to the listener at the close, on the main thread.

Moments that are not moments yet (T4-11d): a cue's shot's tag (`FeelCues.play_cue`) and its caster's anchor (`Spectacle.play_stream_part`) when the cue is played inside a tick, and a lane for a wind-up that ended in the tick it began or was kept through another cast of its staff. Each is handed its values as the event is sent, as `FeelCues.anchor_of` is.

### Laying a biome or a room

Decided 2026-12-02: the places (59 reads) and the walls' set-up readers stay direct reads, on the rule that laying runs only while no frame draws. With the model above that is: **a laying runs on the main thread with the tick parked** (Flow's `_swap_world` through `TreeLater.on_main`; a run's start at the open; a room laid by `BiomeWorld`). T4-11f makes it hold:

- A debug check in the grid's laying functions (`add_place`, `add_wall`, `cut`, `add_mouth`, `wall_outside`, `set_holes`): called on the main thread, the tick parked, or an error. Not verified: that every caller is already there (`BiomeWorld._lay_now` and Flow's room set-up are in `test_tick_nodes.gd`'s `ON_MAIN` list; the manager's `set_walls` and `set_holes` were not traced).
- The three set-up readers (`MouthLooks._find`, `PartyMapView.floor_of`, `Spectacle._fit_marks`) read at the laying, in the handler of its event (heard at once inside `on_main`), not in the first frame after it: by that frame the steps run again and a door (`lock_doors.gd`, `gather_doors.gd`: `shut_mouth`) may write the room's mark of a mouth's cell.
- `void_edges.gd` reads a wall's byte every frame, whose low bits the solid shots' counts write each tick. It gets **a grid of its own that only a laying writes:** one answer a cell, "a room's wall that is no mouth", kept by the one writer of the marks (`RoomGrid._change_marks`) and read through `RoomGridView`. A door writes mouth cells only, which it leaves out, so no step writes it. A byte a cell (0.75 MB at 750,000 cells), written at layings, never copied.

### Between ticks, snapshots, pausing, loading, quitting, a crash

- **Between ticks** (an id opened or closed by `TreeLater.run` after the hand-over, a seal or a door changed by a set-up outside the steps, rows written by hand): the tick is parked then, so whatever changes the simulation outside the steps hands the views over again at once (the tables already do in `clear`, a run's start and a restore). T4-11f: the close hands over after `TreeLater.run` as well when it opened or closed an id. A node freed meanwhile answers null, as today.
- **Snapshots** are taken and restored on the main thread with the tick parked (`net/` on `ticked`, tests between ticks); the restore's caller hands over last, as T4-10c left it. A debug check says so (T4-11d).
- **Pausing.** The stop is the simulation's state; `Tick._show_stop` writes the tree's pause at the open, on the main thread. A tree paused while the sim is not stopped runs no tick, decided in `step_physics`. A hold runs the open and the close with no steps.
- **The loading screen** (`core/loading`, last autoload): a world is built inside `on_main`, the tick parked for its whole length. Frames go on drawing the loading screen from the views as the last close left them.
- **Quitting.** The Tick's `_exit_tree` tells the thread to end and waits through the one wait. A run left for the menu is a command (the open).
- **A crash in the tick's thread.** A script error in a step ends that function and the steps go on, as on the main thread today; the error log shows it. A hard crash ends the process, as today. A step that never returns hangs the main thread at its next wait, as today. A thread that will not start (`Thread.start` fails): the game goes on in one thread, attached, with a warning.

## 3. Determinism and online play

- **The thread changes when the steps run, never what they compute.** The open, the steps and the close are today's code in today's order; the open and the close run with the tick parked; the steps read only what the open wrote and write only the simulation. Input is applied at the open. No step reads real time (`test_sim_rules.gd`).
- **Held by:** `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd` as they are (they call `Tick.run`, one thread), and a new test (T4-11g) that plays the recorded games with the thread on and compares the whole state's hash every tick with a one-thread run.
- **Pacing.** The engine's physics steps ask for ticks as today (`max_physics_steps_per_frame=3`, `Frames.begin_step`); the thread runs them. If the thread falls behind, the main thread waits at its next physics step: the frame takes as long as the tick, as today but without the view's time on top. No tick is skipped; the picture never runs ahead; a frame with no new tick draws the same views again (the shots still by `Engine.get_physics_interpolation_fraction()`, the looks by frame time, as today on a display faster than the tick). **No interpolation is added.** The bodies have none today and get none.
- **Lockstep.** `net/` stays on the main thread and knows nothing of this. A guest's `begin_step` pumps its feed and sends its frames at the physics step, the tick parked; its catch-up ticks (up to 3) are each opened, waited for and closed in turn. The host's order is the open's. Input delay (`NetDelay`) is counted in ticks and is unchanged. **One thing moves:** `ticked` is sent by the close, so the host's `after_tick` sends a tick's frames up to one tick later than today (at the next sync point, not right after the steps). Not measured. T4-11i measures it with `tools/online_pair.sh`; if `D` rises, the fix is the host sending a tick's frames at its open, a change in `net/` and the Tick's signals, planned then.
- **The hash checks** (`NetChecks`, on `ticked`) read the state at the close, parked: the same state as today.

## 4. Platforms and the switch

- **Desktop only.** The web never starts this thread: its build is threaded, but its threads are a fixed pool of workers made before the game starts (native/README.md, "How many"), and a thread asked past them never starts while the main thread waits for it. The web runs `Tick.run` on one thread with every view attached, nothing copied. That path is today's, stays the reference and the fallback, and is what every test runs unless it asks otherwise.
- **Three modes** of the Tick (`core/sim`, a new `tick_thread.gd`): **one thread** (attached; the web, the tests, the fallback); **waited** (the steps on the thread, the main thread waiting for them: no two threads ever run at once, so it is safe from T4-11a on and is what the guards play); **threaded** (the main thread goes on).
- **The switch is a machine setting,** as `native_threads` is: never a `SessionRules` field, since it does not change the game (the hash test is the proof) and two machines of one online game may differ. Off by default until gate 2 and the owner's playtest; until then set by a command-line argument and the settings file. Read once at start: the mode never changes in a run.

## 5. The worth of it

From perf-plan.md's own tables (headless, x86, before T4 and C6 were finished; **not measured again here**):

| Scene | The tick S | The view V | Today | With the thread | |
|---|---|---|---|---|---|
| One player, no foe | 1.6 | 4.4 | 6.0 ms | 4.4 + the close | Nothing won; a tick of latency paid |
| The 4p apart equal fight | 9.0 | 11.8 | 20.8 at one tick a frame; 25.6 by the catch-up model (39 fps) | 11.8 + the close | The case it is for |
| The same after changes 1 to 3 (the plan's estimate) | 6.5 | 8.3 | 14.8 | 8.3 + the close | Fits already; the thread buys room for the renderer and slower machines |
| The desktop's caps (200 foes, 6,000 shots) | 24.9 (later runs: 13 to 18 for the timed steps) | 5.5 | 103.9 at three ticks a frame | at most V less a frame | The tick alone does not fit 16.7 ms. A few percent |

- **11.8 ms is a ceiling, not a forecast.** The close stays on the main thread: the copies (0.3 ms at 50 bodies, 1.4 to 1.6 at 204, until T4-11h), `ViewLater.run` (the views' handlers of a tick's events: not measured apart), `TreeLater.run`, `show_places`. And two threads of script may slow each other (above).
- **The price:** one tick of latency while it is on; the copies; a second way for bugs to hide.

**The gates.**

- **Gate 0, in T4-11a, before any code:** S, V and the close's parts measured today in the 4p fight and at the desktop's caps (`bench/`'s scenarios, headless, alternating runs; the owner's machine with its GPU for the frame). If S + V is at or under 12 ms in the 4p fight on the owner's machine, the thread has nothing to win there: stop after T4-11a unless the owner says otherwise (Q4).
- **Gate 1, after T4-11e (the cost):** every view detached on one thread. The whole suite green that way; the per-tick hash equal; the drawn frames equal where a test compares them; the close's cost within what T4-10 measured (1.6 ms at 204 bodies) and no pass of the frame slower beyond the spread.
- **Gate 2, after T4-11g (the win):** the 4p fight with the switch on and off, alternating, three runs each, headless and on the owner's machine. Go if the frame's mean and p95 fall by 20% or 3 ms (Q3), the hash is equal every tick, ordinary play is no slower than 0.3 ms a frame, and the error log is empty. Else no-go.
- **Kept on a no-go:** the Tick in three parts, the waited mode and its guard (a step calls nothing of the main thread's), the listeners' guard, the flags by thread, the statics named, the moments' rule, the laying's check, the void's grid, the detached mode as a test of the views. The thread's switch stays off or is taken out in one PR.

## 6. The steps

One PR a step, each from the latest main, each leaving every test green on one thread. "Start" names files to read first, not all a step touches. No step changes simulation state, a hash or a snapshot; one that would has gone wrong.

1. **T4-11a, the Tick in three parts, the waited mode, the inventory as a guard; gate 0.**
   - Goal: `Tick.run` cut into the open, the steps and the close, called in order (no behaviour changed). Which areas step is worked out at the open (the tree's pause and `process_mode` are read there, not in the loop). A new `core/sim/tick_thread.gd`: the thread, the one wait (which serves `TreeLater.on_main`), and the waited mode. A guard test that plays the recorded game of `test_tick_nodes_game.gd` and the four-bot smoke run in the waited mode and counts, by script and function, every engine error of the thread guard (a `Logger`, as `bench/error_log.gd` is) and every listener of a simulation signal run on the tick's thread whose script is neither simulation nor a view `test_view_listeners.gd` holds. Budgets: today's counts, each named.
   - Start: `core/sim/tick.gd` (`run`, `_run_steps`, `step_physics`), `core/sim/sim_area.gd` (`is_stepped`), `core/sim/tree_later.gd` (`on_main`), `tests/core/test_tick_nodes_game.gd`, `tests/core/test_view_listeners.gd`, `bench/error_log.gd`.
   - Not to touch: any area's step; `net/`; the views.
   - Proof: `test_tick.gd`, the determinism and snapshot tests, the new guard; the stress benchmark shows no difference beyond its spread. Gate 0's numbers in the PR.
   - Risk: low. The waited mode is used by the guard alone.
   - Leaves: the guard's list, which is T4-11c's work; the numbers for Q4.
2. **T4-11b, the flags and the statics by thread.**
   - Goal: `ViewLater.holding`, `TreeLater.holding`, `Sim.stepping` and `Actor.views_later` hold only for the tick's thread in its steps (asked of `tick_thread.gd`); a relay or a tree change on the main thread meanwhile is made at once. Every static member of the simulation's folders and `core/sim` is named in a test as the tick's, the frame's, or made before play; a cache both fill is filled before play; a new one fails until named.
   - Start: `core/sim/view_later.gd` (`relay`), `core/sim/tree_later.gd`, `core/sim/sim.gd`, `gameplay/actor/actor.gd` (`views_later`, `_due_ids`), `gameplay/actor/caster.gd` (`_cache`, `_trials`), `tests/core/test_state_declared.gd`.
   - Proof: a test that sends an event and frees a node from the main thread while the waited steps run and finds both made at once and the kept lists whole; the suite.
   - Risk: low to middle (the flags are read in hot paths: measure `Actor.set_place` and `ViewLater.relay`).
   - Leaves: nothing.
3. **T4-11c, a step calls nothing of the main thread's: the guard to 0.**
   - Goal: every entry of T4-11a's guard moved. Known already: the looks a step steps itself (decoys' `tick_step`; the local stop's catch-up, which becomes a mark in the body's view row the frame's looks pass plays); `get_children()` and `get_parent()` of a body in play (`phases.gd`, `prop_body.gd`, `Actor.die`, `_end_possessions`, `parent_xform_now`); names set on a body in the tree; `InfusionTable.publish`; the listeners outside the views (`net_play.gd`'s three, then `ViewLater.hear`); `ticked` sent by the close. In two PRs by area if the guard lists more than about 20.
   - Start: the guard's output; `gameplay/actor/actor.gd` (`step`, `tick_step`, `die`), `gameplay/ai/entities.gd`, `gameplay/actor/phases.gd`, `gameplay/actor/body_view.gd`.
   - Proof: the guard's budgets 0; `test_tick_nodes.gd`'s actor budgets lowered with it; a test of the stop's pose drawn as before (the looks' nodes compared); the determinism and snapshot tests.
   - Risk: middle. The stop's pose may show a frame later than today.
   - Leaves: R1 held by a test.
4. **T4-11d, the main thread writes the simulation only while it is parked: the check, the moments' rule, the frame's last writes.**
   - Goal: (1) a debug check, compiled to nothing in release, at the simulation's doors (`Events.apply_command`, `Tick.begin_run`, `SimArea.join`, `Sim.chance`, the actor table's open and close of an id, the manager's spawn and `clear`, the runtime's cast, `Snapshot.take` and `restore`): called by the main thread while the steps run is an error with its stack. (2) The moments' rule in `tests/support/view_reads.gd`: a moment and a moments' helper write no member of their view and call no node built-in. (3) The moments that are not moments yet (a cue's tag and anchor, the lanes' cancelled and kept wind-ups). (4) What the frame writes that a step reads, and the reverse: `tail_births_on`, `tail_births_cap`, `tail_thin_most` told to the manager at the open; the draw log taken at the close past its bound, never in a step; `register_body`'s resizing of the drawing's arrays and the batch nodes' catch-up at the close; `light_rows` a buffer the frame owns; `look_of` filled for every card before play. (5) `ShotKernel`'s members read for scratch a step and the draw share.
   - Start: `core/projectiles/projectile_draw.gd` (`take_log`, `_lay_end`), `projectile_manager.gd` (`step`, `register_body`), `shot_view.gd`, `gameplay/feel/feel_cues.gd`, `spectacle.gd`, `lanes.gd`, `tests/support/view_reads.gd`, `native/src/shot_kernel.h` (read only).
   - Not to touch: `native/` (if (5) finds shared scratch, say so and stop: it is a step of its own, with the libraries rebuilt).
   - Proof: the check silent through the waited guard's games; a test that calls a door from the main thread in waited steps and sees the error; `test_shot_view.gd`, `test_native_kernel.gd`, the view guards.
   - Risk: middle (the manager's hot path).
   - Leaves: R2 held where it can be without a sanitizer.
5. **T4-11e, the views detached in the game, on one thread; gate 1.**
   - Goal: a mode of the game (the machine's switch, off by default; a test's argument) in which every view is detached and the tick still runs on the main thread: `ShotView.copy_from` called by the manager's `hand_views` with the others, Feel's single-shot readers following it. The frame then reads only copies, provable by every test there is.
   - Start: `core/sim/tick.gd` (the close), each view's `detach_view` and `hand_view` (`actors.gd`, `projectile_manager.gd`, `spells.gd`, `combat.gd`, `room_grid.gd`), `tests/core/test_shot_view.gd`, `tests/support/run.gd`.
   - Proof: the unit suite run detached, locally once with `tools/ptest.sh` (said in the PR), and in the PR's check by a test that plays the recorded games both ways and compares the hash every tick and the drawn frames' hash trace; `tests/benchmark/looks_cost.gd --detached`, `spells_view_cost.gd --detached` and the stress benchmark for gate 1.
   - Risk: middle. Whatever T4-10 missed shows here as a wrong picture, not a crash.
   - Leaves: gate 1's numbers; a list of what differed.
6. **T4-11f, laying, the void's grid, between ticks.**
   - Goal: section 2's laying rule (the check in the grid's laying functions; the three set-up readers read at the laying's event); the void's own grid through `RoomGridView`; the close hands over again after `TreeLater.run` when an id opened or closed; a look's set-up hooks (`face.gd`, `creature_look.gd`, `prop_look.gd`, `boss_presence.gd`, the dummy's full health) run at the close or before the body is in play, never beside the steps; a body's shape changed after it is in play asks `seen.retake_shape()`.
   - Start: `core/projectiles/room_grid.gd` (`_change_marks`), `room_grid_view.gd`, `gameplay/feel/void_edges.gd`, `mouth_looks.gd`, `party_map_view.gd`, `spectacle.gd` (`_fit_marks`), `gameplay/flow/biome_world.gd`, `tests/core/test_view_reads_sim.gd` (allowance (d) goes to 3).
   - Proof: `test_room_grid_view.gd` (the new grid against the wall grid cell by cell through every writer, a door shut leaving it as it was); the void's motes drawn as before; the detached games of T4-11e.
   - Risk: low.
   - Leaves: every line of "For T4-11" answered but the copies' cost.
7. **T4-11g, the thread, behind the switch; gate 2.** *The owner's eyes.*
   - Goal: the threaded mode as section 2 says (`step_physics`, the close in `_process`, quitting, a thread that will not start), desktop only, off by default. A test that plays the recorded games threaded and compares the hash every tick with one thread, many times over, with the main thread made to work or sleep by chance between sync points (its own dice: view code) so the two threads overlap differently each time.
   - Start: `core/sim/tick_thread.gd`, `core/sim/tick.gd`, `core/settings` (a machine setting, beside `mote_density.gd`; `native_threads` is the manager's member), `tests/smoke/four_bot_runner.gd`.
   - Proof: the new test; the four-bot smoke run threaded with an empty error log; gate 2's numbers; the owner plays with the switch on and off.
   - Risk: high. This is the first PR in which two threads run at once.
   - Leaves: go or no-go.
8. **T4-11h, the copies on the tick's thread** (only if gate 2 shows the close above about 0.5 ms a tick).
   - Goal: back buffers filled after the steps, swapped at the close; the bodies' rows as columns by actor id. Native only if measured and needed, then with `ci/build/native.sh linux web windows` and the libraries committed.
   - Start: `gameplay/actor/body_view.gd`, `core/projectiles/shot_view.gd`, `hit_table.gd` (`hand`, the pattern), `core/actors/actors_view.gd`.
   - Proof: the views' tests detached (`test_body_view.gd`, `test_shot_view.gd`, `test_actors_view.gd`, `test_spells_view.gd`); `looks_cost.gd` (a detached answer no slower); the close's cost; T4-11g's hash test.
   - Risk: middle.
   - Leaves: the close a swap.
9. **T4-11i, pacing, latency and online.** *The owner's eyes.*
   - Goal: what the owner felt in T4-11g's playtest; the latency measured (an input to its picture, in frames, switch on and off); `tools/online_pair.sh` with the host threaded, the guest threaded, and both (`D`, the hashes); the host's frames sent at the open if `D` rose; the loading screen and a world's swap watched for the stall `on_main` gives.
   - Start: `core/sim/tick.gd`, `net/README.md`, `net/net_play.gd` (`after_tick`), `tools/online_pair.sh`.
   - Proof: the measurements; the online pair's hashes.
   - Risk: middle. What changes here a player feels.
   - Leaves: the default decided (Q2).
10. **T4-11j, the edges, the guards' gaps, the default.**
    - Goal: the guards' four open gaps (a holder handed on whole under a name with no type, a body held as a plain `Node`, a holder in a container, a helper called through a `Callable`): closed, or named with why they cannot be; the READMEs (`core/sim/README.md` "The tick's thread", `core/README.md`, `gameplay/actor/README.md`, AGENTS.md's "One clock" line); the switch in the settings menu if Q5 says so; on by default on the desktop on the owner's go.
    - Proof: the guards' mutation checks; the daily builds' smoke runs threaded on Linux and Windows.
    - Risk: low.
    - Leaves: change 4 done.

| Step | `native/` | The owner's eyes |
|---|---|---|
| T4-11a to T4-11f | no | no |
| T4-11g | no | **yes** (the switch on: stutter, input lag) |
| T4-11h | no as planned; yes only if measured and needed | no |
| T4-11i | no | **yes** |
| T4-11j | no | no (the menu's line, if Q5) |

## 7. Risks, ranked

| | Risk | What would catch it |
|---|---|---|
| 1 | **A race the guards do not see:** the main thread reads or writes a simulation object while the steps run, through a path no scan knows (a `Callable`, a holder in a container, a plain `Node`). GDScript has no thread sanitizer | T4-11d's check at the simulation's doors; T4-11g's hash test with the overlap shaken; the engine's own guard for nodes (debug builds); the views' four guards with their gaps closed (T4-11j). None is a proof: a race can pass them all |
| 2 | **The two threads wait on each other** (`on_main` against quit, a snapshot, the loading screen) | The one wait serves `on_main` (T4-11a); a test that quits and takes a snapshot while a world is swapped |
| 3 | **A wrong picture, not a crash:** a view a tick behind, a look set up beside the steps, a body opened between ticks | T4-11e's drawn-frame traces on one thread, before a thread exists; the owner's playtests |
| 4 | **The game parts between machines or runs** | The determinism and snapshot tests; the threaded hash test; `tools/online_pair.sh` |
| 5 | **It wins too little:** the close, the copies and two threads of script eat the gain | The gates. Gate 0 costs a measurement |
| 6 | **The latency is felt** | The owner, T4-11g and T4-11i, with the switch |
| 7 | **The release build has no guard,** so a bug shows only as a rare crash there | The check of T4-11d kept in the debug smoke runs; the daily four-bot run threaded |
| 8 | **Windows and its drivers** (the daily build is the only test there) | The daily's smoke run threaded; the switch off as the fallback |

## 8. "For T4-11", line by line

| The list's line | Answered by |
|---|---|
| Laying is a hand-over point: the places' 59 reads, the walls' set-up readers | T4-11f (the check; the readers read at the laying) |
| `wall_image` and `PartyMapView.floor_of` read a mouth's mark a door may write | T4-11f (read at the laying, the tick parked) |
| `void_edges.gd`: the walls' marks apart from the counts | T4-11f (its own grid, written by layings alone) |
| `ShotView.copy_from` called by nobody; Feel's single-shot readers follow it | T4-11e |
| A hand-over must not run while the looks pass is open | Section 2: the close runs on the main thread, first in the frame or in the physics step |
| The bodies' rows 1.15 to 1.33 ms: a native copy or dirty rows | Decided: neither first. At the close until gate 2, then columns filled on the tick's thread (T4-11h) |
| `ActorsView`'s and `SpellsView`'s buffers given back and taken each copy | T4-11h (arrays kept and swapped) |
| The shots' about 24 arrays: a native copy below `_high` | Decided: not unless the tick's thread is short (T4-11h) |
| The hit table's copy a row at a time for a frame's second and third tick | Stays: 0.25 ms for 300 rows, only in a catch-up frame |
| `Combat.hand_view`, `RoomGrid.hand_view`, the wound rows | Stay (under 40 us together); swapped with the rest in T4-11h |
| The step takes the draw log past `MOST_HELD` while attached; a detached log grows | T4-11d (the close takes it) |
| The drawing writes `tail_births_on`; the frame owns `tail_births_cap`, `tail_thin_most` | T4-11d (told at the open) |
| `register_body` in a step resizes the drawing's arrays; the batch nodes' catch-up reads the manager | T4-11d (at the close) |
| `light_rows` hands out the buffer the batch uploads | T4-11d |
| `look_of` reads a card into `_looks` at the frame's first ask | T4-11d (filled before play) |
| A cue's tag and anchor inside a tick | T4-11d (moments) |
| A lane for a wind-up cancelled in its tick, or kept through another cast | T4-11d |
| An id opened or closed between ticks; a seal or door changed by a set-up; rows written outside a tick | T4-11f (handed over again while parked) |
| After a snapshot restored the caller hands over last | Kept; the check of T4-11d holds where restores run |
| A look's set-up hook reads its component's signal as it is set up | T4-11f |
| A row written as an id opens in the steps is the tick's write | Stays, and is right: no frame reaches that body before the close |
| A step steps the looks itself in two places | T4-11c |
| A body's shape changed after it is in play | T4-11f (`retake_shape`, asked by whoever changes it) |
| The guards' four open gaps | T4-11j |
| `TreeLater.on_main`: the tick's thread hands it over and waits (core/sim/README.md) | T4-11a (the one wait) |
| `ViewLater.run` moves to the main thread's frame (T4-9b) | Section 2: it is the close's |
| Feel's own hand-over of the hit rows | Done by T4-10f (third part); nothing left |

## What was not verified

- That the engine's thread guard is left out of release templates (believed).
- The count at run time of what a step calls that is the main thread's: only the static count above. T4-11a makes it.
- The listeners of simulation signals outside Feel, the HUD, audio, the looks and `net_play.gd`.
- Where `InfusionTable.publish` is called from; that every caller of the grid's laying functions is on the main thread already; the manager's `set_walls` and `set_holes`.
- Whether a kernel object keeps scratch that a step and the frame's draw both use.
- Whether connecting a signal on one thread is safe while another reads its connections.
- Every number in section 5 is perf-plan.md's, taken before T4 and C6 were finished; none was measured again. The cost of `ViewLater.run`, `TreeLater.run` and `show_places` apart is not known.
- The two-thread GDScript timing is four runs of one small loop, not the game.
- What `net/` loses when `ticked` is sent at the close.

## Open questions for the owner

**Q1. One tick of added latency while the thread is on.** With the thread on, the picture shows the tick before the one being computed: a press shows 16.7 ms later than today at 60 Hz, always (less on a faster display). Recommended: accept it as a constant, and judge it by playing with the switch at T4-11g. The other way is to wait for a tick that is short (ordinary play) and overlap only when it is long (big fights): no latency when the game is light, but the latency then jumps as a fight grows, which is felt as a hitch. Not recommended; it can be tried in T4-11i if the constant is felt.

**Q2. Who gets the thread by default.** Recommended: off for everyone until gate 2 and your playtest; then on for every desktop machine with four cores or more, with Off in the settings as the fallback. The other way is on only when it is needed (four players, or a machine whose frames run slow): it spares light games the latency, but the mode cannot change within a run, so it would be decided as a run starts, by a guess.

**Q3. The go or no-go number at gate 2.** Recommended: go on only if the 4p fight's frame (mean and p95) falls by at least 20% or 3 ms on your machine with its GPU, with ordinary play no slower. Below that the thread is not worth its latency and its risk, and the work stops with the guards kept and the switch off.

**Q4. Stop at gate 0 if the fight already fits.** The plan's numbers are from before change 2 and the rest of change 4 were finished. If the 4p fight's tick and view together are at or under 12 ms on your machine today, the thread has nothing to win in the case it is for. Recommended: then stop after T4-11a and put the time elsewhere (change 5, the web). The other way is to go on to gate 1 anyway, for slower machines than yours, which nobody has measured.

**Q5. Where the switch is.** Recommended: a command-line argument and the settings file until gate 2; after a go, one line in the settings menu ("Simulation thread: On / Off") so a player with a problem can turn it off and say so in a report. The other way is to keep it out of the menu for good.

**Q6. Online, the host's ticks may leave later.** With the thread on, the host sends a tick's frames when the tick is closed, up to one tick later than today, which may add a tick to the guests' input delay. Recommended: measure it in T4-11i first, and only if the delay rises let the host send a tick's frames as the tick opens (a change in `net/`). The other way is to make that change before the thread is first played online.
