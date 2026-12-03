# Sim

## Purpose

The simulation's tools, so the same inputs give the same game, to the bit, on every machine: `StateWalk`, `SimHash`, `Desync`, the autoload `Tick`, `Sim` (time, chance), `DMath`, `SimFresh`, `SessionRules`, `RunUnlocks`, `Snapshot`, and the input path (`InputFrame`, the autoload `Frames`, `Replay`, `LiveFeed`, `FrameSource`). Claude only, like all of `core/`.

## The simulation folders

Every script in these folders, and every inner class of one, is a **simulation script** (`StateWalk.FOLDERS`): simulation by default, so a new gameplay folder is covered the day it gets its first script (N9).

| Folder | Why |
|---|---|
| `core/actors/` | the actor table: who an actor is |
| `core/items/` | the item stacks an inventory holds (items I3) |
| `core/projectiles/` | every shot, its hits and its trails' samples |
| `core/spells/` | the spell runtime, staffs, carriers |
| `gameplay/` | every gameplay area (actor, ai, combat, coop, flow, player, and any new one), but `gameplay/feel/` |

`gameplay/feel/` is view as a whole (`StateWalk.VIEW_FOLDERS`); `core/sim/` is not simulation. View code may use real time and its own dice, and only reads the game.

## The line (N9)

`tests/core/test_sim_rules.gd` (`RULES`) fails a simulation script on: **the clock** (`Time`, `OS.get_ticks_*`, engine frame counters, time scale, timers, tweens, `await`, deferred calls, `_process`, `_physics_process`); **the dice** (`randf`, `randi`, `randomize`, `RandomNumberGenerator`); **engine maths** (`sin`, `atan2`, `pow`, `Vector2.rotated`, ...); **input** but the seat's frame (`Input`, `InputManager`, `LocalInput`, `PlayerInput`, the mouse); **the picture** (`get_viewport`, `Camera2D`; the room's size is `RoomBase.size_in`); **instance ids** kept as state. Drawing code in a simulation script is a function named in its `VIEW`, or a line marked `# view: why`; `tests/core/test_determinism.gd` fails one that writes state.

## Contract

- **State by default.** Every member of a simulation script is state, except what its lists name (a subclass names its own, `DERIVED_BEAM`):
  - `DERIVED`: services, caches, scratch, instance ids; never walked.
  - `VIEW`: read and written only by the drawing; never walked.
  - `REFS`: other bodies, walked as who they point at (an actor by its id).
  - `SPARES`: free lists of records set whole when taken; walked as their size.
  - `BY_ACTOR`: tables by actor id; state, hashed per id via `actor_parts() -> int`, `actor_part(id) -> Array` (and `actor_part_problems()`).
  - A view script in a simulation folder: `const VIEW_ONLY: bool = true`.
- **Made once, or waiting.** Never changed after it is made (compiled staffs, `HitProfile`, `AIBehaviour`): `const FROZEN: bool = true`, one leaf, kept as itself in a snapshot; never branch on which copy you hold. A per-row record that mostly waits: `func idle() -> bool`.
- **What state may hold:** values, arrays, dictionaries (keys are values), objects of scripts, owned simulation nodes, nodes with an int `id`, resources from files. A Callable, Signal, RID, engine object or service is a problem.
- A `static var` never holds state (DERIVED or VIEW; `tests/core/test_state_declared.gd`). A seed nobody chose: `SimSeed.fresh()` only.
- **Static members** (perf plan T4-11d): a static belongs to no object, so only its name says which thread writes it once the tick has its own. Every `static var` of the simulation's scripts and of `core/sim/` is named in `tests/core/test_statics_named.gd` (`STATICS`) as one of three kinds, and a new one fails there, with its file and the fix, until it is named:
  - **the tick's:** the simulation's own, written in a step or by the main thread while the tick is parked (the open, the close, a run's start, a snapshot, `on_main`); no drawn frame reads or writes it.
  - **the frame's:** the main thread's; no step reads or writes it. One a step still writes today is in `OWED` with the step of the plan that moves its writer.
  - **made before play:** filled before any tick steps and only read after, by either. Its line lists the functions that may write it (a set-up, a test's switch), and the test holds every write in its file to those and fails a game script that sets it through its class.
  - **A cache filled at first use that both a step and a frame would fill is filled before play** (in a set-up: `Carriers`' by the Spells autoload's `register_bodies`, held full at boot by `FULL_AT_BOOT`), or split in two. A cache only the simulation asks is the tick's as it is (`Caster._cache`, `_trials`). The kind of a tick's or frame's static is its author's trace of who calls its writers; no scan checks it.
- **The hash** (`SimHash`): `areas`, `whole`, `area`, `of`, `slice` (spread over ticks), over `Tick.state_areas()`. Only `SimHash` calls `actor_parts`/`actor_part`. **Desync:** `capture(areas)`, `first_parting(a, b)`, `compare(a, b)`.
- **Never in a normal build's tick:** walker, hash and report run in tests, tools, replays and the netcode.
- **Instance ids are not identities:** keep the actor's key (`Actors.key_of(id)`, `target_of_key`); an instance id only as a DERIVED lookup.

## The tick (N3a)

- The autoload `Tick` runs `Frames.tick`, then `Tick.STEPS` in order (bodies by actor id, `Tick.BODIES`), each with `Tick.DT` (1/60 s). The clock is `sim.tick` (state); never scale engine time.
- **A tick is three parts** (perf plan T4-11b, docs/milestones/perf-t4-11.md), and `Tick.run` is the three in order on the caller's thread:
  - `open(delta) -> bool`, the main thread's: `Frames.tick` (the frames, the commands), the stop shown (`_show_stop`, the tree's pause), stopped or held decided and the hold counted down, and which areas' nodes may step (`SimArea.may_step`, kept by step). False for a held tick, which has no steps.
  - `steps(delta)`: every step of `Tick.STEPS` in order, the bodies among them, and nothing else. It asks the scene tree nothing of an area: it reads the open's list and the area's `ticking` (its own word, heard at once). The list is worked out again after an `on_main`'s work (`TreeLater.after_main`, the Tick's for the length of its steps), on the main thread. A step never changes a node's `process_mode` or the tree's pause itself. (A body's own `is_inside_tree()` and `can_process()` are still asked in the bodies' step: T4-11c's guard and T4-11e.)
  - `close()`, the main thread's: after steps, the views' hand-overs, `ViewLater.run`, `TreeLater.run`, the bodies' places shown (a held tick hands nothing over); then `Frames.stood` for a stopped or held tick, what the views were told heard, `sim.tick += 1`, `ticked`.
  - Whoever calls the parts by hand calls `open`, `steps` if it said true, then `close`, each once; nothing of the simulation is called between them.
- An area joins in `_ready`: `SimArea.join(self, &"Key")`, then `steps(key, call)` (key in `Tick.STEPS`), `renewed_by(begin_run)` or `fresh_because(reason)`, `takes_rules(take_rules)`, and `hands_views(call)` for an area that hands the views a copy of what they read (perf plan T4-10: called at each tick's end, after the steps and before `ViewLater.run`; the projectile manager's hit rows and its room grid's view, `hand_views`; Combat's view, `hand_view`; the spell runtime's, `hand_views`). The actor table, the Tick's own and no area, hands its view over at the same place (`Actors.hand_view`, core/actors/README.md, "The views' copy"), each body's view row just before it (`Actor.write_views`, perf plan T4-10d, gameplay/actor/README.md, "A body's view row"). A new stepping area adds its key to `Tick.STEPS` (and `Tick.RUN_ORDER` if renewed).
- A step changes no node (perf plan change 4, the tick on its own thread; `tests/core/test_tick_nodes.gd` counts each area's node work): a node the simulation frees, adds or removes is handed to `TreeLater` (`core/sim/tree_later.gd`: `free_node`, `add`, `remove`; `free_at_once` for a `free()` of a node still in the tree, gone for the simulation at once: what it keeps asks `TreeLater.is_gone`, never `not is_instance_valid`, of a node a step may free), changed once the steps are done in the order asked (at once outside them), never `queue_free()`, `add_child` or `remove_child` in a step. **A node freed in the steps is gone at the tick's close** (`TreeLater.run`): it stays in play to the steps' end, leaves the tree in its place in the order (its exit runs then: a dead body's id closes) and is deleted once the close's changes are made, never left to the engine, which deletes at the physics step's end, after the step's other ticks when it runs several (a live replay or an online client catching up; `tests/core/test_dead_body_leaves.gd`). A free asked by an exit the close runs is made in the same close; an `on_main`'s work leaves the frees for the close. A node added or removed in the steps is in or out of play at once: the simulation asks `TreeLater.in_play(node)`, never `is_inside_tree()`, of a body it may meet (a body entering play there, `Actor.enter_play`, is in the game before its node is in the tree). The sim the Tick steps is `Sim.stepping` meanwhile.
- **The one exception, `TreeLater.on_main(work)`:** a whole world built and shown, or taken down, cannot wait for the steps' end and is no body's (a run started from the hub's stone, the intro's end, the party's return to the hub). Flow's `_swap_world` hands it to `on_main`, its only caller (`tests/core/test_tick_nodes.gd` fails for another), and the world's functions say so at run time (`Flow._world_only_outside`, BiomeWorld's own check). Inside it the steps' holding is lifted, so every change is made at once, as outside the steps, and the game plays and hashes as before (`tests/core/test_world_swaps.gd`). On one thread it runs at once; asked by the tick's own thread it is handed whole to the main thread, which does it inside its one wait ("The tick's thread").
- **The tick's thread** (perf plan T4-11c, `core/sim/tick_thread.gd`; nothing in the game uses it yet, and never the web: `TickThread.available`):
  - `TickThread`: `start()` makes the thread once, parked on a semaphore; `hand(steps)` opens the steps on it; `wait()` is **the one wait**, the only way the main thread waits for them; `run(steps)` is both; `end()` waits for the steps in hand and joins it (the Tick's, as it leaves the tree or is freed: quitting never leaves a thread parked). No real time: a wait is a semaphore's.
  - **The one wait serves the tick's thread:** `TickThread.ask_main(work)` asked in the steps parks the asker, the main thread calls `work` inside its wait and hands the answer back, so the two never wait on each other. `TreeLater.on_main` asks through it (its whole body: the kept calls made, the work, `after_main`). `TickThread.park(work)` is the same for a test: the main thread acts while the steps are open.
  - `TickThread.in_steps()`: the caller is a tick's thread, in its steps.
  - **The steps' flags** (perf plan T4-11d): `ViewLater.holding`, `TreeLater.holding`, `Actor.views_later` and `Sim.stepping` are the Tick's word, set and ended by it alone (tests set them by hand). **On one thread each holds for whoever asks, as ever.** With the steps on the tick's own thread each holds **for that thread alone**: the Tick tells each flag whose it is on the main thread, from before the hand-over until its wait is over (`Tick.run`, `_flags_for`: `ViewLater.holding_for`, `TreeLater.holding_for`, `Actor.views_later_for`, a thread's id or `ANYONE`), so what the main thread does beside the open steps (a test's `TickThread.park`; a drawn frame from T4-11j) is done at once and never joins the tick's lists: an event it sends is heard at once, a node it frees, adds or removes is changed at once, a body it moves has its node set too. The one exception is `TreeLater.on_main`'s work, which is the steps' own, done by the main thread in the parked asker's place: the flags are the main thread's for its length (`TreeLater.flags_to`), so its kept calls, its tree changes and its work compute what they do on one thread (a move there writes the row alone). Ask `ViewLater.held()` and `TreeLater.held()`, never the bare `holding`, where the caller may be another thread; `Sim.stepping` is read only where `TreeLater.held()` said yes (`Actor.enter_play`). The hot paths (`ViewLater.relay`, `Actor.set_place`) ask a member of their own class after the flag: a call of `TickThread` there cost 0.14 us each (`tests/benchmark/tick_flags_cost.gd`). `tests/core/test_tick_flags.gd` parks a step and checks each.
  - **The waited mode** (`Tick.waited`, a test's, off by default: no thread is ever made): `run` hands the steps to the thread and waits. The engine's checks of a node's calls are off for the tick's thread there (`TickThread.checked`, `Thread.set_thread_safety_checks_enabled`), the main thread being parked, so the game computes the same to the bit. With them on (`Tick.waited_checked`, the default of a `TickThread`, and what T4-11j needs) Godot refuses every call of a node in the tree from the tick's thread, with an error, and the call is not made: **a node looked up is null, a place read is zero.
  - **`Texture2D.get_image()`** (a look's `TexturePage.regions_of` at set-up) never returns on the tick's thread while the main thread waits (seen headless; other calls that ask the RenderingServer for an answer were not tried): nothing of a view is set up in a step.
  - **The guard:** `tests/core/test_tick_thread_guard.gd` plays the recorded run and the four-bot smoke run on one thread, then waited: the state hash equal at every tick, the bots winning, nothing logged, and every listener a simulation signal runs on the tick's thread that is neither the simulation's nor a held view's (`tests/support/thread_listeners.gd`) in its `LISTENERS` by name (the benchmark's own bots and runner alone: a listener outside the simulation hears through `ViewLater`, as the input manager's and `net/`'s do).
  - **R1 is held by a test** (perf plan T4-11e): `tests/core/test_tick_thread_refused.gd` plays both games with the engine's checks on (`Tick.waited_checked`) and `tests/core/test_tick_thread_scenes.gd` a scripted run of what they miss (every carrier cast, a decoy, a boss's phase and its adds, possessions begun and ended). **Nothing may be refused:** there is no budget. The checked game's state hash equals the one-thread game's at every tick, which is also the proof it is the same game.
    - **Reading a failure:** `get_children < brain.gd:setup` is the engine's call and the script function that made it in a step, with its backtrace. Keep the call out of the steps; never widen the test.
    - **Allowed from the tick's thread** (Godot 4.7.2, probed: docs/milestones/perf-t4-11.md, section 1): a script's members and methods of any node, `get`/`set` by name of a script's member; of a node in the tree also `name` read, `get_parent()`, `is_inside_tree()`, `get_tree()`, `get_path()`, `get_index()`, `can_process()`, `queue_free()`, `call_deferred`; everything of a node **out of the tree** (a body being made: `add_child`, its place, its signals); signals of an object that is no Node (the bus, a body's `_signals`); `x as Actor`, `x is Actor` and a script-typed variable.
    - **Refused** (an error, and the call is not made): of a node in the tree, `position`, `global_position`, `rotation`, `visible`, `modulate`, `z_index`, `material`, transforms, `get_children()`, `get_child*`, `get_node*()`, `has_node`, groups, meta, `queue_redraw()`, `add_child`, `remove_child`, `set_process`, a node's own or engine signals (`emit`, `connect`, `is_connected`), and `get_script()`. **So is a node in the tree put into a container typed by a script:** `Array[Actor].append(body)`, `.insert`, `.erase`, an element set, `Dictionary[int, Actor][k] = body`, and an array literal the compiler types (`for body: Actor in [a, b]`). Gather bodies in an engine-typed array (`Array[Node2D]`) and cast on reading (`RoomContents.with_role`, `Coop._downs`). `Texture2D.get_image()` is not refused: it never returns (below).
    - **The ways out, as used:** a reference kept at set-up (`Tick.of` reads the Tick kept as it entered the tree; `Actor.face()` in place of a child looked up); the body's row or view row in place of its node; what is drawn written at the tick's end (`SimArea.hands_views`: Entities' orbs); a view told through `ViewLater.hear` (a boss's phase restyles its face; a decoy's copied look; a look joining or leaving a body, `Actor.add_look`); a mark the frame's looks pass plays (a local stop's pose, `Actor._play_stops`); and, for the little only the main thread can read, the main thread asked through the one wait (`TickThread.ask_main`: the transform of the parent a body entering play in the steps will join). **No step steps a look:** a body the Tick steps, a decoy Entities steps in the Tick's steps and a body spawning in or stopped leave their looks' seconds for the frame's pass (gameplay/actor/README.md, "The looks' time").
  - **The doors** (perf plan T4-11f, rule R2: the main thread touches the simulation only while the tick's thread is parked; `core/sim/sim_doors.gd`). A door is a function what changes the simulation from outside its steps goes through (`SimDoors.DOORS`: `EventBus.apply_command`, `Tick.begin_run`, `SimArea.join`, `Sim.bits` (every roll), `Actors.open` and `close`, the projectile manager's `spawn`, `spawn_batch`, `clear`, `register_body`, `set_body_shape` and `set_body_ground`, `SpellRuntime.cast_staff`, `Snapshot.take` and `restore`). Each begins with `assert(not SimDoors.watched or SimDoors.called(&"Class.function"))` (`doors_watched`, a static of the door's own class, in `Sim`, the actor table and the manager, whose doors are hot: `SimDoors.HOT`). `watched` is true only while steps are open on the tick's own thread (`TickThread.hand` to the wait that saw them done); then `called` tells, as an error with the caller's stack, a call by any thread but the tick's that is not inside an `on_main`'s work (`TreeLater.on_main_running`). **Debug only:** an `assert` is not compiled into a release build, and on one thread a door costs one test of a static bool in a debug build (a roll 0.02 to 0.03 us of its 0.27; an id opened and closed, and a shot spawned, within the runs' spread). `called` always answers true, so the check tells and changes nothing. **Silent while the main thread waits** (the waited mode: it calls nothing meanwhile; a test's `TickThread.park` is what acts there); it has teeth from the threaded mode on (T4-11j). A new door: the line as its function's first, its name in `DOORS`, a case in `tests/core/test_sim_doors.gd` (which fails a door without its line, a line of no door and the check outside an assert). A static bool of another class costs ten times its own to test, so a hot door's class keeps `doors_watched` and is named in `HOT`.
  - A wait in a test is under `tests/support/watchdog.gd` (it gives the wait up, `TickThread.give_up`: a hung step fails the test at its limit, never hangs the runner). `tests/core/test_tick_thread.gd`; the hand-over's cost, `tests/benchmark/tick_thread_cost.gd`.
- Still bodies (`Actor.is_still`) are not stepped. `Tick.set_ticking(node, on)`, `Actor.ticking` turn stepping off for tests. `ticked` is for followers outside the simulation only.
- **A view hears the simulation through `ViewLater`** (`core/sim/view_later.gd`, perf plan T4-9): Feel, the HUD, audio and the bodies' looks write `ViewLater.hear(events.room_built, _on_room_built)` (and `hears`, `unhear`), never `connect` an event the simulation sends. A call heard during a tick (the Tick holds from its frames to its steps' end) is kept with its arguments (an Array, Dictionary or packed array copied: a sender may reuse its own) and made after the steps, in the order sent, before the tree's changes and the bodies' places are shown, so it meets the nodes as the steps left them; outside a tick, at once. `TreeLater.on_main` makes the kept calls first and the work's own at once. The simulation's own listeners connect as before. `tests/core/test_view_listeners.gd` counts, in a played game, each view area's direct connections to the simulation (the bus and every simulation node's signals) and holds them to a budget (0: none is left). **A moment** (T4-9b): a view that reads what is true only as an event is sent (the cast leaving, the spell whose cue it is, where a body stands then) hears it with `ViewLater.hear_at(sig, listener, moment)`: `moment` is called with the event's arguments (one Array) as it is sent, reads the simulation only (its services and the bodies' rows, never a view's nodes or state) and changes nothing, and its Array follows the event's arguments into the listener, kept or not (`ViewLater.NOTHING` for nothing more). A moment that returns null leaves the event: its listener is not called and nothing is kept, for an event the view is shown another way (a hit the hit table tells as a row, `HitTable.told`, which is named only as it is sent) or one that is not its listener's (an impact on a body, to a listener of the walls'). What a moment reads of a shot is read then too (its slot may be another shot's when the kept call is made), and a body is handed by its instance id (it may be freed). Every view hears this way: both budgets of `test_view_listeners.gd` are 0.

## Stops and holds (N4)

- `sim.hold(ticks)` and `sim.stop(reason)` / `sim.go(reason)`, in the sim's state (reasons: `Coop.MENU_OF`, `Coop.PAD_OF`, `BossIntroHold.STOP`); `steps(key, call, own_stops)` runs through its own area's stop. Nothing in the simulation reads the tree's pause.
- Local holds: Combat's `HitStop`, `Actors.hold`/`spend_hold`, `Projectiles.freeze_shot`; Feel only draws them.
- Nothing in the simulation reads the camera or knows of one.

## Chance (N3c)

`sim.chance(purpose, key, counter)` (`chance_int`, `chance_range`, `bits`) from the area's `sim` (DERIVED; `Sim.found(node)`, tests `Sim.seeded(7)`), with a counter of its rolls as state. No simulation script keeps a `RandomNumberGenerator`. A roll ignores the tick; name `sim.tick` if wanted.

## Maths (N7)

Simulation code calls `DMath` (`sin`, `cos`, `atan2`, `pow`, `ease`, `rotated`, ...), never the engine's; kernels call `native/src/dmath.h`, the same to the bit (`tests/core/test_dmath.gd`).

## Order (N3c)

Go through things in an order of your own (bodies by actor id, shots by slot, rows by row), never the tree's or a signal's connections.

## A run's start (N3b)

- `Tick.begin_run` resets the clock, takes seed, rules and unlocks from `Frames`, and calls each area's `begin_run` in `Tick.RUN_ORDER`. A `begin_run` is `clear()` then `SimFresh.renew(self)`.
- Session settings a run keeps: `const RUN_KEEPS`. A setting that changes the game is a `SessionRules` field (a row of `SessionRules.FIELDS`) taken in `take_rules`; one that only changes the look is VIEW; a change in a run is a command. Save flags: `sim.unlocks`.
- Scratch lists grown together are all DERIVED or all state; a DERIVED cache that follows the state is emptied by `clear`. `tests/core/test_tick.gd` fails an autoload not joined, renewed or excused.

## Snapshots (N10)

- `Snapshot.take(areas, world)` / `restore(areas, world)` save what `StateWalk` walks; no save code of your own.
- An area may give `rebuild_derived()` (DERIVED that follows the state), `remake_body(name) -> Node` (bodies built in code, matched by name as well as actor id, so the name says its row, e.g. Entities' `Decoy<row>`), `restore_nodes()`.
- A node that keeps its place in a table, not on the node (an actor's body: its row of the body table, perf plan C6), gives `state_position()` and `set_state_position(at)`: the walk and a snapshot take its `.position` from the first and give it back by the second, after its members (`StateWalk.keeps_place`).
- Checked by `tests/core/test_snapshot.gd`, `tests/core/test_snapshot_game.gd`, `tests/core/test_content_determinism.gd`.

## Input (N2)

- Input is `InputFrame`s only: `frames.frame_of(seat)`. Devices, bots (`FrameSource`), replays and the network all make frames.
- A HUD request the simulation hears is a command: in `InputFrame.COMMAND_NAMES` (and `COMMAND_SHAPES`, at the end), heard through `Events.listen`, applied at the next tick's start; a body is named by `Actor.key`.
- Decoders are strict (`decode`; ids `[A-Za-z0-9_]`), never `bytes_to_var`. Replays: `Frames.record`, `play`, `play_live(feed)`, `restart`; files in `user://replays/` only.
- Seats: `seat_joined`/`seat_left` from `Frames` only; nothing in the simulation hears `device_joined`/`device_left`.

## Steps

A new member of a simulation script, by what it holds:

| It holds | List | Example |
|---|---|---|
| the game: a value, an object of a simulation script, an actor it owns | none (state) | `Combat._health` |
| a service, cache, scratch, instance id, `static var`, computed property | `DERIVED` | `Combat._row_by_node` |
| another body the game would miss | `REFS` | `AIBrain.target` |
| one of its own signals, kept on an object that is no Node (its `Signals`) | none: the property that hands it is no member (`StateWalk.handed_signals`); the object, `_signals`, is `DERIVED` | `Actor.died` |
| what only the drawing uses | `VIEW` | `Actor._looks` |
| spare records set whole when taken | `SPARES` | `Spells._pending_free` |
| a table by actor id | `BY_ACTOR` (state) | `Spells._installed` |
| a session setting a run keeps | `RUN_KEEPS` (state) | `ProjectileManager._cap` |
| a setting that changes the game | `SessionRules` field + `RUN_KEEPS` | `shot_cap` |
| a lookup that follows the state | `DERIVED` + `rebuild_derived()` ("Snapshots") | `ActorController._bound` |

A list sits above the first member with its one-line comment (`## Not state: ...`). A `static var` is also named with whose it is in `tests/core/test_statics_named.gd` ("Static members"). Tests name what is missed: `tests/core/test_state_declared.gd`, `test_sim_rules.gd`, `test_state_walked.gd`, `test_determinism.gd`. Copy `gameplay/combat/combat.gd`'s lists; a command, `gameplay/flow/flow.gd`'s `run_requested`; an input source, `bench/bots/bot.gd`.

## Validate

`tools/check.sh`, then `ci/build/build.sh --quick --tests` (tests/core: test_state_*, test_determinism, test_input_frame, test_frames, test_*replay*, test_tick, test_sim_fresh, test_sim, test_snapshot*).

History and reasons: [docs/history/core-sim-README.md](../../docs/history/core-sim-README.md).
