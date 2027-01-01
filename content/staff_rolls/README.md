# Staff rolls (`content/staff_rolls`)

## Purpose

The rules rolled staffs are made by (run loop RL5a, [docs/milestones/run-loop.md](../../docs/milestones/run-loop.md), "Rolled staffs"; the owner, 2026-12-02: "every staff found is a new trade-off"). One file a roll tier: a chest line, an altar or an elite names a tier, and `StaffRoll.roll` (core/items) makes a staff by its rules with the run's dice. The registry finds them under `staff_rolls` (`StaffRoll.FOLDER`).

## Contract

- **One file each:** `<id>.tres`, a `StaffRollRules` (core/items/staff_roll_rules.gd), `id` the file's name. Today `common`, `uncommon`, `rare`, `very_rare` and `fabled`, the same ranges and weights, a richer spend, card and sigil a tier; and `boss`, what a boss leaves each player to pick from (`BossStaffs`, gameplay/rewards; the owner, 2026-12-29: no card, no sigil, and a spend of 0.7 to 0.78, below which they would look common and above which all three would be the best at everything).
- **Who names a tier** (RL5b): a chest's or the shelf's staff line (`kind = staff`, `id` the tier; content/rewards), and an elite's staff, whose tier is rolled by depth (`EliteStaffs`, gameplay/run: the chests' tier weights at the room's depth); its numbers are then that tier's, its cards a build put onto it ([content/staff_recipes](../staff_recipes/README.md)).
- **The balance** (RL5b): no tier spends past 0.94 of the whole, so no staff is best at everything (`tests/core/test_staff_roll.gd`'s balance check: over many seeds no staff of any tier has every number at 0.9 or better, and each richer tier is worth more on average than the one below). An elite's staffs keep to it too: only their cards are the elite's build.
- **`ranges`:** by number (`StaffNumbers.FIELDS`: `slots`, `max_mana`, `mana_regen`, `cooldown`, `wind_up`, `first_wait`, `spread`, `damage_mult`), `Vector2(worst, best)` in its own units (a cooldown's is long, short), within `StaffRoll.SCALE`. A number left out keeps its head's.
- **The ranges grow through a run** (the owner, 2026-12-29: "they should increase in stats progressively. And more than 12 slots should be ok later in a run"): a file's ranges are the first place's; in the later ones slots, pool, regen and damage are rolled in `core/items/staff_growth.tres`'s (`StaffGrowth`, by place), whatever the tier: most slots 12, 12, 14, 16, 16 and most damage 2, 2.1, 2.2, 2.4, 2.6. A staff's tier and price follow its numbers up to the first place's best (`StaffRoll.SCALE`), so later ones look somewhat rarer and cost somewhat more, and fabled stays special. An elite keeps a build of at most six cards (`EliteStaffs.BUILD_CARDS`).
- **The damage factor** (`damage_mult`, the owner, 2026-12-07): every tier of biome 1 rolls it from 0.5 to 2 (the owner: "0.5-2.0 sounds reasonable for biome 1"), weighed 2, the most of any number (it scales every hit, as a cooldown only paces a cycle), so a high damage costs a long cooldown, a small pool or slow regen. Its scale (`StaffRoll.SCALE`) runs from a quarter to 2; a later place rolls it past 2, which counts as 2 in what the staff is worth.
- **Rare kinds of their own** (`beach_parasol`, `broomstick`, `garden_shears`, `good_leg`, `last_word`, `weathercock`, `wellspring`: the unique staffs): a file with `boss_from` is a kind a boss may leave from that place of a run on, in the stead of one of its three staffs (`BossStaffs`). How often is one number for all of them, in `boss.tres`: `rare_chance` (1 in 5 of each player's pick). Which one: by `rare_own` (half the time) the fallen boss's own, whose id the file names in `boss_of`, else any whose place has come, each as likely. (The Crown and the Old Hat are in no pick: their bosses' falls hang them on the rack, `StaffBase.home_from`.) A file with no `ranges` gives its head's own numbers. `last_word` and `good_leg` always have their sigil on them (`sigil_chance` 1), which no other table or roll gives. `own_ranges` keeps its ranges as written in every place, past the grown ones and `StaffRoll.SCALE`. Its look is its one head's, whose `rarity` (`StaffBase`) is its tier, since its worth by numbers would call it less than it is. The Wellspring (20 to 24 slots, 800 to 900 mana, 300 to 700 a second, a cooldown of 0.2 to 0.05 s, damage x0.3 to x0.5) is weak with a plain Bolt and strong with a long row of cards: its price is the low damage and how seldom it is found, no limit.
- **`weights` and the spend:** what each number's quality costs (as `StaffRoll.WEIGHTS`, so a roll's value follows its spend; the damage factor's 2 over its range is `WEIGHTS`' 5 over its wide scale), and the spend a share of the whole from `spend_low` to `spend_high`, its die raised to `spend_ease` (above 1 a high spend is rare). The common rules set where the tiers are cut (`StaffRoll.TIER_AT`): change them and `tests/core/test_staff_roll.gd` says whether the bottom half is still common.
- **What may be on it:** `card_chance` of one of `cards` (card ids) in its first slot, each a card that works on a staff by itself (a carrier; the test tries each on many rolls), `sigil_chance` of one of `sigils` (sigil ids). A sigil that summons (`staff_souls`, a rare) is listed from `rare` up, never on a common or uncommon roll (the owner, 2026-12-04: "Yes, staffs and elites too"): on a wizard's hand it summons as the Warden's does, and an elite holding it calls souls against the wizards (gameplay/ai/README.md, "Souls"). So is one that copies (`copycat`, a rare); an elite holding it casts the closest wizard's last spell, and nothing before a wizard has cast. So is one that stays behind (`left_behind`, a rare): an elite holding it that dashes leaves a ghost of the staff, which winds up as the staff does before it casts.
- **`heads`:** the content staffs (`content/wizard/staffs/`) it may look like, never the dev staff. **`words`:** by number, the word a staff whose best number it is gets before its head's name ("Quick Moon staff"), letters only; a number with no word never names a staff (today the six a player feels: slots Heavy, pool Brimming, regen Lively, cooldown Quick, wind-up Eager, damage Mighty).
- `problems()` must be empty (the test checks every file).

## Allowed files

`.tres` and this README. Limit: 1 MB per file.

## Example to copy

`common.tres`.

## Validate

```sh
tools/ptest.sh 8 'test_staff_roll'
```
