# content/meta: the hub's entries and deeds

Meta progression's own content (docs/milestones/meta-progression.md, "An unlock or an upgrade is one folder"): what a save can build at the hub with Runedust, rank by rank, and the deeds that unlock things free. Everything here is found by the registry under `meta`; nothing central lists it, so adding one is adding a folder or a file, and deleting one is deleting it.

## Contract

- **A hub entry is one folder:** `<id>/` with `<id>.tres` (a `MetaEntry`, `core/base/meta_entry.gd`) and its own test `test_<id>.gd` (it is valid and says what it is; once its effects are applied, that each rank does what it says). Its icon (`icon@2x.svg`) and `assets.json` come with the hub's place menu, which shows them (step MP6).
- **`MetaEntry`:** `id` (the folder's name), `display_name`, `description` (what a rank does, plainly: "+15 starting coins a rank"), `icon`, `place` (the hub place that offers it: `runekeeper` or `armory`, `MetaEntry.FIRST_ISLAND_PLACES`, or a folk's `place`; a new place comes with its folk's folder), `ranks` (how many times it can be built, at least 1), `costs` (the Runedust each rank costs, in order, one a rank; empty only for an entry its `deed` unlocks free), `deed` (optional: a deed's id), `needs` (meta ids a save must hold first: an entry, a deed or a folk), `effects` (`MetaEffect`s, each applied once a rank built: a `StatEffect` holds one `StatChange` of a `RunStats` row, a `RuleEffect` one `RunRuleChange` with no flag; core/base, `MetaEffects.of`) and `order` (its place in its place's menu). How it unlocks is plain fields any entry may have, never an enum of ways.
- **A deed is one file:** `deeds/<id>.tres` (a `DeedRule`, `core/base/deed_rule.gd`): `id`, `display_name`, `description` and `conditions` (`DeedCondition`s on one run, all of which must hold at its end: a run `fact`, an optional `id`, `at_least` and `at_most`; -1 is no bound). An entry, a pact, a perk or a card's or item's blueprint rule names it by id.
- **One namespace of meta ids:** entries, deeds and folk (`content/folk`) never share an id. **Never reuse a deleted entry's or deed's id:** a save that built or did it keeps the id, which then means nothing; reusing it would hand that save the new thing.
- **A locked card, relic or sigil** says so in its own `.tres`, not here: `blueprint` (a `BlueprintRule`: `cost`, 0 for its tier's price, and `deed`, an optional deed's id). No rule: the core set, unlocked on every save.
- **Numbers are data:** every cost and effect is in the entry's file, so a balance pass touches content only.
- **Checked** by the registry's meta validator (`Registry.validate_meta()`, `MetaValidator`; a warning a problem in a debug build, `tests/core/test_meta_content.gd` fails on any): each entry's and deed's `problems()` (a cost list of the wrong size, a rank below 1, ...), its place is known, the deeds and needs it names exist, its needs make no cycle, no id is found twice, and every blueprint rule's deed exists.

| Entry | Place | Ranks | Costs | A rank |
| --- | --- | --- | --- | --- |
| `full_purse` (Full Purse) | `runekeeper` | 3 | 10, 20, 30 | +15 starting coins (a `StatEffect` of `start_coins`) |

| Deed | Asks | Unlocks |
| --- | --- | --- |
| `old_broom_downed` (Down the Old Broom) | `bosses_down`, id `old_broom`, at least 1 | nothing yet (MP15 names the first unlocks) |

**A deed's facts** are the run's facts Progression counts (`gameplay/progression/run_facts.gd`, `RunFacts.FACTS`: `won`, `players`, `rooms`, `bosses_down` by id, `reactions_found` by id, `seats_downed`, `pacts_on`); a deed naming any other never holds, and `tests/gameplay/progression/test_progression.gd` fails on it. A deed is checked once, at a run's end, never in a dev run (gameplay/progression/README.md).

## Allowed files

`.tres`, `.svg` or `.png` icons, `assets.json`, its `test_<id>.gd`, a `README.md`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file.

## Example to copy

`full_purse/`.

## Validate

```sh
tools/check.sh
godot --headless --fixed-fps 60 --path . --script res://tests/support/run.gd -- res://tests/core/test_meta_content.gd res://content/meta/full_purse/test_full_purse.gd
```
