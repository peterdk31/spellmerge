# Sound, made again: the physical engine

**Status (2026-12-22):** the engine and the music are done. The effects are made again, **sharper and lighter**: the owner's first picks are in, the rest go in the batches below.

**The owner (2026-12-21):** "The music and audio effects is sounding too analog and too high pitched. I think we just need to go in a completely new direction with much much higher quality music and audio effects." And: "Can't you just do them better using out current approach?" So still made from code, with no recording and no outside service: dark orchestral music, and effects of real things. All of it is replaced; the effects were heavy and dark at first, and are now made sharp and light.

The engine is `tools/acoustic/`; how to use it and how to make a good sound: [tools/README.md](../../tools/README.md), "Sound". What a sound must be: [docs/STYLE.md](../STYLE.md), "Sound". The batches, who heard what and when: [docs/history/sound-remake.md](../history/sound-remake.md).

## Sharper and lighter

**The owner, after playing (2026-12-22):** "The dash needs to sound sharper and speedier. It is very dark now. Fire still sounds bad! Coins need to sound more coin plingeling. In general I think they are bit too crumbly most of them. They need to be sharper and lighter". From three takes of each they picked, called the brightness "Just right" and said "Remake all the other effects this way", and louder; the music stays.

**The rule** is docs/STYLE.md's, "Sound" (its table and the picks); how to meet it: tools/README.md, "Making a good sound". `tools/sound.py measure --sharp <id>` says whether a sound does.

| Sound | The pick | Heard after | Above 2 kHz | 95% in by |
| --- | --- | --- | --- | --- |
| `dash_cast` | a snap, then sliced air | 4 ms | 52% | 49 ms |
| `pickup_coin` | two coins chinking | 2 ms | 68% | 108 ms |
| `cast` | a tight snap of air | 2 ms | 19% | 28 ms |
| `hit` | a slap | 1 ms | 14% | 18 ms |
| `bolt_cast` | a crack and rushing air | 5 ms | 42% | 57 ms |
| `bolt_hit` | a crack with a body | 1 ms | 31% | 25 ms |
| `enemy_death` | a hard snap, a puff of air | 4 ms | 16% | 149 ms |
| `fire_hint` | air catching softly (made anew, 2026-12-31) | 1 ms | 12% | 62 ms |
| `fire_hum` | a low flame lapping (made anew, 2026-12-31) |  | 14% |  |

**Levels:** bake to docs/STYLE.md's families as before. Godot takes 6 dB off a placed sound at the picture's middle; `core/audio` gives it back (`PlacedVoice`), so never make up for it in a file. A sound that keeps its recipe's `gain` keeps its place among the others.

**An element is heard where it acts** (2026-12-22): fire was only in the cast, 3 dB under it; a fire bolt landed as a plain one and a burning enemy was silent. Now (`gameplay/feel/element_sounds.gd`):

- **a hit** plays its elements' voices (`ElementBase.hit_hint`) with the carrier's own (about 2.5 dB under the Bolt's, but over the smallest ticks: atom, beam, spray, wisps, pool), at most two a hit and each at most every 0.1 s;
- **a status** hums on the bodies that show it (`ElementBase.status_hum`): one loop however many have it, a little louder for a crowd, heard from among the ones near the picture's middle, and at most two statuses at once.

Each element's hit is its `<element>_hit`. Mend has none: a heal is no hit and keeps its own sound.

### The batches

Measured on 2026-12-22: of 155 effects only the nine picks meet the rule. Each batch is one session's and one PR, and no two share a sound. Every sound is designed from what it is, not from its old recipe; it keeps its id, when it plays, whether it loops, and its `gain`. A new source goes in a module of the batch's own, with a row at the end of the tables in `render.py` and `recipe.py`. **Late** is what starts late today (heard after more than 10 ms): the owner hears those as delay, so they go first.

| | Batch | Ids | Late |
| --- | --- | --- | --- |
| A | Blades, blows and guards (22) (**in**; the owner listens in the game) | `claws_cast`, `claws_hit`, `dash_hit`, `deflect`, `flail_cast`, `flail_hit`, `flail_snap`, `hammer_cast`, `hammer_hit`, `hit_burst`, `hit_ray`, `hit_reaction`, `hit_swing`, `katana_cast`, `katana_hit`, `parry`, `scythe_cast`, `scythe_hit`, `self_hit`, `shield_block`, `whip_cast`, `whip_hit` | |
| B | What flies and streams (28) | `atom_cast`, `atom_hit`, `beam_cast`, `beam_hit`, `beam_hum`, `blast_boom`, `chakram_catch`, `chakram_hit`, `chakram_throw`, `javelin_cast`, `javelin_hit`, `lob_cast`, `lob_hit`, `pulse_cast`, `pulse_hit`, `rocket_cast`, `rocket_hit`, `saw_cast`, `saw_hit`, `siphon_pull`, `spray_cast`, `spray_hit`, `thunderbolt_charge`, `thunderbolt_crack`, `thunderbolt_hit`, `wisps_cast`, `wisps_hit`, `zap_crack` | `saw_cast`, `siphon_pull`, `thunderbolt_charge` |
| C | The elements and reactions (**in**, 2026-12-22; the owner listens) (28, and five new hits) | `daze`, `fizzle`, `frost_*`, `lightning_*`, `mend_*`, `reaction_*`, `storm_*`, `void_*`, `water_*` | none now |
| D | What stays, the player, menus and loot (34) (**in**, 2026-12-22; the owner listens in the game) | `black_hole_cast`, `black_hole_collapse`, `black_hole_eat`, `black_hole_hum`, `black_hole_open`, `heal`, `loot_common`, `loot_fabled`, `loot_rare`, `loot_uncommon`, `loot_very_rare`, `pickup_card`, `pickup_key`, `pickup_potion`, `pickup_reroll`, `pickup_reward`, `player_downed`, `pool_cast`, `pool_hit`, `portal_cast`, `portal_hit`, `possess`, `revive`, `rune_cast`, `rune_hit`, `swap_cast`, `swap_hit`, `teleport_cast`, `teleport_hit`, `ui_back`, `ui_choose`, `ui_deny`, `wall_cast`, `wall_hit` | |
| E | Bosses, spawns and the hub's events (34) (**in**; the owner listens) | `awaken_pulse_1`, `awaken_pulse_2`, `awaken_pulse_3`, `boss_intro`, `bound_clatter`, `bound_fall`, `bound_heave`, `bound_rattle`, `bound_slam`, `bound_snap`, `bound_strain`, `broom_big_scrape`, `broom_burning`, `broom_creak`, `broom_crunch`, `broom_ignite`, `broom_intro_reveal`, `broom_scrape`, `broom_splinter`, `broom_swat`, `broom_swish`, `circle_wake`, `dust_scatter`, `enemy_materialize`, `enemy_spawn`, `eyes_blink`, `folk_freed`, `guide_talk`, `islet_rise`, `pillar_break`, `pillar_crack`, `room_start`, `rune_flare`, `stone_lit` | `bound_fall`, `bound_heave`, `bound_rattle`, `bound_strain`, `broom_big_scrape`, `broom_ignite`, `broom_scrape`, `broom_swish`, `circle_wake`, `enemy_materialize`, `guide_talk`, `islet_rise` |

**B is made** (2026-12-22): all 28 meet the rule, on `tools/acoustic/flying.py` and `sharp.py`. Each carrier has a thing of its own to be known by: the Atom a tick, the Beam licks of air, the Chakram a steel ring turning, the Javelin one thin streak and a wooden shaft, the Lob air that climbs, the Pulse the widest clap, the Rocket a spitting jet and iron, the Saw teeth, the Spray drops, the Thunderbolt sparks that quicken, the wisps wings. Nobody has listened to them yet.

`amb_*` are places, not effects, and stay.

**The balance, once all were in** (2026-12-22), measured on a made-up fight of two and four players over the boss's music, against the effects before the batches:

- The Bolt's and the basic cast had come to stand out 2 to 4 dB less: everything else had moved up to where they are heard. `cast`, `bolt_cast` are 1.5 dB up, `hit`, `bolt_hit` 1 dB, and an element's cast 2 dB down (fire's, the owner's pick, is as picked). They stand out as before, within about 1 dB.
- An element's hit was heard over its carrier's own; it is 3.5 dB lower and about 2.5 dB under the Bolt's. A status's loop is 4 dB lower.
- Under 120 Hz a fight has about 2% of its energy (23% before): light, as asked. The big blows carry the weight instead: `blast_boom`, `black_hole_collapse` and `reaction_overload` have a deep tap under their front (21 to 25% under 120 Hz), as the bosses' slams do; `hammer_hit` and `thunderbolt_hit` a stronger body between 120 and 500 Hz.
- `rolling` (boulders round a hole) is gone from the engine: nothing used it.

## For the owner to hear in the game

The picks above, and the rooms' own sounds (`amb_*`), are heard as the game is played. The rest of the effects are heard when their batch is in.

## What new sounds start from

- **Fire** is `burn_catch` and `burn_breath` (`tools/acoustic/burning.py`; the owner's pick of three, 2026-12-31: "Soft whoomph", "Low lapping flame"). It catches at once: a `burn_catch` over a soft `push`, the edge of a `sharp_crack` in its front. Burning on, a `burn_breath` laps. The `sharp_flame` before them "sounded like scratching": all its colours opened and shut together, in strokes with near silence between, and it had been picked alone in a file, not heard as in a fight. No sparks: a little `crackle` stays only where wood burns (`broom_ignite`, `broom_burning`).
- **Big things** (batch E) keep weight without mud: a `sharp_crack` at the front, a whole blow (`impact`) under it, and what lands after it at most half as loud (`knocks`). A warning that is held is `creaks` or `sweeps`: clean catches or strokes with silence between, the first one where the game starts it. A chord under a blow stays quiet (about 15 dB down), or the blow must shout over it.
- **Wind** is two sources the owner picked (2026-12-22; the first wind "doesn't sound good", the engine's other new voices do): `wind_gaps`, past posts and gaps, for rooms with walls and for ruins (heard in an `open` room of 1.6 s at -12), and `wind_open`, over open ground, for wide, open places (1.2 s at -20: more room blurs it into static). A third, a storm's gust howling through a gap, was not chosen: a spell that needs wind is built on these two.
- **The elements' voices** (a sound with an element in it starts from these, so it stays in the family):
  - **Fire:** a `burn_catch` closing in one breath, a soft `push` and a `sharp_crack` with its front; held, a `burn_breath`.
  - **Frost:** one `sharp_crack`, a small `glass` body ringing under a sixth of a second (980 to 1150 Hz), a few `glass` splinters (`debris`, `hardness` 1); held, thin ice ticking in short runs (`chatter`).
  - **Lightning:** a `sharp_crack` and an `element_arc` that spits itself out (`rate` 420 to 520 a second falling to 70 to 90); held, the arc in `bouts` with silence between, never a buzz.
  - **Storm:** a `sharp_rush` up and past, like a lash; held, `element_gusts`, nearly still between them.
  - **Water:** a slap (`sharp_crack`), `element_drops` and a little spray (`sharp_rush`); held, drops falling.
  - **Void:** a narrow `sharp_rush` (`wide` 0.32) drawn down almost three octaves and cut off dead, in a room 26 dB down so that nothing follows it; held, narrow breaths.
  - **Mend:** two small bars touched, a fifth apart (`element_chime`); held, bars touched one by one.
- **The weapons** (batch A) are told apart by what the thing does, so a new one takes a shape none of these has. **Swung:** the katana one narrow slice, the highest; the scythe a lower one, and past again as it comes round; the hammer a broad, low shove; the claws three quick rips; the flail a chink of chain and a round weight going by, faintly again half a second on; the whip no air first, only its crack. **Landing:** the hammer the longest crack and the most weight; the flail a clank of iron; the claws three ticks; the katana a thin cut with little weight; the scythe one that tears on; the whip a snap drawn back. A guard rings: a parry two blades, briefly; a deflect a tick and air climbing away; a shield a thick pane knocked. Only your own spell's hit on you is two slaps.
- **A reaction** is its two elements' voices with one doing something to the other, both from the first instant, over a `sharp_tap` for weight, told apart by what is left: `reaction_shatter` ends in pieces, `reaction_thaw` in drops, `reaction_stillness` in nothing. They sit 5 to 7 dB under their family, as several go off at once.
- **The carriers that stay:** a beam held is a light `thrum` with small licks of air over it (`fly_beats`), 9.5 dB under its family (it was 6.5: sharper, it left blows about 4 dB less room), little of it from 500 Hz to 2 kHz: the game plays one hum a caster, and up to four at once must leave a fight's blows over them. The others were made sharp and light in batch D: a black hole is a snap and air falling away down it (a `sharp_rush` whose colour drops), a meal is one `plop`, and held it is air dragged round its rim (`passes`: a hush a turn, never boulders, 6 dB under its family). A portal's air rises instead, over a stone latch; a rune and a wall are clean knocks of `stone`; a swap is the flick of a cord, and two snaps as they trade, a teleport one clap that zips off, and its landing the same the other way round.
- **Loot climbs by its notes** (`chime`, in `trinkets.py`): common to fabled is one to five notes, 0.075 s apart, up A5, E6, A6, E7, A7, each step louder, longer and with a harder blow. Nothing else climbs in chimes: a heal and a revive are plucked strings (`harp`), a reward the coin's `sharp_disc`s swept together. `player_downed` alone has two notes a half step apart: a cracked bell.
- **Master ends in a limiter** (`default_bus_layout.tres`) that holds only the peaks of many blows at once. On the desktop only: the web build plays sounds as samples (Godot's default there), which pass no bus effect, so the levels must be right without it.
- **`staff_graveyard`** was written for the hub: "I really like the music now! It might just be a bit too dramatic for just the hub (the choir and all). But keep this as piece for a graveyard of the fallen staffs. A new boss location." Nothing plays it until that place is built (`WAITING_MUSIC`, gameplay/feel/sound_names.gd).
