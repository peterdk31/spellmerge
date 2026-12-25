# Items (`content/items`)

## Purpose

Premade items (items I6, [docs/milestones/items.md](../../docs/milestones/items.md)): things lying in a room for anyone to take, made as data. Staffs first: a premade staff is a staff with a build in it. The hub shows none (hub awakening HA-C, the owner's answer 5): **the hub's cheat code gives every premade staff** with every card (`Inventory.dev_staffs`, gameplay/flow `_on_all_cards_requested`). The registry finds them under `items` (`ItemKinds.premade_of`).

## Contract

- **One folder each:** `staffs/<id>/` with `<id>.tres` (a `StaffItem`, core/base/staff_item.gd) and its own test `test_<id>.gd`. Deleting one is deleting its folder.
- **`StaffItem`:** `id` (the folder name), `display_name` (shown near it on the ground; empty: its staff's), `staff` (a `StaffBase` of `content/wizard/staffs/`: its slots, numbers and head) and `cards` (card ids by slot, no more than the staff's slots; `problems()`). Taken, it is that staff with those cards like any other (its stack's id is its staff's), so nothing else knows it was premade.
- **Where it lies**, if anywhere, is the room's: an `ItemStandIn` (tools/item_stand_in.gd) in the room's scene with the item picked in the Inspector. The hub places none (`tests/content/rooms/test_hub_data.gd`).
- **The normal staffs** (the owner, 2026-11-20, on #891: real, balanced builds beside the crazy ones, so players and bots have real choices), each on a starter staff (6 slots, a starter's mana and cooldown) with its own test (sound, no card wasted, a fair staff): `firebolt` (fire on a bolt, the moon staff), `frost_seeker` (a homing frost bolt, the crystal staff) and `twin_bolt` (a bolt and +2: three bolts in a fan, the curl staff). The test bots hold only these, never a dev staff or the Wild star (tests/bots/README.md): the mender holds the Firebolt. A card can lie there too, picked from `content/spells/`.
- **The premade builds** (2026-11-14): `glacier_engine`, `hammer_of_the_faithless`, `corpse_bloom`, `death_from_every_sky` and `the_mutiny`, five of the crazy builds, on the `dev` staff (20 slots, no cooldown, a million mana) because none of them fits in four slots. Taken into a run they keep the dev staff's numbers: they are for trying builds out, not for a fair run.
- **The showcase builds** (crypt rework CR-S, 2026-11-16: the owner's "Move the staffs to the hub", the sandbox's two start builds), on the `dev` staff too, each with its own test (no card wasted):
  - `frostfire_cascade`, the Frostfire Cascade: the most shots. A fire nova of bolts with three +3 (80 shots) whose every shot, as it ends, fires a frost nova of bolts with three +3 (80 each, 6,400 in all): past the desktop's projectile cap, which it holds for a few seconds (until 2026-11-27 Split multiplied: 216 each at an eighth of the damage, #972). The hub storm benchmark casts it (tests/benchmark/hub_storm.gd), and the replay tests' scripted player holds it (tests/support/replay_run.gd), both from the cheat code.
  - `patient_sentry`, the Patient Sentry: a totem turret. It plants three totems, the first taunting (the foes go for it), which keep firing a homing fire, frost and lightning bolt (the lightning one sets off a chaining lightning atom on hit).
- A premade staff lying in a room is an ordinary item (owner, 2026-11-13): not endless and with no rules of its own.
- **Curios** (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds"): a usable item that is no potion, kept in the potions bag (`ItemKinds.CURIO`, whose row's `ids` name each one, as the currency's kinds name theirs), its tier its own (`LootTier`). One folder each, `<id>/` with `<id>.tres` (a `CurioBase`, core/base/curio_base.gd: `id`, `display_name`, `description`, `icon` and `icon_small`, `tier`, and its `use`, an `ItemUse`), its icons drawn by `tools/pickup_art.py` (`icon@2x.svg`, 32 by 32 art pixels, and `icon.svg`), its `assets.json` and its own test `test_<id>.gd`. The registry finds it under `items` beside the premade staffs (each read by its class, `ItemKinds.kind_of`). A reward table names it by `kind = &"curio"`.
  - **`rift_shard`**, the Rift Shard: fabled; its use (consumed) opens a pocket world's portal where it is used (`ItemUse.opens_pocket`: the player controller's `pocket_open_requested`, which Flow answers, gameplay/flow/README.md, "Pocket worlds"). One may lie in a pocket world's chest (content/rewards `pocket`).

## Allowed files

`.tres`, `.gd` (the tests), plus `.uid` and `.license` files. Images only if an item brings art of its own (with an `assets.json`): a curio's icons. Limit: 1 MB per file. Typed GDScript only; no banned APIs.

## Steps

1. Copy `staffs/wild_star/` and rename the folder, the `.tres` and the test.
2. Set its `id`, name, staff and cards.
3. Place it in a room with an `ItemStandIn`.
4. Run the checks below.

## Example to copy

`staffs/wild_star/`: the Wild star, the star staff holding lightning, chain, +2 and bolt (no card wasted: its test). A curio: `rift_shard/`.

## Validate

```sh
tools/check.sh
tools/ptest.sh 8 'test_rift_shard|test_usable_items|test_wild_star|test_firebolt|test_frost_seeker|test_twin_bolt|test_hub_data|test_item_kinds|test_content_determinism'
```
