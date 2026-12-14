# Actors

## Purpose

The actor table: the one place an actor's id, team, look and seat are known (actors G2, [docs/milestones/M2-actors.md](../../docs/milestones/M2-actors.md), "Core: the actor table and one caster number"). An actor is anything that acts, a player or an enemy, and its id is its row in every system, so core never infers who someone is from a number.

## Contract

- **Public entry script:** `core/actors/actors.gd`, the autoload `Actors`. Services that need it take it injected (a `var` tests set, else the autoload), like Spells' `actors`.
- **Ids:** `open(team, ramp, seat := NONE) -> int` gives the lowest free id, 0 to `ACTORS - 1` (1024), or `NONE` (-1) when every id is taken; `close(id)` frees it; `is_open(id)`, `open_count()`. The lowest free id first, so a run hands out the same ids every time. No code may assume an actor id is a seat.
- **Dormant ids** (dormant pieces, gameplay/flow/README.md): `set_dormant(id, on)` keeps an open id open (its team, row, seat and every area's rows by it) but takes it out of play: `open_ids(out)` lists the ids **in play** (open, not dormant; a list kept as ids open, close and rest, so its cost follows the bodies in play, not the world), `all_ids(out)` every open id (the state's walks: `Tick.state_areas`, a snapshot), `is_dormant(id)`, `dormant_count()`; `dormancy_changes` counts every change (and a restore, a clear), for an area that keeps its own rows of the bodies in play (Combat's) and follows the dormancy at a laying's next step. State (`_open` holds `OPEN` or `DORMANT`). Every step's and frame's loop over the bodies walks `open_ids`; the views (`ActorsView`) see a dormant id as closed. Only Flow's laying sets it.
- **What it is:** `team_of(id)` (`TEAM_WIZARDS`, `TEAM_ENEMIES`, `TEAM_WORLD`): whom it aims at, never whether a hit lands. **Aim's one rule** is `is_foe(us, them)` (static): another team is a foe, the world's never (props W4, docs/milestones/props.md: the props' team is nobody's foe, so nothing aims at a prop, touches it for damage or counts its death as an enemy's; it is hit only by accident), and every team is the world's foe, so a prop's spells go for everyone; a body of no team (`NONE`) is everyone's foe, and with no team of our own every team but the world's is ours to aim at. Every aim test follows it (homing, a chain's jump, a zap, the AI's target, a touch, a discharge, a foes-only pull, `enemy_died`); the projectile manager's per-target loops and Combat's touch write it out, since a call per target costs more than the test, and the native homing search has its copy (`TEAM_WORLD` is among the constants it checks). Shields, deflects and threats go by a shot's own team, not by aim: a prop's blast is stopped by anyone's shield and dodged by everyone. `ramp_of(id)`: the colour ramp of its spells, 0–3 the hat colours, `RAMP_ENEMY` (4) Blight. `seat_of(id)`: the human (0–3, `SEATS`) driving it, or `NONE`. `teams()`: the table's own array of every id's team (`team_of` of each, `NONE` for an id not open), always current and read only, for a system that reads hundreds of teams a step (the projectile target grid, Combat's step).
- **Drivers:** `set_driver(id, team, seat)` is a controller change (a possession, a controller going home). A seat drives one actor at a time: seating an actor takes the seat from the actor that held it, which is left unseated (the newer driver wins). A seat outside 0–3 is no seat. `actor_of_seat(seat)` is the actor a seat drives now.
- **Home bodies:** `set_home(id, seat)` names the seat whose own body an actor is (a player: the actor sets it from its home controller's seat when it opens its id; a seat has one, the newer takes it), and `home_of_seat(seat)` finds it while the seat drives another actor or another controller drives it (possess): the HUD shows the home body (owner, 2026-10-28). Closing the actor frees it.
- **Budgets:** `budget_of(id)` is the seat (0–3) while a seat drives the actor, else `SHARED` (4): every actor no seat drives shares one budget, so enemies never take a player's share.
- **Nodes:** `set_node(id, node)` keeps only the node's instance id; `node_of(id)` gives the node, or null once it is freed or the actor is closed.
- **Safe:** an id outside the table or not open answers `NONE` (`budget_of` `SHARED`, `node_of` null) and changes nothing. `clear()` closes everything (a new run, and tests).
- **Touch areas (boss plan OB5):** `set_touch_area(id, area)` gives an open actor a box in room pixels that hears a body walk into it (a prop in a state with a `touched` trigger: `PropStateTriggers`, gameplay/actor), an empty box takes it away, and closing the id does too; `touch_area_of(id)`; `touch_ids`, the ids with one, lowest first (read only: a walking body asks nothing while it is empty); `touching(centre, radius, out)` writes into `out` the ids whose box a circle overlaps, lowest first (`Actor.move` asks it with the body's circle after its move). State, hashed and in snapshots. The table only keeps the boxes; what a touch does is the prop's.
- **The body table (perf plan change 2, C1 and C6, [docs/milestones/perf-plan.md](../../docs/milestones/perf-plan.md)):** structure-of-arrays columns by actor id of what the bodies' kernels will read (C2 to C5): `places` (the body's global position, room pixels; the state of where it stands, C6), `velocities`, `radii` (its radius against the walls, `Actor.wall_radius`) and `body_flags` (`FLAG_BODY`: a body wrote the row; `FLAG_DOWN`: `Actor.is_down`; `FLAG_DYING`; `FLAG_SPAWNING`; `FLAG_FALLING`; `FLAG_AIR`: a jump has it in the air, `Actor.is_airborne`, written on `Actor.air_changed`, which core/spells reads through `in_air(id)` so a body in the air casts nothing, and `out_of_play(id)` says no body, down or dying), beside `teams()`, which is already one. The table's own arrays, read only. Only the body's script writes them: `write_row(id, place, velocity, radius, flags)` (an open id only), or, for its place (`Actor.set_place`) and its velocity (`Actor.velocity`), straight into `places` and `velocities`, an open id's only (`Actor.set_place`, `Actor.velocity`'s setter). See "The body table" below.
- **The views' copy (perf plan T4-10c):** `view` (`ActorsView`, core/actors/actors_view.gd) is what the drawn frame reads of the table: Feel, the HUD and the frame's looks pass ask it the questions above (`open_ids`, `node_of`, `nodes`, `is_open`, `team_of`, `teams`, `ramp_of`, `seat_of`, `actor_of_seat`, `home_of_seat`, `shown_of_seat`, `budget_of`, `key_of`, `places`, `radii`, `body_flags`, and `place_of(node)` for a body's row), never the table. The simulation, and a view's moment (`ViewLater.hear_at`, made in the steps), ask the table. Attached (today, and the web for good) the view's arrays are the table's own: nothing is copied and it says what the table says at once. Detached (`detach_view`, for the tick's thread, T4-11) they are copies, filled by `hand_view`: the Tick calls it at each tick's end, after the steps and before the views hear (`ViewLater.run`), and the table calls it in `clear`, `begin_run` and `rebuild_derived`. See "The views' copy" below.
- **Performance:** packed arrays sized `ACTORS`; nothing is allocated after start (the list of touch ids changes only as a prop enters or leaves a `touched` state).
- **Who opens ids (G3b):** the bodies themselves: a player (`gameplay/player`, `actor_id`: the players' team, ramp and seat of its index), an enemy that casts a staff (`gameplay/ai`, `caster`: the enemies' team, `RAMP_ENEMY`, no seat) and every actor of the kit (`gameplay/actor`, `id`). Spells, the projectile manager, Combat, Entities and Feel key their arrays and events by actor id and ask the table for team (aim), ramp (looks), budget (limits) and seat (HUD events); none of them opens ids.

## The body table

`places` is **the state** of where each body stands (C6) and `velocities` of how it moves (C6e: `Actor.velocity` is a property over its row); `radii` and `body_flags` **follow the nodes** (DERIVED, as in C1). The body (`gameplay/actor/actor.gd`) is the one writer of every column:

| What | Written | So it is current |
|---|---|---|
| place | when its id opens (where its node stands: where it was made, or put while it had no id); every move of it, by itself or anyone else, through `Actor.set_place` / `set_local_place` (its walk, a teleport, a swap, a boss put on ground, a fall's return, Flow's placements, the map's teleport, Entities' decoys); after a restore (`set_state_position`, `rebuild_derived`) | always: it is the state |
| flags, radius | the whole row when its id opens; after a restore (`Actor.rebuild_derived`); wherever they change (a spawn and its landing, a down, a fall and its end, a death, a new size, `placed`) | always |
| velocity | every set of `Actor.velocity` while its id is open (the property writes the row); as its id opens (the velocity it kept with none, `_velocity`); after a restore (`rebuild_derived`) | always: it is the state |

**Reading a body's place** (perf plan C6b to C6d): every simulation read goes through the row, never the node: `Actor.place()` or `Actor.place_of(node)` in `gameplay/`, and in `core/` (which cannot name `Actor`) `place_of(node)` or, with the actor key the caller keeps, `place_of_key(key, node)` here. These give an actor's row when the node is the body an open id keeps (`FLAG_BODY`), else the node's place (a plain Combat body, a node no actor is). `Actor.set_place_of` / `set_local_place_of` are their pair for moving a node that may not be an actor. `tests/core/test_reads_rows.gd` fails on any other read of a node's place in a simulation folder.

**During the Tick's steps the rows alone are written** (perf plan C6f): `set_place` / `set_local_place` write the row with the bits the node would read back, and the Tick shows every node from its row after the steps (`Actor.show_places`, which counts a node found moved past the table, `Tick.places_moved_past`, against `shown`, where it was last put). Mid-tick a body's node shows where it was as the steps began, so the simulation reads only rows (`place()`, `local_place()`, `place_of`, `local_place_of`), and so do the views that may run mid-tick (event handlers). Outside the steps a move still sets the node at once (tests, tools). In the steps a move is carried under the body's parent's transform as its row keeps it (`parent_xforms`, perf plan change 4, T4-4: the steps read no node's transform), kept as the id opens, after a restore, after each tick's steps (`show_places`) and on a move outside them; a body's parent stays put during the steps. A place read from a node no open body is (`place_of`'s fallback: a plain body, tests' stand-ins) is counted in `Actors.node_places_read`, none in a game (`tests/core/test_tick_nodes_game.gd`).

**The node's position is the place's view.** After the tick's steps the Tick puts every open body's node where its row says (`Actor.show_places`; it counts the nodes it had to put in `Tick.places_shown`, none in the game, `tests/core/test_body_table_game.gd`). Until the simulation's reads of the nodes move to the rows (perf plan C6's next PRs; change 4, the tick on its own thread, needs them all), `set_place` also sets the node at once, and reads it back into the row, so the row is the node's bits under any parent and the game plays as before. A node moved past the table (its `position` set, not its row) is put back after the tick, so nothing in the simulation may do that once a body's id is open. The state walk and a snapshot take a body's `.position` from its row (`Actor.state_position`, `StateWalk.keeps_place`; the table itself lists `places` as `DERIVED_BY_BODY`, walked by the bodies), and a restore gives it back to the row after the body's members (`set_state_position`).

An id not open, or open with no Actor (a plain Combat body), has an empty row: `open` and `close` empty it, and `rebuild_derived` empties the rows of the ids a restore left closed. A body with no id keeps its velocity itself (`_velocity`, DERIVED; `velocity` reads it) and hands it to its row as its id opens; closing its id it takes the row's back. The walk and a snapshot read and write `velocity` as a member, through the property, so the hash is as it was.

Tests: `tests/core/test_actors.gd` (the table's side), `tests/gameplay/actor/test_body_table.gd` (a real Tick: moves, a body put somewhere from outside, a node moved past its row and put back, spawns, downs, falls, deaths, a new size, a snapshot restored from the rows) and `tests/core/test_body_table_game.gd` (a fight with bots checked after every bodies' step, and resumed from a snapshot, with no node put back), with `tests/support/body_rows.gd`.

## The views' copy

A tick on a thread of its own writes the table while a frame is drawn (perf plan change 4), so the frame reads `Actors.view` instead. A view asks it as it asked the table:

```gdscript
var seen: ActorsView = table.view
var open: int = seen.open_ids(_ids)
var body := seen.node_of(_ids[0]) as Node2D
var at: Vector2 = seen.place_of(body)   # where it is drawn: between its last two ticks' rows
```

- A pass that is handed a table (`step(table: ActorsScript, ...)`) takes `table.view` first and reads only that. So a test hands its own table as before.
- What a view reads of the body past `node_of` (its aim, its health, whether it is down) is the body's view row, `Actor.seen` (`BodyView`, perf plan T4-10d, gameplay/actor/README.md, "A body's view row"): it follows this view's switch (attached it reads the body, detached it is a copy), and the Tick has every body write its row just before `hand_view` (`Actor.write_views`), so a frame sees the rows and the table of one tick. `BodyView.place_seen()` is `place_of` for the row's own body.
- `place_of` counts nothing (`node_places_read` is the simulation's).
- **Drawn between ticks** (the owner, 2026-12-14, on frame pacing; `ActorsView.drawn`, `DrawnPlaces`, core/actors/drawn_places.gd): a frame is drawn as often as the screen asks and the simulation ticks 60 times a second, so a body drawn at its last tick stood still on a frame with no tick and jumped two on a frame with two. The Tick turns the drawn places once a tick at its close (`Tick._turn_drawn`, after the hand-over and before `ViewLater.run`: each body's previous tick's place and its last, and it is drawn at its row for the close) and follows them once a drawn frame (`Tick._process`, first of the frame's passes: each body drawn at the engine's fraction of the next tick between the two, `Engine.get_physics_interpolation_fraction()`, as the shots are, and its node's canvas item put there with `RenderingServer.canvas_item_set_transform`). The node, its `global_position` and the row stay the tick's, so nothing the simulation reads moves. `place_of` gives the drawn place, so a view drawing at a body (a shadow, a light, a bar, the party's camera) follows the body as drawn; a body new at its id, a move longer than `DrawnPlaces.SNAP` in one tick (a teleport) and a row moved between ticks snap. The picture is up to one tick (16.7 ms) behind the simulation. `DrawnPlaces.between` off (F4 on the performance overlay; the fixed clock's benchmarks, bench/fixed_steps.gd) draws each body at its last tick. A body's parent is a room or a world, with no turn or scale. `tests/core/test_drawn_places.gd`; how evenly the picture moves, `tests/benchmark/frame_pacing.gd`.
- A detached view shows the last hand-over. An id opened or closed since is seen at the next one; a node freed since answers null.

`tests/core/test_view_reads_actors.gd` scans the frame's code for a question asked of the table itself: an error with its file, its line and the view to ask, but for the moments it names by function and exact count (perf plan T4-10g: the frame asks the views; tests/support/view_reads.gd, "The rule"). `tests/core/test_actors_view.gd` and `tests/gameplay/feel/test_feel_actors_view.gd` play a detached view through two states of the table.

## Allowed files

**Local stops (melee I7):** `hold(id, seconds)` holds an actor where it stands (the longer stop stands), `held_left(id)` reads it and `spend_hold(id, delta)` is what `Actor.step` calls: it returns the seconds of the step that still run (0 while held). `held_count` is how many are held, so a step with none held costs one comparison. A closed actor loses its hold. Feel is the one that holds (gameplay/feel/README.md).

Claude only, like all of `core/`. Typed GDScript, no banned APIs. Tests in `tests/core/test_actors.gd`.

## Steps

Take the task from the work queue. The table only says who an actor is; rules about what an actor does live in the systems that use it.

## Example to copy

None: the table is its own pattern. Its tests are `tests/core/test_actors.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

- Does the change keep "an actor id is not a seat" (tests open players at ids other than 0–3)?
- Does it stay allocation-free and deterministic (lowest free id first)?
