# Hub awakening: a dark island woken by three hits

**Status (2026-12-03): planned; reworked an eighth time on the owner's words on the seventh version: "The runes are too big. The island is built from small runes. They light up when a player walks over them (after the hub has awakened). I think we need a better mockup. The graphics are not very good atm" (answer 20): the island's ground is now **a field of tiny runes**, the rings wake them, and after the awakening **they light under a walking wizard and fade behind it**, and **under spells: shots trail, blasts ripple** (answer 21); the mockups are **rendered in the game itself** ("Mockups"). The seventh version had made the NPC the Runekeeper and the run starter a great rune circle. Nothing is open; awaiting the owner's approval to build.** Phase HA.

> "After falling into the hole, the staff wakes up in a completely dark room. Only its eyes can be seen. The player can then cast a firebolt, which ignites small candle props located all over (spreading) that then light up the whole hub. This should give a wow effect and showcase some of the games mechanics.
> The hub needs to be more "empty" in the beginning. Meta upgrades will fill it up and make it flourish.
> I have a vision of the hub being sort of a dark island floating in the moteful void. Maybe there is a cool rune circle like thing at the center (the new run starter).
> It is the first place a player experiences, so it should give a wow effect! You can change whatever needs changing! Let's try and design it."

The owner's answers before planning (2026-12-03): **the dark awakening plays on every return to the hub** (the game's first start and every landing after a run; it may change once meta progression builds the hub up); **meta progression is out of scope** beyond the look (no currency, upgrades or growth stages: that is M5; one short section below says where growth could go); **"empty" means bare, not fewer functions:** the rune circle run starter (replacing the teleporter stone), the Armory of starter builds (run-loop.md, RL8), the training dummies, the campfire and the altar are all there from day one (the staff rack too, until the owner's answer 5 took the premade test staffs out of the hub: the cheat code gives them now); **this is a plan with mockups;** building starts once the owner approves. The owner's later answers and words are at the end ("The owner's answers").

The steps are **HA1 to HA8**, **HA-C** (the cheat code's staffs, no prop yard), **HA-N** (speech) and **HA-R** (the runes), one PR each with its tests ("Steps"). It builds on the hub rework (docs/milestones/hub-rework.md: the island from a shape, the magic edge, holes, all built) and **takes the place of that plan's unbuilt HR3 to HR5** (the plaza, lanterns, beam, junk-yard fence and decor, "The hub rework's last steps" below), so the hub is finished once, bare, instead of first being filled and then emptied.

## The owner's words on the fifth version, as read

The owner (2026-12-03, on the fifth version): "Try without candles. The runes can then turn on in like a pulse/ripple across the room. Like a pulse going out from the initial 'magic awakening' hit. And then when hit again, it pulses more, and after three hits it 'explosively pulses' and lights the hub." **Read as:**

- **No candles at all:** the candle props, their chain, the ways of candles and their warm pools are gone.
- **One awakening target** in the dark: the old staff in the middle of the landing (the Runekeeper, the owner's answer 18), the thing the first hit lands on. It no longer lights candles; it wakes the runes.
- **Hit 1:** a ripple goes out from it as a ring, a short way; the runes flare as the ring passes them, then sink to a dim glow.
- **Hit 2:** a stronger ripple that reaches further; more runes flare, and those it reached stay brighter (half lit).
- **Hit 3:** an explosive pulse, a big ring across the whole island; every rune lights, and the island and the void are revealed behind the ring at full light; the great rune circle at the centre (the run starter, the biggest rune of all) lights into a portal of light as the ring reaches it (the owner's answer 19); the campfire catches as it passes; the NPC's intro begins.
- Any player's hit counts, so three players can make the three hits; hits too close together count once.

## What is rough today

Seen on main (2026-12-03; `tests/screenshots/shot_hub.gd`, and the island's art in `art/grounds/hub/`):

1. **No arrival.** A run's end or the game's start drops the party on a fully lit island at once. Nothing happens on landing, and the first thing a new player does is read a hint.
2. **It is all meadow.** The island (built in HR2) is one sheet of dark turf and grass from coast to coast; nothing tells the places apart or says where to go.
3. **The run's start is a stone.** The teleporter stone sits in the middle, plain, and lights up only once everyone is on it. It does not look like a way down into anything.
4. **The void is a backdrop.** The magic edge glows, but past it is a flat dark; nothing says the island floats in anything.
5. **It shows none of the game.** Spells, props that react, light: the hub uses none of them on arrival.

## The idea

**The Landing is dark when a staff lands, and the island sleeps until it is struck awake.** A staff falls down the shaft, hits the ground in the pitch dark, and all that shows is its two eyes and, in the middle of the landing, a second pair, older and half shut, under a single faint rune glowing on its crook: **the Runekeeper**, an old staff carved all over with the island's runes, asleep. The staff casts; the bolt lights the floor as it flies and hits the Runekeeper. The rune on its crook flares, it grunts ("Mm? ...Again."), and **a ring of light ripples out of it through the ground**: runes cut into the dark flare as the ring passes, then sink to a dim glow. A second hit sends a stronger ring further, and the runes it reaches stay half lit. The third hit **pulses explosively**: a great ring of light and motes rolls out across the whole island, every rune blazes, the rune circle in the middle wakes as the ring reaches it, the campfire catches, and behind the ring the dark lifts to full light, the coast's magic seam glowing and, past it, **the moteful void**. Then the Runekeeper, properly awake, tells the new staff where it is.

Then the hub is: **an island of dark ground carved all over with tiny runes** ("The rune field"), in the coast's colours, gathered into patterns round each place; at rest a fine carving with a rare twinkle and the places' patterns glowing dim, and **lighting up under each walking wizard**, a short glowing wake behind it; each place told by its pattern and its own body (the rune circle, the altar, the dummies, the campfire, the Armory's stands, the Runekeeper); and the great rune circle in the middle, the run starter, which takes the party down into the Vaults.

It shows the game on arrival: casting, a body that answers hits, a spell that grows (three pulses, each bigger, the last a burst), light and motes in the dark, and co-op without waiting (anyone's hit counts). The pulses are a prop's own casts, played by the simulation.

**Story** (docs/STORY.md, "Not fixed yet": the shape of the hub; canon 4 and 7): the shaft ends on the Landing; an old staff sits in its middle and wakes the island for every staff that drops; and in the island's middle is **the great rune circle**, the biggest rune on the island, which opens, once woken, down into the Vaults. HA8 writes the canon line.

## Mockups

**Rendered in the game** (Godot 4.7.2, the Compatibility renderer the web uses, headless on a virtual display as `tests/screenshots` does): the real hub, its island, coast, rim motes, void, the real wizards and their faces, the HUD's theme and Feel's own spell light at a near-black ambient for the dark. The plan's new pieces are drawn into it by a throwaway prototype, never in a PR (on the shots branch, `prototype/`): the rune field (the dark ground with about 14,000 tiny carved runes and their mask, lit by a prototype of the field's shader), the Runekeeper, the great rune circle and the rings, all drawn as pixel art to docs/STYLE.md's palette at 2x detail. The prototype ran the Compatibility renderer only; the same look on the Mobile renderer is HA-R's to show (its tests). On branch `shots/hub-awakening` (not for merging), 1280×720, a player's view unless said:

| | File | What |
|---|---|---|
| a | `shots/awakening_a_dark.png` | The dark: two staffs just landed, only their eyes; between them the Runekeeper's dim half-shut eyes and the faint rune on its crook. |
| b | `shots/awakening_b_hit1.png` | Hit 1: the first ring a short way out from the Runekeeper, the tiny runes it has passed waking dim in the coast's colours, those at its front flaring; its line "Mm? ...Again." in its speech box. |
| e | `shots/awakening_e_pulse.png` | Hit 3 mid-pulse: the explosive ring rolling out, full light behind its front (a stand-in for Feel's reveal), the runes just behind it flaring and settling, the circle lit into a portal; ahead of it the dark, with ring 2's dim runes. |
| c | `shots/awakening_c_lit.png` | The hub lit, at a player's view: the field at rest (a fine carving, a rare twinkle), the places' patterns glowing dim, the great rune circle a portal, the Runekeeper on the landing. |
| g | `shots/awakening_g_trails.png` | The field close up (2x zoom): two wizards walking, the runes under and just behind each lit in their own colours, white under the feet, fading in steps behind. |
| d | `shots/awakening_d_rune_circle.png` | The great rune circle with four staffs in it, lit: its outer ring of six glyphs, its disc of light, its column. |
| f | `shots/awakening_f_runekeeper.png` | The Runekeeper's intro: its speech box (the HUD's theme, edged in P1's colour, "A next", "walk off: skip") over it; four staffs round it. |
| h | `shots/awakening_h_spells.png`, `awakening_h_spells_close.png` (2x) | Spells in the field: a real fire bolt cast by a wizard, the runes behind it lit in fire's colours, and a fire blast's ripple ring going out through the runes round it (answer 21). |
| overview | `shots/awakening_overview.png` | The whole island from above, lit: the field as a fine texture, the places' patterns as rings, the coast. |

Stand-ins in the pictures: the speech box and the reveal's front are drawn by the prototype, not by the code the plan builds; the Armory's stands (RL8) and the campfire (no fire pit is placed in the hub yet) are not in them; the rack's staffs and the prop yard are hidden, as the plan removes them.

## The sequence, beat by beat

All times at 60 frames a second; "tick" is the simulation's (core/sim/README.md).

| Beat | What happens | Sim or Feel | How long |
|---|---|---|---|
| 1. The fall | The loading screen ends; the staffs fall in (the existing landing: the room starts, the wizards stand at their spawns). A thud, dust motes at each spawn, unseen in the dark but heard. | Feel (sound, motes) | as today |
| 2. Only the eyes | Total dark: the room's light is nearly none (Feel's dark, below), the void's motes, the ground's motes, the rim's seam and glow, the islets and the stars are hidden, the wizards' carried lights are out, the runes are carvings no one can see. **Each staff's eyes show**, drawn over the dark, with a catchlight pixel in its seat's colour so four players tell themselves apart. In the landing's middle, a third pair, dim and half shut: the Runekeeper, asleep. The eyes blink (Feel's clock) and, for their first second, glance toward the Runekeeper's rune. | Feel | until someone hits the Runekeeper |
| 3. The rune on its crook | The rune on the Runekeeper's crook pulses faintly (a few pixels): the only light besides the eyes. It is the hint; a staff's eyes looking at it is the second. No text. | Sim (its state); Feel (its look) | |
| 4. The first spell | Any staff casts: the hub's plain bolt on RT does it, unchanged (the owner's answer 2). The bolt's own glow lights the floor as it flies. | Sim (the cast); Feel (the light) | |
| 5. Hit 1 | The bolt hits the Runekeeper: **any hit counts** (any element or none). The rune on its crook lights (three frames), the runes carved down its shaft glint, its eyes half open, and it **casts the first pulse**: a ring that goes out from it to **120 units** in 0.5 s. The runes flare as the ring passes them (three frames up, a beat held, three frames down) and settle to a **dim** glow. A soft low thrum. It says "Mm? ...Again." to each seat in its reach. | Sim (its state, the pulse); Feel (the ring, the runes, the sound); HUD (the line) | 0.5 s ring |
| 6. Hit 2 | A hit after its cooldown (it ignores hits for 0.7 s after hit 1): the **second pulse**, stronger, to **320 units** in 0.8 s, its ring two pixels thick and throwing a few motes. The runes it passes flare and settle **half lit** (those ring 1 left dim go up a step; new ones come up to half). A deeper thrum with a chime. Its line: "Harder. The runes are stiff down here." | as beat 5 | 0.8 s ring |
| 7. Hit 3 | The **explosive pulse**: a thick bright ring with a white-hot edge rolls out across **the whole island** (to its farthest coast, about 900 units) in 1.2 s, **throwing a burst of motes** in the coast's colours off its front. Every rune it passes blazes and stays **lit**. **The dark lifts behind the ring** (the reveal rides its front, in whole-pixel blocks): full light (ambient 1.0, the owner's answer 14), the ground's motes, the rim's seam and glow, the islets, the stars and the void's motes kindle as it passes. The **great rune circle lights into a portal of light as the ring reaches it** (the third pulse's void ring hits it, a moment after the hit; its runes light in a sweep, its disc fills with turning light), the **campfire catches** as its fire ring passes. A big whoomph and a rising chord; the hub's music comes in as the ring reaches the coast. | Sim (the pulses, the circle's and the campfire's states); Feel (the ring, the reveal, the burst, the sound) | 1.2 s ring |
| 8. The intro | The Runekeeper, awake, starts its intro to each seat in its reach ("Oh. Another one. Welcome to the bottom."; "The Runekeeper"). | HUD | per seat |
| 9. The hub | Everything works as it does today. The runes stay lit; the Runekeeper stays awake until the next landing. | Sim | |

**Why the intro waits for hit 3,** with a short line at hits 1 and 2: the first hit needs an answer at once, and "Again." tells the player what to do next; the intro speaks of the Armory and the circle, which can only be pointed at once the island is lit. **Why the runes sink to dim, not dark, after hit 1:** dark would read as nothing having happened; a dim glow marks what woke and how far the next ring has to go, and gives the eyes a little light to see the island's shape by.

**What counts as a hit:** any hit on the Runekeeper, of any element or none, from anyone. After a hit counts, nothing counts until its ring has run its course (0.7 s after hit 1, 1.0 s after hit 2: "The awakening"), so one spell that hits several times (a multicast, a beam, a pierce) or three players hitting in the same moment makes one pulse, not three. **A party that never hits it** walks to the circle in the dark and starts a run as fast as ever.

## Nothing waits for the dark

The dark is a look, never a gate (DESIGN.md pillar 2, the no-waiting rules):

- **Nothing is locked in the dark.** Walking, casting, the builder, the cheat code, the Armory, the altar, joining, leaving and **the rune circle all work from the first tick,** lit or not. The circle asleep starts a run exactly as the circle awake does (HubRules asks a `run_start` prop for `lit` from any state, and leaves an `asleep` one alone otherwise; "The great rune circle").
- **Death to a new run stays under 3 seconds** (DESIGN.md, "Short loops"; run-loop.md RL8 and RL9 test it). The awakening adds no tick to it: no input is held, no hold or intro stops the game, nothing is waited for, and **every spawn is at most 96 units from the edge of the circle's area** (about 1 s at a wizard's 90 px a second). HA3 adds a run started from an `asleep` circle, nothing hit, to RL8's and RL9's under-3-s tests; HA4's test of every spawn's distance to the circle's area is the guard on walking.
- **Any player's hit counts, for everyone.** The Runekeeper is in the one shared world; three hits from three players work, and one player's three hits work. Nobody needs anyone else's spell, and nobody waits for one.
- **The Runekeeper stops no one:** its lines are a box per seat in the HUD; walking off ends them ("The Runekeeper").
- **Online:** the hit count and the pulses are simulation state, so a client playing the host's frames (net/README.md) sees the rings go out on the same ticks; the dark, the rings and the runes are Feel's, worked out on each machine from the same view-only messages. A machine that joins mid-awakening gets the Runekeeper's state in the snapshot and draws the level it is at, with no ring replayed.

## The layout of the bare island

The island's shape (`content/rooms/hub/hub.shape.json`, HR2: about 44×28 tiles, its coast, cracks and magic edge) stays. What stands on it: **one centre, five places, the Runekeeper on the landing, the runes ringing the places and trailing between them, and a lot of bare dark ground** (mockup c).

| # | Place | Where (room px, the room 1600×1088) | What is there |
|---|---|---|---|
| 1 | **The great rune circle** | the middle, (800, 548) | The run starter: a great circle of runes cut into the ground, about 130 across, dark until ring 3 lights it into a portal of light. Its standing area is the stone's (96×96). Round it, the field's densest pattern: four concentric rings of tiny runes, the circle's own outer ring of six glyphs inside them. |
| 2 | **The landing** | north of the circle, its middle at (800, 404), the spawns along its south side at (754, 446), (782, 448), (818, 448) and (846, 446): within 96 of the circle's area (its top at y 500) and 64 of the Runekeeper | The Runekeeper in its middle, the four spawns south of it, a pattern of tiny runes round it. |
| 3 | **The campfire** | west of the landing, (640, 420) | The fire pit (`content/props/fire_pit`, placed **unlit**: the third pulse's fire ring lights it by its own rule), a pattern of tiny runes round it. |
| 4 | **The training ring** | west, (410, 548) | The three dummies, a pattern of tiny runes round them. |
| 5 | **The altar** | east, (1168, 548) | The multiplayer altar, the joiners' spawns beside it, a pattern of tiny runes round it. |
| 6 | **The Armory** | south, (800, 836) | RL8's row of four stands, one a starter build, a pattern of tiny runes round them. RL8 builds the stands and their rules; this plan only gives them their place (if RL8 merges first, HA4 moves them). |
| 7 | **The Runekeeper** | the landing's middle, (800, 404) | The awakening's target and the guide ("The Runekeeper"). |

**The rune field, placed** ("The rune field"; mockups c and overview): the whole island's ground is carved with tiny runes, about 14,000 of them (12,000 to 16,000 by the island's size), a few art pixels each, scattered organically (a jittered spread, never a grid), denser along winding ways between the places (the old ways' curves in the shape file, as HR3 planned for the paths), and **gathered into patterns round each place**: concentric rings of aligned runes round the landing, the campfire, the training ring, the altar, the Armory and the great circle. **That is how the places read without a floor of their own:** each place is its body inside its own pattern, which glows dim when the field is at rest, and the ways between them are the paths.

**Bare:** nothing grows, and the ground is plain dark ("The ground"). There are no candles, no lanterns, no beam, no fence and no decor (HR3 to HR5 dropped, below), no rack and no prop yard ("What stands in the hub"). The light comes from the runes, the campfire, the Runekeeper's rune and the circle.

## The ground

The owner (2026-12-03): no grass, and then: "Just dark with some sparse motes." The hub's grass goes, cover and turf both: the cover's fields leave `hub.tscn` (`Cover` and its `Meadow` and `Clear*` fields) and `content/cover/hub_grass/` is deleted (no other room uses it).

- **The ground is plain dark:** one near-black blue-violet (about `#110f1c`, a step above the void's own dark so the island still holds together), a speck of grain in one pixel of a hundred and nothing else. The turf, its green lip and the green tufts in the island's art are redrawn so by the shape generator (`tools/ground_shape.py`, HR2) as a new ground material, `content/grounds/dark/`; the coast's magic seam, its glow and its motes stay, and are what draws the island's outline.
- **Sparse motes on and over it** (Feel, view only): a new area `MoteSource` over the island's floor (`content/motes/ground_mote/`, a new kind): single-pixel motes in the void's, Ice's, Mana's and Spark's colours at two or three brightnesses, very few (one in about two thousand of the floor's pixels at a time), most lying still and twinkling slowly, some rising a few pixels and fading out by steps. Hidden in the dark; kindled by the third pulse's reveal.

## The great rune circle

The owner (2026-12-03): "I'm not sure the black hole actually fits this game. I do want it as a new carrier though" (the black-hole carrier is a design of its own, not this plan's), and the new run starter: **a great rune circle** at the island's centre, dark at first, lit by the third pulse into a portal of light you step into. It is **the biggest rune of all, the one the ripples were waking toward.**

A new prop, `content/props/rune_circle/`, in the stone's place (the stone's folder, `content/props/hub_stone/`, goes with HA3; its tests move to the circle):

- **Role `run_start`** with the stone's area (96×96, the same footprint): lit while every wizard of the hub stands in its area, `run_requested` on the lit circle departs for a run, carrying the whole player (gameplay/flow/README.md, "The hub"). Starting a run is the door rule (DESIGN.md, no-waiting rule 5: shared decisions are made by walking), as it is today. The names stay: `start_stone_changed`, `Flow.is_stone_lit` and the `stone_lit` cue keep theirs; only the cue's sound is redrawn.
- **States** (its `PropStates`): `asleep` (the first: a great circle of runes cut into the ground, dark, the carving a shade lighter than the ground), `unlit` (awake: **a portal of light**: its runes lit and turning slowly, a disc of light inside them) and `lit` (everyone in: the light rising into a column, the runes spinning faster). **Asked `lit` straight from `asleep`** (a party walking in before the awakening), it plays its waking look and the `circle_wake` cue on the way, so the runes' sweep and its motes always start. **What lights it:** ring 3. The third pulse's **void** ring (`element_hit void` on `asleep` → `unlit`, with its cue) is what wakes it, as the ring reaches it, a moment after the third hit; the first two rings are plain and never do. Void, because ring 3 is the one ring that is not plain and the circle must answer that ring only; a player's void spell on it wakes it early: a shortcut, and meant.
- **Still a run starter in the dark:** asleep, it starts a run exactly as awake (HubRules asks it for `lit` when every wizard is in, from any state), so nobody waits and death to a new run stays under 3 s.
- **One change to HubRules** (HA3): today it asks every `run_start` prop for `lit` or `unlit` whenever its state differs, which would wake an `asleep` circle on the first tick. It learns `ASLEEP` beside `LIT` and `UNLIT`: a prop in `asleep` is asked for `lit` when every wizard is in and is otherwise left alone; once lit and left, it is asked for `unlit`, so a circle that has been used stays awake. A prop with no `asleep` state (the stone) is treated as today.
- **Its hurt shape:** a circle of radius 48 (invincible, hittable, not blocking). **Walkable:** the party stands in it. Its look sits on the floor (`ON_FLOOR`), under the bodies.
- **Its look, its own** (drawn from parts by `tools/prop_art.py`, at 2x): about 130 units across, wider than its standing area (a prop's look may spread past its area, as the stone's did): an outer ring of the six glyphs in the coast's five colours round the circle, an inner ring of finer marks, and a centre disc. Asleep, all carving. Awake, the runes light (three frames each, in a sweep round the circle, Smooth), the disc fills with light in whole-pixel bands that turn slowly, motes rise off it (a `MoteSource` on the look, `circle_rise`, a new kind); lit, a column of light stands in it and the runes turn faster. **It does not reuse `portal_view.gd`:** that draws the portal carrier's portals from the shots' rows (`PortalView`), which a prop is not; the circle borrows the portal look's palette and its banded swirl as a motif, so a player who has cast a portal knows what it is, but it is a prop's frames, no shared code.
- **Departure:** as the party departs (`run_departure_changed`, `Departure.TICKS`), Feel draws each wizard rising into the column of light and thinning in whole-pixel steps, before the loading screen. View only.
- **Light:** its colours' light (`light_reach` about 140) awake, stronger lit; none asleep.
- **The ripples' goal:** the rings go out from the Runekeeper, and the circle is the biggest rune they reach; ring 3's sweep lights it last of the runes near it, the disc filling as the ring passes, so the awakening reads as waking the circle.

## The awakening: three hits, three pulses

All of it is the Runekeeper's own states and casts: data, no new code in the simulation (content/props/README.md: triggers, `timer`, casts).

- **Its states** (`content/props/runekeeper/`):

  ```
  smoulder   (first: dim eyes, its rune faint)  any hit                → pulse_1
  pulse_1    entered → cast 1 (ring 1)       timer 0.7 s            → stirred      (hits do nothing here)
  stirred    (its rune lit, eyes half open)    any hit                → pulse_2
  pulse_2    entered → cast 2 (ring 2)       timer 1.0 s            → roused       (hits do nothing here)
  roused                                      any hit                → pulse_3
  pulse_3    entered → cast 3; entered → cast 4 (two rows)   timer 1.4 s   → awake
  awake      (eyes open, talking frames)     (no triggers: it stays awake until the next landing)
  ```

  "Any hit" is an `element_hit` row for plain and one for each element. **The `pulse_N` states are the cooldown:** a hit that lands while the Runekeeper is in one matches no trigger, so it counts for nothing; one multicast or three players at once make one pulse. Each cooldown outlasts its own ring (0.7 s for a 0.5 s ring, 1.0 s for 0.8 s, 1.4 s for 1.2 s), so a pulse's own end (a pulse ends with a blast at its centre, hitting whoever is there, its caster too: docs/CARRIERS.md) lands while hits do nothing and never counts as the next hit. **The Runekeeper is stepped** (its `timer` rows), so its pools refill; and it resists chill fully (`stats.resist_chill` 1.0), so frost can never slow or hold its cooldown timers.
- **Its staffs, the rings** (each a `pulse` carrier, a ring that goes out from the cast point: docs/CARRIERS.md; **power 0**, so it hurts and burns nobody; no blast card, only the pulse's own end; their reach by `stats.spell_scale` and the card's numbers): staff 1, plain, **120 units** in 0.5 s; staff 2, plain, **320** in 0.8 s; staff 3, **void**, the whole island (**900**) in 1.2 s, which wakes the rune circle; staff 4, **fire**, the same ring at the same moment, which lights the campfire. Each staff casts once a landing; staffs 3 and 4 cast on the same tick, from their own pools (HA2 checks both rings go out).
- **HA2 checks first** that a power-0 pulse of each element lands on a prop as its `element_hit` and puts no damage and no status on a wizard inside it. If it does not, the fallback is the smallest power that lands, its damage checked to round to 0 on a wizard.
- **The rings touch nothing else that matters:** the plain rings 1 and 2 reach the circle and the campfire and do nothing to them (the circle wakes on void, the fire pit on fire); ring 3's void and fire hit the altar, the dummies and the Armory's stands, which have no trigger for either (HA2's and HA4's tests hold that no other body changes state). The ring is the pulse carrier's own (64 segments, each stopped by what it meets: docs/CARRIERS.md), so it reaches the circle and the fire pit, both near; what Feel draws is a full circle at its radius.
- **The runes do not take part in the simulation** ("The rune field"): what the rings do to them is drawn.
- **What Feel hears:** HubRules (which already reads the hub's props by role each tick) tells a view-only **`awakening_pulsed(level: int, origin: Vector2)`** as the prop with role `guide` enters `pulse_1`, `pulse_2` or `pulse_3`, and **`awakening_level(level: int)`** after a restore (the level reached, no ring replayed) and as the hub starts (0). It derives no numbers: **Feel reads the ring itself** from the shots' view (the live pulse the guide cast: its centre and radius each frame, `ShotView`, core/README.md), so the drawn ring and the runes it passes follow the real ring to the pixel. For a restore, which has no live ring, Feel draws each rune at the level of the strongest ring whose **full reach** covers it: the reaches are a small table in Feel (`HubRunes.REACH` in `hub_runes.gd`: 120, 320, 900; HA-R), and a test pins it to the staffs' numbers. Both are appended to `core/events/events.gd` and listed in Flow's "Sends"; what was last sent is in HubRules' `DERIVED`.
- **The dark** ends with the third pulse: `hub_dark_shown(false)` is told as the guide enters `pulse_3`, with the ring's origin and speed, so Feel's reveal rides the ring's front ("Simulation and Feel").

## The rune field

The owner (2026-12-03): "The runes are too big. The island is built from small runes. They light up when a player walks over them (after the hub has awakened)."

- **What:** the island's ground is a field of tiny runes cut into the dark: each a glyph of 5 by 5 art pixels at most (two and a half world units; one-pixel strokes at 2x detail), from a set of about 14 glyphs, turned and mirrored. Up close the floor reads as runework; from afar, as a fine texture (mockups g, c, overview). **About 14,000** on the island (the prototype's count: a jittered spread at one rune in about 13 by 13 art pixels, denser on the ways, packed into rings round the places).
- **Their colours: the coast's palette**, the five families of the magic seam (fire, spark, arc, ice, void), each rune the family of the rim's band in its direction from the centre, so the field's colours sweep round the island as the coast's do.
- **Their levels,** in whole steps, never a fade: **carving** (a shade lighter than the ground, unseen in the dark), **dim** (the family's shadow), **half** (its base), **lit** (its light) and **flare** (Bone's light, white).
- **The awakening:** ring 1 wakes the runes it passes to dim; ring 2 wakes those it passes to dim and those ring 1 reached to half; each ring's front flares the runes it crosses (flare at the front, lit just behind it, three frames down to their level). Ring 3 flares every rune on the island as it passes, then they settle to **rest**: the field back to a carving with a rare twinkle (one rune in about 40 at dim, changing slowly by its phase), the places' patterns at dim, so the island reads by its coast, its places and the circle (mockup c).
- **Walking lights them** (after the awakening; the owner's answer 20): the runes under a walking wizard's feet flare, those within about 6 units light, those within about 12 go half. A rune going up climbs through the levels between, a frame each (rest, half, lit, flare: three frames, Smooth); behind the wizard it steps down a level every 0.15 s (lit, half, dim, rest: about 0.5 s of trail), each level a whole-pixel stage that ends where the next begins, so each wizard leaves a short glowing wake (mockup g). Where two wizards' discs or a disc and a trail overlap, a rune takes the highest level. Walking lights nothing until the island is awake: Feel turns it on as the guide enters `pulse_3` (`awakening_pulsed(3, ...)`) or on `awakening_level(3)` after a restore, and off on `awakening_level(0)` at a new landing.
- **The trail's colours: the runes' own (the coast's)**, white only under the feet. Why: a rune keeps its family's colour whoever wakes it, so the trails read as the island answering, and the player colours stay what marks a player (the heads, the HUD; DESIGN.md's readable chaos), never a floor four players cover at once.
- **Feel's, no state:** the field holds nothing of the game: the rings are simulation (the Runekeeper's casts) told to Feel, and the trails are worked out from the bodies' places (their view rows), the shots' view and the cues Feel already shows, so every machine draws the same and nothing is hashed.
- **Spells light them too** (after the awakening; the owner's answer 21, 2026-12-03: "shots trail and blasts ripple"):
  - **Shots trail:** the runes under a flying shot light behind it as they do behind a walking wizard (flare at the shot, lit and half within a few units, stepping down every 0.15 s), in **the shot's colour**.
  - **Blasts and hits ripple:** a cue that Feel already shows sends a **ripple** (the word for these, never "ring", which is the awakening's) out through the runes from its place, in its tint. Which cues, and how far, is a table in `hub_runes.gd` (`HubRunes.RIPPLE_CUES`): the blasts (`blast`, `fireball`, `nova`, `field_burst`, `rune_burst`, `impact_ring`, `quake`, `slam`, `skyfall`) ripple to **1.5 times the cue's size** (its radius), at most 96 units, or 32 where the cue's size is 0; the hits (`hit`, `impact`) ripple 16 units. A ripple's front goes out at 320 units a second. Where a hit and a blast are shown within 8 units of each other on one frame (a blast carrier's hit and its blast), only the blast ripples. Other cues ripple nothing.
  - **The colour rule:** this is the one place a rune takes a colour not its own family's, so it is plain. A shot's colour is its core colour (`ShotView.get_core_of`, the colour its drawing already uses; white for a plain shot), a ripple's the cue's tint. Each is matched once to **the nearest ramp of docs/STYLE.md's palette** by its base colour (white matches Bone; a ramp too dark to read on the dark floor, such as oil's brown, gives its light colour for both levels), so the field's spell colours are the palette's ramps (fewer than 31), never free colours. **A rune lit by a spell shows that ramp's light colour at lit and its base at half, white at flare as always, and its own family's shadow from dim down.** A texel holds one level and one colour: a stamp takes the texel if its level is higher than the texel's, or equal (then its colour replaces the old); a walking wizard's stamp carries the runes' own colour, so it wins the texels it lights higher. No mixing, no fades.
  - **Smooth:** a stamp sets a texel's target level and the texel climbs to it a level a frame (rest, half, lit, flare), as under the feet; so behind a fast shot or a ripple's front the runes come up over three frames and trail the light a little, which reads as the light catching. The fall is the walking trail's: a level every 0.15 s, each a whole-pixel stage.
  - **View only:** read from the shots' view (`ShotView`: `get_position_of`, `get_core_of`, `get_seq_of`, `get_actor_of`, and a count of its slots, which HA-R adds to the view's ASKED list as `slot_count()`) and the cues Feel already hears (`cue_shown`); nothing in the game's state, nothing hashed. The Runekeeper's own pulses stamp nothing (their rings are the uniforms below; told apart by `get_actor_of`), and before the awakening spells light nothing: the dark stays dark until ring 3. `awakening_level(0)` (a new landing) clears every stamp and ripple.
  - **Hub only:** the rune field is the hub's alone, so this is too. A later room with a rune field would take `hub_runes.gd`'s field as it is; none is planned.
- **How it is drawn, for cost** (thousands of runes, four players, both renderers):
  - **Baked, outside the mirrored drawing:** a pass of its own, `tools/rune_field.py`, run for the hub after `tools/ground_shape.py`, places the runes from the shape file (its places and the curves of the ways and the patterns, so moving a place moves its pattern) and cuts them into the floor's art as carvings, at each detail the floor has (`hub_ground_floor.png` with 3-pixel glyphs, `@2x` with 5-pixel ones). It is not part of the tool's `Drawing`, so `gameplay/feel/ground/ground_drawing.gd` and `GroundKernel` gain nothing for it: the hub is never drawn mirrored (it is in no run's pool), so its baked art is what is shown, and HA4 adds a test that holds that. The new dark material is in `ground_materials.py`, so it goes into both twins in HA4 (gameplay/feel/README.md, "The ground").
  - **The rune mask**, written by the same pass beside each floor image (`hub_ground_runes.png`, `hub_ground_runes@2x.png`): a two-channel image (grey and alpha, 2 bytes a pixel: about 14 MB in video memory at 2x, 3.5 MB at 1x), each rune's stroke pixels holding its family, its pattern flag and its phase in one channel and, in the other, the pixel's offset from the rune's own anchor (alpha 0: no rune). Imported lossless, no mipmaps, no alpha-border fix and no premultiplying, drawn with the nearest filter; picked by `ArtDetail` as the floor is. HA-R measures the web build's memory with it; if it is too much there, the web takes the 1x mask.
  - **The rings and the rest look are uniforms, not data:** the shader gets the live ring's centre, radius and level (from the shots' view, as "What Feel hears" says), the level the island has reached (0 to 3) and Feel's own clock for the twinkle (never real time). Each rune's level from a ring is a function of its anchor's distance from the centre, so a ring costs no writes at all, and a restore is one uniform. (The spells' ripples are not these: they are stamps, below.)
  - **The glow field holds the stamps** of walking, shots and ripples (the reference, on the CPU): a byte image of the island, a texel every 4 world units (400 by 272, 109 KB), each texel one byte: its level (3 bits) and its colour (5 bits: 0 the runes' own family, else a ramp of the spell palette above, handed to the shader once). A rune reads one texel at its anchor, so a glyph is never split, and a light moves in 4-unit steps (a rune is about 2.5 units, so a step is one or two runes).
  - **Who stamps, and the lists:** Feel's `hub_runes.gd` keeps every lit texel on one of two lists of fixed size, made once, each texel at most once (a texel already on a list is refreshed in place: a `PackedInt32Array` the field's size, 435 KB made once, says where): **walking's list, 2,048 entries** (four discs of about 40 texels and their half-second wakes, about 200 a wizard, are well under it), and **spells' list, 8,192 entries**. When the spells' list is full a new spell stamp is dropped, never an old light put out (no jump), and spells never take walking's entries, so the players' trails stay whole however many shots fly. Each frame walks both lists to climb and step the levels; a texel that reaches rest leaves its list.
  - **The budget a frame:** walking's discs first (at most 160 texels). Then the ripples, from **a pool of 8**, made once (a ninth takes the place of the one nearest its end): each stamps the band its front crossed since it last stamped, up to **1,024 ripple texels a frame** shared; a ripple that runs out of budget stamps the rest of its band next frame (late, never gappy). Then the shots, **up to 1,024 shot texels a frame**: a window over the shot slots that goes on where the last frame's stopped, each shot stamping a line from where it was last stamped to where it is (at most 24 texels; a longer gap is a new trail), kept in two arrays the size of the shots' cap, made at the room's start (the last place, and the slot's `seq`: a slot whose seq changed is a new shot, which starts its line where it is). In a storm each shot is reached every few frames and its trail stays unbroken.
  - **To the GPU:** the bytes are one `PackedByteArray` and one `Image` kept for the room, and the picture goes up through **`TextureUpload.hand(image)`** on a frame it changed (core/README.md, "The render thread"; never `ImageTexture.update`): its held images are made once, so **no allocation a frame**. Each hand copies the whole 109 KB: about 6.5 MB a second while anyone moves or fights in the hub, none while all is still. HA-R measures it on the web build; if it costs too much there, the web hands every other frame (each level still a whole step).
  - **The shader (the look):** `rune_field.gdshader`, a canvas shader on one sprite over the floor, made by `hub_runes.gd` (added to the room by `feel.gd`, at the floor's place and size): per pixel it reads the mask (no rune: nothing drawn), finds the rune's anchor from the offset, and takes the highest of the ring's level, the rest level (the patterns dim, one rune in about 40 twinkling by its phase) and the glow field's texel at the anchor; then it draws the colour for that level: the family's, or for a spell's colour index at lit and half the spell ramp's, from a uniform array of the palette's ramps (light and base each, at most 31, indexed once, not searched). No loops, two textures, a handful of uniforms and that array, so it compiles and looks the same on both renderers. `hub_runes.gd` hands it to `ShaderWarmup.want(shader, ShaderWarmup.RECT)` as it is made (core's list names no gameplay shader), and `tests/smoke/renderer_shaders.gd` draws it on both renderers (HA-R adds a sprite of it there, with walking and spell stamps).
  - **The low-effects path** (chosen by Feel's effects setting, `effects_auto.gd`, never by a failed compile, which the smoke test rules out on both renderers): no shader and no mask; the carvings are already the floor's. The lit runes are drawn by one canvas item from a small atlas of the glyphs drawn white, each tinted to its level's colour, family or spell (`draw_texture_rect_region` with a modulate, one texture, so Godot batches them), each rune's place and glyph read once from the mask into a list bucketed by glow-field texel: **at most 600 a frame**, of which walking takes what it needs first (four wizards' discs and wakes are about 300 runes at most), then the ripples up to 150, then the shots with what is left. The awakening's rings draw as HA5's ring line alone, with no runes flaring on the front, and the places' patterns stay carvings. The glow field is the same for both paths.
  - **Per frame:** at most 160 texels of walking, 1,024 of ripples and 1,024 of shots stamped, the climb and fall of at most 10,240 listed texels (two plain loops over byte and int arrays), the rings as uniforms (nothing written), and one hand of 109 KB on a frame the field changed; however many shots fly or blasts go off, the work a frame has that ceiling. HA-R measures the hub's frame time before and after with four wizards and a storm, in its PR (under the shared lock).

## The Runekeeper

The owner (2026-12-03): "It needs an NPC, to kinda give a short intro of what the hub is and how to proceed"; "I like the lamplighter and its lore! The player could light it up as the first thing which awakens it and kicks off the story."

**Who** (the owner's answers 12 and 18): **the Runekeeper**, an old staff the wizard dropped long before anyone else, so long ago it has stopped being sour about it, mostly. A bent, knotted staff **carved all over with the island's runes**, a larger rune on its crook, small heavy-lidded eyes under grey brows. Its lore: the island's runes answer it; strike it and they wake, and it has been struck awake for every staff that ever dropped. The great circle in the middle is the rune it keeps most of all. It never fights, never moves from its place on the landing, and never climbs: it has decided the bottom is fine. Canon: STORY.md canon 1 and 7; its tone dry (it is helpful the way a tired neighbour is).

**Where:** in the middle of the landing, at (800, 404), the four spawns round its south side, so it is the first thing every staff sees in the dark and within its talking reach (64) of every spawn.

**The target of the awakening:** in the dark it **smoulders**: its eyes show dim and half shut and the rune on its crook pulses faintly (mockup a), so the players know what to hit. Each counted hit sends a pulse ("The awakening"). Nothing waits on it: a party that never hits it walks to the circle in the dark and starts a run as fast as ever, and it stays asleep.

**How it talks (no one waits, nothing stops):**
- It talks to **each seat on its own**: when a seat's wizard is within its talking reach (64 units), that seat gets a speech box over the Runekeeper, edged in the seat's colour (mockup f). In one shared view the boxes of several seats stack over it, each at its own line; in a split view each pane shows its own seat's.
- The seat's **A** shows its next line; **walking off** (out of reach) closes it, skipping the rest (B is the builder, so it is not used here). The intro's lines also move on by themselves (4 s a line).
- **Where A goes:** the HUD's `accept` already has jobs in an order (`hud/panels/panels.gd`: the lit circle starts the run; an item in reach; an offer lying nowhere; the altar; RL8's stands). The speech box comes **last**: it takes A only while its box is open and none of those wants it. A test in `tests/hud/` holds the order.
- **Off for automation** (`CommandLine.automated()`) and in tests unless a test turns it on.
- **Nothing pauses, nothing is frozen, no other seat is touched:** the box is the HUD's, per seat; it holds no state of the game, so it changes nothing for determinism, replays or online play.
- **Online:** the lines are each machine's HUD, from the same view-only messages (`awakening_pulsed`, `guide_near_changed`).

**When it talks** (the owner's answer 13: the intro in full on every landing): at hit 1 and hit 2, one short line to each seat in its reach ("Mm? ...Again."; "Harder. The runes are stiff down here."), the same seat's box, gone after 3 s or on walking off; after hit 3, **the intro in full**, to each seat in its reach, and to each seat that comes near later, once a landing (A beside it plays it again). No save flag.

**Sample lines** (each at most 60 characters, the story validator's speech limit):

- Hit 1: "Mm? ...Again." · Hit 2: "Harder. The runes are stiff down here."
- The intro (five lines): "Oh. Another one. Welcome to the bottom." · "This is the Landing. Everyone the wizard drops ends up here." · "Pick a build at the Armory. South. You can't miss it." · "Then step into the big circle. Down is the only way." · "Climb back up if you can. Nobody has. Yet."

**Who owns what:**

| | What | Where |
|---|---|---|
| **Content** | the Runekeeper's body: a prop (invincible, blocking, hittable), its states and four staffs ("The awakening"), its looks (smoulder with its faint rune and half-shut eyes, stirred, roused, the pulses' frames, awake with a talking loop of brows and eyes), its light, its role `guide`, its full chill resistance | `content/props/runekeeper/` (art by `tools/prop_art.py`) |
| **Content** | its lines: the two hit lines and the intro | `content/story/runekeeper.tres` (a `GuideLines`), named by the prop's `lines` field |
| **Engine** | `GuideLines` (`core/base/guide_lines.gd`: `stirs` (one line a pulse before the last) and `intro`, lines of at most 60 characters; `problems()`), checked by the story validator (`StoryValidator.check_speech`); `PropBase.ROLE_GUIDE` and an exported `PropBase.lines: GuideLines`; docs/STORY.md's "Not fixed yet" gains it as canon | `core/base/`, `core/story/story_validator.gd` |
| **Engine** | who is near a guide: `HubRules` counts each seat's wizard in the guide's talking reach as it counts the altar's, and tells `guide_near_changed(seats: int)` (a bit a seat; view only, sent again after a restore); the awakening's messages ("The awakening") | `gameplay/flow/hub_rules.gd`, `core/events/events.gd` |
| **Engine** | the speech box: one per seat, over the speaker, the seat's colour on its edge, A for the next line, closed when the seat walks off, timed lines on the HUD's clock | `hud/panels/speech_box.gd` (new), `hud/panels/panels.gd` |
| **Feel** | its eyes over the dark, its talking frames while any box is open on it, a soft mumbling blip a line (`guide_talk`) | `gameplay/feel/hub_dark.gd`, content/cues/ |

Speech is new to the game (the boss intro's lines are the only other speech, and they stop the game: no-waiting rule 7); this box is the first speech that stops nothing, and is made general: any prop with role `guide` and lines talks, in any room.

## Simulation and Feel

| | Simulation (state: tick, hashed, snapshotted, the same on every machine) | Feel (view only) |
|---|---|---|
| The Runekeeper | its state (the hit count and the cooldown are its states), its four pulse casts | its eyes in the dark, the rune on its crook, its frames |
| The rings | the pulse casts and their hits on the circle and the campfire | each ring's look, its burst of motes |
| The rune field | nothing | all of it: the rings' look from their uniforms, the glow field from the walking wizards, the shots and the ripples, the shader's look, the low-effects path |
| The rune circle | its state (`asleep`, `unlit`, `lit`), its area in HubRules | its runes lighting, the disc and column of light, its motes, the departure's rise |
| The campfire | the fire pit's state (lit by the fourth staff's fire ring) | as today |
| The dark | nothing | all of it: the room's light nearly none, the carried lights out, the void, the rim and the stars hidden, the eyes over the dark, the reveal riding ring 3 |
| Sound and music | nothing | every cue, the music held until the reveal reaches the coast |

**The dark, in Feel** (`gameplay/feel/hub_dark.gd`, a new part): on while `hub_dark_shown(true)` (told by HubRules while the guide has not reached `pulse_3`; sent again after a restore). While dark: the room's light is a near-black (`SpellLight.set_ambient(0.012, a cool shade)`), so only light sources show (the bolt, the Runekeeper's rune, the runes, the rings); the wizards' carried lights are out; each wizard's **eyes are drawn over the light's apply rect** (with the seat's catchlight), and the Runekeeper's too; the rim's seam and glow, its motes and drips, the ground's motes, the islets and the far stars are hidden.

**The reveal** plays once, with ring 3: a front of 8-unit blocks going out from the Runekeeper with ring 3's live radius (a shrinking-block reveal like `unseen_dark.gd`'s, in reverse), each block stepping through three light levels over three frames (Smooth), up to full light; what was hidden is switched on as the front passes it. A restore after the reveal shows the hub lit at once. Feel's dark is **off for automation** (`CommandLine.automated()`) and in tests unless a test turns it on; `shot_hub_awakening.gd` turns it on.

**Determinism.** Every simulation piece is an existing kind: a prop, its triggers (`element_hit`, `entered`, `timer`) and its casts. No new member, no clock, no dice. `test_content_determinism.gd` plays every prop (the Runekeeper and the circle by being props), and HA2 adds: three hits played twice give the same hash, and a snapshot taken mid-pulse (in `pulse_2`) and restored finishes the same.

## Smooth

docs/STYLE.md, "Smooth": nothing changes its look in one jump, by whole pixels, never blur or fades.

- The rune on the Runekeeper's crook pulses between two shades; it lights in three frames at hit 1, and the runes down its shaft light a step with each hit; its eyes open by steps over the three hits (half shut, half open, open), three frames each.
- A ring's front moves out in whole-pixel steps; ring 3's edge shimmers between two frames.
- A rune flares and steps down a level at a time (flare, lit, half, dim, rest), never fading; a wizard's wake steps down every 0.15 s.
- The circle's runes light in a sweep, three frames each; its disc fills in turning bands; its motes thicken over frames.
- The reveal's front is blocks of whole pixels, each through three light levels; nothing fades.
- The eyes blink in three frames (open, half, shut).

## Sound

New sounds are generated by `tools/` sound recipes into committed `.ogg` files (docs/milestones/sound.md), each a cue in `content/cues/`:

| Cue | When | What |
|---|---|---|
| `hub_dark` | the room starts dark | the hub's ambience replaced by a low, close void hum; the landing thuds as today |
| `eyes_blink` | a staff blinks in the dark (Feel's clock) | a tiny soft tick, a seat's own pitch |
| `awaken_pulse_1` | the guide enters `pulse_1` (its state cue) | a soft low thrum |
| `awaken_pulse_2` | it enters `pulse_2` | a deeper thrum with a glassy chime |
| `awaken_pulse_3` | it enters `pulse_3` | a big whoomph and a rising chord, the loudest sound in the hub |
| `rune_flare` | a rune flares as a ring passes (Feel; walking plays none) | a small chime on its family's note (fire low to void high), at most four voices a frame, so ring 3's sweep is a cascade, never a pile |
| `circle_wake` | the circle enters `unlit` from `asleep` | a rising glassy hum as its runes light, opening into a soft roar of light |
| `stone_lit` (the name kept) | the circle enters `lit` | redrawn as the column of light rising while everyone is in |
| (music) | ring 3 reaches the coast | the hub's music comes in (held until then, `hub_music.tres`) |

## What stands in the hub

The owner (2026-12-03): "the demo props should not be there"; then "Try without candles." **Every body the hub stands, once built:**

| Kind | What | Why |
|---|---|---|
| prop | `rune_circle` (new, HA3) | the run starter, in the stone's place |
| prop | `hub_altar` | the multiplayer altar (joining) |
| prop | `fire_pit` | the campfire, placed unlit, lit by ring 3's fire |
| prop | `runekeeper` (new, HA2) | the awakening's target and the guide |
| enemy | `training_dummy`, three | the training ring |
| Armory | RL8's four stands, one a starter build | the run's start (RL8 builds them) |
| art | the rune field (HA4 bakes it, HA-R lights it), about 14,000 tiny runes | the ground itself, drawn by Feel (no bodies) |

**Gone from the hub:** the stone (`hub_stone`, replaced by the rune circle), the rack and its eleven premade staffs (`Items/` in `hub.tscn`), **the prop yard** (the `prop_yard` zone, `Zones/PropYard`, and so every prop it stood: the crate, the exploding barrel, the burial jar, the cracked and crypt pillars, the dust heap, the arc lodestone, the fountain and its second fire pit), the grass (`Cover`). The props stay in the game (the Vaults and the tests use them); only the hub stops showing them. **No candle props are made.**

## The test staffs and the cheat code (the owner's answer 5 and feedback)

The owner's answer (2026-12-03): "The chest code should give the staffs. They should not be in the hub" ("chest code" is the cheat code), and then: no demo props, not even behind the cheat code. **So:** the premade test staffs (the rack's eleven, `content/items/staffs/`) are no longer in the hub; **the cheat code gives them, with every card, and nothing else.** There is no prop yard. The Armory stays: it is the run's start, not a test place.

- **The code** (`all_cards_requested`, `hud/widgets/cheat_code.gd`, heard by Flow's `_on_all_cards_requested`): while the hub runs, the typer's wizard gets every card (as today) **and every premade staff, into its staff bag** (`Inventory.add`; the hub has no run, so its bags have no limit: `SessionRules.bag_capacity`, items I4). Only the typer's wizard, as today. A staff already held (by id) is not given twice.
- **The prop yard goes:** its zone leaves `hub.tscn`, and with no room using it, Flow's `PropYard` helper (`gameplay/flow/prop_yard.gd`), its zone kind `prop_yard` (`core/base/room_zone.gd`), its tests (`tests/gameplay/flow/test_flow_prop_yard.gd`, `test_prop_yard_places.gd`) and the line in content/props/README.md ("The hub's prop yard") go with it (HA-C).
- **What changes elsewhere:** run-loop.md's line that "the rack's premade staffs stay in the hub" (this PR adds a line there); **docs/DESIGN.md's hub line, rewritten in this PR** at the owner's answer 9 (2026-12-03); the bots' hub errand that takes the rack's Firebolt (`tests/bots/test_bot_hub.gd`, `tests/bots/playtest.gd`, `bench/bots`) takes its build at the Armory once RL8 has merged, and until then the bot enters the code; `test_hub_data.gd`'s rack and yard checks go; `tests/core/test_content_determinism.gd` keeps playing every premade staff and prop (it lays each by a wizard itself, not from the hub).

## How it fits the run loop

- **RL8, the Armory:** its stands stand at the Armory's place (row 6); picks work in the dark; a seat with no pick takes the default, as planned. RL8's "a new run under 3 s" gains a run started from an `asleep` circle, nothing hit (HA3; above).
- **RL9, the run's end:** the summary panel shows over each player's view in the hub as planned; it does not hide the dark and stops nothing.
- **The intro** (`gameplay/flow/intro.gd`): its last shot lands on the Landing in the dark; the game's first start ends on beat 2 (HA8).
- **The hub's cheat code** gives the premade test staffs as well as every card, and nothing else; RL8's "nothing from the rack or the hub's bag reaches a run" holds for the code's staffs.

## Later growth (M5, not designed here)

The bare island leaves room where meta progression can make it flourish: the dark ground between the rings, the north coast's empty ground, the islets (which could be reached and built on), more runes and new rings for new places, growth spreading as the hub grows, and the void filling with more and brighter motes. Nothing in this plan fixes how.

## The hub rework's last steps

hub-rework.md's HR3 (the plaza and the paths), HR4 (the places and decor, `PropStandIn.starts_in`) and HR5 (the islets, the stars, the seats' crystals, the story) are not built. This plan takes their place:

- **Kept:** HR3's curves in the shape file (here for the ways and the places' patterns of runes), HR5's bobbing islets and far stars (a `Parallax2D`, drawing only: in HA6, hidden in the dark), HR5's seats' crystals on the altar (in HA6), the places' order round a centre, rule 5's decor (the runes).
- **Dropped:** the ringed plaza and its lanterns (the rune circle replaces it), the beam from above and its `falling_dust` on the landing (the owner's answer 4), the junk yard's fence, the logs, the decor beyond the runes, and `PropStandIn.starts_in` (nothing needs it now).
- hub-rework.md's status line says so (added in this PR as planned; made final with the owner's approval).

## Steps

One PR each, for one fresh session. "After" is what a step waits on.

| Step | What | Main files | After |
|---|---|---|---|
| HA1 | **This plan** (this PR, with the hub rework's status line, the ROADMAP's entry, DESIGN.md's hub line and run-loop.md's line); then the owner's answers | docs/milestones/hub-awakening.md, docs/milestones/hub-rework.md, docs/ROADMAP.md, docs/DESIGN.md, docs/milestones/run-loop.md | the owner |
| HA2 | **The Runekeeper and the three pulses:** the prop, its states with the cooldown, its four pulse staffs (power 0, checked first), its looks drawn by `tools/prop_art.py`, its role `guide` (`PropBase.ROLE_GUIDE`), the three `awaken_pulse_*` cues | content/props/runekeeper/ (new), core/base/prop_base.gd (the role), tools/prop_art.py, tools/ sound recipes, audio/, content/cues/ | HA1 |
| HA3 | **The great rune circle:** the prop and its states (woken by void), its looks (the carving, the runes' sweep, the disc and column of light) and `circle_rise` motes, the `circle_wake` cue and the `stone_lit` cue's new sound, the departure's rise (Feel), HubRules' `asleep`; it replaces the stone in `hub.tscn` | content/props/rune_circle/, content/props/hub_stone/ (deleted), content/motes/circle_rise/ and content/motes/README.md, content/cues/ (its own cues), tools/ sound recipes (its own), audio/, gameplay/flow/hub_rules.gd, gameplay/feel/ (the departure's rise), content/rooms/hub/hub.tscn (the stone's node), tools/prop_art.py, tools/room_art.py and tools/test_room_art.py (the stone's art out; the shared rune carving there stays for HA-R, which comes after), tests/content/rooms/test_hub_data.gd, tests/gameplay/flow/test_flow_hub.gd, tests/bots/playtest.gd, tests/screenshots/shot_hub.gd | HA1 (beside HA2) |
| HA-C | **The cheat code's staffs, no prop yard:** the code gives every premade staff too; the rack's staffs and the prop yard's zone out of `hub.tscn`, the yard's helper, zone kind and tests deleted; the bots' hub errand off the rack | content/rooms/hub/hub.tscn (`Items/`, `Zones/PropYard`), tests/content/rooms/test_hub_data.gd, gameplay/flow/flow.gd, gameplay/flow/prop_yard.gd (deleted), core/base/room_zone.gd, content/props/README.md, gameplay/flow/README.md, tests/gameplay/flow/test_flow_prop_yard.gd and test_prop_yard_places.gd (deleted), tests/content/rooms/test_room_places.gd, hud/widgets/cheat_code.gd (its doc), tests/bots/test_bot_hub.gd, tests/bots/playtest.gd, bench/bots/ | HA1, HA3 (both edit `hub.tscn`, `test_hub_data.gd` and `playtest.gd`) |
| HA4 | **The bare layout:** the places moved, the new ground (plain dark, **the rune field cut into it** and its rune mask written beside it, the places' patterns as curves in the shape file) and its sparse motes (`ground_mote`), the grass gone, the Runekeeper placed in the landing's middle, the fire pit placed unlit, the Armory's place, the ways' curves in the shape file | content/rooms/hub/ (`hub.tscn`, `hub.shape.json`, `hub_ground.tscn` and its art), content/grounds/dark/, art/grounds/hub/ (the floors, the masks, their `.import`, `.uid` and `assets.json` entries), content/motes/ground_mote/, content/cover/hub_grass/ (deleted), tools/ground_shape.py, tools/ground_materials.py (the dark material) and its twins `gameplay/feel/ground/ground_drawing.gd` and `native/src/ground_kernel.cpp` (with `native/bin/` rebuilt), tools/rune_field.py (new) and tools/test_rune_field.py, tools/test_ground_shape.py, tests/content/rooms/test_hub_data.gd | HA2, HA3, HA-C |
| HA-N | **Speech:** `GuideLines` and its validation, the `lines` field, HubRules' `guide_near_changed`, `awakening_pulsed` and `awakening_level` (which HA5 then draws from), the HUD's speech box per seat with A's order, the Runekeeper's lines (the two hit lines and the intro, started from the awakening's messages), its talking frames and blip | core/base/guide_lines.gd (new), core/base/prop_base.gd, core/story/story_validator.gd, core/events/events.gd (append), gameplay/flow/hub_rules.gd, hud/panels/speech_box.gd (new), hud/panels/panels.gd, content/story/runekeeper.tres (new), content/props/runekeeper/ (its talking frames), content/cues/ | HA4 |
| HA5 | **The dark, the rings and the reveal:** HubRules' `hub_dark_shown`; Feel's `hub_dark.gd` (the dark, the carried lights out, the eyes over the dark, the hidden edge and void, the reveal riding ring 3) and the rings' look and burst | core/events/events.gd (append), gameplay/flow/hub_rules.gd, gameplay/flow/README.md, gameplay/feel/hub_dark.gd (new), gameplay/feel/awakening_rings.gd (new), gameplay/feel/feel.gd (one line), gameplay/feel/body_looks.gd (the eyes' layer), gameplay/feel/carried_lights.gd | HA-N (both touch `hub_rules.gd` and `events.gd`) |
| HA-R | **The rune field's light:** Feel's `hub_runes.gd` (the rings as the shader's uniforms from the live pulse, the glow field from the bodies' places, the trails' decay), `rune_field.gdshader` with its warm-up, the shots' trails and the blasts' ripples (answer 21, `HubRunes.RIPPLE_CUES`, the spell palette from docs/STYLE.md's ramps), the low-effects path, the reach table for a restore (`HubRunes.REACH`) | gameplay/feel/hub_runes.gd (new), core/projectiles/shot_view.gd (`slot_count()`, read only), gameplay/feel/rune_field.gdshader (new), art/ (the glyph atlas), gameplay/feel/feel.gd (one line), tests/smoke/renderer_shaders.gd (its sprite), content/cues/ (`rune_flare`), tools/ sound recipes, audio/ | HA4 (the mask), HA-N (the awakening's messages), HA5 (the rings' view, `feel.gd`) |
| HA6 | **The moteful void:** the far stars (`Parallax2D`, replacing the opaque `Void` sprite), the void's drifting motes (`void_drift`), the islets, the seats' crystals; all hidden in the dark and kindled by the reveal | content/rooms/hub/ (`hub.tscn`, decor), content/motes/void_drift/, gameplay/feel/hub_dark.gd, gameplay/feel/altar_code.gd | HA5 (`hub_dark.gd`), HA-R (one at a time in Feel) |
| HA7 | **Sound:** the `hub_dark` and `eyes_blink` cues, the music held until the reveal reaches the coast | gameplay/feel/hub_dark.gd (the music's hold), content/cues/, tools/ sound recipes, audio/, content/rooms/hub/hub_ambience.tres, hub_music.tres | HA6 (both edit `hub_dark.gd`) |
| HA8 | **The story and the intro:** canon 4's and 7's lines, the intro's last shot landing in the dark, content/rooms/README.md's hub paragraph; then **the owner's playtest** on `/preview/` and its fixes | docs/STORY.md, gameplay/flow/intro.gd, content/rooms/README.md | HA6, HA7 |

Steps that add cues (HA2, HA3, HA-N, HA-R, HA7) each add their own cue files and sound recipe, so they merge side by side. Each step updates the docs it touches (content/props/README.md's worked props, content/motes/README.md, gameplay/feel/README.md's parts, gameplay/flow/README.md's events).

## Tests

- **HA2:** first, a power-0 pulse of plain, void and fire lands on a prop as its `element_hit` and puts no damage and no status on a wizard inside it; `test_runekeeper.gd` in its folder: smoulder → `pulse_1` on a plain hit and on each element; a hit during each cooldown counts nothing and one after it counts; its own pulse's end never counts as the next hit; a multicast of three shots on one tick makes one pulse; three hits by three seats in one tick make one pulse; frost on it in `pulse_1` does not stretch the cooldown; the third pulse sends both rings (void and fire) out on one tick and goes to `awake`; no ring changes the state of any other prop in a test room with a fire pit, an altar and a dummy, but the fire pit by ring 3's fire; three hits played twice give the same hash, and snapshots taken in `pulse_2` and in `pulse_3` finish the same (`test_snapshot.gd`'s helpers); `tools/test_prop_art.py`; a screenshot of each state.
- **HA3:** `test_rune_circle.gd`: a void hit wakes it from `asleep`, a plain or fire hit does not; HubRules lights it with every wizard in its area, from `asleep` and from `unlit`, and `run_requested` on it departs at 1, 2 and 4 players; an asleep circle that nobody fills stays asleep, and one lit and left goes to `unlit`; the stone's behaviour unchanged for a `run_start` prop with no `asleep` state; RL8's and RL9's new run under 3 s from an `asleep` circle, nothing hit; `test_hub_data.gd`'s area and clearance checks moved from the stone; its runes light in a sweep, three frames each (Smooth); a screenshot of each state.
- **HA-C:** the code gives the typer's wizard every card and every premade staff, once each, and no other wizard; nothing in a run; no prop yard anywhere (no room names the zone kind: `test_room_places.gd`); the bots' hub test starts a run with a build not taken from a rack.
- **HA4:** `tests/gameplay/flow/test_hub_awakening.gd`: three plain bolts at the Runekeeper (each after the cooldown) wake the circle (ring 3 reaches it) and light the campfire, and rings 1 and 2 leave both alone; a landing after a run starts at level 0 again; every spawn within 96 units of the circle's area and within 64 of the Runekeeper; ring 3's reach covers the island's farthest floor cell; `test_hub_data.gd`'s clearances for the new places; `test_room_cover.gd` (the hub has no cover); `tools/test_ground_shape.py` (the dark material and the rune field written the same each time; the mask matches the carvings; about 14,000 runes, none closer than a pixel to the next; a pattern round each place; `tools/test_rune_field.py`: each mask pixel's offset leads to its rune's anchor, both details agree); every new PNG under 1 MB; the hub is never drawn mirrored (no run's pool names it) and `test_ground_drawing.gd` passes; the ground's motes never off the island's floor; no prop of the yard, no rack staff and no candle stands in the hub.
- **HA-N:** `test_guide_lines.gd` (every line within 60 characters, at least one intro line; the Runekeeper's lines through the story validator); HubRules: `guide_near_changed` for 1 to 4 seats coming and going, sent again after a restore, nothing in the game's hash changed by talking (`test_determinism.gd`); `tests/hud/test_speech_box.gd`: a box per seat, A steps only its own seat's lines, walking off closes it, lines move on by themselves, the hit lines at pulses 1 and 2, the full intro after pulse 3 on every landing to each seat once (A beside it plays it again), nothing said before the first hit, `accept`'s order (the lit circle, an item, an offer, the altar and the stands before the box), off under automation, no pause and no input taken from other seats; screenshots (lit by the test; the dark comes with HA5): the Runekeeper asleep, after each hit, talking to one seat and to two at once.
- **HA5:** `tests/gameplay/feel/test_hub_dark.gd`: dark until pulse 3, the reveal riding ring 3's front by blocks and in three steps (Smooth), the carried lights out in the dark, the messages sent again after a restore (a machine joining after the reveal shows it lit at once, one joining between pulses shows that level with no ring), off under automation; `tests/gameplay/feel/test_awakening_rings.gd`: the drawn ring follows the live pulse's radius each frame; four seats hitting three times stay one awakening; ring 3's burst and every other mote source of the hub stay under `Feel.PARTICLE_LIMIT` at its peak; `test_sim_rules.gd` names nothing new; screenshots: beats 2, 5, 6, 7 mid-way and 9 (`shot_hub_awakening.gd`).
- **HA-R:** `tests/gameplay/feel/test_hub_runes.gd`: a rune's level from the ring uniforms (dim behind ring 1, half for ring 1's runes behind ring 2, flare at each front, rest after ring 3: worked out by the same function the shader mirrors) and from a walking wizard (climbing a frame a level to flare, lit and half by distance, a step down every 0.15 s, the highest level where two overlap); nothing lit by walking in the dark or before pulse 3, walking on after `awakening_level(3)` and not after 1 or 2; a restore at each level gives that rest look with no ring; `HubRunes.REACH` matches the three staffs' reaches; the twinkle on Feel's clock (paused, it holds); the sprite at the floor's place and size at each `ArtDetail`; the low-effects list drawing the same runes lit as the glow field says, never past 600; no allocation a frame over a minute of four wizards walking (the engine's object and memory counts steady, neither list past its size); changes no hash; `test_texture_upload.gd`'s scan still passes. Spells (answer 21): a shot's runes in its core colour's ramp at lit and half and the family's shadow from dim, white matched to Bone, a dark ramp to its light colour; the level-then-newer rule, and a walking stamp winning the texels it lights higher; a stamp climbing a level a frame (Smooth) and falling every 0.15 s; a trail unbroken behind a shot reached every few frames, and a reused slot (new `seq`) starting a new trail; each `RIPPLE_CUES` row ripples to its reach (1.5 times the size, capped at 96; 32 for size 0; 16 for a hit), a hit and a blast at one place ripple once, an unlisted cue ripples nothing, a ninth ripple takes the place of the one nearest its end, a ripple out of budget finishes its band next frame; nothing before the awakening, nothing from the Runekeeper's pulses, everything cleared by `awakening_level(0)`; **a storm of 1,000 shots and eight blasts** stamps at most 1,024 shot and 1,024 ripple texels a frame, drops spell stamps when its list is full and never puts a lit texel out early, keeps the walking trails whole (walking's list untouched), no allocation a frame over a minute of four wizards walking in that storm; the low-effects path's 600 in its order, tinted by colour; and the frame time in the PR. On a display (`xvfb-run`, `tests/smoke/renderer_shaders.gd`): `rune_field.gdshader` compiles and draws on the Compatibility and the Mobile renderer; screenshots on both: the field at rest, two wizards' trails, a fire bolt's trail and a blast's ripple (the colour index read on both renderers), ring 3 mid-pass, and the low-effects path beside the shader's; the hub's frame time and the web build's memory before and after, in the PR.
- **HA6:** the void's motes never over the island; hidden in the dark and shown after the reveal; `test_altar_seats.gd`; screenshots of the whole island lit (as mockup c).
- **HA7:** the music starts as ring 3 reaches the coast; the rune chimes' four-voice cap.
- **HA8:** the story validator on the new lines; the intro's last frame in the dark (a screenshot).

Run with each step that adds simulation content (HA2 to HA4, HA-C): `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd`.

## Fit with the design

- **Pillar 2 (nobody waits):** the dark gates nothing; any player's hit counts for all; the run's start is the door rule, as today.
- **Pillar 1 and "Surprising combos":** the arrival shows a spell meeting a body that answers it, and an answer that grows with each hit.
- **"Short loops":** under 3 s from death to a new run, tested from an `asleep` circle with nothing hit.
- **One game everywhere:** the hits and the pulses are simulation, the dark, the rings and the runes are drawing.
- **Readable chaos:** the dark lasts until the players act; in a fight nothing is dark (the Vaults are unchanged).
- **The art direction:** "spell shots are the one thing that glows" (DESIGN.md) holds for the shots; the hub's runes, rings and the circle glow as the hub's art already may (hub-rework.md, rule 6).
- DESIGN.md's hub line is rewritten in this PR at the owner's answer 9 (2026-12-03): the premade staffs behind the cheat code, no rack. The Runekeeper's speech stops nothing, so no-waiting rule 7 is untouched.

## The owner's answers (2026-12-03)

1. How dark: **(a) pitch black,** only the eyes and the rune on the Runekeeper's crook (since answers 12 and 18).
2. The first spell: **(b) keep the plain bolt;** the hub's RT staff is not changed.
3. What wakes it: **(a) any hit** (now the Runekeeper, for every one of the three hits).
4. The beam from above: **(a) none.**
5. The prop yard: "The chest code should give the staffs. They should not be in the hub." No rack of test staffs in the hub; the cheat code gives them (step HA-C). The Armory stays. (Then changed by the feedback, 10: no prop yard at all.)
6. The hole's lens: (a) a shader. (No black hole since answer 19.)
7. The chain's speed: (a) 0.12 s a hop. (No chain since answer 17.)
8. Added by the owner: the candle strings organic and winding. (No candles since answer 17; the runes' trails keep the winding.)
9. DESIGN.md's hub line: **(a) rewritten** as proposed (the owner chose it directly, 2026-12-03); done in this PR.
10. The feedback (2026-12-03): "I don't think it looks like I have envisioned. First of all, it should not have grass anymore. And the demo props should not be there. It needs an NPC, to kinda give a short intro of what the hub is and how to proceed." Done as "The ground", "What stands in the hub" and the NPC (now "The Runekeeper").
11. The ground: **"Just dark with some sparse motes"** ("The ground").
12. The NPC: **the Lamplighter.** "I like the lamplighter and its lore! The player could light it up as the first thing which awakens it and kicks off the story": it is the awakening's target (now "The Runekeeper"); its name and lore without candles is question 18.
13. The intro: **in full on every landing**, per seat and skippable by walking off; no save flag.
14. After the awakening: **full light** (ambient 1.0).
15. On the fourth version: "Can we add some 'magic rune' props scattered around and also lighting up." Done as "The runes" (since answer 20, "The rune field").
16. On the fourth version: keep warm candle pools under full light. (No candles since answer 17.)
17. On the fifth version: **"Try without candles. The runes can then turn on in like a pulse/ripple across the room. Like a pulse going out from the initial 'magic awakening' hit. And then when hit again, it pulses more, and after three hits it 'explosively pulses' and lights the hub."** Read as "The owner's words on the fifth version, as read"; done as "The awakening" and "The runes".

18. The NPC's name and lore: **(b) the Runekeeper**, a staff carved with the runes, its ember a glowing rune on its crook ("The Runekeeper").
19. On the sixth version: **no black hole in the hub** ("I'm not sure the black hole actually fits this game. I do want it as a new carrier though": the carrier is a separate design), and **the new run starter is a great rune circle** at the island's centre, dark at first, lit by the third pulse into a portal of light you step into, the stone's footprint and door rule kept ("The great rune circle").

20. On the seventh version: **"The runes are too big. The island is built from small runes. They light up when a player walks over them (after the hub has awakened). I think we need a better mockup. The graphics are not very good atm."** Done as "The rune field" (tiny runes all over, patterns round the places, lit by the rings and then by walking) and the mockups rendered in the game ("Mockups").
21. On the eighth version, asked "Will the runes also react to spells?" (2026-12-03): **yes: shots trail and blasts ripple.** Done in "The rune field" ("Spells light them too"): shots light the runes behind them in their element's colour, blasts and hits send a ripple ring through them, view only, hub only, under a fixed budget a frame; mockup h.

## Open questions for the owner

None.

## The questions (answered above)

(The options as they were asked; question 18, on the NPC's name, was (a) the Lamplighter, (b) the Runekeeper, (c) Old Tinder; the answers above are what holds. Question 8, on DESIGN.md's hub line, is answer 9; answers 8, 10, 15, 16 and 17 were the owner's own words.)

1. **How dark is the dark?** (a) Pitch black: only the eyes and the wick's one ember; the island, the edge and the void unseen until the dawn (the plan's pick). (b) Nearly black, the coast's magic seam faintly showing. (c) The black hole faintly visible too.
2. **The first spell:** (a) the hub's RT staff becomes a firebolt (the plan's pick). (b) Keep the plain bolt. (c) A one-off "spark" cast for the dark only.
3. **What lights the wick:** (a) any hit (the plan's pick). (b) Only fire.
4. **The beam from above:** (a) none (the plan's pick). (b) A faint beam at the dawn. (c) Kept from the start.
5. **The prop yard:** (a) a small clearing out of the way (the plan's pick). (b) Only while the cheat code is on. (c) Where it is today.
6. **The black hole's lens:** (a) a canvas shader with a painted fallback (the plan's pick). (b) Painted art only.
7. **How long the chain runs:** (a) 0.12 s a hop (the plan's pick). (b) 0.06 s. (c) 0.18 s.
11. **The ground:** (a) dark rock with void veins (the plan's pick). (b) Ash with old flagstones. (c) Cracked obsidian.
12. **Who gives the intro:** (a) the Lamplighter (the plan's pick). (b) A talking lantern on a post. (c) The black hole as a voice.
13. **When the NPC's intro plays:** (a) in full until heard once, then a short line (the plan's pick). (b) In full every landing. (c) Only on the first start.
14. **How lit the hub is after the dawn:** (a) dim and cool, ambient 0.62 (the plan's pick). (b) Full light, ambient 1.0.
