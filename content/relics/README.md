# Relics

## Purpose

Passive items found during runs. Some add a small bonus; the best change how spell components behave and so open new builds. Each relic should push a run in a direction, not just add numbers.

**Built in M3** (Run structure; see docs/ROADMAP.md). **The example to copy arrives with Claude's first relic in M3**; this README is updated then with its path.

## Contract

- A relic is one folder holding a `.tres` resource on the relic base class (arrives in M3), an optional `.gd` for new behaviour and an icon. Validators for missing or out-of-range values arrive with the base class.
- Content is discovered by folder through `core/registry`; no central list to edit.
- **An active relic** (the owner, 2026-11-20): a relic (`RelicBase`, an `ItemContent`) with an `active_use` (`ItemUse`: its heal and most health added, and its `cooldown` in seconds, **above 0**; a use is kept by default, so leave `consumed` unset) is usable: it binds to a d-pad arm and is used from there or the inventory. A use keeps it (its stat changes stay) and it recharges for its cooldown, a use pressed meanwhile refused ("That is still recharging."); the corner panel's cross and the inventory's ring show the recharge as a shutter sinking a whole row at a time. **The recharge is the relic's**, not its holder's: dropped mid-recharge it keeps recharging on the ground, whoever takes it takes it mid-recharge, a rejoining player keeps it, and a run's start begins ready. The content validator checks the use (`Registry.validate_items`) and refuses, naming the relic and the fix, a relic use that is consumed (a use would take the relic and its stat changes) and a kept use with a cooldown of 0.
- **Its tier** (`RelicBase.tier`, `LootTier`): 2 rare (the default), 3 very rare or 4 fabled; how it looks lying on the floor and in a chest (docs/milestones/run-loop.md, "Rarity tiers"). The checker refuses any other.
- A relic reacts to `core/` events and changes behaviour through the hooks `core/` provides. It never calls spells, enemies or other areas directly.
- Relics are owned per player (index 0–3). Rewards are rolled per player and never wait for anyone.
- It must be understandable from its description alone. Original name and text only.

## Allowed files

`.tres`, `.gd`, icon (`.png` or `.svg`), plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB for anything else. Typed GDScript only; no banned APIs.

## Steps

1. Copy the example folder and rename it.
2. Edit the `.tres` values (name, description, effect parameters). Write a `.gd` only for new behaviour.
3. Replace the icon and add its line to `art/manifest.json`.
4. Run the checks below, then open a PR using the template.

## Example to copy

Arrives with Claude's first content in M3. Do not guess its layout before then.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

Besides the general review:

- Does it add build diversity, or is it a flat upgrade every build wants?
- Is it balanced: is the trade-off clear, and is it fine with 1 and with 4 players?
- Does it work with all existing spell components, without breaking the spell limits?
