# The graveyard and the Last Mourner

**Status (2026-12-22): approved by the owner as a first version ("Good, build it"); being built step by step ("The steps").** The numbers are tuned once it can be played. The place and its boss are two halves: either can be built, or deleted, without the other.

**The pictures** are on the branch `shots/graveyard-plan` (not for merging). They were drawn by the real game from throwaway rooms, props and card lists, so the light, the shots and the beams are the engine's own. "What the mockups staged" below says what a script faked.

Card lists are in slot order, as in [boss-old-broom.md](boss-old-broom.md): modifiers and elements before their carrier. Pixels are the world's (the view is 640×360 of them). "Wizard" here means a player's staff, as in the code.

## Decided by the owner (2026-12-22)

1. **The second biome is a graveyard of fallen staffs:** tombstones, and broken staffs lying about and stuck in the ground.
2. **Its boss is the Last Mourner,** a big ghostly undead staff that hovers. The first staff to die from the fall. Nobody buried it, so it stayed as a ghost to bury everyone after it, and it has a grave ready for you.
3. **It is a bullet hell boss:** rotating beams and slow bullets, as a first draft.
4. **The fallen wake:** it raises broken staffs as turrets, each with a small pattern of its own. Players choose between breaking them and hitting the boss.
5. **Borrowed magic:** a raised staff has an element, which the boss's bullets and beams take on until that staff is broken. All raised staffs lend at once (18).
6. **Ghost form** at each phase change (twice): it fades and can't be hurt, and three glowing staffs hold it here. Breaking them stuns it, and it takes extra damage.
7. **Last Rites,** the finale: it pulls the broken staffs into a ring round itself for one last dense pattern.
8. **Tombstones are cover that breaks.** They block beams and bullets, crack and finally break, so safe spots run out. Players' spells break them too.
9. **It moves both ways:** a slow drift over the tombstones, settling in the middle for beams; and fading out and reappearing elsewhere, with a glow showing where.
10. **Density for one player is medium and builds up,** from sparse to dense, always with room to aim and cast. Shots are slow throughout.
11. **The music for this place** is the piece first written for the hub (`staff_graveyard`, in the game since PR #1492).


After seeing this plan and its pictures (2026-12-22):

12. **The fight:** "Good, build it".
13. **The look:** none of the first three picked. "It should look more ghostly and glowy".
14. **No new cards:** "Is this not simply orbit and nova? I agree that orbit on a beam should be reworked though. Currently it just turns the player, instead it should automatically rotate around the caster".
15. **No dark rim on enemies' shots:** "No rim".
16. **The look is D, the Shroud** (picked from the second round), and eight beams in the second phase is good.
17. **The camera stays as it is,** and does not stop at a boss room's edges: "No, keep today's".
18. **All the borrowed elements at once:** "The threads for enhancing the boss should all apply, and disappear 1 by 1 when broken". Every raised staff lends its element at the same time, and breaking one takes away only its own.
19. **A thread shows each loan:** a thin glowing line in the element's colour, from the raised staff to the boss. Only to be seen; it does nothing itself.
20. **Beams already burning change at once** when a staff that lends its element falls, not only new shots.
21. **Its movement is two relics' together:** "The boss uses a combination of both relics go achieve it's movement". The boss **wears two relics:** the vanish relic, an active one, and a rare passive hover relic, which a player can win by beating it. No enemy hovers or fades by a rule of its own.
22. **Its spells leave from its heart, under its cloak:** "Go back to casting from the center of the boss", and "It should also go below the head! So they come from the staff under the cloak". From the back: the staff, its beams starting at it, the cloak, then the hood, ring and face. They were hidden by the body at first ("Im not sure I like the fact that the beams comes from its center and is hidden by the body"), so they shine through the cloak in its colour, and are at full strength from its edge out. A wizard's orbiting beam starts at the staff's tip.
23. **Its entrance** (2026-12-22): "The last mourner staff should rise from the ground when a player comes near (center of the arena) and then its ghostly coat should materialize before the fight starts." Then its intro with its name and lines ("Yes, after the cloak"), then the fight. Built as any boss's data (`BossEntrance`, content/bosses/README.md): asleep with the tip of its ring out of the earth until a standing player is within 120 px of it; "Slower, more drama" (the same day, after the first clip): 7.1 s: a first tremor, a pause, the real shaking with the lanterns burning low; the bare staff rises; pale light seeps out of the graves, the tombstones and the broken staffs, streams along the ground into the staff and lights its ring; that light becomes its shroud, from the hood down; stillness; its eyes open, its first tear falls. Its portrait is "more ghostly": dark blue, the staff seen through the folds, a glowing edge. **Its death: "Yes, buried at last"**: the entrance backwards, as any boss's data too (`BossBurial`), 6.2 s: its eyes close, its shroud comes apart from the hem up and its light sinks into the ground, runs out to the graves and is gone; its ring goes dark; the earth opens, the bare staff sinks, the earth closes. The fight is over the moment it dies; what it drops lands beside its grave. After it: **"Leave a grave behind"** (the owner, the same day): once the earth has closed, its own stone rises where its staff sank (`BossBurial.leaves`), a little finer than the others, its broken ring carved in it and one small light at its foot; it stays for the rest of the run.

**Settled by the orchestrating session,** not the owner: `staff_graveyard` is the boss's music, and the rooms get a calm track later; the Lower Vaults stay the crypt; the story is as written below; the finale's name is never shown in the game ("Last Rites" is also a church's word).

Everything below is **proposed** in its details.

## The fight in short

| Phase | Health | What it asks |
| --- | --- | --- |
| 1. The Vigil | 100 to 65% | Can you walk with a turning beam and step through a ring? |
| Ghost form | at 65% | Who breaks which holding staff? |
| 2. The Waking | 65 to 30% | Break the staff that lends the element, or hit the boss? |
| Ghost form | at 30% | The same, with fewer tombstones |
| 3. Last Rites | 30 to 0% | Which staff do you break to open a way in? |

## Part 1: the biome

### How it joins the world

- **A new biome, `graveyard`,** takes the place of the crypt's rooms in the run's second level: `content/runs/crypt.tres`, level `deep_vaults`, `biome = &"graveyard"`. The level's id stays, because tests name it. Its shown name becomes "The Graveyard".
- **The way in** is as today: the boss's hall of the Vaults has the main join, barred until that boss falls. The Vaults' bridge ends at the graveyard's `rest` room.
- **The Lower Vaults stay as they are:** the crypt again, deeper, as the third level. The flag `world_lower_vaults` is still earned when both bosses of a world fall, so saves keep working with no change. Today the Vaults and the Deep Vaults are guarded by the same boss, the Old Broom; with the Mourner in the second, the two fights differ.
- **It needs a lot of rooms.** A level lays 20 to 28 rooms, and each needs a template of its biome (`Registry.piece_shapes`). A template may stand four times, once in each mirroring. Beside its fight rooms it needs a rest, a boss's hall, a shop, a Spellmerger, a fountain, treasure, a challenge, a lair, puzzles, a secret room, the pocket rooms, walkways and seams.
- **So one general piece comes first: a biome may borrow another's rooms** (`MapRules.borrows`, a list of biome ids). The graveyard starts with fight rooms, a rest and a boss's hall of its own, and borrows the crypt's special rooms as old vaults opening off it. Each can be replaced later by one of its own, a small PR each. The borrowed lair needs a mini boss of this biome, so the Bound Three list `graveyard` too.

### What it looks like

Picture 01 is a fight room, 02 and 03 the boss's arena.

| | Reused | New |
| --- | --- | --- |
| Ground | `grave_turf` (its own grass: the hub's `turf` is another green) and `grave_earth` (paths, worn patches), edge `crypt_edge`: islands of meadow hanging in the dark, as the crypt's slabs do | none |
| Light | the spell light and the crypt's kind of `shade`, colder. Planned at `ambient` 0.62 to 0.66; now 0.55, the owner's pick of three (2026-12-22, "Darker and moodier": clearly darker) | an iron lantern with a cold flame, its light falling off softly; dim moonlit pools; bodies drawn brighter than the floor (`RoomBase.body_lift`), so they stand out more than in the crypt; no tint of a room's kind (`RoomBase.kind_tint` 0), or the hall's blue would turn grey under a boss's red |
| Mist | `RoomMist` with new numbers: thick at the edges, thin drifting sheets over the middle, a cold blue | none |
| Weather | the mist's drift, the air's motes | a few dead leaves in the air (a `MoteKind`). No rain: it would hide small shots |
| Props | how a pillar cracks in stages (`crypt_pillar_states.tres`) | a tombstone in three shapes: a round top, a cut slab, a carved staff ring. **No crosses** (docs/STORY.md: no real-world religion) |
| Decor | rubble | broken staffs lying, leaning and stuck, stumps, open graves with a heap of earth, a bent iron fence, a bare tree |

- **A tombstone** has 100 health, a body of 22×34 and ground of 24×10. It blocks shots, beams and feet, shows cracks at two thirds and one third of its health, and ends as rubble that blocks nothing.
- **An open grave is flat decor.** It never drops a wizard: a hole in a bullet hell floor would be a second thing to watch.
- **Any stuck staff might be a foe.** Most in a fight room are only decor. A Fallen Staff among a room's enemies rises from the ground (the `rise` spawn style) looking just like them, so the boss's trick is taught before the boss.

### Rooms

- **Eight fight rooms** to begin with: 704×416 to 960×576, two or three sockets on the 32 px grid. Each is one idea: a path between rows of stones; a fenced plot with a gap; three open graves in a ring; a tree in the middle; a long lane; a crowded corner and an empty one; two plots joined by a neck; a round clearing. With four mirrorings each that is 32 places, enough for a level's fights.
- **A rest room** with two sockets at least, quiet: one lantern and a row of four old graves, in the ordinary tombstones' three shapes. (Planned as one bench-high slab and small graves with the names worn off; neither has art of its own yet.)

### Enemies

Existing ones that fit, by adding `graveyard` to their `biomes`: **Bone Husk, Bone Scepter, Tomb Cudgel, Crypt Mite, Rime Crook, Storm Fork**. The Cinder Rod, Spitter and Splinter stay in the crypt, so the two places play differently.

New, each a folder of its own:

| Enemy | What it does | Cards |
| --- | --- | --- |
| **Fallen Staff**, three folders: fire, frost, storm | A broken staff that rises and stands still. Each has a small pattern of its own. Fire: a slow bolt at you and one behind. Frost: a fan of three at you. Storm: a ring of eight. 20 health | `mirror · bigger · slow · fire · bolt`; `plus_two · bigger · slow · frost · bolt`; `nova · bigger · slow · lightning · bolt` |
| **Grave Lantern** | A lantern on a crook. Drifts behind the others and mends them. Break it first | `homing · mend · bolt` |
| **Pallbearer** | A slow heavy one carrying a slab before it, which blocks shots from its front | a Shield card kept up, and `heavy · hammer` |

The Fallen Staff comes first, since the boss needs it. The other two are later and optional.

### Sound

- **Music:** `staff_graveyard` is dramatic, so it is the boss's. The rooms have a quiet relative of it, `graveyard_rooms` (picked by the owner, 2026-12-22): one voice far off, the Mourner's, has the boss's melody in pieces, and a second layer, `graveyard_rooms_fight`, joins while a room's fight is on. Both are the layers of `content/rooms/graveyard/graveyard_music.tres`, `stacked`.
- **The Last Mourner's own sounds** (`audio/sfx/mourner_*`): a ghostly old staff that mourns, and buried wood, stone and earth. The one far voice of `graveyard_rooms` is its voice, and sings the first notes of its melody as its shroud forms. Everything is in D minor, as its music is.
  - **Its entrance,** each cut to its beat and died away in the pause and the stillness: `mourner_wake`, `_quake`, `_rise`, `_seep`, `_light`, `_cloak`, `_eyes`, `_tear`; its intro: `mourner_intro_dark`, `mourner_intro_reveal`.
  - **Its burial,** the entrance undone: `mourner_rest` (its eyes close), `_unravel` (its voice goes back down the melody), `_return` (the notes of the light, stepping down), `_dim`, `_open`, `_sink`, `_closed` as the earth shuts, and `_grave` as its tombstone comes up, a bell under it: the last sound of all. The blow that ends it sounds as any enemy's death does.
  - **Its attacks' warnings,** a sound of its own for each, as their order is random and the sound is how a player learns them. Each is another kind of event, so two at once are told apart: `mourner_knell` (a small bell once), `_wheel` (Pinwheel: an iron wheel's teeth, quickening), `_lament` (its voice, the only one sung), `_breath` (Last breath: air drawn in and let go), `_threads` (plucked strings), `_lights` (Watch-lights: two clear notes, then both), `_sheet` (Winding sheet: cloth whipped out), `_toll` (the great bell, three strokes), `_wreath` (dry twigs), `_seeds` (Grave seeds: three things pushed into earth). A staff names its own as `wind_cue`, which plays in place of the plain `wind`: so each of these cues also shows what `wind` does (the lane, the ring closing in).
  - **Made for the fight, each with its cue, waiting for the step that plays it:** `mourner_vanish` and `mourner_appear` (fading elsewhere, GY14), `mourner_thread` (a holding staff breaks and its thread snaps, GY14), `mourner_fall` (the last one is gone and it drops, stunned, GY14).
  - **Still to be made, when their timing is settled:** going into ghost form and coming out of it; the staffs raised over 2 s and a thread tied; Last Rites: the ring sliding in, turning and firing. The bolts and beams are players' cards and sound already.
  - **Its fight's music** is `staff_graveyard`, to be handed to the fight in GY15. It starts once the intro is over (never while the boss lies asleep). Today it is one layer, so a phase (`EnemyPhase.intensity`) has nothing to raise: it needs layers that follow the phases (the Vigil held back, ghost form nearly only the voice and piano, the Waking all of it, Last Rites the choir on top), stacked, so a change of phase never restarts it. Not built before GY10.
- **Ambience:** a low wind, a far bell heard now and then, wood creaking, the lantern's chain. No birds.

## Part 2: the boss

### The body

- About 56 px wide and 88 tall, hovering 8 px over its shadow: small enough to stay in view under its own health bar (see "What today's camera shows"). Its heart, where all its spells start (22), is 42 px over its shadow, its face 77. Hurt circle 22 px. The shaft is snapped, its pieces floating in line.
- **The look: D, the Shroud** (pictures 20). A spirit made of light, see-through and lit from inside. A hood, and in it a sad face looking out through the broken ring of its staff, with tears of light falling. Its hem comes apart into wisps, the broken pieces of its staff float inside it, its glow falls on the grass and stones, and afterimages trail it. In ghost form its light goes out, and the broken staff and a torn outline are left. Nothing about it reads as a demon.
- 1,000 health for one player and 0.7 of that more for each other player (the Old Broom: 900 and 0.7). `spell_scale` 1.5, mass 20 so nothing pushes it, `stagger = &"boss"`.

### The cards

All of them exist today. Orbit on a beam was reworked for this first (GY1, #1498): the beam goes round its caster by itself, whatever the caster aims at, and cards that change speed change how fast it goes round. It starts where any other beam of its caster does (a wizard's staff tip, the Mourner's heart) and turns round that, so a 240 px beam reaches 240 px from it.

- **The slow turn is Orbit with two Slows.** Orbit alone turns a beam 120° a second. One Slow (×0.3) makes 36°, still much faster than anyone walks at a beam's tip. Two make 10.8°, which everyone can outwalk.
- **Two Slows also make a beam live long:** 3 s × 3 × 3 = 27 s. The rhythms below count on it: long turns with a rest between them.
- **How many beams:** Mirror gives two and Nova eight, at 0.6 of the damage. The fight uses two, then eight. Mirror with Plus Two gives six, in two tight fans which nobody can stand inside, so it is left out.
- **No even pace is needed.** Every shot leaves at 2.2 times its speed and ends at 0.2. I first evened that out with a card. Without it the patterns hold just as well (see "Fairness"), and it looks livelier: a ring bursts out, then hangs like embers.

### Phase 1: the Vigil

Picture 05 is the warning, 06 the attack. It settles at its **resting place** for beams, midway between the sides and 64 px from the south edge, and drifts at 30 px/s when no beam is out.

| Attack | Cards | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Watch-light | `mirror · slow · slow · orbit · beam`: two beams, opposite, 240 px long, turning for 27 s | 1.2 s | a thin lane where each beam will be | 8 s, in which it drifts or fades elsewhere | Walk the way it turns; you are faster. Or stand behind a stone |
| Knell | `nova · bigger · slow · bolt`: a ring of 8 | 0.4 s | a bell tone, the gem glows | about 2.4 s | Step through a gap |

`nova` makes its carrier's wind-down three times as long, so a bolt's 0.35 s becomes 1.2 s with Bigger. That is half of the 2.4 s, and the plan's rhythms count it. Each cast of a Nova is also turned a little from the last by the engine, so rings in a row make a slow spiral with no work.

### Ghost form (twice)

Picture 08. At 65% and at 30% it fades, stops casting and can't be hurt. Three stuck staffs light up, each tied to it by a line of light (the same thread the raised staffs lend by, GY12).

- Staffs already raised fall apart as it starts, and no beam or bolt of the boss's is left: this is the breather.
- Each holding staff has 60 health for one player, stands on open floor and is rooted (mass 20).

| Attack | Cards, on each holding staff | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Three small patterns | each its own (see "Enemies"): one is fire, one frost, one storm | 0.5 s | its gem flares | about 2.5 s, the three out of step | Side-step the bolt or the fan; walk through the ring |

- When the third breaks, the boss falls to the ground **stunned for 4 s and takes half as much damage again**.
- **No soft lock:** after 30 s the lines snap by themselves and it comes back with no stun. The staffs are never placed behind a stone or in a corner.

### Phase 2: the Waking

Picture 07, moving in 11. Three Fallen Staffs wake, one at a time over 2 s, one of each element. Each lends the boss its element, all at the same time, along a thin glowing thread in that element's colour. Break one, and its thread and its element go at once, from the beams already burning too; break all, and its magic is plain until it raises more, 12 s later. With more players two staffs may lend the same element: it counts once, and stays until both are broken. The raised staffs fire the same small patterns as in ghost form. A broken one falls back into the grass as a lying staff, which can be raised again, so they never run out.

| Attack | Cards | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Eight lights | `nova · slow · slow · orbit · (elements) · beam`: eight beams, 240 px long, turning for 27 s, and the other way next time | 1.2 s | a lane for each beam, leaning the way it will turn | 10 s, filled by the Spiral and the Shroud | Pick a gap and walk with it |
| Knell | the Vigil's, with the element | 0.4 s | a bell tone, the gem glows | about 2.4 s, while the beams turn | Step aside within your gap |
| Spiral | `faster_casting · nova · bigger · slow · (elements) · bolt` | 0.2 s | the gem's glow | about 0.8 s, for 6 s, only while no beam is out | Side-step a little with every ring |
| Shroud | `plus_three · plus_three · bigger · slow · (elements) · bolt`: a curtain of 7 across 30° | 0.6 s | a lane | about 4 s, only while no beam is out | Go round its end |

- **(elements)** is a free slot for each of the three, one to three filled at a time, so each of these lists needs three.
- **What an element changes:** only what the element's card does today. Fire burns, frost chills, storm chains. How the three work together on one shot, their reactions included, is **to be measured** (GY12). **Frost is the hard one:** a chill takes 40% of a wizard's speed, and three in a row freeze them for a second, which a beam does in under half a second. That is why no beam here has a Reach card (see "Fairness"), and why a frozen wizard is only ever passed over, never followed.
- **Its own magic hurts its own staffs.** No spell in the game takes sides, and the mockups showed it at once. I would keep that: it is fair, it is funny, and a clever player can lure a Shroud onto a staff. But eight beams would break a raised staff in about 17 s with nobody's help. So raised staffs stand at least 285 px from its heart, well out of the beams' reach: three at each side of the arena, 63, 138 and 213 px from the floor's north edge and about 20 px from its side (the pictures show them nearer).
- **How it moves** is the two relics it wears (decision 21), the same ones players wear: the active **vanish**, which moves by the rules of a walk, and the passive **hover**, which crosses props and pits. Together they give the settling and drifting over stones, and the fading and reappearing. Its wisps and its shroud coming apart are its own look, not the relics'.
- **The hover relic is its prize:** Trailing Hem, very rare, laid where it falls about one win in four, on top of its normal rewards (the owner, 2026-12-22), and found nowhere else.
- **Fading away** (phases 1 and 2): between patterns, it uses its relic, the Glimmer Cape, whenever that has recharged (12 s): it comes apart over 0.35 s, drifts as glimmers for 1 s to where it will be, and comes together over 0.35 s. The numbers are the relic's, the same for whoever wears it (the owner, 2026-12-22: no exception for the boss). Never within 96 px of a wizard, never with any wizard more than 64 px below its feet (nor does it drift so), and it cannot cast for 0.5 s after.

### Phase 3: Last Rites

Picture 09. It settles at its resting place and stays there. The eight nearest broken staffs, standing or lying, slide in and circle its heart at 92 px, 20° a second, over two seconds. That closes the narrow strip south of it, so the fight is from the two sides and the north. The arena holds twelve; should fewer be left, the rest rise from the ground.

| Attack | Cards, on each ring staff | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Last Rites | `plus_two · bigger · slow · bolt`: a fan of three, straight outward | 0.5 s | the gem flares, one lane outward | 1.8 s for each staff: every second one fires, then the others 0.9 s later | Stand between two fans, and walk along with the ring as it turns |

- **The ring fires, not the boss.** I first had the boss fire a ring of sixteen from the middle. In the mockup its own staffs stopped more than half its bolts, and they would stop its beams the same way.
- **It reads and it is a choice.** The ring shields the boss from most shots. Break one staff and there is a hole in the pattern, and a way in for your spells. Break them all and it is stunned for 4 s, as after a ghost form, and then raises the ring again with half as many. That goes on until it falls, so it never hangs there harmless.
- **The ring's bolts have no element.** With mixed ones, neighbours set off reactions on each other.
- **No beams here,** so nobody has to read two things at the densest moment.

### Checked against the engine

Every list in the phases was compiled by the game's own staff compiler, with only cards that exist and at most one element, and none wastes a card. With all three elements in a list this is to be checked again. All but the Shroud were also cast in the running game, with Orbit's turn set by hand to what its rework gives now. `ModifierBase.RULES` asks Orbit for a projectile, an object or a ray (a beam is a ray), and asks nothing of Nova or Mirror. **Not proven: the AI choosing these by itself.** In the mockups a script said when to cast. Since GY1 the AI knows how far an orbiting beam reaches. Slow and Bigger are plain numbers. No list uses a trigger, so `TriggerBase.NEEDS` does not come in.

**What existing cards cannot make:** exactly four beams; a beam that turns the other way; a straight wall of bolts side by side (the Shroud's curved curtain is as near as it gets, and I would not build more for it).

### General engine pieces

None of these knows this boss. Each works for any enemy, by data.

| Piece | What there is today | What it needs |
| --- | --- | --- |
| **Waking a prop** | `EnemyAdds` places at a `RING` or at `SPAWNS`, all at once; `rise` is a spawn style; waves come by a fixed clock | A third place, `AT_PROPS`: an add takes the place of a prop with a given role, and the prop goes. With no such prop left it falls back to the ring. An entry says which props: those of one role, or the nearest first. A fallen add may leave its prop behind, lying, so they never run out. Also a gap between one add and the next, and a wave that comes so long after the last add fell |
| **Adds with their own numbers** | An add is an enemy's id, with that enemy's health and staffs | An entry may say its health, its share more for each player, and its card list. So one Fallen Staff serves in rooms, as a raised, a holding and a ring staff |
| **An element lent** | A phase's `staffs` are fixed. The staffs can be rebuilt mid-fight already, for a changed spell size | An add's entry says `lends`, an element card; the caller's staffs that have a free place for it are built again with it, until that add is gone. Several lend at once, each its own; one that ends is taken from live beams too; a thread between the two bodies shows it, one general piece that ghost form's lines use as well |
| **Held by others** | `Health.invincible`, always on or off; `Health.protect(seconds)`; a phase's `transition` | `EnemyPhase.held_by`: can't be hurt while that adds' entry lives, then a daze. After so many seconds the holders crumble by themselves, with no daze. The same daze can also follow an entry that only surrounds it and leaves it open to harm (Last Rites) |
| **Extra damage while dazed** | The daze (2 s, from the stagger meter). No damage factor | `StaggerRules.dazed_damage`, a daze's length, and how much more a dazed body takes; both given by the phase that asks for the daze. An ordinary daze from the stagger meter stays as it is, 2 s and no extra |
| **Circling a body** | Orbit is for spells only | `EnemyAdds` with a circle: a radius and a turn speed. The add slides from where it rose to its place on the circle, then is moved along it every step |
| **Drifting over props** | Every body walks round a prop's ground | A passive relic: its wearer's walk passes over props' ground and pits, never over a wall: Trailing Hem (`EnemyBase.relics`). An enemy wears relics as a player does; none hovers by a rule of its own |
| **Staying in view of those below** | An enemy goes where its profile's range and leash allow | A number on its profile: how far below its feet a foe may be, at most, where it drifts or fades to. When a foe goes below that, it moves toward them |
| **A resting place** | An enemy keeps its range from its foes; a leash keeps it near a body | A place in its room, as a share of the floor, where its profile says it goes and stays: for one of its staffs' casts, or for a whole phase |
| **Fading elsewhere** | Teleport goes 96 px at once, with `vanish` and `appear` looks. A leap's landing shows a ring | The boss wears the relic Glimmer Cape (`EnemyBase.relics`; the owner, 2026-12-22): it fades out, and steers a glow to where it comes back, by the rules of its own walk, over props and pits while it hovers. Its profile says only how it uses it (`AIProfile.relic_plans`: how often at most, how far from every wizard, how far any may be below, the quiet after) |
| **A beam that circles starts where its caster's spells do** (done) | It started 36 px out from its caster's middle, a wizard's too, and so seemed to come out from behind a big body | It starts where any other beam of its caster does and turns round that point; a body's scene says where that is (`hand_offset`, `staff_reach`). What of a body lies over beams, and how much of their light it lets through, is data too (`BodyPart.over_beams`, `SpiritBody.lets_through`) |
| **A turn the other way** | `Orbit.drift_of` counts only a strength above 0 | A sign on the sweep, given by the cast: a new yes-or-no on the enemy's staff makes every second cast turn the other way |
| **A lane for each copy** | Only one lane shows, along the aim, for a mirrored or a Nova's beam (seen in the mockups; the comments in `lanes.gd` say an orbit shows none) | A lane for each copy of a beam, eight at most, a little arrow at its end the way it will turn. A ring of bolts shows none: it has the gem's glow |
| **A phase that clears the air** | A live beam has its own life, here up to 27 s | A phase may end its body's live spells as it starts, and crumble the adds of the phase before |

**Already there, so not built again:** phases by health, a new profile, stats and look per phase, adds with counts per player, the boss's bar and intro, music by phase, the stagger meter, boss lanes (on by default), breaking props in stages, one staff's cast overlapping another's.

## Fairness and co-op

**To be measured again with all elements at once** (decision 18): the numbers below were read with one element at a time. Damage in the Waking, how fast a chill builds to a freeze and the reactions are the ones to watch.

A wizard's hurt circle is 8 px, and they walk 90 px/s. Speeds, sizes and counts of shots were read from the running mockups, and damage from the compiled spells. "Power" is the boss's damage multiplier (`ActorStats.power`); it is 2, as the Old Broom's is.

**Beams.** They turn round its heart, so distances are from there. At 10.8° a second a beam's tip, 240 px out, moves 45 px/s, and nearer in it is slower. **Walking always beats it:** 90 px/s, or 54 when chilled. A Reach card would make it 384 px and 72 px/s, too fast for someone chilled, so it has none. With eight beams the space between two is 78 px at 100 px from the heart and 157 at 200; the beam and the wizard take 28 of it, which leaves 50 and 129 free.

**Rings of 8.** The bolts are 12 px in radius and leave at 123 px/s, are slower than a walk from about 80 px out, and hang almost still at 200 px, where they end. The free gap is what is left between two bolts' edges once a wizard's own 16 px is taken off:

| Distance from its heart | Between bolts | Free gap |
| --- | --- | --- |
| 80 px | 63 px | 23 px |
| 120 px | 94 px | 54 px |
| 160 px | 126 px | 86 px |

**The spiral** sends such a ring every 0.8 s, and the engine turns each by about 28°. Someone who stood in the middle of a gap at 150 px finds the next ring's bolt 14 px from them and needs 20: a step of 6 px, with time to walk 72.

**All of it together.** I worked out, step by step, how much of the floor between 45 and 190 px from its heart a wizard can go on standing on without ever being touched. This is the least it falls to, for a wizard who is chilled the whole time:

| Pattern | Floor still safe |
| --- | --- |
| Knell alone | 81% |
| The Vigil: two beams and Knell | 74% |
| Spiral alone | 63% |
| The Waking: eight beams and Knell | 54% |
| Eight beams and the spiral at once (not used) | 32% |

It counts the arena's edges, but leaves out the raised staffs' bolts and tombstones, and it knows only what can be walked, not what a person can read. With an even-paced bolt the numbers are the same within three points.

**Last Rites.** The ring's staffs are of an ordinary size, so their bolts are 8 px in radius. The fans start 92 px out, so at 150 px from the boss each covers about 12° of the circle. Counting both halves of the ring, eight fans, about 33° stay free between two: some 54 px once the bolts and the wizard are taken off. That lane turns with the ring, at 52 px/s there. If it proves too kind for a finale, the fans become five bolts.

**How far bolts reach.** About 180 px, and the beams 240, so the two far sides of the arena, 64 px each, are quiet in the Vigil. That is on purpose: somewhere to breathe. In the Waking raised staffs stand there. If it is still too easy, the spiral gets a Reach card (290 px).

**The arena** is 672×352, low and wide, with a floor of 608×288. The Old Broom's is 832×512. Its size and the resting place come from the camera.

### What today's camera shows

The camera centres on the wizard, or on the middle of the box round them all, and shows 640×360. The boss's health bar covers 260×24 px at the top middle, each player's panel 138×56 px of a corner. So a wizard far below a boss has it under the bar, while one far above it has only the picture's lower edge to fear, 180 px below them. That is why this boss rests low in its arena, and is less tall than first drawn.

I worked out what is covered from every place a wizard can stand, with the boss at its resting place, and checked four of them in the real game (pictures 30 to 33):

| | First arena, 704×384 floor, boss 116 px tall in the middle | This arena, one player | This arena, all four standing together |
| --- | --- | --- | --- |
| Nothing of it covered | from 47% of places | from 84% | from 72% |
| More than half covered | 33% | nowhere | 6% |
| Its heart covered | 35% | 3% | 11% |
| Its face covered | 44% | 2% | 8% |
| Worst place | all of it | 45% of it | 98% of it |

- **What is left is the far south corners,** where a player's panel covers its head, **and the far north edge,** where the picture ends at about its heart. The bar itself covers at most the top 3 px.
- **No warning a wizard needs is ever under the bar.** The picture is centred on them, so a lane, a landing glow or a bolt that threatens them is near the middle of it. What the boss itself tells (its heart's flare before a cast) also has a sound. The flare lights the ground round it, 150 px each way, so it is seen from the corners too.
- **Four players don't split the screen.** It splits only when the box round them is wider than 704 px or taller than 354, and this floor is smaller than that. When they spread out, the picture's middle is the box's, which hides less than the last column: that is its worst case.
- **While it drifts or fades elsewhere,** it picks places at most 64 px above the lowest wizard, and drifts back south when one walks below that. It is slower than they are, so its head can be under the bar for a moment; it casts no beams then.

**Tombstones.** Eight. A pass of a beam over one takes about 1.2 s at 150 px. One of the Vigil's takes about 32 of its 100 health, so a stone hides you for three passes and falls in the fourth, near the end of the phase. One of the eight takes about 19, every 4 s, so a fresh stone lasts about one turn of them. Knell and the wizards wear them down too. **No stones left is no soft lock,** since every pattern can be walked. They don't come back.

**Readability** (picture 10, four players casting):

- It holds up. A wizard's frost bolts and the boss's borrowed ones have the same colours, and stay so (decision 15). What tells them apart is size, 12 px in radius against a wizard's 5, and pace: the boss's hang, a wizard's dart. The first playtest with four checks that this is enough.
- Nothing that matters stands in the arena's corners: no holding staff, no raised staff, no landing within 140×60 px of one. A wizard sent there would lose sight of the boss.
- Ring bolts are small. They are the thing to look at, so they are drawn at their true size and brighter than any mote near them.

**For more players:**

| | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| Health | 1,000 | 1,700 | 2,400 | 3,100 |
| Raised at a time | 3 | 4 | 5 | 6 |
| Holding staffs | 3 | 3 | 3 | 3 |
| Their health, and a ring staff's | 60 | 100 | 140 | 180 |

The boss's own patterns never get denser with more players: the same gaps must hold everyone. More comes from more staffs. In the mockup four wizards broke a 60-health staff within 5 s, which is why that number grows. A holding staff is always three, so a group can split up and nobody has to wait.

**Damage,** at power 2: a ring's bolt about 8 of a wizard's 100, a beam 4 every 0.15 s in the Vigil and 2.4 with eight (without the elements' own). Standing still while one crosses you costs about 26 or 16.

**Length:** I aim for 3 to 4 minutes, about 80 s a phase and 15 s a ghost form. That is a wish until it is played: the health is tuned to it, not the other way round.

**Accessible by sound and shape:** every warning is a shape on the floor and a sound, never a colour alone.

## What it costs

| Moment | Shots alive | Beams |
| --- | --- | --- |
| The Vigil | 8 to 16 | 2 |
| The Waking, one player | 35 | 8 |
| The Waking, four players casting | 40 | 9 |
| Last Rites | 32 (48 with nothing in their way) | 0 |
| **Worst I can work out** (an estimate)**:** the Waking with six staffs, a Reach card and four players' busy builds | about 200 | 12 |

The first four rows are from the mockups (the Vigil's 16 is two rings at once). In the Waking's, the beams turned while the spiral fired, which the fight itself does not do. The manager holds 1,000 shots on the web and 6,000 on the desktop, and a step with 6,000 takes about 1 ms ([shot-scale.md](shot-scale.md)). So shots are no concern. What costs is hits, and a beam hits every 0.15 s but stops at the first thing it meets: eight beams make at most 53 hits a second. **The mist and the lights are more likely to cost a slow machine,** so the arena is measured in the benchmark before it ships.

## The story

**Where it meets canon, and what I would write.** Every dropped staff lands on the Landing, and in every run the players' staffs land there alive. The Runekeeper was dropped "long before anyone else" and stands there still. So the fall cannot be deadly as a rule. What fits: *nearly* everyone survives it, the Mourner was the first who did not, and the Runekeeper, dropped before it, simply landed better. It also makes the stakes real, as canon asks: some did not get up.

**Canon to add to docs/STORY.md** (step GY15), in the list of places and the list of bosses:

> - **The Graveyard** (below the Vaults): where the staffs who did not survive the fall are buried. Most staffs land badly and get up again. A few don't, and are carried down from the Landing by the first of them. There are more stones than anyone likes to count, and the grass is very well kept.
> - **The Last Mourner** (the Graveyard's boss): the first staff to die of the fall. Nobody had thought to bury anyone yet, so nobody did. That is its grudge. It stayed, as a ghost, and has buried every one since, properly, with a stone. It thinks it means well. It has a grave ready for you, and it is not used to being told you are not finished with being alive.

**Its lore line** (47 characters): *Nobody buried it. It has a grave ready for you.*

**Its intro,** three lines of at most 60 characters:

> "You fell a long way. You must be tired."
> "I have dug you a good one. It faces the light."
> "Please. Lie down."

And when it is beaten: its light sinks into the last open grave, the raised staffs lie down again, and somebody has put up a stone. It got what it wanted.

## The steps

Small PRs, each with its tests. A step can start as soon as what it needs is merged. (There is no GY3 or GY4: they were the held camera and the rim, which the owner turned down.)

| Step | What | Needs |
| --- | --- | --- |
| **GY1** | Orbit on a beam reworked: it goes round its caster by itself, and speed cards, two Slows included, change how fast; the AI sees how far it reaches. **Done, #1498** | nothing |
| **GY2** | For orbiting beams: a lane for each copy; every second cast turning the other way; every body they pass is hit. **Done, #1512** | GY1 |
| After GY2 (done) | An orbiting beam starts where its caster's other beams do; the Mourner's shine through its cloak (decision 22) | GY2, GY9 |
| **GY5** (done) | The tombstone and the graveyard's decor | nothing |
| **GY6** (done) | A biome that borrows rooms (`MapRules.borrows`; gameplay/run/README.md, "Borrowed rooms") | nothing |
| **GY7** (done) | The three Fallen Staffs, playable in the crypt's rooms at once | nothing |
| Before GY8 (done) | Light, shade and air follow the biome you stand in (by GY6's session) | GY6 |
| **GY8** (done) | The graveyard: a rest, a boss's hall and eight fight rooms, light, mist, ambience; the run's second level points at it. The six existing enemies, the three Fallen Staffs, the Old Broom and the Bound Three list it. The boss's hall is 672×352, with eight tombstones and twelve broken staffs as props, with roles of their own: six at the sides to be raised (four players' worth), three on open floor to hold, three more; the ring takes the nearest eight of them all | GY5, GY6, GY7, the step above |
| **GY9** (done) | The Mourner's body and look (D, the Shroud), the owner reviewing it alone: `content/bosses/last_mourner/`, a `SpiritBody` (gameplay/actor/README.md), which comes apart as GY13's fade says | nothing |
| **GY10** | The Vigil: the boss playable, one phase, in its hall; the Old Broom leaves the graveyard's list. With it, the general limit on how far below its feet a foe may be ("Staying in view of those below") and the resting place. Until GY14 it walks round stones and doesn't fade elsewhere. It lies asleep until a player is near (decision 23), so the playtest's bots must walk up to it | GY1, GY2, GY8, GY9 |
| **GY11** (done) | Adds: waking a prop and leaving one behind, their own numbers, an element lent, circling a body | nothing |
| **GY12** (done) | Phases: held by others, extra damage while dazed, clearing the air; the thread between two bodies; several elements lent at once, and measured | GY11 (both change `EnemyPhase` and how its adds are counted) |
| After GY12 (done) | A loan that ends changes beams already burning (by GY11's session) | GY2, GY12 |
| **GY13** (done) | Moving: hovering, fading elsewhere | nothing |
| After GY13 (done) | The two relics: the active vanish and the rare passive hover, for players and enemies alike, in place of GY13's enemy-only hover and fade; the boss wears both, and the hover relic is won by beating it | GY13 |
| **GY14** | The Waking, ghost form and Last Rites; hovering and fading elsewhere turned on, in the Vigil too: its data's `relics` name them (`trailing_hem`, `glimmer_cape`), a `RelicPlan` in its profile says how it uses the vanish, and `relic_drops = {&"trailing_hem": 0.25}` makes the hover relic its prize | GY7, GY10 to GY13, the two relics |
| **GY15** | Sound (the entrance's and the intro's are in; the rest: "Sound" above), music, canon in docs/STORY.md. `staff_graveyard` leaves `WAITING_MUSIC` in `tests/sound_room/sound_names.gd` | GY14 |
| **GY16** | A playtest and tuning with the owner; the benchmark | GY15 |
| Later | The Grave Lantern, the Pallbearer, special rooms of the graveyard's own, a calm track | GY8 |

**What can run side by side:** first GY2, GY5, GY6, GY7, GY9, GY11 and GY13. Then GY8 after GY5, GY6 and GY7, and GY12 after GY11. Then GY10, GY14, GY15 and GY16, one after the other.

**The two halves stay apart.** The boss names no room: its `biomes` lists `graveyard`, and without that place it can list `crypt`. With no staffs to wake it raises them in a ring round itself, and with no tombstones it is harder but fair. The Fallen Staff is an enemy of its own that both use and neither owns. The graveyard names no boss: if the Mourner goes, putting `graveyard` back in the Old Broom's list is the whole repair.

## What the mockups staged

Real: the ground, light, mist, tombstones and their cracks, every bolt and beam and its hits, the raised staffs' own casts, the four wizards' spells, the HUD. A script stood in for what is not built:

- it said when each staff cast, and held the boss, the wizards and the raised staffs in place and unhurt; the ring was moved by it
- in 02 to 13 and 20 to 22 the camera was held to the room and the arena was larger, as first planned (picture 03 is zoomed out by hand). 30 to 36 have this plan's arena and today's camera
- **05 to 11 were made before decision 14:** they show stand-in cards, with an even pace for the bolts and four beams in the Waking. The Waking now has eight. `12_waking_eight_beams.png` and `13_vigil_existing_cards.png` show the lists above, still with the first look
- in 05 the second lane; in 08 the fade, the glows and the lines; in 09 the thin circle
- the art is a first draft drawn by a script, not the final sprites

The mock's shader and scripts are in `mock_source/` on that branch, for GY9 to start from.

| Picture | Shows |
| --- | --- |
| `01_graveyard_room.png` | an ordinary fight room, with today's enemies and one Fallen Staff |
| `02_arena_at_rest.png`, `03_arena_whole_zoomed_out.png` | the boss's arena |
| `04_boss_looks_a_crook_b_spade_c_veil.png`, `04b_boss_looks_in_the_arena.png` | the three looks, in full colour and in the arena's light (04b brightened) |
| `05_vigil_warning.png`, `06_vigil.png` | the Vigil |
| `07_waking_frost_borrowed.png`, `11_waking_moving.mp4` | the Waking, with frost borrowed |
| `08_ghost_form.png` | ghost form and its three holding staffs |
| `09_last_rites.png` | Last Rites |
| `10_four_players.png` | the Waking with four players casting |
| `12_waking_eight_beams.png`, `13_vigil_existing_cards.png` | the Waking and the Vigil with only cards that exist |
| `20_looks_2_close_up_normal_above_ghost_below.png` | the second round of looks, close up |
| `20_look_d_shroud_*`, `21_look_e_grave_flame_*`, `22_look_f_willow_*` | each in the arena, in ghost form, with eight beams, and moving |
| `30_arena_low_beside.png`, `31_arena_low_from_south.png`, `32_arena_low_from_corner.png`, `33_arena_low_from_north.png` | this plan's arena and today's camera, from four places |
| `34_arena_low_d.png`, `35_arena_low_e.png`, `36_arena_low_f.png` | the three looks there with eight beams |
