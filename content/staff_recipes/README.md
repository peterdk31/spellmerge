# Staff recipes (`content/staff_recipes`)

## Purpose

The ideas elites' rolled staffs are built from (docs/milestones/run-loop.md, RL5b; the owner, 2026-12-23: elites' staffs are "not very well put together, often having unusable card combinations. They could use some bullet patterns"). One file an idea: the cards that make it, the choices among them and the slots left open. `EliteStaffs` (gameplay/run) draws one that fits the staff's tier and slots, the elite and the part the staff has among its others, and `StaffBuilder` (core/items) fills it with the run's dice. The registry finds them under `staff_recipes` (`StaffRecipe.FOLDER`); nothing lists them.

## Contract

- **One file each:** `<id>.tres`, a `StaffRecipe` (core/items/staff_recipe.gd), `id` the file's name, `idea` the idea in a line, for whoever tunes it.
- **`slots`**, in staff order, each one card: a card's id (`nova`), several to draw one of (`katana hammer scythe`), or an open slot: `any_element`, `any_modifier`. An open slot takes only a card that does something there, and stays empty where none does or the staff has no room.
- **Every filled build is checked whole** on the staff it is for (`BuildCheck`): no card wasted, payable, not too slow, every cast hurts a foe and not its own caster, none heals the foe or takes too much at once. A recipe may name a card that is locked: a run without that card skips the recipe.
- **`role`**, what the staff is for, so an elite's staffs go together (`EliteStaffs.PLANS`): `pattern` (shots to read and walk through), `aimed` (sent at one wizard), `ground` (what lies, stands or rolls on the floor), `close` (for a foe near by).
- **`suits`**: `far` for an enemy that keeps its range, `near` for one that goes in to strike (its profile's `aggression`, `EliteStaffs.NEAR_FROM`). No curtain for one that would walk through it itself.
- **`least_tier`** (0 common to 4 fabled): its own cards must fit that tier's build (`EliteStaffs.BUILD_CARDS`: 2, 3, 4, 5, 6 cards). A richer staff draws it less the further it lies above.
- **`least_reach`**: how far off every cast must still serve, so no card drawn turns an aimed shot into one at the caster's feet. `weight`: how often it is drawn.
- **A pattern leaves a way through.** The test plays it bare, with no wind-up to read, again and again with an aimed staff in turn, and works out every place a wizard could walk to (`tests/support/way_through.gd`): from every side, near and at the range an elite keeps, one must be left, and no shot flies faster than 500 pixels a second. The solver knows shots, rings and lobs, not beams, saws or thunderbolts, so a pattern has none of those as its body.
- **Mind the elite.** What a trigger casts can hurt its caster: a ring let off by a shot still beside the elite, or a totem's shots, cost it more health than the wizards did. Let bursts happen far out.
- **Its price:** measure a new one (below) beside the others of its tier: how long the elite lives, what it takes of the bots, and what it takes of itself.

## Allowed files

`.tres` and this README. Limit: 1 MB per file.

## Example to copy

`ring.tres`.

## Validate

```sh
tools/ptest.sh 8 'test_staff_recipes|test_staff_builder|test_build_check|test_elite_staffs'
# What one recipe costs two reading bots, six fights at depth 5 (leave --recipe out for elites as they are rolled):
godot --headless --fixed-fps 60 --path . --script res://tests/bots/elite_fights.gd -- --depth=5 --fights=0-5 --recipe=ring
# A picture of each pattern and the way through it:
xvfb-run -a godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_elite_patterns.gd
```
