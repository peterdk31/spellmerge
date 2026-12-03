# Hub awakening: a dark island lit by the first spell

**Status (2026-12-03): planned; reworked a fifth time on the owner's words on the fourth version (2026-12-03): magic rune props scattered over the island that light up with the awakening ("The runes"), and warm candle pools kept under full light. The fourth version followed the owner's answers to the third: the ground just dark with sparse motes, the Lamplighter's candle the wick that starts everything, its intro on every landing, full light after the dawn ("The owner's answers", at the end). The third version had answered the owner's feedback ("I don't think it looks like I have envisioned. First of all, it should not have grass anymore. And the demo props should not be there. It needs an NPC, to kinda give a short intro of what the hub is and how to proceed"). Nothing is open; awaiting the owner's approval to build.** Phase HA.

> "After falling into the hole, the staff wakes up in a completely dark room. Only its eyes can be seen. The player can then cast a firebolt, which ignites small candle props located all over (spreading) that then light up the whole hub. This should give a wow effect and showcase some of the games mechanics.
> The hub needs to be more "empty" in the beginning. Meta upgrades will fill it up and make it flourish.
> I have a vision of the hub being sort of a dark island floating in the moteful void. Maybe there is a cool black hole like thing at the center (the new run starter).
> It is the first place a player experiences, so it should give a wow effect! You can change whatever needs changing! Let's try and design it."

The owner's answers before planning (2026-12-03): **the dark awakening plays on every return to the hub** (the game's first start and every landing after a run; it may change once meta progression builds the hub up); **meta progression is out of scope** beyond the look (no currency, upgrades or growth stages: that is M5; one short section below says where growth could go); **"empty" means bare, not fewer functions:** the black hole run starter (replacing the teleporter stone), the Armory of starter builds (run-loop.md, RL8), the training dummies, the campfire and the altar are all there from day one (the staff rack too, until the owner's answer 5 took the premade test staffs out of the hub: the cheat code gives them now); **this is a plan with mockups;** building starts once the owner approves.

The steps are **HA1 to HA8**, **HA-C** (the cheat code's staffs, no prop yard), **HA-N** (the Lamplighter and speech) and **HA-R** (the runes), one PR each with its tests ("Steps"). It builds on the hub rework (docs/milestones/hub-rework.md: the island from a shape, the magic edge, holes, all built) and **takes the place of that plan's unbuilt HR3 to HR5** (the plaza, lanterns, beam, junk-yard fence and decor, "The hub rework's last steps" below), so the hub is finished once, bare, instead of first being filled and then emptied.

## What is rough today

Seen on main (2026-12-03; `tests/screenshots/shot_hub.gd`, and the island's art in `art/grounds/hub/`):

1. **No arrival.** A run's end or the game's start drops the party on a fully lit island at once. Nothing happens on landing, and the first thing a new player does is read a hint.
2. **It is all meadow.** The island (built in HR2) is one sheet of dark turf and grass from coast to coast; nothing tells the places apart or says where to go.
3. **The run's start is a stone.** The teleporter stone sits in the middle, plain, and lights up only once everyone is on it. It does not look like a way down into anything.
4. **The void is a backdrop.** The magic edge glows, but past it is a flat dark; nothing says the island floats in anything.
5. **It shows none of the game.** Spells, fire spreading, props that react, light: the hub uses none of them on arrival.

## The idea

**The Landing is dark when a staff lands, and the staffs who landed before left candles for the next one.** A staff falls down the shaft, hits the ground in the pitch dark, and all that shows is its two eyes, and, in the middle of the landing, a second pair, older and half shut, under a single ember glowing on a candle stub: **the Lamplighter**, an old staff asleep with its candle burnt down to a coal. The staff casts its first spell; the bolt lights the floor as it flies and hits the Lamplighter; its candle catches, it wakes ("Oh. Another one.") and starts telling the new staff where it is, and the flame jumps from its candle to the candles round it and on along strings laid across the island: past the campfire, round the training ring, along to the altar, the Armory, the far coast, and round the black hole in the middle. When the ring round the hole catches, **the hole wakes**: its accretion ring flares, motes spiral into it, and the light goes out from it across the whole island as a front, revealing the coast's magic seam and, past it, **the moteful void**: drifting motes in the elements' colours on every side, the island hanging among them.

Then the hub is what it is today, only barer: **an island of plain dark ground, nearly the void's own dark, with sparse motes drifting on and over it**; the island read by its glowing coast, the candles and the motes; **magic runes** set in the ground here and there, waking in the elements' colours as the candles' fire reaches them; each place told by its own ring of candles and its own body (the hole, the altar, the dummies, the campfire, the Armory's stands); and a black hole in the middle that takes the party down into the Vaults. In the middle of the landing stands **the Lamplighter**, who set the candles out and tells every new staff where it is and what to do: pick a build at the Armory, step into the hole.

It shows the game on arrival: casting, **fire setting props off** (the same rule as the dust heap and the fire pit: content/props/README.md), **things that react to elements** (frost puts a candle out), light in the dark (atmosphere.md), and motes, with nothing scripted: the chain is the props' own rules, played by the simulation.

**Story** (docs/STORY.md, "Not fixed yet": the shape of the hub; canon 4 and 7): the shaft ends on the Landing; the earlier staffs left candles, "for the next one down", which is generous for staffs who are sour about everything else; and under the Landing's middle is **the hole at the bottom of the hole**, a black hole that leads down into the Vaults. A staff does not ask why the bottom of a hole has another hole in it; that is how the wizard keeps house. HA8 writes the canon line.

## Mockups

Composed from the game's own art (the island's ground layers in `art/grounds/hub/`, the altar, the training dummy, the fire pit and its flames, the staff heads) with stand-ins drawn for the new pieces (candles, the black hole, the Armory's stands, the Lamplighter). 1280×720, a player's 640×360 view at the game's zoom unless said; on branch `shots/hub-awakening` (not for merging):

| | File | What |
|---|---|---|
| a | `shots/awakening_a_dark.png` | The landing in the dark: two seats' eyes and, between them, the Lamplighter's eyes, dim and half shut, under the ember on its candle stub: what to shoot. Nothing else. |
| b | `shots/awakening_b_spread.png` | About a second after the first bolt hit the Lamplighter: its candle lit, its eyes open, and the chain seven candles out from it, kindling sparks at its front; the landing's candles, the campfire and the winding strings toward the training ring, the altar and the north coast lit, the rest still dark. |
| c | `shots/awakening_c_island.png` | The whole island in full light: plain dark ground with sparse motes, no grass, no demo props, the candle trails each in their warm pools, runes glowing between them in the coast's colours, each place in its ring of candles, the black hole awake in the middle, the moteful void round it (the whole room, scaled to fit). |
| d | `shots/awakening_d_black_hole.png` | The black hole close up, four staffs round it, the hole lit (everyone in): the photon ring, the spiral of motes, the floor bent round it, shards of floor orbiting. |
| e | `shots/awakening_e_dawn.png` | The dawn: the hole has just woken and the light is going out from it as a front of whole-pixel blocks; past the front only the candles and the lit runes show. |
| g | `shots/awakening_g_runes.png` | Runes lighting, close up beside a way of candles: one rune in its four looks (dark, frame 1, frame 2, lit), and a real lit rune behind; drawn closer together than the layout places them. |
| f | `shots/awakening_f_npc.png` | The Lamplighter talking: P1 beside it on the landing; its line in a box over it, edged in P1's colour, with "A next" and "walk off: skip"; P2, in the hole, is not stopped. |

The mockups follow the plan's layout and its chain (every candle reached from the Lamplighter within the kindling's reach, the ring round the hole reached at hop 18 of 29; mockups d (the hole close up) and e (the dawn) still show the third version's ground (cracked rock): read them for the hole and the dawn's front, not for the floor; the strings winding, as the owner asked). The light is drawn in bands, as the game's spell light is; the stand-ins are drawn at 2x detail but are not final art.

## The sequence, beat by beat

All times at 60 frames a second; "tick" is the simulation's (core/sim/README.md).

| Beat | What happens | Sim or Feel | How long |
|---|---|---|---|
| 1. The fall | The loading screen ends; the staffs fall in (the existing landing: the room starts, the wizards stand at their spawns). A thud, dust motes at each spawn, unseen in the dark but heard. | Feel (sound, motes) | as today |
| 2. Only the eyes | Total dark: the room's light is nearly none (Feel's dark, below), the void's motes, the ground's motes, the rim's seam and glow, the islets and the stars are hidden, the wizards' carried lights are out. **Each staff's eyes show**, drawn over the dark, with a catchlight pixel in its seat's colour so four players tell themselves apart. In the landing's middle, a third pair, dim and half shut: the Lamplighter, asleep (its look's own eyes, drawn over the dark as the staffs' are). The eyes blink (Feel's clock) and, for their first second, glance toward the Lamplighter's ember. | Feel | until someone lights the Lamplighter |
| 3. The ember | The Lamplighter's candle stub glows with a single pulsing ember (a few pixels): the only light besides the eyes. It is the hint, and a staff's eyes looking at it is the second hint. No text. | Sim (its state) and Feel (its look) | |
| 4. The first spell | Any staff casts: the hub's plain bolt on RT does it, unchanged (the owner's answer 2). The bolt's own glow and spell light light the floor as it flies, so the first spell is also the first look at the island. | Sim (the cast); Feel (the light) | |
| 5. The Lamplighter wakes | The bolt hits the Lamplighter: **any hit lights its candle** (the owner's answer 3), fire or not, so nobody is stuck in the dark with the wrong staff. Its candle plays its catching frames (an ember, a small flame, the full flame), its eyes open in three frames, its brows go up, it casts its kindling and **starts its intro** to every seat in its reach ("The Lamplighter"). | Sim (its state, its kindling); HUD (its lines) | 3 frames |
| 6. The chain | A lit candle **kindles** its neighbours: as it catches, its staff casts a small fire pulse (reach 44 units, power 0: no damage) after a short fuse (its wind-up, 0.12 s). Every unlit candle the pulse reaches is hit by fire and catches, and kindles in turn. Candles stand in **winding strings** 28 to 40 units apart along the ways ("The layout"), with small clumps here and there, so the flame runs along them and forks where they fork: a fire you can watch travel. **The ways run round the island and close in on the hole:** from the landing out past the campfire and east, on round the training ring and the altar, and only then inward to the ring round the hole, from the west and the east. Each catch is a small bright "fwip", each a step higher than the last. | Sim (states, casts, hits); Feel (flames, light pools, sparks at the front, sound) | about 29 hops at 0.12 s: **2.2 s** from the Lamplighter's candle to the hole's ring (hop 18), **3.5 s** to the last candle (the Armory's row) |
| 7. The places light | The chain lights each place as it arrives: the campfire (the fire pit, placed unlit: fire lights it, its own rule), the ring round the dummies, the altar's ring, the Armory's row; and **the runes**, each as the kindling of a candle beside it reaches it, tracing itself in its colour over three frames ("The runes"). | Sim (their states); Feel (their light and motes) | within the 3 s |
| 8. The hole wakes | The ring of candles round the hole catches; their kindling reaches the hole's hurt shape (a radius of 40 round the disc), which wakes (`asleep` → `unlit`, its frames: the photon ring warming from dull violet through four steps to white-hot, the spiral of motes starting). A deep "whumm". | Sim (its state); Feel (its look, sound) | 6 frames |
| 9. The dawn | As the hole wakes, **the light goes out from it across the island** as a front of whole-pixel blocks (mockup e), about 0.8 s from the hole to the farthest coast. The strings still running (the Armory's, the north coast's) finish in the light: their flames and chimes still show, and the last catch is the Armory's row, about a second after the dawn. Inside the front the room's light rises to **full light** (ambient 1.0, the owner's answer 14), the ground's motes, the rim's seam and glow, the drips, the islets, the stars and the void's motes kindle as the front passes them. The hub's music comes in on the dawn. | Feel | 0.8 s |
| 10. The hub | Everything works as it does today. Candles burn on (a still prop costs nothing a tick), **each in a small warm pool of light on the dark ground even at full light** (the owner's answer 16), so the trails glow, not just dots. Frost puts a candle out, fire lights it again, and its kindling relights any dark neighbours, so the hub is a toy box for elements too. | Sim | |

**A hit that is not fire** does nothing to candles (only the Lamplighter's candle takes any hit, while it smoulders). **A fire hit straight on the hole** (a fire card from the bag or the cheat code) wakes it early (fire on `asleep`), dawn and all, before the chain has gone round: a shortcut for a party that knows the hub, and meant. **A candle put out before the dawn** keeps the chain from passing it; the strings fork and loop (the ring round the hole is a loop, reached from the west and the east), so the hole is always reached by some way unless every way is put out on purpose, and then the hub stays dark until someone lights a candle again, which is a fine joke and stops nothing (below).

## Nothing waits for the dark

The dark is a look, never a gate (DESIGN.md pillar 2, the no-waiting rules):

- **Nothing is locked in the dark.** Walking, casting, the builder, the cheat code, the Armory, the altar, joining, leaving and **the black hole all work from the first tick,** lit or not. The hole asleep starts a run exactly as the hole awake does (HubRules asks a `run_start` prop for `lit` from any state, and leaves an `asleep` one alone otherwise; "The black hole").
- **Death to a new run stays under 3 seconds** (DESIGN.md, "Short loops"; run-loop.md RL8 and RL9 test it). The awakening adds no tick to it: no input is held, no hold or intro stops the game, nothing is waited for, and **every spawn is at most 96 units from the edge of the hole's area** (today's spawns to the stone's area: about 1 s at a wizard's 90 px a second). A party that knows the hub walks to the hole in the dark and goes; the candles stay unlit and it costs nothing. The dark is Feel's, so what could slow a new run is the simulation's side alone: HA3 adds a run started from an `asleep` hole with nothing lit to RL8's and RL9's under-3-s tests, and HA4's test of every spawn's distance to the hole's area is the guard on walking.
- **The Lamplighter stops no one:** its lines are a box per seat in the HUD; walking off ends them, and nothing waits for a seat that listens ("The Lamplighter").
- **Any player lights it for everyone.** The candles are in the one shared world; one staff's bolt wakes the hub for all four, on every machine. Nobody needs anyone else's spell, and nobody waits for one.
- **Online:** the candles, the hole and their casts are simulation state, so a client playing the host's frames (net/README.md) sees the chain catch at the same ticks. The dark itself is Feel's, worked out on each machine from the hole's state (below). A machine that joins in the hub mid-chain gets the candles' states in the snapshot and its Feel picks up the dark or the light from the message sent again after a restore.

## The layout of the bare island

The island's shape (`content/rooms/hub/hub.shape.json`, HR2: about 44×28 tiles, its coast, cracks and magic edge) stays. What changes is the ground and what stands on it: **one centre, five places, the Lamplighter by the fire, winding ways of candles between them, and a lot of bare dark ground in between** (mockup c).

| # | Place | Where (room px, the room 1600×1088) | What is there |
|---|---|---|---|
| 1 | **The black hole** | the middle, (800, 548) | The run starter, on the plain dark ground, the floor round it bent by its lens and shards of rock orbiting it. Its standing area is the stone's (96×96), so who counts as on it does not change. A ring of 15 candles round it, at a radius of 76 (64 up and down), 30 to 33 apart, within the kindling's reach of the hole's hurt shape. |
| 2 | **The landing** | north of the hole, its middle at (800, 404), the spawns along its south side at (740, 440), (776, 444), (824, 444) and (860, 440), so every spawn is within 96 units of the hole's area (its top at y 500) and within 64 of the Lamplighter | The Lamplighter in its middle, the four spawns south of it, a loose ring of candles round it. |
| 3 | **The campfire** | west of the landing, (640, 420) | The fire pit (`content/props/fire_pit`, placed **unlit**: the chain lights it by its own rule, so HR4's `starts_in` is not needed), read by its own fire and its ring of candles. |
| 4 | **The training ring** | west, (410, 548) | The three dummies, a ring of candles round them. |
| 5 | **The altar** | east, (1168, 548) | The multiplayer altar, the joiners' spawns beside it, a ring of candles round it. |
| 6 | **The Armory** | south, (800, 808) | RL8's row of four stands, one a starter build, a row of candles in front. RL8 builds the stands and their rules; this plan only gives them their place (if RL8 merges first, HA4 moves them). |
| 7 | **The Lamplighter** | the landing's middle, (800, 404) | The guide, and the chain's first candle ("The Lamplighter"). |
| 8 | **The runes** | about 26, scattered between the ways and toward the coast, each 20 to 40 units from a candle, at least 70 apart, none on a way, a place or the hole's surround | Glowing runes set in the ground ("The runes"). |

**Ways of candles** (mockup c): **organic, winding paths and small clumps, never straight spokes** (the owner, 2026-12-03, as their hub-rework pick: no straight lines). Each way is a smooth curve through a few points with a slow wobble across it, its candles 28 to 40 apart along it with a couple of units of jitter, and now and then a second cluster a little off the way, so it reads as candles set down by hand. The rings round the places are wobbly loops, not circles. In the order the chain takes them: the landing's ring; west past the campfire and on round the training ring, east across the bare ground round the altar, and north to a string along the north coast; from the training ring and the altar inward to the ring round the hole (the only ways in); and from the altar on down to the Armory's row, which a way joins to the hole's ring from the south. About **145 candle props** (one body, one light each), every one within the kindling's reach (44) of one lit before it (a test, HA4). The ways are curves in the shape file, as HR3 planned for the paths, and the candles stand along them, so moving a way moves its candles (HA4).

**Bare:** nothing grows, and the ground is plain dark ("The ground"). There are no lanterns, no beam, no fence and no decor (HR3 to HR5 dropped, below), no rack and no prop yard ("What stands in the hub"). The light comes from the candles, the campfire, the Lamplighter's candle and the hole.

## The ground

The owner (2026-12-03): no grass, and then: "Just dark with some sparse motes." The hub's grass goes, cover and turf both: the cover's fields leave `hub.tscn` (`Cover` and its `Meadow` and `Clear*` fields) and `content/cover/hub_grass/` is deleted (no other room uses it).

- **The ground is plain dark:** one near-black blue-violet (about `#110f1c`, a step above the void's own dark so the island still holds together), a speck of grain in one pixel of a hundred and nothing else: no plates, no flagstones, no clearings, no veins. The turf, its green lip and the green tufts in the island's art are redrawn so by the shape generator (`tools/ground_shape.py`, HR2) as a new ground material, `content/grounds/dark/`; the coast's magic seam, its glow and its motes stay, and are what draws the island's outline.
- **Sparse motes on and over it** (Feel, view only): a new area `MoteSource` over the island's floor (`content/motes/ground_mote/`, a new kind): single-pixel motes in the void's, Ice's, Mana's and Spark's colours at two or three brightnesses, very few (one in about two thousand of the floor's pixels at a time), most lying still and twinkling slowly, some rising a few pixels and fading out by steps. Hidden in the dark; kindled by the dawn's front.
- **How the places read without a floor of their own:** each place is its body (the hole, the altar, the three dummies, the campfire, the Armory's stands, the Lamplighter) inside its own **ring of candles** ("Ways of candles"), and the candles' warm pools are the only warm light on the dark: a ring of light round a thing says "here". The ways of candles between them are the paths.

## The black hole

A new prop, `content/props/black_hole/`, in the stone's place (the stone's folder, `content/props/hub_stone/`, goes with HA3; its tests move to the hole):

- **Role `run_start`** with the stone's area (96×96): lit while every wizard of the hub stands in its area, `run_requested` on the lit hole departs for a run, carrying the whole player (gameplay/flow/README.md, "The hub"). Starting a run is the door rule (DESIGN.md, no-waiting rule 5: shared decisions are made by walking), as it is today. The names stay: `start_stone_changed`, `Flow.is_stone_lit` and the `stone_lit` cue keep theirs (the events list is append-only and a rename reaches far for nothing); only the cue's sound is redrawn.
- **States** (its `PropStates`): `asleep` (the first: dull, cold, the dark's), `unlit` (awake: `element_hit fire` on `asleep` → `unlit`, with its cue) and `lit` (everyone in).
- **One change to HubRules** (HA3): today it asks every `run_start` prop for `lit` or `unlit` whenever its state differs, which would wake an `asleep` hole on the first tick. It learns `ASLEEP` beside `LIT` and `UNLIT`: a prop in `asleep` is asked for `lit` when every wizard is in (so a party in the dark starts a run as fast as ever) and is otherwise left alone; once lit and left, it is asked for `unlit` as the stone is, so a hole that has been used stays awake. It is data-led (a prop with no `asleep` state, the stone, is treated as today), and its tests are HA3's.
- **Its hurt shape:** a circle of radius 40 round the disc (invincible, hittable, not blocking), so a fire spell at the hole and the ring's kindling land on it.
- **Walkable,** not a hole in the grid: the party stands in it. Its look sits on the floor (`ON_FLOOR`), under the bodies.
- **Its look**, drawn from parts by `tools/prop_art.py` (as every prop's): a disc of near-black (about 68 px across) with a stepped edge; the **photon ring** a pixel or two wide round it, dull violet asleep, white-hot and banded in the elements' colours awake, brighter and turning faster lit; **shards of floor** orbiting it (a layer of frames); **motes spiralling in** along three arms in the elements' colours (a `MoteSource` on the look, a new mote kind `hole_infall` that flies inward on a spiral: content/motes, drawing only), sparse and slow asleep, thick awake, thicker lit, and pulled off each wizard standing in it while lit (Feel, from the wizards in its area, view only). Its changes of state play their frames (Smooth).
- **The floor bent round it** (mockups c and d): a canvas shader, `black_hole_lens.gdshader`, on a sprite over the hole's surround, reading the picture under it and turning it round the hole by an amount that grows toward the disc (a swirl), snapped to whole world pixels and darkened toward the disc in bands. View only. It reads the screen texture, which both renderers have; it is listed in `ShaderWarmup`, compiled by `tests/smoke/renderer_shaders.gd` on both, and with **Dynamic lighting off** (or on any machine where it does not compile) a painted swirl round the hole (a layer of the prop's own look) shows instead, so the look degrades, never breaks. (core/README.md, "The shot shaders"; AGENTS.md, two renderers.)
- **Departure:** as the party departs (`run_departure_changed`, `Departure.TICKS`), Feel draws each wizard spiralling in and shrinking toward the disc in whole-pixel steps, before the loading screen. View only; the departure's ticks are unchanged.
- **Light:** a violet light (`light_reach` about 150) awake, stronger lit; none asleep.

## The candles

New props, all data and art (content/props/README.md: one folder each, no code):

- **`content/props/candle/`, `candle_pair/` and `candle_trio/`**: one, two and three candles. One folder a cluster, since a `PropStandIn` picks a prop, not a look; the pair and the trio name the candle's `candle_states.tres` (a `PropStates` may name another prop's) and its staff, so the rules are written once. Invincible, not blocking (bodies walk through: they are small), hittable.
  - States: `unlit` (first) → on `element_hit fire` or `status burn` → `lit`. `lit`: `entered` → cast 1 (the kindling); `refused 1, dry` → stays lit, kindles nothing. `lit` → on `element_hit frost`, `element_hit water` or `status soak` → `out`. `out` → on `element_hit fire` → `lit` (and kindles again).
  - Staff 1, the kindling: **fire · pulse**, wind-up 0.12 s (the fuse), its reach 44 units (the pulse's size through `stats.spell_scale`). **Its pool holds eight kindlings** and never refills (a still prop's pools do not: content/props/README.md), so a candle put out and relit kindles its neighbours again up to eight times and then only burns (the `refused … dry` row): a toy for a long while, never a loop.
  - **It hurts nobody** (`stats.power` 0): a wizard inside a pulse takes no damage, and a burn it puts on one deals none (a burn's damage is its caster's power). **HA2 starts by checking this:** that a power-0 fire pulse still lands on a candle as `element_hit fire`. If it does not, the fallback is the smallest power that lands, with its damage checked to round to 0 on a wizard.
  - Looks: `unlit` a still candle; `lit` the catching frames (ember, small flame, full: `loop_from` 3) then the flame's loop, a warm light (`light_reach` about 46, flicker, Fire's light shade), a few ember motes; `out` a wisp of smoke frames then a still, wet-dark wick.
- **No separate wick:** the chain's first candle is the Lamplighter's ("The Lamplighter"): it smoulders until any hit lights it, then kindles like a candle.

The candles are props with no role (there is no prop yard any more to stand them: "What stands in the hub").

**Cost.** A still prop (no `timer`) is not stepped; a candle costs a body, a hurt shape and, while lit, one light. About 145 lights in one room is more than any room has today, so HA4 measures the hub's frame time with the chain lit (`bench/` under the shared lock, before and after, in its PR) and, if the light grid needs it, merges a cluster's light into its string's (fewer, wider lights) before adding candles: the count is a number of the layout, not of the design.

## The runes

The owner (2026-12-03): "Can we add some 'magic rune' props scattered around and also lighting up."

- **What:** glyphs cut into the dark ground, a stroke or two of a script nobody reads any more, about 12 units across, scattered over the island: never on a grid, never on a way of candles or in a place, each 20 to 40 units from a candle and at least 70 from the next rune, more of them toward the coast (mockup c). Asleep they are a carving a shade lighter than the ground, seen only where a candle's pool falls on them.
- **How they wake:** **by the chain**, as props in the simulation: a rune is woken by a fire hit, so the kindling pulse of the candle beside it (reach 44) wakes it the moment that candle catches, and the runes light up in the wake of the fire as it runs across the island (mockup b, beat 7). A player's fire spell wakes one too. Frost or water puts a lit rune out, and fire wakes it again, like a candle. Each placement is checked to lie within a candle's reach (HA-R's test), so every rune wakes with the chain.
- **Why props, not Feel's decals:** they answer spells (a fire bolt wakes one, frost puts it out) and the chain wakes them on the same tick on every machine, so they are state; and a prop is data and art, no code. A rune is not stepped (no `timer`), not blocking (bodies walk over it), invincible and hittable by spells; it casts nothing (no kindling: the candles carry the chain, the runes only answer it). Cost: a body and a small hurt shape each, about 26.
- **Their colours: the coast's palette**, the elements' colours in bands as the magic seam round the island has them (fire, spark, arc, ice, void), each rune taking the band of the coast nearest it. Why: the runes are the island's own magic, the same as the glowing seam that holds it together, so they read as part of the island, not of the candles; and their cool and bright colours set off the candles' warm light. The colour is the rune's start state: each glyph's folder has a pair of states per colour family (`dark_fire` → `lit_fire`, `dark_ice` → `lit_ice`, ...), and a placement picks its family by **`PropStandIn.starts_in`** (the hub rework's rule 9, planned there and dropped here with the campfire; HA-R builds it for the runes: data only, the state the prop's own, hashed).
- **Six glyphs, six folders:** `content/props/rune_a/` to `rune_f/` (a `PropStandIn` picks a prop, not a look), all naming `rune_a`'s `PropStates`, their art drawn by `tools/prop_art.py` from the glyphs' strokes at 2x.
- **Light-up, Smooth** (docs/STYLE.md): three frames from dark to lit (the strokes in the colour's shadow, then its base, then its light with a white-hot middle and a one-pixel halo in its base), then a slow two-frame shimmer; by whole pixels, no fade (mockup g).
- **Light and motes, within the limits:** a lit rune casts a small light in its colour (`light_reach` 22) and gives off one rising spark mote of its colour every two seconds: about 13 motes a second for all of them, far under the motes' cap (`Feel.PARTICLE_LIMIT`).
- **Refinement (view only):** a lit rune shows a brighter frame while a wizard stands over it (Feel, from the bodies' view rows; no state), so a player walking the island lights them up as they pass.

## Simulation and Feel

| | Simulation (state: tick, hashed, snapshotted, the same on every machine) | Feel (view only) |
|---|---|---|
| Candles and the Lamplighter's candle | their states, the kindling casts and their wind-ups, the pulses' hits | flames, catching frames, light pools, ember and smoke motes, kindling sparks at the front |
| The runes | their states (dark or lit, and their colour family) | their light, their motes, the brighter look under a wizard |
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

- A candle catches in three frames (ember, small flame, full), goes out in three (the flame shrinks, a wisp, the wet wick); the Lamplighter's ember pulses between two shades.
- The hole's photon ring warms through four steps from dull to white-hot; its motes thicken over frames, never appear at once.
- A rune wakes in three frames (its strokes in the colour's shadow, its base, then its light with a white-hot middle and a one-pixel halo), then shimmers between two lit frames; put out, it plays them back.
- The dawn's front is blocks of whole pixels, each block through three light levels; nothing fades.
- The eyes blink in three frames (open, half, shut).
- The light pools are the spell light's bands, as everywhere.

## Sound

New sounds are generated by `tools/` sound recipes into committed `.ogg` files, as every sound is (docs/milestones/sound.md), each a cue in `content/cues/`:

| Cue | When | What |
|---|---|---|
| `rune_wake` | a rune enters a lit state (its state cue) | a soft glassy chime in its colour's own note (fire low to void high), quieter than a candle's catch |
| `hub_dark` | the room starts dark | the hub's ambience replaced by a low, close void hum; the landing thuds as today |
| `eyes_blink` | a staff blinks in the dark (Feel's clock) | a tiny soft tick, quiet, a seat's own pitch |
| `candle_catch` | a candle enters `lit` (its state cue) | a small bright "fwip" with a crackle; Feel raises its pitch a step for each catch heard since the dark began (a pentatonic run, at most four voices a frame, so a fork's catches chime, never pile up) |
| `candle_out` | a candle enters `out` | a short hiss |
| `hole_wake` | the hole enters `unlit` from `asleep` | a deep inhale and "whumm", the void humming up |
| `dawn` | the dawn starts | a rising swell under the front; the hub's music enters on its end (held until the dawn, `hub_music.tres`) |
| `stone_lit` (the name kept) | the hole enters `lit` | redrawn as the hole's pull, rising while everyone is in |

## What stands in the hub

The owner (2026-12-03): "the demo props should not be there." Only the places that do something stay. **Every body the hub stands, once built:**

| Kind | What | Why |
|---|---|---|
| prop | `black_hole` (new, HA3) | the run starter, in the stone's place |
| prop | `hub_altar` | the multiplayer altar (joining) |
| prop | `fire_pit` | the campfire, placed unlit, lit by the chain |
| prop | `candle`, `candle_pair`, `candle_trio` (new, HA2), about 145 placed | the chain and the light |
| prop | `lamplighter` (new, HA-N) | the guide, and the chain's first candle |
| prop | `rune_a` to `rune_f` (new, HA-R), about 26 placed | the glowing runes, six glyphs |
| enemy | `training_dummy`, three | the training ring |
| Armory | RL8's four stands, one a starter build | the run's start (RL8 builds them) |
| decal | none | (the rack's frame and all of HR4's decor dropped) |

**Gone from the hub:** the stone (`hub_stone`, replaced by the hole), the rack and its eleven premade staffs (`Items/` in `hub.tscn`), **the prop yard** (the `prop_yard` zone, `Zones/PropYard`, and so every prop it stood: the crate, the exploding barrel, the burial jar, the cracked and crypt pillars, the dust heap, the arc lodestone, the fountain and its second fire pit), the grass (`Cover`). The props stay in the game (the Vaults and the tests use them); only the hub stops showing them.

## The test staffs and the cheat code (the owner's answer 5 and feedback)

The owner's answer (2026-12-03): "The chest code should give the staffs. They should not be in the hub" ("chest code" is the cheat code), and then: no demo props, not even behind the cheat code. **So:** the premade test staffs (the rack's eleven, `content/items/staffs/`) are no longer in the hub; **the cheat code gives them, with every card, and nothing else.** There is no prop yard. The Armory stays: it is the run's start, not a test place.

- **The code** (`all_cards_requested`, `hud/widgets/cheat_code.gd`, heard by Flow's `_on_all_cards_requested`): while the hub runs, the typer's wizard gets every card (as today) **and every premade staff, into its staff bag** (`Inventory.add`; the hub has no run, so its bags have no limit: `SessionRules.bag_capacity`, items I4). Only the typer's wizard, as today. A staff already held (by id) is not given twice.
- **The prop yard goes:** its zone leaves `hub.tscn`, and with no room using it, Flow's `PropYard` helper (`gameplay/flow/prop_yard.gd`), its zone kind `prop_yard` (`core/base/room_zone.gd`), its tests (`tests/gameplay/flow/test_flow_prop_yard.gd`, `test_prop_yard_places.gd`) and the line in content/props/README.md ("The hub's prop yard") go with it (HA-C). A new prop is seen in its own test and in the Vaults, as it is today.
- **What changes elsewhere:** run-loop.md's line that "the rack's premade staffs stay in the hub" (this PR adds a line there); **docs/DESIGN.md's hub line, rewritten in this PR** at the owner's answer 9 (2026-12-03); the bots' hub errand that takes the rack's Firebolt (`tests/bots/test_bot_hub.gd`, `tests/bots/playtest.gd`, `bench/bots`) takes its build at the Armory once RL8 has merged, and until then the bot enters the code; `test_hub_data.gd`'s rack and yard checks go; `tests/core/test_content_determinism.gd` keeps playing every premade staff and prop (it lays each by a wizard itself, not from the hub).

## The Lamplighter

The owner (2026-12-03): "It needs an NPC, to kinda give a short intro of what the hub is and how to proceed", and then: "I like the lamplighter and its lore! The player could light it up as the first thing which awakens it and kicks off the story."

**Who** (the owner's answer 12): **the Lamplighter**, an old staff the wizard dropped long before anyone else, so long ago it has stopped being sour about it, mostly. A bent, knotted staff with a stub of candle melted onto its crook, small heavy-lidded eyes under grey brows. It set the candles out "for the next one down", and it is a little proud of them. It never fights, never moves from its place on the landing, and never climbs: it has decided the bottom is fine. Canon: STORY.md canon 1 and 7 (staffs dropped down the hole, landing at the bottom), its tone dry (it is helpful the way a tired neighbour is). Others offered: an old relic (the wizard's dropped lantern, which talks), or the voice of the black hole itself.

**Where:** in the middle of the landing, at (800, 404), the four spawns round its south side, so it is the first thing every staff sees in the dark and within its talking reach (64) of every spawn. The candles of the landing stand round it, clear of its body, so its own candle is the one that shows.

**The wick that starts it all** (the owner's answer 12): its candle stub is the chain's first candle. In the dark it **smoulders**: its eyes show dim and half shut and the stub holds a pulsing ember (mockup a), so the players know what to shoot. **Any hit lights it**, of any element or none (the owner's answer 3: a party with no fire is never stuck), and as it catches it wakes, casts the kindling every candle casts (the same `fire · pulse`, power 0, its pool of eight) and starts talking: the chain spreads from it across the island. Nothing waits on it: a party that never shoots it walks to the hole in the dark and starts a run as fast as ever, and it stays asleep and silent. Once lit, a candle put out on it (frost or water) relights with fire like any candle; HubRules tells `guide_woke` only on its first waking a landing, so a relight does not start its intro over.

**How it talks (no one waits, nothing stops):**
- It talks to **each seat on its own**: when a seat's wizard comes within its talking reach (64 units), that seat gets a speech box over the Lamplighter, edged in the seat's colour (mockup f). In one shared view the boxes of several seats stack over it, each at its own line; in a split view each pane shows its own seat's.
- The seat's **A** shows its next line; **walking off** (out of reach) closes it, skipping the rest (B is the builder, so it is not used here). The intro's lines also move on by themselves (4 s a line), so a seat that just stands there is told it all.
- **Where A goes:** the HUD's `accept` already has jobs in an order (`hud/panels/panels.gd`: the lit stone, now the hole, starts the run; an item in reach; an offer lying nowhere; the altar; RL8's stands). The speech box comes **last**: it takes A only while its box is open and none of those wants it, and the Lamplighter stands clear of all of them, so in practice A by the fire is "next line". A test in `tests/hud/` holds the order.
- **Off for automation** (`CommandLine.automated()`, as the dark and the boss intros are) and in tests unless a test turns it on, so bots, benchmarks and hub screenshots never open a box.
- **Nothing pauses, nothing is frozen, no other seat is touched:** the box is the HUD's, per seat, like the builder; the game plays on round it. It holds no state of the game, so it changes nothing for determinism, replays or online play: a client's HUD shows its own seats' boxes from the same view-only messages.
- **Its first words are the intro's first line**, said to every seat in its reach as it wakes; a seat that comes near later gets the intro from the start. A seat that walked off gets it again by coming back and pressing A beside it.
- **Online:** the lines are each machine's HUD, from the same view-only messages (`guide_woke`, `guide_near_changed`), so every machine's seats are told alike.

**When the intro plays** (the owner's answer 13): **in full on every landing**, to each seat in its reach once it is awake: it wakes with each landing's first hit, and each seat that comes near hears the intro from its first line, once a landing (A beside it plays it again). There is no save flag and no short later line. It stays per seat and skippable by walking off, and nobody is frozen.

**Sample lines** (each at most 60 characters, the story validator's speech limit):

- Its waking, the intro's first line, every landing: "Oh. Another one. Welcome to the bottom."
- The intro (five lines, the first said as it wakes): "Oh. Another one. Welcome to the bottom." · "This is the Landing. Everyone the wizard drops ends up here." · "Pick a build at the Armory. South. You can't miss it." · "Then step into the hole. Yes, the hole. It goes down." · "Climb back up if you can. Nobody has. Yet."

**Who owns what:**

| | What | Where |
|---|---|---|
| **Content** | the Lamplighter's body: a prop (an actor with no controller, invincible, blocking, hittable), its states (`smoulder` first → `awake` on **any hit**: `element_hit` rows for plain and every element; `awake`: `entered` → cast 1, the candles' kindling staff, with its `refused … dry` row; `awake` → `out` on frost, water or soak; `out` → `awake` on fire), its looks (smoulder with its ember and half-shut eyes, the waking frames, awake with its candle's flame and a talking loop of brows and eyes, out), its light, its role `guide`; it talks in any state, `out` included (its talking frames have an `out` version) | `content/props/lamplighter/` (art by `tools/prop_art.py`) |
| **Content** | its lines: the intro | `content/story/lamplighter.tres` (a `GuideLines`), named by the prop's `lines` field |
| **Engine** | `GuideLines` (`core/base/guide_lines.gd`: `intro`, its lines of at most 60 characters; `problems()`), checked by the story validator (`StoryValidator.check_speech` on each list, as a boss's intro lines are); `PropBase.ROLE_GUIDE` and an exported `PropBase.lines: GuideLines` (the `.tres` above; `problems()` asks for lines on a guide); docs/STORY.md's "Not fixed yet" gains the Lamplighter as canon and its tone (HA-N) | `core/base/`, `core/story/story_validator.gd` |
| **Engine** | who is near a guide: `HubRules` counts each seat's wizard in the guide's talking reach as it counts the altar's (`area_size` of the prop), and tells `guide_near_changed(seats: int)` (a bit a seat; view only, sent again after a restore) and `guide_woke()` as its state changes; nothing in the game hears either | `gameplay/flow/hub_rules.gd`, `core/events/events.gd` |
| **Engine** | the speech box: one per seat, over the speaker, the seat's colour on its edge, A for the next line, closed when the seat walks off, timed lines on the HUD's clock | `hud/panels/speech_box.gd` (new), `hud/panels/panels.gd` |
| **Feel** | its eyes over the dark (HA5's `hub_dark.gd`), its talking frames while any box is open on it, a soft mumbling blip a line (`guide_talk`, pitched low) | `gameplay/feel/hub_dark.gd`, content/cues/ |

Speech is new to the game (the boss intro's lines are the only other speech, and they stop the game: no-waiting rule 7); this box is the first speech that stops nothing, and is made general: any prop with role `guide` and lines talks, in any room, so a later biome's NPC is content only.

## How it fits the run loop

- **RL8, the Armory:** its stands stand at the Armory's place (row 6); picks work in the dark; a seat with no pick takes the default, as planned. RL8's "a new run under 3 s" gains a run started from an `asleep` hole with nothing lit (HA3; above).
- **RL9, the run's end:** the summary panel shows over each player's view in the hub as planned; it does not hide the dark (the panel is HUD, the dark is the world) and stops nothing.
- **The intro** (`gameplay/flow/intro.gd`): its last shot lands on the Landing in the dark; the game's first start ends on beat 2 (HA8).
- **The hub's cheat code** gives the premade test staffs as well as every card, and nothing else (the owner's answer 5 and feedback, above); the bag works as today. RL8's "nothing from the rack or the hub's bag reaches a run" holds for the code's staffs: a run starts with the starter build only.

## Later growth (M5, not designed here)

The bare island leaves room where meta progression can make it flourish: the dark ground between the ways, the north coast's empty ground, the islets (which could be reached and built on), more candle strings and lanterns lighting new places, grass and flowers spreading as the hub grows, and the void filling with more and brighter motes. Nothing in this plan fixes how.

## The hub rework's last steps

hub-rework.md's HR3 (the plaza and the paths), HR4 (the places and decor, `PropStandIn.starts_in`) and HR5 (the islets, the stars, the seats' crystals, the story) are not built. This plan takes their place:

- **Kept:** HR3's ground materials and curves in the shape file (here for the ways of candles), HR5's bobbing islets and far stars (a `Parallax2D`, drawing only: in HA6, hidden in the dark), HR5's seats' crystals on the altar (in HA6), the places' order round a centre.
- **Dropped:** the ringed plaza and its lanterns (the hole replaces it), the beam from above and its `falling_dust` on the landing (the dark has no beam: the owner's answer 4), the junk yard's fence, the logs, the decor beyond the rack's frame, and `starts_in` for the campfire (it is lit by the chain; `starts_in` comes back in HA-R, for the runes' colours).
- hub-rework.md's status line says so (this PR adds the line, as planned and awaiting the owner's approval; it is made final with the answers).

## Steps

One PR each, for one fresh session. "After" is what a step waits on.

| Step | What | Main files | After |
|---|---|---|---|
| HA1 | **This plan** (this PR, with a line on the hub rework's status and the ROADMAP's entry); then the owner's answers | docs/milestones/hub-awakening.md, docs/milestones/hub-rework.md, docs/ROADMAP.md | the owner |
| HA2 | **The candles:** the three prop folders, their states, the kindling staff (power 0, checked first), their looks drawn by `tools/prop_art.py`, the `candle_catch` and `candle_out` cues and sounds | content/props/candle/, candle_pair/, candle_trio/, tools/prop_art.py (+ its test data), tools/ sound recipes, audio/, content/cues/ | HA1 |
| HA3 | **The black hole:** the prop and its states, its looks and `hole_infall` motes, the lens shader with its warm-up and fallback, the `hole_wake` cue and the `stone_lit` cue's new sound, HubRules' `asleep`; it replaces the stone in `hub.tscn` (the stone's folder deleted, everything that names it moved to the hole) | content/props/black_hole/, content/props/hub_stone/ (deleted), content/motes/hole_infall/, gameplay/flow/hub_rules.gd, gameplay/feel/ (a new `hole_lens.gd`, the departure's spiral), core/projectiles/shader_warmup.gd (one line), content/rooms/hub/hub.tscn (the stone's node), tools/room_art.py and tools/test_room_art.py (the stone's art out), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/test_flow_hub.gd, tests/bots/playtest.gd, tests/screenshots/shot_hub.gd | HA1 (may run beside HA2) |
| HA4 | **The bare layout:** the places moved, **the new ground** (plain dark, a new ground material, the turf and its lip redrawn) and its sparse motes (an area `MoteSource`, the `ground_mote` kind), **the grass gone** (`Cover` out of `hub.tscn`, `content/cover/hub_grass/` deleted), the candle strings placed (their ways as curves in the shape file), the fire pit placed unlit, the Lamplighter's place in the landing's middle (a marker, swapped for its stand-in by HA-N; until then the chain starts from the candle nearest it in tests), the Armory's place; the hub's frame time measured with the chain lit | content/rooms/hub/ (`hub.tscn`, `hub.shape.json`, `hub_ground.tscn` and its art), content/grounds/dark/, content/motes/ground_mote/, content/cover/hub_grass/ (deleted), tools/ground_shape.py and tools/test_ground_shape.py (the dark material), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/ (a new `test_hub_chain.gd`) | HA2, HA3, HA-C |
| HA-N | **The Lamplighter and speech:** `GuideLines` and its validation, `PropBase.ROLE_GUIDE`, HubRules' `guide_near_changed` and `guide_woke`, the HUD's speech box per seat, the Lamplighter's prop and lines, its talking frames and blip, the chain test from it | core/base/guide_lines.gd (new), core/base/prop_base.gd, core/story/story_validator.gd, core/events/events.gd (append), gameplay/flow/hub_rules.gd, hud/panels/speech_box.gd (new), hud/panels/panels.gd, content/props/lamplighter/ (new), content/story/lamplighter.tres (new), tools/prop_art.py, content/cues/ | HA2 (the candles' kindling staff), HA4 (its place: it swaps the marker for the prop) |
| HA-R | **The runes:** the six glyph folders and their states by colour family, their looks and light and motes, `PropStandIn.starts_in` (the hub rework's rule 9), about 26 placed in `hub.tscn`, the brighter look under a wizard (Feel), the `rune_wake` cue | content/props/rune_a/ to rune_f/ (new), tools/prop_art.py, tools/prop_stand_in.gd, core/base/room_placement.gd, core/base/room_places.gd, gameplay/flow/room_contents.gd, gameplay/actor/prop_body.gd, content/rooms/hub/hub.tscn, gameplay/feel/ (the brighter look), content/cues/, tools/ sound recipes, audio/ | HA2, HA4, HA-N (both place nodes in `hub.tscn`) |
| HA5 | **The dark and the dawn:** `hub_dark_shown` from HubRules, Feel's `hub_dark.gd` (the dark, the carried lights out, the eyes over the dark, the Lamplighter's too, the hidden edge and void, the dawn's front), off for automation | core/events/events.gd (append), gameplay/flow/hub_rules.gd (the message), gameplay/flow/README.md, gameplay/feel/hub_dark.gd, gameplay/feel/feel.gd (one line), gameplay/feel/body_looks.gd (the eyes' layer), gameplay/feel/carried_lights.gd | HA4, HA-N (the dark needs its chain's start) |
| HA6 | **The moteful void:** the far stars (`Parallax2D`, replacing the opaque `Void` sprite), the void's drifting motes in banded colours round the island (an area `MoteSource` over the void, a new mote kind `void_drift`), the islets, the seats' crystals; all hidden in the dark and kindled by the dawn | content/rooms/hub/ (`hub.tscn`, decor), content/motes/void_drift/, gameplay/feel/hub_dark.gd (switching them), gameplay/feel/altar_code.gd (crystals) | HA5 |
| HA7 | **Sound and the first spell:** the `hub_dark`, `eyes_blink` and `dawn` cues, the chain's rising pitch, the music held until the dawn | gameplay/feel/feel_cues.gd (the catch's pitch step), gameplay/feel/hub_dark.gd (the music's hold), content/cues/, tools/ sound recipes, audio/, content/rooms/hub/hub_ambience.tres, hub_music.tres | HA5 |
| HA-C | **The cheat code's staffs, no prop yard:** the code gives every premade staff too; the rack's staffs and the prop yard's zone out of `hub.tscn`, the yard's helper, zone kind and tests deleted; the bots' hub errand off the rack | content/rooms/hub/hub.tscn (`Items/`, `Zones/PropYard`), tests/content/rooms/test_hub_data.gd, gameplay/flow/flow.gd (`_on_all_cards_requested`, the yard's call), gameplay/flow/prop_yard.gd (deleted), core/base/room_zone.gd, content/props/README.md, gameplay/flow/README.md, tests/gameplay/flow/test_flow_prop_yard.gd and test_prop_yard_places.gd (deleted), tests/content/rooms/test_room_places.gd, hud/widgets/cheat_code.gd (its doc), tests/gameplay/flow/, tests/bots/test_bot_hub.gd, tests/bots/playtest.gd, bench/bots/ | HA1 |
| HA8 | **The story and the intro:** canon 4's and 7's lines, the intro's last shot landing in the dark, content/rooms/README.md's hub paragraph; then **the owner's playtest** on `/preview/` and its fixes | docs/STORY.md, gameplay/flow/intro.gd, content/rooms/README.md | HA6, HA7 |

HA2 and HA3 may run side by side (no shared file but the cues' folder, where each adds files). HA-N comes after HA4 and before HA5, so the dark is never on without the Lamplighter to light it; HA6 and HA7 may run side by side (each touches `hub_dark.gd`; the later to merge takes both), and HA-C beside HA2 and HA3. Each step updates the docs it touches (content/props/README.md's worked props, content/motes/README.md, gameplay/feel/README.md's parts, gameplay/flow/README.md's events).

## Tests

- **HA2:** `test_candle.gd` in its folder: unlit → lit on fire and on burn; first, a power-0 fire pulse lands on a candle as `element_hit fire`; a string of five candles 36 units apart catches in order, each 0.12 s after the one before (to the tick); frost and water put a lit candle out and fire relights it, kindling again, for eight cycles, and a ninth relight burns without kindling (`refused … dry`); a wizard inside a kindling pulse takes no damage, and any burn deals none; the pair and the trio follow the candle's states; `test_prop_data.gd` (pools); `tools/test_prop_art.py`.
- **HA3:** `test_black_hole.gd`: fire wakes it from `asleep`; HubRules lights it with every wizard in its area, from `asleep` and from `unlit`, and `run_requested` on it departs at 1, 2 and 4 players; a wizard outside does not count; an asleep hole that nobody fills stays asleep, and one lit and left goes to `unlit`; the stone's behaviour unchanged for a `run_start` prop with no `asleep` state; RL8's and RL9's new run under 3 s, started from an `asleep` hole with nothing lit; `test_hub_data.gd`'s area and clearance checks moved from the stone; the lens shader in `ShaderWarmup` (its test fails otherwise) and in `renderer_shaders.gd` on both renderers; a screenshot of each state.
- **HA4:** `test_hub_chain.gd`: every candle is reached from the Lamplighter's place (its marker until HA-N) through kindling reach (worked out from the placements, so moving a candle in the editor is checked); fire at the candle nearest the marker lights every candle within 4 s of game time; the hole is reached by at least two ways (with any one candle put out first, the hole still wakes); the chain played twice gives the same hash, and a snapshot taken mid-chain finishes the same (`test_snapshot.gd`'s helpers); every spawn within 96 units of the hole's area and within 64 of the Lamplighter; `test_hub_data.gd`'s clearances for the new places; `test_room_cover.gd` (the hub has no cover); `tools/test_ground_shape.py` (the dark material written the same each time); the ground's motes never off the island's floor;; no prop of the yard and no rack staff stands in the hub; the hub's frame time with the chain lit, before and after, in the PR; **the warm pools**: a screenshot at full light in which each candle's pool shows on the dark ground (the candle's `light_reach` and strength tuned for it).
- **HA-C:** the code gives the typer's wizard every card and every premade staff, once each, and no other wizard; nothing in a run; no prop yard anywhere (no room names the zone kind: `test_room_places.gd`); the bots' hub test starts a run with a build not taken from a rack.
- **HA-N:** a plain bolt at the Lamplighter lights the whole chain and wakes the hole about 2.2 s in (`test_hub_chain.gd`); `test_guide_lines.gd` (every intro line within 60 characters, at least one; the Lamplighter's lines through the story validator); `test_lamplighter.gd` in its folder (smoulder → awake on a plain hit and on each element, its kindling cast, out on frost, awake again on fire with no intro over; a party that never hits it starts a run from the hole as fast as ever); HubRules: `guide_near_changed` for 1 to 4 seats coming and going, sent again after a restore, nothing in the game's hash changed by talking (`test_determinism.gd`); `tests/hud/test_speech_box.gd`: a box per seat, A steps only its own seat's lines, walking off closes it, lines move on by themselves, the full intro on every landing to each seat once (A beside it plays it again), nothing said before it wakes, `accept`'s order (the hole, an item, an offer, the altar and the stands before the box), off under automation, no pause and no input taken from other seats; the Lamplighter talks while `out`; screenshots: the Lamplighter asleep in the dark, waking, talking to one seat and to two at once (`shot_hub_awakening.gd`).
- **HA-R:** `test_rune_a.gd` (each colour family: dark → lit on fire, out on frost and water, lit again on fire; no cast); every glyph folder names `rune_a`'s states; `test_room_places.gd` (`starts_in` read, and a state its prop lacks named in `problems()`); `tests/gameplay/actor/test_prop_look.gd` (a body made in a start state shows that state's look, with no cue); `test_hub_chain.gd`: every rune within 44 of a candle, at least 70 from the next, none on a way or a place, and the chain wakes every rune; the motes' count under the cap with every rune lit; `test_sim_rules.gd` names nothing new for the brighter look; `test_content_determinism.gd` plays the runes; screenshots: a rune's frames, the island lit.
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
- DESIGN.md's hub line is rewritten in this PR at the owner's answer 9 (2026-12-03): the premade staffs behind the cheat code, no rack. The Lamplighter's speech stops nothing, so no-waiting rule 7 (a boss's intro, the one speech that stops the game) is untouched.

## The owner's answers (2026-12-03)

1. How dark: **(a) pitch black,** only the eyes and the ember (since answer 12, the Lamplighter's).
2. The first spell: **(b) keep the plain bolt.** The wick takes any hit; the hub's RT staff is not changed (HA7 no longer touches the start cards).
3. The wick: **(a) any hit** (since answer 12, the Lamplighter's candle is the wick).
4. The beam from above: **(a) none.**
5. The prop yard: "The chest code should give the staffs. They should not be in the hub." Read as written in "The test staffs and the cheat code": no rack of test staffs in the hub, the cheat code gives them, and the prop yard stands only while the code is on (step HA-C). The Armory stays. (Then changed by the feedback, 10: no prop yard at all.)
6. The hole's lens: **(a) a shader,** with the painted swirl as its fallback.
7. The chain's speed: **(a) 0.12 s a hop,** about 3.5 s in all.
8. Added by the owner: **the candle strings are organic, winding paths with small clumps, not straight spokes** ("The layout"; mockups b, c and e redrawn, with no rack).
9. DESIGN.md's hub line: **(a) rewritten** as proposed (the owner chose it directly, 2026-12-03); done in this PR.
10. The feedback (2026-12-03): "I don't think it looks like I have envisioned. First of all, it should not have grass anymore. And the demo props should not be there. It needs an NPC, to kinda give a short intro of what the hub is and how to proceed." Done as "The ground", "What stands in the hub" and "The Lamplighter", and then asked as questions 11 to 14, answered below.

11. The ground: **none of the three.** "Just dark with some sparse motes": plain dark ground, sparse motes on and over it, the places told by their candles and bodies ("The ground").
12. The NPC: **the Lamplighter.** "I like the lamplighter and its lore! The player could light it up as the first thing which awakens it and kicks off the story": its candle is the wick ("The Lamplighter"); the separate wick prop is gone.
13. The intro: **in full on every landing** (not the plan's pick), per seat and skippable by walking off; no save flag, no short later line.
14. After the dawn: **full light** (ambient 1.0).
15. On the fourth version: **"Can we add some 'magic rune' props scattered around and also lighting up."** Done as "The runes": props woken by the chain's kindling, in the coast's colours, Smooth in three frames, step HA-R.
16. On the fourth version: **keep warm pools.** Under full light each candle still casts a small warm pool on the dark ground, so the trails glow after the dawn and don't read as dots: Feel's spell light adds a light's colour on top of a lit floor (it does not only lift the dark; atmosphere.md: "light adds as before"), and the candle's light is tuned so its pool reads (HA4's screenshot).

## Open questions for the owner

None.

## The questions (answered above)

(The options as they were asked; the answers above are what holds.)

1. **How dark is the dark?** (a) Pitch black: only the eyes and the wick's one ember; the island, the edge and the void unseen until the dawn (the plan's pick, mockup a). (b) Nearly black, the coast's magic seam faintly showing, so the island's outline is there from the start. (c) The black hole faintly visible too (its dull ring), so a new player sees where runs start before lighting anything.
2. **The first spell:** (a) the hub's RT staff becomes a firebolt (bolt with fire) for every hub start, so the first cast is the owner's firebolt (the plan's pick). (b) Keep the plain bolt; the wick catches from any hit, so it works anyway, and fire is shown by the chain. (c) Give the staff a one-off "spark" cast for the dark only.
3. **What lights the wick:** (a) any hit, of any element or none, so a seat with no fire is never stuck (the plan's pick). (b) Only fire, as every other candle: purer, but a party whose hub staffs hold no fire stays dark (still able to start a run).
4. **The beam from above** (the hub rework's light falling on the landing: "home is up"): (a) none; the light is the candles' and the hole's (the plan's pick: a beam would light the dark). (b) A faint beam that appears at the dawn. (c) Keep it from the start, as the one thing lit in the dark besides the eyes.
5. **The prop yard** (every prop with no role, a test and showcase place): (a) a small clearing at the island's south-west, out of the way (the plan's pick). (b) Stood only while the hub's cheat code is on, so the bare hub has none. (c) Where it is today.
6. **The black hole's lens** (the floor bent round it): (a) a canvas shader, with the painted swirl as its fallback when Dynamic lighting is off (the plan's pick, mockups c and d). (b) Painted art only, no shader: cheaper, but the floor round it does not move.
7. **How long the chain runs:** (a) about 2.1 s to the hole's waking and 3.4 s to the last candle (0.12 s a hop; the plan's pick). (b) Faster, about 1 s to the hole and 1.7 s in all (0.06 s a hop), so a returning party barely sees the dark. (c) Slower, about 5 s in all (0.18 s a hop), for more show on the game's first start.
11. **The ground** (mockups `ground_option_A.png`, `ground_option_B.png`, `ground_option_C.png`): (a) dark rock with veins of void glowing faintly in its cracks once lit, flagstone rounds for the places (the plan's pick: the island reads as a piece of the void, and the cold violet sets off the warm candles; drawn in mockups a to f). (b) Grey ash with old flagstones breaking through: warmer, burnt, a place where fires have been. (c) Cracked obsidian, black glass with pale glints at its edges: the darkest, the candles' light catching on it.
12. **Who gives the intro** (an NPC who tells each player what the hub is and where to go; the choice changes what the body is: a staff, a post, or no body at all): (a) the Lamplighter, an old dropped staff with a candle stub on its head who set the candles out and sits by the fire (the plan's pick, mockup f). (b) A relic that talks: the wizard's old lantern, dropped down the hole, hanging on a post by the landing. (c) The black hole itself, a voice from the middle of the island, its lines rising from the disc.
13. **When the NPC's intro plays:** (a) in full until a seat on this machine has heard it to the end, then one short line a landing to each seat that comes near, and A on that line plays it all again (the plan's pick). (b) In full on every landing, to each seat that comes near (walking off skips it). (c) Only on the game's first start, then never again unless a player asks (presses A beside it).
14. **How lit the hub is once the candles have lit it** ("the dawn": the moment the black hole wakes and the light spreads): (a) a dim, cool light everywhere (the room's ambient light at 0.62, tinted blue), so on the dark rock the candles stay the light and their pools show (the plan's pick, mockups c to f). (b) Full light (ambient 1.0, as the owner chose for the hub rework on 2026-11-16): every corner clear, the candles only decoration.

(Question 8, on DESIGN.md's hub line, is answer 9; answers 8 and 10 were the owner's own words.)
