# Hub awakening: a dark island lit by the first spell

**Status (2026-12-03): planned; the owner answered every open question on 2026-12-03 ("The owner's answers", at the end), and the plan follows the answers; awaiting the owner's approval to build.** Phase HA. Asked by the owner on 2026-12-03:

> "After falling into the hole, the staff wakes up in a completely dark room. Only its eyes can be seen. The player can then cast a firebolt, which ignites small candle props located all over (spreading) that then light up the whole hub. This should give a wow effect and showcase some of the games mechanics.
> The hub needs to be more "empty" in the beginning. Meta upgrades will fill it up and make it flourish.
> I have a vision of the hub being sort of a dark island floating in the moteful void. Maybe there is a cool black hole like thing at the center (the new run starter).
> It is the first place a player experiences, so it should give a wow effect! You can change whatever needs changing! Let's try and design it."

The owner's answers before planning (2026-12-03): **the dark awakening plays on every return to the hub** (the game's first start and every landing after a run; it may change once meta progression builds the hub up); **meta progression is out of scope** beyond the look (no currency, upgrades or growth stages: that is M5; one short section below says where growth could go); **"empty" means bare, not fewer functions:** the black hole run starter (replacing the teleporter stone), the Armory of starter builds (run-loop.md, RL8), the training dummies, the campfire and the altar are all there from day one (the staff rack too, until the owner's answer 5 took the premade test staffs out of the hub: the cheat code gives them now); **this is a plan with mockups;** building starts once the owner approves.

The steps are **HA1 to HA8** and **HA-C** (the cheat code's staffs and yard), one PR each with its tests ("Steps"). It builds on the hub rework (docs/milestones/hub-rework.md: the island from a shape, the magic edge, holes, all built) and **takes the place of that plan's unbuilt HR3 to HR5** (the plaza, lanterns, beam, junk-yard fence and decor, "The hub rework's last steps" below), so the hub is finished once, bare, instead of first being filled and then emptied.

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

Composed from the game's own art (the island's ground layers in `art/grounds/hub/`, the altar, the training dummy, the fire pit and its flames, the staff heads) with stand-ins drawn for the new pieces (candles, the black hole and its flagstones, the Armory's stands). 1280×720, a player's 640×360 view at the game's zoom unless said; on branch `shots/hub-awakening` (not for merging):

| | File | What |
|---|---|---|
| a | `shots/awakening_a_dark.png` | The landing in the dark: two seats' eyes (one glancing at the other) and the wick's one ember. Nothing else. |
| b | `shots/awakening_b_spread.png` | About a second after the first bolt: the chain seven candles out from the wick, kindling sparks at its front, the landing's ring, the campfire and the winding strings toward the training ring, the altar and the north coast lit, the rest still dark. The staffs now show in the candles' light. |
| c | `shots/awakening_c_island.png` | The whole island lit and bare, the black hole awake in the middle, the moteful void round it (the whole room, scaled to fit). |
| d | `shots/awakening_d_black_hole.png` | The black hole close up, four staffs on its flagstones, the hole lit (everyone in): the photon ring, the spiral of motes, the floor bent round it, shards of floor orbiting. |
| e | `shots/awakening_e_dawn.png` | The dawn: the hole has just woken and the light is going out from it as a front of whole-pixel blocks; past the front only the candles show. |

The mockups follow the plan's layout and its chain (every candle reached from the wick within the kindling's reach, the ring round the hole reached at hop 18 of 29; the strings winding, as the owner asked). The light is drawn in bands, as the game's spell light is; the stand-ins are drawn at 2x detail but are not final art.

## The sequence, beat by beat

All times at 60 frames a second; "tick" is the simulation's (core/sim/README.md).

| Beat | What happens | Sim or Feel | How long |
|---|---|---|---|
| 1. The fall | The loading screen ends; the staffs fall in (the existing landing: the room starts, the wizards stand at their spawns). A thud, dust motes at each spawn, unseen in the dark but heard. | Feel (sound, motes) | as today |
| 2. Only the eyes | Total dark: the room's light is nearly none (Feel's dark, below), the void's motes, the rim's seam and glow, the islets and the stars are hidden, the wizards' carried lights are out. **Each staff's eyes show**, drawn over the dark, with a catchlight pixel in its seat's colour so four players tell themselves apart. The eyes blink (Feel's clock) and, for their first second, glance toward the wick. | Feel | until someone lights the wick |
| 3. The wick | One candle on the landing pad, the wick, glows with a single pulsing ember pixel: the only thing besides the eyes. It is the hint, and a staff's eyes looking at it is the second hint. No text. | Sim (its state) and Feel (its look) | |
| 4. The first spell | Any staff casts: the hub's plain bolt on RT does it, unchanged (the owner's answer 2). The bolt's own glow and spell light light the floor as it flies, so the first spell is also the first look at the island. | Sim (the cast); Feel (the light) | |
| 5. The wick catches | The bolt hits the wick: **any hit lights the wick** (the owner's answer 3), fire or not, so nobody is stuck in the dark with the wrong staff. The wick plays its catching frames (an ember, a small flame, the full flame) and casts its kindling. | Sim | 3 frames |
| 6. The chain | A lit candle **kindles** its neighbours: as it catches, its staff casts a small fire pulse (reach 44 units, power 0: no damage) after a short fuse (its wind-up, 0.12 s). Every unlit candle the pulse reaches is hit by fire and catches, and kindles in turn. Candles stand in **winding strings** 28 to 40 units apart along the ways ("The layout"), with small clumps here and there, so the flame runs along them and forks where they fork: a fire you can watch travel. **The ways run round the island and close in on the hole:** from the landing out past the campfire and east, on round the training ring and the altar, and only then inward to the ring round the hole, from the west and the east. Each catch is a small bright "fwip", each a step higher than the last. | Sim (states, casts, hits); Feel (flames, light pools, sparks at the front, sound) | about 29 hops at 0.12 s: **2.2 s** from the wick to the hole's ring (hop 18), **3.5 s** to the last candle (the Armory's row) |
| 7. The places light | The chain lights each place as it arrives: the campfire (the fire pit, placed unlit: fire lights it, its own rule), the ring round the dummies, the altar's ring, the Armory's row. | Sim | within the 3 s |
| 8. The hole wakes | The ring of candles on the hole's dais catches; their kindling reaches the hole's hurt shape (a radius of 40 round the disc), which wakes (`asleep` → `unlit`, its frames: the photon ring warming from dull violet through four steps to white-hot, the spiral of motes starting). A deep "whumm". | Sim (its state); Feel (its look, sound) | 6 frames |
| 9. The dawn | As the hole wakes, **the light goes out from it across the island** as a front of whole-pixel blocks (mockup e), about 0.8 s from the hole to the farthest coast. The strings still running (the Armory's, the north coast's) finish in the light: their flames and chimes still show, and the last catch is the Armory's row, about a second after the dawn. Inside the front the room's light is back to the hub's (ambient 1.0), the rim's seam and glow, the drips, the islets, the stars and the void's motes kindle as the front passes them. The hub's music comes in on the dawn. | Feel | 0.8 s |
| 10. The hub | Everything works as it does today. Candles burn on (a still prop costs nothing a tick). Frost puts a candle out, fire lights it again, and its kindling relights any dark neighbours, so the hub is a toy box for elements too. | Sim | |

**A hit that is not fire** does nothing to candles (only the wick takes any hit). **A fire hit straight on the hole** (a fire card from the bag or the cheat code) wakes it early (fire on `asleep`), dawn and all, before the chain has gone round: a shortcut for a party that knows the hub, and meant. **A candle put out before the dawn** keeps the chain from passing it; the strings fork and loop (the ring round the hole is a loop, reached from the west and the east), so the hole is always reached by some way unless every way is put out on purpose, and then the hub stays dark until someone lights a candle again, which is a fine joke and stops nothing (below).

## Nothing waits for the dark

The dark is a look, never a gate (DESIGN.md pillar 2, the no-waiting rules):

- **Nothing is locked in the dark.** Walking, casting, the builder, the cheat code, the Armory, the altar, joining, leaving and **the black hole all work from the first tick,** lit or not. The hole asleep starts a run exactly as the hole awake does (HubRules asks a `run_start` prop for `lit` from any state, and leaves an `asleep` one alone otherwise; "The black hole").
- **Death to a new run stays under 3 seconds** (DESIGN.md, "Short loops"; run-loop.md RL8 and RL9 test it). The awakening adds no tick to it: no input is held, no hold or intro stops the game, nothing is waited for, and **every spawn is at most 96 units from the edge of the hole's area** (today's spawns to the stone's area: about 1 s at a wizard's 90 px a second). A party that knows the hub walks to the hole in the dark and goes; the candles stay unlit and it costs nothing. The dark is Feel's, so what could slow a new run is the simulation's side alone: HA3 adds a run started from an `asleep` hole with nothing lit to RL8's and RL9's under-3-s tests, and HA4's test of every spawn's distance to the hole's area is the guard on walking.
- **Any player lights it for everyone.** The candles are in the one shared world; one staff's bolt wakes the hub for all four, on every machine. Nobody needs anyone else's spell, and nobody waits for one.
- **Online:** the candles, the hole and their casts are simulation state, so a client playing the host's frames (net/README.md) sees the chain catch at the same ticks. The dark itself is Feel's, worked out on each machine from the hole's state (below). A machine that joins in the hub mid-chain gets the candles' states in the snapshot and its Feel picks up the dark or the light from the message sent again after a restore.

## The layout of the bare island

The island's shape (`content/rooms/hub/hub.shape.json`, HR2: about 44×28 tiles, its coast, cracks and magic edge) stays. What changes is what stands on it and what is drawn on the turf: **one centre, five places, winding ways of candles between them, and a lot of bare dark turf in between** (mockup c).

| # | Place | Where (room px, the room 1600×1088) | What is there |
|---|---|---|---|
| 1 | **The black hole** | the middle, (800, 548) | The run starter, on a dais of broken flagstones about 220 px across, leaning in toward the hole and bent by it. Its standing area is the stone's (96×96), so who counts as on it does not change. A ring of 15 candles on the dais, at a radius of 76 (64 up and down), 30 to 33 apart, within the kindling's reach of the hole's hurt shape. |
| 2 | **The landing** | north of the hole, its pad at (800, 400), the spawns along its south side at y 440, so every spawn is within 96 units of the hole's area (its top at y 500) | A small clearing of trodden earth: the four spawns, the wick at (800, 420) in their middle, a ring of 8 candles round the pad. |
| 3 | **The campfire** | west of the landing, (640, 420) | The fire pit (`content/props/fire_pit`, placed **unlit**: the chain lights it by its own rule, so HR4's `starts_in` is not needed), in a clearing of earth. |
| 5 | **The training ring** | west, (410, 548) | The three dummies in a half-worn chalk ring in a clearing of earth, a ring of candles round it. |
| 6 | **The altar** | east, (1168, 548) | The multiplayer altar on a round of old flagstones, the joiners' spawns beside it, a ring of candles round it. |
| 7 | **The Armory** | south, (800, 808) | RL8's row of four stands, one a starter build, on a clearing of earth, a row of candles in front. RL8 builds the stands and their rules; this plan only gives them their place (if RL8 merges first, HA4 moves them). |
| 8 | **The prop yard** | only while the cheat code is on (the owner's answer 5): a small clearing at the island's south-west, (330, 830) | Every prop with no role, as today (the candles and the wick are props with no role, so they stand there too), stood when the code is first entered in a running hub; the default hub has none. |

**Ways of candles** (mockup c): **organic, winding paths and small clumps, never straight spokes** (the owner, 2026-12-03, as their hub-rework pick: no straight lines). Each way is a smooth curve through a few points with a slow wobble across it, its candles 28 to 40 apart along it with a couple of units of jitter, and now and then a second cluster a little off the way, so it reads as candles set down by hand. The rings round the places are wobbly loops, not circles. In the order the chain takes them: the landing's ring; west past the campfire and on round the training ring, east across the bare turf round the altar, and north to a string along the north coast; from the training ring and the altar inward to the ring on the hole's dais (the only ways in); and from the altar on down to the Armory's row, which a way joins to the hole's ring from the south. About **145 candle props** (one body, one light each), every one within the kindling's reach (44) of one lit before it (a test, HA4). The ways are curves in the shape file, as the clearings are, and the candles stand along them, so moving a way moves its candles (HA4).

**Bare:** the grass grows only in a few patches round the edge and the places (the cover's fields drawn again, smaller); the clearings of trodden earth and the flagstones are ground materials drawn by the shape generator (HR2's `tools/ground_shape.py`, with the clearings as curves in the shape file, as HR3 planned for the paths); there are no lanterns, no beam, no fence and no decor beyond the rack's frame (HR3 to HR5 dropped, below). The light comes from the candles, the campfire and the hole.

## The black hole

A new prop, `content/props/black_hole/`, in the stone's place (the stone's folder, `content/props/hub_stone/`, goes with HA3; its tests move to the hole):

- **Role `run_start`** with the stone's area (96×96): lit while every wizard of the hub stands in its area, `run_requested` on the lit hole departs for a run, carrying the whole player (gameplay/flow/README.md, "The hub"). Starting a run is the door rule (DESIGN.md, no-waiting rule 5: shared decisions are made by walking), as it is today. The names stay: `start_stone_changed`, `Flow.is_stone_lit` and the `stone_lit` cue keep theirs (the events list is append-only and a rename reaches far for nothing); only the cue's sound is redrawn.
- **States** (its `PropStates`): `asleep` (the first: dull, cold, the dark's), `unlit` (awake: `element_hit fire` on `asleep` → `unlit`, with its cue) and `lit` (everyone in).
- **One change to HubRules** (HA3): today it asks every `run_start` prop for `lit` or `unlit` whenever its state differs, which would wake an `asleep` hole on the first tick. It learns `ASLEEP` beside `LIT` and `UNLIT`: a prop in `asleep` is asked for `lit` when every wizard is in (so a party in the dark starts a run as fast as ever) and is otherwise left alone; once lit and left, it is asked for `unlit` as the stone is, so a hole that has been used stays awake. It is data-led (a prop with no `asleep` state, the stone, is treated as today), and its tests are HA3's.
- **Its hurt shape:** a circle of radius 40 round the disc (invincible, hittable, not blocking), so a fire spell at the hole and the ring's kindling land on it.
- **Walkable,** not a hole in the grid: the party stands in it. Its look sits on the floor (`ON_FLOOR`), under the bodies.
- **Its look**, drawn from parts by `tools/prop_art.py` (as every prop's): a disc of near-black (about 68 px across) with a stepped edge; the **photon ring** a pixel or two wide round it, dull violet asleep, white-hot and banded in the elements' colours awake, brighter and turning faster lit; **shards of floor** orbiting it (a layer of frames); **motes spiralling in** along three arms in the elements' colours (a `MoteSource` on the look, a new mote kind `hole_infall` that flies inward on a spiral: content/motes, drawing only), sparse and slow asleep, thick awake, thicker lit, and pulled off each wizard standing in it while lit (Feel, from the wizards in its area, view only). Its changes of state play their frames (Smooth).
- **The floor bent round it** (mockups c and d): a canvas shader, `black_hole_lens.gdshader`, on a sprite over the dais, reading the picture under it and turning it round the hole by an amount that grows toward the disc (a swirl), snapped to whole world pixels and darkened toward the disc in bands. View only. It reads the screen texture, which both renderers have; it is listed in `ShaderWarmup`, compiled by `tests/smoke/renderer_shaders.gd` on both, and with **Dynamic lighting off** (or on any machine where it does not compile) the dais's own painted swirl shows instead, so the look degrades, never breaks. (core/README.md, "The shot shaders"; AGENTS.md, two renderers.)
- **Departure:** as the party departs (`run_departure_changed`, `Departure.TICKS`), Feel draws each wizard spiralling in and shrinking toward the disc in whole-pixel steps, before the loading screen. View only; the departure's ticks are unchanged.
- **Light:** a violet light (`light_reach` about 150) awake, stronger lit; none asleep.

## The candles

New props, all data and art (content/props/README.md: one folder each, no code):

- **`content/props/candle/`, `candle_pair/` and `candle_trio/`**: one, two and three candles. One folder a cluster, since a `PropStandIn` picks a prop, not a look; the pair and the trio name the candle's `candle_states.tres` (a `PropStates` may name another prop's) and its staff, so the rules are written once. Invincible, not blocking (bodies walk through: they are small), hittable.
  - States: `unlit` (first) → on `element_hit fire` or `status burn` → `lit`. `lit`: `entered` → cast 1 (the kindling); `refused 1, dry` → stays lit, kindles nothing. `lit` → on `element_hit frost`, `element_hit water` or `status soak` → `out`. `out` → on `element_hit fire` → `lit` (and kindles again).
  - Staff 1, the kindling: **fire · pulse**, wind-up 0.12 s (the fuse), its reach 44 units (the pulse's size through `stats.spell_scale`). **Its pool holds eight kindlings** and never refills (a still prop's pools do not: content/props/README.md), so a candle put out and relit kindles its neighbours again up to eight times and then only burns (the `refused … dry` row): a toy for a long while, never a loop.
  - **It hurts nobody** (`stats.power` 0): a wizard inside a pulse takes no damage, and a burn it puts on one deals none (a burn's damage is its caster's power). **HA2 starts by checking this:** that a power-0 fire pulse still lands on a candle as `element_hit fire`. If it does not, the fallback is the smallest power that lands, with its damage checked to round to 0 on a wizard.
  - Looks: `unlit` a still candle; `lit` the catching frames (ember, small flame, full: `loop_from` 3) then the flame's loop, a warm light (`light_reach` about 46, flicker, Fire's light shade), a few ember motes; `out` a wisp of smoke frames then a still, wet-dark wick.
- **`content/props/wick/`**: the landing's first candle. The trio's art, but its own states: `smoulder` first (its look the trio with **one pulsing ember pixel**, and a light so faint it lights only that pixel), which catches on **any hit**: `element_hit` rows for plain and every element (question 3), into the candle's `lit` (its catching frames, then its kindling). From `lit` on it is a candle.

All are props with no role, so the prop yard (with the cheat code) stands one of each too (harmless: a candle there is lit by fire like any other).

**Cost.** A still prop (no `timer`) is not stepped; a candle costs a body, a hurt shape and, while lit, one light. About 145 lights in one room is more than any room has today, so HA4 measures the hub's frame time with the chain lit (`bench/` under the shared lock, before and after, in its PR) and, if the light grid needs it, merges a cluster's light into its string's (fewer, wider lights) before adding candles: the count is a number of the layout, not of the design.

## Simulation and Feel

| | Simulation (state: tick, hashed, snapshotted, the same on every machine) | Feel (view only) |
|---|---|---|
| Candles and the wick | their states, the kindling casts and their wind-ups, the pulses' hits | flames, catching frames, light pools, ember and smoke motes, kindling sparks at the front |
| The black hole | its state (`asleep`, `unlit`, `lit`), its area in HubRules | the disc, the photon ring, the spiral motes, the lens, the departure's spiral |
| The campfire | the fire pit's state (lit by the chain) | as today |
| The dark | nothing | **all of it:** the room's light nearly none, the carried lights out, the void, the rim and the stars hidden, the eyes over the dark, the dawn's front |
| Sound and music | nothing | every cue, the chain's rising pitch, the music held until the dawn |

**The dark, in Feel** (`gameplay/feel/hub_dark.gd`, a new part, one file): it is on while a `run_start` prop of the hub is in its `asleep` state (named, not "the first"), which it learns from a new view-only message **`hub_dark_shown(dark: bool)`** (appended to `core/events/events.gd` and to Flow's "Sends" in gameplay/flow/README.md), sent by Flow's `HubRules` (which already reads the run-start props each tick) when it changes and again after a restore (gameplay/flow/README.md, "View-only messages"; what was last sent is a new `_dark_sent` in HubRules' `DERIVED`). Outside the hub it is false. So Feel never reads a prop's state directly and Flow never knows about light. While dark:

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
| `stone_lit` (the name kept) | the hole enters `lit` | redrawn as the hole's pull, rising while everyone is in |

## The test staffs and the cheat code (the owner's answer 5)

The owner's answer (2026-12-03), on the prop yard: "The chest code should give the staffs. They should not be in the hub" ("chest code" is the cheat code). **Read as:** the premade test staffs (the rack's eleven, `content/items/staffs/`) are no longer on a rack in the hub; the cheat code gives them, as it gives every card; and the prop yard, the other test place, likewise stands only while the cheat code is on. The Armory stays: it is the run's start, not a test place. So the bare hub has no rack and no yard.

- **The code** (`all_cards_requested`, `hud/widgets/cheat_code.gd`, heard by Flow's `_on_all_cards_requested`): while the hub runs, the typer's wizard gets every card (as today) **and every premade staff, into its staff bag** (`Inventory.add`; the hub has no run, so its bags have no limit: `SessionRules.bag_capacity`, items I4). Only the typer's wizard, as today. A staff already held (by id) is not given twice, so typing it again adds nothing.
- **The prop yard** stands the first time anyone enters the code in a running hub, for everyone (it is one shared world): Flow's `PropYard` stands every prop with no role in its zone then, not at the hub's start; that it stood is Flow state (hashed, snapshotted), so a machine joining later sees it too. The yard's clearing is off every way of candles and every spawn, so nothing stands in it; a body that does is pushed out as a prop placed on it would push it (the existing rule for a body standing up where a prop stands).
- **What changes elsewhere:** run-loop.md's line that "the rack's premade staffs stay in the hub for trying builds" (this PR adds a line there); **docs/DESIGN.md's hub line** names "premade builds on large staffs on its rack", which only the owner changes (question 8); the bots' hub errand that takes the rack's Firebolt (`tests/bots/test_bot_hub.gd`, `tests/bots/playtest.gd`, `bench/bots`) takes its build at the Armory instead once RL8 has merged, and until then the bot enters the code; `test_hub_data.gd`'s rack checks go; `tests/core/test_content_determinism.gd` keeps playing every premade staff (it lays each by a wizard itself, not from the rack).

## How it fits the run loop

- **RL8, the Armory:** its stands stand at the Armory's place (row 7); picks work in the dark; a seat with no pick takes the default, as planned. RL8's "a new run under 3 s" gains a run started from an `asleep` hole with nothing lit (HA3; above).
- **RL9, the run's end:** the summary panel shows over each player's view in the hub as planned; it does not hide the dark (the panel is HUD, the dark is the world) and stops nothing.
- **The intro** (`gameplay/flow/intro.gd`): its last shot lands on the Landing in the dark; the game's first start ends on beat 2 (HA8).
- **The hub's cheat code** gives the premade test staffs as well as every card, and stands the prop yard (the owner's answer 5, above); the bag works as today. RL8's "nothing from the rack or the hub's bag reaches a run" holds for the code's staffs: a run starts with the starter build only.

## Later growth (M5, not designed here)

The bare island leaves room where meta progression can make it flourish: the clearings between the ways, the north coast's empty meadow, the islets (which could be reached and built on), more candle strings and lanterns lighting new places, grass and flowers spreading as the hub grows, and the void filling with more and brighter motes. Nothing in this plan fixes how.

## The hub rework's last steps

hub-rework.md's HR3 (the plaza and the paths), HR4 (the places and decor, `PropStandIn.starts_in`) and HR5 (the islets, the stars, the seats' crystals, the story) are not built. This plan takes their place:

- **Kept:** HR3's ground materials and curves in the shape file (here for the clearings and the dais), HR5's bobbing islets and far stars (a `Parallax2D`, drawing only: in HA6, hidden in the dark), HR5's seats' crystals on the altar (in HA6), the places' order round a centre.
- **Dropped:** the ringed plaza and its lanterns (the hole's dais replaces it), the beam from above and its `falling_dust` on the landing (the dark has no beam: the owner's answer 4), the junk yard's fence, the logs, the decor beyond the rack's frame, and `starts_in` (the campfire is lit by the chain).
- hub-rework.md's status line says so (this PR adds the line, as planned and awaiting the owner's approval; it is made final with the answers).

## Steps

One PR each, for one fresh session. "After" is what a step waits on.

| Step | What | Main files | After |
|---|---|---|---|
| HA1 | **This plan** (this PR, with a line on the hub rework's status and the ROADMAP's entry); then the owner's answers | docs/milestones/hub-awakening.md, docs/milestones/hub-rework.md, docs/ROADMAP.md | the owner |
| HA2 | **The candles and the wick:** the four prop folders, their states, the kindling staff (power 0, checked first), their looks drawn by `tools/prop_art.py`, the `candle_catch` and `candle_out` cues and sounds | content/props/candle/, candle_pair/, candle_trio/, wick/, tools/prop_art.py (+ its test data), tools/ sound recipes, audio/, content/cues/ | HA1 |
| HA3 | **The black hole:** the prop and its states, its looks and `hole_infall` motes, the lens shader with its warm-up and fallback, the `hole_wake` cue and the `stone_lit` cue's new sound, HubRules' `asleep`; it replaces the stone in `hub.tscn` (the stone's folder deleted, everything that names it moved to the hole) | content/props/black_hole/, content/props/hub_stone/ (deleted), content/motes/hole_infall/, gameplay/flow/hub_rules.gd, gameplay/feel/ (a new `hole_lens.gd`, the departure's spiral), core/projectiles/shader_warmup.gd (one line), content/rooms/hub/hub.tscn (the stone's node), tools/room_art.py and tools/test_room_art.py (the stone's art out), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/test_flow_hub.gd, tests/bots/playtest.gd, tests/screenshots/shot_hub.gd | HA1 (may run beside HA2) |
| HA4 | **The bare layout:** the places moved, the clearings and the dais in the shape file and drawn by the generator, the cover's fields shrunk, the candle strings and the wick placed, the fire pit placed unlit, the rack and its staffs taken out of `hub.tscn`, the Armory's place; the hub's frame time measured with the chain lit | content/rooms/hub/ (`hub.tscn`, `hub.shape.json`, `hub_ground.tscn` and its art), content/grounds/ (earth, flagstones if new), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/ (a new `test_hub_chain.gd`) | HA2, HA3, HA-C |
| HA5 | **The dark and the dawn:** `hub_dark_shown` from HubRules, Feel's `hub_dark.gd` (the dark, the carried lights out, the eyes over the dark, the hidden edge and void, the dawn's front), off for automation | core/events/events.gd (append), gameplay/flow/hub_rules.gd (the message), gameplay/flow/README.md, gameplay/feel/hub_dark.gd, gameplay/feel/feel.gd (one line), gameplay/feel/body_looks.gd (the eyes' layer), gameplay/feel/carried_lights.gd | HA4 |
| HA6 | **The moteful void:** the far stars (`Parallax2D`, replacing the opaque `Void` sprite), the void's drifting motes in banded colours round the island (an area `MoteSource` over the void, a new mote kind `void_drift`), the islets, the seats' crystals; all hidden in the dark and kindled by the dawn | content/rooms/hub/ (`hub.tscn`, decor), content/motes/void_drift/, gameplay/feel/hub_dark.gd (switching them), gameplay/feel/altar_code.gd (crystals) | HA5 |
| HA7 | **Sound and the first spell:** the `hub_dark`, `eyes_blink` and `dawn` cues, the chain's rising pitch, the music held until the dawn | gameplay/feel/feel_cues.gd (the catch's pitch step), gameplay/feel/hub_dark.gd (the music's hold), content/cues/, tools/ sound recipes, audio/, content/rooms/hub/hub_ambience.tres, hub_music.tres | HA5 |
| HA-C | **The cheat code's staffs and yard:** the code gives every premade staff too; the prop yard stands on the first code in a running hub, not at its start; the bots' hub errand off the rack | gameplay/flow/flow.gd (`_on_all_cards_requested`), gameplay/flow/prop_yard.gd, hud/widgets/cheat_code.gd (its doc), tests/gameplay/flow/, tests/bots/test_bot_hub.gd, tests/bots/playtest.gd, bench/bots/ | HA1 |
| HA8 | **The story and the intro:** canon 4's and 7's lines, the intro's last shot landing in the dark, content/rooms/README.md's hub paragraph; then **the owner's playtest** on `/preview/` and its fixes | docs/STORY.md, gameplay/flow/intro.gd, content/rooms/README.md | HA6, HA7 |

HA2 and HA3 may run side by side (no shared file but the cues' folder, where each adds files). HA6 and HA7 may run side by side, and HA-C beside HA2 and HA3. Each step updates the docs it touches (content/props/README.md's worked props, content/motes/README.md, gameplay/feel/README.md's parts, gameplay/flow/README.md's events).

## Tests

- **HA2:** `test_candle.gd` and `test_wick.gd` in their folders: unlit → lit on fire and on burn; the wick lit by a plain bolt and by each element; first, a power-0 fire pulse lands on a candle as `element_hit fire`; a string of five candles 36 units apart catches in order, each 0.12 s after the one before (to the tick); frost and water put a lit candle out and fire relights it, kindling again, for eight cycles, and a ninth relight burns without kindling (`refused … dry`); a wizard inside a kindling pulse takes no damage, and any burn deals none; the pair and the trio follow the candle's states; `test_prop_data.gd` (pools); `tools/test_prop_art.py`.
- **HA3:** `test_black_hole.gd`: fire wakes it from `asleep`; HubRules lights it with every wizard in its area, from `asleep` and from `unlit`, and `run_requested` on it departs at 1, 2 and 4 players; a wizard outside does not count; an asleep hole that nobody fills stays asleep, and one lit and left goes to `unlit`; the stone's behaviour unchanged for a `run_start` prop with no `asleep` state; RL8's and RL9's new run under 3 s, started from an `asleep` hole with nothing lit; `test_hub_data.gd`'s area and clearance checks moved from the stone; the lens shader in `ShaderWarmup` (its test fails otherwise) and in `renderer_shaders.gd` on both renderers; a screenshot of each state.
- **HA4:** `test_hub_chain.gd`: every candle is reached from the wick through kindling reach (worked out from the placements, so moving a candle in the editor is checked); a fire bolt (a test staff of bolt and fire, whatever the hub's start cards are) at the wick lights every candle within 4 s of game time and wakes the hole about 2.2 s in; the hole is reached by at least two ways (with any one candle but the wick put out first, the hole still wakes); the chain played twice gives the same hash, and a snapshot taken mid-chain finishes the same (`test_snapshot.gd`'s helpers); every spawn within 96 units of the hole's area; `test_hub_data.gd`'s clearances for the new places; `test_room_cover.gd` (no grass on a clearing or the dais); the hub's frame time with the chain lit, before and after, in the PR.
- **HA-C:** the code gives the typer's wizard every card and every premade staff, once each, and no other wizard; nothing in a run; the prop yard absent at the hub's start and standing after the first code, on every machine, through a snapshot; the bots' hub test starts a run with a build not taken from a rack.
- **HA5:** `tests/gameplay/feel/test_hub_dark.gd`: dark while the hole is asleep, lit after it wakes, the message sent again after a restore, the dawn's front by blocks and in three steps (Smooth), the carried lights out in the dark, off under automation; a machine joining a hub whose hole is awake shows it lit at once, with no dawn; `test_sim_rules.gd` names nothing new; screenshots: beats 2, 6, 9 and 10 (`shot_hub_awakening.gd`).
- **HA6:** the void's motes never over the island (a sampled check against the floor's cells); hidden in the dark and shown after the dawn; `test_altar_seats.gd`; screenshots of the whole island lit (as mockup c).
- **HA7:** the catch's pitch steps and its four-voice cap (`tests/gameplay/feel/`); the music starts with the dawn.
- **HA8:** the story validator on the new lines; the intro's last frame in the dark (a screenshot).

Run with each step: `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd` (HA2 to HA4 add simulation content).

## Fit with the design

- **Pillar 2 (nobody waits):** the dark gates nothing; any player lights it for all; the run's start is the door rule, as today.
- **Pillar 1 and "Surprising combos":** the arrival shows a spell meeting props that react; candles answer fire, frost and water as every prop answers elements.
- **"Short loops":** under 3 s from death to a new run, tested from an `asleep` hole with nothing lit.
- **One game everywhere:** the chain is simulation, the dark is drawing.
- **Readable chaos:** the dark lasts until the player acts; in a fight nothing is dark (the Vaults are unchanged).
- **The art direction:** "spell shots are the one thing that glows" (DESIGN.md) holds for the shots; the hub's light sources and the hole's ring glow as the hub's art already may (hub-rework.md, rule 6). The black hole is the hub's own landmark, not a spell.
- One line of DESIGN.md is touched by the owner's answer 5: the hub's "premade builds on large staffs on its rack" (question 8; only the owner edits DESIGN.md).

## The owner's answers (2026-12-03)

1. How dark: **(a) pitch black,** only the eyes and the wick's ember.
2. The first spell: **(b) keep the plain bolt.** The wick takes any hit; the hub's RT staff is not changed (HA7 no longer touches the start cards).
3. The wick: **(a) any hit.**
4. The beam from above: **(a) none.**
5. The prop yard: "The chest code should give the staffs. They should not be in the hub." Read as written in "The test staffs and the cheat code": no rack of test staffs in the hub, the cheat code gives them, and the prop yard stands only while the code is on (step HA-C). The Armory stays.
6. The hole's lens: **(a) a shader,** with the painted swirl as its fallback.
7. The chain's speed: **(a) 0.12 s a hop,** about 3.5 s in all.
8. Added by the owner: **the candle strings are organic, winding paths with small clumps, not straight spokes** ("The layout"; mockups b, c and e redrawn, with no rack).

## Open questions for the owner

8. **DESIGN.md's hub line** (owner-only): it says the hub has "premade builds on large staffs on its rack". With answer 5, it would read, for example: "...for trying builds the hub has Play's dash and bolt in the bag, every card and the premade staffs behind the hub's cheat code, and training dummies". (a) Change it so (the plan's pick). (b) Keep the line and keep a rack after all.

## The questions (answered above)

1. **How dark is the dark?** (a) Pitch black: only the eyes and the wick's one ember; the island, the edge and the void unseen until the dawn (the plan's pick, mockup a). (b) Nearly black, the coast's magic seam faintly showing, so the island's outline is there from the start. (c) The black hole faintly visible too (its dull ring), so a new player sees where runs start before lighting anything.
2. **The first spell:** (a) the hub's RT staff becomes a firebolt (bolt with fire) for every hub start, so the first cast is the owner's firebolt (the plan's pick). (b) Keep the plain bolt; the wick catches from any hit, so it works anyway, and fire is shown by the chain. (c) Give the staff a one-off "spark" cast for the dark only.
3. **What lights the wick:** (a) any hit, of any element or none, so a seat with no fire is never stuck (the plan's pick). (b) Only fire, as every other candle: purer, but a party whose hub staffs hold no fire stays dark (still able to start a run).
4. **The beam from above** (the hub rework's light falling on the landing: "home is up"): (a) none; the light is the candles' and the hole's (the plan's pick: a beam would light the dark). (b) A faint beam that appears at the dawn. (c) Keep it from the start, as the one thing lit in the dark besides the eyes.
5. **The prop yard** (every prop with no role, a test and showcase place): (a) a small clearing at the island's south-west, out of the way (the plan's pick). (b) Stood only while the hub's cheat code is on, so the bare hub has none. (c) Where it is today.
6. **The black hole's lens** (the floor bent round it): (a) a canvas shader, with the painted swirl as its fallback when Dynamic lighting is off (the plan's pick, mockups c and d). (b) Painted art only, no shader: cheaper, but the floor round it does not move.
7. **How long the chain runs:** (a) about 2.1 s to the hole's waking and 3.4 s to the last candle (0.12 s a hop; the plan's pick). (b) Faster, about 1 s to the hole and 1.7 s in all (0.06 s a hop), so a returning party barely sees the dark. (c) Slower, about 5 s in all (0.18 s a hop), for more show on the game's first start.
