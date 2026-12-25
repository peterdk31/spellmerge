# T4-11: the simulation's signals and the tick's thread (a spike)

Written 2026-12-02 on main 50232bd9 (T4-11c and the hit pass, #1082, merged). Facts for one decision of the owner's: whether the simulation's signals move to an object that is no Node (option A of [perf-t4-11.md](perf-t4-11.md), T4-11c "built"), so the tick may run on its own thread on the desktop. **Nothing is built: this file, the corrections of the plan's table, and scratch scripts outside the repository.**

The words used. T4-11c found that Godot refuses a signal of a Node in the tree sent or connected from the tick's thread, and three ways out were named: **A**, the simulation's signals live on an object that is no Node; **B**, events kept by the tick's thread and sent at the close (rejected already: the simulation's own listeners would hear late, so it would compute another game); **C**, the engine's checks switched off for the tick's thread (not acceptable as it stands: it removes the detector the later proofs rest on). **R1 to R3** are the plan's three rules (its head). **The guard** is tests/core/tick_thread_refused.gd. **`on_main`** is `TreeLater.on_main`: a step hands work to the main thread and is parked until it is done; T4-11c measured one hand-over of a tick's steps at 37 us (two posts, two waits), and this file takes an `on_main` to cost the same, which is an assumption, not a measurement of `on_main`.

## The recommendation, in six lines

1. **A, and it is smaller than it looked for the bus.** `core/events/events.gd` becomes a `RefCounted` and the autoload `Events` a small Node that holds it: **no emit, connect or `ViewLater.hear` line changes** (296 emit lines and about 350 listener lines in the game, 2,335 lines in tests); what changes is where each area fetches the bus and the members typed `Node` that hold it (about 230 one-line edits, two patterns, most in tests). One PR. Tried: the real `events.gd` with its first line flipped works from a thread.
2. **Then the bodies' and the manager's own signals** (19 signals of 7 scripts, about 90 lines in the simulation): one PR, by a property that hands the signal of a holder, so those lines stay too. **Two PRs for A in all** (three if the second is cut at the projectile manager).
3. **The other ways cost more.** At the desktop's caps a tick sends **551 events of the bus on average (897 at most) and 23 of the bodies' own**; through `on_main` at 37 us each that is 21 ms a tick (33 ms at most), more than the frame the thread is to free. A mix (the 11 hot events moved, which are 97%; the rest through `on_main`) leaves about 17 of the bus's and the bodies' 23 a tick: about 1.5 ms a tick at the caps, and two mechanisms where one costs no call site.
4. **A is also the safer end for the builds.** A Node's signals have no lock (the engine says "Node uses thread guards instead", and a release build has no guards); an object that is no Node locks its connection list in every build. So A is not only what the checks allow: with C the players' builds would have neither.
5. **A thread made in C++, a bus written in C++ and the engine's own thread groups are no way out** (sections 6 and 7, the owner's question of 2026-12-02): the engine's check is a flag of the calling thread, whoever made it; a GDScript RefCounted emit costs 0.34 us with one listener, so a C++ bus could save about 0.06 ms a tick at the caps and needs a hard rule widened; and the engine waits for a thread group before the frame goes on, so a group never overlaps the view's work.
6. **The probe found one refusal nobody had: a script-typed `Array` or `Dictionary` does not take a Node in the tree on the tick's thread** (the element is dropped, with errors). It is the non-signal half's (T4-11e), and after A's first PR the guard's list will grow, since the checked game then plays on: cut T4-11e's brief after that PR, not before.

Whether the thread itself is worth it is the owner's question of the plan (section 5 and 6a there); this spike only says the signals are no reason to stop.

## 1. The inventory

### How it was counted

- **Static:** a script of the session's (`inventory.py`, in the scratch folder named at the end) over every `.gd` of `core`, `gameplay`, `hud`, `net`, `content`, `bench` and `tests`: each `x.emit(`, `x.connect(`, `x.disconnect(`, `x.is_connected(`, each `emit_signal`/`connect` by name, each `ViewLater.hear`/`hear_at`/`hears`/`unhear` and each `events.listen`, with its file and function. A signal is the bus's when its name is one of the 207 and it is reached through `events`, `_events`, `bus` or `_bus` (`kit.events`, `actor.events`, `pm.events`, `arena.bus` among them); a script's own when a script other than the bus declares it; else the engine's.
- **"Runs in the steps"** is, statically, a file under the simulation's folders as `tests/core/test_view_listeners.gd` lists them (`core/actors`, `core/items`, `core/projectiles`, `core/spells`, `core/events`, `gameplay/` actor, ai, combat, coop, cover, difficulty, flow, items, player, progression, rewards, run) plus `core/sim`, in a function that is no lifecycle hook, a look (`VIEW_ONLY`) left out. That is every area `Tick.STEPS` names and what they call. **Not classified:** which of those lines a step reaches and which only the open, a run's start or `on_main` do (all main thread): a static count cannot tell, so it is an upper bound for the steps.
- **Dynamic:** tests/core/tick_thread_refused.gd (the lower bound), and a scratch counter (`counter.gd`) connected by name to every signal of the bus and to every script signal of every simulation node in the tree (scanned each physics frame), counting each emit as in the steps (`ViewLater.holding`) or outside, over the four-bot run and the stress run (headless, fixed clock, under the shared lock). A body's own signals sent in the frame it is made are missed: a lower bound for those.

### (i) The bus (`Events`, core/events/events.gd)

| | Count |
|---|---|
| Signals declared | 207 |
| Emitted somewhere in the game | 191 (16 the count found no emit of: 9 settings' and `play_requested`, `run_started`, `run_ended`, `currency_changed`, `door_vote_requested`, `door_voted`, `unlock_gained`: sent by tests, the bots or nobody) |
| Emitted from the simulation's folders | **139 signals at 229 sites in 57 files** (worst: `rewards.gd` 27, `flow.gd` 19, `combat.gd` 18, `player.gd` 16, `lock_doors.gd` 10, `items.gd` 9, `portal.gd` 7) |
| Emitted elsewhere (296 emit lines in the game in all; the cards' tests under `content/` are counted with the tests) | the view 58 sites (the HUD's requests, main thread), `core/input`, `ui_focus`, `loading` 6, `net/` 3 |
| Listeners in the game | 84 `connect` in the simulation; 160 through `ViewLater` (`hear` 136, `hear_at` 24, all the view's, and one `hear_at` of a look in `gameplay/actor`); 20 commands (`events.listen`, applied at the open); 9 `connect` in `core/` outside the simulation; 9 in `net/` |
| Of the 139, who hears | 65 only views (relayed), 45 only the simulation, 15 both, 8 nobody in the game (`actor_cast`, `staff_cast`, `room_cleared`, `prop_state_changed`, `body_fell`, `body_returned`, `reward_rolled`, `reward_taken`: tests and bots), 6 with a direct listener outside the simulation (4 of them with views too, 1 with both, 1 alone) |
| Those direct outside listeners | `room_entered -> input_manager.gd`; `boss_shown`, `boss_hidden`, `boss_intro_opened`, `boss_intro_closed -> core/base/boss_intro_wait.gd` (by name); `hub_changed -> net/net_play.gd` (T4-11c's (b) list, and T4-11e's to move to `ViewLater.hear`) |
| Connected, disconnected or tested in a step | `connect` 40, `disconnect` 23, `is_connected` 37 lines outside lifecycle hooks: `combat.gd` 17 + 17, `spells.gd` 13 + 13, `mover.gd` 3 + 3 + 6, `caster.gd` 2 + 2 + 4, `prop_state_triggers.gd` 3 + 3 + 6, `downed.gd`, `actor.gd`. **`Mover.attach`, `Caster.attach` and `Actor._listen` connect the bus, not a body's signal:** the guard's 32 refused `connect`/`is_connected` calls (at 6 sites) are all the bus's |
| Live connections, the stress run at tick 900 | 1,038: bodies' components (`gameplay/actor`) 692, relayed views 214, the bus's own commands 21, the other areas 78, `net/` 9, `core/base` 8, input and focus 5, the bench 11 |
| In tests, the bench and the cards' tests | 2,335 lines in 330 files (emit 1,595, connect 639, the rest); 172 `EventsScript.new()` (a test's own bus, mostly out of the tree) |

**A tick's events, counted (the scratch counter, in the steps only):**

| Run | Bus emits a tick | The most in one tick | Own signals a tick (most) |
|---|---|---|---|
| The four-bot run (1,508 ticks, a hub and a room cleared) | 3.4 (4.3 in the fight) | 35 | 0.2 (10) |
| Stress, the web's caps (100 enemies, 1,000 shots; three scenarios, ticks 0 to 1,800) | 164 to 172 | 516 | 18 (269) |
| Stress, ticks 1,800 to 2,400 (the web's last scenario, then the desktop's start) | 182 | 551 | 17 (144) |
| **Stress, the desktop's caps (200 enemies, 6,000 shots; ticks 2,400 to 3,000)** | **551** | **897** | **23 (267)** |

The counter prints a window of 600 ticks, which does not follow the scenarios: the desktop's began at about tick 2,340, so its window holds about two of its three seconds of warm-up, and the run's last 119 ticks are in no window. Over the whole stress run (3,119 ticks, 804,745 emits in steps, 41 names) six names are 89% and eleven are 97%: `projectile_impact` 216,862, `projectile_hit` 143,379, `hit_room_asked` 131,045, `cover_danger_looked` 123,998, `projectile_expired` 73,495, `hit_damage_asked` 24,221, `damage_dealt` 17,937, `hit_landed` 17,937, `actor_hurt` 17,919, `status_applied` 6,750, `floor_touched` 5,746. The other 30 names are 25,456 (8 a tick over the run). In the four-bot run `cover_danger_looked` alone is 2,857 of 5,128 (`AIBrain.look_harm`: the guard's 659).

### (ii) Each area's own signals

| Owner | Signals | Emitted | Heard by |
|---|---|---|---|
| The projectile manager | `shot_ended`, `wall_met` | in its step (9 sites; 5,568 and 144 in the stress run) | the spell runtime (`connect` 2, `disconnect` 2) |
| | `still_shots_drawn`, `batches_grown` | the draw and the batches (2,916 outside the steps, none inside) | Feel (`spectacle.gd`, direct): the frame's, they stay |
| The Tick | `ticked` | the close (main thread) | `net/net_play.gd`, tests: stays |
| The frames service | `recorded_anew` | the open | `net/net_play.gd`: stays |
| Combat, Spells, Entities, Flow, Cover, Items, Rewards, Coop, Run, Difficulty | none of their own | | they speak only through the bus |

### (iii) A body's and its components' own signals

| Script | Signals | Sites in the simulation | Sent in steps (stress run) |
|---|---|---|---|
| `actor.gd` | `died`, `damaged`, `healed`, `status_gained`, `reacted`, `touched` | emit 7, connect 6, is_connected 3, disconnect 1; looks hear 4 through `ViewLater` | `damaged` 17,937, `status_gained` 6,750, `reacted` 1,413, `died` 290 |
| `health.gd` | `changed`, `depleted` | emit 10, connect 6, is_connected 5, disconnect 1 | `changed` 22,793, `depleted` 308 |
| `caster.gd` | `cast_done`, `staff_built` | emit 7, connect 3, disconnect 3, is_connected 6; one look through `ViewLater` | `cast_done` 2,719 |
| `inventory.gd` | `bag_changed`, `staff_changed`, `hands_changed`, `quick_changed`, `recharge_changed` | emit 8, connect 5, disconnect 5, is_connected 2 | `bag_changed` 464 |
| `phases.gd` | `started` | emit 1; a look through `ViewLater` | 0 in these runs |
| `prop_state_triggers.gd` | `entered` | emit 1; a look through `ViewLater` | 53 |
| `intro.gd` (a look), `boss_intro_wait.gd` (`core/base`) | `finished`, `released` | the frame's | not the steps' |

In all: 17 signals of six scripts of a body. With every script's own signal counted (the manager's four, `ticked` and `recorded_anew` among them) the simulation has 45 emit, 23 connect, 16 is_connected and 12 disconnect lines in 25 files, and the tests 144 lines in 60 files; the 19 that would move are about 90 of those lines. A body is a Node in the tree when its step sends them, so by the probe **each is refused as the bus's are** (an inference: the probe's node is a plain `Node2D` with a script, and the guard's budgets hold no line of a body's own signal; in the checked games no hit lands).

### (iv) Engine signals a step connects or waits on

`test_sim_rules.gd` forbids `await`, timers, tweens, `call_deferred` and `CONNECT_DEFERRED` in the simulation, and none is there. What is left:

- `boss_presence.gd` `setup`: `actor.tree_exiting`, `actor.tree_entered`, `actor.ready` (one-shot), with their `is_connected`. Allowed while the body is out of the tree (a body is set up before it enters); refused for a body set up in the tree in a step.
- `flow.gd` `_add_camera_over`: `camera.ready.connect(..., CONNECT_ONE_SHOT)` on a camera out of the tree: allowed; the frame's anyway.
- `ViewLater` itself: `hear_at` and `unhear` connect and disconnect (a view's `_ready`, main thread), and **`relay` tests and disconnects the signal it relays when its listener is gone, on the tick's thread** (view_later.gd, `heard.is_connected`, `heard.disconnect`): refused for a Node's signal, allowed for the bus once it is no Node.
- Looks (`staff_look.gd`'s `draw`, `intro.gd`): the frame's.

### The dynamic lower bound (tests/core/tick_thread_refused.gd)

Run by hand on main 50232bd9, which holds #1082: **`TEST OK`, the budgets hold unchanged after the hit pass** (the recorded run 25 names and 1,091 refusals, the four-bot run 22 names and 3,756; the same counts line for line as T4-11c wrote). 42 distinct sites, 27 of them `emit_signalp`, 6 `connect`/`is_connected`. A lower bound still: the four bots never leave the hub with the checks on.

## 2. The probe: signals

Godot 4.7.2 (the checkout's editor binary, a debug build), headless, `thread_model.render_thread=2` as the game's, the engine's checks on (`Thread.set_thread_safety_checks_enabled(true)`, the default), every row called from a second `Thread` **while the main thread runs its frames** (a `SceneTree` script; the thread posts a semaphore the frame polls; a watchdog ends the process after 40 s; each risky case is its own process under `timeout`). A row is judged by its effect (what the listener counted, what came back) and by the engine's errors heard by a `Logger`.

```gdscript
class Bus extends RefCounted:
	signal ping(n: int)

class Body extends Node2D:            # in the tree
	var heard: int = 0
	var thread: int = -1
	func on_ping(n: int) -> void:
		heard += n
		thread = OS.get_thread_caller_id()

class Facade extends Node:            # in the tree: form 2
	var bus: Bus = Bus.new()
	var ping: Signal:
		get:
			return bus.ping

# on the second thread:
bus.ping.connect(ear.on_ping); bus.ping.connect(body.on_ping); bus.ping.connect(on_lambda)
bus.ping.emit(1)
_row("RefCounted: emit (3 listeners)", "... heard %d on %s" % [ear.heard, _who(ear.thread)])
```

| Called from the thread | Godot 4.7.2 | Effect |
|---|---|---|
| RefCounted with script signals: `connect` (to a RefCounted's method, a Node-in-tree's script method, a lambda), `is_connected`, `get_connections`, `has_connections`, `disconnect`, `has_signal`, `get_signal_list` | allowed, no error | as on the main thread |
| the same by name (`connect(&"pong", ...)`, `emit_signal(&"pong", 10)`) | allowed | heard |
| RefCounted: `emit` | allowed | **all three listeners ran on the emitting thread**, the Node's script method among them |
| a plain `Object` (no RefCounted): connect, emit, is_connected, disconnect | allowed | heard on the thread |
| a listener that is a Node's script method, and then sets its node's `position` | the method runs; its script member is written; **`set_position` refused** | a listener may touch what any step may: script members, never the node |
| `CONNECT_ONE_SHOT`, emitted twice | allowed | heard once, on the thread |
| `CONNECT_DEFERRED`, emitted on the thread | allowed | not heard at once; **heard on the MAIN thread** 3 frames later (the message queue). Forbidden in the simulation already |
| **Node in the tree:** `emit`, `connect`, `is_connected`, `disconnect`, `get_connections`, `has_signal` | **each refused** ("The caller thread can't call the function `emit_signalp()` on this node") | not sent, `connect` returns 31, the questions answer false or 0 |
| Node out of the tree: connect, emit, is_connected | allowed | heard on the thread |

### Can the call sites stay as written?

| Form | From the thread | Call sites |
|---|---|---|
| 1. the Node keeps a member `bus: RefCounted` (`events.bus.x.emit`) | allowed (a script member read) | every site changes: 296 emit lines and about 350 listener lines in the game, 2,335 lines in tests |
| 2. the Node hands each signal as a property (`var ping: Signal: get: return bus.ping`; `events.ping.emit(1)`) | **allowed**: the getter is a script member's; connect, emit, is_connected and disconnect all work; the signal's object is the bus, no Node | typed sites stay; **by name they break** (`events.connect(&"ping", ...)` and `events.has_signal` on the Node are refused, and the Node has no such signal: 5 in `core/`, 18 in the bench, about 330 in tests); 207 properties beside 207 signals |
| 3. the bus is no Node at all, held by a static or handed by a Node (`Holder.bus.x.emit`) | allowed | **all stay, by name too**, when `events.gd` itself is the RefCounted: every area already keeps the bus in a member typed `EventsScript`, fetched once (`get_node_or_null("/root/Events") as EventsScript`). Only that fetch changes |

**Form 3 keeps the most and is clean typed GDScript:** `events.gd` says `extends RefCounted` and is otherwise as it is (it uses nothing of a Node: its `_init` connects its commands by name on itself, which a RefCounted may); the autoload `Events` stays a Node (an autoload must be one) whose script holds `var bus: EventsScript`, and a static function of `events.gd` fetches it from that Node for who asks (on the main thread, in an area's `_ready`, as today). Form 2 is the one for a body's own signals (`actor.died.connect(...)`, `died.emit(killer)` stay as written).

### The main thread connecting while the tick's thread emits

**Read in the engine's source** (godotengine/godot, tag `4.7.2-stable`, fetched to the scratch folder; not the binary's build, but the same tag):

- `core/object/object.h`: `mutable Mutex *signal_mutex`; `core/object/object.cpp`: the constructor makes it `if (_uses_signal_mutex())`, and `emit_signalp`, `connect`, `_disconnect`, `is_connected`, `get_signal_connection_list` and the others each begin with `ObjectSignalLock signal_lock(this)` (`connect` and `_disconnect` lock the listener's object too, the two always in the same order).
- `emit_signalp` copies the listeners out under the lock ("Ensure that disconnecting the signal or even deleting the object will not affect the signal calling"), lets go of the lock, then calls them. So a listener connected meanwhile is heard from the next emit, one disconnected meanwhile may be called once more, and no listener runs under the lock (no deadlock with a listener that connects).
- `scene/main/node.h`: `virtual bool _uses_signal_mutex() const override { return false; } // Node uses thread guards instead.`, and `Node::emit_signalp`, `connect`, `disconnect`, `is_connected` are `ERR_THREAD_GUARD` then the Object's. The guards are macros that are empty without `DEBUG_ENABLED` (node.h's last lines).

So: **an object that is no Node locks its signals in every build; a Node locks nothing and is guarded only in debug builds.** A listener's order is the order of connecting in both (the same `Object::emit_signalp`), so moving the bus does not reorder who hears.

**Evidence, not proof:** 100,000 emits on the thread against 114,706 connects and disconnects of the same signal (and `get_connections`) on the main thread: no crash, no error, the emitter's own listener heard all 100,000, the main thread's listeners 220,035, each on the emitting thread.

**Not locked, and not verified safe:** a listener that is a Node has no mutex of its own, so the list of what is connected *to it* is written unlocked when two threads connect to methods of the same Node at once. Rule R2 (the main thread touches a simulation object only while the tick is parked) keeps that from happening; nothing checks it. And safety is not sameness: a view that starts to hear from the main thread in the middle of the steps hears from some event of that tick on, which differs run to run (a view's, so no state).

## 3. The plan's table, row by row

The same probe, a `Node2D` with a script, in the tree, called from the thread. The corrections are written into [perf-t4-11.md](perf-t4-11.md)'s table, each dated.

| The plan's row | The probe | |
|---|---|---|
| a script member read or written, a script method called | allowed (also `call(&"add")` by name, `is`/`as` a script's type, a typed variable and parameter) | holds |
| `get`/`set` by name | allowed for a script member; **refused for a built-in** (`get(&"position")`, `set(&"position", ...)`) | **corrected** |
| `position`, `global_position` read or written | refused (also `global_transform`, `rotation`, `modulate`, `z_index` read) | holds, wider |
| `visible`, `name` written | refused; **`visible` read is refused too; `name` read is allowed** | **corrected** |
| `get_children()`, `get_node*()`, `set_meta()` | refused; also `get_child_count`, `get_child`, `has_node`, `get_meta`, `has_meta`, `add_to_group`, `is_in_group`, `queue_redraw`, `process_mode` written, `set_process` | holds, wider |
| `add_child`, `remove_child` on a node in the tree | refused | holds |
| `get_parent()`, `is_inside_tree()`, `process_mode` read, `can_process()`, `queue_free()`, `call_deferred`, `SceneTree.paused` read | no error; also `get_tree`, `get_viewport`, `get_path`, `get_index`, `is_node_ready`, `is_processing`, `get_instance_id`, `Callable.call_deferred` (runs on the main thread, a frame later) | holds |
| a node built and filled out of the tree | allowed (name, place, `add_child`, `visible`; its signals too) | holds |
| a signal emitted | section 2 above; **`disconnect`, `get_connections` and `has_signal` of a Node in the tree are refused as well** | corrected by T4-11c, **widened** |
| `WorkerThreadPool` group task started and waited for | works (a single task too) | holds |
| **not in the table:** `get_script()` | **refused** | **added** |
| **not in the table:** `get_material()`, `material` read or written | **refused** | **added** |
| **not in the table:** a Node in the tree put into a script-typed container (`Array[Actor].append(node)`, `.assign`, `Dictionary[int, Actor][k] = node`) | **refused: the typed check calls `get_script`; the array stays empty (three errors), the dictionary's write is a script error that ends its function.** `Array[Node2D]` (an engine type) takes it; a node out of the tree is taken | **added** (this is `RoomContents.with_role`'s refusal, and every such container a step fills) |
| **not in the table:** `Texture2D.get_image()` | **with the main thread running: returns (1 ms asked before the first frame; 6 ms and one main frame asked at frame 10). With the main thread parked on a semaphore (polled 5 s; asked before the first frame, and again at frame 10): it did not return in the 5 s, and returned as the main thread went on.** No engine error either way | **added** (T4-11c's hang, met again: read as the call being served by the main thread, headless, which is an inference from these four runs; not verified with a window and the separate render thread) |
| `Sprite2D.texture` read, `Texture2D.get_size()` | allowed | |

The table of what a step does today had two rows that followed from the wrong one ("Events sent", "Signals connected in a step: stays"); each has a dated note now.

## 4. The size of option A

### PR 1: the bus is no Node (one PR, mechanical)

- `core/events/events.gd`: `extends RefCounted`; a static function that fetches the game's bus from the host (no static member: T4-11d must name every static, and a test's fresh game makes its own). Its 207 declarations, `listen`, `apply_command`, `_on_command` unchanged.
- A new `core/events/events_host.gd` (a Node, about 15 lines) as the autoload `Events` in `project.godot`, holding the bus.
- **The fetch, one pattern:** `get_node_or_null("/root/Events") as EventsScript` at 23 places in the game (every area's `_ready`), 5 in the bench, 104 in 92 test files. A scripted replace.
- **Members, parameters and locals typed `Node` that hold the bus** (`events: Node`, `bus: Node`): 9 lines in 7 files of the game (`join_gate.gd`, `map_teleport.gd` 2, `secret_runes.gd`, `teleport_looks.gd`, `party_map_view.gd` 2, `map_legend.gd`, `core/base/boss_intro_wait.gd`), 6 in the bench, 83 in 79 test files: each becomes `EventsScript`. A second scripted replace.
- **Tried** (`trial_bus.gd`, the first line of `events.gd` flipped in a throwaway edit, put back): the script loads as a RefCounted with its 207 signals; its `_init` makes its 21 command connections on itself; a bus let go is freed (its own connections are no cycle); fetched through a Node's member and used from a second thread, a command sent by name reached its `listen`er and an event its listener, both on the thread, no engine error. The rest of the game then fails to compile exactly where the two patterns are (21 casts, 5 `bind` arguments, 3 assignments in the game), which is the list above seen from the compiler. **Not done: the 230 edits themselves, so nothing of the game was run on the flipped bus.**
- Tests that treat their own bus as a Node: 7 `root.add_child(bus)`, 7 `bus.free()`. `EventsScript.new()` (172) stays.
- Tests that walk Nodes for their signals and must be handed the bus: `tests/core/test_view_listeners.gd` (`_gather`), `tests/support/thread_listeners.gd`, `tests/benchmark/shot_scale.gd`, `tests/core/test_frames.gd`.
- `tests/core/tick_thread_refused.gd`: its `emit_signalp`, `connect` and `is_connected` lines of the bus go (36 of 47 lines), and **new lines appear**, since the checked games then play on.
- `core/events/README.md`, `AGENTS.md`'s line on the bus if it says "Node".
- **Unchanged: every `events.x.emit`, `.connect`, `.disconnect`, `.is_connected`, `ViewLater.hear(events.x, ...)`, `events.listen`, and every by-name call** (296 emit lines, about 350 listener lines in the game; 2,335 lines in tests).
- A sonnet-level task with a scripted replace; the review is two patterns over about 200 files (most of them tests) and a handful of real changes.
- **Built (2026-12-02):** `events.gd` is `class_name EventBus`, `extends RefCounted`; the autoload `Events` is `events_host.gd` (a Node holding `var bus`); one fetch, `EventBus.of(node)` (a static on the bus, which reads the host's `bus` by name so the two scripts do not preload each other), written once. See the PR for the counts of what differed.

### PR 2: a body's and the manager's own signals (one PR, or two cut at the manager)

- 19 signals of 7 scripts (`actor.gd` 6, `health.gd` 2, `caster.gd` 2, `inventory.gd` 5, `phases.gd` 1, `prop_state_triggers.gd` 1, `projectile_manager.gd` `shot_ended` and `wall_met`). `ticked`, `recorded_anew`, `still_shots_drawn`, `batches_grown` are sent on the main thread and stay.
- Form 2: the script keeps a small RefCounted of its signals (made with the body, listed `DERIVED`) and a property a signal that hands it. The 96 lines in the simulation, the 7 looks' `ViewLater.hear` and the typed lines in tests stay; a test connecting one by name changes (not counted apart: under 144 lines in 60 files).
- **Unsure:** how `test_state_declared.gd` and the state walk take a property of type `Signal` with only a getter (it may need one line that leaves `Signal` members out, or 19 names in `DERIVED`); whether form 1 (`actor.signals.died`) reads better to the owner, at 96 + 144 edited lines.
- **Built (2026-12-02), the bodies' half:** the 17 signals of the six scripts of a body, form 2: an inner `class Signals extends RefCounted`, a member `_signals` (`DERIVED`) and a getter-only property a signal. No line of the game's that sends or connects one changed (the spike's 96 lines: none was by name), nor a test's typed line; what changed is the six declarations, the two tests that walk a Node's signals (`test_view_listeners.gd`'s `_gather`, which `tests/support/thread_listeners.gd` uses too, now handed each `_signals` object) and the guard's budget (7 body-signal lines gone, none new; `emit_signalp < face.gd:step` stays: it is a `Sprite2D`'s own signal, T4-11e's). The unsure point: a getter-only property is reported by `get_script_property_list` exactly as a stored member (`TYPE_SIGNAL`, a script variable), so `StateWalk.declared` leaves out a `Signal` member named as a signal of the script's `Signals` (`handed_signals`, one place), and `test_state_declared.gd` holds the form from the source. The holder is the member `_signals`, as the manager's (below); a body's is an inner class and its properties are left out by the walker's rule, the manager's a script of its own with its two properties listed `DERIVED`: both hold. A script's own sends go to `_signals` itself (28 lines; an emit with one listener measured 0.18 us of a Node, 0.31 us by the property, 0.28 us on the object). `test_view_listeners.gd` gathers every simulation node's `_signals`, the manager's among them.

- **Built, the manager's two (2026-12-02):** form 2 as written: `core/projectiles/projectile_signals.gd` (`ProjectileSignals`, a RefCounted declaring `shot_ended` and `wall_met`), the manager's `_signals` and two getter-only `Signal` properties of the signals' names, all three listed `DERIVED` (since 2026-12-03 the bodies' shape: an inner `Signals` of the manager, `projectile_signals.gd` gone, only `_signals` listed, the manager's own sends through it); no call site changed and no use by name was found (the `_spells.call("shot_ended", ...)` of `test_spell_tags.gd` calls the runtime's method). The guard's budgets held no line of these two. A freed manager frees the holder (`test_projectiles_ends.gd`). Cost of an emit with two listeners, scratch loop: 0.45 us on a Node's own signal, 0.9 us through the property (about 0.05 ms a tick at 110 ends).

### What guards it

- `tests/core/test_tick_thread_guard.gd` (the PR's check): both games waited with the state hash equal every tick; after PR 1 it can also run with the checks on as far as the non-signal refusals allow.
- `tests/core/tick_thread_refused.gd` (by hand): the budget's signal lines must be gone.
- `tests/core/test_view_listeners.gd` and the `ViewLater` relays: the views' budget of direct connections stays 0; it must be handed the bus (it gathers Nodes today).
- `test_sim_rules.gd` (no deferred connection), `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd`, `test_replay_game.gd`, and the platforms' replay hashes (the web against the desktop).

### What it does to the rules

- **"Areas talk through `core/` events":** unchanged. The bus is still `core/events`, still the one channel, each event still has one sender; only what kind of object it is changes. `core/events/README.md` gains the reason (a Node's signals are the main thread's).
- **Snapshots:** the bus is no state and is not made again by a restore; `rebuild_derived` connects to the same object with the same lines. A body's signal holder is made with the body, so a restored body has its own and its listeners connect in `rebuild_derived` as today.
- **The web build:** no thread there, and nothing forces the change; but there is one code base, so the web gets the same bus. Behaviour is the same (the same `Object::emit_signalp`, the same order). Its cost is the lock taken and let go an emit: 0.05 to 0.1 us on the desktop (section 6), about 0.05 ms a tick at the caps; **not measured on the web**.

### Risks

1. **What appears after PR 1.** The 42 sites are a lower bound of a game that parts; the non-signal list below is what is known, not what is there. Middle.
2. **Lifetime.** A Node bus is freed with the tree; a RefCounted one lives while anything holds it. A lambda that captures the bus and is connected to it is a cycle that is never freed (a leak in a test, a warning at exit). Low; a test of the fresh game can count it.
3. **A listener that is a Node is not locked** (section 2): rule R2 must hold, and nothing checks it in a release build. That is true of everything in T4-11, not new here.
4. **Tests' own buses** made and freed as Nodes in ways the grep missed. Low: they fail loudly.
5. **Listener order** is unchanged by the engine's code as read; the determinism and replay tests are the proof, not the reading.

**Estimate: 2 PRs** (3 if the manager's two signals are apart), each a sonnet-level task, then T4-11e's non-signal half as planned. Unsure of: the state tests' handling of the properties (PR 2), and how long the guard's list is once the checked game plays on.

## 5. What the non-signal refusals need

For the session that does T4-11e's other half; one line each on the fix's shape. **Shapes proposed from reading each site; none was tried.**

- **`Tick.of` (`get_node_or_null("/root/Tick")` under `Sim.found`, twice a tick):** the Tick kept in a static (or a member) at its `_ready` and cleared at its exit; `of` reads that. `is_inside_tree()` is allowed and may stay.
- **`RoomContents.with_role` (`get_script`):** not the call it looks like: `found.append(actor)` into `Array[Actor]` is what asks the node's script. Hand back `Array[Node2D]` (or `Array[Node]`) and let the caller cast, or keep the roles in a table filled as the room is filled (main thread). **The same for every script-typed array or dictionary of bodies a step fills** (`Array[Actor]` 6 declarations in 3 files of the simulation, `Array[ActorComponent]` 2, `Array[Health]` 1, and whatever of `GroundItem`, `BodyPart`, `Carrier` is a Node: to list from the guard after PR 1).
- **`Entities._write_familiars` (`get_material`, each tick):** the `ShaderMaterial` kept in a member at set-up; better, the write is a view's and moves to the close (R3: a step writes nothing the frame reads).
- **`Face._follow` (the actor's `global_position` read, the face's `position` written):** read the body's place from its row of the body table (`Actor.place()`), and leave the write to the frame's looks pass; a face is a look and should not be stepped by a step at all (T4-11e's "the looks stepped by a step").
- **Looks redrawn in a step (`CreatureLook._hop`, `Face.step`: `queue_redraw`, `item_rect_changed`):** the same: a mark in the body's view row, the frame redraws.
- **`Actor.parent_xform_now` (`get_parent().get_global_transform()`):** the play parent's transform kept at `enter_play` (it is the world's, which does not move in a run), or read by the main thread at the close and kept.
- **`Texture2D.get_image()` in a look's set-up (`TexturePage._image_of`):** never on the tick's thread: it waits for the main thread, which waits for the tick. The pages are made before play (T4-11g's "filled before play"), or the look is set up by the main thread at the close.
- **`boss_presence.gd`'s engine signals of the actor:** connected while the body is out of the tree (allowed), or replaced by the body's own hooks (`_enter_tree` already opens its id).

## 6. A thread made in C++, and a bus written in C++

The owner's question (2026-12-02): "What about a c++ thread and events?" No native change was made to try it (`native/` was not this session's, and its Windows library cannot be built here), so **the C++ cases are inferred** from the engine's source and from an engine-made thread.

### What the check is

Read in the source (tag `4.7.2-stable`):

- `core/os/thread_safe.cpp`: `static thread_local bool current_thread_safe_for_nodes = false;` with `is_current_thread_safe_for_nodes()` and `set_current_thread_safe_for_nodes(bool)`. **A flag of the calling thread, false for every thread until someone sets it.**
- `scene/main/node.h`, `is_accessible_from_caller_thread()`: with no thread group processing, `return !data.tree || is_current_thread_safe_for_nodes();`; inside a thread group's processing, `return current_process_thread_group == data.process_thread_group_owner;`. `ERR_THREAD_GUARD` (what `emit_signalp`, `connect`, `get_node_or_null` begin with) is that test.
- Who sets the flag: `Thread.set_thread_safety_checks_enabled(p_enabled)` (`core/core_bind.cpp`: `set_current_thread_safe_for_nodes(!p_enabled)`, refused on the main thread), and the worker pool puts it back to false as each task starts (`core/object/worker_thread_pool.cpp`: "Tasks must start with these at default values"). Where the main thread's is set was not read.

So the test is never "who made this thread" and never "is this the main thread's id": it is the thread's own flag, the node being out of the tree, or the node being of the thread group now processing.

### A thread made in C++ (inferred)

- A `std::thread` of the native module starts with the flag false, as every thread does: **a step run on it would be refused exactly as on a GDScript `Thread`.** Inferred from the source; the nearest thing that could be run is an engine-made thread: a `WorkerThreadPool` task, the checks on, a Node in the tree: `connect` refused (returns 31), `emit` refused (heard 0), `get_node_or_null` refused; a RefCounted's connect and emit allowed (`probe2.gd`, mode `pool`).
- The only door to the flag is the one C uses. `set_current_thread_safe_for_nodes` is the engine's own function, not in what a native module may call; the bound `Thread.set_thread_safety_checks_enabled(false)` could be called from a C++ thread and would switch the checks off for it: that is option C on another thread, with C's faults.
- And it would need more than the checks: the steps are GDScript, so a C++ thread running them calls script methods, which hard rule 4 forbids the module (below). **Not verified:** that GDScript may be run at all on a thread the engine did not make.

**Who made the thread does not matter.**

### A bus written in C++

What it could give is the speed of an emit, so that was measured (`probe2.gd`, mode `emit`; 200,000 emits, the best of five, the loop's own cost taken off; under the shared lock; the listener adds one integer to a member):

| Listeners | A GDScript RefCounted's signal | A Node's signal (today) |
|---|---|---|
| 0 | 0.11 us | 0.06 us |
| 1 | 0.34 us | 0.25 us |
| 3 | 0.75 us | 0.67 us |
| 10 | 2.16 us | 2.06 us |

A direct call of the same method is 0.15 us.

- **The bus is not where the time goes.** An emit is about 0.1 us of its own and 0.2 us a listener, and the listener's 0.2 us is the call into its GDScript method, which a C++ bus would make just the same. At the desktop's caps (551 emits a tick) the whole of the bus's own share is about 0.06 ms a tick: that is the most a C++ bus could save, of a tick of about 13 ms.
- **Moving to a RefCounted costs about 0.05 to 0.1 us an emit** (the lock): about 0.05 ms a tick at the caps.
- **What it would need:** hard rule 4's sentence on the native module in AGENTS.md: "its C++ limited to computing on the arrays the game hands it and [...] to reading the bodies it is handed by instance id and setting a plain member of theirs by name, and [...] to setting the drawn look of view-only nodes it is handed [...] on the calling thread only (allowed includes; [...] no call of an engine or script method by name (`call`, `get_singleton`), no engine call in a span of `jobs::for_spans` but pure functions [...])". A bus that keeps listeners and calls them holds `Callable`s and calls into scripts: outside "computing on the arrays the game hands it", and against "no call of an engine or script method by name". The owner would have to widen both, and `smbot.rules` with them. It would also take the signals out of GDScript's sight (no `signal` declarations, no typed `events.x.emit`), so every call site would change.

**Nothing to gain, a rule to widen, every call site changed: not recommended.**

## 7. The engine's own process thread groups

`Node.process_thread_group = PROCESS_THREAD_GROUP_SUB_THREAD` puts a node and its children into a group the engine processes on a worker; inside it the group's nodes may be called (`is_accessible_from_caller_thread`, above), and the rest of the tree is reached by `call_deferred_thread_group`, `call_thread_safe` and the group's messages.

### Probed (`probe2.gd`, mode `groups`)

A node `Sim` with the sub-thread group, two children `A` and `B` with a script, a node `Outsider` and a `Watcher` in the main group; the checks on.

| In a member's `_physics_process` | Godot 4.7.2 |
|---|---|
| runs on | a worker, not the main thread |
| its own signal emitted | allowed |
| its peer's signal connected and emitted (same group) | allowed, heard |
| its own `position` written, its peer's read, `get_node_or_null` of its peer | allowed |
| a main-group node's `position` read | allowed (a read) |
| a main-group node's `position` written | **refused** ("The caller thread can't call the function `set_position()`") |

So inside one group the simulation's nodes could signal each other as they do today.

### Does the engine wait for the group? Yes

- **Timed:** `A` burns 20 ms in its `_physics_process`; the watcher's `_physics_process` and `_process` and the SceneTree's `_process` mark their start times. Over 29 burns, **no main-thread mark fell inside one**: each tick reads `group _physics_process 0.00 .. 20.00 ms`, then `main-group _physics_process 20.08`, `_process 20.61`; the next burn starts after.
- **Read in the source** (`scene/main/scene_tree.cpp`, `SceneTree::_process`): the threaded groups of one order are handed to the pool and waited for on the spot, `add_template_group_task(this, &SceneTree::_process_groups_thread, ...)` then `WorkerThreadPool::get_singleton()->wait_for_group_task_completion(id);`, before the next order's groups are processed.

**A thread group overlaps only other thread groups of the same order in the same physics step, never the main group, `_process` or the drawing.** T4-11 is for the tick overlapping the view's work (the frame's scripts and the draw), which this cannot give. With the whole simulation as one group it gives nothing at all: the main thread waits for it as it runs the tick today.

### What it would do to `Tick.STEPS`

- The Tick calls every step itself, in the written order, from one `_physics_process`; nothing in the simulation has one of its own (the "one clock" rule). In one group that stays possible: the Tick, in the group, calls the steps as today, on the worker.
- Split into several groups for overlap between areas, the engine orders the work (by `process_thread_group_order`, the groups of one order side by side), not `Tick.STEPS`: the plan rejected that already ("Alternatives rejected": "the engine then orders the work"), and the simulation's order is the game's determinism.
- The open and the close (input frames, the views' copies, `TreeLater.run`, the bodies' places) are the main thread's, so a tick would be cut over `call_deferred_thread_group` messages: T4-11's hand-over built again, with the engine's waits in it.

**Not a way out: it is allowed, and it buys no overlap with the frame.**

## What was not verified

- Option A itself: the bus's first line was flipped and tried alone; the edits of PR 1 were counted by grep, not made.
- An `on_main`'s cost: taken as T4-11c's 37 us of a tick's hand-over.
- A thread made in C++ and a bus written in C++: inferred (section 6); no native code was written. That GDScript may run on a thread the engine did not make: not verified.
- The emit's cost was measured headless on this machine, once; the lock's cost on the web build was not.
- The fixes of section 5, and how many script-typed containers of nodes a step fills (counted by grep of declarations only).
- That the release templates leave the guards out: read in the source's macros (`#ifdef DEBUG_ENABLED`), not run.
- That the binary was built from the source read (the same tag, `4.7.2-stable`; the official build).
- That connecting on one thread while another emits is safe: read in the source (a lock), and a stress run that did not crash. Not proven; a Node listener's own list is not locked.
- The property getter's cost (form 2): not measured.
- `get_image` with a window and the separate render thread: headless only.
- Which of the 229 emit sites a step reaches: static count; 41 names were sent in steps in the stress run and 65 in the four-bot run.
- A body's own signals in the frame it is made, in the scratch counter.
- The web build: nothing was run on it.

## The scratch files

Not in the repository: `/tmp/claude-1000/-src-spellmerge/767b2775-4d3e-45bc-bc40-ba0b7eb3fad8/scratchpad/signals/` holds `probe.gd` and its `project.godot` (run as `godot --headless --path . --script res://probe.gd -- rows`, then `stress`, `image_free`, `image_wait`, each under `timeout`), `inventory.py` (the static count, run from the repository's root), `counter.gd` with `count_four_bots.gd` and `count_stress.gd` (the emits a tick), their logs, `trial_bus.gd`, `probe2.gd` (modes `pool`, `groups`, `emit`), and `src/` (the four engine files read). The folder is the session's and will not outlive it: the essential lines are quoted above, and the counts are to be made again by whoever needs them.
