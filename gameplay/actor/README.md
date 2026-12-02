# Actor

## Purpose

The shared body kit: one kind of body for players and enemies ([docs/milestones/M2-actors.md](../../docs/milestones/M2-actors.md)). An actor is a `Node2D` with `actor.gd` on its root (no physics body) and components as children. A player and an enemy differ only in which components they have and which controller drives them.

## Contract

- **Public scripts:** every script here has a `class_name`; every area may use them (the one stated exception to "areas never call each other directly").
- **`Actor`** (`actor.gd`): `id` (actor table, `core/actors`), `team()`, `seat()`, `own_team()`, `ramp`; components found once in `_ready` (`stats`, `health`, `hurtbox`, `contact`, `mover`, `caster`, `inventory`, `footprint`, `state_triggers`; `Stats`, `Footprint`, `Inventory`, `DamageNumbers` added when the scene has none); `home_controller`, `controller`, `drive(controller)`, `release()`; `belongs_to`, `possessed_by`, `add_look`/`remove_look`, `is_leaving()`; body points `body_offset`, `aim_pivot()`, `muzzle_position()`, `butt_position()`, `aim`; `is_still()`, `rebuild_derived()`, `rest_leaf()`; `step(delta)` and `move(delta)` (through `tick_step`, by the Tick; `ticking = false` to step a body yourself); `data` (`EnemyBase`), `set_size`, `count_players`; `is_down()`/`set_down()`, `is_downed()`, `die(killer)`, `downable`; falls (`fall_left`, `ground`, `returns_from_falls`, `never_falls`, `fall_share()`; `HoleRules`); spawning (`spawn(seconds, style)`, `is_spawning()`, `spawn_share()`); `caster_number()`; its row of the actor table's body table (`write_row()`: perf plan C1, C6 and C6e, core/actors/README.md, "The body table": the body is the row's one writer, so a change to a flag's or the radius's member writes the row too). **Where a body stands is its row (perf plan C6):** `place()` reads it; once its id is open the simulation moves a body only by `set_place(at)` (global) or `set_local_place(at)` (under its parent: Flow's placements), never by its node's `position`; the node is the view, set at once and again from the row after every tick (`Actor.show_places`, the Tick's). A body made puts its node where it stands before it enters the tree; its row opens there. The state walk and a snapshot take its place from the row (`state_position`, `set_state_position`). Its `velocity` is its row too (C6e: a property over it). A test that steps a body by hand moves it the same way (`set_local_place(position + velocity * STEP)`, the fixtures'). The kit reads where a body stands from its row too (perf plan C6c): its move starts there, and the ground, room, mouths, touch and hand, the Mover, the Caster, the Footprint and the prop states read `place()`; only its looks (and their screen checks) and the body's own row-setting functions (`set_place`, `show_places`, `rebuild_derived`, its id's opening) read the node, which `tests/core/test_reads_rows.gd` checks. Local signals `touched`, `status_gained`, `reacted`, `damaged`, `healed`.
- **`Actor.step` order:** presses spent, Health's protection, `controller.think`, aim, `caster.step`, `mover.step`, `hurtbox.step`, looks, `home_controller.watch_home`. A moving body slides by `RoomGrid.slide_body` (with holes, `RoomGrid.walk_body` / `BodyKernel.walk`); `Actor.move` asks the walk and the place it ends in (its `room`) in one call, `RoomGrid.walk_place` / `BodyKernel.walk_place` (perf plan C2), and asks its place again (`find_room`'s lookup) whenever its node's place reads back other than the walk's end (a boss put on ground, a parent's transform).
- **Components:** `ActorComponent` (`setup`, `attach`, `detach`, `at_rest`); `Health` (`take`, `heal`, `reset`, `rescale`, `protect`; signals `changed`, `depleted`); `Hurtbox` (circle or box, registers with `Combat.register_actor`, `set_enabled`); `Contact` (`damage`); `Mover` (walk, dash, teleport, leap, pull, swap, recoil; `crossing`, `held_up`, `is_dashing`, `is_airborne`); `Caster` (1-4 staffs, one mana pool each; `cast`, `set_staff`, `hold_staffs`, `replace_staffs`, `rebuild`, `fill_hand`, `empty_hand`, `cast_ready`, `next_cast_*`; signals `cast_done`, `staff_built`); `Stats` (`power`, `mass`, `spell_scale`, `resist`, `apply`); `Footprint` (a body that cannot move is solid ground, `RoomGrid.set_footprint`); `Inventory` (bags, staffs by number, hands, quick-use slots, `loadout()`/`take_loadout()`; refusals as `Inventory.Refusal`); `DamageNumbers` (tells `damage_number_shown`).
- **Controllers:** `ActorController` (`team`, `seat`, `think`, `started`, `stopped`, `set_aside`, `watch_home`, `is_telegraphing`, `telegraph_staff`, `phase_started`, `possessions`, `leader()`, `end_possessions`); `PuppetController`; `ActorIntent` (`move`, `aim`, `press`/`is_pressed`, `hold`/`is_held`, `copy_from`).
- **Possession** (`Possession.begin(by, target, seconds)`, `end`, `move_on`): the driver drives its oldest possession, a `PuppetController` the rest; sends `possess_started`/`possess_ended`; `PossessedLook` draws the timer.
- **Bosses and elites:** `Phases` (from `data.phases`; `begin`, `adds_key`, never starts while possessed), `BossPresence` (`boss_shown`, `boss_health_changed`, `boss_hidden`), `EliteLook`.
- **Props:** `PropBody.make(data)`/`fill`, `PropStateTriggers` (`states`, `state`, `enter(state_id)`, `keeps_time()`, `MAX_DEPTH`), `PropLook`.
- **Looks** (VIEW_ONLY): `ActorLook` (`actor`, `seen`, `setup`, `step`, `sync`, `pose_offset`, `pose_scale`, `apply_pose`), `BodyPose`, `BodyPart` (`parts_of`), `Face` (`style`, `resting_mood`, `glow`, `glance`, `show_mood`, `restyle`, `unstyle`, `wear_sheets`).
- **The frame's looks** (perf plan F4): the Tick's `_process` calls `Actor.step_all_looks(table, ids, count, view)` once a drawn frame: which bodies' looks are due and on screen in one call (`Actor.looks_due`: `BodyKernel.looks_due`, its twin `gd_looks_due`; a body drawn on another canvas asks the screen itself, `step_looks_due`), every due body's staff animation read in one more (`StaffPoses.begin_looks`/`end_looks`: `BodyKernel.pose_looks`, its twin `gd_read_looks`, into `look_rows`), then each due body's looks stepped. A look reads its staff animation through `StaffPoses.look_row` (its row of the table in the pass, read alone outside it); a test's stand-in poses that answer `read_look` themselves give `begin_looks` nothing to do.
- **A body's view row** (perf plan T4-10d): `Actor.seen` (`BodyView`, `body_view.gd`) is what the drawn frame reads of a body; see "A body's view row" below. `Actor.write_view()` and `Actor.write_views(table, ids, count)` hand it over; `ActorController.telegraph_progress()` and `is_transitioning()` are what a controller tells its body's look through it (an AI's; the base 0 and false).
- **Services:** `events`, `combat`, `projectiles`, `spells`, `actors` on the actor; tests set them before adding it.
- **Events** (defined in `core/events/events.gd`; matches [gameplay/README.md](../README.md)):
  - Sends: `adds_requested`, `boss_shown`, `boss_health_changed`, `boss_hidden`, `caster_move_finished`, `staff_shown`, `prop_state_changed`, `cue_shown`.
  - Listens to: `caster_move_requested`, `target_move_requested`, `mana_refund_requested`, `cast_left`. Hits, statuses, reactions and touches come as the actor's own local signals, never from the bus. They are no Node's ("A body's own signals").

## Rules

- Every rule holds for every actor, player and enemy alike; never assume an actor id is a seat.
- Dependency direction: `core` ← `gameplay` ← `content`. The kit uses only `core/`, `Combat.STATUSES`/`STATUS_COUNT` and Combat's actor API (`register_actor`, `unregister_actor`, `pace`, `consume_knockback`, `own_pace`, `own_knockback`).
- Components reach each other only through the actor, never by node path.
- No process callback but the actor's (a look may animate in `_process` only while it plays frames); nothing allocates in `step`; a component is called only when it has something to do and sends only what changed.
- A controller's `think` writes `actor.intent`, nothing else.
- One controller never drives two bodies (`drive` takes it off the last).
- A body with no Mover never moves; a still body is never stepped.
- **In the air** (a Leap's jump, the Mover's mode `leap`; `Actor.is_airborne`, state, the Mover's moves): out of reach of everything and touching nothing until its move's end is answered (`Actor.air_changed` tells Combat; no touch either way), its own walk steering nothing, sliding on the walls alone (`RoomGrid.fly_body`: it crosses holes and props' ground). Not down: it still thinks and aims. It casts nothing until it lands (the owner, 2026-12-01; docs/CARRIERS.md, "A body in the air casts nothing"): its row says it is up (`Actors.FLAG_AIR`), Spells refuses its casts and holds its payloads, and its `Caster` keeps what was pressed, and a held button's repeat while the button stays down (`cast` returns false; `is_waiting(at)`), and makes it on the floor, in order, once each staff is free; they end when it goes down, its hand is emptied, its staff is built again or it is placed anew, and a new driver ends the old one's (`cancel_winds`). `Actor.air_height` is for looks only (`AirRules`).
- Spawning and falling bodies are down to everything that asks (`is_down`) but not downed (`is_downed`).
- A body made or ended in the Tick's steps enters and leaves play with `enter_play(parent)` and `leave_play()`, never `add_child` or `remove_child` (perf plan change 4, T4-7): it is in or out of the game at once (its id, its components' registrations, as the tree's enter and exit would do), and its node joins or leaves the tree after the steps (`TreeLater`). Its maker hands it its services first. A controller's own tree enter and exit (the AI's) still come with its node.
- Looks are view only and never state; every other member follows the simulation rules ([core/sim/README.md](../../core/sim/README.md)).

## A body's own signals

A body's and its components' own signals are **no Node's** (perf plan T4-11, [docs/milestones/perf-t4-11-signals.md](../../docs/milestones/perf-t4-11-signals.md)): the engine refuses `emit`, `connect`, `disconnect` and `is_connected` on a Node in the tree from any thread but the main one, the tick is to run on its own, and these are sent and connected in its steps. An object that is no Node may be signalled from any thread.

- **The form.** A script that has signals keeps them on a small object of its own: an inner `class Signals extends RefCounted` that declares them, a member `var _signals: Signals = Signals.new()` (made with the body, before anything can connect; listed `DERIVED`), and for each signal a property of its name that only hands it: `var died: Signal: get: return _signals.died` (on three lines, as written in `actor.gd`).
- **Call sites are as with a signal of the script:** `body.damaged.emit(...)`, `body.died.connect(...)`, `health.changed.is_connected(...)`, `ViewLater.hear(body.damaged, ...)`. **Never by name on the node** (`body.connect(&"died", ...)`, `emit_signal`, `has_signal`, `get_signal_connection_list`): the node has no such signal. A tool that walks listeners asks the `_signals` object (`tests/core/test_view_listeners.gd`, `_gather`).
- **A new signal:** one line in the script's `Signals`, one property under `_signals`. A new script with signals: the three parts above. Nothing else lists it: a property that hands a signal of `Signals` is no member (`StateWalk.handed_signals`: neither state nor in a list), and `tests/core/test_state_declared.gd` holds the form and fails a signal declared on the node beside them.
- **They are (17):** `Actor` `died`, `damaged`, `healed`, `status_gained`, `reacted`, `touched`; `Health` `changed`, `depleted`; `Caster` `cast_done`, `staff_built`; `Inventory` `bag_changed`, `staff_changed`, `hands_changed`, `quick_changed`, `recharge_changed`; `Phases` `started`; `PropStateTriggers` `entered`.
- **Lifetime and snapshots:** only the node holds its `_signals` object, so it goes with the node (`tests/gameplay/actor/test_own_signals.gd`); a listener's connection holds neither side. Do not keep the object anywhere else, and do not connect to it a lambda that captures it (a cycle, never freed). It is never made again: a body a restore keeps keeps its listeners, and a body it makes again is connected by the same lines as a new one (`attach`, `bind`, a look's `setup`), as before.
- **Order and cost:** listeners hear in the order they connected, as a Node's. An emit with one listener measured 0.18 us of a Node's signal, 0.31 us through the property and 0.28 us on the object itself (`_signals.died.emit(...)`: no getter), so **a script's own sends are written on `_signals`** and everyone else uses the property; with the bodies' 23 sends a tick at the caps that is under 3 us a tick. No site reads a property each tick but to send.
- A listener runs on the thread that sends: one that is a step's may touch what a step may (script members, never the node).

## A body's view row

A tick on a thread of its own writes a body while a frame is drawn (perf plan change 4), so the frame reads the body's row, `Actor.seen`, instead. A look reads it as it read the body:

```gdscript
func step(delta: float) -> void:
	var down: bool = seen.is_downed()      # was actor.is_downed()
	if seen.is_moving():                   # was actor.mover != null and actor.mover.is_moving()
		_lean(seen.move_direction())
	_face(seen.aim)
```

- **What it answers:** `aim`, `velocity`, `intent_move`, `size`, `spawn_style`, `health`, `max_health`, `staff_current`, `staff`, `mana`, `max_mana`, `phase`, and `is_down()`, `is_downed()`, `is_dying()`, `is_spawning()`, `spawn_share()`, `is_falling()`, `fall_share()`, `is_airborne()`, `air_height()`, `is_moving()`, `is_dashing()`, `move_direction()`, `foot_radius()`, `wall_radius()`, `is_protected()`, `protect_left()`, `reach()`, `aim_pivot()`, `muzzle_position()`, `is_telegraphing()`, `telegraph_progress()`, `is_transitioning()`, `is_possessed()`, `possess_left()`, `possess_seconds()`, `possess_bars()`, `possess_ramp()` (its driver's ramp), `state_id()` (a prop's state), `revive_progress()` (its Downed component's, asked through `ActorComponent.revive_progress`: the row names no script of `gameplay/player`), `foot_solid()`, `foot_box_at(feet)`, `hurt_radius()`, `hurt_top()`, `place_seen()`; and what it is made of, plain members set once as the body is set up: `has_mover`, `has_health`, `has_footprint`, `has_phases`. A new value a view needs is added there: its answer read from the body, its copy in `take`.
- **Attached** (today, and the web for good) each answer is read from the body as it is asked for: nothing is copied, and a body changed outside a tick shows at once. **Detached** (the table's view detached, `Actors.detach_view`, for the tick's thread) each is the row's own copy, written by `Actor.write_view` and nothing else: at each tick's end (the Tick calls `Actor.write_views` just before the table's `hand_view`), as its id opens, and after a snapshot restored (`rebuild_derived`). A detached answer never reads a member a step writes. **Its shape** (the hurt shape's reach and top, the footprint's box) is set before the body is added and scaled by `Actor.set_size` alone, so the row takes it only when the size is not the one it was taken at, and anew as its id opens and after a restore (`BodyView.retake_shape`): never every tick. Whoever changes a hurt shape or a footprint's size on a body in play without `set_size` must call `seen.retake_shape()`. After `detach_view` on a table with open bodies, call `Actor.write_views` before a frame reads.
- **A look reads only its row** (`ActorLook.seen`) and, of the body itself, its node (where it is drawn) and what no step writes: its `id`, its services, its `data` (a boss's phases are `data.phases`) and its `prop`, its `ramp`, `hand_offset`, `body_offset` and `staff_reach`. Feel's passes and the HUD the same (`body.seen`). A view's moment (`ViewLater.hear_at`, made in the steps) reads the body.
- **The looks' time:** `_look_time` is the frame's (the looks pass reads and takes it). Detached, a step adds its seconds to `_look_ticked`, the tick's, and the hand-over moves them over; attached, a step adds them to `_look_time` as it did. The looks' pace is the same either way.
- **The guard:** `tests/core/test_view_reads_bodies.gd` scans the view's scripts for a body's own member read of a name typed as the body, and for anything asked of a part of the body a view keeps for itself (a name typed as a component or a `Possession`), each an error with its file, its line and the row to read, unless it is a named allowance (perf plan T4-10g: the frame asks the views; tests/support/view_reads.gd, "The rule"): a moment (`DamageNumbers.start_position`, `_damaged_moment`), a look's set-up hook (a component's signal heard through `ViewLater`, the dummy's full health), and `BossPresence._tell_health`, a sender of events that runs in the tick. `tests/gameplay/actor/test_body_view.gd` plays the looks and Feel's passes on detached rows.

## Allowed files

`.gd`, plus `.uid` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md). A new kind of component extends `ActorComponent` (or `ActorLook` for a look) and is found by the actor as a child; the actor steps only the kinds it names, so a component that needs a step is added to `Actor.step` in its place in the order.

## Example to copy

`tests/gameplay/actor/actor_fixture.gd` puts actors together in code from the components, with a scripted controller (`Scripted`), its own bus, projectile manager, Spells, Combat and actor table, and steps them by hand. Its tests (`test_actor.gd`, `test_actor_health.gd`, `test_actor_mover.gd`, `test_actor_caster.gd`, `test_face.gd`) show each component alone.

## Tests

`tests/gameplay/actor/` (`test_own_signals.gd`, `test_spawn.gd`, `test_actor_stats.gd`, `test_prop_state_triggers.gd`, `test_prop_look.gd`, `test_damage_numbers.gd`, `test_inventory.gd`, `test_inventory_hands.gd`, `test_possess.gd`), `tests/gameplay/ai/test_ai_phases.gd`, `tests/gameplay/ai/test_ai_poses.gd`, `tests/gameplay/feel/test_remnants.gd`, `tests/screenshots/shot_possess.gd`, `tests/screenshots/shot_damage_numbers.gd`, `tests/core/test_body_walk.gd`, `test_looks_per_frame.gd`, `test_looks_kernel.gd` (the pass as each body asking, the kernel as its twin), `test_looks_pass_frames.gd` (two identical fights drawn the old way and by the pass, every drawn node frame for frame), `test_body_view.gd` (a body's view row: attached, detached, the looks and Feel's passes on detached rows), `tests/core/test_view_reads_bodies.gd` (the guard), `tests/benchmark/looks_cost.gd` (the pass's time).

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

Besides the general review:

- Does it hold for every actor, player and enemy alike, by one rule? Does nothing assume an actor id is a seat?
- Does a step stay free of allocations, with 200 actors in a room?
- Do components reach each other only through the actor, never by node path?

History and reasons: [docs/history/gameplay-actor-README.md](../../docs/history/gameplay-actor-README.md).
