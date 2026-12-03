# Core

## Purpose

The shared services every other area stands on.

## Contract

- **Dependency direction:** `core` ← `gameplay` ← `content`; core depends on none of `gameplay/`, `hud/`, `content/` and finds content by folder through `Registry`.
- Areas talk only through `Events`. Services that act per caster take an actor id (`core/actors`); only the HUD's, input's and co-op's take a seat 0–3. Nothing assumes a single player.
- Only `core/registry` loads from a computed path; everyone else writes `load("res://...")` or `preload(...)`.
- Only `core/base/`, `core/spells/` and `content/spells/` read card fields (`tests/core/test_spell_field_reads.gd`). Fire a spell only through `Spells.cast_staff(player, staff, origin, direction, mana)`.
- The simulation never reads a device: input reaches it only as a seat's `InputFrame` (`sim/`).
- A HUD request the simulation hears is a command: listed in `InputFrame.COMMAND_NAMES`, heard with `Events.listen(name, callable)`, never by connecting the signal.
- No per-frame allocations. Projectiles are packed-array rows, never nodes or pools.
- Change a projectile hot loop and you change its native twin (`ShotKernel`, [native/README.md](../native/README.md)); the GDScript is the reference; `tests/core/test_native_kernel.gd` compares them to the bit. Never keep a copy of the manager's arrays across a kernel call.
- `tests/core/test_projectiles_step_exact.gd` must pass unchanged: a new behaviour changes nothing for shots without it.

## Services (one folder each)

- `events/`: the event bus (`events.gd`, `EventBus`), a typed signal per event; core owns the definitions, each area's README lists what it sends and hears. **The bus is no Node** (perf plan T4-11, docs/milestones/perf-t4-11-signals.md): the engine refuses `emit`, `connect`, `disconnect` and `is_connected` on a Node in the tree from any thread but the main one, and the tick is to run on its own; an object that is no Node may be signalled from any thread, and locks its listener list. So `events.gd` is a `RefCounted` (listeners still hear in the order they connected), and the autoload `Events` is a small Node (`events_host.gd`) that makes and holds it. **Fetch it with `EventBus.of(self)`** (a static on the bus; a node in the tree, on the main thread, in a `_ready`) into a member typed `EventBus`; never type it `Node`, never `add_child` or `free` it, and do not connect a lambda that captures the bus to the bus (a cycle: it is never freed). A test makes its own with `EventsScript.new()`. A body's and its components' own signals are no Node's either, by a property a signal (gameplay/actor/README.md, "A body's own signals").
- `registry/`: `Registry` autoload: `get_resource(folder, id)`, `get_ids`, `get_all`, `get_sound(id)` (null plays nothing), `validate_spells()`; `scan_folder` for the editor. A scan lists the files; a folder loads when it is first asked for (#972).
- `input/`: `PlayerInput` autoload, asked by player index (`get_move`, `get_aim`, `is_action_just_pressed`, `get_press_count`, `set_captured`, `menu_move`, `glyph_kind`); `LocalInput`; `InputGlyphs`. The d-pad never walks. Menus and the HUD never read `Input` themselves.
- `actors/`: `Actors` autoload, ids 0–1023. See `actors/README.md`.
- `items/`: `ItemKinds.RULES`, `ItemStack`. See `items/README.md`.
- `sim/`: `InputFrame`, the `Frames` autoload, `Replay`, `StateWalk`, `SimHash`, `Desync`, `SimSeed`. See [sim/README.md](sim/README.md).
- `ui_focus/`: `UIFocus` autoload, per-player panels (`open`, `focus`, `set_navigator`). Never `grab_focus`, never pauses.
- `settings/`: machine settings more than one area reads (`ShotCap`, `MoteCap`, `AudioVolumes`, `SimThreadSetting`: the Tick's threaded mode, read once at start, core/sim/README.md, "The tick's thread", ...); a stepped one uses `SettingStops.nearest`. Never a run's rules.
- `audio/`: `Audio` autoload, view only, the only code that makes an `AudioStreamPlayer` (`play`, `hold`/`release`, `play_track`, `play_over`). Tests: `tests/core/audio/`.
- `loading/`: `Loading` autoload: `run(tasks, done)` runs `LoadTask`s one unit a frame behind the loading screen. To load more before playing, write a LoadTask and add it to `Flow.play_tasks()`.
- `display/`: `Display`, `ScreenViews` (split views, view only), `PictureGrid` (the 1280×720 picture), `ArtDetail` (`@2x` art), `PixelShape` (a small shape at the art's detail baked once into runs, its Outline and light worked out from its mask: the HUD's glyphs and Feel's markers; `tests/core/test_pixel_shape.gd`).
- `save/`: `SaveFile`, `user://save.cfg` only. `story/`: `StoryValidator`.
- `base/`: data resources and shared readers: the card kinds (`CarrierCard`, `ElementBase`, `ModifierBase`, `TriggerBase`, `MulticastBase`), `StaffBase`, `EnemyBase`, `PropBase`, `RoomBase`, `RunDefinition`, `MoteKind`, `Palette`, ...; each has `problems()` for the content checks.
- `spells/`: `Spells` autoload (`SpellRuntime`): `compile_staff`, `staff_view`, `install_staff`, `cast_staff`, `cast_ready`, `next_cast_sense`, `component_*`, `hit_profile(tag)`, `look_of`. Carriers live in `spells/carriers/` and answer `traits()`; they reach the runtime only through `CarrierKit`, and `spells.gd` names no carrier (docs/CARRIERS.md; `tests/core/test_card_rules.gd`). `SpellValidator` (`tests/content/spells/test_validators.gd`), `SpellTag`, `SpellLimits` (pacing only), `CastSense`.
- `projectiles/`: `Projectiles` autoload (below) and its jobs, `RoomGrid` (`grid()`: walls, holes, footprints; `walk_body`), `HitBatch`, `HitTable`, `Batches`, `ShaderWarmup`.
- `pools/`: `pool.gd`, fixed size, never grows; for nodes and effects only.

## The spell runtime

Its code is split by job, as the projectile manager's is; its state is not. `spells.gd` (`SpellRuntime`) holds every member (state, DERIVED, REFS, SPARES, BY_ACTOR, in their order), every constant, `PendingLaunch`, the public API (a moved function keeps a one-line wrapper there, as does a private one the kit or a test calls), the lifecycle (`_init`, `bind`, `clear`, `begin_run`, `rebuild_derived`, the hash's `actor_part*`), `step`, the static helpers others call, and the small readers. Each job is a script of its own, an `Object` the runtime makes and frees (`_job_<name>`, DERIVED):

| Job | Script | What |
|---|---|---|
| views | `spell_views.gd` | `compile_staff`, `staff_view`, `cast_tree`, `component_*`, `cards_of`, the card looks and a launch's body |
| generations | `spell_generations.gd` | `begin_generation`, `install_staff`, live shots, `hit_profile`, holds and reserved mana |
| casts | `spell_casts.gd` | `cast_staff`, `press_staff`, `recast_staff`, wind-ups, the next cast and `next_cast_*`, casters opened and closed |
| launches | `spell_launches.gd` | a group fired, fan, nova, Penta, scatter, `_launch`, shots landed, travel, records, who casts a payload |
| fires | `spell_fires.gd` | waiting launches, a trigger's fires and their pacing, an event's payloads, the jump ring |
| strikes | `spell_strikes.gd` | the ray hit path, strikes, blasts, `_shoot_ray` and its guard, floor and passed elements |
| lasting | `spell_lasting.gd` | the carriers that last (`_lc_*`) and their timers |
| zaps | `spell_zaps.gd` | zaps, sparks and magnets |
| hits | `spell_hits.gd` | the event handlers (`_on_hit`, `_on_expired`, ...), a hit's cards, relay and infusion |

**A body in the air casts nothing** (the owner, 2026-12-01; docs/CARRIERS.md): `body_in_air(body)` reads the body table's `Actors.FLAG_AIR`, and the casts job refuses a cast, says the staff is not ready and holds a wound-up cast while it is set; the fires job keeps what the body would launch itself in the waiting launches until it is down again (`_held`), and ends a payload marked `landing` whose body went down or left.

A job reads the runtime's arrays and dictionaries through members of its own of the same names, aliases of the runtime's (`link`), so its code reads as the runtime's did and loops as fast; scalars, objects and the runtime's own functions go through `rt` (a public one always, so a subclass may override it), another job's through that job. The runtime links its jobs again whenever its arrays may have been replaced (`_link_jobs`: after a snapshot's restore and a run's renew); its own code only ever resizes them. A member the runtime replaces whole (the jump ring `_jq_*`, grown by `_grow_jumps`) is never aliased: `rt._jq_spell`. `tests/core/test_spell_jobs.gd` checks the links.

### The spell runtime's view

`view` (`SpellsView`, core/spells/spells_view.gd; perf plan T4-10e) is how a view reads the runtime's live state: Feel, the HUD and the bodies' looks ask it, never the runtime, its carriers or its jobs, which a tick on a thread of its own writes while a frame is drawn. The simulation, and a view's moment (`ViewLater.hear_at`, made in the steps), ask the runtime.

| What | Asked as | Its source |
|---|---|---|
| the beams' and the swings' rows | `beams()` (a `BeamView`), `swings()` (a `SwingView`): columns by row, and a row's spell's numbers (`tint(at)`, `growth(at)`, `arc(at)`) | `CarrierBeam.read_view`, `CarrierSwing.read_view` |
| the Pulse's rings, the open portals, the swings and slams no staff holds | `pulses()` (`PulseView`), `portals()` (`PortalView`), `stand_ins()` (`StandInView`) | `CarrierPulse.read_view`, `CarrierPortal.read_view`, `read_stand_ins` |
| a staff's numbers, by actor and staff | `is_winding`, `cooldown_left`, `cast_index`, `firing_cast`, `staff_of` | `_wind_due`, `_cooldown`, `_cursor`, `_installed` |
| an actor's aim | `aim_origin_of`, `aim_of` | `_aim_origin`, `_aim_dir`, `_aim_seen` |
| the body a seat's HUD is about | `shown_of_seat` | the actor table's view (`ActorsView`) |
| the staff animations | `poses` (a `StaffPoses`: `look_row`, `look_rows`, `staff_hammer`...) | `poses()` |
| a spell by its tag | `profile`, `cards_of` | `_profiles` |

Attached (today, and the web for good) every answer is the runtime's as it is asked: the staffs' arrays, the spells by tag and the beams' and swings' columns are the runtime's own (shared, nothing copied; the beams' and the swings' are taken again at each ask, since a row laid out wider is a new array), the three typed views are filled as a frame asks, as they were, and `poses` is the runtime's. A cast made outside a tick shows at once. Detached (`detach_view`, for the tick's thread, T4-11) every array is the view's own, `poses` is a second `StaffPoses` (`StaffPosesSeen`: the same code on a copy of the state, with the clock and the aims as they were) and all of it is filled by `hand_views` alone: the Tick calls it at each tick's end (`SimArea.hands_views`), and the runtime in `clear`, `begin_run` and `rebuild_derived` (`_link_jobs`, which also links an attached view to arrays set anew). A copy is `clear` and `append_array` into the view's own array; a spell, a compiled staff and an animation's keys are shared (they never change once compiled); the spells by tag are copied only after a build was begun or erased (`_profile_edits`).

Not in the view, and asked of the runtime: what never changes once the game has started (`component_*`, `look_of`, `look_shaders`, `still_mote_cards`, `compile_staff`, `staff_view`, `cast_tree`; every carrier card's look is read as the runtime starts, `register_bodies`, into `_looks`, which a launch reads in a step, so `look_of` never adds to it: a card the start did not read, which only a test's stand-in has, is kept in the asker's own `_late_looks`, perf plan T4-11g), and the moments (`ViewLater.hear_at`, read in the tick's steps as an event is sent). A telegraph lane's questions of its caster's body are the view's too (perf plan T4-10g): `carrier_pass` (a dash's width) and `carrier_landing` (a leap's ring: the body's anchor, its aim and the room's walls, then its move's goal). Attached they are the runtime's answers as asked; detached the runtime works them out at its hand-over for the casts it knows are winding up (a row a staff winding a cast with a pass or a landing, `SpellsView._wound`, both asked at once, `carrier_wound`; never a list the frame wrote) and the moves' goals are copied for a leap that has left, so a lane's `is_winding` and its landing are of one hand-over. What the lane asks of the spell alone is the view's as well (`carrier_reach`, `carrier_radius`, `carrier_lane`, `carrier_pass_length`, perf plan T4-10f, and `carrier_lands_on_target`, true for a move whose landing only its leaving picks, a homing leap, whose ring marks no landing while it winds up: each its carrier's answer about the compiled spell, which never changes). `tests/core/test_view_reads_spells.gd` holds the frame to it: a question asked of the runtime itself is an error but for the moments it names by function and count (tests/support/view_reads.gd, "The rule"); `tests/core/test_spells_view.gd` checks the view against the runtime, attached and detached.

## The room grid's view

`RoomGrid.view` (`RoomGridView`, core/projectiles/room_grid_view.gd; perf plan T4-10f) is how a view reads the grid's live answers, the three things a tick's steps change that the drawn frame asks: `is_sealed(place)`, `is_awake(place)`, `is_shut_mouth(point)`. Feel asks `grid.view`, never the grid, for these. Attached (today, and the web for good) the seals and the sleep are the grid's own arrays and a shut mouth is asked of the grid: nothing is copied. Detached (`RoomGrid.detach_view`, for a tick on a thread of its own, T4-11; nothing in the game detaches yet) it holds a copy filled by `RoomGrid.hand_view`, which the manager calls at each tick's end (`ProjectileManager.hand_views`, its `SimArea.hands_views` call, with the hit rows) and the grid itself where its places or walls are laid anew (`clear_places`, `clear_walls`): a byte a place twice and the shut mouths' cells. The wall grid is never copied (megabytes in a biome): the grid keeps the few cells that are a shut mouth beside it (`_shut_cells`, DERIVED). A wall cell's room and mouth marks have one writer, `RoomGrid._change_marks` (a run of cells one after another: the marks given, the marks taken, and which cells by the marks they have), with `_drop_marks` for all of them at once; it keeps `_shut_cells`, so `add_wall`, `add_mouth`, `shut_mouth`, `cut`, `wall_outside` and `clear_walls` all go through it and a new layer's writer cannot miss the rule. A wall's run (`add_wall`, `wall_outside`: the room's mark added, nothing asked of the cell) is written eight cells a step (`ROOM_EIGHT`, `MOUTH_EIGHT`), the mouths among the eight cell by cell first (a shut mouth can come of those alone), so laying a room's walls costs less than it did with a writer a layer. The solid shots' counts in a cell's low bits are written beside it (`lay_solid`, `mark_cells`, `relay_solid`, a restore) and never change a mark. `tests/core/test_room_grid_view.gd` compares the kept cells with the wall grid cell by cell through every writer, and reads the grid's script for a write of a mark or of the kept cells anywhere else. `hand_view` also works out the places' squares where they are due (`whole_places`), so the frame that asks first writes nothing.

Asked of the grid still: the places (`places`, `place_rect`, `place_at`, `whole_places` and their kin: laid as a biome is built, fixed in a fight) and the wall grid (`cell_at`, `is_mouth`, `is_hole`, `wall_image`: laid once a room, but the solid shots' counts are written in the same bytes each tick). The places may stay direct reads on one rule: places are laid only when no frame draws (perf plan, "For T4-11": the biome's laying is a hand-over point). The wall grid is megabytes and is not copied a tick (decided 2026-12-02): a view reads it once as its room is set up, after the walls are laid (the mouths found, a place's floor on the map, the floor marks' walls); the one read each frame left is `void_edges.gd`'s `cell_at` (perf plan T4-10g, list (d)). `tests/core/test_view_reads_sim.gd` is the guard: **the frame asks the views**, and a direct read of the grid, of Combat or of the manager in the frame's code is an error with its file, its line and the view to ask, unless it is a named allowance (a moment, a set-up read, the places, the list (d): by category, file, function and exact count; tests/support/view_reads.gd, "The rule"). The frame writes the manager nowhere and names no other area of the simulation.

## The projectile manager

Rows in packed arrays, stepped by the Tick (`step`). `spawn`, `add_target`, `ray`, `sweep`, `strike`, `threat`, `nearest_target`, `targets_in`, `set_cap`. Events (`projectile_hit`, `projectile_expired`, `shot_ended`, ...) name the shot's slot last. The manager's own two signals the steps send, `shot_ended` and `wall_met`, are no Node's (perf plan T4-11: the engine refuses a Node's signal from the tick's thread): its inner `Signals` (a RefCounted the manager makes and frees with itself) declares them and the manager hands each by a property of its name, so `manager.shot_ended.connect(...)` and `.emit(...)` read as ever; connect by that property, never by name on the manager. `still_shots_drawn` and `batches_grown` are the frame's and stay the Node's. Every hit it sends on a body is a row of its hit table (`hit_table`, `HitTable`: the hits since its step began, in the order sent; perf plan H1): `projectile_hit` goes out from the row, then the table's applier (Combat's `apply_hit_row`) applies it, after every listener. The table also holds what the hits looked like, for the drawing (perf plan H2): impacts on no body (a shot's end on a wall, a ray's wall spark), and Combat's damage, deaths, reactions and arcs (`write_damage`, `write_death`, `write_reaction`, `write_arc`), each a row written just before its events, named `told` while they are sent, with what its look needs from its body (instance id, actor id, own colour). The drawing reads a table of its own (perf plan T4-10b): `hit_table` is the tick's, forgotten as each step begins, and its rows are handed to the view's table (`hit_view`, `HitTable.hand`) at the tick's end (`hand_hits`, `SimArea.hands_views`), after the rows of earlier ticks not yet read. Feel holds the view's table (`hold`), reads it once a drawn frame and forgets its rows (`read_done`); with no reader nothing is handed over, and at most `MOST_HELD` rows wait for a frame that never comes. A row has the same number in both tables (`number_of`). A hand-over to a view with no rows waiting swaps the tables' columns; otherwise it copies row by row. The hit-work budget is work units, never time. Tests: `tests/core/test_projectiles_kit.gd`, `test_hit_budget.gd`, `test_draw_regions.gd`, `test_body_walk.gd`.

**What a step leaves for the frame, and the frame for a step** (perf plan T4-11g; `tests/core/test_shot_shared.gd`). A step writes nothing the drawing draws by but through the view, and the frame nothing a step reads:

- *Handed over at the close* (perf plan T4-11h, R3: core/sim/README.md "The hand-over"): the hit rows (`hand_hits`; a tick's start in a Tick's steps hands none, `HitTable.begin_tick(false)`, and the view's table is bounded as rows are handed), the grid's live answers, and a detached view of the shots (`ShotView.copy_from`, after the batches' catch-up, whose bodies' meshes and count it takes; or `ShotView.cleared` where `clear` ran in the steps, `_view_cleared`). The copy takes a shot's slots only as far as a shot was ever written (`_slots_used`, raised with `_high` and lowered only by a run's fresh arrays; the cap after a restore; perf plan T4-11i2): past it the manager's arrays hold their zeros, which the view's answers give, and no drawing reads past `_high`. The steps' draw rows go over by whole arrays (`ShotDrawLog.take_from`: swapped while the view's log is empty).
- *Taken at the close* (`hand_views`, the main thread's, the tick parked): the rows the steps told the drawing, past `ShotDrawLog.MOST_HELD` (a headless run, a storm of ticks in one frame), so no tick's step does the drawing's work; a step by hand with no Tick (a test, a benchmark) still takes them itself. And the drawing's side of a card body numbered in the steps (`_catch_up_batches`): `register_body` in a step only numbers (`_body_shaders`, `_body_meshes`, `_batch_total`: what a shot's `_body` means), and `set_body_shape` and `set_body_ground` asked there are kept (`_body_asks`); the close gives the drawing's arrays room for the new batches (`ProjectileBatches.fit_drawing`: `_rooms`, `_batch_counts`, `_draw_out`, `_buffers`, `_mirrors`), puts the looks in place, hands the shader to the warm-up, sends `batches_grown` and makes the batch nodes. Outside the steps all of it is done at once, as before; a frame that shares the manager's arrays (attached) catches up at its start where no close came, and a frame drawn from a detached view never does.
- *The frame's own:* `tail_births_on`, `tail_births_cap` and `tail_thin_most` (no step reads one, since no step takes the rows: nothing is told at the open), and the rows a frame keeps for the light (`light_rows`: the batches' buffers, which only the frame's drawing writes and no step resizes).
- *Told between ticks only:* `native_threads` (the kernel's one number both a step's loops and the drawing's read: tests and benchmarks set it, no menu does; a setting that did would be applied at a tick's open).
- *Made before play:* the native module's pool of threads (`core/projectiles/native_pool.gd`, as the first manager takes its kernel: the pool is made at its first wide loop with no lock, so the main thread makes it before a step and a frame could each be first).

Its code is split by job; its state is not. `projectile_manager.gd` holds every member (the state, DERIVED, REFS, VIEW, in their order), every constant the native kernels check, the public API (a moved function keeps a one-line wrapper there, so no caller changes), the lifecycle (`set_cap`, `clear`, `begin_run`, `rebuild_derived`), `step`, and a shot's end and its events (`_kill`, `_expire`, `_send_hit`). Each job is a script of its own, an `Object` the manager makes and frees (`_job_<name>`, DERIVED):

| Job | Script | What |
|---|---|---|
| rows | `projectile_rows.gd` | a shot's row written at spawn, the batch spawn, the cap's drop |
| targets | `projectile_targets.gd` | registered bodies, their grid, `nearest_target`, `targets_near` (round a point in the native kernel: a zap's look), `targets_in` |
| moves | `projectile_moves.gd` | the common and trail passes, behaviour lists and passes, orbits, homing |
| hits | `projectile_hits.gd` | the hit pass, the hit test, the targets a shot remembers, the merged hits (sent as rows of the hit table) |
| walls | `projectile_walls.gd` | wall bodies, solid shots, what a shot does at a wall |
| guards | `projectile_guards.gd` | deflect, block, shots in a wedge, `threat`, shields |
| places | `projectile_places.gd` | portal gates, fields, wells (`open_well`, `move_well`, `close_well`; the well pass `_pass_wells`, natively `ShotKernel.well_pass`, run by `step` after the hits while a well is open: it bends flying shots toward each well in reach and lists those a core ate, `wells_eaten`, which their opener ends with `swallow`), `shot_places`, `pass_shot` |
| rays | `projectile_rays.gd` | `ray`, `sweep`, `strike`, a beam's path, and many beams' rays between their hits walked in one call (`ray_walks`, natively `ShotKernel.ray_walks`) |
| batches | `projectile_batches.gd` | the card bodies numbered and their looks, the heads' mesh |
| batch nodes | `projectile_batch_nodes.gd` | the batches' nodes, made, ordered and styled by the view alone (`VIEW_ONLY`): the steps say they are due (`_batch_nodes_changed`), and they are brought up to date at once outside the tick's steps, else at the drawing's start (perf plan change 4, T4-5) |
| draw | `projectile_draw.gd` | `update_draw`, motes and tails, the row codes. Its per-slot state (where a shot's tail has got to, how it was drawn last) is the drawing's alone: the steps tell it what happened as rows of `ShotDrawLog` (`draw_log`: a shot born, jumped, ended in flight, restyled), which it takes in order at its frame's start (`take_log`; perf plan T4-10a), and the tick's close past the log's most (`hand_views`, T4-11g). A step never writes `_tail_*` or `_drawn_*`. It reads the shots through the manager's `ShotView` (`shot_view`, `shot_view.gd`), never in the manager: the view's arrays are the manager's own while attached (nothing copied; its numbers told at the draw's start), copies filled by `shot_view.copy_from(manager)` once detached (`detach_shot_view`, the manager's `detach_views` with the grid's: `Tick.detach_views`, core/sim/README.md "The views detached"), at the close's `hand_views` after the batches' catch-up and before the log's bound (perf plan T4-11h), and the native draw is handed the view. No function of this job is a step's: `_end_tail` and the tail groups' joins are the manager's. The frame's switches of the drawing are the view's too (`ShotView.spark_motes`, `light_rows_wanted`, `texture`, `watch_body`: below). |

**`ShotView` is also what Feel asks of the shots** (perf plan T4-10f), never the manager, in three parts beside the drawing's arrays:

- *Single shots,* each answered as the manager answers it, by the manager's name for it: `guarded_count`, `guarded_slot`, `is_alive`, `get_shield_of`, `get_seq_of`, `get_tag_of`, `get_actor_of`, `get_position_of`, `get_radius_of`, `get_solid_half_of`, `get_look_of`, `get_core_of`, a caster's anchor (`get_anchor`) and the room's bounds (`bounds`). Attached, the arrays are the manager's own and the two numbers (the guarded shots' count, the bounds) are read through from the manager, since `publish` is the drawing's call and Feel's readers step without it; detached, the last copy's (`_shield`, `_actor`, `_anchors`, the shield's run of the guarded lists, the bounds). A slot is checked against the arrays' own length.
- *This machine's switches of the drawing,* which are the view's own members, set by the frame, read by the frame's drawing and by no step, never copied and never a command: `spark_motes` (the drawing hands its sparks and tails out as births), `light_rows_wanted` (it keeps each batch's rows for the spell light), `texture` (the hat-ramp batches' art, handed to the batch nodes as it is set) and `watch_body(body, on)` (a still body's shots handed out each frame, `still_shots_drawn`; `body_watched`). A card body is looked up among the bodies the view knows (`body_of(shader, mesh)`: `_body_shaders` and `_body_meshes`, copied detached), so a body numbered since the last copy is found once the view holds it; who watches bodies asks `batch_count()` each frame for batches grown instead of hearing `batches_grown` (sent as the drawing is fitted to a new body: at once outside the steps, at the close for one numbered in them).
- *What the last drawing made,* read by the frame that drew it: `spark_births` and `spark_birth_count()`, `tail_rows()` (the rows the tails laid as motes may take), `batch_count()` and `batch_mesh(batch)` (as the view counts the batches), `light_count(batch)` and `light_rows(batch)`. The numbers and rows themselves stay the manager's `VIEW` members, written by the frame's drawing alone.

Still asked of the manager by the frame, each a named allowance of `tests/core/test_view_reads_sim.gd`: the moments (a handler's read as its event is sent: the hit being told, `sim_time`, a moment's anchor) and nothing else: Feel hands no hit rows over itself (`Feel._read_hit_rows` reads the view's table as the Tick's hand-over left it), so rows written outside a tick show once their writer hands them over as a tick's end does (`hand_views`; a test's), or at the next tick's start.

A job reads the manager's arrays through members of its own of the same names, aliases of the manager's (`link`: a packed array shared, never a copy), so its code reads as the manager's did and loops as fast; scalars and calls go through `pm`. The draw job alone takes the simulation's arrays and numbers from the manager's `ShotView` (`view`), which is those same arrays until it is detached. The manager links its jobs again whenever its arrays may have been replaced (`_link_jobs`: after a snapshot's restore and a run's renew); its own code only ever resizes them. A member something outside the manager replaces whole (`step_profile`, the benchmarks') is never aliased: `pm.step_profile`.

### How to add a shot behaviour

(1) Its numbers per slot: a packed array in `projectile_manager.gd`, sized in `set_cap`, reset in `ProjectileRows._write_row`, and named in `ProjectileMoves`' members and DERIVED where its pass reads it; (2) `set_<name>(slot, ...)` in the manager calls `_job_moves._join(slot, B_<NAME>)` (`_leave` to switch off); (3) `B_<NAME>` in the order (renumber, raise `BEHAVIOURS`, and `AFTER_HITS` if before the hits), its pass at that index of `BEHAVIOUR_PASSES`, a line in the order comment; (4) `_pass_<name>(list, first, count, delta)` in `projectile_moves.gd`, copied from `_pass_spiral` or `_pass_homing`: never sends an event, ends a shot (mark `S_EXPIRE`/`S_GONE`) or changes a list; calls `_wait(slot, B_<NAME>)` before reading what a hit handler may change. Add a test like `_test_spiral_weaves_round_its_line` and the setter's call in `Spells._apply_travel`.

## The shot shaders

- One shader per kind of thing drawn, each with its own batch or node; no mode switches between unrelated looks.
- Shared code is in includes (`shot_palette`, `shot_look`, `shot_head`, ... `.gdshaderinc`) that card shaders start from.
- A card's own look is `CarrierCard.look_shader` in its folder (copy `carriers/bolt/bolt.gdshader`); areas get it through `Spells.look_of`, never by reading the card.
- No per-pixel loop over anything that grows; a pixel loops only over a small fixed number. Keep fragment stages small and branch-light; per-instance work in `vertex()`.
- Both renderers: every shader compiles and draws the same on Mobile and Compatibility: at most 32 varyings (pack small ones in a vector), no `return` from inside a loop in the fragment stage. `tests/smoke/renderer_shaders.gd` checks.
- Every shader is compiled before the first room: list a shot shader in `projectiles/shader_warmup.gd`, or call `ShaderWarmup.want(shader, how)` where an area first uses it. `tests/core/test_shader_warmup.gd` fails for any left out.
- To add a draw kind: a `.gdshader` in `projectiles/` including the palette, warmed, with its own batch or node.
- A shader change that grows a stage is checked on a real Windows GPU.

## Batches are never culled

Every 2D MultiMesh is made by `Batches.multimesh()` (box `Batches.WORLD`), never `MultiMesh.new()`. A batch may set its own box only if it can never be stale (`Batches.box_of`), never one worked out from where its instances are now. `tests/core/test_batches.gd` fails otherwise and for a scene MultiMesh with no `custom_aabb`.

## The render thread

Desktop builds draw on a separate render thread (`tests/core/test_render_thread.gd`). So: a picture the game keeps writing goes through `TextureUpload.hand(image)`, never `ImageTexture.update`/`set_image` (`tests/core/test_texture_upload.gd`); RenderingServer calls only from the main thread; no `get_image()` or viewport read back during play; every font size and outline the HUD or Feel draws is in `GlyphWarmup`'s list (`tests/core/test_glyph_warmup.gd`).

## The game's font

Every text but the boss names' title type is drawn in one original pixel font at art-pixel detail (two art pixels a layout pixel), `PixelFont` (`display/pixel_font.gd`): a bitmap FontFile made at boot from the glyph sheet `art/ui/fonts/text.png` and its metrics `text.json` (drawn by `tools/font_art.py`), with a cache for every size from `FIRST_SIZE` to `LAST_SIZE` and outline up to `MAX_OUTLINE`, and made every theme's default by `Display` as it enters the tree. A size is drawn by the largest face at or under it (only a size past twice the last face by a face scaled); its line (ascent, descent) is the old default font's, so layouts are unchanged; advances are whole layout pixels. An outline of any size is the glyph's one-art-pixel outline, from `HEAVY` (3) up with a pixel's hard shadow down-right. Nothing is rasterized in play, so nothing races the render thread. A size or outline outside the lists draws nothing, and `GlyphWarmup.drawn_since_warm` names it; a character the font lacks draws nothing either (no system font), so a new one goes in `tools/font_art.py` and `GlyphWarmup.EXTRA`. Glyphs are placed on half layout pixels (art pixels), so text must be drawn on a canvas at the picture's scale: text drawn into a texture of its own must draw it `ArtDetail.DETAIL` times (the damage numbers' sheet, `gameplay/feel/number_glyphs.gd`), or half its art pixels are lost. `tests/core/test_pixel_font.gd`.

## Compute effects

`GpuCompute` (`base/gpu_compute.gd`) alone says whether an effect may run as a compute shader (`available()`), reaches the device (`device()`, render thread only) and compiles (`compile`). A `.glsl` lives in `core/` or `gameplay/feel/`, is loaded with a literal `load()` only behind `available()`, never preloaded, compiled when the effect is made, never in play. It keeps its CPU path as the reference and fallback.

## Allowed files

Claude only. Typed GDScript, `.gdshader`, `.gdshaderinc`, `.glsl` (compute, drawing only), with their `.uid`; no banned APIs; file access only in `user://`. Tests go in `tests/core/`.

## Example to copy

None: follow the service you change and its tests.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
```

## Review questions

Is it needed by more than one area, does it keep the dependency direction, and does it stay inside the performance budgets?

History and reasons: [docs/history/core-README.md](../docs/history/core-README.md).
