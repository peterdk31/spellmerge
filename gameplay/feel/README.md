# Feel

## Purpose

Hit-stop's look, screen shake, juice presets, and everything drawn or heard only: motes, floor marks, spell light, mist, cues, sounds, cameras, the split screen, markers and the biome's looks.

Feel only reacts: it never changes damage or outcomes. Hit-stop is the game's (`gameplay/combat/hit_stop.gd`, `HitStop`): Feel holds nothing, never touches `Engine.time_scale`, and draws what the holds do. A cue's `hold`, `hold_target`, `hold_shot` and `stop_game` are read by `HitStop`, not Feel.

## Contract

- **Public entry script:** `gameplay/feel/feel.gd`, the autoload `Feel`. Other code uses only it and its events; nothing else in the folder is public. Settings: `Feel.shake_enabled`, `set_spell_light`, `set_shadows`, `set_fog`, `set_ambient_particles`, `set_environment_interaction`, `set_split_mode`, `set_gpu_effects`; limit `Feel.PARTICLE_LIMIT`. Tests reach parts through accessors (`spectacle()`, `motes()`, `marks()`, `light()`, `cover()`, ...).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Feel may use `core/` and the registry; `core/` never depends on it, content never reaches into it. Areas never call each other directly; they talk through events ([gameplay/README.md](../README.md)).
- **Events:** sends none. Listens to the events `core/events/events.gd` defines for it (the table in [gameplay/README.md](../README.md) matches): hits and deaths (`projectile_impact`, `hit_landed`, `damage_dealt`, `enemy_died`, `player_downed`, `heal_dealt`, ...), casts and carriers, cues (`cue_shown`), statuses and reactions, rooms (`room_entered`, `room_built`, `cover_changed`, `rooms_cleared`, ...), the biome's doors, runes, rewards and items, and the settings' `*_changed`. Caster-keyed events carry the actor id; Feel reads ramp, seat and budget from the actor table.
- **Feel hears the simulation through `ViewLater`** (perf plan T4-9, core/sim/README.md "The tick"): `ViewLater.hear(events.room_built, _on_room_built)`, never `connect`, so what a tick tells is heard after its steps. An event whose look reads what is true only as it is sent hears it with a moment (`ViewLater.hear_at`, core/sim/README.md "The tick"): a cast's, cue's, carrier's, staff swap's, possession's, boss's, status's or down's moment (a `*_moment` function of its job) reads the spell, staff, aim and the bodies' places then, and the cues it plays use them (`FeelCues.begin_moment`: a followed flash sits from its body's place then, `_place_now`; a `stream` starts from the caster's anchor then, `CueContext.anchor`; a wind-up lane's landing ring, `lanes.gd`). A moment reads the simulation only. Its hits hear the same way (`feel_hits.gd`, `feel_statuses.gd`; `tests/gameplay/feel/test_feel_hit_moments.gd`): the moment of an event the hit table tells as a row (an impact, a hit's damage and kind, a reaction, an arc) returns null, so the event is left as it is sent and its look is the row's (`FeelHits.read_rows`), and a hand-sent one's hands what the manager tells while it is sent (`impact_*`); a death's hands its row, its body's instance id and place, and the body is read after the steps, before the tick frees it; a shot's end, deflect and block hand the shot's heading, colour, look, tag, place, `seq` and shield charges then (its slot may be another shot's later). The spectacle's and the mouths' wall strikes leave an impact on a body. Feel connects to no event the steps send: `tests/core/test_view_listeners.gd` holds it to 0.
- **The actor table is read through its view** (perf plan T4-10c): the frame's passes and the kept handlers ask `Actors.view` (`ActorsView`, core/actors/README.md, "The views' copy"), never the table, which a tick on a thread of its own writes while a frame is drawn. `feel.actors` (else the autoload) is still the table Feel is handed; `_actor_view()` is its view, and what the helpers read (`_ramp_of`, `_budget_of`, `_place_seen`: a body's row for a flash that follows it). A pass handed the table (`step(table, ...)`) takes `table.view` first. Only a moment (`ViewLater.hear_at`, made in the tick's steps) asks the table itself, `_actor_table()` and `Actor.place_of`: `FeelCues._body_of`, `_place_of` and `_staff_shown_moment`, `FeelCasts._spell_cast_moment` and `_winding_moment`, `FeelStatuses._downed_moment`, `FeelHits._death_moment`. `tests/core/test_view_reads_actors.gd` fails on a new question asked of the table in Feel or the HUD; `tests/gameplay/feel/test_feel_actors_view.gd` plays Feel on a detached view.
- **A body is read through its view row** (perf plan T4-10d): what a pass reads of a body past `node_of` is `body.seen` (`BodyView`, gameplay/actor/README.md, "A body's view row"): `seen.is_falling()`, `seen.fall_share()`, `seen.air_height()`, `seen.spawn_share()`, `seen.health`, `seen.is_downed()`, `seen.muzzle_position()`, `seen.size`, `seen.place_seen()`. Of the body itself a pass reads its node (where it is drawn, whether it is in the tree) and what no step writes (its id, its `data`, its `prop`, its ramp, its art's points). A moment still reads the body. `tests/core/test_view_reads_bodies.gd` fails on a new read of a body's own member in Feel, the HUD or a look, and names what is left by file; `tests/gameplay/actor/test_body_view.gd` plays the shadows, the falls, the jumps, the spawns, the away bars and the carried lights on detached rows.
- **The spell runtime is read through its view** (perf plan T4-10e): what a frame draws of Spells' live state is asked of `Spells.view` (`SpellsView`, core/README.md, "The spell runtime's view"), never the runtime, its carriers or its jobs, which a tick on a thread of its own writes while a frame is drawn. The beams and the swings' trails read columns (`view.beams()`, a `BeamView`; `view.swings()`, a `SwingView`), the Pulse's rings, the portals and the stand-ins one typed thing each (`view.pulses()`, `view.portals()`, `view.stand_ins()`), and a lane, a wind-up's flash and a held sound ask the staffs' numbers (`is_winding`, `cooldown_left`, `aim_origin_of`, `aim_of`) and a hit's cards its spell by tag (`profile`, `cards_of`) of `SpellsView.seen_of(spells)`: the runtime's view, or a test's stand-in that answers by the same names. Asked of the runtime still: what never changes (a card's look, `look_of`, `look_shaders`), a moment's reads (`ViewLater.hear_at`, made in the tick's steps: `FeelCasts._winding_moment`, `_cast_left_moment`, `_moves_along`, `_staff_of_tag`, `FeelCues._cue_tag`, `_staff_shown_moment`), and a telegraph lane's questions by spell tag (`lanes.gd`: `carrier_reach`, `carrier_pass` and their kin as it starts, `carrier_landing` each frame for its landing ring), which read the caster's body and the room's walls too (left, with the room grid: perf plan T4-10f). `tests/core/test_view_reads_spells.gd` fails on a new question asked of the runtime in Feel, the HUD or a look, and names what is left by file; `tests/gameplay/feel/test_feel_spells_view.gd` plays Feel, the HUD's staff rows and a look on a detached view.
- **Hits read once a drawn frame** (perf plan H2): the hits, impacts, damage and deaths the game sends are rows of the projectile manager's hit table (`HitTable`), and Feel shows them at its step's start (`FeelHits.read_rows`), every tick's since the last frame, in send order, so they count toward the same frame's caps as when they were heard in the tick. The table Feel reads is not the one the tick writes (perf plan T4-10b): the tick's rows are handed to the manager's view's table (`hit_view`) at each tick's end, after the rows of earlier ticks not yet read, and Feel holds (`hold`), reads and forgets only that one; it names the tick's table (`hit_table`) only in its moments, for the row being sent (`told`). A row has the same number in both (`HitTable.number_of`), which is how a death heard as it was sent finds its row. A row says all its look needs (a death's: its killing shot's look and spell tag too), so the frame reads no slot and no body's state for it. Its listeners for those events hear through `ViewLater` (the bullet above): a row's (`HitTable.told`) is left as it is sent, and only a hand-sent one (a test's) is shown, at once outside a tick and after the steps in one. A death's body is read after the tick's steps, before the tick frees it, put where it stood as its `enemy_died` was sent (`Actor.show_place`): a body of one sprite keeps what its break needs (its art's frame, offset, flip and rest transform; perf plan H3d2) and gives off its motes when the rows are read; a layered body breaks then, after the steps. Its cue and sound come with its row. Element reactions and discharge arcs are rows too (perf plan H3d: `reaction_triggered`, `discharge_arc`). The reactions, arcs and deaths' breaks are read first, in the order sent, before the frame's other rows, as they were shown in the tick (their flashes under the hits', their motes first). Tests: `tests/gameplay/feel/test_feel_hit_rows.gd`, `test_feel_hit_view.gd` (the two tables), `test_feel_reaction_rows_frames.gd` and `test_feel_death_breaks_frames.gd` (frame for frame against the looks and breaks heard in the tick).
- **Everything is data:** a moment is a cue (`play_cue(...)`, one `CueBase` `.tres` in `content/cues/`); a flash kind is a `FlashKind` (`content/flashes/`), a mote kind a `MoteKind` (`content/motes/`), a mark a `MarkKind` (`content/marks/`), a spawn style a `SpawnStyle` (`content/spawn_styles/`). A new look is a new file, never code. A card names cues (`CarrierCard.cast_cue`, `impact_cue`, `shown_cue`, `end_cue`), never a flash of its own.
- **A jump** (a Leap): `leap_look.gd` (`LeapLook`) draws a body in the air up its arc (`Actor.air_height`, `AirRules`: one gravity, by whole pixels), moving only its canvas item, never its place, its shadow left on the floor and smaller the higher it is (`body_shadows.gd`); drawn from state. An enemy's leap is telegraphed by a ring on the floor where it will land (`lanes.gd`, `telegraph_ring.gdshader`, `Spells.carrier_landing`), from the wind-up until it lands.
- **No colour of its own:** ramps are the projectile manager's (`RAMP_COLORS`, `ramp_light`); other colours are rows of the ramp table.
- **New drawn-only systems** go in the spectacle (`spectacle.gd`: made in its `_ready`, its setting through its own event, its cue parts in `cue_parts`) or a child node of their own; never more of `feel.gd` or its jobs ("Feel's jobs" below).
- **Rules:** no per-frame allocations (pools and slots sized once); a batch is `Batches.multimesh()`; every shader is warmed before play; every texture Feel writes goes through its own `TextureUpload` (never `update` on a texture itself); view only, so the simulation reads nothing Feel draws; draw from the actor's state alone (a joiner or a restored snapshot draws the same); smooth by whole pixels (docs/STYLE.md, "Smooth"; the mist alone may be soft); its own clocks and dice (`rng`) are never the game's; sounds are asked from Audio (`Feel.audio`; Feel has no player) and stay silent when missing.
- **Native twins:** the motes' births and Feel's flashes' rows, stirs and mist parting (`MoteKernel`; `tests/gameplay/feel/test_native_feel.gd`), the light grid (`LightKernel`) and the ground drawing (`GroundKernel`) mirror their GDScript to the byte; the GDScript stays the reference and the fallback ([native/README.md](../../native/README.md)).

### Feel's jobs

`feel.gd` is the wiring: its constants, every member, `_ready` (what it makes and the events it hears), `step` (the order of a frame), the settings and the accessors other areas and tests call (a moved function keeps a one-line wrapper there, so no caller changes). Its code is split by effect family, each an `Object` Feel makes, links and frees (`_job_<name>`; not `feel_jobs.gd`, which runs pieces on threads):

| Job | Script | What |
|---|---|---|
| flashes | `feel_flashes.gd` | the five flash batches, the flash kinds' table, `show_flash`, a cue's flash part, a frame's flashes |
| cues | `feel_cues.gd` | `play_cue`, the part players, the cues and plans, the events that only play a cue |
| hits | `feel_hits.gd` | a hit's look, shake and sound, impacts on bodies and walls, the squash, a death's break and remnant |
| statuses | `feel_statuses.gd` | a status shown on its body, a reaction's cue and name, a discharge's arc, a downed note |
| beams | `feel_beams.gd` | live and shown beams, their motes and sounds, the swing mesh, the cards' own looks; every beam on screen drawn as one merged shape a look shader, in one draw (`beam_union.gd`, below) |
| stand-ins | `stand_ins.gd` | a swing or slam no staff holds (a Penta copy, a payload) played by a copy of its caster's body, from one typed read a frame (`SpellsView.stand_ins`); only drawn (docs/CARRIERS.md, "A carrier no staff holds") |
| casts | `feel_casts.gd` | a cast's cue, a wind-up's telegraph, a cast's sounds, `lane` and `held` parts, a barrier's shell |
| view | `feel_view.gd` | shake and kick, the picture and views, the "Effects" row, the HUD's corners, a biome's rooms (`_step_rooms`) |

A job reads Feel's containers (packed arrays, arrays, dictionaries, helpers made with Feel) through members of its own of the same names, aliases of Feel's (`link`, the names in its `LINKED`), so its code reads as Feel's did and loops as fast; everything Feel assigns later (its nodes, the services, the scalars) and its constants go through `feel` and `FeelScript`. Feel only ever changes a linked container in place, and no test puts its own in one's place (`tests/gameplay/feel/test_feel_job_links.gd`); a function reading a scalar or a service of Feel's often reads it into a local once (a read through `feel` is a lookup by name). The jobs' class names (`FeelFlashes`, ...) are for Feel and its tests alone: other areas still use only `Feel`.

### Motes, marks and light

Motes (`mote.gd`): single-pixel particles in a ring of `mote_cap` rows, one writer (`burst`), flight worked out in `mote.gdshader` and `Motes.flight` alike; a hit's motes are shared by staff (`hit_shares.gd`); chunks boxed per room (`mote_regions.gd`). Floor marks: `marks.gd`, a layer a place, made at its place's first mark and freed with its biome, at the art's detail (its texels 2 a world pixel each way, `mark.gdshader` working each shape out at art pixels; ART3). Spell light: `spell_light.gd` on a grid of world cells (`light_grid.gd`), applied in one pass (`light_apply.gdshader`), blocked by `light_blockers.gd`; carried lights, room air (`air_motes.gd`), stirs (`stirs.gd`), mist (`mist.gd`). **A uniform of a material that reads the light by the screen** (the apply rect's, the motes', the mists', the cover's flat looks'; `light_views.gdshaderinc`) is set with `ViewReaders.set_uniform` alone, never the material's `set_shader_parameter`: it is set on the third and fourth views' materials there and then, and nothing reads it back a frame (perf plan F2b; `ViewReaders.unhanded` tells one set past it, and the biome frames bench fails on one). The grid's views, cell and smoothing are global uniforms (project.godot, `[shader_globals]`; perf plan L2): the light sets each once when it changes, for every reader and every view's copy at once; only the grid's texture is each reader's. Cost is one table (`effects_quality.gd`), chosen by the "Effects" setting or `effects_auto.gd`. Per-frame pieces may run on threads through `feel_jobs.gd` only; a piece touches no node, texture or RenderingServer.

### The light grid on the GPU

On a real GPU with compute (`GpuCompute.available`) the grid is worked out by `light_grid.glsl` (`light_grid_gpu.gd`, `LightGridGpu`); nothing is read back or made a frame. The CPU grid stays the reference and the fallback (web, OpenGL, headless, `Feel.set_gpu_effects(false)`).

### Spawns

`spawn_look.gd` (`SpawnLook`) draws a spawning enemy from `Actor.spawn_share` by its `SpawnStyle`; what the body does is a motion in `spawn_motions/` (`spawn_motion.gd`: `apply`, `put_back`), keyed by `SpawnStyle.MOTIONS` (a test holds the two lists together). Unknown style or motion draws as `rise`; a body is never drawn whole mid-spawn.

### The ground, drawn as a room is laid out

`ground/` draws a room's ground from its `<room>.shape.json` as `tools/ground_shape.py` bakes it, mirrored, never flipped; only a mirrored room is drawn at layout: an unmirrored one keeps its baked art, which is that drawing (`test_ground_drawing.gd` holds them the same as shown; #972). `ground_drawing.gd` is the tool's `Drawing` line by line and `GroundKernel.draw` its twin: **a change to `tools/ground_shape.py`, `ground_materials.py` or `ground_walls.py` is made here and in the C++ too, in the same PR.** **At 2x** (ArtDetail; ART3): the floor, the rock face and the walls' art are drawn again on the same outline at 2 art pixels a world pixel (`GroundDrawing._fine`, the tool's `Drawing._fine`, `GroundKernel`'s `draw_fine`); the floor keeps its 1x texture, which the room's readers measure and sample, under its `Detail` child (the 2x art at half size); the rock face and walls are 2x only. A floor is baked into one texture (`ground/floor_bake.gd`); decal art goes on one page (`decal_pages.gd`).

**The room's looks drawn by code or shaders are at 2x too** (ART3 part 4): a shader works its shapes out at the middle of each art pixel (`art_centre`, `core/display/art_detail.gdshaderinc`: the marks, the mist, the light's apply rect and the rooms' tints, the bodies' shadows); a `_draw` draws in art pixels, each a rect 1 / `ArtDetail.DETAIL` a side (the secret runes) or under `draw_set_transform` at 1 / `ArtDetail.DETAIL` (the mouths' shimmer, flares and seals, the key doors' bars; a stone bar is `stone_bars.gd`'s, the caller setting and restoring the transform).

### Beams: one merged shape

Every beam on screen (live and shown whole, every player's and the enemies') is drawn as one merged shape a look shader, in one draw (the owner, 2026-11-27: "Beams should merge into each other (like the pool)", "Everything merges"): `beam_union.gd` (`BeamUnion`) holds one frame's beams in one float texture (a row a beam; its path cut into pieces of at most `PIECE_MOST` pixels) and one mesh (a quad a piece); `core/projectiles/shot_beam_union.gdshaderinc` draws it. Each pixel takes the soft union of the beams near it (one distance: one rim round beams that meet, none inside), is drawn once (by the nearest piece: its pixels, or its light where it has none), and where beams meet takes its colour from every beam near by the rule at a junction (`BeamUnion.MIX_*`; the dither by default). A beam card's look (`CarrierCard.look_shader`, drawer `LOOK_BEAM`) includes the union and defines its hooks (`look_bands`, `look_ripple`, `look_off`, `look_neighbour`, `look_neighbour_glow`, `LOOK_VERTEX`). `tests/screenshots/shot_beam_union.gd` checks the union on the pixels drawn; `tests/benchmark/beam_cost.gd` measures it.

### Damage numbers

One child, `damage_number_drawer.gd`: a pool of `SLOTS` numbers drawn in one `_draw` from a glyph sheet a size (`number_glyphs.gd`); no object or node per hit.

### The split screen

`split_camera.gd` works the views out (Voronoi cells, `voronoi_cells.gd`), `split_screen.gd` draws them, after the party camera (`party_camera.gd`). One picture while everyone fits; only this machine's seats (`Frames.seats_here`); wizards only move a view; cells never jump. Readers take views as `ScreenViews`.

### Equal panes

`SplitScreenSetting` Equal: the same groups, split and merge as Dynamic; only where views go changes (`equal_panes.gd`, pure, `lay`). This machine's view only.

### The dark of unvisited rooms

`unseen_dark.gd`: a room the party's map (`rooms_seen`) has not entered is the void; it opens by shrinking blocks. What unseen places hold is switched off (`unseen_rooms.gd`) or hidden one by one (`unseen_mask.gd`'s `hides(point)`, `unseen_standing.gd`).

## Allowed files

`.gd`, `.tres`, `.gdshader`, `.gdshaderinc`, `.glsl` (the light grid's compute shader, drawing only), plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs.

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md).

## Example to copy

`gameplay/feel/presets/punchy.tres`, a `FeelPreset` (`presets/feel_preset.gd`): shake strength and decay, flash sizes and seconds, sound ids. Copy it, change the numbers and set it as `Feel.preset` before Feel's `_ready`. A preset only tunes reactions; it has no field that touches damage. A re-skin (`bolt_texture`) is a preset, never an edit to `feel.gd`. A moment's look is its cue's (`content/cues/`), not the preset's.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
```

Tests: `tests/gameplay/feel/` (one `test_<file>.gd` a part: `test_feel.gd`, `test_feel_job_links.gd`, `test_motes.gd`, `test_native_motes.gd`, `test_light_grid.gd`, `test_light_grid_gpu.gd`, `test_ground_drawing.gd`, `test_mirrored_art.gd`, `test_spawn_look.gd`, `test_spawn_styles_everywhere.gd`, `test_split_screen.gd`, `test_split_equal.gd`, `test_biome_sound_and_look.gd`, `test_feel_jobs.gd`, ...), `tests/core/test_texture_upload.gd`, `tests/core/test_spawn_style.gd`; looks in `tests/screenshots/shot_*.gd`.

## Review questions

A good PR adds or tunes one look or preset, stays readable with four players hitting at once, and never changes damage or outcomes.

- Is the flash readable with 4 players on screen? Does it avoid per-frame allocations and go through the flash batch, never a node of its own?
- Does it keep to the dependency direction, without calling another area directly?

History and reasons: [docs/history/gameplay-feel-README.md](../../docs/history/gameplay-feel-README.md).
