# Performance plan: where a frame goes, and what would make the game 2x faster

**Status (2026-11-28): a research report, proposed.** Nothing here is built. The owner asked for far more than the few percent a targeted cut now gives (2026-11-28: "Improve performance! ... More c++ maybe? Or multimesh or any other tricks."). This file does three things:

- it measures the frame end to end on main at 7cecf8fe (#984 to #992 merged);
- it ranks the structural changes that would cut the frame most;
- it splits each change into PRs.

The decisions that are the owner's are at the end ("Open questions for the owner").

## The answer in short

- **In ordinary play the drawn frame is the cost, not the simulation.**
  - One player with no foe: the tick is 1.6 ms, and Feel (everything drawn or heard only) is 4.4 ms a frame. Whole biomes played by bots average 1.0 ms a tick.
  - In fights the tick catches up. In the 4-player benchmark fight the tick is 9.0 ms and Feel 8.9 ms.
  - In the stress crowds, natively on x86, the tick is 11.6 ms at the web's caps (100 foes, 1,000 shots) and 24.9 ms at the desktop's (200 foes, 6,000 shots). The real web build, in WASM, pays 18.5 ms for the first.
- **Once foes are awake, two things are most of the tick.**
  - The foes' bodies are half of it.
  - The GDScript part of the hit pass is the next largest: the work done for each hit after the C++ kernel has found it. The kernel itself is 0.7 of the 3.8 ms hit pass in the web stress, and 1.7 of 10.5 in the desktop stress.
- **Over budget, the frame grows by more than the tick does.**
  - Godot runs up to 3 ticks in one drawn frame to keep up with real time (`max_physics_steps_per_frame=3`), so a slow frame makes the next one slower.
  - In the 4-player fight, each ms cut from the tick saves about 2 ms of frame (the model is below).
- **What the changes would give (estimates, CPU ms of the simulation and the scripts a frame, before the renderer and the GPU):**
  - Feel's frame in C++ and on threads, the crowd's per-tick work in C++, and hits handled as one batch: about 1.7x in the 4-player fight.
  - The tick on a thread of its own beside the drawing (desktop only): about 3x.
  - These are ratios of ms, not of fps. The game is capped at 60 fps, and the renderer's and the GPU's share is unknown until the owner runs the benchmark.
  - The web gets the first three changes, but not the thread.
- **5x is not shown by these numbers.** It would need decisions about the game itself (how often foes think, how much each hit shows) and the GPU's numbers from the owner's PC, which no cloud machine can give.

## How this was measured

**This container.**

- 4 cloud vCPUs, Linux, Godot 4.7.2, with the native module built from main (`ci/build/build.sh --quick`, `ci/build/native.sh linux`).
- No GPU. A drawn run uses llvmpipe, Mesa's software rasteriser.
- No Vulkan, so `--rendering-method mobile` falls back to OpenGL.
- So every GPU time and every renderer CPU time from this machine is meaningless and is not used below. Only the draw-call and primitive counts are kept.

**The runs.**

- **Stress** (`tests/benchmark/stress.gd -- --only=web|desktop --profile [--no-native]`): headless, on the real clock, natively on x86, at the web's or the desktop's caps. The hot events' listeners were timed in separate runs (`--profile-signals`). Those runs' proxies add a cost of their own: their hit pass is 10 to 15% slower.
- **The shipped benchmark's scenarios** (`tests/benchmark/play_frames.gd -- --only="1p near,1p far,4p apart equal" --profile --census`, under `xvfb-run`): the scenarios `Spellmerge.exe -- --benchmark` plays. They run on the fixed clock, one tick a drawn frame, at the desktop settings with the effects at high.
- **Whole biomes** (`tests/benchmark/tick_hash.gd -- --players=1|4 --seed=11 --sturdy --profile-steps`): headless. This runner does not read `--no-native`.
- **The web build** (`ci/build/build.sh --web`, then `PYTHONPATH=ci python3 -m smbot.websmoke build/web --page-args=--stress`): the WASM export in headless Chromium, on one thread, drawn with SwiftShader. Its "render loop off" scenario is pure game logic.
- **Section timers** inside a body's step and the AI's think: a patch to `actor.gd`, `brain.gd` and `tick.gd`, never committed. They ran in the "4p apart equal" fight. The timers add to what they time: their parts sum to a little more than the whole (the think's parts are 1.66 ms against a measured think of 1.57). Read them as shares.

Every number is ms on this machine unless marked **(estimate)**. A player's desktop CPU is likely faster per core (see "What the cloud cannot tell").

## Where a frame goes now

### Ordinary play and the benchmark's scenarios (desktop settings, native on)

The fixed clock runs one tick a drawn frame. All on the main thread.

**The tick, ms a tick:**

| | 1p near (no foes) | 1p far (12 foes) | 4p apart equal (48 foes, 4 views) |
|---|---|---|---|
| **the tick** (`Tick.STEPS`) | **1.63** | **2.96** | **8.99** |
| bodies | 0.44 | 1.30 | 4.75 |
| Flow | 0.46 | 0.46 | 0.63 |
| Projectiles (hit pass; of it the kernel) | 0.23 (0.07; 0.01) | 0.45 (0.29; 0.04) | 1.64 (1.41; 0.08) |
| Spells | 0.13 | 0.27 | 0.98 |
| Cover, Combat, the rest | 0.38 | 0.48 | 0.99 |

**Feel's step, ms a frame (its parts sum to its total):**

| | 1p near | 1p far | 4p apart equal |
|---|---|---|---|
| **Feel** | **4.42** | **4.84** | **8.93** |
| camera and split | 0.37 | 0.38 | 2.05 |
| spectacle (motes, stirs, mist) | 1.65 | 1.69 | 3.20 |
| cover | 1.41 | 1.59 | 1.81 |
| rooms and sound | 0.55 | 0.54 | 0.65 |
| markers, flashes, beams, carriers, statuses, labels | 0.44 | 0.64 | 1.21 |

**The other scripts a frame, and what is drawn:**

| | 1p near | 1p far | 4p apart equal |
|---|---|---|---|
| bodies' looks (`Tick._process`) | 0.25 | 0.48 | 1.39 |
| shots' drawing (`ProjectileManager._process`) | 0.08 | 0.29 | 0.75 |
| HUD panels | 0.33 | 0.34 | 0.50 |
| the rest (audio, coins, doors, ...) | about 0.3 | about 0.3 | about 0.3 |
| **scripts a frame, total** (the profile's, less the benchmark's runner) | **7.1** | **9.6** | **22.1** |
| draw calls, primitives a frame | 44, 5.8k | 91, 18k | 316, 94k |
| canvas items shown | 318 | 419 | 1,659 |
| mote rows drawn (alive) | 2.5k (56%) | 8.5k (23%) | 34k (28%), in 218 mote MultiMeshes of 104k instances |

The "total" row comes from the tree profile, so it does not add up row by row:

- it counts Feel as 8.71 ms (4p), its own clock against the runner's 8.93;
- it holds the tick as `fixed_steps`: 10.43 ms in the 4p fight, against the 8.99 of the tick's steps. The 1.44 ms between them is the benchmark's own work in the same call, mostly its state hash spread over the ticks, which it measures at 1.13 ms a tick there. It is not part of the game.

The light grid's fill (0.20, 0.25 and 1.69 ms) is reported apart by the runner and is not in Feel's parts. Its time is in the "total" row.

Whole biomes played by bots (tick_hash, about 11,500 ticks each, most of them walking between fights) average **1.01 ms a tick at 1 player and 1.42 ms at 4**.

What this says:

- **In ordinary play Feel is the cost.** With one player and no foe it is 2.7 times the tick (4.4 against 1.6 ms), and in whole biomes about 4 times the average tick.
- **Feel's per-view parts grow with the views.** With four players in four fights, Feel's step and the tick are about equal (9 ms each). The camera and split go from 0.4 to 2.0 ms, the spectacle from 1.7 to 3.2.
- **The bodies are half the tick once foes are awake:** 4.75 of 8.99 ms in the 4-player fight.
- **Flow is the largest step of a one-player tick** with no foe awake (0.46 ms, the rooms' waking). No change below touches it; it is small next to Feel.
- **The 4-player fight already needs about 20 ms of the game's scripts a frame on this machine,** before the renderer and the GPU. A 60 fps frame has 16.7.

### The stress crowds (headless, real clock, x86)

| ms a tick, or a frame | web's caps: 100 foes, 1,000 shots | the same, native off | desktop's caps: 200 foes, 6,000 shots | the same, native off |
|---|---|---|---|---|
| **the tick** | **11.57** | **20.61** | **24.92** | **58.20** |
| bodies | 5.71 | 8.59 | 11.44 | 27.29 |
| Projectiles | 3.95 | 9.66 | 10.74 | 27.44 |
| of it: the hit pass (of it: the kernel) | 3.81 (0.74) | 9.29 | 10.47 (1.73) | 25.91 |
| hand-backs to GDScript a tick | 36 | | 129 | |
| Spells | 0.82 | 1.00 | 1.11 | 1.33 |
| Cover, Flow, Combat, the rest | 1.09 | 1.36 | 1.64 | 2.14 |
| **Feel, a frame** | **4.11** | 4.30 | **5.54** | 5.75 |
| bodies' looks | 2.11 | 2.15 | 3.61 | 4.16 |
| shots' drawing | 0.53 | 7.67 | 1.17 | 32.42 |
| HUD panels | 0.46 | 0.48 | 0.49 | 0.51 |
| ticks a drawn frame (measured) | 2.28 | 3.00 | 3.00 | 3.00 |
| **frame (mean, p95)** | **38.8, 61.7** | 82.6, 104.0 | **103.9, 127.3** | 247.9, 301.0 |
| nodes in the tree | 2,725 | | 4,276 | |

### What a hit costs after the kernel found it (the hot events)

Measured in the `--profile-signals` runs, whose ticks are a little slower: a hit pass of 4.40 ms (web caps) and 11.73 (desktop caps), against 3.81 and 10.47 in the plain runs. The listeners ran at 2.6 ticks a frame (web caps) and 3 (desktop caps); the profile's ms a frame are divided by those. Each listener runs inside the hit pass, so inside the tick.

| Listener, ms a tick | web's caps | desktop's caps | us a call (web, desktop caps) |
|---|---|---|---|
| `projectile_impact` → Feel's `_on_projectile_impact` (a hit's look) | 1.07 | 2.59 | 27, 16 |
| `projectile_hit` → Combat's `_on_projectile_hit` | 1.00 | 1.57 | 35, 13 |
| `damage_dealt` → Feel's `_on_damage_dealt` | 0.32 | 0.37 | 54, 48 |
| the other hit listeners (Spells, spectacle, mouths, Combat's impact, ...) | 0.25 | 0.80 | 1 to 3 each |
| **all the hit listeners** | **2.64** | **5.33** | |
| the hit pass less its kernel and listeners (the hand-backs, the sending) | 0.93 | 4.64 | |

- There are about 39 impacts and 29 hits a tick at the web's caps, and 165 and 124 at the desktop's.
- **Feel's share (1.4 ms a tick at the web's caps, 3.0 at the desktop's) is view work running inside the simulation's tick.**
- The listeners were not profiled in the 4-player fight. There the hit pass is 1.41 ms, with 0.08 in its kernel.

### Inside a body's step (the timers; the 4p apart equal fight, 600 ticks)

| Part, ms a tick | the 4 wizards | the other bodies stepped (about 65 a tick) |
|---|---|---|
| the controller's think | 0.11 | **1.57** |
| of it: perceive (read the staffs 0.11, line of fire 0.42, ground 0.05, threats and harm 0.15, team board and attack 0.04) | | 0.76 |
| decide | | 0.34 |
| steer off harm | | 0.29 |
| chase | | 0.15 |
| track the target | | 0.12 |
| the caster's step (`Caster.step`: place sent, casts) | **0.44** | 0.67 |
| the Mover's step | 0.06 | 0.33 |
| the rest of the step (health, hurtbox, inventory, holds) | 0.12 | 0.54 |
| the move (`Actor.move`: the walk kernel, room, touches) | 0.10 | 0.82 |
| **a body, us a tick** | **about 210** | **about 60** |

Reading the table:

- **The 65 bodies stepped are more than the 48 foes the fight holds.** The rest are other bodies that step: props that keep time, summons and the like (not broken down). So a foe is between 60 us (spread over all 65) and 80 us a tick (all of it on the 48).
- **The think runs every third tick** (`THINK_EVERY`): 24 thinks a tick here. The steering, chase and tracking are inside the think, so they too run on a third of the ticks. The table's figures are averages over all ticks.
- **A wizard's caster step is about 110 us,** the largest single part of a wizard. That is Spells' runtime for built staffs.

Nobody counted GDScript calls one by one. Tonight's performance PRs (#984 to #992) reported a GDScript call at about 0.1 us and a signal sent at about 0.35 us; this report did not measure them again. At that rate, a foe's 60 us is the cost of about 600 calls a tick **(estimate)**. That is what "spread thinly" means: no one function holds the time.

### What the web pays (the WASM export in Chromium, one thread)

| ms a tick, web's caps | x86 headless, native on | WASM, render loop off | ratio |
|---|---|---|---|
| the tick | 11.57 | 18.47 | 1.60 |
| bodies | 5.71 | 8.04 | 1.41 |
| Projectiles | 3.95 | 6.89 | 1.74 |
| Spells | 0.82 | 1.99 | 2.41 |

- With the render loop off, the web frame is 79 ms at 3 ticks a frame; process scripts take 11.1 ms of it.
- **The web pays about 1.6 times the desktop for the same simulation on the same machine, and it had no threads** (threaded since the owner's decision of 2026-11-28, Q5 below), so nothing that moves work to a thread helps it.
- The web build does have the native module (`wasm32`, no threads then; threaded since 2026-11-28).
- Drawn with SwiftShader, its frames say nothing about a real browser's GPU.
- The web was not run in the benchmark's fights.

### How a slow frame becomes slower: the catch-up model

The model **(estimate: a model, checked against the stress runs only roughly)**:

- The frames service runs the ticks that real time says are due, at most 3 a drawn frame.
- Take S as the tick's ms and V as the frame's other work. A frame running f ticks takes F = f·S + V.
- At real speed f = F / 16.7, so **F = V / (1 − S / 16.7)** while F is above 16.7 ms. Below that, F = S + V.
- The model is a floor. Slow frames bunch, so the measured runs are worse: the web's caps ran 2.3 ticks a frame against the model's 1.4.

For the 4p apart equal fight on this machine, before the renderer and the GPU:

- S = 8.99, the tick's steps.
- V = 11.8: Feel 8.93, the bodies' looks 1.39, the shots' drawing 0.75, the HUD 0.50 and the rest about 0.3.

| | S | V | F | fps (60 at most) |
|---|---|---|---|---|
| today | 9.0 | 11.8 | 25.6 | 39 |
| half the tick | 4.5 | 11.8 | 16.3 (one tick a frame) | 60 if the renderer fits in the 0.4 ms left |
| changes 1 to 3 (below, estimate) | 6.5 | 8.3 | 14.8 | 60 if the renderer fits in the 1.9 ms left |
| and change 4 (desktop; estimate) | 6.5 | 8.3 | 8.3 (the larger) | 60 with 8 ms left for the renderer |

So in this fight each ms off the tick is worth about 2 ms of frame, until the frame fits.

## What the cloud cannot tell, and what the owner should run

These machines have no GPU, no Vulkan or Direct3D 12, and not the owner's CPU. So they cannot tell:

- **the GPU's time** in the 4-player fight: 316 draw calls, 94k primitives, and 34k mote rows drawn of which 28% are alive. Nor whether the 1,659 canvas items or the shaders cost anything on a real GPU.
- **the renderer's CPU time** with the Mobile renderer on Vulkan or Direct3D 12. Here llvmpipe's 13 to 140 ms a frame is the software rasteriser.
- **the owner's CPU**: how much faster a core is than these cloud vCPUs (a desktop core is often 1.3 to 2 times faster single-threaded **(estimate)**), and what the native thread pool gains with more cores.
- **a real browser's GPU and its WebGL cost.**

**What the owner should run.** On Windows, in the game's folder:

1. `Spellmerge.exe -- --benchmark`: the default scenarios. Its columns are the frame (mean, p95), the simulation's ms a frame, Feel's step, the GPU's and the renderer's ms, and the draw calls.
2. `Spellmerge.exe -- --benchmark --only="4p apart equal" --quality=each`: what each row of the "Effects" setting costs there.
3. `Spellmerge.exe -- --benchmark --only="4p apart equal" --no-native`: what the native module buys on that CPU.

The results screen shows the table, and `%APPDATA%\Godot\app_userdata\Spellmerge\benchmark.txt` keeps it.

**How to read the result:**

- If the GPU's column is near the frame, and the simulation plus Feel are well under it, the drawing is the work: change 5 first.
- If the simulation plus Feel are most of the frame, changes 1 to 4 are the work, in the order below.

## The structural changes, ranked

**How they are ranked.**

- The first criterion is ms saved per PR in the 4-player fight, the heaviest scenario the shipped benchmark plays.
- The stress crowds come second.
- Then dependency: change 4 needs change 2.
- Change 5 cannot be ranked until the owner's GPU numbers arrive.

Every saving below is an **estimate** built on the measured parts named in its section; each PR measures its own.

| # | Change | Saves in the 4p fight (estimate) | Saves in the stress crowds (estimate) | Work | Risk to the rules |
|---|---|---|---|---|---|
| 1 | **Feel's frame and the looks in C++ and on threads** | 3 to 4 ms a frame (1p: 1.5 to 2); the least certain, F1 measures it first | 1 to 2 ms a frame | medium to large: 5 PRs | low for determinism (view only); drawing must not change |
| 2 | **The crowd's per-tick work in C++, on a body table** | 1.5 to 2 ms a tick | web's caps 2 to 2.5; desktop's 4 to 5 | large: 6 PRs | high: native mirrors its GDScript; state ownership |
| 3 | **Hits as one batch a tick; Feel reads them in its frame** | about 0.5 ms a tick (no listener profile there) | out of the tick: web's caps 2 to 2.5, desktop's 5 to 6; of it moved to the frame: 1.4 and 3.0 | medium: 4 PRs | medium: the order hits are applied in |
| 4 | **The tick on its own thread beside the drawing (desktop)** | the smaller of tick and view: 6.5 to 9 ms a frame; nothing on the web | the same rule | very large: 8+ PRs, after 2 | high: no node read across threads |
| 5 | **The drawing batched** (bodies' sprites, mote chunks) | unknown here | unknown here | medium | low (view only) |

Per PR in the 4p fight that is roughly: change 1 0.6 to 0.8 ms, change 2 0.3, change 3 0.1. In the crowds, change 3 is about 0.5 to 1.5 ms a PR, the best there.

**Changes 1 and 3 overlap in Feel's hit looks.** Change 3 moves them out of the tick into Feel's frame. Change 1's F-PRs then make them cheaper there, and on the desktop take them off the main thread. The combined row of the model's table counts them once: in the view's 8.3 ms.

**One-player play gains from change 1 only.** Changes 2 and 3 cut the tick, which is 1.0 to 1.6 ms there; the bodies are 0.44 ms and the hit pass 0.07.

### 1. Feel's frame and the looks in C++ and on threads

**Evidence.**

- Feel is the largest cost of ordinary play: 4.4 ms a frame with one player and no foe, and 8.9 ms in the 4p fight.
- Its parts that grow with the views are per-view loops in GDScript: the camera and split go from 0.4 to 2.0 ms, the spectacle from 1.7 to 3.2.
- The bodies' looks are 1.4 ms in the 4p fight and 3.6 ms at the desktop's caps.
- The motes', flashes', stirs' and mist's hot loops are already C++ (#987, `MoteKernel`). What is left is the GDScript around them, and nobody has yet measured which loops hold it.

**The change.**

- First, a profile of Feel's frame by function: the spectacle, the cover, the camera and split. The timers here stop at Feel's own parts.
- Then the largest loops move to C++, and to `feel_jobs.gd`'s worker threads on the desktop: the per-view work (a view's cull and its mote chunks), the cover's look, and the bodies' looks over the actor table (poses from the body's state, one call for all bodies).
- The saving assumes that about half of Feel's GDScript and of the looks goes **(estimate)**. F1 replaces that guess with a measurement.

**Risk.**

- Feel is view only, so determinism is untouched; the state hash never reads it.
- Drawing must not change what is seen. Each move compares frames pixel for pixel (`biome_frames.gd --held-shot`, `--gpu-compare`).
- The native twin rule holds (`test_native_feel.gd`).
- No allocations a frame: Feel's slots are sized once.

**PRs.**

- (F1) Feel's profile by function, at 1 and 4 views;
- (F2) the per-view loops;
- (F3) the cover's look;
- (F4) the bodies' looks in one call;
- (F5) on the workers.

The order after F1 follows its profile.

**F1's profile (2026-11-28, `play_frames.gd`, desktop settings, xvfb; ms a frame, 1 view and 4).**

- **The per-view cost was the light's readers' copies** (`view_readers.gd`), 0.43 and 6.20 ms: each copy for the third and fourth views followed twice a frame (in Feel's step and at the pre-draw, the second outside Feel's timer), and every uniform of every reader's material read and copied to each view's material a frame. It is node and shader-parameter work, which the module may not do (`native/build_profile.json` holds no canvas class), so it stays GDScript. F2 made it follow once, and only what changed: 0.18 and 2.97 ms (Feel's "camera and split" 2.13 to 0.88 at 4 views).
- What is left at 4 views: the light's grid at the pre-draw (2.65, already native), the readers' uniforms (1.9: 1,760 reads a frame, 120 changed), the cover's step (1.5 to 1.8 at any number of views), the bodies' looks (0.28 and 1.41), and in the spectacle the shadows (0.24, 0.75), the mists (0.17, 0.49), the stirs (0.09, 0.45), the source motes (0.23, 0.34), the motes' step (0.16, 0.40), the floor marks (0.05, 0.33) and the blockers (0.27).
- **Next, by that profile:** (F3) the cover's look; (F2b) the readers' uniforms set where they are set (the light's numbers handed to each view's material by the light itself, not read back a frame); (F4) the bodies' looks in one call; (F5) on the workers.
- **F2b (2026-11-28): the readers' uniforms are handed where they are set.** A reader material's uniform is set with `ViewReaders.set_uniform` (the light's grid and its own numbers, the motes', the mists', the cover's flat looks', the stirs'), on the material and its third and fourth views' materials at once; nothing is read back a frame (it read about 2,200 uniforms a 4-view frame, about 50 changed). The readers' follow, `play_frames.gd` 4p apart equal, two runs each alternating: 2.18 and 2.10 ms a frame on main, 0.76 and 0.77 on F2b; 1p near 0.024 either way. What is left there is the copies' following (F2).
- **F4b (2026-11-28): measured and parked.** The looks pass on main 9c40c9a2 (`looks_cost.gd`, 48 strays and 4 wizards, headless, a timer round each part): 0.73 to 0.76 ms a frame; the creature's look 0.45 (the AI's state read 0.14, the hop with ActorLook's `show_pose` 0.21, `pose_dir` 0.08, the telegraph and the sprite's pose 0.07), the face 0.20 (habits, trail and frames, 0.07 to 0.08 each), the wizard's StaffLook 0.08. The setters already set only what changed: the time is GDScript spread over every body, 1 to 4 us a piece, so moving the setters alone saves little, and porting the three looks' steps whole (about 1,000 lines, to the bit, the face's habits with its own generator) would save about 0.45 ms. Parked (the orchestrator, 2026-11-28) for the light's pre-draw below.
- **The light's pre-draw re-measured (2026-11-28, main 9c40c9a2, `play_frames.gd`, a timer round each part).** 1 view: 0.33 ms a frame, the cover's step 0.83. 4 views (the atlas 764 x 205 cells at 8 px): 3.7 ms: the bake 1.26 (its kernel 0.86, the texture's upload 0.28), the readers' copies 0.76, the fill 0.68 (native, a view a thread), the grid's views handed to every reader 0.55 (`_each_reader`: about 2.7 calls a frame, 44 materials each, three with their views' copies), the clear 0.35; the cover's step 1.15 (its other rooms 0.75).
- **L1 (2026-11-28): the grid's bake and clear on the module's threads.** `LightKernel.light_grid_bake` and a new `light_grid_clear` run on spans of 4,096 cells (`jobs::for_spans`, from 16,384 cells), each cell its own, so the bytes are the GDScript's on one thread or several (`test_light_grid.gd`, 1 and 4 threads). The light's fill and bake on the main thread (`light fill`, `play_frames.gd`, main and L1 alternating, two runs each): 4p apart equal 2.20 and 2.17 ms a frame on main, 1.57 and 1.49 on L1; 1p near 0.23 either way. Next: (L2) the grid's views as global uniforms (`light_grid_view_k`, `light_grid_size_k`, the cell and smoothing: set once a change for every reader, not on each material and its views' copies; 0.55 ms at 4 views); then the readers' copies (F2's following, 0.76).
- **L2 (2026-11-28): the grid's views, cell and smoothing as global uniforms.** `light_grid_view_k`, `light_grid_size_k`, `light_grid_cell` and `light_grid_smooth` are global uniforms (project.godot, `[shader_globals]`): the light sets each once when it changes, for every reader and every view's copy at once, not on each material (about 130 at four views); only the grid's texture stays each reader's. A light hands them all again once another light set them. The light's whole pre-draw (`light pre-draw`, a new line of the biome frames bench; main 9c40c9a2 and L2 alternating, two runs each, the same native module): 4p apart equal 3.38 and 3.58 ms a frame on main, 3.01 and 3.15 on L2; less its fill and its readers' copies (which L2 does not touch), 0.49 and 0.52 to 0.07 and 0.07; 1p near 0.25 to 0.28 either way. Nothing seen changes: 44 shots (`shot_split_equal`, `shot_spell_light`, `shot_mote_regions`, `shot_light_resolution`, `--fixed-fps 60`) byte for byte as main's, on Compatibility and on Vulkan.
- **F2c (2026-11-28): the readers' copies follow only the items told changed.** Re-measured after L2 (`play_frames.gd`, a timer round each part): at 4 views the readers' copies looked at all 111 reader items a frame (`_seen_changed`, about 4 us each) for about one that changed; the cover's other rooms took 0.71 (0.58 at 1 view), spread over some 25 rooms at 10 to 40 us each, with no one loop to move. Now an item is looked at only when it says it changed: the engine's signals where it has them (`visibility_changed`, a control's `item_rect_changed`, a sprite's or batch's `texture_changed`, its parent's `child_order_changed`) and `ViewReaders.mark_changed` from the writers of the rest after the light takes it; every item when the views drawn change. The light's readers (`light readers`, main's L2 and F2c alternating, two runs each): 4p apart equal 0.80 and 0.82 ms a frame to 0.30 and 0.29, the light's whole pre-draw 2.43 and 2.38 to 1.87 and 1.87; 1p near 0.024 to 0.008. Tests: a change of each property caught (by its signal, or once told), and in the game every copy compared with its item every frame (`test_view_readers_game.gd`).
- **F5 (2026-11-28): Feel's work on the workers, measured; the web's Feel on its workers.** The spectacle's step by part (`play_frames.gd`, main after F2c, ms a frame at 1 view / 4): shadows 0.20 / 0.64, mists 0.10 / 0.45, the light's cues, carried lights, blockers and spot stirs 0.29 / 0.43, source motes 0.19 / 0.29, the motes' step 0.11 / 0.26, air 0.17 / 0.24, trails, streams and jets 0.05 / 0.24, floor marks 0.03 / 0.24, stirs 0.05 / 0.10. What a worker's piece may do (its own slots, no node): the shadows' per-body light pull, 0.08 of their 0.64 (the rest reads each body's node and uploads the batch); the mists' parting is on the workers already (0.29 with its join; their begin and end 0.06 and 0.07, on the main thread); the motes' births and the floor marks roll in order, which is what is drawn; the blockers and carried lights read bodies. About 0.1 ms at 4 views: parked (the orchestrator, 2026-11-28). The web, threaded since #998 (its engine pool 4 workers), now runs Feel's pieces on them too (`FeelJobs.default_threaded`): the web stress scene in headless Chromium (COOP/COEP, three paired runs, today's and threaded Feel alternating): Feel's step 4.59, 4.83, 4.73 ms to 4.33, 4.59, 4.44 (each pair 0.24 to 0.29 lower); the tick 17.1 to 17.6 and the frame alike within their noise either way; no contention seen with the module's jobs on the same 4 workers.

### 2. The crowd's per-tick work in C++, on a body table

**Evidence.**

- Bodies are half the tick in every fight: 4.75 of 8.99 ms in the 4p fight, 5.71 of 11.57 at the web's caps, 11.44 of 24.92 at the desktop's.
- Each foe is a tree of about 13 script nodes and 3 or 4 sprites.
- What C2 to C5 would cover, in the 4p fight:

| PR | Measured parts it replaces (ms a tick) |
|---|---|
| C2 | the move 0.82, the Mover 0.33 |
| C3 | chase 0.15, steering off harm 0.29, tracking 0.12 (measured and dropped: C3 below) |
| C4 | the caster's place sent: part of its 0.67, not timed apart (0.3 assumed) |
| C5 | the line of fire's rays: part of their 0.42 |

That is about 2.0 to 2.3 ms covered. Neither the decisions (decide 0.34, the rest of perceive) nor the rest of the step (health, hurtbox, inventory, holds: 0.54) are covered.

**The change.** This is the "later" step of docs/milestones/sim-native.md, done for the foes first:

- The bodies' state that kernels read moves into structure-of-arrays columns of `Actors`: place, velocity, radius, team, flags.
- One native call a tick steps the covered parts of every awake foe, in id order.
- Perception's rays are asked for all the foes that perceive in a tick, in one batch.
- Decisions stay GDScript.
- The saving assumes the C++ is 5 to 10 times faster than the GDScript it replaces **(estimate; the native kernels of tonight's PRs gained about that on their loops)**: 1.5 to 2 of the 2.0 to 2.3 ms.
- At the crowds' caps, the same share of the bodies (about 40%) gives the figures in the table **(estimate: the crowds' bodies were not broken down)**.

**Risk.**

- Native mirrors its GDScript to the bit. Every part keeps its GDScript twin and a byte-for-byte test, which is this change's main cost (Q2).
- Simulation state: each column has one owner, and the node's member becomes a computed property over it.
- Snapshots and the state hash stay the same (`test_state_declared.gd`, `test_snapshot*.gd`, `test_determinism.gd`).
- The order of the steps stays id order (the owner's decision 1 of 2026-11-22).
- Maths go only through `DMath`, with no fused multiply-add (`no_fma`).

**PRs.**

- (C1) the body table's columns, following the nodes (DERIVED), with tests;
- (C2) to (C5) as in the table above;
- (C6) the columns become the state, and the nodes' members their views.

Each is measured on `tick_hash.gd` (1 to 4 players) and both crowds.

**Built (C1, 2026-11-28): the body table's columns, following the nodes.**

- `Actors.places`, `velocities`, `radii`, `body_flags` (`FLAG_BODY`, `FLAG_DOWN`, `FLAG_DYING`, `FLAG_SPAWNING`, `FLAG_FALLING`) by actor id, beside `teams()`. DERIVED: the hash, the snapshots and the game are as they were (the whole game's state hash every tick, 4p seed 11, 12,423 ticks: identical to main).
- The body is the one writer (core/actors/README.md, "The body table"): flags and radius where they change, so always current; place and velocity after its own tick, at a swap, and for every open body as the bodies' step starts (`Actor.gather_rows`, the Tick's).
- Cost: the gather alone 0.064 ms a tick at 112 bodies (web stress), 0.083 at 144 (desktop stress), timed by a patch kept out of the tree; a call a body (the first try) cost 0.20 to 0.25. Main against branch, alternating: `tick_hash` bodies +0.01 to +0.04 ms (1p and 4p, two runs each); web stress tick within the swing (-0.27 to +0.31 ms over three runs); desktop stress bodies +0.25 ms on a 21 ms tick over four quiet runs (9.88 against 10.13, each run's spread ±0.4).
- What it showed for the next steps:
  - **C2** gathers the rows in its own native call (it reads the bodies anyway), and the GDScript gather goes.
  - A kernel reads, for a body after it in id order, its row as the step started; the live node differs only where another body's step set its place or velocity mid-step other than by a swap (none known today). C3's chase and steering read other bodies: they keep that in mind.
  - **C6:** the nodes' places are written in about ten places outside the actor (Flow's placements, the map's teleport, room contents, Entities' decoys, the prop yard, the snapshot's restore of a node's position); each writes the column once the column is the state, and the node's `position` becomes the column's view, set after the tick.
  - **Change 4** needs every simulation read of a body's node off it: about 110 reads of `global_position` in the simulation folders (56 in the AI, 32 in the actor kit), besides the members C6 moves.

**Built (C2, 2026-11-28): the move's grid work and its room in one native call a body, and the gather native.**

- **One call a tick for every body changes the game.** A body's step reads other bodies' nodes (C1 counted about 110 reads of `global_position` in the simulation), so it sees the bodies before it in id order where their moves this tick left them. Moving every body after all the steps, tried in GDScript alone, changes the whole-game hash from tick 1 (4p seed 11). So C2 keeps the move in each body's own tick, and the batch is a question for the owner (below, and the PR's open questions).
- **What C2 does instead, the game the same:**
  - `Actor.move` asks the walk, the holes at its end and the place it ends in (`room`) in one native call, `RoomGrid.walk_place` / `BodyKernel.walk_place`. Before, it went through two GDScript calls to the native walk (1.3 of the walk's 1.9 us, measured), then found its place in GDScript (`place_at`, about 1.7 us). The twin is `RoomGrid.gd_walk_place`. `tests/core/test_body_move.gd` compares 9,600 moves over 48 rooms to the bit.
  - The gather as the bodies' step starts is one native call, `BodyKernel.gather`, with the twin `Actor.gd_gather_rows`, compared in `tests/gameplay/actor/test_body_table.gd`.
  - The nodes stay the state. The Mover is unchanged: it reads Combat's pace and push, Plow's carry, a homing dash's steering and the intent, all through GDScript calls.
- **Measured** (this 4-core machine, main and branch alternating):
  - The move a body (`Actor.move`, timed by a patch kept out of the tree, web stress, 80,000 moves): 8.0 and 8.5 us on main, 6.4 and 6.4 on the branch.
  - The bodies' step, web stress: 6.15 / 6.38 / 5.61 ms a tick on main, 5.38 / 5.28 / 5.32 on the branch.
  - The bodies' step, desktop stress: 10.52 / 12.10 / 11.62 on main, 10.29 / 11.26 / 10.89 on the branch.
  - `--no-native` and `tick_hash` (about 25 bodies) are within the swing.
  - The whole game's state hash every tick, seed 11, 1 to 4 players (11,987 / 13,315 / 11,495 / 12,423 ticks), is identical to main with native on and, at 4p, with it off.
- **What it showed for the next steps:**
  - **The batch (one call a tick).** It needs the owner's yes, because bodies would read each other's places as the tick started. With it, the rest of the move (6.4 us a body, its call, a held-up dash, holes, touches and the row among it) and the Mover (about 4 us) could go native together. That needs Combat's pace and push read from its own arrays by id. They already are arrays (`_status_left`, `_knock`), but they belong to the hit table session's area.
  - **C3** (chase, steering, tracking) meets the same order: the native code would be one call a foe, or a batch with the owner's yes. Read in a batch, the rows of the bodies before a foe would be where those bodies stood as the step started, not after their moves this tick.
  - **C6 and change 4** are unchanged by C2. A tick on its own thread keeps the bodies' order as it is, so it needs no batch.

**Measured and dropped (C3, 2026-11-28): nothing built; the AI's kernels and the cover's look do not pay.**

- **Measured first** (a timing patch kept out of the tree, 4p apart equal, 780 ticks, 16,000 thinks; ms a tick). What C3 was to cover is mostly calls into other areas, not computation in the AI:
  - **Steering off harm, 0.18.** The floor look takes 0.17 of it: the cover room's look (`CoverRoom.look`) 0.11, the place lookup (`RoomGrid.place_at`) 0.035, and the signal and calls 0.02. The steering's own choice after the look (`harms_along`, the walls) takes 0.009.
  - **Tracking, 0.077.** Half of it is the retarget, Projectiles' nearest target in up to three rings (core/projectiles). The rest is the down and dying checks, about 1.4 us a think.
  - **Chase, 0.10.** The aim and the walk take 0.04, `Caster.cast_ready` 0.013, and an attack's start (rolls, the board, the aim's tuning, events) the rest.
  - **The stress crowds split the same way.** The cover room's look is 143 of the floor look's 210 ms over the web run and 255 of 396 over the desktop run. The steering's choice is 27 and 24.
- **The AI's kernels are dropped as not worth it.** A per-foe native call costs about 1 us (11 arguments, measured), against 1 to 2 us of work it would replace. The saving would be 0.02 to 0.04 ms a tick, inside the swing, for a kernel, a twin and a compare test to keep.
- **The cover room's look, tried native and closed** (PR #1002, closed by the owner's decision of 2026-11-28: the gain does not pay for its twin). That PR asked `BodyKernel.cover_look` from `CoverRoom.look` straight, with no wrapper, and kept today's GDScript as the twin. A compare test held the two to the bit over 9,600 looks, and the whole game's state hash every tick (seed 11, 1 to 4 players) stayed identical to main, native on and off. Nothing of it is in the tree; its numbers are kept here.
- **What the native look measured** (this 4-core machine, main and that branch alternating, two runs each):
  - **The look a call, timed in place** (`Cover.look` around the room's look, a patch kept out of the tree):

    | Run | main (us) | native look (us) |
    |---|---|---|
    | 4p apart equal, 12,000 looks | 7.8 / 8.2 | 7.0 / 7.5 |
    | Web stress, about 24,000 looks | 5.6 / 5.6 | 4.3 / 4.2 |
    | Desktop stress, about 49,000 looks | 4.8 / 4.5 | 4.1 / 4.0 |

  - **Alone, on a 64 by 40 room:** the GDScript takes 1.9 us a look with danger in patches and 6.2 with dense danger; the native look takes 1.8 and 1.6. The bare native call is 1.0 us of that.
  - **About 0.01 ms a tick in the 4p fight and 0.035 at the stress caps.** The in-game 8 us a look is mostly not the look's own work (it takes 1.9 us alone), so a faster look saves little. That is below the swing of the whole tick and the bodies' step, which `stress.gd` and `tick_hash.gd --profile-steps` showed within their noise in both directions over two rounds.
- **What it showed for C4 to C6:**
  - **A native call costs about 1 us from GDScript.** A kernel pays only where it replaces several us of GDScript a call: dense loops, or many calls folded into one. The look is cheap where the floor is quiet, so it gained little in these fights.
  - **C4 (the caster's place sent, 0.3 assumed):** time it in place before building, as here. If it is a few property sets a cast, it is call overhead, not computation, and a kernel will not pay.
  - **C5 (the line of fire's rays, 0.42):** the long rays are already native (SN4). What is left is the calls round them, so the gain is in folding a foe's rays into one call, not in faster rays.
  - **C6:** unchanged. With C3 dropped, nothing in the AI reads the columns yet.
  - **Not covered by any PR yet** (both in core/projectiles): the floor look's place lookup (`RoomGrid.place_at`, 0.035 ms a tick at 4p) and the retarget's nearest target (about 0.04). Time each in place first: both are reached through a chain of calls, as the look was.

**Built (C6, first step, 2026-11-28): the body table's places are the state.**

- **What changed:**
  - `Actors.places` is where each body stands. Once its id is open, a body is moved only through `Actor.set_place` / `set_local_place`. That covers the walk, the Mover's teleport and swap, a boss put on ground, a fall's return, Flow's placements, the map's teleport and Entities' decoys. A body made before it enters the tree stands where its node is, and its row opens there.
  - After the tick's steps, the Tick sets every open body's node from its row (`Actor.show_places`). It counts the nodes it had to put back (`Tick.places_shown`): none over a whole recorded and resumed game (`tests/core/test_body_table_game.gd`).
  - The state walk and snapshots take a body's `.position` from its row (`Actor.state_position`, `StateWalk.keeps_place`), and a restore gives it back to the row.
  - The gather (`BodyKernel.gather` and its twin) now collects velocities only.
- **The game is the same.** The simulation still reads the nodes, so `set_place` also sets the node at once and reads it back into the row. The whole game's state hash every tick is identical to main for seed 11 with 1 to 4 players (11,987 / 13,315 / 11,495 / 12,423 ticks), for seeds 3 and 7 with 2 players and seed 5 with 3, and with native off for seed 11 with 4 players and with 1.
- **Cost:** the after-tick pass is 0.094 ms a tick at 209 bodies (desktop stress) and 0.041 at 111 (web stress), timed by a patch kept out of the tree.
  - Main against the branch, alternating, three rounds each (ms a tick of the physics step):
    - web: 11.22 / 10.70 / 10.91 against 10.71 / 10.97 / 11.09;
    - desktop: 22.90 / 22.91 / 24.77 against 25.73 / 24.73 / 26.73;
    - two more desktop rounds: 28.67 / 31.22 against 29.82 / 28.60;
    - web `--no-native`: 21.49 / 22.53 against 22.48 / 21.58.
  - The bodies' step: desktop 11.42 / 11.16 / 11.71 / 13.05 / 14.04 against 12.25 / 11.57 / 12.48 / 13.72 / 13.74.
  - This is within the swing apart from the pass itself.
- **Left for the next PRs** (C6b and on): the simulation's reads of a body's node, by file. AI: `brain.gd` 44, `entities.gd` 4, `revive.gd` 3, `aim_controller.gd` 2, `run_up.gd` and `pick_up.gd` 1 each. Kit: `actor.gd` 18, `mover.gd` 4, `caster.gd` 4, `body_pose.gd` 2, `damage_numbers.gd` 2, `prop_state_triggers.gd`, `footprint.gd` and `face.gd` 1 each. Other areas: about 20 in Combat, Items, Spells, Projectiles, Flow, Coop, Rewards and Cover. Then velocity's column as the state, and the write-through dropped, so only the tick-end pass sets the nodes.
  - About 400 test lines set a live body's node position. Each that runs the Tick, a hash or a snapshot after its id is open must use `set_place` (the fixtures that step bodies by hand already do).

**Built (C6b, 2026-11-28): the AI reads a body's place from the body table.**

- **What changed:**
  - Every read of a body's place in `gameplay/ai` goes through `Actor.place()` (the row) or `Actor.place_of(node)` (an Actor's row, else a plain body's node). That is 71 reads: `brain.gd` 59, `entities.gd` 4, `aim_controller.gd` 3, `revive.gd` 3, `run_up.gd` and `pick_up.gd` 1 each.
  - A guard test (`tests/gameplay/ai/test_ai_reads_rows.gd` then, `tests/core/test_reads_rows.gd` since C6c) fails on any read of a node's place in an AI script that is not a look.
  - The tests that moved a live body by its node now use `set_place` / `set_local_place`: about 135 lines in the AI tests and 16 in the content and Feel tests.
- **The game is the same:** the whole game's state hash every tick is identical to main on the nine runs of C6 (seed 11 with 1 to 4 players, seeds 3, 5 and 7, native off with 1 and 4 players).
- **Cost**, main against branch, alternating, three rounds each (ms a tick of the physics step):
  - web: 9.91 / 10.11 / 10.75 against 9.56 / 10.21 / 10.46;
  - desktop: 21.22 / 22.40 / 21.99 against 21.20 / 22.63 / 23.13.
  - The bodies' step is within the swing.
  - `--no-native` (two runs each): the bodies' step 7.43 / 7.44 on main, 8.23 / 7.63 on the branch. A GDScript call (`place()`) may cost more than the engine's getter it replaces; with the native module, as the game runs, it does not show.
- **Next:** C6c (below).

**Built (C6c, 2026-11-29): the actor kit reads a body's place from the body table.**

- **What changed:**
  - The kit's simulation reads of a body's place go through `Actor.place()`. That is 18 reads:
    - `actor.gd` 8: the move's start and its end check, its room, the ground check, the mouths, a fall's return (2) and the hand;
    - `mover.gd` 4, `caster.gd` 4, `footprint.gd` 1, `prop_state_triggers.gd` 1.
  - The plan counted 33. The rest stay on the node by design:
    - the looks (`body_pose.gd`, `face.gd`, `damage_numbers.gd`) and the looks' screen checks (`_on_screen`, `step_looks_due`, `gd_looks_due`) draw;
    - the body's own row-setting functions (`set_place`, `show_places`, `state_position`, `rebuild_derived`, its id's opening) set the row from the node or show the row on it.
  - The guard test moves to `tests/core/test_reads_rows.gd`. It covers `gameplay/ai` and `gameplay/actor`, with those functions of `actor.gd` allowed.
  - The tests and fixtures that moved a live body by its node now use `set_place` / `set_local_place`: 82 lines in 20 test files, the actor fixture's `shoot`, `EmptyStage.stand` and `biome_fight`.
- **The game is the same:** the whole game's state hash every tick is identical to main (8f352fbc) on the nine runs (seed 11 with 1 to 4 players, seeds 3, 5 and 7, native off with 1 and 4 players).
- **Cost**, main (b9498c2a) against branch, alternating, three rounds each (ms a tick of the physics step):
  - web: 10.02 / 10.01 / 10.21 against 9.70 / 10.12 / 9.66;
  - desktop: 21.55 / 21.55 / 25.25 against 22.06 / 21.43 / 21.06;
  - web `--no-native`: 17.86 / 16.97 against 17.69 / 17.25.
  - All within the swing.
- **Next:** C6d (below), then C6e (velocity's column as the state) and C6f (the write-through dropped).

**Built (C6d, 2026-11-29): the other areas read a body's place from the body table.**

- **What changed:**
  - `Actors.place_of(node)` and `place_of_key(key, node)`, for `core/`: an actor's row when the node is the body an open id keeps, else the node's place.
  - Reads moved to the row: the projectile manager's targets (their refresh, `touches_target`, `exclude`), stuck shots and ring centres (`target_centre`); the beam's, swap's and portal's places; Spells' siphon and zaps; Items (4), Combat (2), Flow (2), Coop, Rewards, Cover and Downed.
  - The native room life (`BodyKernel.places`) reads the places column (`rows`), as its twin (`Actor.find_room`, `place()`) does.
  - `Actor.set_place_of` / `set_local_place_of` move a node that may not be an actor.
  - The guard test covers every simulation folder that reads a place. Left on the node: Flow's world conversions and a wall's shape (no bodies), and the table's own fallbacks.
  - About 100 test lines that moved a live body by its node now go through the table.
- **The game is the same:** the whole game's state hash every tick is identical to main on the nine runs (seed 11 with 1 to 4 players, seeds 3, 5 and 7, native off with 1 and 4 players).
- **Cost**, main (b9498c2a) against branch, alternating (ms a tick of the physics step):
  - web: 9.59 / 9.95 / 9.45 against 9.74 / 9.82 / 10.18;
  - desktop: 20.57 / 21.56 / 21.70 against 21.38 / 22.01 / 20.74.
  - With `--no-native`, the targets' refresh first cost about 0.5 ms a tick: a call per target into the table. With the row read written out in the loop: 18.96 / 16.72 / 18.63 on main against 17.65 / 18.29 / 18.02.
  - All within the swing.
- **Next:**
  - C6e: velocity's column as the state;
  - C6f: the write-through dropped. Only the tick-end pass sets the nodes, the groundwork for change 4.

**Built (C6e, 2026-11-29): a body's velocity is its row of the body table.**

- **What changed:**
  - `Actor.velocity` is a property over `Actors.velocities` while the body's id is open. With no id the body keeps it in `_velocity` (DERIVED), hands it to its row as the id opens, and takes it back as the id closes. A restore writes it to the row (`rebuild_derived`).
  - The walk and snapshots read and write `velocity` as a member, through the property, so the hash is the same.
  - The velocity gather (`Actor.gather_rows`, `gd_gather_rows`, `BodyKernel.gather`, the Tick's call and its byte test) is gone: the column is the state, and it is current at every set.
- **The game is the same:** the whole game's state hash every tick is identical to main (ea7153ec) on the nine runs. The whole unit suite passes (639 files).
- **Cost**, main against branch, alternating, three rounds each (ms a tick of the physics step):
  - web: 9.67 / 9.45 / 11.07 against 10.16 / 9.83 / 10.29;
  - desktop: 22.40 / 21.34 / 21.34 against 20.21 / 21.45 / 20.44;
  - web `--no-native`: 19.10 / 18.64 against 18.60 / 17.59.
  - All within the swing. The property's calls (5 to 10 a body a tick) cost about what the gather did.
- **Next:** C6f (below).

**Built (C6f, 2026-11-29): the tick writes the bodies' rows alone; their nodes are shown after the steps.**

- **What changed:**
  - During the Tick's steps (`Actor.views_later`), `set_place` and `set_local_place` write the row alone, with the bits the node would read back (`_read_back`: the engine's own sums under its parent). After the steps the Tick shows every node from its row (`Actor.show_places`). Outside the steps (a test stepping a body by hand, a tool) a move still sets the node at once.
  - A body whose id closes mid-tick shows its row on its node first, since its row opens again from the node.
  - The simulation's reads of a body's local place (`position`) read its row too, through `Actor.local_place()` / `local_place_of`: Flow's hub, gather doors, lock doors, spawns, teleport and secret runes, room contents, and Rewards. The hub's stone check reading the node was what first parted the hash (tick 370). The guard test now also catches local reads of body-named nodes.
  - Views that may run mid-tick read the row (`Actor.place_of`), so every look is as it was. That is 23 reads: Feel's casts, cues, flashes, a downed player, hit remnants and body sounds' phases, the damage numbers, a prop's state cue, the held sounds' start, and a followed flash each frame. Per-frame view steps read the node, which shows the row after the tick.
  - A view that reads more of a body than its place mid-tick puts its node at its row first (`Actor.show_place`): Feel's enemy death, so the break's motes and remnants start where the enemy dies.
  - Known limit: under a parent whose transform is not the identity, a node's local place after `show_places` can differ from the place set by the last bit (`xf⁻¹ · (xf · at)`). The game's world is the identity, and the hash runs are identical.
  - The table keeps where each node was last shown (`Actors.shown`). The Tick counts a node found elsewhere (`places_moved_past`): none over a whole recorded and resumed game (`test_body_table_game.gd`).
- **The game is the same:** the whole game's state hash every tick is identical to main (4d177328) on the nine runs. The whole unit suite passes (639 files).
- **Cost**, main against branch, alternating (ms a tick of the physics step):
  - web: 12.18 / 10.45 / 10.56 against 12.80 / 10.09 / 10.05;
  - desktop: 26.98 / 23.96 / 23.13 against 21.88 / 23.88 / 22.66;
  - web `--no-native`: 18.22 / 17.78 against 18.39 / 19.09;
  - the bodies' step on the desktop, two more rounds: 10.39 / 10.69 against 10.44 / 11.13.
  - All within the swing. Dropping the write-through (#1017's question) neither gains nor costs measurably on these machines: a moved node is now set once a tick, after the steps, in place of at each move.

**What change 4 (the tick on its own thread) still needs, after C6f.** Counted in the simulation folders (core/actors, projectiles, spells; gameplay actor, ai, combat, coop, flow, player, items, rewards, cover, run; looks left out).

- **Node reads in the tick:**
  - the place of a plain body: Combat's `Node2D` stand-ins, through the `place_of` fallbacks;
  - the parent's transform in `set_place` / `set_local_place` / `local_place` (the world's, still);
  - Flow's world conversions (`world.to_global`, 8);
  - the node place a row opens from (`_open_id`; a body made mid-tick).
  - None of a body's place.
- **Node writes in the tick:** none of a body's place. `_close_id` shows the row on a node that leaves the tree mid-tick. Node property sets remain in the drawing code under core/projectiles (batches' z and texture, draw regions, the shader warm-up: 12) and in Flow's intro and room scale (10).
- **The scene tree changed in the tick:** add/remove/free in Flow 28 (rooms, bodies, the world), core/projectiles 17 (batch nodes), the actor kit 16 (looks and components made in play), the AI 13 (decoys pooled in and out of the tree), core/spells 9, Combat 2. A thread needs these queued to the main thread, or their nodes made outside the tick.
- **Node lookups in the tick:** `get_node`, `find_children`, `get_children`, `get_tree`: Flow 12, the actor kit 11, the AI 11, core/spells 7, Player 7, Combat 6, Items 6, Rewards 5, core/projectiles 4, Cover 4, Run 3, Coop 2.
- **Views called from the tick:** 207 events, of which 116 have listeners in Feel, the HUD or audio. About 85 of those are the simulation's own (casts, hits, cues, statuses, deaths, rooms; the rest are settings and menus). Their handlers run inside the tick today. On a thread they would run off the main thread, so change 4 needs them queued to the frame. Change 3's hit table already does that for the hits.
- **Areas whose state is still on nodes:** every body's components (Mover, Caster, Health, Hurtbox and the rest are `Node`s holding script state, read and written in the tick); Combat's plain bodies; Flow's world, rooms and their pieces (built and freed in the tick); Entities' decoys (pooled bodies). Spells and the projectile manager keep their state in arrays already, but for their batch nodes.

**Change 4 started (2026-11-29, the owner's go): one area a PR, each to no node work in the tick.**

- **The guard (T4-0):**
  - `tests/core/test_tick_nodes.gd` counts each simulation area's scripts for four kinds of node work, outside lifecycle functions and looks: tree changes, node lookups, drawn-property sets and transform reads. Each area is held to a budget, today's count. A PR lowers its area's budgets, to 0 when it is done, and the test keeps them there.
  - `tests/core/test_tick_nodes_game.gd` counts the tree's changes a recorded game's steps make (seed 11, two fighter bots, 300 ticks), by the area of the node's script: today the actor kit 41 (bodies, looks and components made in play) and the AI 6 (decoys).
- **Today's budgets** [tree, lookups, props, transforms]:

  | Area | Budget |
  |---|---|
  | core/actors | [0, 0, 0, 2] |
  | core/projectiles | [2, 2, 3, 4] |
  | core/spells | [0, 6, 0, 0] |
  | gameplay/actor | [14, 18, 0, 28] |
  | gameplay/ai | [11, 11, 0, 0] |
  | gameplay/combat | [2, 2, 0, 0] |
  | gameplay/coop | [0, 1, 0, 0] |
  | gameplay/flow | [25, 12, 1, 16] |
  | gameplay/player | [0, 5, 0, 0] |
  | every other area | 0 |

- **The order:** small areas first, each PR standing alone. The views and the thread come last, with the desktop's frame measured at each step.
  1. **T4-1, Coop and Player:** their node lookups become references kept at setup or asked of the actor table.
  2. **T4-2, core/spells:** its lookups.
  3. **T4-3, Combat:** its plain bodies' tree changes and lookups.
  4. **T4-4, core/actors and the row setters:** the parent's transform read once a tick, not at each move.
  5. **T4-5, core/projectiles:** the batch nodes made outside the steps, and its drawn properties set in the frame.
  6. **T4-6, the AI:** its lookups (references kept as it is parented, ready and makes its decoys). Its decoys' tree changes move to T4-7 (2026-11-30). Pooling them in the tree would change the state the walk sees (idle pooled bodies, the live ones' order) and every component would need a reset. Adding them after the steps would move when their ids open and their parts register, so the hash would change. They need the actor kit's way for a body to enter play without the tree.
  7. **T4-7, the actor kit,** in two PRs (2026-11-30): T4-7a the way in and out of play apart from the tree (`Actor.enter_play`, `leave_play`, `TreeLater.add`, `remove`, `in_play` for the simulation's body checks), used by nothing yet; T4-7b the decoys on it (and `free_at_once` for a decoy freed in the steps), the kit's looks added and freed and its bodies' frees through TreeLater. Left for T4-8, with Flow's spawns: a body's own parts added as it sets up in the tree, a dying body's controller moved on, a possession's puppet added. A body enters and leaves play (its id, its components' registrations) apart from the tree, so a body made in a step is in play at once and its node joins the tree after the steps. This covers the decoys (the AI's tree changes) and, in T4-8, Flow's spawns. Also its looks and components made in play queued to the frame, its lookups kept at setup, and its transform reads.
  8. **T4-8, Flow,** in two PRs (2026-11-30): T4-8a the bodies (Flow's enemies and adds and the prop yard's props enter and leave play apart from the tree, handed Flow's services, `ActorServices`; a controller hears its body enter play and move on, `ActorController.entering_play`, `moving_on`; a possession's puppet added through TreeLater): the recorded game's steps change the tree no more. T4-8b the world, in two more (2026-11-30): T4-8b1 the world's transform kept as it is shown (`_world_local`, `_world_global` for Flow's 16 reads); T4-8b2 the world: wizards, a room's placed bodies and an orphaned add enter and leave play apart from the tree, and a whole world swapped in the steps (a run from the stone, the intro's end, the return to the hub) goes through the main thread, `TreeLater.on_main`, its one caller Flow's `_swap_world` (option C, 2026-11-30: the play and the hash unchanged; with the thread, a stall of up to a frame at those moments). Flow's node budget is [0, 0, 1, 0] (the 1 a RoomFight's `scale`, a resource's, not a node's). **T4-8, Flow:** rooms, bodies and the world built and freed outside the steps (queued to the frame, the tick naming them by id), its lookups and its world's transform.
  9. **T4-9, the views' handlers out of the tick:** the about 85 simulation events Feel, the HUD and audio hear, queued to the frame as change 3's hit table does for hits. In two PRs (2026-11-30):
     - **T4-9a, the way and the guard:** a view hears the simulation through `ViewLater` (core/sim/view_later.gd): a call heard during a tick is kept with its arguments and made after the steps, in order, before the tree's changes and the bodies' places shown (so it meets the nodes as the steps left them); outside a tick at once; `TreeLater.on_main` makes the kept calls first. The HUD, audio, Feel's world, room, item, map and settings listeners and the bodies' looks (the hub stone's, a creature's, the dummy's, the face) hear through it. `tests/core/test_view_listeners.gd` counts each view area's direct connections to the simulation in a played game (a run and the hub), held to a budget: Feel 27, the looks 2.
     - **T4-9b, Feel's moments:** the casts, cues, hits, statuses and beams Feel hears, and a body's damage numbers, read what is true only as they are sent (the hit table's row told, the leaving cast, the aim, the body's place as it is hit). Their data moves into the events or the hit table's rows, then they hear through `ViewLater` or the rows, and both budgets go to 0. First part (2026-11-30): `ViewLater.hear_at`, a moment read as the event is sent and handed to the kept call; Feel's casts, cues, beams, staff swaps, possessions, bosses, statuses and downs hear with their moments (Feel's budget 27 → 11). Second part (2026-12-01): a moment that returns null leaves its event (nothing called or kept), so a hit the hit table tells as a row is left as it is sent and shown by its row; Feel's hits, impacts, deaths, reactions, arcs and shot ends, deflects and blocks, the spectacle's and the mouths' wall strikes, a body's damage numbers and the dummy's label hear with their moments (what the manager tells while it sends, a shot's numbers before its slot is reused, a body by its instance id and place). Both budgets are 0: no view's handler runs in the steps. The hit pass at the desktop's caps shows no difference beyond its run-to-run spread (stress `--only=desktop`, two runs each, alternating: 4.92 and 4.31 ms a tick against main's 5.06 and 4.24; a body hit now passes five relays whose moments leave it, and their own cost was not profiled, nor the web measured: if it shows, the walls' strikes can be read from `ROW_WALL` in place of their relays). A creature killed by a hit breaks from its hurt art again, as before T4-9a (its look's kept call for the hit comes first, in send order). Open: a dying body's look may step once more in the tick before its break is read. Left as it was: a row's death cue reads its killing shot's tag from its slot in the drawn frame (`_death_row`; a column for it in `write_death` would end that). With the thread (T4-11), `ViewLater.run` moves to the main thread's frame.
  10. **T4-10, the view's copy:** a copy by object (the owner's decision, 2026-12-01; the other way, a hand-over that parks the tick while the view's scripts run, would let the tick overlap only the renderer, not the view's 11.8 ms of script). At each tick's end the simulation writes what the views draw into a copy the views read, and every view reader moves to it. What the sweep of 2026-12-01 found, heaviest first:
      - **The shots:** the manager's own drawing (`ProjectileDraw.update_draw`, once a frame) reads its per-shot arrays in place (the draw job's `DERIVED` and `SPARK_ARRAYS`; the native `count_draw` and `draw_shots` ask the object they are handed for them by name, and for the room grid, the batches and the draw regions). The tick writes the drawing's own per-slot state too: a shot's tail starts as it spawns (`projectile_rows.gd`), restarts where it jumps (`projectile_moves.gd`, `projectile_places.gd`), lays its last stretch as it ends (`_end_tail`, from the hits, the guards and `_expire`), a deflect and a look set ask for a restyle (`_drawn_seq = -1`), and a spawn and a kill join and leave a tail group (`_join_group`, `_leave_group`). The drawing writes `tail_births_on`, and Feel `spark_motes`, which the tick reads.
      - **The bodies:** the looks stepped from the Tick's `_process` (staff, creature, face, pose, possessed, dummy, elite) and about a dozen passes of Feel (shadows, fall, leap, spawn, light blockers, sounds, markers, the camera) read each body's members (aim, downed, velocity, dashing, telegraph, health, mana). `Actor._look_time` is written by both sides.
      - **The actor table:** about 25 reads a frame across Feel (`open_ids`, `node_of`, `ramp_of`, `team_of`, the seats'), and the rows' places by some views where others read the node.
      - **Spells:** beams, swings, lanes, held sounds and the HUD's staff panels read the carriers and casters; `PulseView`, `PortalView` and `StandInView` are typed copies already, but filled in the frame.
      - **Smaller:** Combat's statuses on a poll, the room grid's seals, the hit table's columns read in place (and `hold`, `read_done` written from the frame).
      - No test holds what a view reads in the frame.
      The steps, each a PR that stands alone and changes no picture (drawn frames compared to the bit where a test can):
      - **T4-10a, the shots,** in two: (1) the drawing's per-slot state is the drawing's alone. The tick appends rows to a log the frame reads first (a shot born at its origin, a tail restarted at a jump, a shot ended with its `seq` and what its last stretch reads, a restyle), bounded when no frame reads it as the hit table is; a slot that ended twice between frames is told apart by `seq`; the groups stay the simulation's (they are state: a spawn joins and a kill leaves one), copied with the view in (2). Built 2026-12-01: `ShotDrawLog` (`draw_log`), taken by `ProjectileDraw.take_log` at the top of `update_draw`; an ended row carries its shot's `seq`, colour, group, ramp, look and tag. (2) a `ShotView` the drawing and the native draw are handed in place of the manager: the manager's own arrays while there is no thread (nothing copied, the web's way for good), a copy made at the tick's end with one. A test draws from a detached copy with the manager's arrays overwritten and its slots reused, on the GDScript and the native path, and compares bytes. Built 2026-12-01: `ShotView` (core/projectiles/shot_view.gd, the manager's `shot_view`). Attached (today), its arrays are the manager's own and its numbers (`_high`, `sim_time`, `_last_delta`, `_group_live`, `_any_solid`, `_batch_total`, `_cap`) are told as a frame's drawing starts. Detached (`detach_shot_view`), `shot_view.copy_from(manager)` fills copies of its own: the per-slot arrays the drawing reads, the groups (`_group`, `_group_count`, `_groups`, `_group_at`), a spawn's `_body` and light numbers and the bodies' meshes, the solid shots' rows, the numbers, and the draw log's rows (the view holds a log of its own then, and the step no longer takes the rows itself). The draw job's arrays are aliases of the view's, and the native `count_draw` and `draw_shots` are handed the view; the C++ did not change (it asks its object for members by name, so the view also shares the drawing's own arrays the kernel writes, and the drawing tells it `tail_births_on`, `tail_births_cap` and `tail_thin_most` before the call). What a step does for the drawing (`_end_tail`, a group joined and left) moved from the draw job to the manager, so no function of the draw job runs in a step but `take_log` past the log's most while attached. `clear`, `set_cap` and a relink (a run's start, a snapshot restored) copy a detached view again at once. `tests/core/test_shot_view.gd` plays two games alike, one detached, overwrites the detached one's manager with no copy and compares every drawn byte, in GDScript and natively. The copy is in GDScript and whole (each array cleared and filled, about 24 arrays of the cap's size a tick): nothing in the game detaches yet, so it costs nothing today. Left for the thread (T4-11): a native copy of the slots below `_high` and when it is called; a card body numbered in a step (`register_body`) still resizes the drawing's `_rooms`, `_batch_counts` and `_draw_out`, and the batch nodes' catch-up at the draw's start reads the bodies' shaders, meshes and count in the manager; the drawing reads the room grid's places itself (`DrawRegions.fit`, with T4-10f); a detached view's log grows while no frame takes it; and the drawing still writes `tail_births_on`, which a step reads.
      - **T4-10b, the hit table:** two tables swapped at the tick's end, not one held and read in place. Built 2026-12-01: the manager's `hit_table` is the tick's alone (its rows forgotten as each step begins, as with no reader) and `hit_view` is the view's, which Feel holds, reads and forgets; Feel names the tick's table only in its moments (`told`, in the steps). `HitTable.hand` moves the tick's rows to the view's table after the rows waiting there: with none waiting (a frame a tick) the two tables' columns change places and nothing is copied, else the rows are copied one by one into columns sized once and doubled (every column but `target`, the nodes). It is called at the tick's end (a new `SimArea.hands_views(call)`, which the Tick calls after its steps and before `ViewLater.run`: the place for the next steps' copies too), at the manager's next step before the rows are forgotten (rows written between ticks), and by Feel as it reads (a manager no Tick steps, a test's rows written by hand: nothing in the game, where the tick's end has handed them over). A row keeps its number through it (`HitTable.first`, `number_of`: its place among every row ever written), so a kept death (`_death_moment`, `_keep_dead`) finds its row in the view's table whichever of a frame's ticks wrote it and whatever was forgotten since; the MOST_HELD bound is the view's table's, tested where it was (a tick's start). A death's row carries its killing shot's spell tag (`write_death`, read by Combat as the death is sent), so its cue reads no slot at the frame. `tests/gameplay/feel/test_feel_hit_view.gd` (the tick's table written over and its slot reused before the frame; three ticks' deaths in a frame; the bound), `tests/core/test_hit_table.gd`, `test_tick.gd`. Left for the thread (T4-11): Feel's own hand-over as it reads (it touches the tick's table, a no-op in the game) goes or waits for the tick; the copy for a frame's second and third tick is GDScript, a row at a time. Measured 2026-12-01: a swap 6 us a hand-over, a copy 0.86 us a row (about 0.25 ms for a tick of 300 rows that is not its frame's first); the stress benchmark (desktop, three ticks a frame, two runs each way) shows no difference beyond its spread (tick parts 13.3 and 14.9 ms a tick against 13.7 and 13.9 on main).
      - **T4-10c, the actor table:** the rows the views read (places, ramps, teams, seats, the open ids) copied at the tick's end beside `shown`. Built 2026-12-01: `ActorsView` (core/actors/actors_view.gd, the table's `view`) answers the table's own questions (`open_ids`, `node_of`, `nodes`, `is_open`, `team_of`, `teams`, `ramp_of`, `seat_of`, the seats' `actor_of_seat`, `home_of_seat` and `shown_of_seat`, `budget_of`, `key_of`, the columns `places`, `radii` and `body_flags`, and `place_of(node)`, a body's row). Attached (today), its arrays are the table's own and its two numbers (`_high`, `_count`) are read from the table as they are asked for, so an id opened outside a tick is seen at once and nothing is copied. Detached (`Actors.detach_view`), `Actors.hand_view` fills copies of its own, eleven arrays of the table's size, each cleared and filled (4.5 us a call, whatever the crowd; nothing in the game detaches yet, so it costs nothing today); the Tick calls it at each tick's end beside the areas' hand-overs (after the steps, before `ViewLater.run`: the table is the Tick's own by type and no area, so it is not joined through `SimArea.hands_views`), and the table itself where its ids change outside the steps (`clear`, a run's start, a snapshot restored, which also links an attached view to the arrays the restore set). Every frame read moved: Feel's passes take the table they are handed and ask its view (`table.view`, so a test's table works as before), Feel's kept handlers and helpers ask `_actor_view()` (`_ramp_of`, `_budget_of`, a flash following a body, `_place_seen`), and the Tick's `_process` hands the looks pass the view (the native `looks_due` is handed the view's node ids under the same call; no C++ changed). `tests/core/test_actors_view.gd` (attached to the bit, detached through two states with every column changed, a restore's new arrays), `tests/gameplay/feel/test_feel_actors_view.gd` (a Feel, its passes and the looks pass on a detached view: the table changed with no hand-over, and a table that counts its questions asked none in a frame), `test_tick.gd` (the hand-over's place), and the guard `tests/core/test_view_reads_actors.gd`: a scan of the view's folders and the frame's functions for a question asked of the table itself, held to a budget of 15 by file, each named. Left: the moments, which are made in the steps and must read the table as it is then (10: `DamageNumbers.start_position`, twice, `FeelCues._body_of`, `_place_of` and `_staff_shown_moment`, `FeelCasts._spell_cast_moment` and `_winding_moment`, `FeelStatuses._downed_moment`, `FeelHits._death_moment`); a mote source's origin as its node is read (`SourceMotes.read`, with T4-10d); two looks' reads of their own body's row (`DummyLook`, `PropLook`: `Actor.place_of`, with T4-10d); the HUD's `spells.shown_of_seat`, twice (through Spells, with the staffs' numbers, T4-10e). Left for the thread (T4-11): an id opened or closed between ticks (a body entering or leaving the tree outside the steps, `TreeLater.run` after the hand-over) is seen by a detached view at the next tick's end, and a node freed meanwhile answers null; after a snapshot restored, a body that writes its row after the table's `rebuild_derived` is copied at the next tick's end too (the restore's caller hands over last); the copy is whole and in GDScript (`clear` and `append_array` give back and take a buffer an array: a native copy of the rows below `_high` would not). Measured 2026-12-01: the stress benchmark (desktop, 200 enemies, two runs each way, alternating) shows no difference beyond its spread: tick parts 14.3 and 14.1 ms a tick against 13.9 and 14.3 on main, Feel's step 2.55 and 2.50 ms a pass against 2.53 and 2.62.
      - **T4-10d, a view row a body:** each body writes what its looks and Feel's passes read into a row of its own at the tick's end (`Actor.write_view`), and the looks read only that; `_look_time` the frame's. Built 2026-12-01: `BodyView` (gameplay/actor/body_view.gd, a body's `seen`), a typed object a body that answers what the views asked the body and its components: `aim`, `velocity`, `intent_move`, `size`, `spawn_style`, `health` and `max_health`, the staff on show (`staff_current`, `staff`, `mana`, `max_mana`, `reach`, `aim_pivot`, `muzzle_position`), the downs (`is_down`, `is_downed`, `is_dying`, `is_spawning` and `spawn_share`, `is_falling` and `fall_share`, `is_airborne` and `air_height`), the Mover's (`is_moving`, `is_dashing`, `move_direction`), the footprint's radius, the protection (`is_protected`, `protect_left`), the controller's telegraph (`is_telegraphing`, `telegraph_progress`, `is_transitioning`: the last two new on `ActorController`, so a look names no AI), the possession's time and bars, a boss's `phase`, and `place_seen` (its row of the table's view); and what it is made of, plain members set once as it is set up (`has_mover`, `has_phases`). It follows the table's view's switch. Attached (today), each answer is read from the body as it is asked for: nothing is copied, and a body changed outside a tick shows at once. Detached, each is the row's own copy, written by `Actor.write_view` alone: at each tick's end (`Actor.write_views`, which the Tick calls just before `Actors.hand_view`, so a frame sees the rows and the table of one tick), as an id opens, and after a snapshot restored. An object and not columns by actor id, because these values live on the node and its components, not in the table: an attached column could only be current by a copy every frame for every body. Treated as fixed, so read from the body: its id, its services, its `data` (a boss's phases are `data.phases`) and `prop`, its ramp, `hand_offset`, `body_offset`, `staff_reach`; and its node (where it is drawn). `_look_time` is the frame's: detached, a step adds its seconds to `_look_ticked` (the tick's) and the hand-over moves them over, the same sums as before; attached, a step adds them to `_look_time` as it did. Moved to the row: the looks stepped from the Tick (`ActorLook.pose_dir`, `StaffLook`, `Face`, `CreatureLook`, `BodyPose`, `PossessedLook`, `EliteLook`, `CopyLook`) and Feel's passes over the bodies (`body_shadows`, `fall_look`, `leap_look`, `spawn_look` and its motions, `away_bars`, `carried_lights`, `teammate_markers`, `gather_door_looks`, `body_sounds`, `light_blockers`' Mover, `stand_ins`' reach, `source_motes`' and `PropLook`'s place). The falls' and the spawns' scans ask the table's view's flags first (`FLAG_FALLING`, `FLAG_SPAWNING`, which the table keeps current, core/actors/README.md, "The body table"), so a frame with nobody falling or spawning in asks no body; the body's row is asked after. `tests/gameplay/actor/test_body_view.gd` (attached to the bit; detached, every answer through two states; the looks, Feel's passes and a wizard's staff look changed with no hand-over; the Tick's hand-over and the looks' seconds) and the guard `tests/core/test_view_reads_bodies.gd`: a scan of the view's scripts for a body's own member read of a name typed as the body, held to a budget of 33 by file, each named (the table's guard went from 15 to 13). Left: moments, which read the body as the event is sent (6: `FeelCues._staff_shown_moment`, 3; `DamageNumbers.start_position` and `_damaged_moment`, 3); set-up hooks of a component's signal, no value read (6: `Face`, `CreatureLook`); `BossPresence` (6: a boss's health told as it changes, with what the HUD shows, T4-10e); `PropLook` (7: its prop's states and its hurt shape's size); `DummyLook` (2, and its step's reads of Combat, `health_of` and `has_status`, which the scan does not count: T4-10f); `light_blockers` (3: a prop's footprint, its box and `solid`, T4-10f); `spawn_motion` (3: the hurt shape's top, measured once a size). Not counted by the scan, and left: a component a look keeps for itself (`StaffLook._downed.revive_progress`, the revive ring; `PossessedLook.possession.driver_ramp`, in its `_draw`); the staff animations (`ActorLook.pose_dir` and `StaffLook`'s `spells.poses()`: T4-10e); the staffs' cast numbers the HUD's panels ask Spells (`firing_cast`, `cooldown_left`, `is_winding`, `cast_index`, `staff_view`: T4-10e; the HUD reads no body itself: its health and mana come as events). Left for the thread (T4-11): a step still steps the looks itself in two places (a body not left for the frame, `tick_step` without `looks_later`: tests and decoys; and a local stop's catch-up in `Actor.step`, which also takes the frame's `_look_time`); a row written as an id opens in the steps is the tick's write (no frame reaches that body before the hand-over); the hand-over itself adds the tick's seconds to the frame's `_look_time` (`write_view`), so it must not run while a frame's looks pass does; the nodes' places are set after the steps (`show_places`); the hand-over is GDScript, a call a body, and too dear to turn on as it is (below): a native copy, or rows written only for the bodies a tick stepped or hit. Measured 2026-12-01: the stress benchmark (desktop, 200 enemies, two runs each way, alternating) shows no difference beyond its spread: tick parts 16.2 and 15.0 ms a tick against 15.0 and 16.1 on main, Feel's step 3.35 and 2.63 ms a pass against 3.02 and 3.18. Feel's passes over the bodies alone (shadows, falls, jumps, spawns; 204 bodies, three runs each way, by a script of the session's, not in the repository) 0.85 ms a frame against 0.94 to 0.98 on main (the flags' gates). The frame's looks pass (`tests/benchmark/looks_cost.gd --enemies=200`, six runs each way; taken while the benchmark still placed its bodies with a stale write, fixed 2026-12-02 in PR #1070) 1.31 to 1.74 ms against 1.20 to 1.49 on main, about 0.1 to 0.2 ms more: an attached answer is a call where the body's member was a read (`seen.aim`, `seen.velocity`, the controller's telegraph). Detached (`looks_cost.gd --detached`): the rows' hand-over 1.1 to 1.8 ms a tick for 204 bodies (5.8 to 8.8 us a body), nothing today, where nothing detaches.
      - **T4-10e, spells:** the carriers' views (beams, swings, lanes, pulses, portals, stand-ins) and the staffs' numbers the HUD shows, taken at the tick's end. Built 2026-12-01: `SpellsView` (core/spells/spells_view.gd, the runtime's `view`; core/README.md, "The spell runtime's view"). It answers what Feel, the HUD and the looks asked the runtime, its carriers and its jobs in a frame: the beams' and the swings' rows as columns (`beams()`, a `BeamView`; `swings()`, a `SwingView`: a point is an array read, where it was a getter called by name), the Pulse's rings, the open portals and the stand-ins (`pulses()`, `portals()`, `stand_ins()`: the three typed views that were there, now held and filled by the view), the staffs' numbers by actor and staff under the runtime's names (`is_winding`, `cooldown_left`, `cast_index`, `firing_cast`, `staff_of`), an actor's aim (`aim_origin_of`, `aim_of`), the body a seat's HUD is about (`shown_of_seat`, asked of the actor table's view), the staff animations (`poses`, a `StaffPoses`) and a spell by its tag (`profile`, `cards_of`). Attached (today), the staffs' arrays, the spells by tag and the beams' and swings' columns are the runtime's own (the carriers' are taken again at each ask: a row laid out wider is a new array), the three typed views are filled as a frame asks, as before, and `poses` is the runtime's: nothing new is copied and a cast made outside a tick shows at once. Detached (`SpellRuntime.detach_view`), `hand_views` fills copies of its own: seven arrays by staff and by actor, the beams' ten columns and the swings' eleven (each `clear` and `append_array`; the spells, the compiled staffs and the animations' keys are shared, they never change once compiled), the three typed views, the spells by tag only after a build was begun or erased (`_profile_edits`), and a second `StaffPoses` (`StaffPosesSeen`: sixteen arrays, the clock and the aims), so a look works its pose out by the same code, and the native `pose_looks` is handed the copy's arrays; no C++ changed (`feel_loops.cpp` is handed Feel's own arrays, `body_looks.cpp` the animations' and the bodies' ids). The Tick calls `hand_views` at each tick's end (`SimArea.hands_views`), and the runtime in `clear`, `begin_run` and `rebuild_derived` (`_link_jobs`, which links an attached view to arrays set anew). Moved: Feel's beams (`feel_beams.gd`, their sounds), the swings' trails, the rings, the portals, the stand-ins, the lanes' and the wind-up flashes' and the held sounds' `is_winding`, `cooldown_left` and aims, the motes' and the barriers' spell by tag (`card_kinds.gd`, `spectacle.gd`), the HUD's staff rows (`panels.gd`: the actor table's guard went from 13 to 11) and the looks' staff animations (`ActorLook.pose_dir`, `StaffLook`, the frame's looks pass). `tests/core/test_spells_view.gd` (the view against the runtime, attached and detached through two states; `clear`; arrays set anew; the spells by tag copied only when written; every state member of `StaffPoses` copied), `tests/gameplay/feel/test_feel_spells_view.gd` (Feel, the HUD's rows and a look on a detached view: a held beam, a swing, a wind-up's lane, a ring, a portal, five stand-ins, staffs in their cycles, a slam's animation; the runtime goes on with no hand-over and each still shows the first state), `test_tick.gd` (the hand-over's place), and the guard `tests/core/test_view_reads_spells.gd`: a scan of the view's folders, the looks and the frame's functions for a question asked of the runtime, a carrier or a job, by name or through `call`, held to a budget of 17 by file, each named. Left: the moments, which are made in the steps and read the runtime as it is then (10: `FeelCasts._winding_moment`, `_moves_along`, `_staff_of_tag` and `_cast_left_moment`, 7; `FeelCues._cue_tag` and `_staff_shown_moment`, 3); a telegraph lane's questions by spell tag (`lanes.gd`, 7: `carrier_pass`, `carrier_reach`, `carrier_pass_length`, `carrier_radius`, `carrier_lane` and `carrier_landing` as it starts, `carrier_landing` each frame for a landing ring), which read the caster's body's width, its anchor, its move's goal and the room's walls beside the spell (with the grid, T4-10f); what never changes, asked of the runtime with no copy (a card's name, icon, numbers and look: `component_*`, `look_of`, `look_shaders`, `still_mote_cards`; a staff compiled for the builder as the pointed card changes, `compile_staff`, `staff_view`, which read cards and no caster; `InfusionTable.published`, a published copy already). `BossPresence` (the bodies' guard, 6) was checked and stays: it sends `boss_health_changed` where its body's signals fire, in the steps and at the tick's end, and no drawn frame reads there. Left for the thread (T4-11): `look_of` reads a card the registry had not scanned at start into the runtime's `_looks` the first time it is asked, from the frame; a moment's kept values hold a `CompiledCast` and a `StaffBase` (shared, never changed); the hand-over is GDScript and whole (the arrays by staff are ACTORS x STAFFS rows whatever the crowd); a step still steps the looks itself in two places (T4-10d), which then read the view's animations; the hand-over must not run while a frame's looks pass is open (`StaffPosesSeen.copy_from` replaces the state the pass's rows were read from); the guard follows a name that holds the runtime (`spells`, a name typed as it, a local set from one), not a carrier kept in a member. Measured 2026-12-01: the stress benchmark (desktop, 200 enemies, two runs each way, alternating) shows no difference beyond its spread: tick parts 17.7 and 17.7 ms a tick against 17.6 and 18.3 on main (Spells' step 0.80 and 0.87 against 0.91 and 0.87), Feel's step 3.87 and 3.86 ms a pass against 3.59 and 3.88. Attached, what moved (`tests/benchmark/spells_view_cost.gd`, 64 beams held, three runs each way, alternating): Feel's pass over the live beams 1.17 to 1.20 ms a frame against 1.28 to 1.60 on main (columns read where getters were called by name), the HUD's sixteen staff rows 71 to 73 us against 67 to 84; the frame's looks pass (`looks_cost.gd --enemies=200`, four runs each way; taken while the benchmark still placed its bodies with a stale write, fixed 2026-12-02 in PR #1070) 1.80 to 1.91 ms against 1.79 to 1.99, no difference beyond the spread (an animation's clock and aim are one call more than they were, `StaffPoses._now` and `_aim`). Detached (`spells_view_cost.gd --detached`): the hand-over 48 us a tick with 64 beam rows of 66 points, of which the beams' rows 4 us and the staff animations 10 us; nothing today, where nothing detaches.
      - **T4-10f, the small ones:** statuses, the grid's seals, Feel's readers of single shots (the shields' shells). Built 2026-12-02 in three parts: the guard and four moves, then the frame's reads of single shots and its writes of the manager (**Second part**), then the looks' last body reads, Feel's `hand_hits` and the walls' fast path (**Third part**, at the end; what the first part's lists below call left is marked where the second did it). **The guard:** `tests/support/view_reads.gd` is what the guards of the views' reads share (which scripts are the frame's: the view's folders, the looks under `gameplay`, `core` and `content`, and the frame's functions of the simulation's scripts, now also the shots' drawing's and Flow's cameras'; a script's members by name; the budget report), used by the three there were (their totals after the port as before it, run each way: 11, 33, 17) and by a fourth, `tests/core/test_view_reads_sim.gd`, which holds by kind and file every frame read of Combat (`combat`), of the room grid (`grid_live`: seals, sleep, shut mouths; `grid_walls`: anything reading the wall grid; `grid_places`: the places), of the projectile manager outside `shot_view`, `hit_view` and its grid (`shots`), every write of the manager from the frame (`writes`), and any other area of the simulation named by its autoload (`areas`: Flow, Cover, Items, Rewards, Coop, Entities, Run, Difficulty; 0, and it stays 0: Feel, the HUD and the audio hear events). It sees a question asked by name (`feel.combat.call("status_left"`), a grid or a manager under a typed name (`outside: RoomGrid`) and straight off `projectiles.grid()`. **Moved:** (1) *Statuses:* `CombatView` (gameplay/combat/combat_view.gd, Combat's `view`) answers `status_left`, `has_status` and `health_of`. Attached (today) it asks Combat; detached (`Combat.detach_view`) it holds copies of the statuses' seconds, the plain bodies' health, which rows are bodies and the rows by node (four arrays `clear` and `append_array`, a dictionary `clear` and `merge`), filled by `Combat.hand_view` at each tick's end (`SimArea.hands_views`), at a run's start and after a snapshot restored; a kit body's health is its view row's (`Actor.seen.health`, with a new fixed `has_health`). Feel's poll of the shown statuses (`FeelStatuses._step_statuses`) asks it, taken by name (`_combat_seen`: Feel names no other area), where `_status_moment` hands `_status_of` Combat itself; the dummy's step asks `actor.combat.view`. (2) *The grid's live answers:* `RoomGridView` (core/projectiles/room_grid_view.gd, the grid's `view`) answers `is_sealed`, `is_awake` and `is_shut_mouth`. Attached, the seals and the sleep are the grid's own arrays and a shut mouth is asked of the grid; detached (`RoomGrid.detach_view`), a copy of the two bytes a place and of the shut mouths' cells, which the grid now keeps beside its wall grid (`_shut_cells`, DERIVED, kept by every writer of a cell's room or mouth mark: `shut_mouth`, `add_wall`, `wall_outside`, `cut`, `clear_walls`), so the wall grid is never copied. `RoomGrid.hand_view` fills it, called by the manager at each tick's end (`ProjectileManager.hand_views`, its hook now: the hit rows, then the grid) and by the grid where places or walls are laid anew; it also works out the places' squares where due (`whole_places`), so the frame that asks first no longer writes `_place_whole`. The foes' edge markers, the mouths' doors and a room's music read it. (3) *Lanes:* what a telegraph's lane asks of the spell alone is `SpellsView`'s (`carrier_reach`, `carrier_radius`, `carrier_lane`, `carrier_pass_length`: each its carrier's answer about the compiled spell, which never changes, so nothing is copied). (4) A shown beam's body colour is its caster's ramp by the actor table's view (`ProjectileManager.ramp_tint(feel._ramp_of(caster))`, where `tint_of` asked the table). No simulation state, hash or snapshot changed; no C++ changed. Tests: `tests/gameplay/combat/test_combat_view.gd` (attached as Combat; detached through two states, by node and by id, a freed body, a run's start and a restore; Feel's poll on a detached view), `tests/core/test_room_grid_view.gd` (attached at once; detached through two states; the kept cells against the wall grid cell by cell through every writer; the squares at the hand-over; the manager's hand-over; the mouths' doors and the music on a detached view), `test_foe_markers.gd` and `test_feel_shown_beams.gd` (a detached case each), `test_spells_view.gd` (the lane's four numbers), `test_tick.gd` (Combat's and the manager's hooks). **Budgets, before and after:** `combat` 5 to 2; `grid_live` 5 to 0; `grid_walls` 8 (unchanged); `grid_places` 59 (unchanged); `shots` 65 to 64; `writes` 6 (unchanged); `areas` 0; and the spell runtime's guard 17 to 13 (`lanes.gd` 7 to 3). **Left by the first part** (each named in its budget; the single shots and the frame's writes were done by the second part, below): *single shots* (`shots` 64): the shields' shells (`barriers.gd`, 17: `ShotView` lacks `_shield`, `_actor`, the anchors and the guarded list, `_members[B_SHIELD * _cap + n]` and `_member_count`; its numbers are told at `publish`, which only the drawing calls, so a reader that steps without it must read them through as `ActorsView` does; `get_solid_half_of` asks the walls' job), a stream's and a cue's caster's anchor (`streams.gd`, `spectacle.gd`, `barriers.gd`: `get_anchor`), `play_cue`'s `get_tag_of`, the room's `bounds()` (4), the drawing's own sparks, tails' numbers and light rows read off the manager (`spectacle.gd`, `spell_light.gd`: VIEW members, 11), and `hand_hits` and the bolt texture in `feel.gd`; the rest are moments and stay (`feel_hits.gd` 22, `feel_statuses.gd` 2, `feel_cues.gd` `anchor_of`, `spectacle.gd` `_wall_moment`). *Lanes* (3): `carrier_pass` (a dash's width, its body's) and `carrier_landing` as a lane starts outside its wind-up's moment, and `carrier_landing` each frame for a landing ring: the runtime must work the landings out at its hand-over (a list the frame writes of what it wants would be a new write of the simulation from the frame). *The last body reads of the looks* (the bodies' guard, 33, unchanged): `prop_look.gd` (its state in `sync`, its hurt shape's size), `spawn_motion.gd` (the hurt shape's top), `light_blockers.gd` (a prop's footprint box and `solid`), and the two the scan does not count, `StaffLook._downed.revive_progress()` and `PossessedLook.possession.driver_ramp()`. *The frame's writes* (`writes` 6): `spark_motes`, `light_rows_wanted`, the bolt texture, a still mote's body numbered and watched (`body_of`, `watch_body`), and `unseen_standing.gd`'s `body.visible`, which the scan does not see; these are this machine's look, so none may become an `InputFrame` command (commands are on the wire and in replays): they need the drawing's members off the manager, or a request the tick takes at its start. *The grid's walls and places* (`grid_walls` 8, `grid_places` 59): the places are laid as a biome is built and fixed in a fight, and the walls once a room, but the solid shots' counts are written in the wall grid's bytes each tick, so `cell_at`, `is_mouth`, `is_hole` and `wall_image` read bytes a tick writes (`void_edges.gd` each frame; the others once a room or a place): T4-10g says what stays (fixed data) and what T4-11 must fence (a room laid while a frame draws). **Left for the thread (T4-11):** a seal or a door changed between ticks (a room laid, Flow's set-up outside the steps) is seen by a detached view at the next tick's end; `RoomGrid._shut_cells` is written by the layers' writers, in the steps or at set-up, never by the frame; both hand-overs are GDScript and whole. Measured 2026-12-02 (a script of the session's, not in the repository; 200 plain bodies each with a status, 40 places, six shut doors; two runs): attached, a question asked of a view is a call more than it was, 0.9 to 1.3 us against 0.7 to 1.0 for `status_left` (asked a shown status every `STATUS_POLL`), 0.24 to 0.34 us against 0.18 to 0.25 for `is_sealed` (a foe a frame while a room is sealed), 0.9 to 1.4 us against 0.43 for `is_shut_mouth` (a mouth a frame; the weak reference to the grid), and the grid's attached hand-over 0.14 us a tick; detached, `Combat.hand_view` 19 to 21 us a tick and `RoomGrid.hand_view` 8 to 10 us, nothing today, where nothing detaches. The stress benchmark was not run for this step: nothing it measures changed but those calls. **Second part** (built 2026-12-02; single shots, the frame's writes, the grid's one writer). `ShotView` (core/README.md, "`ShotView` is also what Feel asks of the shots") now answers what Feel asked the manager, in three parts. (1) *Single shots,* by the manager's names (`guarded_count`, `guarded_slot`, `is_alive`, `get_shield_of`, `get_seq_of`, `get_tag_of`, `get_actor_of`, `get_position_of`, `get_radius_of`, `get_solid_half_of`, `get_look_of`, `get_core_of`, `get_anchor`, `bounds`): `_shield`, `_actor` and `_anchors` joined the copied arrays, the guarded shots are the shield's run of the manager's lists (copied alone, never all the lists), a solid shot's half row is worked out from the view's own row and radius (`ProjectileWalls.solid_half`), and the numbers a reader needs with no `publish` (the guarded count, the bounds) are read through from the manager while attached, as `ActorsView` reads the table's; a slot is checked against the arrays' own length. Moved, a commit each with a detached test: the shields' shells (`barriers.gd`, 17), a stream's and a cue's caster's anchor (`streams.gd`, `Spectacle.play_stream_part`), a cue's shot's tag (`FeelCues.play_cue`), the bounds (4). (2) *This machine's switches of the drawing* moved off the manager onto the view, as its own members, which the frame sets, the frame's drawing reads and no step reads (the orchestrator's decision of 2026-12-02; never a command): `spark_motes`, `light_rows_wanted`, `texture` (handed to the batch nodes as it is set: no member of the manager is written), and the still bodies' watch (`watch_body`, `body_watched`; the manager's functions of those names are gone). A still card's body is looked up among the view's bodies (`body_of`: `_body_shaders` joined the copy), and the spectacle asks the view each frame whether its batches grew (`Spectacle._watch_still_bodies`) where it heard `batches_grown`, which a step may send. (3) *What the last drawing made* is read off the view (`spark_births`, `spark_birth_count()`, `tail_rows()`, `batch_count()`, `batch_mesh()`, `light_count()`, `light_rows()`); the numbers and rows stay the manager's VIEW members, written by the frame's drawing alone (moving them would take them out of `test_native_kernel.gd`'s member-by-member comparison of the two managers). *The grid:* a wall cell's room and mouth marks have one writer, `RoomGrid._change_marks` (a run of cells one after another; `_drop_marks` for all at once, and the grid's sizing), which keeps `_shut_cells`; `test_room_grid_view.gd` keeps its cell-by-cell comparison and reads the grid's script for a write of a mark anywhere else. *A node's `visible`,* which `unseen_standing.gd` sets and the scan could not see: the guard now holds the other way, that no script of the simulation's folders outside the frame's reads a `visible` (none does). No simulation state, hash or snapshot changed; no C++ changed (the kernel asks its object for members by name, and none of those it asks for moved). **Budgets, before and after the second part:** `shots` 64 to 27; `writes` 6 to 0; `combat` 2, `grid_live` 0, `grid_walls` 8, `grid_places` 59 and `areas` 0 unchanged. **Left** (`shots` 27, each named): the moments, which stay (`feel_hits.gd` 22, `feel_statuses.gd` 2, `FeelCues.anchor_of` 1, `Spectacle._wall_moment` 1), and `hand_hits` in `Feel._read_hit_rows` (1): taking the call out fails three test files (`test_feel_hit_rows.gd`, `test_feel_hit_moments.gd`, `test_feel_reaction_rows_frames.gd`) whose rows are written outside a tick (by hand, or by Combat stepped after a manager no Tick steps), and a hand-over at the manager's own step's end does not reach those; in the game it does nothing (the Tick has handed every row), and with a thread the frame must not call it. **What a step reads of this machine's switches:** only `ProjectileDraw._lay_end`, which reads the manager's `tail_births_on` and `tail_births_cap` (whether Feel takes births, and the "Tailless motes" slider) when a step itself takes the draw log (`ProjectileManager.step`, past `ShotDrawLog.MOST_HELD` rows while attached: a headless run, a storm of ticks in one frame); it writes the drawing's own VIEW members alone (`_end_births`, `_end_count`, `_end_wanted`, the tails' per-slot state), none hashed or saved, and a detached view never takes the log in a step. `spark_motes`, `light_rows_wanted`, `texture` and the watched bodies are read by no step. **Left for the thread (T4-11), new here:** `ShotView.copy_from` is still called by nobody in the game (when is T4-11's), and Feel's readers of single shots follow it; `light_rows` hands out the very buffer the batch uploads (the frame's, or the kernel's); a card body numbered in a step grows the manager's `_still_views` only through the frame's `watch_body`, which resizes the list the frame's drawing reads (both the frame's); `batches_grown` is still sent from `register_body`, heard by no view. A cue played inside a tick as its event is sent (`FeelCues.play_cue`'s tag of its shot, `Spectacle.play_stream_part`'s anchor where the cue brought none) asks the view, which detached does not hold a shot born in that tick: with a thread those two are moments and must be handed what they need as the event is sent, as `FeelCues.anchor_of` is. A still body numbered after the game began is watched from the next frame's `Spectacle.step`, where the signal watched it at once: at most one frame of its motes later (Spells numbers every card's body as it starts, so none in the game). Measured 2026-12-02 (scripts of the session's, not in the repository; desktop, three runs each way): attached, eight questions about a shot asked of the view 1.36 to 1.41 us a shot against 1.10 to 1.20 asked of the manager; `barriers.step` with 200 shielded shots 3.40 to 3.44 ms against 3.36 to 3.51 (no difference beyond the spread); an anchor, the bounds and a tag together 0.36 to 0.38 us against 0.29 to 0.40; the spectacle's whole step in that scene 3.60 to 3.64 ms against 3.43 to 3.53; a manager's step and draw of 200 shots 266 to 296 us against 286 to 305. Detached, `copy_from` at the default cap of 6000 about 80 to 137 us against 72 to 96 (three arrays more, the guarded run, the bodies' shaders), nothing today, where nothing detaches. The grid's writers, once a room: 40 walls over 400 000 cells 43 to 45 ms against 23 to 26 (the one writer's checks a cell; a call a row, not a cell), `wall_outside` over 750 000 cells 42 to 43 ms against 29 to 30, a gather door of 64 cells shut or opened 10 us against 7. The stress benchmark was not run: nothing it measures changed but those calls. **Third part** (built 2026-12-02; the looks' last body reads, `hand_hits`, the walls' fast path). (1) *The looks' last reads of the body* are its view row's (`BodyView`, gameplay/actor/README.md, "A body's view row"): a prop's state (`state_id()`, `PropLook.sync`), its hurt shape's reach for a state's cue (`hurt_radius()`, `PropLook.show_state`), a spawning body's hurt shape's top (`hurt_top()`, `SpawnMotion.size_top`), a light-blocking prop's footprint (`has_footprint`, `foot_box_at(feet)`, `foot_solid()`, `light_blockers.gd`), a downed wizard's revive (`revive_progress()`: `StaffLook` keeps no `Downed` now; the row asks the body's `downed` component through a new `ActorComponent.revive_progress`, 0 from any other, so `gameplay/actor` names no script of `gameplay/player`), and the possession ring's colour (`possess_ramp()`, kept by `PossessedLook` as a step redraws). Attached every one is read through from the body as it was. Detached, the state, `solid`, the revive and the ramp are copied each tick (a member or a call, and only for a body that has the part); **the shape** (the hurt shape's reach and top, the footprint's box) is set before a body is added and scaled by `Actor.set_size` alone, so `take` copies it only when the size is not the one it was taken at, and anew as an id opens and after a restore (`retake_shape`), never every tick. `take` also writes the body's small answers out where it called them (`_down`, `spawn_left > 0`, `fall_left > 0`, as the attached answers do), which pays for what was added. *The scan* (`tests/core/test_view_reads_bodies.gd`) now sees a part of the body a view keeps for itself: a name typed as a component (every script that extends `ActorComponent`) or a `Possession`, or found by a component's `of`, and anything asked of it; a test of its own holds what it sees and passes. That found four reads it had missed, all in one moment (`DamageNumbers.start_position`, the hurt shape as the hit lands: a local `hurtbox`), which stay. **Budgets, before and after the third part:** the bodies' guard 33 to 27, which is 23 of the 33 it counted (`prop_look.gd` 7 to 3, `light_blockers.gd` 3 to 0, `spawn_motion.gd` 3 to 0) and the 4 it newly sees (`damage_numbers.gd` 3 to 7); `shots` 27 to 26; `combat` 2, `grid_live` 0, `grid_walls` 8, `grid_places` 59, `writes` 0, `areas` 0, the table's 11 and the spell runtime's 13 unchanged. **Left in the bodies' guard** (27, each named): moments, which stay (`feel_cues.gd` 3, `damage_numbers.gd` 7); set-up hooks with no value read, heard through `ViewLater` (`face.gd` 3, `creature_look.gd` 3, `prop_look.gd` 3) and the dummy's full health once (`dummy_look.gd` 2); and `boss_presence.gd` 6, a sender of events run where the body's signals fire. For T4-11: a set-up hook reads the component's signal off the body as the look is set up, which must be in the tick or before the body is in play. (2) *`hand_hits`:* `Feel._read_hit_rows` hands nothing over; it reads the view's table as the tick's end left it. The three test files whose rows are written outside a tick (`test_feel_hit_rows.gd`, `test_feel_hit_moments.gd`, `test_feel_reaction_rows_frames.gd`) hand over themselves as a tick's end does (`ProjectileManager.hand_views`). Checked in the game before the call went: the four-bot smoke run with a count in its place, 0 rows ever handed by Feel. A manager stepped by hand with no Tick (a benchmark's) still shows its rows, a tick later (`HitTable.begin_tick` hands what the last tick left). `shots` is all moments now. (3) *The walls' fast path:* the one writer stays the one writer (`RoomGrid._change_marks`); a wall's run (`add_wall`, `wall_outside`: the room's mark added, nothing asked of the cell) is written eight cells a step (`decode_s64`, `encode_s64`, `ROOM_EIGHT`) the mouths among the eight cell by cell first, since a shut mouth can come of those alone, and cell by cell for the run's last few; the solid shots' counts in the low bits stay as they are. `test_room_grid_view.gd` lays walls of every width and start over open cells, open and shut mouths and counted cells and compares the bytes and the kept cells with a cell at a time, and its scan for other writers knows `encode_*` as a write. No native twin: the kernels read `_wall_cells` and never write a mark (`native/src/shot_kernel.cpp`), so no C++ changed. No simulation state, hash or snapshot changed. Measured 2026-12-02 (scripts of the session's, not in the repository; desktop, headless; this session's scenes are not the second part's, so its numbers for the same trees differ, the proportions do not). The walls, best of seven, two runs: 40 walls over 400 000 cells laid 16.0 to 16.1 ms before #1073, 29.3 to 29.5 ms on main, 5.0 to 5.1 ms now; `wall_outside` over 750 000 cells 27.4 to 28.3 ms before, 50.4 to 50.5 ms on main, 7.2 to 7.4 ms now. The frame's looks pass attached (`tests/benchmark/looks_cost.gd --enemies=200`, six runs each way, medians): 1.83 to 1.94 ms on main (one run 2.65), 1.89 to 2.40 ms now, no difference beyond the spread (nothing a stray's looks ask changed). The rows' hand-over detached (`looks_cost.gd --detached`, 204 bodies): 6.35 to 7.58 us a body on main (1.24 to 1.53 ms a tick), 5.92 to 6.77 us now (1.15 to 1.33 ms; five runs), nothing today, where nothing detaches. The stress benchmark was not run: nothing it measures changed.
      - **T4-10g, the guard:** a budget of each view area's direct reads of the simulation in the frame, held at 0 as `test_view_listeners.gd` holds the listeners. Built 2026-12-02 in three moves. **(1) The lanes' last reads.** A telegraph lane (`gameplay/feel/lanes.gd`) asked the runtime how wide a dash's pass strikes as it starts (`carrier_pass`) and where a leap sets its caster down, as it starts outside its moment and each frame for its ring (`carrier_landing`). Both are `SpellsView`'s now (core/README.md, "The spell runtime's view"). Attached the view answers as the runtime does when asked, so the feet ring of a homing leap's wind-up, the slide at take-off and the lanes' openings and endings are as they were (`test_ai_telegraph.gd`, `test_tomb_cudgel.gd`, `test_ai_hop.gd`, `test_old_broom.gd` unchanged and green). Detached the runtime works them out itself at its hand-over, for what it knows is winding up (`SpellCasts.winding_tag`: a row a staff winding a cast with a pass or a landing, `SpellsView._wound`; no list the frame wrote), and the moves' goals are copied for a leap that has left, so `is_winding` and the landing are of one hand-over (`test_spells_view.gd`: a leap through its wind-up and its flight and a dash's pass, compared with the runtime at each hand-over, and held between two). No simulation state, hash or snapshot changed (the new members are the view's). Measured 2026-12-02 (a script of the session's, not in the repository; three runs): attached, `carrier_landing` asked of the view 3.03 to 3.17 us a call against 2.74 to 3.05 asked of the runtime (a ring a frame), `carrier_pass` 2.62 to 2.76 us against 2.57 to 2.62 (once a lane), and the attached hand-over is 0.10 us a tick as before; detached, the wound rows 10.3 to 10.9 us a tick with two casts winding (nothing is looked at while nothing winds), the goals' copy 0.47 to 0.50 us, the landing asked of the view 1.64 to 1.79 us; nothing today, where nothing detaches. No allocation a frame: the wound lists only grow. **(2) What is left, each named as what it is.** Every other read of the spell runtime (10) and of the actor table (11) is a moment: each sits in a function a view hears with (`ViewLater.hear_at`'s third argument) or in a helper only moments call (`FeelCues._cue_tag`, `_body_of`, `_place_of`, `anchor_of`, `body_moment`, `FeelCasts._moves_along`, `_staff_of_tag`, `FeelHits._told`, `DamageNumbers.start_position`; every caller checked, and held by the guard). Nothing was a frame read behind a live fallback. The wall grid's 8 (the orchestrator's decision of 2026-12-02: the wall grid is megabytes and is not copied a tick): 7 are set-up reads, once after a laying (`MouthLooks._find` and its two helpers 4, `PartyMapView.floor_of` 2, `Spectacle._fit_marks`'s `wall_image` 1); 1 reads the walls each frame and is in the list (d). **(3) The rule** (`tests/support/view_reads.gd`, held by `tests/core/test_view_reads_actors.gd`, `test_view_reads_bodies.gd`, `test_view_reads_spells.gd`, `test_view_reads_sim.gd`): the frame asks the views. A direct read of the simulation in the frame's code is an error with its file, its line and the view to ask, unless it is a NAMED ALLOWANCE: a category, a file, a function and an exact count (over fails, under fails naming the new count, an allowance with nothing left fails). A moment's allowance must name a function heard with `hear_at` or a moments' helper, and a helper called outside a moment fails. Plain frame reads: 0. The allowances, 2026-12-02: **(a) moments, 60:** the actor table 11 (`feel_casts.gd` 2, `feel_cues.gd` 3, `feel_statuses.gd` 2, `feel_hits.gd` 1, `dummy_look.gd` 1, `damage_numbers.gd` 2); a body 10 (`feel_cues.gd` 3, `damage_numbers.gd` 7); the spell runtime 10 (`feel_casts.gd` 7, `feel_cues.gd` 3); Combat 3 (`feel_statuses.gd`: `_downed_moment` 2, and `_status_moment` 1, which hands Combat on whole and is counted since this step); the shots 26 (`feel_cues.gd` 1, `feel_hits.gd` 22, `feel_statuses.gd` 2, `spectacle.gd` 1). **(b) set-up, 21:** a look's hooks of its body's signals and its fixed numbers 14 (`face.gd` 3, `creature_look.gd` 3, `prop_look.gd` 3, `dummy_look.gd` 2, `boss_presence.gd` 3, each in `setup`; `boss_presence.gd` connects its body's signals directly, not through `ViewLater`, being a sender that runs in the tick: see (d)); the walls once after a laying 7 (`mouth_looks.gd` 4, `party_map_view.gd` 2, `spectacle.gd` 1). **(c) the grid's places, 59,** in 16 files (`draw_regions.gd` 10, `mote_regions.gd` 10, `marks.gd` 8, `room_hearing.gd` 5, `mouth_symbols.gd` 4, `party_map_view.gd` 4, `foe_markers.gd` 3, `mouth_looks.gd` 3, `kind_air.gd` 2, `room_tints.gd` 2, `unseen_dark.gd` 2, `unseen_rooms.gd` 2, `air_motes.gd` 1, `feel.gd` 1, `spectacle.gd` 1, `void_backdrop.gd` 1): fixed content, direct on the rule that places are laid only when no frame draws (the orchestrator's decision of 2026-12-02; "For T4-11" below). **(d) what could not be moved, 4 reads in 2 files:** `void_edges.gd` `shows` 1 (`RoomGrid.cell_at` for each mote the void gives off, every frame: is there a room wall here that is no mouth. Its answer changes only when a room or a piece is laid, a wall laid, a lip cut or a mouth added (a door shutting writes mouth cells only, which it leaves out), but it is read from the wall grid's byte, whose low bits the solid shots' counts write each tick. It needs the walls' marks apart from the counts, a grid only a laying writes: a copy of the walls, not built here by the decision above); `boss_presence.gd` `_tell_health` 3 (no frame read at all: a sender of `boss_health_changed` that runs where its body's signals fire, in the tick, and after a restore; it is in the frame's code only because it is a look by its script). The scans' gaps closed here: a member named by a name the scan cannot read (`x.call(NAME)`: counted); a name set from a holder with no type (`var m = feel.projectiles`, `var t := feel._actor_table()`); a cast in place (`(x as Health).y`, `(x as RoomGrid).cell_at`); a carrier kept by a view (a name typed as a carrier's class: whatever is asked of it counts); Combat handed on whole to a function (counted where it is handed); the drawing's reads of its manager (`pm.` anywhere in `projectile_draw.gd`, but the manager's `VIEW` list, which is the drawing's own, and two services) and the manager's own members by their bare names in its frame's functions (none found of either); an indexed write (`projectiles.x[i] = `); a member's own line outside every function (`var x = spells.y()`), for the spell runtime's and the simulation's guards. Still open, said in each guard's header: a member named through `call_deferred`, `callv` or a `Callable` made by name; a member's own line for the table's and the bodies' guards; a holder handed on whole to a function that asks it under a name with no type (the spell runtime, the grid, the manager; a table set from another untyped name); a body held as a plain `Node`; a holder kept in a container; a helper called through a `Callable`. Each guard has a mutation check: a scratch script with a frame read of each kind fails, each read with its file, its line and the fix. Not run locally: `test_content_determinism.gd` (left to the PR's check).
  11. **T4-11:** the tick on its own thread, on the desktop.
      - **The plan** (2026-12-02): [perf-t4-11.md](perf-t4-11.md): the model (the tick cut into an open, the steps and a close; only the steps leave the main thread), the gates, and the steps T4-11a to T4-11n, with every line of the list below answered.
      - **For T4-11,** gathered from the notes T4-10a to T4-10g left (each entry above has the detail):
        - **Laying is a hand-over point** (decided 2026-12-02). The grid's places (59 direct reads) and the walls' set-up readers stay direct on the rule that a biome's laying (`add_place`, `add_wall`, `cut`, `add_mouth`, `wall_outside`, `set_holes`) runs only when no frame draws: the tick's thread stops, the laying and the views' set-up reads of it run (`MouthLooks._find`, `PartyMapView.floor_of`, `Spectacle._fit_marks`: today they run in the first frame after the laying, not at it), then it goes on. Who writes the walls' marks, checked 2026-12-02: `BiomeWorld` as it lays a piece, Flow's room set-up (`add_wall_body`, `add_hole_body`, `set_holes_outside`), the manager's `set_walls` and `set_holes`, and the doors (`lock_doors.gd`, `gather_doors.gd`: `shut_mouth`), which run in the steps and write the room's mark on mouth cells only. So two of the set-up readers read what a step may write: `wall_image` (the floor marks' walls) and `PartyMapView.floor_of` read the room's mark of a mouth's cells, shut or open as they are then. `void_edges.gd` reads a wall's byte every frame (list (d)) and takes no mouth's cell, so the doors do not change its answer: give it the walls' marks apart from the solid shots' counts, or fence it.
        - **When the copies are taken.** `ShotView.copy_from` is called by nobody in the game yet, and Feel's readers of single shots follow it; every other view has its `hand_view` at the tick's end (`SimArea.hands_views`) but nothing detaches. A hand-over must not run while a frame's looks pass is open (`Actor.write_view` adds the tick's seconds to the frame's `_look_time`; `StaffPosesSeen.copy_from` replaces the state the pass's rows were read from).
        - **What the copies cost detached** (GDScript, whole): the bodies' rows 1.15 to 1.33 ms a tick at 204 bodies, a call a body, too dear to turn on as it is (a native copy, or rows written only for the bodies a tick stepped or hit); `ActorsView`'s 11 buffers and `SpellsView`'s arrays (ACTORS x STAFFS rows whatever the crowd) give back and take a buffer each a copy (`clear` and `append_array`); the shots' about 24 arrays of the cap's size want a native copy of the slots below `_high`; the hit table's copy for a frame's second and third tick is a row at a time (0.86 us a row); `Combat.hand_view` 19 to 21 us and `RoomGrid.hand_view` 8 to 10 us a tick; the lanes' wound rows about 5 us a winding cast.
        - **The frame still writes what a step reads, and a step what the frame draws by.** The manager's step takes the draw log past `ShotDrawLog.MOST_HELD` while attached, and a detached view's log grows while no frame takes it; the drawing writes `tail_births_on` (and the frame owns `tail_births_cap`, `tail_thin_most`), which a step reads; `register_body` in a step resizes the drawing's `_rooms`, `_batch_counts` and `_draw_out`, and the batch nodes' catch-up at the draw's start reads the bodies' shaders, meshes and count in the manager; `light_rows` hands out the very buffer the batch uploads; `look_of` reads a card the registry had not scanned into the runtime's `_looks` the first time the frame asks.
        - **Moments that are not moments yet.** A cue played inside a tick as its event is sent asks the view for its shot's tag (`FeelCues.play_cue`) and its caster's anchor where the cue brought none (`Spectacle.play_stream_part`): detached the view does not hold a shot born in that tick, so both must be handed what they need as the event is sent, as `FeelCues.anchor_of` is. A lane played for a wind-up that ended in the tick it began (a cancel) finds no row for its pass or its landing in a detached view; and a lane kept through another cast's wind-up of its staff has no row for its own tag.
        - **Between ticks.** An id opened or closed between ticks (a body entering or leaving the tree outside the steps, `TreeLater.run` after the hand-over), a seal or a door changed by a set-up outside the steps, and rows written outside a tick are seen by a detached view at the next tick's end; a node freed meanwhile answers null. After a snapshot restored the restore's caller hands over last.
        - **Set-up in the frame.** A look's set-up hook reads its component's signal off the body as the look is set up (`face.gd`, `creature_look.gd`, `prop_look.gd`, `boss_presence.gd`; the dummy's full health), which must be in the tick or before the body is in play. A row written as an id opens in the steps is the tick's write. A step still steps the looks itself in two places (`tick_step` without `looks_later`: tests and decoys; a local stop's catch-up in `Actor.step`, which also takes the frame's `_look_time`), and those read the view's animations. A body's shape in its row is copied only when its size changed, and anew after `seen.retake_shape()` (as its id opens, after a restore; T4-10f): a hurt shape or a footprint changed any other way after the body is in play is not seen by a detached row.
        - **The guards' open gaps** (above): a holder handed on whole under a name with no type, a body held as a plain `Node`, a holder in a container, a helper called through a `Callable`.

### 3. Hits as one batch a tick, Feel's hit looks in its frame

**Evidence.**

- At the web's caps the kernel is 0.74 ms of the 3.81 ms hit pass; at the desktop's, 1.73 of 10.47.
- The rest is GDScript. Each hit sends `projectile_impact` and `projectile_hit` one at a time, to five to seven listeners each: 2.6 ms a tick (web's caps) and 5.3 (desktop's), in the slower profiled runs.
- 36 to 129 hand-backs a tick go back to GDScript to be resolved.
- Feel's listeners (1.4 and 3.0 ms a tick) do view work inside the simulation's tick.
- Nobody measured how much of a listener's 13 to 35 us a call is the sending and how much is work that a batch would still do.

**The change.**

- The hit pass writes what it found into a hit table: packed arrays a tick, one row for each merged hit or impact, in the order the hits are sent now.
- Combat applies the table in one function, in row order. Spells' and the mouths' listeners read the same rows.
- Feel reads the tick's impact rows once a drawn frame, in its own step.
- The hand-backs that are only arithmetic (a wall end, the health ask) are answered in the kernel, from a column Combat keeps: a body's health, and whether it takes hits.

**What it saves, and where.**

- **Out of the tick:** all of Feel's 1.4 and 3.0 ms, plus part of Combat's listener and the hand-backs.
- **Of that, moved, not removed:** Feel's work still runs in the frame. On the web it stays on the main thread. On the desktop it goes to Feel's workers (change 1's F5).
- **The tick's figures in the ranking table are what leaves the tick.** The frame on the web gains less: about 0.5 to 1 ms at the web's caps **(estimate)**, plus the catch-up's multiplier while the frame is over budget.

**Risk.**

- Determinism: the hits must be applied in exactly today's order. That includes what a listener changes in the middle of the pass, such as a death, or a status that changes the next hit.
- `tick_hash.gd`'s four biomes must stay identical, native on and off.
- Feel must show the same thing in the same frame, and the hit shares (`hit_shares.gd`, `body_looks.gd`) must count the same hits.
- The kernel's answers need their GDScript twin and a byte test (`test_native_kernel.gd`).
- The table is sized once, like the manager's slots.

**PRs.**

- (H1) the hit table, and Combat applying it, with the events kept as wrappers for the other listeners;
- (H2) Feel's hit, damage and death looks read from the table in its frame;
- (H3) Spells' and the other listeners on the table, then the per-hit events removed;
- (H4) the wall-end and health-ask hand-backs answered in the kernel.

H1 starts with the listeners' profile in the 4p fight, which this report lacks.

**What was measured and done (2026-11-28).** Every figure in place, in the 4p fight at the web's caps (`stress.gd -- --only=web`), main and the branch alternated on the same machine.

- **H1 (#997), H2 (#1001):** as above.
- **H3b (#1005): Combat's own per-hit work.** Its hit apply was about 0.55 ms a tick, but Combat's own code was only 25 to 50 us of a strike's ~200 us; the rest was the listeners its events reach. Two cuts (one actor-table lookup a strike, a reaction's status mask read first) took about 3%. Nothing larger was worth a change.
- **H3d (#1011): reactions and arcs as rows.** Feel's reaction look left the tick: 285 → 2.7 us a call, about 0.37 ms a frame. It is read before the frame's other rows, as it was shown in the tick. A cue Feel still plays in the tick, sent after a reaction, now draws its flash before the reaction's; the owner said yes to that.
- **H3d2 (#1013): a death's break into motes in the frame.** The body is read in the tick and its motes given off from that at the frame: 344 → 84 us a death in the tick. A mote spawn Feel still makes in the tick, after a death in the same frame, now draws its random numbers before the death's: the same counts and kinds of motes, scattered differently; the owner said yes.
- **H3c: dropped.** The actors' `damaged` listeners are about 21.5 us a hit; the AI's grudge (4.4) stays. Of the looks' ~17 us, only the damage numbers (~8 us) can leave the tick without a visible change. The creature's hurt pose must stay, because the death break reads its art in the same tick; the face's mood races the AI's team call. About 0.03 ms a tick, not worth a look difference.
- **H4 in the kernel: dropped. H4a instead (#1014).** The hand-backs were measured in place:
  - Combat's asks: 25 a tick at 18.6 us (room 8.8, damage 6.7), about 0.47 ms. Plus the kernel's re-entry after each, at 2.8 us.
  - Shots handed back at a wall: 9.1 a tick at 51.6 us. Nearly all of that is events that must go out anyway (the wall impact, the expiry, the payloads).
  - Answering the room ask in the kernel needs live state in columns: health that Health, heals, items and falls change outside Combat; protection that runs out with time; down, dying, hex and barrier. Kept exact, that is a refresh of every body every tick (0.1 to 0.2 ms) or a writer in every path that changes them. That leaves about 0.3 ms at best, for a large risky change.
  - H4a makes Combat's room answer look its body up once, with the same answer: 8.6 → 5.9 us an ask, about 0.07 ms a tick.
- **H3: Spells' and the other listeners on the table, the per-hit events removed.** Measured, not built:
  - The per-hit events cost 0.38 ms a tick: wall impacts 10.8 a tick at 9.6 us, body impacts 26.5 at 3.1, `projectile_hit` 27.7 at 7.1.
  - Spells' on-hit work stays in the tick (0.10 ms), and so does Combat's hit stop on impact.
  - What could leave:
    - `projectile_hit`'s sending and Combat's early return: about 0.075 ms;
    - the wall impacts' view listeners (still motes, mouth flares) onto the wall rows, and their sending: about 0.085 ms;
    - the body impacts' sending and Feel's early returns: about 0.04 ms.
  - At most about 0.2 ms a tick, realistically 0.12 to 0.15, across four areas, and with the same in-tick ordering question as H3d for the view listeners.

### 4. The tick on its own thread, beside the drawing (desktop only)

**Evidence.**

- On the main thread today the frame is the tick plus the view: 9.0 + 11.8 ms in the 4p fight.
- Measured again on 2026-12-02 on the owner's PC, headless (T4-11a, [perf-t4-11.md](perf-t4-11.md), section 6a): 3.9 + 5.2 ms in the 4p fight, and 13.4 ms a tick at the desktop's caps.
- On a thread of its own, the tick would run while the main thread draws the last tick's state. The frame becomes the larger of the two: 11.8 ms instead of 20.8 at one tick a frame, about 1.8x on its own.
- The catch-up spiral goes away while the tick fits its 16.7 ms.
- On the web nothing changes: it has no threads.

**The change.** This is sim-native's "later" goal:

- Nothing the simulation writes lives on a node: the body table (change 2) for the bodies, the manager's arrays (already) for the shots, and the other areas' state likewise.
- At the tick's end the view gets a copy of what it draws (double-buffered), and the nodes are set from it on the main thread.

**Risk.**

- It touches every simulation area.
- Godot's scene tree is not thread-safe, so the tick may touch no node.
- "One clock" holds: the tick still steps in its written order.
- Determinism holds: the code that steps is the same.
- Online play is unchanged: input frames go in at the tick's start.
- **This is the largest change in this file.** It is worth doing only after change 2, with the owner's decision (Q3).

**PRs** (after C6): one an area for its state off the nodes (Spells, Flow, Cover, Combat, Items, Rewards), then the view's copy, then the thread.

### 5. The drawing batched

**Evidence (counts only).**

- The 4p fight draws 1,659 canvas items, 316 draw calls and 94k primitives a frame.
- It draws 34k mote rows a frame, of which 28% are alive, in 218 mote MultiMeshes holding 104k instances.
- The bodies are 361 Sprite2D and 69 faces.
- What these cost on a GPU, and in the Mobile renderer's CPU, is not measurable here.

**The change**, if the owner's benchmark says the GPU or the renderer is the frame:

- the bodies drawn in one MultiMesh per layer (body, face, outline) from the looks' rows, in place of a Sprite2D per part;
- the motes' chunks packed so that dead rows are not drawn: fewer chunks per view, and the views share them.

**Risk.** View only, but the look must not change:

- pixel compares;
- the Smooth rule (whole pixels, the frames between looks);
- draw order where bodies overlap.

### What does not make the top five

- **Thinking less often** (THINK_EVERY 3 to 6): cheap to do, but it changes how foes play, and it saves less than change 2. It would remove at most about half of the think's 1.57 ms in the 4p fight, about 0.8 ms a tick. That is the owner's call (Q4).
- **Fewer nodes per body for its own sake:** 186 of the fight's 4,230 nodes process. What a body's nodes cost apart from the calls between them was not measured here; change 2 removes the calls.
- **The physics server:** the engine's own time a frame is about 0.9 ms headless (the physics server, the message queue, the frees). The game does not use the physics server for its bodies or shots.
- **A native walk for rays that hit** (later, the owner's call of 2026-11-29): a ray that hits (a zap, a chain's jump, a beam's hit) walks the crowd's cells in GDScript (`ProjectileRays._ray_path`), about 22 µs for a zap's 60 px ray in a crowd of 100, and sends its hit, about 26 µs more (#1024's `tests/benchmark/zap_cost.gd`). `ShotKernel.ray_walks` already walks rays between hits; a walk for rays that hit, handing the bodies back to the GDScript that sends their hits, would cut the first part for zaps, chains and beams alike, with no change in play. Not now: a task for later.
- **The renderer setting:** the desktop already draws with Mobile (Vulkan or Direct3D 12) and the web with Compatibility. Whether Mobile beats Compatibility on the owner's PC can be one more run of the owner's benchmark (`--rendering-method gl_compatibility`). It is not a change.

## Tried and dropped: rooms out of sight off the tree (2026-12-25)

The question: a world run's frame on the web costs about twice a chamber run's with one player standing still (main thread 14.4 against 8.1 ms, 9,700 nodes against 1,470). Would taking the drawn nodes of rooms out of sight off the tree win it back? No: about 1 ms, where 3 was the least worth its two or three PRs. Measured by a throwaway patch (web release build, `1p near web`, software drawing on a 4-core machine; the frame as it is: 14.2, 14.8 and 15.0 ms, 9,500 nodes).

| Taken away | Nodes left | Gain a frame |
|---|---|---|
| The looks of the bodies out of view | 8,550 | about 0.6 ms (one run, near the noise) |
| The layouts of the rooms out of view | 5,870 | about 0.4 ms (one run, near the noise) |
| Both (two runs, off and on again within each) | 4,790 | 1.0 and 1.3 ms |
| All of it, simulation too: rooms laid to 500 + 100 px in place of 1,472 + 640 (two runs) | 3,740 | 2.0 ms, and the tick 4.5 to 3.6 |
| Rooms laid to 900 + 300 px (one run) | 5,460 | about 0.8 ms |

- The fourth row is the ceiling, not a choice: 500 px is too short a reach once the camera zooms out.
- Why so little: `PieceLaying` frees the rooms further off and rests their bodies already, many of the nearer ones are hidden, and a node that stands still costs next to nothing.
- Video memory: off the tree saves 3 MB; the layouts deleted too, about 150 of 1,013 MB, but then a room that comes back makes its textures again (not measured).
- Putting a room back, its nodes kept: 0.3 to 0.6 ms, 2.9 at worst.
- Where the gap is instead: spread over Feel's cover and spectacle (about 1.2 ms each over a chamber), the status looks, the light, the props' and the puzzles' looks; none is worth more than about 1.3 ms.

## Open questions for the owner

- **Q1. Which is the frame on your PC?** Run `Spellmerge.exe -- --benchmark` and send the table, or its screenshot. If the GPU's ms is most of the frame, the drawing (change 5) comes first. If the simulation plus Feel are most of it, changes 1 to 3 come first.
- **Q2. Must every kernel keep its GDScript twin?** The web build has the native module too. So the GDScript runs only with `--no-native`, in the editor without a built module, and in the byte-for-byte tests. Keeping a twin is a large part of the work of changes 2 to 4 (most of a kernel PR's tests and review, **estimate**). Dropping it for the new kernels (C++ only, the same code on the web) would cut that work, but it loses the fallback and the reference.
- **Q3. The tick on its own thread (change 4):** is it worth its size, 8+ PRs touching every simulation area, for the desktop only? It is the one change here that gives the desktop about 1.8x on its own.
- **Q4. May the game change for speed?** For example, foes perceiving and deciding less often, or fewer looks for each hit in a crowd. Each would be a measured trade, recorded as a new baseline, never a silent change.
- **Q5. The web:** should it stay on one thread, or should we try a threaded web build? A threaded build needs cross-origin isolation headers from the host, which itch.io offers as a setting. Or should its caps (100 foes, 1,000 shots) be lowered to fit the 1.6x it pays?
  - **Answered (the owner, 2026-11-28): a threaded web build, and only it** (no single-threaded fallback; a browser without cross-origin isolation does not run the game). Done in Claude's files: the Web presets export the threaded templates, Godot's service worker adds the isolation headers where the host sends none, and the native pool runs a loop on at most 4 threads on the web (`native/README.md`, "Threads"). The build scripts and the hosts are the owner's (the PR's open questions).
  - **Measured (headless Chromium, 4 cores, the stress run with the render loop off, three runs each):** the tick is 15.4, 15.0 and 17.6 ms on one thread and 16.4, 16.0 and 16.2 threaded; the frame is 65, 63 and 76 ms against 70, 70 and 69. No difference beyond the noise: the tick is GDScript on the main thread, and the native pool goes wide only past 32,768 shots (the web's cap is 1,000). Threads pay on the web only once the tick, or Feel's effects (`feel_jobs.gd`, still one thread on the web), run off the main thread.
