# content/room_kinds: kinds of room

A kind of room is what a room of a run's map is for the game (docs/milestones/run-generation.md, "The model"): how it is filled, how it is entered and what ends it. One file per kind, `<id>.tres`, a `RoomKind` (`core/base/room_kind.gd`), found by its `id` under `room_kinds`. A room template names the kinds it can host (`RoomBase.kinds`) and a run's kind table where each may stand (`KindRule`, content/runs).

## Contract

- `fill`, one of `RoomKind.FILLS`: `enemies` (an enemy budget spent on the biome's enemies whose `min_depth` the room has reached; elites from `MapRules.elite_depth` by `elite_chance`), `elites` (every enemy an elite), `boss` (one of the biome's bosses), `shop` (a shelf rolled from `shelf`, each item bought by the first wizard to step on it with its price in their own coins), `fountain` (a pool of healing shared by every hurt wizard in it), `merger` (a Spellmerger's stone at the room's middle, where each wizard merges two copies of a card into one a level up, for coins; no foes; docs/milestones/run-loop.md, RL6b), `mini_boss` (one mini boss of the biome, picked by data: an enemy whose `stagger` is `mini_boss`, `RunContent.mini_boss_pool`, for its biome and the room's depth, scaled by the players as a boss is; `home_first`: the biome's own before one that stands in, content/bosses/README.md; a mini boss is in no other pool) `puzzle` (one puzzle in its template's puzzle zone, rolled by the kind's `puzzle` rules, a `PuzzleRules`: no foes, never sealed, cleared when its puzzle is solved; open-world OW6, Flow's `PuzzleRooms`), `trick` (the Magician's stage and one of his tricks, by the run's seed one of the kind's `tricks`, `content/tricks` ids; it `ends` with `trick`: no enemies, never sealed, cleared when the trick is over; docs/milestones/magician.md, Flow's `TrickRooms`) or `none` (a safe room).
- `run_share`: in what share of the runs that list it one level keeps the kind's line, by the run's seed (`RunDefinition.for_sim`); it stands there if the map has a place for it. Only for a kind every map can do without. 0: the levels' own rules say. The Magician's 0.6 is the one number for how often he is met.
- `ends`, one of `RoomKind.ENDS`: `enemies_down`, or `solved` (a puzzle room's, and only its).
- `door`, one of `RoomKind.DOORS`: none (free), `gather` (shut until every standing wizard is on its bridge), `gate` (the boss's: a gather door that also waits for sealed fights, then brings everyone), or `secret` (reached by a hidden way, behind a cracked rock one element breaks). A key door or a rock before a room is a gate by rule (open-world OW4): the run's `MapRules.gates` (`GateRule`) puts it before kinds, and the generator rolls its need (a rock's element) from the biome's loot; a secret kind always stands behind a sure rock.
- `holds`: what a room of the kind holds besides its fill, each one of `RoomKind.SPECIAL_FILLS` (`shop`, `fountain`, `merger`), laid at its template's zones and kept as in a room of that fill (the rest room's campfire, open-world OW11); a held shop needs `shelf`.
- `rewards`: the chest table (content/rewards) each player's chest rolls from as a room of the kind is cleared; empty rewards nobody (an ordinary fight: its foes' drops are its reward, docs/milestones/run-loop.md, RL3b). `shelf`: a shop's table of items (each line's `price`).
- `shown_by` (meta progression MP14): a run stat (`RunStats.ROWS`) that, above 0, puts every room of the kind on the party's map from a biome's start, read by Flow: `special_reveal` (the perk Cartographer) on the shop, fountain, treasure, challenge, puzzle, rest and Spellmerger kinds, `hollow_reveal` (the perk Dowsing Rod) on the Rune Hollow. Never on a secret's door (a secret stays one). Empty: seen only as the map reveals rooms near those entered.
- `dust` (meta progression MP5c): above 0, a cleared room of the kind stands a rune shrine where each seat picks a pile of Runedust (this many in the world's first biome, half again a biome deeper, then scaled by the pacts, the party and the seat's streak: `MetaRules`) or one of its `rewards` table's power rewards (`RewardTable.choices`); needs `rewards`. 0: a chest as before.
- `portal_home`: a cleared room of the kind opens the portal home, on the free floor nearest its template's zone `portal`, else its middle (in a world run only the room of the last boss to fall: gameplay/flow/README.md).
- **Look and sound** (each optional, drawn and heard only): `air` (an `Ambience`), `music` (a `MusicTrack`; a living boss's music still comes first), `light` (a palette material, docs/STYLE.md, never a player's or Blight; empty: the spark's), `light_tint` (0 to `RoomKind.LIGHT_TINT_MOST`), `air_motes` (a `MoteSource`, the rules of `RoomBase.problems_of_air`).
- **Its symbol:** `symbol`, a 7 × 7 picture as text, a row a line, `#` its light's lit shade, `+` its base shade, `.` none; shown on a bridge's mouth and the Y map. Empty: nothing told (a secret room). `problems()` names a symbol that is not 7 rows of 7 or has another character.
- `hosted_as`: another kind's id, whose templates host this one too, so a kind that differs only in its reward needs no template to list it (`chamber_cards` stands in every `fight` room). Empty: only the templates that list it.
- **A new kind is a new file and a line in a run's kind table;** a new way of filling, entering or ending is engine work (one more of `FILLS`, `DOORS` or `ENDS` and its behaviour), never a change to the generator.
- `RoomKind.problems()` must be empty (`tests/content/runs/test_runs.gd`, through `Registry.validate_runs()`).

| Kind | Fill | What it is |
| --- | --- | --- |
| `fight` | `enemies` | a fight, cleared when its enemies are down; no chest, only its foes' drops |
| `boss` | `boss` | the boss's room: its gate (`door = gate`) and, cleared, the portal home; each player's chest from `boss` |
| `boss_first`, `boss_second` | `boss` | the first and the second boss of a place that has three in a fixed order (`MapRules.way_kinds`; the wizard's castle CS8b): as `boss`, in its templates (`hosted_as`) or in a hall that lists the kind itself where its biome has one (the castle's front hall), with a way on and no portal home; the line in the run's kind table names who it is (`KindRule.foes`) |
| `start` | `none` | a biome's start room (`MapRules.start_kind`), cleared as it is entered |
| `rest` | `none` | the rest room (open-world OW11): the far border room of each main join between two biomes, a later biome's start room (`WorldRules.rest_kind`); no foes; it `holds` a campfire (a fountain's pool, its heal), laid at its template's `fountain` zone (the owner, 2026-12-11: no shop, the Spellmerger stays inside the biome). The crypt's start template hosts it |
| `shop` | `shop` | the shop: its shelf from `shelf` |
| `fountain` | `fountain` | a shared pool of healing |
| `spellmerger` | `merger` | the Spellmerger (RL6b): its stone at the middle, a merge menu for each wizard there; exactly one a biome, at a middle depth (the run's kind table) |
| `treasure` | `none` | behind a key door: each player's chest from `treasure` |
| `secret` | `none` | behind cracked rock: each player's chest from `secret` |
| `challenge` | `elites` | behind a gather door: an elite fight, each player's chest from `challenge` |
| `puzzle` | `puzzle` | a puzzle room (open-world OW6, the owner, 2026-12-10): no foes, never sealed, off the way to the boss and a dead end, one or two a biome; a beam and mirrors board or a rune grid (its template's zone), rolled per room by `puzzle`'s numbers and checked by a solver; solved, it is cleared and each player's chest from `puzzle` (a sigil or a relic) |
| `stairs` | `none` | the castle's stairs up to its roof (docs/milestones/wizards-castle.md, CS8c): a room to walk through, on the written way of its place (`MapRules.way_kinds`) |
| `pocket_chest` | `none` | a pocket world's last room (open-world OW13): each player's chest from `pocket` (a tier richer: the pocket's loot scale). The crypt's treasure templates host it |
| `rune_hollow` | `elites` | the Rune Hollow (meta progression MP5c): behind a gather door, a sealed elite trial; cleared, its rune shrine offers each seat a pile of Runedust (`dust` 20) or one of two power rewards from `rune_hollow`. A dead end off the way, one to three a crypt biome (about two; the kind table's line), in the templates that list it (`arena_10`, `arena_15`) |
| `chamber_staff`, `chamber_coins`, `chamber_relic`, `chamber_fire`, `chamber_melee`, `chamber_triggers`, `chamber_elements` | `enemies` | a chamber run's fights (docs/milestones/chamber-runs.md, "Rewards"), each told by its symbol over the door and cleared for each player's chest from the table of its name; `hosted_as` `fight`, so they stand in the fight's templates. A run whose save cannot fill a kind's chest three different ways has no door to it (`ChamberRules.leave_out_thin`) |
| `lair` | `mini_boss` | the mini boss's lair (the owner, 2026-12-08): behind cracked rock, hidden and found as a secret room is; its sign (a skull, in Bone's light) shows at the found doorway; entered, it seals like a fight room until the mini boss and all it brought are down; each player's chest from `lair` (a rare relic or staff). Placed in a secret room's place by the run's kind table (`KindRule.replaces`); with no mini boss for the biome, never |
| `chamber_mini_boss` | `mini_boss` | the middle room of a chamber run's level (the owner, 2026-12-24), which every party passes (`ChamberRules.mini_boss_row`), its mini boss the biome's own (`home_first`): in the `lair` templates (`hosted_as`), behind no rock; its sign a horned skull in Bone's light, since the lair's skull has the boss's outline; each player's chest from `chamber_mini_boss` |
| `chamber_cards` | `enemies` | a chamber run's fight for cards (docs/milestones/chamber-runs.md): a fight in any `fight` template (`hosted_as`), its foes dropping no cards, each player's chest from `chamber_cards` |

## Allowed files

`.tres`, plus `.uid` and `.license` files. Limit: 1 MB per file.

## Example to copy

`fight.tres` (a plain fight) or `shop.tres` (a fill with a table).

History and reasons: [docs/history/content-room_kinds-README.md](../../docs/history/content-room_kinds-README.md).
