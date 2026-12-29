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

**Settled by the orchestrating session,** not the owner: `staff_graveyard` is the boss's music, and the rooms have a calm relative of it ("Sound" below); the Lower Vaults stay the crypt; the story is as written in docs/STORY.md; the finale's name is never shown in the game ("Last Rites" is also a church's word).

Everything below is **proposed** in its details.

## The fight in short

| Phase | Health | What it asks |
| --- | --- | --- |
| 1. The Vigil | 100 to 65% | Can you read one pattern at a time? |
| Ghost form | at 65% | Who breaks which holding staff? |
| 2. The Waking | 65 to 30% | Can you read two at once? Break the staff that lends the element, or hit the boss? |
| Ghost form | at 30% | The same, with fewer tombstones |
| 3. Last Rites | 30 to 0% | Which staff do you break to open a way in? |

## Part 1: the biome

### How it joins the world

- **A new biome, `graveyard`,** takes the place of the crypt's rooms in the run's second level: `content/runs/crypt.tres`, level `deep_vaults`, `biome = &"graveyard"`. The level's id stays, because tests name it. Its shown name becomes "The Graveyard".
- **The way in** is as today: the boss's hall of the Vaults has the main join, barred until that boss falls. The Vaults' bridge ends at the graveyard's `rest` room.
- **The Lower Vaults stay as they are** (until 2026-12-24, when the Lost Shore took their place, [third-place.md](third-place.md))**:** the crypt again, deeper, as the third level. The flag `world_lower_vaults` is still earned when both bosses of a world fall, so saves keep working with no change. Today the Vaults and the Deep Vaults are guarded by the same boss, the Old Broom; with the Mourner in the second, the two fights differ.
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

- **A tombstone** has 100 health, a body of 22×34 and ground of 24×10. It blocks feet, and shots and beams at its foot (they pass its upper part: the owner, 2026-12-24, content/props/README.md), shows cracks at two thirds and one third of its health, and ends as rubble that blocks nothing.
- **An open grave is flat decor.** It never drops a wizard: a hole in a bullet hell floor would be a second thing to watch.
- **Any stuck staff might be a foe.** Most in a fight room are only decor. A Fallen Staff among a room's enemies rises from the ground (the `rise` spawn style) looking just like them, so the boss's trick is taught before the boss.

### The last light

The owner, 2026-12-26: "revisit the other biomes and see if you can increase their visual identity aswell", and of the pictures shown: "A in violet, C once", with "Graveyard: a bay". This is what the biome looks like now; where the table above says otherwise (its cold blue, the moonlit pools, `crypt_edge`), this holds.

- **A, everywhere: the sun has just set behind a wood of giant dead staffs** along the north edge of every room. A thin dying red line lies on the ground behind them under a violet sky; pale violet light falls between them in long strips over the graves, and the great ones throw long shades. The staffs have bone-white edges, the lanterns' cold blue is the accent, and no gold or red lies on the floor (the castle's colours).
- **C, once: it faces the light.** The sun is gone at the fountain (`grave_fountain`). One giant, its eyes shut, still holds a pale ghost light, and its rays run out over the room.
- **A bay:** the clearing, the lanes, the neck and the family's plot have a rise at the north edge where one giant stands inside the room, half as tall again as the wood, its shade over the floor. Where such a room is laid upside down the bay is in the south, and only the giant's broken foot is left in it.
- **Each room is an idea of its own**, said in its `<room>.dusk.json`. The hall's: every staff bows towards the gap in the middle, where the widest light falls on the floor; the wood mourns with its boss.
- The ground is violet (`grave_turf`, `grave_earth`, `grave_edge`), the mist violet and thinner over the middle, the light as dark as it was, but for a paler patch of floor in the darkest middles (the owner, 2026-12-26: "Yes, make small foes clearer"). The biome's slow light sways over every room, wide and faint. No room's cover, spawns, sockets or zones moved; the four giants are new things in the way, by the north edge.

How a room is dressed: content/rooms/README.md, "The graveyard".

### Rooms

- **Eight fight rooms** to begin with: 704×416 to 960×576, two or three sockets on the 32 px grid. Each is one idea: a path between rows of stones; a fenced plot with a gap; three open graves in a ring; a tree in the middle; a long lane; a crowded corner and an empty one; two plots joined by a neck; a round clearing. With four mirrorings each that is 32 places, enough for a level's fights.
- **A rest room** with two sockets at least, quiet: one lantern and a row of four old graves, in the ordinary tombstones' three shapes. (Planned as one bench-high slab and small graves with the names worn off; neither has art of its own yet.)

### Enemies

Existing ones that fit, by adding `graveyard` to their `biomes`: **Bone Husk, Bone Scepter, Tomb Cudgel, Crypt Mite, Rime Crook, Storm Fork**. The Cinder Rod, Spitter and Splinter stay in the crypt, so the two places play differently.

New, each a folder of its own:

| Enemy | What it does | Cards |
| --- | --- | --- |
| **Fallen Staff**, three folders: fire, frost, storm | A broken staff that rises and stands still. Each has a small pattern of its own. Fire: a slow bolt at you and one behind. Frost: a fan of three at you. Storm: a ring of eight. 20 health | `mirror · bigger · slow · fire · bolt`; `plus_two · bigger · slow · frost · bolt`; `nova · bigger · slow · lightning · bolt` |
| **Grave Lantern** (done) | A lantern on a crook. Drifts behind the others and mends them. Break it first | `bigger · mend · bolt` (planned with `homing`, which bends to its caster's foes and so mended the wizards) |
| **Pallbearer** (done) | A slow heavy one carrying a slab before it, which blocks shots from its front, and which it puts in the ground to swing | the slab is a `FrontGuard` (gameplay/actor; a Shield card guards all round, and by charges), and `heavy · hammer` |
| **Moth Rod** (done, 2026-12-24) | A moth-headed rod that flies lying down, as a witch's broom does. Its frost drifts out, hangs still, turns to whoever is nearest and comes on. Step aside twice | `slow · second_look · frost · bolt` |

The Fallen Staff comes first, since the boss needs it. The other two are later and optional.

### Sound

- **Music:** `staff_graveyard` is dramatic, so it is the boss's. The rooms have a quiet relative of it, `graveyard_rooms` (picked by the owner, 2026-12-22): one voice far off, the Mourner's, has the boss's melody in pieces, and a second layer, `graveyard_rooms_fight`, joins while a room's fight is on. Both are the layers of `content/rooms/graveyard/graveyard_music.tres`, `stacked`.
- **The Last Mourner's own sounds** (`audio/sfx/mourner_*`): a ghostly old staff that mourns, and buried wood, stone and earth. The one far voice of `graveyard_rooms` is its voice, and sings the first notes of its melody as its shroud forms. Everything is in D minor, as its music is.
  - **Its entrance,** each cut to its beat and died away in the pause and the stillness: `mourner_wake`, `_quake`, `_rise`, `_seep`, `_light`, `_cloak`, `_eyes`, `_tear`; its intro: `mourner_intro_dark`, `mourner_intro_reveal`.
  - **Its burial,** the entrance undone: `mourner_rest` (its eyes close), `_unravel` (its voice goes back down the melody), `_return` (the notes of the light, stepping down), `_dim`, `_open`, `_sink`, `_closed` as the earth shuts, and `_grave` as its tombstone comes up, a bell under it: the last sound of all. The blow that ends it sounds as any enemy's death does.
  - **Its attacks' warnings,** a sound of its own for each, as their order is random and the sound is how a player learns them. Each is another kind of event, so two at once are told apart: `mourner_knell` (a small bell once), `_wheel` (Pinwheel: an iron wheel's teeth, quickening), `_lament` (its voice, sung, going down), `_breath` (Last breath: air drawn in and let go), `_threads` (plucked strings), `_lights` (Watch-lights: two clear notes, then both), `_sheet` (Winding sheet: cloth whipped out), `_toll` (the great bell, three strokes), `_wreath` (dry twigs), `_seeds` (Grave seeds: three things pushed into earth). A staff names its own as `wind_cue`, which plays in place of the plain `wind`: so each of these cues also shows what `wind` does (the lane, the ring closing in).
  - **Of the fight's moments:** `mourner_vanish` and `mourner_appear` (fading elsewhere: `EnemyBase.vanish_cue`, `appear_cue`), `mourner_thread` (a holding staff breaks and its thread snaps: `EnemyPhase.holder_falls_cue`), `mourner_fall` (the last one is gone and it drops, stunned, in both ghost forms and as the ring breaks: `daze_cue`).
  - **Of ghost form and the ring** (GY14): `mourner_ghost` and `mourner_whole` as it goes into ghost form and comes out of it (its voice climbs out of its body, and comes home; each phase's `PhaseLook.cue`), `mourner_raise` as the staffs are raised one after another (one sound for all of a call, 2 s: `EnemyAdds.called_cue`), `mourner_tie` as a thread is tied to each (two quick notes up a fifth, as `mourner_thread` falls a fifth when it snaps: `tied_cue`), `mourner_gather` as the ring slides in, the first of eight and each of four after it (old wood dragged through earth, its knocks quicker and quicker), and `mourner_ring`, held low while it turns (`circle_sound`), silent while it is broken.
  - **The ring's three warnings,** kinds of event of their own again: `mourner_procession` (an old staff set down once: soft and short, as it comes every 0.55 s), `mourner_petals` (something thin unfurling, five small notes curling up), `mourner_look` (a click as the bolts stop, and its voice asks, two quick notes up: Lament's falls; short and soft too, as it comes every 0.75 s). However many staffs give one together, a few frames apart, it sounds once (`ONCE_IN`, core/audio/audio.gd). The bolts and beams are players' cards and sound already.
  - **Its fight's music** is `staff_graveyard`, one piece in four layers that all start together and go on, silent or heard, so a change of phase never restarts it; the stage picks which are heard (`MusicTrack.mixes`, each phase's `intensity`), over a fade of 1.5 s. It starts once the intro is over (never while the boss lies asleep).
    - **The Vigil** (intensity 1), held back: `staff_graveyard`, the piano, the cello and the far bed.
    - **The Waking** (2): `staff_graveyard_waking` over it: basses, near strings, the choir, harp and drums. Together they are the piece the owner approved.
    - **Last Rites** (3): `staff_graveyard_rites` over both: a bigger choir, which sings the tune where the piece has the piano alone, so the finale is never quiet, and a slow drum.
    - **The ghost forms** (4): `staff_graveyard_ghost` by itself: the same piano, and one far voice, the Mourner's.
- **Ambience** (done; `content/rooms/graveyard/graveyard_ambience.tres`, one for every room and the boss's hall): a low wind with its gusts and a far rumble (the hub's and the crypt's), and now and then, quietly, sounds of its own (`audio/ambience/amb_graveyard_*`). No birds.
  - **A far bell** (`_bell`, every 50 to 120 s): one stroke over the hill, no clapper to be heard, only its note coming and going. The Last Mourner's bells are struck near and hard, and are some 10 LU louder (20 dB at the strike), so it is never taken for a warning or for the burial's.
  - **Wood creaking** (`_wood`) and **a lantern's chain** (`_chain`): one of the two every 14 to 40 s, the wood twice as often.

## Part 2: the boss

### The body

- About 56 px wide and 88 tall, hovering 8 px over its shadow: small enough to stay in view under its own health bar (see "What today's camera shows"). Its heart, where all its spells start (22), is 42 px over its shadow, its face 77. Hurt circle 22 px. The shaft is snapped, its pieces floating in line.
- **The look: D, the Shroud** (pictures 20). A spirit made of light, see-through and lit from inside. A hood, and in it a sad face looking out through the broken ring of its staff, with tears of light falling. Its hem comes apart into wisps, the broken pieces of its staff float inside it, its glow falls on the grass and stones, and afterimages trail it. In ghost form its light goes out, and the broken staff and a torn outline are left. Nothing about it reads as a demon.
- 750 health for one player and 0.7 of that more for each other player (1,000 until 2026-12-25: "Length" below). `spell_scale` 1.5, mass 20 so nothing pushes it, `stagger = &"boss"`.

### The cards

All of them exist today. Orbit on a beam was reworked for this first (GY1, #1498): the beam goes round its caster by itself, whatever the caster aims at, and cards that change speed change how fast it goes round. It starts where any other beam of its caster does (a wizard's staff tip, the Mourner's heart) and turns round that, so a 240 px beam reaches 240 px from it.

**Changed on 2026-12-22** (the owner, after the first film): the beams were nearly all of the fight, 27 s at a time. Now they are one attack of ten, about 5 s long, and the rest are patterns of slow bolts. Pictures 05 to 13 show the first draft.

- **The slow turn is Orbit with two Heavies,** and Orbit's third level gives a beam that lives about 5 s: it turns 37° a second, some 180° in all.
- **No even pace is needed.** Every shot leaves at 2.2 times its speed and ends at 0.2. I first evened that out with a card. Without it the patterns hold just as well (see "Fairness"), and it looks livelier: a ring bursts out, then hangs like embers.

### Phase 1: the Vigil

One attack at a time, with a short pause between ("One at a time, then mixed").

| Attack | Cards | Warning (wind-up) | Held, then pause | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Knell** (opens) | `nova bigger slow bolt` | 0.4 s, its bell | 4.4 s, 1.0 s | big rings of 8 | Step through a gap. Not from inside it: the whole ring starts there ("Keep it") |
| Pinwheel | `faster_casting ×2, nova slow bolt` | 0.8 s | 6 s, 1.5 s | eight arms that turn | Walk round with an arm |
| Lament | `plus_two ×2, slow bolt` | 0.6 s | 5 s, 1.2 s | fans of five, aimed at you as you walk | Go round the fan's end |
| Last breath | `nova plus_two slow return bolt` | 0.8 s | 5.5 s, 1.5 s | rings that go out and are breathed in again | Find a gap twice |
| Threads | `faster_casting ×2, nova spiral slow bolt` | 0.8 s | 6 s, 1.5 s | eight curling streams that stand still | Stand between two |
| Watch-lights | `mirror heavy ×2, bigger orbit beam` | 1.2 s, a lane for each beam | 6.2 s, 1.0 s | two beams turning, from its resting place, the other way each time | Go in close and walk ahead of one, or stand behind a stone |

### How it chooses

The owner, 2026-12-22; all of it general data (gameplay/ai/README.md, "Attacks in turn"):

- **A set opening** for each form: Knell, then the Winding sheet.
- **Then drawn,** never the same twice running, likelier the longer an attack has waited.
- **It leans to where the wizards stand:** what reaches far while they all keep away, rings while they are close.
- **It presses harder as it falls:** its pauses shrink to half as its health runs out, and no attack starts while the last one's wind-up is still leaving.
- **What touches you hits you,** so the ways are made wide enough for the wizard's true body.

**Tombstones rise again** ("Tombstones can regrow out of the earth after some time"): each 24 s after it broke, one at a time, and up to four as the Watch-lights' warning begins, the nearest to each wizard first, standing before the beams burn. Only in this hall, only while the fight lasts. Every pattern can be walked with no stone standing.

### Ghost form (twice)

Picture 08. At 65% and at 30% it fades, stops casting and can't be hurt. Three stuck staffs light up, each tied to it by a line of light (the same thread the raised staffs lend by, GY12).

- Staffs already raised fall apart as it starts, and no beam or bolt of the boss's is left: this is the breather, though not a quiet one since the call.
- Each holding staff has 40 health for one player (60 until 2026-12-25), stands on open floor and is rooted (mass 20).

| Attack | Cards, on each holding staff | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Three small patterns | each its own (see "Enemies"): one is fire, one frost, one storm | 0.5 s | its gem flares | about 2.5 s, the three out of step | Side-step the bolt or the fan; walk through the ring |
| **The call** (since 2026-12-29) | `plus_two reach slow (its element) bolt`: three slow bolts, across the hall, at whom it sees | 0.7 s | its gem flares | about 2 s, the three out of step | Stand between two of the three |

- **Why the call:** who kept away had nothing to dodge in either ghost form, 30 s each (90 % of the time; "I guess for a ranged character they are too easy", the owner, 2026-12-29). Now 52 to 60 % (measured with a player who keeps away, `far_fights.gd`, a change of its own). The Mourner itself is as it was, and so is the Waking but for one number: a raised staff's big bolt, doubled by another's element, took 33 of 100 health. The same hit now takes 18 (`damage_mult` 0.55, in both); the hardest seen since took 15.
- When the third breaks, the boss falls to the ground **stunned for 4 s and takes half as much damage again**.
- **No soft lock:** after 30 s the lines snap by themselves and it comes back with no stun. The staffs are never placed behind a stone or in a corner.

### Phase 2: the Waking

Picture 07, moving in 11. Three Fallen Staffs wake, one at a time over 2 s, one of each element. Each lends the boss its element, all at the same time, along a thin glowing thread in that element's colour. Break one, and its thread and its element go at once, from the beams already burning too; break all, and its magic is plain until it raises more, 12 s later. With more players two staffs may lend the same element: it counts once, and stays until both are broken. The raised staffs fire the same small patterns as in ghost form. A broken one falls back into the grass as a lying staff, which can be raised again, so they never run out.

It opens with the Winding sheet alone. After that it draws from these; the owner picked all ten patterns.

| Attack | Cards | Warning | Held, then pause |
| --- | --- | --- | --- |
| **Winding sheet** (opens) | `plus_three ×3, nova spiral slow (elements) bolt`: a dense curling ring | 0.9 s | 6.5 s, 1.5 s |
| Toll, alone | `double nova plus_two slow (elements) bolt nova plus_two (elements) bolt`: two rings, the second faster than the first | 0.8 s | 6 s, 1.5 s |
| Wreath, alone | two `faster_casting nova slow (elements) bolt`, turning against each other | 0.8 s | 6 s, 1.5 s |
| Grave seeds and Lament | seeds: `nova slow on_expire (elements) bolt nova slow (elements) bolt`, a ring whose bolts each open into a ring | 0.9 and 0.6 s, 1.2 s apart | 6.5 s, 1.5 s |
| Pinwheel and Lament | the Vigil's, with the elements | 0.8 and 0.6 s, 1.2 s apart | 6 s, 1.5 s |
| Winding sheet and Lament | the same | 0.9 and 0.6 s, 1.2 s apart | 6 s, 1.5 s |
| Watch-lights and Knell | the same; the lights raise stones | 1.2 and 0.4 s, 1.2 s apart | 6.2 s, 1.2 s |
| Last breath and Grave seeds | the same, but Last breath takes no element | 0.8 and 0.9 s, 2 s apart | 6 s, 1.5 s |

- **Winding sheet and Watch-lights are no pair:** the way through falls to 43% of the floor, 20% for someone chilled.
- **Last breath borrows nothing:** its bolts come home into the Mourner. With storm on them they charged it, and every bolt after that discharged at whoever stood near: one hit became a dozen.
- **(elements)** is a free slot for each of the three, one to three filled at a time, so each of these lists needs three.
- **What an element changes:** only what the element's card does today. Fire burns, frost chills, storm chains. How the three work together on one shot, their reactions included, is **to be measured** (GY12). **Frost is the hard one:** a chill takes 40% of a wizard's speed, and three in a row freeze them for a second.
- **Its own magic hurts its own staffs.** No spell in the game takes sides, and the mockups showed it at once. I would keep that: it is fair, it is funny, and a clever player can lure a Shroud onto a staff. Raised staffs stand at least 285 px from its heart, well out of the beams' reach: three at each side of the arena, 63, 138 and 213 px from the floor's north edge and about 20 px from its side (the pictures show them nearer).
- **How it moves** is the two relics it wears (decision 21), the same ones players wear: the active **vanish**, which moves by the rules of a walk, and the passive **hover**, which crosses props and pits. Together they give the settling and drifting over stones, and the fading and reappearing. Its wisps and its shroud coming apart are its own look, not the relics'.
- **The hover relic is its prize:** Trailing Hem, very rare, laid where it falls about one win in four, on top of its normal rewards (the owner, 2026-12-22), and found nowhere else.
- **Fading away** (phases 1 and 2): between patterns, it uses its relic, the Glimmer Cape, whenever that has recharged (12 s): it comes apart over 0.35 s, drifts as glimmers for 1 s to where it will be, and comes together over 0.35 s. The numbers are the relic's, the same for whoever wears it (the owner, 2026-12-22: no exception for the boss). Never within 96 px of a wizard, never with any wizard more than 64 px below its feet (nor does it drift so), and it cannot cast for 0.5 s after.

### Phase 3: Last Rites

Picture 09. It settles at a resting place a little higher in its hall (0.5, 0.64 of the floor) and stays there, wearing its relics but not fading away. The eight nearest broken staffs, standing or lying, slide in and circle its heart at 60 px, 12° a second, passing behind its cloak and before it. (88 px at first; "the staffs should circle the boss closer", the owner, 2026-12-23. At 50 px the staffs behind it shot into its own body and did most of the killing; measured from 56 px on, that is over.) Each keeps its own look, crook, claw or ring. The hall holds twelve; should fewer be left, the rest rise from the ground.

**The ring plays three patterns,** never the same twice running, one at a time ("This is a bullet hell boss. It should have more bullet patterns", the owner, 2026-12-22). Then "Fuller patterns" (the owner, 2026-12-23): more bullets in clear, slow shapes that fill the hall, each doing less, and no harder than before. They are the general attack turns (gameplay/ai/README.md, "Attacks its circle plays"): a set opening, then drawn towards what has waited longest, with pauses of about half a second at first and a quarter at the end.

| Pattern | Cards, on each ring staff | Warning | Lasts | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Procession** (opens) | `plus_three ×2 · plus_two · slow · bolt` | 0.5 s | 6.6 s | fans of nine, every second staff and then the others 0.55 s later: broken rings, one after another, out to the walls | Stand between two fans, and walk along with the ring |
| **Petals** | `faster_casting ×2 · slow · bolt` | 0.7 s, once | 6.5 s | each pours one unbroken line, and the turning ring bends the eight into the petals of a flower as wide as the hall | Stand between two petals and drift round with them |
| **Last look** | `plus_three ×3 · plus_two · second_look · reach · slow · bolt` | 0.8 s, each time | 6 s | arcs of twelve, every second staff and then the others 0.75 s later; far out the bolts stop, look for you and fly on | Keep still while they stop, step aside as they turn |

- **The ring fires, not the boss.** In the mockup its own staffs stopped more than half the bolts it cast from the middle. While no ring stands it tolls its Knell from the middle by itself.
- **It reads and it is a choice.** The ring shields the boss from most shots. Break one staff and there is a hole in every pattern, and a way in for your spells. Break them all and it is stunned for 4 s and takes half as much damage again, as after a ghost form; 4.5 s after the last one fell four more are on their way, evenly round. That goes on until it falls, so it never hangs there harmless.
- **Inside the ring is no hiding place:** the staffs turn their casts on a wizard who stands between them and the boss. What misses hits the boss: no spell takes sides.
- **The ring's bolts have no element.** With mixed ones, neighbours set off reactions on each other.
- **No beams here,** so nobody has to read two things at the densest moment.
- **Tombstones** rise again by the clock as before (24 s after each broke), but no pattern calls them up. The ring goes past them.
- **Curl and aiming:** the ring staffs cast straight outward and do not aim, so there is nothing for a curl to throw off. Only at a wizard inside the ring do they aim, from so near that a curl matters little.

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

A wizard's hurt circle is 8 px, and they walk 90 px/s. Speeds, sizes and counts of shots were read from the running mockups, and damage from the compiled spells. "Power" is the boss's damage multiplier (`ActorStats.power`); it is 2, as the Old Broom's is.

**Beams.** They turn round its heart, two at a time, for about 5 s, and reach 240 px. At 37° a second a walk keeps ahead of one up to 140 px from its heart, 84 when chilled; farther out it has to pass behind a stone, or be gone before it comes.

**Rings of 8.** The bolts are 12 px in radius and leave at 123 px/s, are slower than a walk from about 80 px out, and hang almost still at 200 px, where they end. The free gap is what is left between two bolts' edges once a wizard's own 16 px is taken off:

| Distance from its heart | Between bolts | Free gap |
| --- | --- | --- |
| 80 px | 63 px | 23 px |
| 120 px | 94 px | 54 px |
| 160 px | 126 px | 86 px |

**Each pattern, measured.** A recorded cast, all three elements lent in the Waking, stepped through: how much of the floor within reach of it a wizard can stand on now and still never be touched, at the worst moment. For the wizard's true body, with no tombstone standing (with stones it is a little more):

| Pattern | Floor safe | Chilled all the while |
| --- | --- | --- |
| Knell | 85% | 83% |
| Pinwheel | 58% | 56% |
| Lament | 87% | 83% |
| Last breath | 53% | 43% |
| Threads | 56% | 51% |
| Watch-lights | 84% | 70% |
| Winding sheet | 70% | 53% |
| Toll | 48% | 29% |
| Wreath | 60% | 50% |
| Grave seeds and Lament | 81% | 77% |
| Pinwheel and Lament | 57% | 51% |
| Winding sheet and Lament | 65% | 46% |
| Watch-lights and Knell | 71% | 62% |
| Last breath and Grave seeds | 62% | 57% |

It counts the arena's edges, but leaves out the raised staffs' bolts, and it knows only what can be walked, not what a person can read. `tests/screenshots/shot_boss_patterns.gd` records the casts.

**One hit must not become ten.** Freezes are not what makes hits certain (one or two in 22 casts). Charges were: tombstones, and the Mourner itself, charged by its own storm bolts, struck whoever stood near with each bolt that followed. So stone takes no charge, and Last breath carries none.

**A lone bot that reads the shots,** with a bot's ordinary staffs and 100 health, no healing: all 16 runs lived through the Vigil, hurt 17 of 100 in the middle run; 4 of 16 won the fight. Four of them won 4 of 4, and nobody fell in the Vigil.

**Last Rites.** The floor a pattern reaches that is safe at once, for the wizard's true body, with the ring whole (for someone chilled in brackets), beside what it was before "Fuller patterns". Measured by a script of this step's own, not the one of the table above, so compare these with each other only:

| Pattern | Tombstones standing | All broken | Shots at most, standing and broken |
| --- | --- | --- | --- |
| Procession | 79% (72%), was 81% (75%) | 75% (63%), was 73% (68%) | 97 and 144, was 43 and 70 |
| Petals | 75% (73%), was 77% (70%) | 74% (72%), was 70% (57%) | 91 and 156, was 39 and 48 |
| Last look | 81% (75%), was 76% (68%) | 73% (64%), was 77% (68%) | 97 and 158, was 62 and 84 |

What keeps the ways through open is the ring's slow turn, 12° a second: at the 20° it had before, the far end of a petal moved about as fast as a wizard walks. Petals of slow bolts that curl by themselves were tried and taken back: they came right round and broke the ring's own staffs. Each bolt does 2.4 (2.5 before, and 3.3 for Procession's), as whoever stands in a stream is hit many times.

**Bots that read the shots, with the finale:** one alone wins 1 of 8 whole fights (4 of 16 before the finale was built). Six reached it, already hurt 34 to 79 of 100, and five of them fell there. Starting it at full health, one alone wins 8 of 16 (8 of 16 before "Fuller patterns"): "Brutal" is what the owner chose for one alone (2026-12-23), so that is the number to hold. The new shapes alone made it easier (the ring turns slower and is easier to hit), so its staffs have 75 health in place of 60 (40 since 2026-12-25, "Length" below), the rests are shorter and the next four come 4.5 s after the last fell in place of 6. Four together win 4 of 4 whole fights, in 316 to 387 s, with 14 or 15 downs a fight.

**How far bolts reach.** About 180 px, and the beams 240, so the two far sides of the arena, 64 px each, are quieter in the Vigil. That is on purpose: somewhere to breathe. In the Waking raised staffs stand there.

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

**Tombstones.** Eight, 100 health each. The beams, the bolts and the wizards wear them down; they rise again ("How it chooses"). **No stones left is no soft lock,** since every pattern can be walked.

**Readability** (picture 10, four players casting):

- It holds up. A wizard's frost bolts and the boss's borrowed ones have the same colours, and stay so (decision 15). What tells them apart is size, 12 px in radius against a wizard's 5, and pace: the boss's hang, a wizard's dart. The first playtest with four checks that this is enough.
- Nothing that matters stands in the arena's corners: no holding staff, no raised staff, no landing within 140×60 px of one. A wizard sent there would lose sight of the boss.
- Ring bolts are small. They are the thing to look at, so they are drawn at their true size and brighter than any mote near them.

**For more players:**

| | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| Health | 750 | 1,275 | 1,800 | 2,325 |
| Raised at a time | 3 | 4 | 5 | 6 |
| Holding staffs | 3 | 3 | 3 | 3 |
| Holding staffs' health | 40 | 67 | 93 | 120 |
| A ring staff's health in Last Rites | 40 | 67 | 93 | 120 |

The boss's own patterns never get denser with more players: the same gaps must hold everyone. More comes from more staffs. In the mockup four wizards broke a 60-health staff within 5 s, which is why that number grows. In a world run all of these grow with the place too, the adds' as the boss's. A holding staff is always three, so a group can split up and nobody has to wait.

**Damage,** at power 2: a bolt 6 to 12 of a wizard's 100, a beam 5 every 0.15 s.

**Length:** I aim for 3 to 4 minutes, about 80 s a phase and 15 s a ghost form. That is a wish until it is played: the health is tuned to it, not the other way round. (2026-12-25: with the staffs a person could have by then, bots take about 2 minutes, and nearly 3 with the hub's; before the health was lowered, 2.7 and up to 4.5: third-place.md, "In the world run".)

**Accessible by sound and shape:** every warning is a shape on the floor and a sound, never a colour alone.

## What it costs

| Moment | Shots alive | Beams |
| --- | --- | --- |
| The Vigil | up to 83 (Pinwheel) | 2 |
| The Waking | up to 150 (Winding sheet and Lament), and the raised staffs' and wizards' own | 2 |
| Last Rites | up to 158 (Last look, no tombstone left) | 0 |

The manager holds 1,000 shots on the web and 6,000 on the desktop, and a step with 6,000 takes about 1 ms ([shot-scale.md](shot-scale.md)). So shots are no concern. The Waking with four reading bots took 11.3 ms a frame on average, and Last Rites 10.5 ms (7.5 before "Fuller patterns"), everything of the game counted, headless on a slow cloud machine. **The mist and the lights are more likely to cost a slow machine,** so the arena is measured in the benchmark before it ships.

## The story

**The canon is in [docs/STORY.md](../STORY.md)** (the Graveyard under "The place", the Last Mourner under "The foes"): its place, its grudge, the staffs that stand by it, and its burial.

**Where it met what was there.** Every dropped staff lands on the Landing, and in every run the players' staffs land there alive. The Runekeeper was dropped "long before anyone else" and stands there still. So the fall is not deadly as a rule: *nearly* everyone survives it, the Mourner was the first who did not, and the Runekeeper, dropped before it, simply landed better. It also makes the stakes real, as canon asks: some did not get up.

**Its intro,** three lines of at most 60 characters:

> "You fell a long way. You must be tired."
> "I have dug you a good one. It faces the light."
> "Please. Lie down."

And when it is beaten: decision 23's burial, and its own stone.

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
| **GY10** (done) | The fight: the Vigil, the first ghost form and the Waking, in its hall, hovering and fading elsewhere by its two relics, with `staff_graveyard` as its music; the Old Broom leaves the graveyard's list. With it, the general pieces it needed: the resting place and when a staff is cast, the limit on how far below its feet a foe may be ("Staying in view of those below"; `AIProfile`), and adds that come one after another, again once all are down, or only for more players. The playtest's bots walk up to a boss that lies asleep | GY1, GY2, GY8, GY9 |
| **GY11** (done) | Adds: waking a prop and leaving one behind, their own numbers, an element lent, circling a body | nothing |
| **GY12** (done) | Phases: held by others, extra damage while dazed, clearing the air; the thread between two bodies; several elements lent at once, and measured | GY11 (both change `EnemyPhase` and how its adds are counted) |
| After GY12 (done) | A loan that ends changes beams already burning (by GY11's session) | GY2, GY12 |
| **GY13** (done) | Moving: hovering, fading elsewhere | nothing |
| After GY13 (done) | The two relics: the active vanish and the rare passive hover, for players and enemies alike, in place of GY13's enemy-only hover and fade; the boss wears both, and the hover relic is won by beating it | GY13 |
| **GY14** (done) | The second ghost form at 30% and Last Rites, its three patterns; attacks a circle of adds plays for the body it circles, adds of several kinds from the props they wake from, and cues for the fight's moments | GY7, GY10 to GY13, the two relics |
| **GY15** (done) | Sound (the entrance's, the intro's, the fight's, the finale's, its music, the ambience), canon in docs/STORY.md | GY14 |
| **GY16** | A playtest and tuning with the owner; the benchmark | GY15 |
| Treasure and secret rooms (done, 2026-12-23) | `grave_tomb`, `grave_sunken`, `grave_hollow`; `grave_walled`, `grave_hut` in place of the crypt's (content/rooms/README.md, "The graveyard") | GY8 |
| Special rooms: shop, Spellmerger, fountain, challenge (done, 2026-12-23) | `grave_shop`, `grave_spellmerger`, `grave_fountain`, `grave_challenge` in place of the crypt's | GY8 |
| Later | The Grave Lantern, the Pallbearer (done), the other special rooms of the graveyard's own | GY8 |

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
