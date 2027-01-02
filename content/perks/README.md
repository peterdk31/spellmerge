# content/perks: the perks

The perks (meta progression MP14, docs/milestones/meta-progression.md, "Perks: unlocks in groups"; the owner, 2026-12-15: perks are unlocks sorted into groups, one of each group active at a time, set by the party at the perk satchel): bought and set at the perk satchel, the Steward's place on its islet. Found by the registry under `perks`; nothing central lists one, so adding a perk is adding a folder, and deleting one is deleting it.

## Contract

- **A perk is one folder**, `<id>/`: `<id>.tres` (a `PerkBase`, `core/base/perk_base.gd`), its icon `icon@2x.svg` (32×32 art pixels, 16×16 world units), its `assets.json` and its own test `test_<id>.gd`.
- **`PerkBase`:** `id` (its folder's name, unique among every id of the content: a save keeps it; never reuse a deleted perk's), `display_name`, `description` (what it does, plainly), `icon`, `group` (a plain id: `greed`, `grit`, `pathfinder`; a new group is a perk naming a new one, shown as its id capitalised), `cost` (Runedust at the satchel) or `deed` (a deed's id in `content/meta/deeds/`, done: unlocked free; a perk with no cost is its deed's alone), `effects` and `order` (its place in the satchel's menu; a group's perks together).
- **What it does** is its `effects`, `MetaEffect`s applied once while it is set (`MetaEffects.of`, after the hub entries' and before the pacts'): a `StatEffect` of a run stat (`RunStats.ROWS`), every seat's. Each reader reads its own row of the run's meta ruling, never a perk by id; a new kind of effect is a new `MetaEffect` class in core/base, never a line here.
- **The satchel is one file:** `perk_satchel.tres` (a `PerkSatchel`, a `PlaceRows`: the place `perk_satchel`, its look `perk_satchel@2x.svg` drawn on the Steward's islet, and `price_step`). Its rows are made from every perk (`PerkRow`), each handed its group's other perks: a perk's price is its `cost` and `price_step` for each perk of its group already unlocked (10, 15, 20, 25 with a cost of 10 and a step of 5; the orchestrator's answer of 2026-12-17).
- **In play:** any seat buys a perk (it is set at once) or sets or takes off an unlocked one at the satchel (the one place command; the last change wins, two seats in one tick in seat order). Setting a perk takes off the other perk of its group: one a group at most. The run from the circle takes the perks set with the hub's meta, and the circle's line says which ("Perks: Dowsing Rod"). Each perk set or taken off is kept in the save (`perk_turned`, the save keeper's `SaveMeta.PERKS_ON`; MP14b, as the pacts), so every landing has them set again.
- **Meta content:** a perk for sale is `MetaContent` built at rank 1 when owned (as a pact bought), so the Unlocked save has it; a deed's perk is unlocked there by its deed.

| Perk | Group | What | How | Price |
| --- | --- | --- | --- | --- |
| `pocket_key` | pathfinder | a key at the start | `start_keys` +1 (Rewards, with the starting coins) | 10 |
| `cartographer` | pathfinder | special rooms seen on the map | `special_reveal` 1: every room whose kind's `shown_by` is it (shop, fountain, treasure, challenge, puzzle, rest, Spellmerger) on the map from a biome's start (Flow) | 10 |
| `dowsing_rod` | pathfinder | Rune Hollows seen on the map | `hollow_reveal` 1: every Rune Hollow on the map from a biome's start (Flow; answer 32) | 10 |
| `lucky_start` | pathfinder | a bonus chest in the first treasure room | `first_treasure_bonus` +1: one more offer each at the run's first clear of a table naming it (`RewardTable.first_bonus`: `treasure`), lying a step below the first (Rewards) | 10 |
| `spare_rune` | greed | an altar's first reroll free | `start_reward_rerolls` +1: a second reward reroll at the start (a reroll also refreshes an altar; Rewards) | 10 |
| `mergers_thumb` | greed | Spellmerger merges cost less | `merge_price_scale` × 0.75 (Rewards' merger, after `price_scale`) | 10 |
| `fences_eye` | greed | items sell for more | `sell_scale` × 1.5 (Rewards' altars) | 10 |
| `quick_hands` | grit | a downed teammate revived faster | `revive_scale` × 0.7 (Coop's revive hold, from the meta ruling) | 10 |
| `second_wind` | grit | an extra health pickup each world | `biome_heals` +1: a small healing potion by the party as each world of a run begins (Rewards; a walk-over drop into the bag) | 10 |
| `warded_start` | grit | a small shield at the start | `start_barrier` +2: two barrier charges on every wizard as each world of a run begins (Combat's barrier) | 10 |

`quick_hands` is shown as Quick Revive (the owner, 2026-12-21: "Rename the perk."); its id and folder keep the old name Quick Hands, as a save keeps a perk by its id (set, bought).

"Each biome" is read as each world of a run (a new map, `room_entered` of its first room): a world of two biomes gives its start heal and barrier once. A chamber run is one world: both come once, at its start, and the barrier goes along through the doors.

In a chamber run (`tests/gameplay/progression/test_perks_in_chambers.gd`, which plays every perk there; a new perk is added to it) the four Pathfinders find nothing to do: it has no treasure room (`lucky_start`), no key door (`pocket_key`: the key is given and opens nothing), and its map shows no room to come (`cartographer`, `dowsing_rod`: the door signs show what waits behind each).

## Adding one

1. Copy `pocket_key/` to `<id>/`, rename its `.tres` and test, and set its fields, its group and its effects.
2. Draw its icon (`icon@2x.svg`, palette colours, a one-pixel outline) and list it in its `assets.json`.
3. For a new run stat, add its row to `RunStats.ROWS` (core/base) and its one reader in the area that owns the thing it changes.
4. Run its test and `tests/core/test_perks.gd`, which checks every perk of the content (no problems, its deed exists, its id is no other content's, one a group at the satchel).

## Allowed files

`.tres`, `.svg`, `.gd` (its test), `assets.json`, plus `.uid`, `.import` and `.license` files. 1 MB per file. Original names and art only.
