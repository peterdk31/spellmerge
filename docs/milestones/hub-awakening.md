# Hub awakening: a dark island lit by the first spell

**Status (2026-12-03): planned, awaiting the owner's approval.** Phase HA. Asked by the owner on 2026-12-03:

> "After falling into the hole, the staff wakes up in a completely dark room. Only its eyes can be seen. The player can then cast a firebolt, which ignites small candle props located all over (spreading) that then light up the whole hub. This should give a wow effect and showcase some of the games mechanics.
> The hub needs to be more "empty" in the beginning. Meta upgrades will fill it up and make it flourish.
> I have a vision of the hub being sort of a dark island floating in the moteful void. Maybe there is a cool black hole like thing at the center (the new run starter).
> It is the first place a player experiences, so it should give a wow effect! You can change whatever needs changing! Let's try and design it."

The owner's answers before planning (2026-12-03): **the dark awakening plays on every return to the hub** (the game's first start and every landing after a run; it may change once meta progression builds the hub up); **meta progression is out of scope** beyond the look (no currency, upgrades or growth stages: that is M5; one short section below says where growth could go); **"empty" means bare, not fewer functions:** the black hole run starter (replacing the teleporter stone), the Armory of starter builds (run-loop.md, RL8), the training dummies, the staff rack, the campfire and the altar are all there from day one; **this is a plan with mockups;** building starts once the owner approves.

The steps are **HA1 to HA8**, one PR each with its tests ("Steps"). It builds on the hub rework (docs/milestones/hub-rework.md: the island from a shape, the magic edge, holes, all built) and **takes the place of that plan's unbuilt HR3 to HR5** (the plaza, lanterns, beam, junk-yard fence and decor, "The hub rework's last steps" below), so the hub is finished once, bare, instead of first being filled and then emptied.

## What is rough today

Seen on main (2026-12-03; `tests/screenshots/shot_hub.gd`, and the island's art in `art/grounds/hub/`):

1. **No arrival.** A run's end or the game's start drops the party on a fully lit island at once. Nothing happens on landing, and the first thing a new player does is read a hint.
2. **It is all meadow.** The island (built in HR2) is one sheet of dark turf and grass from coast to coast; nothing tells the places apart or says where to go.
3. **The run's start is a stone.** The teleporter stone sits in the middle, plain, and lights up only once everyone is on it. It does not look like a way down into anything.
4. **The void is a backdrop.** The magic edge glows, but past it is a flat dark; nothing says the island floats in anything.
5. **It shows none of the game.** Spells, fire spreading, props that react, light: the hub uses none of them on arrival.

## The idea

**The Landing is dark when a staff lands, and the staffs who landed before left candles for the next one.** A staff falls down the shaft, hits the turf in the pitch dark, and all that shows is its two eyes. A single ember glows on a candle beside it (the wick). The staff casts its first spell; the bolt lights the floor as it flies, hits the wick, and the flame jumps from candle to candle along strings laid across the island: to the campfire, the rack, round the training ring, along to the altar, the Armory, the far coast, and round the black hole in the middle. When the ring round the hole catches, **the hole wakes**: its accretion ring flares, motes spiral into it, and the light goes out from it across the whole island as a front, revealing the coast's magic seam and, past it, **the moteful void**: drifting motes in the elements' colours on every side, the island hanging among them.

Then the hub is what it is today, only barer: a dark island of turf with a few clearings of trodden earth, each place lit by its own candles, and a black hole in the middle that takes the party down into the Vaults.

It shows the game on arrival: casting, **fire setting props off** (the same rule as the dust heap and the fire pit: content/props/README.md), **things that react to elements** (frost puts a candle out), light in the dark (atmosphere.md), and motes, with nothing scripted: the chain is the props' own rules, played by the simulation.

**Story** (docs/STORY.md, "Not fixed yet": the shape of the hub; canon 4 and 7): the shaft ends on the Landing; the earlier staffs left candles, "for the next one down", which is generous for staffs who are sour about everything else; and under the Landing's middle is **the hole at the bottom of the hole**, a black hole that leads down into the Vaults. A staff does not ask why the bottom of a hole has another hole in it; that is how the wizard keeps house. HA8 writes the canon line.

## Mockups

Composed from the game's own art (the island's ground layers in `art/grounds/hub/`, the altar, the training dummy, the fire pit and its flames, the staff heads) with stand-ins drawn for the new pieces (candles, the black hole and its flagstones, the Armory's stands, the rack's frame). 1280×720, a player's 640×360 view at the game's zoom unless said; on branch `shots/hub-awakening` (not for merging):

| | File | What |
|---|---|---|
| a | `shots/awakening_a_dark.png` | The landing in the dark: two seats' eyes (one glancing at the other) and the wick's one ember. Nothing else. |
| b | `shots/awakening_b_spread.png` | A second or so after the first bolt: the chain five candles out from the wick, kindling sparks at its front, the landing's ring and the strings to the campfire, the rack and the hole lit, the rest still dark. The staffs now show in the candles' light. |
| c | `shots/awakening_c_island.png` | The whole island lit and bare, the black hole awake in the middle, the moteful void round it (the whole room, scaled to fit). |
| d | `shots/awakening_d_black_hole.png` | The black hole close up, four staffs on its flagstones, the hole lit (everyone in): the photon ring, the spiral of motes, the floor bent round it, shards of floor orbiting. |
| e | `shots/awakening_e_dawn.png` | The dawn: the hole has just woken and the light is going out from it as a front of whole-pixel blocks; past the front only the candles show. |

The mockups place the landing about 30 units farther from the hole than the plan's numbers allow ("The layout": 96 units from a spawn to the hole's area); the plan's numbers rule. The light is drawn in bands, as the game's spell light is; the stand-ins are drawn at 2x detail but are not final art.

## The sequence, beat by beat

All times at 60 frames a second; "tick" is the simulation's (core/sim/README.md).

| Beat | What happens | Sim or Feel | How long |
|---|---|---|---|
| 1. The fall | The loading screen ends; the staffs fall in (the existing landing: the room starts, the wizards stand at their spawns). A thud, dust motes at each spawn, unseen in the dark but heard. | Feel (sound, motes) | as today |
| 2. Only the eyes | Total dark: the room's light is nearly none (Feel's dark, below), the void's motes, the rim's seam and glow, the islets and the stars are hidden, the wizards' carried lights are out. **Each staff's eyes show**, drawn over the dark, with a catchlight pixel in its seat's colour so four players tell themselves apart. The eyes blink (Feel's clock) and, for their first second, glance toward the wick. | Feel | until someone lights the wick |
| 3. The wick | One candle on the landing pad, the wick, glows with a single pulsing ember pixel: the only thing besides the eyes. It is the hint, and a staff's eyes looking at it is the second hint. No text. | Sim (its state) and Feel (its look) | |
| 4. The first spell | Any staff casts (the hub's RT staff is a firebolt, question 2). The bolt's own glow and spell light light the floor as it flies, so the first spell is also the first look at the island. | Sim (the cast); Feel (the light) | |
| 5. The wick catches | The bolt hits the wick: **any hit lights the wick** (question 3), fire or not, so nobody is stuck in the dark with the wrong staff. The wick plays its catching frames (an ember, a small flame, the full flame) and casts its kindling. | Sim | 3 frames |
| 6. The chain | A lit candle **kindles** its neighbours: as it catches, its staff casts a small fire pulse (reach 44 units, power 0: no damage) after a short fuse (its wind-up, 0.15 s). Every unlit candle the pulse reaches is hit by fire and catches, and kindles in turn. Candles stand in **strings** about 32 units apart along the ways from the landing to each place, so the flame runs along them and forks where they fork: a fire you can watch travel. Each catch is a small bright "fwip", each a step higher than the last. | Sim (states, casts, hits); Feel (flames, light pools, sparks at the front, sound) | about 20 hops at 0.15 s: **3 s** from the wick to the far coast; **1.3 s** to the hole |
| 7. The places light | The chain lights each place as it arrives: the campfire (the fire pit, placed unlit: fire lights it, its own rule), the rack's candles, the ring round the dummies, the altar's ring, the Armory's row. | Sim | within the 3 s |
| 8. The hole wakes | The ring of candles round the black hole catches; their kindling hits the hole, which wakes (`asleep` → `unlit`, its frames: the photon ring warming from dull violet through four steps to white-hot, the spiral of motes starting). A deep "whumm". | Sim (its state); Feel (its look, sound) | 6 frames |
| 9. The dawn | As the hole wakes, **the light goes out from it across the island** as a front of whole-pixel blocks (mockup e), about 0.8 s from the hole to the farthest coast: inside the front the room's light is back to the hub's (ambient 1.0), the rim's seam and glow, the drips, the islets, the stars and the void's motes kindle as the front passes them. The hub's music comes in on the dawn. | Feel | 0.8 s |
| 10. The hub | Everything works as it does today. Candles burn on (a still prop costs nothing a tick). Frost puts a candle out, fire lights it again, and its kindling relights any dark neighbours, so the hub is a toy box for elements too. | Sim | |

**A hit that is not fire, after the dawn,** does nothing to candles (only the wick takes any hit). **A candle put out before the dawn** keeps the chain from passing it; the strings fork and loop (the ring round the hole is a loop, and it is reached from four sides), so the hole is always reached by some way unless every way is put out on purpose, and then the hub stays dark until someone lights a candle again, which is a fine joke and stops nothing (below).

## Nothing waits for the dark

The dark is a look, never a gate (DESIGN.md pillar 2, the no-waiting rules):

- **Nothing is locked in the dark.** Walking, casting, the builder, the rack, the Armory, the altar, joining, leaving and **the black hole all work from the first tick,** lit or not. The hole asleep starts a run exactly as the hole awake does (HubRules asks a `run_start` prop for `lit` from any state; below).
- **Death to a new run stays under 3 seconds** (DESIGN.md, "Short loops"; run-loop.md RL8 and RL9 test it). The awakening adds no tick to it: no input is held, no hold or intro stops the game, nothing is waited for, and **every spawn is at most 96 units from the edge of the hole's area** (today's spawns to the stone's area: about 1 s at a wizard's 90 px a second). A party that knows the hub walks to the hole in the dark and goes; the candles stay unlit and it costs nothing. RL8's and RL9's tests run with the dark on (HA5 checks that they still pass and adds the walk's time as a test).
- **Any player lights it for everyone.** The candles are in the one shared world; one staff's bolt wakes the hub for all four, on every machine. Nobody needs anyone else's spell, and nobody waits for one.
- **Online:** the candles, the hole and their casts are simulation state, so a client playing the host's frames (net/README.md) sees the chain catch at the same ticks. The dark itself is Feel's, worked out on each machine from the hole's state (below). A machine that joins in the hub mid-chain gets the candles' states in the snapshot and its Feel picks up the dark or the light from the message sent again after a restore.

## The layout of the bare island

The island's shape (`content/rooms/hub/hub.shape.json`, HR2: about 44×28 tiles, its coast, cracks and magic edge) stays. What changes is what stands on it and what is drawn on the turf: **one centre, six places, ways of candles between them, and a lot of bare dark turf in between** (mockup c).

| # | Place | Where (room px, the room 1600×1088) | What is there |
|---|---|---|---|
| 1 | **The black hole** | the middle, (800, 548) | The run starter, on a dais of broken flagstones about 220 px across, leaning in toward the hole and bent by it. Its standing area is the stone's (96×96), so who counts as on it does not change. A ring of 16 candles round the dais. |
| 2 | **The landing** | north of the hole, its pad's south edge so every spawn is within 96 units of the hole's area | A small clearing of trodden earth: the four spawns, the wick in their middle, a ring of 8 candles round the pad. |
| 3 | **The campfire** | west of the landing | The fire pit (`content/props/fire_pit`, placed **unlit**: the chain lights it by its own rule, so HR4's `starts_in` is not needed), in a clearing of earth. |
| 4 | **The staff rack** | east of the landing | The rack's premade staffs (the same `ItemStandIn`s) leaning on a plain wooden frame (a decal), its candles beside it. |
| 5 | **The training ring** | west, (410, 548) | The three dummies in a half-worn chalk ring in a clearing of earth, a ring of candles round it. |
| 6 | **The altar** | east, (1168, 548) | The multiplayer altar on a round of old flagstones, the joiners' spawns beside it, a ring of candles round it. |
| 7 | **The Armory** | south, (800, 808) | RL8's row of four stands, one a starter build, on a clearing of earth, a row of candles in front. RL8 builds the stands and their rules; this plan only gives them their place (if RL8 merges first, HA4 moves them). |
| 8 | **The prop yard** | a small clearing at the island's south-west, out of the way (question 5) | Every prop with no role, as today (the candle and the wick are props with no role, so they stand there too). |

**Ways of candles:** strings from the landing to the campfire and the rack, from the landing down to the hole's ring, from the hole's ring west to the training ring, east to the altar, south to the Armory, south-west to the prop yard, and from the landing north to a string along the north coast (lit last, so the light reaches the edge). About **100 candle props** in clusters of one to three candles (one prop each: one body, one light), spaced 30 to 36 units, every one within 44 units of an earlier one (a test, HA4).

**Bare:** the grass grows only in a few patches round the edge and the places (the cover's fields drawn again, smaller); the clearings of trodden earth and the flagstones are ground materials drawn by the shape generator (HR2's `tools/ground_shape.py`, with the clearings as curves in the shape file, as HR3 planned for the paths); there are no lanterns, no beam, no fence and no decor beyond the rack's frame (HR3 to HR5 dropped, below). The light comes from the candles, the campfire and the hole.

## The black hole

A new prop, `content/props/black_hole/`, in the stone's place (the stone's folder, `content/props/hub_stone/`, goes with HA3; its tests move to the hole):

- **Role `run_start`** with the stone's area (96×96), so `HubRules` treats it exactly as it treats the stone today: lit while every wizard of the hub stands in its area, `run_requested` on the lit hole departs for a run, carrying the whole player (gameplay/flow/README.md, "The hub"). **No rule of Flow changes.** Starting a run is the door rule (DESIGN.md, no-waiting rule 5: shared decisions are made by walking), as it is today.
- **States** (its `PropStates`): `asleep` (the first: dull, cold, the dark's), `unlit` (awake: `element_hit fire` on `asleep` → `unlit`, with a cue) and `lit` (everyone in). HubRules asks `lit` and `unlit` as it does of the stone, so once lit and left it is awake, which is right: a hole that has been used is awake. Asked `lit` while `asleep` (a party in the dark), it goes straight to `lit`.
- **Walkable,** not a hole in the grid: the party stands in it. Its look sits on the floor (`ON_FLOOR`), under the bodies.
- **Its look**, drawn from parts by `tools/prop_art.py` (as every prop's): a disc of near-black (about 68 px across) with a stepped edge; the **photon ring** a pixel or two wide round it, dull violet asleep, white-hot and banded in the elements' colours awake, brighter and turning faster lit; **shards of floor** orbiting it (a layer of frames); **motes spiralling in** along three arms in the elements' colours (a `MoteSource` on the look, a new mote kind `hole_infall` that flies inward on a spiral: content/motes, drawing only), sparse and slow asleep, thick awake, thicker lit, and pulled off each wizard standing in it while lit (Feel, from the wizards in its area, view only). Its changes of state play their frames (Smooth).
- **The floor bent round it** (mockups c and d): a canvas shader, `black_hole_lens.gdshader`, on a sprite over the dais, reading the picture under it and turning it round the hole by an amount that grows toward the disc (a swirl), snapped to whole world pixels and darkened toward the disc in bands. View only. It reads the screen texture, which both renderers have; it is listed in `ShaderWarmup`, compiled by `tests/smoke/renderer_shaders.gd` on both, and with **Dynamic lighting off** (or on any machine where it does not compile) the dais's own painted swirl shows instead, so the look degrades, never breaks. (core/README.md, "The shot shaders"; AGENTS.md, two renderers.)
- **Departure:** as the party departs (`run_departure_changed`, `Departure.TICKS`), Feel draws each wizard spiralling in and shrinking toward the disc in whole-pixel steps, before the loading screen. View only; the departure's ticks are unchanged.
- **Light:** a violet light (`light_reach` about 150) awake, stronger lit; none asleep.

## The candles

Two new props, both data and art (content/props/README.md: one folder each, no code):

- **`content/props/candle/`**: one to three candles (its looks' variants are its layers; the room picks a cluster by a `PropStandIn` per place, and the clusters' art differ by a `look` variant or by three prop folders sharing one `PropStates`: HA2 picks the smaller). Invincible, not blocking (bodies walk through: they are small), hittable.
  - States: `unlit` (first) → on `element_hit fire` or `status burn` → `lit`. `lit`: `entered` → cast 1 (the kindling). `lit` → on `element_hit frost`, `element_hit water` or `status soak` → `out`. `out` → on `element_hit fire` → `lit` (and kindles again).
  - Staff 1, the kindling: **fire · pulse**, wind-up 0.15 s (the fuse), its reach 44 units (the pulse's size through `stats.spell_scale`), **`stats.power` 0**, so it hurts nobody, a wizard standing by included, and burns nobody (HA2's test checks no damage and no burn on a wizard inside the pulse, and that a hit of power 0 still fires `element_hit fire` on a candle; if it does not, `PropTrigger`'s `element_hit` gains no exception: the pulse keeps the smallest power that lands, and its damage is checked to round to 0).
  - Looks: `unlit` a still candle; `lit` the catching frames (ember, small flame, full: `loop_from` 3) then the flame's loop, a warm light (`light_reach` about 46, flicker, Fire's light shade), a few ember motes; `out` a wisp of smoke frames then a still, wet-dark wick.
- **`content/props/wick/`**: the landing's first candle. The same art and states as the candle, but `smoulder` first, its look the candle with **one pulsing ember pixel** (and a light so faint it lights only that pixel), and it catches on **any hit**: `element_hit` rows for plain and every element (question 3).

Both are props with no role, so the prop yard stands one of each too (harmless: a candle there is lit by fire like any other).

**Cost.** A still prop (no `timer`) is not stepped; a candle costs a body, a hurt shape and, while lit, one light. About 100 lights in one room is more than any room has today, so HA4 measures the hub's frame time with the chain lit (`bench/` under the shared lock, before and after, in its PR) and, if the light grid needs it, merges a cluster's light into its string's (fewer, wider lights) before adding candles: the count is a number of the layout, not of the design.

## Simulation and Feel

| | Simulation (state: tick, hashed, snapshotted, the same on every machine) | Feel (view only) |
|---|---|---|
| Candles and the wick | their states, the kindling casts and their wind-ups, the pulses' hits | flames, catching frames, light pools, ember and smoke motes, kindling sparks at the front |
| The black hole | its state (`asleep`, `unlit`, `lit`), its area in HubRules | the disc, the photon ring, the spiral motes, the lens, the departure's spiral |
| The campfire | the fire pit's state (lit by the chain) | as today |
| The dark | nothing | **all of it:** the room's light nearly none, the carried lights out, the void, the rim and the stars hidden, the eyes over the dark, the dawn's front |
| Sound and music | nothing | every cue, the chain's rising pitch, the music held until the dawn |

**The dark, in Feel** (`gameplay/feel/hub_dark.gd`, a new part, one file): it is on while the hub's `run_start` prop is in its first state, which it learns from a new view-only message **`hub_dark_shown(dark: bool)`**, sent by Flow's `HubRules` (which already reads the run-start props each tick) when it changes and again after a restore (gameplay/flow/README.md, "View-only messages"). So Feel never reads a prop's state directly and Flow never knows about light. While dark:

- the room's light is a near-black (`SpellLight.set_ambient(0.012, a cool shade)`: atmosphere.md's `RoomBase.shade`), so only light sources show: the bolt, the flames, the hole;
- the wizards' carried lights (`carried_lights.gd`) are out, and the body looks are under the dark;
- each wizard's **eyes are drawn over the light's apply rect** (a small VIEW layer: the face's eyes, as the body looks draw them, with the seat's catchlight), so in the dark only the eyes show and in a candle's pool the whole staff shows under them;
- the rim's seam and glow, its motes and drips, the islets and the far stars are hidden (switched off, as `unseen_rooms.gd` switches off what unseen rooms hold).

**The dawn** plays once, as the message turns false: a front of 4-unit blocks going out from the hole (a shrinking-block reveal like `unseen_dark.gd`'s, in reverse), each block stepping through three light levels over three frames (Smooth), 0.8 s to the farthest coast; what was hidden is switched on as the front passes it. A restore that lands after the dawn shows the hub lit at once (a look only shown starts at rest, as props' looks do). Feel's dark is **off for automation** (`CommandLine.automated()`, as the intro and boss intros are) and in tests unless a test turns it on, so existing hub screenshots and benchmarks are unchanged; `shot_hub_awakening.gd` turns it on.

**Determinism.** Every simulation piece is an existing kind: props, their triggers, their casts. No new member, no clock, no dice; the chain is the same on every machine from the same inputs. `test_content_determinism.gd` plays every prop (the candle and the wick and the hole are covered by being props), and HA4 adds a hub test: the chain played twice is the same hash, and a snapshot taken mid-chain (wind-ups pending) and restored finishes the same.

## Smooth

docs/STYLE.md, "Smooth": nothing changes its look in one jump, by whole pixels, never blur or fades.

- A candle catches in three frames (ember, small flame, full), goes out in three (the flame shrinks, a wisp, the wet wick); the wick's ember pulses between two shades of a pixel.
- The hole's photon ring warms through four steps from dull to white-hot; its motes thicken over frames, never appear at once.
- The dawn's front is blocks of whole pixels, each block through three light levels; nothing fades.
- The eyes blink in three frames (open, half, shut).
- The light pools are the spell light's bands, as everywhere.

## Sound

New sounds are generated by `tools/` sound recipes into committed `.ogg` files, as every sound is (docs/milestones/sound.md), each a cue in `content/cues/`:

| Cue | When | What |
|---|---|---|
| `hub_dark` | the room starts dark | the hub's ambience replaced by a low, close void hum; the landing thuds as today |
| `eyes_blink` | a staff blinks in the dark (Feel's clock) | a tiny soft tick, quiet, a seat's own pitch |
| `candle_catch` | a candle enters `lit` (its state cue) | a small bright "fwip" with a crackle; Feel raises its pitch a step for each catch heard since the dark began (a pentatonic run, at most four voices a frame, so a fork's catches chime, never pile up) |
| `candle_out` | a candle enters `out` | a short hiss |
| `hole_wake` | the hole enters `unlit` from `asleep` | a deep inhale and "whumm", the void humming up |
| `dawn` | the dawn starts | a rising swell under the front; the hub's music enters on its end (held until the dawn, `hub_music.tres`) |
| `hole_lit` | the hole enters `lit` | today's stone-lit cue's place, a pull that rises while everyone is in |

## How it fits the run loop

- **RL8, the Armory:** its stands stand at the Armory's place (row 7); picks work in the dark; a seat with no pick takes the default, as planned. RL8's "a new run under 3 s" passes with the dark on (above).
- **RL9, the run's end:** the summary panel shows over each player's view in the hub as planned; it does not hide the dark (the panel is HUD, the dark is the world) and stops nothing.
- **The intro** (`gameplay/flow/intro.gd`): its last shot lands on the Landing in the dark; the game's first start ends on beat 2 (HA8).
- **The hub's cheat code, the bag and the rack** work as today.

## Later growth (M5, not designed here)

The bare island leaves room where meta progression can make it flourish: the clearings between the ways, the north coast's empty meadow, the islets (which could be reached and built on), more candle strings and lanterns lighting new places, grass and flowers spreading as the hub grows, and the void filling with more and brighter motes. Nothing in this plan fixes how.

## The hub rework's last steps

hub-rework.md's HR3 (the plaza and the paths), HR4 (the places and decor, `PropStandIn.starts_in`) and HR5 (the islets, the stars, the seats' crystals, the story) are not built. This plan takes their place:

- **Kept:** HR3's ground materials and curves in the shape file (here for the clearings and the dais), HR5's bobbing islets and far stars (a `Parallax2D`, drawing only: in HA6, hidden in the dark), HR5's seats' crystals on the altar (in HA6), the places' order round a centre.
- **Dropped:** the ringed plaza and its lanterns (the hole's dais replaces it), the beam from above and its `falling_dust` on the landing (the dark has no beam: question 4), the junk yard's fence, the logs, the decor beyond the rack's frame, and `starts_in` (the campfire is lit by the chain).
- hub-rework.md's status line says so in HA1's PR (this one, once approved).

## Steps

One PR each, for one fresh session. "After" is what a step waits on.

| Step | What | Main files | After |
|---|---|---|---|
| HA1 | **This plan,** the owner's answers, the hub rework's status line, the ROADMAP's entry | docs/milestones/hub-awakening.md, docs/milestones/hub-rework.md, docs/ROADMAP.md | the owner |
| HA2 | **The candle and the wick:** both prop folders, their states, the kindling staff (power 0), their looks drawn by `tools/prop_art.py`, their cues' sounds | content/props/candle/, content/props/wick/, tools/prop_art.py (+ its test data), tools/ sound recipes, audio/, content/cues/ | HA1 |
| HA3 | **The black hole:** the prop and its states, its looks and `hole_infall` motes, the lens shader with its warm-up and fallback, its cues; it replaces the stone in `hub.tscn` (the stone's folder deleted, its tests moved) | content/props/black_hole/, content/props/hub_stone/ (deleted), content/motes/hole_infall/, gameplay/feel/ (the lens, the departure's spiral), core/projectiles/shader_warmup.gd (one line), content/rooms/hub/hub.tscn (the stone's node), tests/content/rooms/test_hub_data.gd | HA1 (may run beside HA2) |
| HA4 | **The bare layout:** the places moved, the clearings and the dais in the shape file and drawn by the generator, the cover's fields shrunk, the candle strings and the wick placed, the fire pit placed unlit, the prop yard's corner, the Armory's place; the hub's frame time measured with the chain lit | content/rooms/hub/ (`hub.tscn`, `hub.shape.json`, `hub_ground.tscn` and its art), content/grounds/ (earth, flagstones if new), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/ (a new `test_hub_chain.gd`) | HA2, HA3 |
| HA5 | **The dark and the dawn:** `hub_dark_shown` from HubRules, Feel's `hub_dark.gd` (the dark, the carried lights out, the eyes over the dark, the hidden edge and void, the dawn's front), off for automation; RL8's and RL9's 3 s tests run with it on | core/events/events.gd (append), gameplay/flow/hub_rules.gd, gameplay/feel/hub_dark.gd, gameplay/feel/feel.gd (one line), gameplay/feel/body_looks.gd (the eyes' layer), gameplay/feel/carried_lights.gd | HA4 |
| HA6 | **The moteful void:** the far stars (`Parallax2D`, replacing the opaque `Void` sprite), the void's drifting motes in banded colours round the island (an area `MoteSource` over the void, a new mote kind `void_drift`), the islets, the seats' crystals; all hidden in the dark and kindled by the dawn | content/rooms/hub/ (`hub.tscn`, decor), content/motes/void_drift/, gameplay/feel/hub_dark.gd (switching them), gameplay/feel/altar_code.gd (crystals) | HA5 |
| HA7 | **Sound and the first spell:** the dark's ambience, the chain's rising pitch, the hole's and the dawn's cues, the music held until the dawn; the hub's RT staff a firebolt (question 2) | gameplay/feel/ (cue context for the pitch), content/rooms/hub/hub_ambience.tres, hub_music.tres, gameplay/flow/flow.gd (the hub's start cards) | HA5 |
| HA8 | **The story and the intro:** canon 4's and 7's lines, the intro's last shot landing in the dark, content/rooms/README.md's hub paragraph; then **the owner's playtest** on `/preview/` and its fixes | docs/STORY.md, gameplay/flow/intro.gd, content/rooms/README.md | HA6, HA7 |

HA2 and HA3 may run side by side (no shared file but the cues' folder, where each adds files). HA6 and HA7 may run side by side. Each step updates the docs it touches (content/props/README.md's worked props, content/motes/README.md, gameplay/feel/README.md's parts, gameplay/flow/README.md's events).

## Tests

- **HA2:** `test_candle.gd` and `test_wick.gd` in their folders: unlit → lit on fire and on burn; the wick lit by a plain bolt and by each element; a string of five candles 32 units apart catches in order, each 0.15 s after the one before (to the tick); frost and water put a lit candle out and fire relights it, kindling again; a wizard inside a kindling pulse takes no damage and no burn; `test_prop_data.gd` (pools: the kindling fits a full pool); `tools/test_prop_art.py`.
- **HA3:** `test_black_hole.gd`: fire wakes it from `asleep`; HubRules lights it with every wizard in its area, from `asleep` and from `unlit`, and `run_requested` on it departs at 1, 2 and 4 players; a wizard outside does not count; an asleep hole that nobody fills stays asleep (HubRules asks `unlit` only of a hole it lit); `test_hub_data.gd`'s area and clearance checks moved from the stone; the lens shader in `ShaderWarmup` (its test fails otherwise) and in `renderer_shaders.gd` on both renderers; a screenshot of each state.
- **HA4:** `test_hub_chain.gd`: every candle is reached from the wick through kindling reach (worked out from the placements, so moving a candle in the editor is checked); a bolt at the wick lights every candle and wakes the hole within 4 s of game time; the hole is reached by at least two ways (putting out any one candle still wakes it); the chain played twice gives the same hash, and a snapshot taken mid-chain finishes the same (`test_snapshot.gd`'s helpers); every spawn within 96 units of the hole's area; `test_hub_data.gd`'s clearances for the new places; `test_room_cover.gd` (no grass on a clearing or the dais); the hub's frame time with the chain lit, before and after, in the PR.
- **HA5:** `tests/gameplay/feel/test_hub_dark.gd`: dark while the hole is asleep, lit after it wakes, the message sent again after a restore, the dawn's front by blocks and in three steps (Smooth), the carried lights out in the dark, off under automation; `test_sim_rules.gd` names nothing new; RL8's and RL9's new-run-under-3-s tests with the dark on; screenshots: beats 2, 6, 9 and 10 (`shot_hub_awakening.gd`).
- **HA6:** the void's motes never over the island (a sampled check against the floor's cells); hidden in the dark and shown after the dawn; `test_altar_seats.gd`; screenshots of the whole island lit (as mockup c).
- **HA7:** the catch's pitch steps and its four-voice cap (`tests/gameplay/feel/`); the hub's start cards hold a fire infusion on RT; the music starts with the dawn.
- **HA8:** the story validator on the new lines; the intro's last frame in the dark (a screenshot).

Run with each step: `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd` (HA2 to HA4 add simulation content).

## Fit with the design

- **Pillar 2 (nobody waits):** the dark gates nothing; any player lights it for all; the run's start is the door rule, as today.
- **Pillar 1 and "Surprising combos":** the arrival shows a spell meeting props that react; candles answer fire, frost and water as every prop answers elements.
- **"Short loops":** under 3 s from death to a new run, tested with the dark on.
- **One game everywhere:** the chain is simulation, the dark is drawing.
- **Readable chaos:** the dark lasts until the player acts; in a fight nothing is dark (the Vaults are unchanged).
- **The art direction:** "spell shots are the one thing that glows" (DESIGN.md) holds for the shots; the hub's light sources and the hole's ring glow as the hub's art already may (hub-rework.md, rule 6). The black hole is the hub's own landmark, not a spell.
- No line of DESIGN.md changes.

## Open questions for the owner

1. **How dark is the dark?** (a) Pitch black: only the eyes and the wick's one ember; the island, the edge and the void unseen until the dawn (the plan's pick, mockup a). (b) Nearly black, the coast's magic seam faintly showing, so the island's outline is there from the start. (c) The black hole faintly visible too (its dull ring), so a new player sees where runs start before lighting anything.
2. **The first spell:** (a) the hub's RT staff becomes a firebolt (bolt with fire) for every hub start, so the first cast is the owner's firebolt (the plan's pick). (b) Keep the plain bolt; the wick catches from any hit, so it works anyway, and fire is shown by the chain. (c) Give the staff a one-off "spark" cast for the dark only.
3. **What lights the wick:** (a) any hit, of any element or none, so a seat with no fire is never stuck (the plan's pick). (b) Only fire, as every other candle: purer, but a party whose hub staffs hold no fire stays dark (still able to start a run).
4. **The beam from above** (the hub rework's light falling on the landing: "home is up"): (a) none; the light is the candles' and the hole's (the plan's pick: a beam would light the dark). (b) A faint beam that appears at the dawn. (c) Keep it from the start, as the one thing lit in the dark besides the eyes.
5. **The prop yard** (every prop with no role, a test and showcase place): (a) a small clearing at the island's south-west, out of the way (the plan's pick). (b) Stood only while the hub's cheat code is on, so the bare hub has none. (c) Where it is today.
6. **The black hole's lens** (the floor bent round it): (a) a canvas shader, with the painted swirl as its fallback when Dynamic lighting is off (the plan's pick, mockups c and d). (b) Painted art only, no shader: cheaper, but the floor round it does not move.
7. **How long the chain runs:** (a) about 3 s to the far coast and 1.3 s to the hole (0.15 s a hop; the plan's pick). (b) Faster, about 1.5 s in all (0.07 s a hop), so a returning party barely sees the dark. (c) Slower, about 5 s, for more show on the game's first start.
