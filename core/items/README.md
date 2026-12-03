# Items

## Purpose

What an item is ([docs/milestones/items.md](../../docs/milestones/items.md), "The model"): the kinds table and the stack. Who holds stacks is the actor kit's `Inventory` (`gameplay/actor/inventory.gd`); items on the ground are the Items area's (`gameplay/items/`).

## Contract

- **`item_kinds.gd` (`ItemKinds`):** one row a kind in `RULES` (staff, card, relic, potion, ...): its bag (`bag_of`, `kind_in`, `kinds_in`; the bags in order `BAGS`), whether it stacks (`stacks`), its registry folders and class (`content_of`, `is_content`), what can be done with one held (`can`: DROP, DROP_ONE, HAND), whether it is used (`usable(bag, id, registry)`, `use_of`), its content (`content(kind, id, registry)`), its premade folders (`premade_of`). `stack_of(resource)` is a resource as a stack (null for what is no kind's): what a room's item placement lays. **Nothing else names a kind to decide something:** a new kind is a row and its own code.
- **`item_stack.gd` (`ItemStack`):** a kind, an id and a count; a staff stack also its `number`, its `StaffBase` (never changed: its look), its rolled numbers (`rolled`, a `StaffNumbers`, null for a premade staff), its cards by slot (exactly its slots long: `fit`) and the mana it keeps off a hand. `card(id, count)`, `of_staff(base, cards)`, `of_rolled(base, numbers, cards)`, `copy()`. **Every reader of a staff's numbers asks the stack** (run loop RL5a): `numbers()` (the rolled ones, else its `StaffBase`'s), `slots()`, `shown_name()`, and `as_staff()`, the `StaffBase` it casts and shows as (a rolled staff's made once of its numbers and name on its look, `StaffNumbers.applied_to`): what the Caster's hand, the inventory's plan for the builder and the HUD, and an AI's guess of a build take. Never read a staff's numbers off `stack.staff`.
- **`staff_numbers.gd` (`StaffNumbers`):** a staff's numbers apart from its look (`FIELDS`: slots, max mana, mana regen, cooldown, wind-up, the cast delay `first_wait`, spread) and its rolled name; made once and never changed (FROZEN). `of_base(base)`, `applied_to(base)`, `problems()` (within `StaffBase.ranges()`, a name of letters and spaces), `lines()` (as the builder shows them).
- **`staff_roll.gd` (`StaffRoll`) and `staff_roll_rules.gd` (`StaffRollRules`):** rolled staffs (docs/milestones/run-loop.md, "Rolled staffs"). `roll(rules, dice)` is a pure function of a roll tier's rules (`content/staff_rolls/<id>.tres`, registry folder `StaffRoll.FOLDER`) and the caller's dice (`dice_of(sim, purpose, key, counter)`: `DICE` rolls, the caller counting one a roll under its own purpose): a head, a spend split over the numbers so their weighed qualities add up to it (a trade-off: one high leaves less for the rest), each number a whole step (`STEPS`) in its range, maybe a card and a sigil, a name from the rules' words by its best number. `value(numbers)` (0 to 1, on one `SCALE` for every staff, premade too) and `tier_of(numbers, with_sigil)` (cut at `TIER_AT`: the common rules' bottom half common, top fifth rare, top twentieth very rare, top two hundredth fabled; a sigil one tier up). Where rolled staffs come from (chests, altars, elites) is RL5b's: a chest's or an altar's staff line (gameplay/rewards, `StaffLines`) and an elite's staff (Run, as the room is filled). **`staff_row.gd` (`StaffRow`):** a staff as plain values (`of(stack)`, `stack_of(row, registry)`: its head's id, its numbers by `StaffNumbers.FIELDS`, its name, cards and sigils), what `run_room_filled` carries of each elite's staff, so no area hands another its objects. **The recharge travels with the item:** `recharge_left`, `recharge_whole`, `start_recharge`, `step_recharge` (at each of `RECHARGE_STEPS`), counted down by whoever holds it with the simulation's delta. A loadout carries no recharge.
- **`item_looks.gd` (`ItemLooks`):** how an item looks to people, one answer for every kind (`of(kind, id, registry, spells)`: `name`, `icon`, `description`): a card's from Spells, a staff's from its `StaffBase`, any other from its `ItemContent`. Rewards, shops and the inventory show items through it.
- **Currency bag:** coins (`CoinBase`), keys (`KeyBase`, content/keys) and rerolls (`RerollBase`, content/rerolls; `ItemKinds.REROLL`, id `RerollBase.REWARD`) are one stack each in the `currency` bag, dropped one copy at a time; a bag of several kinds tells them apart by id (`kind_in`). A reroll is spent by X in the reward picker; there is no room reroll.
- **An item is usable exactly when it has a use:** `ItemContent.use_of()`, an `ItemUse` (core/base), the one place that says what using it does, whether it is `consumed` (a potion, `ItemUse.drink`) or kept (**the default**), and its `cooldown` (a relic recharges, refused meanwhile). Binding, auto-bind, quick-use and the inventory's Use all go through `ItemKinds.usable` and `use_of`, never the kind.
- **Validation:** `ItemUse.problems` (does something; cooldown 0 or more, a kept use's above 0) and `RelicBase.problems` (a relic's use is never consumed), through `Registry.validate_items`.
- **`loot_tier.gd` (`LootTier`):** an item's rarity tier, common, uncommon, rare, very rare or fabled (`TIERS`, `NAMES`; docs/milestones/run-loop.md, "Rarity tiers"), the one place it is worked out: `of(stack, registry, spells)`, `of_item(kind, id, registry, spells, level)`. A card's from its own `rarity` (`SpellComponent`, set by hand on a few), else its complexity (`of_card`, through `Spells.component_tier`: no script here reads a card), a tier up for each level above 1, never past fabled; a staff's (a stack's) from its numbers, rolled or premade (`StaffRoll.tier_of`), a tier up with a sigil on it; a sigil's and a relic's their own `tier`; everything else common. Items' and Rewards' views carry it; the tiers' colours (`RAMPS`, `colour_of`) are for the views only.
- **`ground_sight.gd` (`GroundSight`):** the answer to `ground_looked`: up to `MOST` items, nearest first, each its number, place, in reach or not, and its stack (read only). Made once per asker, filled again each look; DERIVED to whoever holds it.
- **Simulation:** a simulation folder (`StateWalk.FOLDERS`): a held stack is state, walked and snapshotted member by member (its `rolled` one FROZEN leaf, its `as_staff` cache DERIVED); no clock or dice here (`StaffRoll` takes the caller's). A rolled staff's numbers travel in the player loadout too (`PlayerLoadout.set_staff_rolled`, its ROLLED section; a loadout from before reads as premade staffs).

## Allowed files

Claude only, like all of `core/`. Typed GDScript.

## Steps

A new roll tier of staffs: a `StaffRollRules` file in `content/staff_rolls/` (its README). A new kind: a row in `ItemKinds.RULES` (and its bag in `BAGS` if new), then the code that makes it do something. A new question every kind answers: a key in every row and a function here.

## Example to copy

`ItemKinds.RULES`' card row.

## Validate

```sh
tools/ptest.sh 8 'test_item_kinds|test_inventory|test_loot_tier|test_staff_roll'
```

Tests: `tests/core/test_staff_roll.gd` (every rolled number in range and on its steps, the budget held, the roll a function of its rules and dice, the common rules' tier shares, a staff's tier by its value, a rolled staff casting by its numbers through a snapshot, a loadout carrying them, Items' view), `tests/core/test_loot_tier.gd` (each card's, sigil's and relic's tier, a level's step, the views carrying it), `tests/core/test_item_kinds.gd` (the table against every content folder it names, a use kept by default, the relic checks), `tests/gameplay/actor/test_inventory.gd`, `tests/gameplay/items/test_relic_recharge.gd`, `tests/gameplay/player/test_usable_items.gd` (every item usable exactly when it has a use).

History and reasons: [docs/history/core-items-README.md](../../docs/history/core-items-README.md).
