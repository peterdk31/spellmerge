# content/meta: the hub's entries, deeds, drops and Runedust's numbers

Meta progression's own content (docs/milestones/meta-progression.md, "An unlock or an upgrade is one folder"): what a save can build at the hub with Runedust, rank by rank, and the deeds that unlock things free. Everything here is found by the registry under `meta`; nothing central lists it, so adding one is adding a folder or a file, and deleting one is deleting it.

## Contract

- **A hub entry is one folder:** `<id>/` with `<id>.tres` (a `MetaEntry`, `core/base/meta_entry.gd`), its icon (`icon@2x.svg`, 32 by 32 art pixels: 16 by 16 world units at 2x detail), its `assets.json` and its own test `test_<id>.gd` (it is valid and says what it is; once its effects are applied, that each rank does what it says). An entry is a row of its place's menu (`PlaceRow`, MP6): the one generic place menu (hud/menus/place) lists every entry naming its place, by `order` (the Runekeeper's boons; the Armory's ranks at its stands, MP11), and a seat's A there buys its next rank (Progression applies it: `MetaEntry.apply`).
- **`MetaEntry`:** `id` (the folder's name), `display_name`, `description` (what a rank does, plainly: "+15 starting coins a rank"), `icon`, `place` (the hub place that offers it: `runekeeper` or `armory`, `MetaEntry.FIRST_ISLAND_PLACES`, or a folk's `place`; a new place comes with its folk's folder), `ranks` (how many times it can be built, at least 1), `costs` (the Runedust each rank costs, in order, one a rank; empty only for an entry its `deed` unlocks free), `deed` (optional: a deed's id), `needs` (meta ids a save must hold first: an entry, a deed or a folk), `effects` (`MetaEffect`s, each applied once a rank built: a `StatEffect` holds one `StatChange` of a `RunStats` row, a `RuleEffect` one `RunRuleChange` with no flag, a `StarterCardEffect` `cards` more of each starter build's rank cards in its bag, `StarterBuild.rank_cards`; a `WizardEffect` `share_bp` basis points more of one of every seat's wizard's base stats, `stat` of `WizardSection.STATS`, read by Player; core/base, `MetaEffects.of`) and `order` (its place in its place's menu). How it unlocks is plain fields any entry may have, never an enum of ways.
- **A deed is one file** (the pacts' two, MP13: `run_won`, Lean Purse's, and `old_broom_flawless`, Brittle Staff's: the Old Broom downed with no wizard taking a hit in its fight, `bosses_unhurt`, MP13b): `deeds/<id>.tres` (a `DeedRule`, `core/base/deed_rule.gd`): `id`, `display_name`, `description` and `conditions` (`DeedCondition`s on one run, all of which must hold at its end: a run `fact`, an optional `id`, `at_least` and `at_most`; -1 is no bound). An entry, a pact, a perk or a card's or item's blueprint rule names it by id. `wakes` makes it wake a run's last foe (`RunDefinition.last_foe_waits`): `favourite_downed`, the Favourite beaten, whether the run was won or not.
- **One namespace of meta ids:** entries, deeds and folk (`content/folk`) never share an id. **Never reuse a deleted entry's or deed's id:** a save that built or did it keeps the id, which then means nothing; reusing it would hand that save the new thing.
- **A foe's drops are one file:** `drops/<id>.tres` (a `MetaDrops`, `core/base/meta_drops.gd`; meta progression MP5b): `id` (its file's name), whose (`enemy`, one foe's enemy id, or `elites_of`, a biome's id: every elite whose enemy data lists that biome), `dust` (a pile of Runedust, before the run's scale), `chance` (0 to 1; 1 always), `blueprints` (how many blueprints, MP9: each a locked item's the save has not found) and `blueprint_chance` (their own chance) and `when` (`death`: where it fell; `room_clear`: a mini boss of several bodies, once, as its lair is cleared, where its last body fell). One file a foe and a biome's elites. Rewards looks them up in the run's pool (`ContentPool.drops_for`); the foe's own data names nothing.
- **Runedust's numbers are one file:** `meta_rules.tres` (a `MetaRules`, `core/base/meta_rules.gd`): the party's factors for a shrine's pile by players (`dust_party_bp`), the streak and its cap (`dust_streak_bp`, `dust_streak_cap_bp`), a room kind's pile's growth a biome deeper (`dust_per_biome_bp`), all in basis points (10000 = × 1), and the boons' own numbers (`heal_drop_potion`: the potion a foe's healing drop is, `small_healing`); the scale's formula and its floors' order are in `MetaRules`' own documentation.
- **A locked card, relic or sigil** says so in its own `.tres`, not here: `blueprint` (a `BlueprintRule`: `cost`, 0 for its tier's price, and `deed`, an optional deed's id). No rule: the core set, unlocked on every save. Since MP9 every card, relic and sigil but the core set (the starter builds' 8 cards, a handful that deepens a spell plainly (`bigger`, `plus_two`, `faster_casting`, `homing`, `echo`; since 2027-01-02, docs/milestones/first-playthrough.md), Ember Ward, Splitting Seed, `staff_souls`, `cast_when_hurt`) has one: 118 items, 114 by blueprints and 4 by deeds (Big Bang `old_broom_downed`, `penta` `four_wizards_won`, `possess` `ten_reactions`, `portal` `every_build_won`).
- **The blueprint table is one file:** `blueprint_table.tres` (a `BlueprintTable`, a `PlaceRows`: the place that lists the blueprints, `blueprint_table`, and its look, `content/props/blueprint_table/table@2x.png`); its rows are made from the items' own rules, one a blueprint that drops, priced by tier from `meta_rules.tres`'s `blueprint_prices` (6, 8, 12, 20, 30) or the rule's own `cost`.
- **The tome is one file:** `tome.tres` (a plain `PlaceRows`: no rows of its own, the place `tome` and its look, `content/props/tome/lectern@2x.png`, drawn on the Scribe's islet); its rows are the entries naming `tome` (MP10).
- **What Heartwood grows is one file:** `staff_upgrades.tres` (a `StaffUpgrades`, a `PlaceRows` of the rack's place; kept staffs KS6): a `StaffLadder` a number, its rungs and the Heartwood each costs to reach. Turn a price or continue a ladder here; `tests/core/test_staff_upgrades.gd` checks it and the plan's sum.
- **The Staffsmith is one file:** `staffsmith.tres` (a `Staffsmith`, a `PlaceRows` of his place; docs/milestones/staffsmith.md): what the first place for a built-in card costs, how many times more each next one does, what another card costs as a share of that, and how often a card of each tier is drawn. Which cards come up is worked out from the card rules, never listed; `tests/core/test_staffsmith.gd` checks it.
- **Numbers are data:** every cost and effect is in the entry's file, every pile in its drops file, and Runedust's scale in `meta_rules.tres`, so a balance pass touches content only.
- **Checked** by the registry's meta validator (`Registry.validate_meta()`, `MetaValidator`; a warning a problem in a debug build, `tests/core/test_meta_content.gd` fails on any): each entry's, deed's, drops file's and the rules' `problems()` (a drops file naming no foe or two, no dust, a chance out of 0 to 1, one foe in two files; one rules file) (a cost list of the wrong size, a rank below 1, ...), its place is known, the deeds and needs it names exist, its needs make no cycle, no id is found twice, and every blueprint rule's deed exists.

| Entry | Place | Ranks | Costs | A rank |
| --- | --- | --- | --- | --- |
| `full_purse` (Full Purse) | `runekeeper` | 3 | 10, 20, 30 | +15 starting coins (a `StatEffect` of `start_coins`) |
| `rich_dead` (Rich Dead) | `runekeeper` | 3 | 10, 20, 30 | `coin_drop_scale` +0.1: foes drop 10% more coins |
| `lucky_find` (Lucky Find) | `runekeeper` | 3 | 10, 20, 30 | `loot_luck` +0.15: dropped cards a tier higher more often |
| `mending_drops` (Mending Drops) | `runekeeper` | 3 | 10, 20, 30 | `heal_drop` +0.03: each foe a 3% chance of a Small Healing Potion, walked over into the bag |
| `vitality` (Vitality) | `tome` | 3 | 15, 30, 45 | +10% most health for every wizard (a `WizardEffect` of `most_health` 1000; MP10; answer 48): read by Player |
| `might` (Might) | `tome` | 3 | 15, 30, 45 | +10% power, the damage of its spells (`power` 1000) |
| `focus` (Focus) | `tome` | 3 | 15, 30, 45 | +10% mana back a second on every staff (`staff_regen` 1000) |
| `stride` (Stride) | `tome` | 3 | 15, 30, 45 | +10% walking speed (`move_speed` 1000) |
| `armory_kit` (Armory Kit) | `armory` | 2 | 20, 40 | each starter build's next rank card in its bag (a `StarterCardEffect` of 1; MP11): read by Flow's Armory |

| Deed | Asks | Unlocks |
| --- | --- | --- |
| `old_broom_downed` (Down the Old Broom) | `bosses_down`, id `old_broom`, at least 1 | the relic Big Bang |
| `run_won` (The broken king) | `bosses_down`, id `favourite`, at least 1 | the pact Lean Purse |
| `four_wizards_won` (Four against the king) | `bosses_down`, id `favourite`, at least 1, `players` at least 4 | the card `penta` |
| `ten_reactions` (Ten reactions) | `reactions_found` at least 10 | the card `possess` |
| `every_build_won` (All different) | `bosses_down`, id `favourite`, at least 1, `distinct_builds` at least 1 | the card `portal` |

The three that ask for the Favourite count also when the party then loses to the wizard. Their ids say "won" since they once asked for a won run; saves hold them by those ids, so they stay.

| Drops | Whose | Runedust | Chance | Blueprints | When |
| --- | --- | --- | --- | --- | --- |
| `old_broom` | the Old Broom (the crypt's boss) | 20 | 1 | 2 | its death |
| `bound_three` | the Bound Three (the crypt's mini boss) | 15 | 1 | 1 | its lair's clear (its three staffs' last) |
| `spade`, `fishing_rod`, `rake`, `snuffer` | the mini bosses of the Graveyard, the Lost Shore, the gardens and the castle | 18, 21, 24, 27 | 1 | 1 | its room's clear |
| `last_mourner`, `castaway`, `shears` | the bosses of the Graveyard, the Lost Shore and the gardens | 24, 28, 32 | 1 | 2 | its death |
| `crutch`, `lightning_rod`, `favourite` | the castle's three bosses | 30, 34, 40 | 1 | 2 | its death; the Crutch's as the Cane is down too (its room's clear) |
| `crypt_elites` | every elite of the crypt | 5 | 0.1 | 1 at 0.05 | its death |
| `graveyard_elites` | every elite of the graveyard (one that lists both is paid once, by the first of these) | 5 | 0.1 | 1 at 0.05 | its death |
| `shore_elites` | every elite of the beach | 5 | 0.1 | 1 at 0.05 | its death |
| `gardens_elites` | every elite of the gardens | 5 | 0.1 | 1 at 0.05 | its death |
| `castle_elites` | every elite of the castle | 5 | 0.1 | 1 at 0.05 | its death |

**Every mini boss always drops some** (the owner, 2027-01-02: "The mini boss always drops some"), in the chamber run and the world run alike: a new one comes with its drops file, chance 1, more than the place's before it and less than its own place's boss (`test_dust_piles.gd`, `test_mini_boss_dust.gd`).

**A deed's facts** are the run's facts Progression counts (`gameplay/progression/run_facts.gd`, `RunFacts.FACTS`: `won`, `players`, `rooms`, `bosses_down` by id, `reactions_found` by id, `seats_downed`, `pacts_on`, `distinct_builds`, `bosses_unhurt` by id); a deed naming any other never holds, and `tests/gameplay/progression/test_progression.gd` fails on it. A deed is checked once, at a run's end, never in a dev run (gameplay/progression/README.md).

## Allowed files

`.tres`, `.svg` or `.png` icons, `assets.json`, its `test_<id>.gd`, a `README.md`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file.

## Example to copy

`full_purse/`.

## Validate

```sh
tools/check.sh
godot --headless --fixed-fps 60 --path . --script res://tests/support/run.gd -- res://tests/core/test_meta_content.gd res://tests/core/test_place_rows.gd res://content/meta/full_purse/test_full_purse.gd
```
