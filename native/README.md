# Native

## Purpose

Spellmerge's own C++, loaded by Godot as a GDExtension: faster versions of hot loops the game already has in GDScript. Where the module is not built, the GDScript it stands for runs.

| Class | What it runs | GDScript it stands for |
|---|---|---|
| `ShotKernel` (`src/shot_kernel.cpp`) | the projectile step's passes, the hit pass's eventless shots, draw batches, `nearest_target`, `targets_near` round a point (`src/targets_near.cpp`: a zap's look, the owner's report of 2026-11-28; `tests/core/test_targets_near.gd`), `refresh_targets` (`src/targets_refresh.cpp`: the targets' grid filled at every step, a target that is no body of the table handed back to the GDScript; the run's frame, 2026-12-14; `tests/core/test_targets_refresh.gd`), `trail_pass`, `field_pass`, `well_pass` (a black hole's wells bend and eat shots, docs/milestones/black-hole-carrier.md H4), `shot_places`, `region_counts`/`region_rows`, `ray_walks` (beams' rays between their hits, #972, ending at a black hole's core, H5), the sparks shots give off (`give_off_sparks`, `src/spark_roll.cpp`: the manager's dice, PCG32 as the engine rolls it) | `core/projectiles/projectile_manager.gd` (and `draw_regions.gd`, `projectile_rays.gd`, `projectile_draw.gd`) |
| `MoteKernel` (`src/mote_kernel.cpp`; Feel's other loops in `src/feel_loops.cpp`) | the motes' trail births, settling marks, `region_rows`; the flashes' rows (`find_special`, `write_rows`), the world's stirs (`stir_step`), a room's mist parting (`part_work`) | `gameplay/feel/mote.gd` (`give_off`, `burst`), `gameplay/feel/mote_regions.gd`; `gameplay/feel/feel_flashes.gd` (`_find_special`, `_write_rows`), `gameplay/feel/stirs.gd` (`_read`, `_ease`), `gameplay/feel/mist_parting.gd` (`work`) |
| `LightKernel` (`src/light_grid.cpp`) | grid lighting: `light_grid_rows`, `light_grid_bake`, `light_grid_clear` (the last two on its `threads`, spans of cells), checked by `check_light_grid` | `gameplay/feel/light_grid.gd` |
| `GroundKernel` (`src/ground_kernel.cpp`) | a room's ground drawn from `GroundShape.spec` (`draw`); the ground cover's cells walked by the bodies near it (`cover_walk`, `src/cover_walk.cpp`: the cells' times written through the engine's `Image.get_pixel` and `set_pixel`, view only; the run's frame, 2026-12-14) | `gameplay/feel/ground/ground_drawing.gd` (twin of `tools/ground_shape.py`); `gameplay/feel/cover.gd` (`Cover.gd_walk_bodies`) |
| `BodyKernel` (`src/body_kernel.cpp`) | a body's slide, `walk`, `walk_place` (the walk and the place it ends in, `Actor.move`'s), `wall_hit`/`way_hit` (`src/grid_ray.h`), `places`, `wake_bodies` (the room life's second pass, `src/room_wake.cpp`: the places woken by the bodies that act in them and whether one may rest, each body read through its node's members; a body whose place GDScript finds handed back, and called only while `TreeLater.settled()`; the run's frame, 2026-12-14), `way_search` (an enemy's way-finding A*, `src/way_search.cpp`: the room grid's walk layer read in place, AIWays' scratch written in place; the owner, 2026-12-10), the room grid's layers' writers (`relay_marks`, `relay_rect`, `relay_rects`, `relay_middles`, `relay_drop`, `src/grid_relay.cpp`: a laying's relay, open-world OW10c; the grid's arrays and window read and written in place, its shut mouths' dictionary kept in the same order; a window or box past the grid refused; its scratch is the kernel's, called only from the thread that lays the grid) | `core/projectiles/wall_slide.gd` (`WallSlide.gd_slide`), `core/projectiles/room_grid.gd` (`RoomGrid.gd_walk_body`, `gd_walk_place`; `_marks_box`, `gd_lay_one`, `gd_middle_runs`, `_drop_marks`' window), `gameplay/flow/room_life.gd` (`RoomLife.gd_find_places`, `_wake_one`), `gameplay/ai/ways.gd` (`AIWays._search`, `_lay_path`) |
| `DMathKernel` (`src/dmath_kernel.cpp`, `src/dmath.h`) | deterministic maths | `core/sim/dmath.gd` (`DMath`) |

**The GDScript stays** as the reference, the fallback and the readable spec. Every exported build has the module; an export without it logs an error (`core/native/native.gd`).

**What stays GDScript** on purpose: anything that sends an event or calls gameplay (hit handlers, the move, stuck and shield passes, Combat's reads) and node work (looks, sprites, shader parameters). Profile first: `tests/benchmark/`, `stress.gd`.

This folder is Claude's and the owner's only (the owner's decision of 2026-11-02; `ci/smbot/rules.py`). Contributors can't add native code.

## Contract

This is how the kernels of today are written, and what keeps them right. Since the owner's decision of 2026-12-02 ("What the module may do" below) none of it is a limit: a kernel that calls a script, sends an event or touches a node where that is faster or a better design may, and then says here what it does and how the game stays the same.

- **Same results, to the bit.** Every kernel method does exactly what its GDScript does on the same arrays: same branches, same float rounding (GDScript `float` is double; `Vector2` and `PackedFloat32Array` single; `src/packed.h` has GDScript's helpers). Engine behaviour is called, not copied (`hash`, `wrapf`, `move_toward`, `RandomNumberGenerator`). A member the side-by-side compare leaves out is DERIVED or VIEW, never state (reviewed exceptions: `STATE_NOT_READ_BY_TYPE`).
- **The object's arrays, in place, for one call.** A kernel takes the object and reads its packed arrays with `get` (held objects through their own field table: `GRID_FIELDS`, `BATCH_FIELDS`, checked by `check_fields`). It writes through the shared buffers and keeps no reference once it returns. The object sizes every array before a call; a kernel never grows one. No object keeps a copy of an array another holds for a kernel. A buffer handed to the renderer is written with `ptrw`. Between calls a kernel keeps only numbers it worked out, never an array of the object's.
- **Hand back what needs GDScript.** Anything that sends an event stays in GDScript. The native hit pass hands back each shot that needs GDScript, in turn, so events go out in the same order; if it fails (logged) the manager finishes in GDScript. A dry run declines, writing nothing but its scratch, any shot GDScript must take (`HitPass::merge_hits`, `can_open`, `open_entry`); a shot whose hits wait only for Combat's answers (an ask is an event) is handed back for those alone (`YIELD_ASK`: the hit batch's `ask_target`), and the kernel takes up its hits when GDScript has asked. A shot that meets a wall is handed back for its events alone (`YIELD_WALL`, perf plan T4-11, 2026-12-02): the kernel cuts it short at the wall and searches its path that far, whatever the budget, as `_hit_slot` does, and GDScript hits what it found and ends or bounces the shot (`ProjectileHits._hit_walled`; `tests/core/test_native_kernel.gd`, the shots at a wall).
- **Constants and members are checked when a kernel is switched on.** `CONSTANTS` in `src/shot_kernel.cpp` is compared with `native_constants` by `check`; members read are declared once with types (`MANAGER_FIELDS`, `GRID_FIELDS`, `BATCH_FIELDS`, `REGION_FIELDS`, `MOTE_FIELDS`, `MOTE_REGION_FIELDS`, `check_regions`) and checked by `check_fields`. A mismatch is an error and the GDScript runs: change the kernel with the member or constant.
- **Bodies read by a kernel** (`BodyKernel.places`, `looks_due`, `wake_bodies`): a kernel may read a body through its node by the actor table's instance ids (`ObjectDB::get_instance`, typed `Node2D` calls, `get` of a member by name, and of a member of the object a member holds: `wake_bodies` reads its controllers' `seat` and `team`) and set a plain member by name (`room`; the looks' waiting time `_look_time`, view only, perf plan F4), on the calling thread only, in id order; never a call of a script's method, never on a span (the owner's decision of 2026-11-22, AGENTS.md hard rule 4). Since the owner's decision of 2026-12-02 a kernel may do more with the engine than this where it serves performance or a better design ("What the module may do" below); these two are how the kernels of today are written.
- **Looks set by a kernel** (the owner's decision of 2026-11-28): the profile also holds `CanvasItem`, `Sprite2D` and `Image`. A kernel may set the drawn look of view-only nodes it is handed by instance id, through typed setters only (a `Node2D`'s `position` and `scale`, a `CanvasItem`'s `modulate` and `visible`, a `Sprite2D`'s `offset`, `frame` and `frame_coords`), and fill an `Image`'s bytes, never load or save one (`_NATIVE_BANNED`); on the calling thread only, never on a span, never a node that is simulation state. The GDScript that set them stays as the reference and the fallback, with a test that compares the nodes it sets.
- **No script runs while a kernel holds the arrays.** Kernels call engine methods only.
- **One loader.** `core/native/native.gd` is the only GDScript that asks whether the module is loaded and makes its classes, by literal name (`NATIVE_FILE` in the rules).
- **What it builds is committed** (hard rule 2, the owner's decision of 2026-11-29). `ci/build/native.sh linux web windows` builds into `native/bin/`, writes `native/spellmerge.gdextension` and the sources' stamp `native/bin/sources.sha256` (`ci/build/native_stamp.sh`); whoever changes `src/`, `SConstruct`, `build_profile.json` or the pinned tools commits all of it. CI uses the committed libraries (`ci/build/build.sh`, `setup_native`; `NATIVE_BUILD=1` builds them first) and fails when the stamp is not the sources'. Only the module's own libraries, only in `native/bin/`, at most 8 MB each, and only in Claude's and the owner's PRs (`smbot.rules`, `is_native_lib`); SCons' object files stay ignored.

Tests, side by side, byte for byte: `tests/core/test_native_kernel.gd` (one thread and four), `tests/gameplay/feel/test_native_motes.gd`, `tests/gameplay/feel/test_native_feel.gd` (and `GroundKernel.cover_walk`), `tests/core/test_wall_slide.gd`, `tests/core/test_grid_rays.gd`, `tests/core/test_ray_walks.gd`, `tests/core/test_body_walk.gd`, `tests/core/test_body_move.gd`, `tests/gameplay/ai/test_ai_ways_native.gd` (`BodyKernel.way_search`), `tests/core/test_native_relay.gd` (the relay's writers, and `tests/gameplay/flow/test_relay_window.gd` on the real game), `tests/gameplay/actor/test_looks_kernel.gd` (`BodyKernel.looks_due`) and `tests/core/test_staff_poses.gd` (`BodyKernel.pose_looks`, the looks' staff animations; perf plan F4), `tests/gameplay/feel/test_light_grid.gd` (its bake and clear on one thread and four too), `tests/gameplay/feel/test_ground_drawing.gd`, `tests/gameplay/flow/test_room_life.gd` (`places` and `wake_bodies`), `tests/core/test_draw_regions.gd`, `tests/core/test_spark_roll.gd`, `tests/core/test_draw_threads.gd` and `tests/core/test_step_threads.gd` (the drawing and the step past their one-thread thresholds, four threads and one), `tests/gameplay/feel/test_mote_regions.gd`, `tests/core/test_dmath.gd`; the recording `test_projectiles_step_exact.gd`; `test_determinism.gd`.

## Threads (shot scale H5)

Threads never change a result: the bits are the same on one thread or sixteen.

- **One place knows threads.** `src/jobs.h` (`jobs::for_spans`: fixed-size spans on up to `width` threads, the caller's among them). `src/jobs.cpp` is the pool (the module's own `std::thread`s). A kernel's loops use it and know nothing of threads; the pool knows nothing of shots. Another file may make a thread of its own where a pool of spans does not fit (the owner's decision of 2026-12-02), and then says here what it shares and how.
- **What a span may do.** A span writes only its own slots or row. What spans share is combined after, in span order, on the calling thread. A span calls no engine API but pure functions (`wrapf`): no Variant of an array or Object, no printing, no `ERR_` macro, no nested loop of its own.
- **The hit pass stays on one thread.**
- **Where else.** Any kernel's loop may run on `jobs::for_spans` where measured faster.
- **A loop wakes the workers only past its kernel's threshold** (`jobs::width_from`; below it the loop runs on the calling thread and no worker wakes): a worker's wake-up costs tens of microseconds, more than a cheap loop's whole share of it. Each kernel measures its own (`tests/benchmark/shot_scale.gd`'s storm, `--threads=1` against the default). The drawing (`count_draw`, `draw_shots`) from 32,768 slots (`DRAW_THREADS_FROM` in `src/shot_kernel.cpp`: `update_draw` 0.95 ms alone against 1.18 threaded at 24,000, 2.68 against 1.88 at 50,000); the step's common pass and a behaviour's members from 65,536 (`STEP_THREADS_FROM`: 0.008 ms alone against 0.030 at 1,000 shots, 0.087 against 0.103 at 24,000, even between 50,000 and 100,000), so a game's shots step on one thread. Tested past both on four threads and one: `tests/core/test_draw_threads.gd`, `tests/core/test_step_threads.gd` (the performance pass, 2026-11-28, four cores).
- **Feel's threads are the engine's** (on the desktop and the threaded web). `gameplay/feel/feel_jobs.gd` runs `LightKernel.light_grid_rows` a view a thread (`first_view`, `views`) with `WorkerThreadPool`; the kernel starts no thread for it and keeps nothing between calls but its `threads`; `check_light_grid` runs on the main thread first. The bake and the clear run on the main thread, once every view's fill is done, on the module's own threads (`jobs::for_spans`, spans of cells, from 16,384 cells; perf plan L1).
- **How many.** `ShotKernel.threads` (the manager's `native_threads`; 0 = cores less one, at most 16: `jobs::WIDTH_LIMIT`); at most 4 on the web, which is threaded only (`WEB_MAX_WIDTH`; the owner's decision of 2026-11-28: no single-threaded web build), whatever is asked, as a browser's threads are workers made before the game starts and one asked for past them would never start while the main thread waits for it: the Web preset's `threads/emscripten_pool_size` holds the engine's `threads/godot_pool_size`, its own few and the module's 3 (`tests/smoke/test_export_presets.gd`). 1 in a library built `threads=no` (none is shipped). A machine setting, never a run's.
- **Platforms.** Linux `-pthread`; Windows links MinGW's thread runtime statically (`native.sh` checks: no `libwinpthread` import).

## The same on every platform (online-ready N7)

What a kernel computes for the simulation uses `src/dmath.h` for every C-library function (sin, cos, tan, atan2, exp, log, pow, `from_angle`, `rotated`, `angle`, `angle_to`), never `std::sin` or the engine's `Vector2::rotated`. dmath.h uses only `+ - * /`, `sqrt`, `floor`, `fmod`. Everything is built with `-ffp-contract=off` and `-fno-fast-math`. GDScript the kernels mirror calls `DMath` where they call dmath.h (`tests/core/test_dmath.gd`). What only draws (`MoteKernel`, `GroundKernel`) may keep `std::` maths. A kernel may work a number out once where its GDScript works it out at every pixel (`GroundKernel`: a lattice's corners and each column's and row's fraction, a slab row's sums, a floor's slivers found as runs, a rock face's bottoms read row by row), or leave out a step that cannot change the result (a circle too far off along one axis), only when every number it hands back is the same; the twin tests compare the bytes (#972).

### The desktop builds optimised (the owner, 2026-11-22)

`-O3`; desktop libraries linked whole (`lto=full`, float flags passed to the link) for `x86-64-v2`; no AVX2 library. `ci/build/native.sh` refuses a desktop library holding any fused multiply-add or a call of `fma` (`no_fma`). `cpu=` is for measuring only.

## Building

```sh
ci/build/native.sh linux web windows     # the libraries and the .gdextension (build.sh runs it first)
```

- Pinned tools in `ci/build/godot.env` (godot-cpp, SCons's hash-checked wheel, Emscripten 4.0.20).
- Platforms: `linux.x86_64`, `web.wasm32` (`threads=yes`; the web is threaded only, the owner's decision of 2026-11-28), `windows.x86_64` (MinGW-w64; `native.sh` refuses a DLL that imports MinGW's runtime DLLs). macOS is not a target.
- Every build has the module; a platform that doesn't build fails the run. `SPELLMERGE_NATIVE=required` makes comparing tests fail if the module did not load. `NATIVE=0` is local only; CI refuses it. `native = false` on the manager (or `stress.gd -- --no-native`) runs the GDScript with the module loaded.

## Adding a kernel

1. Find the loop in a profile first (`tests/benchmark/`).
2. Write it in `src/` as a method of that object's kernel or a new class: add it to `register_types.cpp`, `NATIVE_CLASSES` in `ci/smbot/rules.py` and `core/native/native.gd`, and any engine class it calls to `build_profile.json`. Mirror the GDScript line by line, float types included.
3. Call it from GDScript where the loop was, keep the loop as the `else`, add its constants to `check`. Threads only for loops whose items write only their own, measured on one thread and several.
4. Cover it in the object's side-by-side test, every branch reached; prove the test fails when one rounding or branch in the C++ changes.

## Allowed files

`.cpp` and `.h` in `src/` and `build_profile.json` (Claude's), `SConstruct` (the owner's), this README, and what `ci/build/native.sh` builds from them: `bin/` and `spellmerge.gdextension`.

The profile `build_profile.json` (which engine classes godot-cpp generates) is Claude's too since 2026-12-02: a kernel that needs an engine class adds it there.

## What the module may do (the owner's decision of 2026-12-02)

"There should be no limit of what is allowed in native modules, if they contribute to performance and/or a better design." So the C++ may use any engine class, call engine and script methods (by name too), read and write nodes, send and connect signals, make threads, include any standard header, and use SIMD and assembly.

What stays is what AGENTS.md hard rule 4 bans in GDScript too, checked by `smbot.rules` (`check_native_source`):

- it starts no program and reads no environment (`system`, `exec*`, `spawn*`, `CreateProcess`, `getenv`; `OS`'s `execute`, `create_process`, `shell_open`, `kill`, `get_environment`);
- it reaches no network (sockets, the engine's `IP`, HTTP, TCP and TLS stream, packet, WebSocket, WebRTC, ENet and multiplayer classes; the browser's fetch and sockets on the web);
- it reads and writes no file (`fopen`, `fstream`, `filesystem`, `mmap`, `FileAccess`, `DirAccess`, `ResourceLoader`, the format loaders, an `Image`'s load and save, `load_resource_pack`, `change_scene_to_file`): a path cannot be checked in C++ as a literal `user://` path is in GDScript, so what the module needs of a file it is handed by GDScript;
- it loads no other code and makes or swaps none at runtime (`dlopen`, `LoadLibrary`, `set_script`, a class made by name through `ClassDBSingleton` or the raw interface, `GDScript`, `Expression`, the extension manager, JavaScript on the web: `EM_ASM`, `EM_JS`, `emscripten_run_script`).

The engine's methods among these are banned as a member call and as their name in a string, so those names are reserved (`execute`, `kill`, `set_script`, ...: `_NATIVE_ENGINE_REACH` in `ci/smbot/rules.py`): the module's own classes and signals do not use them. A free `connect(...)` with a name first is a signal's and allowed; the system's `connect(fd, ...)` is not.

The scan reads source text: it is best effort, never a sandbox. C++ reaches anything through a pointer, and a call by name through a string built at runtime. It catches the plain ways; the guard is who may write `native/` and the review of every PR.

Who writes it is unchanged: Claude's and the owner's PRs only, built from source by `ci/build/native.sh`, the libraries committed with their stamp.

The freedom is for performance and design, not from care. What keeps the game right still holds, as guidance: where a GDScript loop is the reference a kernel mirrors it to the bit and a test compares them; a span of `jobs::for_spans` writes only its own rows; what the simulation computes goes through `dmath.h`; a thread the module makes follows the tick's thread rules (core/sim/README.md, "The tick's thread").

History and reasons: [docs/history/native-README.md](../docs/history/native-README.md).
