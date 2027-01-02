# Props

## Purpose

Things in the world that stand, block, take hits, react by casting spell cards and give off motes ([docs/milestones/props.md](../../docs/milestones/props.md)). A prop is an **actor with no controller**: health, hurt shape, statuses, possession and casting are the actor kit's. If it acts on its own it is an enemy; if it only stands and reacts, it is a prop.

- **Placing one in a room:** add a `PropStandIn` (tools/prop_stand_in.gd, a `RoomPlacement`) to the room's scene and pick the prop in the Inspector; `starts` names the state it stands in from the start (none: its first).
- **A prop is self-contained:** what it means to the game comes with it, never with a room: its `role` (empty for most; `run_start`, read by `HubRules`; `lodging`, somebody small may live in it, read by `CupLodger`; `run_switch`, read by `RunSwitch`: a hit chooses the next kind of run, chamber runs CH1c; `guide`, `PropBase.ROLE_GUIDE`, the hub's Runekeeper; `armory_stand`, read by Flow's `Armory`, run loop RL8: the hub's stands, a starter build on each, left to right; a `run_start` prop has `lit` and `unlit` states and may start `asleep`, asked only for `lit`: `HubRules.ASLEEP`) its `area_size` / `area_offset`, and the hub place it keeps with its zone (`place`, `place_reach`; meta progression MP6: the Runekeeper keeps `runekeeper`, 40 px from its feet, and the Armory's stands `armory`, 32 px, MP11: a seat's wizard there may open that place's menu, `HubRules`, `place_near_changed`; the menu's rows are the place's, never the prop's).
- **The rune shrine** (`rune_shrine/`, meta progression MP5c): the Rune Hollow's shrine is a prop of its room in art only, `shrine@2x.svg` and its lit runes `shrine_lit@2x.svg` with their `assets.json`, and no `PropBase`: it is no body (nothing strikes or blocks at it), so the Rewards area stands it as its room is cleared (`rune_shrine_changed`) and Feel draws it (`gameplay/feel/rune_shrines.gd`), as a Spellmerger's stone.
- **The blueprint table** (`blueprint_table/`, meta progression MP9): the Wright's place on its islet, in art only, `table@2x.png` (72 × 52 world pixels at 2x detail) with its `assets.json`, and no `PropBase`: its place and rows are `content/meta/blueprint_table.tres` (a `BlueprintTable`), which names this look; Feel draws it where the Wright's islet's place stands once the islet is up (`gameplay/feel/place_looks.gd`).
- **A folk's cage** (`folk_cage/`, meta progression MP8; docs/milestones/rescue-room.md): a rune cage with a hub folk in it, one prop a folk (`folk_cage_<folk>.tres`, `FolkBase.cage_of`), so who waits is seen from across the room (gameplay/run picks who and where, Flow stands it as the room is entered: `run_prop_placed`). It is `invincible` with no trigger, so no hit opens it by itself: the run area asks it `open` (`prop_state_requested`, `FolkBase.CAGE_OPEN`) when a seat's spell lands on it, never a foe's. `caged`: the folk holds the bars; `loose`, asked as the guards of a chamber run's cage fall (`FolkBase.CAGE_LOOSE`): it throws itself at them; `open`: what is left, played in by the breaking, both the same for all (`open_look.tres`), the folk no longer in the picture (Feel draws it from there, `folk_beams.gd`). Drawn by `tools/folk_art.py`. A new folk is a new `.tres` beside these and its name in the tool's `LOOKS`.
- **The Sendoff's slingshot** (`sendoff_sling/`, kept staffs KS2): a forked tree grown into a slingshot, its pouch swinging slowly; cover nothing breaks. Its room's kind stands it (`send_home`, `RoomKind.prop`). Drawn by `tools/slingshot_art.py`.
- **The rack** (`staff_rack/`, kept staffs KS4): two posts and two boards with fourteen gold hooks, in the hub; nobody bumps into it. Its role is Flow's `StaffRack`, the staffs on it are drawn by `gameplay/feel/rack_looks.gd`. Drawn by `tools/rack_art.py`.
- **The Staffsmith's forge** (`staffsmith/`, docs/milestones/staffsmith.md): his anvil and his hearth, in the hub; nobody bumps into it. Its `place` is his hub place (`Staffsmith.PLACE`). He himself is drawn by `gameplay/feel/smith_figure.gd` from the strips beside it. Drawn by `tools/staffsmith_art.py`; `thrown@2x.png` is only the shape of the shade it all throws.
- **The graveyard's pieces** (docs/milestones/graveyard.md, GY5): the tombstones (`tombstone_round`, `_slab`, `_ring`, and `_mourner`, the stone the Last Mourner leaves on its grave: one cover in four shapes, and `_leaning`, `_tilted`, the first two years later (their first crack knocks them upright, and the rest of their art is the upright one's), so a room's stones stand unevenly without moving its cover; 100 health, on the crypt pillar's states: cracked, split, rubble; its stats are stone's, `crypt_pillar/stone_stats.tres`: it takes no burn, chill or static, so a charged stone never strikes whoever hides behind it) and the decor (broken staffs `broken_<head>_stuck`, `_lying`, `_leaning`, `staff_stump`, `open_grave`, `hut_floor`, `iron_fence`, `_bent`, `_side`, `bare_tree`, `iron_lantern`), and the giant staffs of a room's bay (`giant_crook`, `_moon`, `_ring`, `_star`: nothing breaks them; the prop draws only the foot, `giant_<head>_stump@2x.png`, and throws the whole one's shade, the rest is the room's, content/rooms/README.md; `tools/graveyard_dusk_art.py`). All the others drawn by `tools/graveyard_art.py` (`tools/test_graveyard_art.py`), the Fallen Staffs' bodies with them. No crosses, no real religion (docs/STORY.md). The graveyard's rooms place them (content/rooms/graveyard). They have no `test_<id>.gd` of their own: the two shared tests below cover every one.
- **A knot of the Magician's scarf** (`scarf_knot/`, docs/milestones/magician.md): stood and let go by Flow while his trick runs; it is there to be hit, `invincible`, blocks nobody, and is drawn with its cloth by his show (`drawn_elsewhere`: a prop with no looks of its own).
- **The grave a boss digs** (`dug_grave`, the Spade's; docs/milestones/mini-bosses.md): `digging` (its shape shows on the grass; blocks nothing) → `open` (the pit is flat and walked over, the heap beside it blocks and has 110 health) → `filling` (patted flat; it stays as a patch and blocks nothing). It is placed by an attack (`PropDig`), never by a room.
- **The beach's and the jungle's pieces** (docs/milestones/third-place.md, BJ2; drawn by `tools/shore_art.py`): `palm`, `great_trunk` and `beach_rock` are cover nothing breaks (`post_states`); `sandcastle`, `shells`, `fern` and `broad_leaves` are decor nobody runs into. `thicket` (drawn by `tools/thicket_art.py`) is the cover that burns and grows back.
- **Props an enemy may wake** have a role that starts with `PropBase.ROLE_WAKES` (`wakes_`), and nothing but an adds call reads it (`EnemyAdds.prop_roles`): the stuck staffs to be raised `wakes_crook`, `wakes_claw`, `wakes_ring` (the looks of the Fallen Staffs of fire, frost and storm), the ones lying about `wakes_lying`, and the ones a boss holds `wakes_holding_<head>` (`holding_crook`, `_claw`, `_ring`: the stuck staffs' looks, placed in a boss's hall only).
- **Props that only stand there** share a states file of `base/`, one state with no triggers: `decor_states.tres` (blocks nothing, not hittable), `barrier_states.tres` (stops feet, not shots: a fence, a lantern), `post_states.tres` (stops both: a tree; make the prop `invincible`).
- **The hub shows no prop yard** (the owner, 2026-12-03, docs/milestones/hub-awakening.md, HA-C): a prop with no `role` stands only where a room places it (the Vaults' rooms) and in the tests (`tests/core/test_content_determinism.gd` plays every prop).

## Contract

- **One folder each:** `content/props/<id>/` with `<id>.tres` (a `PropBase`, core/base/prop_base.gd), `<id>_states.tres` (a `PropStates`; may name another prop's instead), its art, `assets.json` and `test_<id>.gd`. Deleting a prop is deleting its folder. Registry folder `props`, by `id`.
- **One shared body:** `base/prop.tscn` (team `Actors.TEAM_WORLD`; `Health`, `Hurtbox`, `Footprint`, `Caster`, `PropStateTriggers`, `Sprite`, `PropLook`; no controller, no Mover), filled by `PropBody.make(data)`. **No `.gd` and no scene per prop:** a new prop is data and art.
- **Swallowed by a black hole** (docs/milestones/black-hole-carrier.md H8): a prop that is `swallowable()` (not `invincible`, no `role`) and in a `hittable` state falls into a hole that comes near it and is gone at once, with no `death` trigger (`PropStateTriggers`, `Events.well_engulfed`, `prop_swallowed`). Make a prop `invincible` to keep it out of holes.
- **What flies meets a tall prop only at its foot** (the owner, 2026-12-24: "Bullets should go through the top, like a player can walk through"). `PropBase.hurt_rect()` is what hits meet: a box body with a ground of its own is cut to `hit_height` (14, about how high a shot flies) over the far edge of that ground, so a pillar, a tombstone, a tree or a tall candle stops a shot about where it stops feet, and the shot passes its shaft. A crate or a barrel is no higher than that, a hedge's ground is as deep as it, and a round body has no top: each is met whole. Nothing to write for a new prop: give a tall one its `footprint_size`; set `hit_height` only where the rule reads wrong (128 is always whole). `body_rect()` is the whole body (looks, numbers, spacing). Its middle (`body_offset`: what aims at it, how near a black hole must be to swallow it) is the middle of that foot. What passes behind one is hidden by its drawing (`PropTops`, gameplay/feel/README.md): its pixels, so a shot shows between a tree's branches. New art needs nothing for it.
- **`PropBase`:** `id`, `display_name`, `scene`, `max_health`, `invincible`, `role`, `area_size`/`area_offset`, `place`/`place_reach`, body (`radius` or `size`, `offset`: all its height), ground (`footprint_*`), `hit_height`, `lends_light` (a grave: a boss waking may draw light out of it, `BossEntrance.lent_in`), `blocks_light` (view only), `light_held` (how much of a light it holds back while it does), `statuses_small` (a status on it is drawn small: a big thing whose flames would hide what is behind it), `staffs` (1–4 `StaffCards`; `wind_up` is a fuse), `stats`, `states`, `looks`.
- **Looks:** `PropBase.looks`, one `PropStateLook` per state (`state_id`; empty: every state without its own; every state needs one, but in a prop that is `drawn_elsewhere`). A look has:
  - `layers` (`PropLayer`, in order): `texture`, `frames`, `fps`, `loop_from` (0 loops all; a later frame plays the change once then loops; the last frame plays once and holds), `offset` (whole pixels), `calm` (quiet water: held still at Low effects, `PropLayer.waters_move`), `drawn` (`AMONG_BODIES`, `OVER_BODIES`, `ON_FLOOR`, `HIDDEN`), `motes` (`MoteSource`; content/motes/README.md), `burns` (below). A look only shown (set up, snapshot restore) starts at rest, with no change played.
  - **Other drawings:** a layer's `others` are more pictures of the same size and frames; a prop shows one of them by where it stands, the same one in every state whose layer lists as many (`PropLayer.drawing_at`; the burial jar, the cracked pillar and its statue). An empty place among them is a prop without that layer (the crypt pillar's roots: three ways down it, or none).
  - **Smooth numbers** (docs/STYLE.md, "Smooth"; the owner, 2026-12-16: "more fluent and good looking"): a layer's `blend` (0 to 1) cross-fades each frame into the next over that share of its time, so a strip flows instead of stepping (none into a held last frame); its `sway` (degrees, round its bottom middle), `bob` (pixels) and `pulse` (0 to 1, how much it fades at each breath's low) move it one eased round every `motion_seconds`, from `motion_phase` of a round, on a clock that runs on across changes (give a layer that rides on the body the body's numbers, as the barrel's spark does). A look's `fade` (s) cross-fades into it from the look before: that look fades out over it and its layers past the body fade in (a layer that runs on takes no part). A flare and talking frames play frame by frame (no `blend`). All of it is drawn only; the art stays crisp. `blown` (degrees) is how far a gust through the room rocks it (`Gusts`), for a layer of a look that moves; `indrawn` (degrees) how far a breath drawn there leans it toward who draws it (a flame).
  - **Fire on a prop is the burning ground's own** (the owner, 2027-01-01; the thicket, the clippings): a layer whose `burns` is above 0 (how high, 0 to 1) never draws its picture, which is what feeds the fire (a still one at 2x detail; usually what the look under it draws, charred). Paint what burns, never flames. It climbs from the foot as the look's `fade` brings it in, sinks as it goes, and runs on from where it was into a look that lists the same layer. Drawn by `gameplay/actor/prop_fire.gdshader`.
  - `smoulders`: embers a sweeping boss's own fire lights (`BodySweep.hottest`), so nothing of it is seen in a room without one: a layer over the prop, never the prop itself.
  - **The first layer is the body** (the scene's `Sprite`, flashed by hits): never `HIDDEN` nor `OVER_BODIES`, and never one that burns or smoulders. A mote mask is a still layer of its own, never the body's nor a multi-frame one.
  - a light (`light_reach` above 0, `light_*`).
  - `cue`: played as the state is entered (not the start state).
  - `hit_cue`: played at the prop's top each time it is hit in that state (the crypt pillars' falling dust).
  - `passages` (hub awakening HA3): looks played on the way in from another state, each row's `state_id` the state it comes from: its frames once (at least one layer that plays once and holds its last frame, the end waited for) and its cue, then the look as entered. A state entered while a passage plays shows when it ends. The rune circle wakes on the way from `asleep` (it raises no column of light: the owner, 2026-12-04).
  - `flare` (hub awakening HA3): a strip played once over the look each time a hit lands on the prop in that state, from its first frame again on each hit, its last frame clear; a look only, no state changes, and Feel's hit flash and squash leave the body alone. The rune circle's always answers.
  - `talk` and `talk_cue` (hub awakening HA-N): a strip that loops in place of the body's layer while any seat's speech box is open on the prop (`speech_changed`, from the HUD's speech box), drawn among the bodies, no mask; and the cue played as each line it says shows (the Runekeeper's `guide_talk`, a soft mumble). A look only.
  - A layer the look before showed too, at the same place in its list with the same picture, **runs on** from the frame it was on (its fps may differ): a turning ring keeps turning across a change.
- **Changes of state animate, here by their frames** (docs/STYLE.md, "Smooth"): a break is a strip on the broken look that starts from the whole thing and plays once to its rubble (the crate, the jar, the barrel, the cracked pillar's crack and fall; `loop_from` its last), a burst over a look is a layer of its own that plays once to a clear last frame (the dust heap's puff), a change with no strip of its own fades (`fade`). A still prop moves by a light layer over its art that breathes or bobs (the lodestone's vein or the Armory stand's runes).
- **Art at 2x detail, from parts:** a prop's looks are drawn by `tools/prop_art.py` (on `tools/sprite_rules.py`: each prop its own shapes and light rules) as `<name>@2x.svg` (a strip: `<name>@2x.png`), 64 art pixels a 32-unit cell, drawn at half size (`ArtDetail`; `PropLayer.frame_size` is in world units, `frame_px` in the picture's pixels). Change a prop's art in its rules and run the tool; `tools/test_prop_art.py` fails when a file differs. A mote mask (`<name>_motes.svg`) stays at 1x, a lit pixel a world pixel, written by the same tool from the prop's glowing points. The hub's props are drawn by `tools/hub_art.py`, which `prop_art.py` writes with the rest (docs/milestones/hub-look.md). The great rune circle (`rune_circle`) is drawn ring by ring by `tools/rune_circle_art.py`, written by `tools/prop_art.py` with the rest; its lit runes, disc and flares are light (`prop_art.LIGHTS`: flat colours over its carving, no outline of their own).
- **`PropStates`:** `list` of `PropState`, the first the start state. **`PropState`:** `state_id`, `triggers` (in order), `blocks` (feet), `hittable` (shots stop at it; what is not, an AI shoots over and takes for no cover), `gone` (entering it frees the prop), `stump` (how much of the state before is left standing, its top cut off; drawn only).
- **`PropTrigger`:** `when` and its numbers, then `cast` (staff 1–4; 0 none) and `then` (a state id; empty stays).
- **The hedge** (`hedge/`, docs/milestones/castle-gardens.md, "Hedges"): a wall to feet and shots that nothing done to it changes (the owner, 2026-12-24: "Only the Shears"): `invincible`, every status resisted, not flashing when hit (`PropStates.hit_flashes`). Its state `cut`, a low hedge that stops feet only, is entered by a blade that cuts (`cut`, a staff with `StaffBase.cuts`: `Events.prop_cut`) or when asked for (`prop_state_requested`, `EnemyPhase.props`): a boss's. It is the `stump` of the state before (`PropState.stump`, px): all of that one's picture over it flies off (`Events.prop_lopped`, gameplay/feel/lopped_tops.gd). It comes in three pieces with the one `hedge/hedge_states.tres`, each cut whole: `hedge` (32x32 units of ground), `hedge_wide` (128x32) and `hedge_long` (32x128); a hedge of any length is laid of them, so a long run is a few bodies and pictures. Its top is 26 units high and drawn above its ground; it is met whole (its `size` is its ground and `hit_height`), and a cut one shows bare twigs in a dark top, so one sees that shots pass.
- **The clippings** (`clippings/`; `tools/clippings_art.py`): a heap of what was cut, for a boss's hall. Nothing lies there (`swept`) until a phase asks for `lying`, then for `smokes`: it smokes in plain sight, `burns`, flares up at the wizard who steps in it, and is `burnt`. It never blocks, and never sets a hedge alight.
- **The view** (`castle_view/`; `tools/castle_view_art.py`): the castle before a huge moon (the owner, 2026-12-25), behind the north edge of the Shears's hall. A dark line of trees until its last phase asks for `evening`, and the moon is up. It lies in the void, stops nothing and is never hit.
- **A long live shade** (`PropStateLook.casts`, px high; 0: none): what stands in a low light throws one away from its room's light (`RoomBase.shade_light`, content/rooms/README.md, "Long shades"; none named: none), eased to each state's height over the look's `fade` (none, or where its shape grows: as long as its strips take to rest) and coming up as it spawns. By default its ground's box; `casts_shape = true` throws its first layer's own shape, `casts_art` a simpler picture's (`casts_others`: one for each of that layer's `others`), `casts_below` the px of that picture that lie before the foot (a wide thing's plinth: the picture is `casts` and `casts_below` high). Set it on every look that stands and leave the rubble's 0. The hedges: 26 tall, 9 cut (`CastShade`).
- **The gardens' pieces of one place each** (CG5; drawn by `tools/gardens_things_art.py`): `garden_pond` and `garden_wall` stop feet and let shots over (`garden_wall/garden_wall_states.tres`, not `hittable`), `garden_spout` (the wizard who pours: his stream and his bowl's water are strips on the shared page, two `calm` layers, lit by the place as the stone is) and `garden_bench` are cover nothing breaks, and `hedge_ladder` is a `hedge_wide` half clipped, on the hedge's states. The pond, the wall and every hedge set `mirrors_ground`: a thing that is all ground, or meets another edge to edge, has its ground turned with a mirrored room, not only its feet.
- **The gardens' pieces** (CG3; drawn by `tools/gardens_art.py`): `garden_statue` (the wizard, looking wise), `garden_lamp` (lit), `garden_lamp_dead` (gone out, ivy up its post: a neglected corner's), `bush_cone` and `bush_balls` are cover nothing breaks (`post_states`), met at the foot alone. Each throws its shade by a picture of its own (`thrown@2x.png`; content/rooms/README.md, "The castle gardens").
- **A prop that grows back** (`thicket`): a state that `mends` fills its health as it is entered; a `timer` row with `clear` waits while a walking body stands on its ground, so nobody is shut in; `PropStates.rests` steps the prop only in states with a timer, so a standing thicket is still and costs nothing. Rooms keep a way round with every one shut (`tests/content/rooms/test_growing_props.gd`).

| `when` | Fires when | Numbers |
|---|---|---|
| `element_hit` | a hit of that element lands on it (an invincible prop's too) | `element` (empty: plain), `at_least` (0: any) |
| `status` | a status is put on it | `status` |
| `reaction` | a Combat reaction happens on it | `reaction` |
| `health_below` | a hit takes its health below a share of its most (once) | `share` |
| `death` | its health runs out | |
| `entered` | its state was just entered (not the start state) | |
| `cast` | its staff N's cast leaves | `staff` |
| `refused` | a trigger's cast of staff N did not go (busy, nothing to cast, or `dry`: no mana) | `staff`, `dry` |
| `timer` | every `seconds` in its state, on the sim clock (makes the prop **stepped**; chill slows, freeze holds; pools refill) | `seconds` |
| `touched` | a walking body (a Mover, not down) overlaps its area, every tick | `by_player`: only a body a player drives |
| `hit` | a hit of any kind and team lands on it, an invincible prop's too | `at_least` (0: any) |
| `leaned` | a walking body presses against it for that long without a pause | `seconds`, `by_player` |
| `passed` | an element goes over the floor near its middle, or touches it there: for a state too low to be hit | `element`, `within` |
| `neighbour` | a prop of its kind near it (the same `PropBase.id`) came into the state `neighbour`: fire along a wall of thickets | `neighbour`, `within` (px, middle to middle) |

- **The rule:** every matching trigger of the current state fires, in order; the first that names a `then` sets the next state, once, after all fired. "Only once" is a state change, never a flag. Leaving a state ends the wind-ups it cast.
- **Death doesn't free a prop:** `death` triggers run and possession ends; only a `gone` state frees it.
- **Pools never refill** on a still prop (only a `timer` prop is stepped): the first cast of every staff a trigger casts must fit in a full pool; a staff cast repeatedly needs a pool for each, or a `refused ... dry` row.
- **A trigger's cast is the prop's own:** never a press (no `on recast`); its wind-up outlasts a possession; a `cast` trigger never casts the staff whose cast it hears.
- A blocking prop with `touched` needs an area a little past its ground.
- `PropBase.problems()` must be empty (unknown scene/state/staff/element/status/reaction, duplicates, numbers out of range, `entered` loops, `touched` with no area, a `touched` state that casts and never leaves).
- Original names and art only.

## The exploding barrel, written out

```
staffs   1: fire · blast · pulse, wind-up 1.0 s (the fuse)    2: fire · blast · pulse, no wind-up
idle     status burn          → then fusing
         death                → cast 2, then broken
         cast 1, cast 2       → then broken
fusing   entered              → cast 1
         death                → cast 2, then broken
         cast 1, cast 2       → then broken
         element_hit water    → then idle
broken   blocks off, hittable off (rubble)
```

## The Runekeeper, written out

The hub's guide (docs/milestones/hub-awakening.md, "The awakening"): any hit, of any element and by anyone, sends a pulse, and there is **no cooldown** (the owner, 2026-12-04): `pulse_1` and `pulse_2` carry the next state's hit rows, so any three hits wake it however fast they come, three in one tick too (one moment a hit: each moves the state on in turn). Its own rings never strike it. Its staffs are rings of **power 0** (`stats.power`): they only touch what they strike (gameplay/combat/README.md), so a prop hears its element and a wizard feels nothing; their reach is its `spell_scale` (2) and their cards' numbers (Faster, Bigger, Slow). It resists chill fully, so frost never slows its timers.

```
staffs   1: pulse (~100 units, 0.4 s)        2: faster x2 · bigger · pulse (~294, 0.4 s)
         3: void · slow · faster x5 · bigger · pulse (~892, 1.2 s: the island and every islet, MP8)    4: the same, fire
smoulder   element_hit (plain and each element)  → then pulse_1
pulse_1    entered → cast 1;  element_hit (any) → then pulse_2;  timer 0.7 → then stirred
stirred    element_hit (any)                     → then pulse_2
pulse_2    entered → cast 2;  element_hit (any) → then pulse_3;  timer 1.0 → then roused
roused     element_hit (any)                     → then pulse_3
pulse_3    entered → cast 3;  entered → cast 4;  timer 1.4 → then awake
awake      (no rows: awake until the next landing)
```

What it says is its `lines` (`PropBase.lines`, a `GuideLines` file of its own: `content/story/runekeeper.tres`, content/story/README.md): a stir line as pulse 1 and pulse 2 go out, and the intro once it is awake, told to the party in the HUD's one speech box (hud/README.md); its awake look's `talk` frames play while a box is open on it. Talking is the view's only: nothing in the game reads the lines.

Other worked props to copy: `arc_lodestone` (runs dry: `refused 1, dry`), `fountain` (`timer`), `dust_heap` (`touched`), `crypt_pillar` (staged crumble by `health_below`, strips with `loop_from`), `cracked_pillar`, `crate`, `fire_pit`, `hall_candle` (lit by fire or by a player who walks up, `touched` with `by_player`; the nearest to the party as it comes into a room is lit by itself, `PropStates.on_entry`, and all of them as its fight is won, `on_cleared`; put out by frost, water and void, smoking two seconds, longer while frost's chill slows it; `smothered`, by void, smokes black; `stifled`, which only a body's phase sets, smokes violet and takes no light for 5.5 s, after which its wick `glints` till it is lit; `statuses_shown` off, so no status is drawn on it), `burial_jar`, `rune_circle` (the hub's run starter: `asleep` woken by `element_hit void`, its looks' `passages` and `flare`), `runekeeper` (hit rows shared by two states, rings of power 0), `folk_cage` (no triggers: opened from outside).

## Allowed files

`.tres`, `.tscn` (text), sprites (`.png` or `.svg`) and, for 1x art, their `.grid.json` grids, `assets.json`, the prop's `test_<id>.gd`, plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB otherwise. Typed GDScript only; no banned APIs; load only with literal `res://` paths.

## Steps

1. Make `content/props/<id>/`, its `<id>.tres` (`scene` = `base/prop.tscn`) and `<id>_states.tres` (start from the barrel).
2. Give it staffs of player cards for what it casts.
3. Draw its looks in `tools/prop_art.py` (copy the crate), run it, give each state a look, list the art in `assets.json`, commit the `.uid` files.
4. Write `test_<id>.gd` for its paths; run the checks; open a PR.

## Tests

`content/props/<id>/test_<id>.gd`, `tests/content/props/test_prop_data.gd` (roles, pools), `tests/content/props/test_tall_props.gd` (what hits meet of a tall prop), `tests/content/props/test_tombstones.gd` and `test_still_props.gd` (every tombstone; every prop on a shared still states file), `tests/gameplay/actor/test_prop_state_triggers.gd`, `tools/test_prop_art.py`, `tools/test_pixel_grid.py`.

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

- Does every path end where it should (a barrel blows once, whichever way it is set off)?
- Can each cast be paid from a full pool?
- Is it a prop, or an enemy in disguise?

History and reasons: [docs/history/content-props-README.md](../../docs/history/content-props-README.md).
