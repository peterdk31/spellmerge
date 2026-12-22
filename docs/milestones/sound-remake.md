# Sound, made again: the physical engine

**Status (2026-12-22): the engine, its orchestra and the first 28 are in; the batches below are to do.**

**The owner (2026-12-21):** "The music and audio effects is sounding too analog and too high pitched. I think we just need to go in a completely new direction with much much higher quality music and audio effects." And: "Can't you just do them better using out current approach?" So still made from code, with no recording and no outside service: dark orchestral music, and effects that are heavy and real. All of it is replaced.

## What is in

- **The engine** (`tools/acoustic/`, version 2 recipes): shock fronts, breaks and things struck; whole blows turned by a few knobs; players who bow, sing, blow and strike and are never quite together; rooms, and a mix. How to use it: [tools/README.md](../../tools/README.md), "Sound".
- **Made with it:** `atom_cast`, `atom_hit`, `bolt_cast`, `bolt_hit`, `boss_broom`, `chakram_hit`, `chakram_throw`, `enemy_death`, `frost_hint`, `frost_hum`, `hammer_cast`, `hammer_hit`, `hub_island`, `javelin_cast`, `javelin_hit`, `lightning_hint`, `lightning_hum`, `lob_cast`, `lob_hit`, `pickup_coin`, `pulse_cast`, `pulse_hit`, `rocket_cast`, `rocket_hit`, `thunderbolt_charge`, `thunderbolt_crack`, `thunderbolt_hit`, `ui_choose`.
- **Heard and chosen by the owner** (2026-12-22, over three rounds): the hub's theme, the boss's stamping dance, the four casts (two shoves of air, a cannon, a whip), the three hits (heavy, sharp, dry), the sharp thunderbolt. Every version of fire was turned down ("It doesn't sound anything like fire!"): it was a steady noise. Fire stays as it was until one is approved, then comes in its own PR.

## The batches

Each is one session's and one PR, and no two touch the same file: a sound's files are all in its own folder. **Design every sound from nothing:** the old recipes, their pitches, layers and lengths, and their descriptions in docs/milestones/sound.md, are neither a start nor a target (the owner, 2026-12-21); keep only the id, when it plays, whether it loops, and a sensible longest length. A batch needing a new instrument adds a patch **of its own name** and never changes one that is there (that would make every sound using it stale). Nor does a batch change `tools/acoustic/` or docs/STYLE.md: a change there is a PR of its own, merged before the batch that needs it, since it makes every version 2 sound stale.

| | Batch | Sounds | Ids |
| --- | --- | --- | --- |
| 1 | Music: the crypt | 1 | `crypt_halls` |
| 2 | Music: the Bound Three (two layers) | 1 | `boss_bound_three` |
| 3 | Element voices and card effects | 13 | `blast_boom`, `fire_hint`, `fire_hum`, `mend_hint`, `mend_hum`, `siphon_pull`, `storm_hint`, `storm_hum`, `void_hint`, `void_hum`, `water_hint`, `water_hum`, `zap_crack` |
| 4 | Reactions | 15 | `hit_reaction`, `reaction_current`, `reaction_discharge`, `reaction_douse`, `reaction_drown`, `reaction_flare`, `reaction_kindle`, `reaction_overload`, `reaction_rift`, `reaction_rime`, `reaction_shatter`, `reaction_squall`, `reaction_stillness`, `reaction_superconduct`, `reaction_thaw` |
| 5 | Hits, guards and the player | 15 | `cast`, `daze`, `deflect`, `fizzle`, `heal`, `hit`, `hit_burst`, `hit_ray`, `hit_swing`, `parry`, `player_downed`, `possess`, `revive`, `self_hit`, `shield_block` |
| 6 | Carriers that fly | 5 | `chakram_catch`, `saw_cast`, `saw_hit`, `wisps_cast`, `wisps_hit` |
| 7 | Carriers in the hand | 13 | `claws_cast`, `claws_hit`, `dash_cast`, `dash_hit`, `flail_cast`, `flail_hit`, `flail_snap`, `katana_cast`, `katana_hit`, `scythe_cast`, `scythe_hit`, `whip_cast`, `whip_hit` |
| 8 | Carriers that stay or stream | 22 | `beam_cast`, `beam_hit`, `beam_hum`, `black_hole_cast`, `black_hole_collapse`, `black_hole_eat`, `black_hole_hum`, `black_hole_open`, `pool_cast`, `pool_hit`, `portal_cast`, `portal_hit`, `rune_cast`, `rune_hit`, `spray_cast`, `spray_hit`, `swap_cast`, `swap_hit`, `teleport_cast`, `teleport_hit`, `wall_cast`, `wall_hit` |
| 9 | The bosses | 18 | `boss_intro`, `bound_clatter`, `bound_fall`, `bound_heave`, `bound_rattle`, `bound_slam`, `bound_snap`, `bound_strain`, `broom_big_scrape`, `broom_burning`, `broom_creak`, `broom_crunch`, `broom_ignite`, `broom_intro_reveal`, `broom_scrape`, `broom_splinter`, `broom_swat`, `broom_swish` |
| 10 | Rooms, spawns and the hub's events | 24 | `amb_crypt_air`, `amb_crypt_drip`, `amb_crypt_drip_double`, `amb_crypt_rumble`, `amb_hub_dark`, `amb_hub_gust`, `amb_hub_void`, `amb_hub_wind`, `awaken_pulse_1`, `awaken_pulse_2`, `awaken_pulse_3`, `circle_wake`, `dust_scatter`, `enemy_materialize`, `enemy_spawn`, `eyes_blink`, `folk_freed`, `guide_talk`, `islet_rise`, `pillar_break`, `pillar_crack`, `room_start`, `rune_flare`, `stone_lit` |
| 11 | Menus, pickups and loot | 12 | `loot_common`, `loot_fabled`, `loot_rare`, `loot_uncommon`, `loot_very_rare`, `pickup_card`, `pickup_key`, `pickup_potion`, `pickup_reroll`, `pickup_reward`, `ui_back`, `ui_deny` |

Batch 3 goes first of the effects: it settles the elements' voices that 4 to 8 lean on. It likely needs new sources (gales, waves, the Void), so an engine PR goes before it.

## Moving off version 1

The two engines stand side by side: a recipe's `version` picks its own, and the old recipes bake and check as they did. When the last batch is in (`grep -rl '"version": 1' audio content --include=*.sound.json --include=*.score.json` finds nothing), one PR:

1. rebakes the sound room's fixtures (`tools/sound_fixtures.py`) from version 2 recipes;
2. deletes `sound_synth.py`, `sound_score.py`, `First` and `Lists` in `sound_engines.py`, their tests (`test_sound_synth.py`, `test_sound_score.py`, `test_sound_golden.py`) and the version 1 patches, and moves the tests of the bake to version 2 recipes (`RATE` and `mixed`, which others take from those two files, move to the engine);
3. keeps `sound_meter.py`, which the new meter is held to, and `sound_schema.py`;
4. in docs/STYLE.md, drops the table's last column, which only version 1 is held to.
