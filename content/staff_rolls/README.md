# Staff rolls (`content/staff_rolls`)

## Purpose

The rules rolled staffs are made by (run loop RL5a, [docs/milestones/run-loop.md](../../docs/milestones/run-loop.md), "Rolled staffs"; the owner, 2026-12-02: "every staff found is a new trade-off"). One file a roll tier: a chest line, an altar or an elite names a tier, and `StaffRoll.roll` (core/items) makes a staff by its rules with the run's dice. The registry finds them under `staff_rolls` (`StaffRoll.FOLDER`).

## Contract

- **One file each:** `<id>.tres`, a `StaffRollRules` (core/items/staff_roll_rules.gd), `id` the file's name. Today `common`, `uncommon`, `rare`, `very_rare` and `fabled`, the same ranges and weights, a richer spend, card and sigil a tier; and `elite` (RL5b: an elite's staff, rolled as its room is filled, `MapRules.elite_staff`), uncommon's numbers with always a card on it (its elite card goes in front of it), so the elite has something to cast.
- **Who names a tier** (RL5b): a chest's or the shelf's staff line (`kind = staff`, `id` the tier; content/rewards), and a biome's `MapRules.elite_staff`.
- **The balance** (RL5b): no tier spends past 0.94 of the whole, so no staff is best at everything (`tests/core/test_staff_roll.gd`'s balance check: over many seeds no staff of any tier has every number at 0.9 or better, and each richer tier is worth more on average than the one below).
- **`ranges`:** by number (`StaffNumbers.FIELDS`: `slots`, `max_mana`, `mana_regen`, `cooldown`, `wind_up`, `first_wait`, `spread`), `Vector2(worst, best)` in its own units (a cooldown's is long, short), within `StaffRoll.SCALE`. A number left out keeps its head's.
- **`weights` and the spend:** what each number's quality costs (as `StaffRoll.WEIGHTS`, so a roll's value is its spend), and the spend a share of the whole from `spend_low` to `spend_high`, its die raised to `spend_ease` (above 1 a high spend is rare). The common rules set where the tiers are cut (`StaffRoll.TIER_AT`): change them and `tests/core/test_staff_roll.gd` says whether the bottom half is still common.
- **What may be on it:** `card_chance` of one of `cards` (card ids) in its first slot, `sigil_chance` of one of `sigils` (sigil ids).
- **`heads`:** the content staffs (`content/wizard/staffs/`) it may look like, never the dev staff. **`words`:** by number, the word a staff whose best number it is gets before its head's name ("Quick Moon staff"), letters only; a number with no word never names a staff (today the five a player feels: slots Heavy, pool Brimming, regen Lively, cooldown Quick, wind-up Eager).
- `problems()` must be empty (the test checks every file).

## Allowed files

`.tres` and this README. Limit: 1 MB per file.

## Example to copy

`common.tres`.

## Validate

```sh
tools/ptest.sh 8 'test_staff_roll'
```
