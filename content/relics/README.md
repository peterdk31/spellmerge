# Relics

## Purpose

Items found during runs, passive or used. Some add a small bonus; the best change how spell components behave and so open new builds. Each relic should push a run in a direction, not just add numbers.

**Built in the run loop** (docs/milestones/run-loop.md, "Relics"). **The example to copy is `content/relics/echoing_bell/`** (below).

## Contract

- A relic is one folder holding a `.tres` resource on the relic base class (`RelicBase`, core/base/relic_base.gd), its icons (`icon@2x.svg`, `icon.svg`), its `assets.json` and its own test `test_<id>.gd`. Its `problems()` and `graft_problems()` (`Registry.validate_items`) name what is missing or out of range.
- **What a relic does is mostly to cards** (the owner's answers 6 and B), all of it data on `RelicBase`, no code of its own:
  - **`grafts`** (`CardGraft`, core/base/card_graft.gd): a card added to every cast that matches, as if it stood in the staff, free of mana: on which carriers (`on_traits`, the carriers' tags; `on_carriers`; `where`: a cast's own carriers, a payload's, or both), which card (`card`: a modifier rides on that carrier; a trigger rides on it and fires its `payload` cards and a copy of the carrier, `copy_shots` and `copy_size`). It is compiled by the ordinary rules, so it does what its card does there and is wasted where its card is (docs/CARRIERS.md), and nothing grafts onto what a graft added but the next generation of a trigger's graft, below. The builder shows each grafted card on its carrier's row with the relic's small icon.
  - **`card_changes`** (`CardChange`, core/base/card_change.gd): a number changed on the cards it names (`kinds`, `ids`; `number`, `how`, `amount`), after a card's own numbers and its level.
  - `stat_changes` (`StatChange`, `RunStats` rows), for the few relics that bend the run rather than the spells.
  - **`ward`** (RL7b, an element of `RelicBase.WARD_ELEMENTS`: fire, frost, lightning): its holder takes none of that element's damage from any source (Combat's wards: told by the holder's Inventory, `relics_changed`); the hit still lands, its status, push and stop as ever, and a mixed hit loses only the warded share; burn's ticks, static's discharge and a reaction with the element in it are warded too. Its number shows the ward's sign. The corner panel shows each ward held, and the builder marks a cast that can hit its caster with the element's warning sign, struck through while a ward covers it. Ember Ward, Rime Ward and Spark Ward; **two copies of one ward ward as one** (a ward already takes all of its element).
  - **`passes`** (RL7c, one of `RelicBase.PASSES`: `self`, `team`): what its holder's own spells pass through, in the full sense: no damage, status, push or hit lands there, so the holder's triggers never fire there and homing never aims there (unlike a ward, whose hit still lands). `self`: its holder (Hollow Mantle: "Nothing you cast can touch you."); `team`: every other seat's wizard (Kindred Braid: "Your spells pass through your allies.": the holder's spells spare the team, the team's still hit the holder, and the holder is still hit by their own). Carried by its holder's relics' summary (`RelicEffects.passes`), which Combat hands the projectile manager; **two copies pass as one**. The corner panel shows each beside the wards (a hole through its shield, two figures), and a self ward strikes every warning sign in the builder. There is no friendly-fire setting (the owner, 2026-12-03): friendly fire is always on but for these.
  - **`walks_void`** (Void Step, the owner, 2026-12-09: "Void step: walk over it", "complete freedom"): its holder's body walks the void between a biome's pieces (the dark between the rooms and off a slab's edge) as floor; its built walls and mouths are as anyone's, the grid's outer ring keeps it in the bounds. **Its spells cross the void too** (the owner, 2026-12-09: "Spells can also cross if a player has the relic"): every shot, ray, beam and swing it casts (payloads and copies are its casts) flies over the void and through a doorway's mouth, still stopped by built walls, shut doors and stones (`ProjectileManager.F_VOID`, `RoomGrid.PAST_VOID`). Nothing else crosses the void: foes, other players and their spells, a soul or a staff ghost (an actor of its own). Carried by the summary (`RelicEffects.walks_void`), which the holder's Inventory hands its Mover (`Mover.sense_relics`), and Combat the projectile manager (`set_void_caster`); the body's move hands the room grid the mask (`RoomGrid.walk_mask`, core/projectiles/room_grid.gd, "The void and built walls"). A room's holes count as the void to it: it walks over them. Its dashes, leaps and teleports cross the void too (`Mover.jump_goal`). Entering a room from the void enters it as through its doorway, a gathered one's doors opened and a locked one left locked (gameplay/flow/README.md); on the void outside every piece its wearer is in no room. If the relic comes off over the void it falls back to the last floor it stood on (`Mover.last_ground`); downed there, it drifts back to it (`Actor.VOID_DRIFT_SPEED`), within its teammates' reach. A ground that draws its own walls (a tiled hall's `Walls/WallArt`; none in the crypt) keeps them: its edge is built, not the void, so the wearer crosses it only through its doorways. Two copies walk as one.
- **`hovers`** (Trailing Hem; the owner, 2026-12-22): its holder's body hovers for as long as it is worn: over props' ground and pits, never through a wall or a shut door, nor over the void between rooms (that is `walks_void`). Taken off over a pit, it falls. There is one hover, a wizard's and an enemy's alike, on while anything holds it up (gameplay/actor/README.md, "Hovering"); two copies hover as one.
- **Worn copies stack** (the owner, 2026-12-03; each copy worn in a slot of its own; a ward's or a pass's copies count once, above): a modifier's graft is one more card a copy (an echo's copies each echo once more), a card change applies once a copy, and a trigger's graft goes one generation deeper a copy (two Splitting Seeds: a split shot splits again); copies past `SpellLimits.GRAFT_COPIES` count for nothing, so nothing splits without end.
- **Only a worn relic does anything** (the owner, 2026-12-07: "Only equipped"): its holder wears relics in relic slots (`Inventory`'s, gameplay/actor/README.md: 2 by default, the run's rule `SessionRules.relic_slots`, up to 10 by meta progression); a relic taken fills a free slot, else is carried in the bag doing nothing until worn, the seat told at once (the inventory's Relics ring: A wears or takes off). Its grafts, card changes, ward, pass and stat changes all follow the worn set, and an active relic's use is refused while it is not worn ("Wear that relic to use it."), and it is on a d-pad arm only while worn (the owner's bug of 2026-12-29: put on, it takes the arm of the one it replaces, else a free one; taken off, it leaves it; bound unworn, it is refused); its recharge still runs, worn or not (it is the relic's).
- **One summary, one channel** (RL7c, the owner, 2026-12-03): what a holder's relics do is worked out once from the worn ones (relic slots, above), each copy counted (`RelicEffects`, core/base/relic_effects.gd), and told in one event (`relics_changed(actor, effects)`, by the holder's Inventory; `relics_asked` asks again after a snapshot); the holder's own Caster, in the same body, is handed the same summary by the Inventory (`Caster.set_relic_effects`), so a re-tell after a snapshot never rebuilds its staffs. Each consumer reads its part:

  | Effect | Field | Read by |
  | --- | --- | --- |
  | grafts and card changes | `shaping`, `key` | the holder's Caster (its compile caches key on `key`), which tells Spells (`Spells.sense_relics`) |
  | element wards | `wards` | Combat (`_wards`); the builder's plan (`staff_view`'s `wards`) |
  | self and team wards | `passes` | Combat, which hands the projectile manager its mask (`set_pass_through`); the builder's plan (`passes`) |
  | walking the void | `walks_void` | the holder's Mover (`Mover.sense_relics`), which its body's move reads (`Actor.move`); Combat, which tells the projectile manager its spells cross the void (`set_void_caster`) |
  | hovering | `hovers` | the holder's Mover (`Mover.sense_relics`, `hover_worn`) |
  | run stats | `stat_changes` | Rewards (`RunStats.value_with`, `all_with`) |
  | the corner panel's icons | `sign_bits()` | the HUD (`panels.gd`) |
  | the loot lean | `covers_self_hits()` | `LootLean.ward_lean`, of each relic on offer |

  A new kind of effect is a field of the summary, filled in `RelicEffects.of`, and its one consumer. A relic taken changes its holder's spells at once.
- Content is discovered by folder through `core/registry`; no central list to edit.
- **An active relic** (the owner, 2026-11-20): a relic (`RelicBase`, an `ItemContent`) with an `active_use` (`ItemUse`: its heal and most health added, and its `cooldown` in seconds, **above 0**; a use is kept by default, so leave `consumed` unset) is usable: it binds to a d-pad arm and is used from there or the inventory. A use keeps it (its stat changes stay) and it recharges for its cooldown, a use pressed meanwhile refused ("That is still recharging.", said by the seat's corner panel); the corner panel's cross shows the recharge as a shutter sinking a whole row at a time, with the seconds left in place of the count. **The recharge is the relic's**, not its holder's: dropped mid-recharge it keeps recharging on the ground, whoever takes it takes it mid-recharge, a rejoining player keeps it, and a run's start begins ready. The content validator checks the use (`Registry.validate_items`) and refuses, naming the relic and the fix, a relic use that is consumed (a use would take the relic and its stat changes) and a kept use with a cooldown of 0.
- **What a use does to its user's body** is an effect (the owner's first active relics, 2026-12-22): the use's `effect`, a `UseEffect` (core/base) with its numbers. The effects there are, in `gameplay/actor/uses/`:

  | Effect | What it does | Its numbers | Example |
  | --- | --- | --- | --- |
  | `VanishUse` | its user comes apart into glimmers; gone, nothing reaches it and its stick steers them where it comes back, by the rules of a walk: walls, shut doors, props and pits stop it, unless it hovers too | `move`, a `FadeMove`: `out_seconds`, `glow_seconds`, `in_seconds`, `steer_speed` | Glimmer Cape: 0.35, 1.0 and 0.35 s at 220 px/s, recharging 12 s |
  | `HoverUse` | its user hovers (`hovers`, above) for a while; at its end over a pit they fall, over a prop they glide off it | `seconds`, at least 1 | Thistledown: 4 s, recharging 16 s |
  | `StopTimeUse` | time stands still for everything not on its user's side: the enemies, whatever they cast and what lies on them (`Actors.stopped`, core/actors/README.md, "Time standing still"). Not used twice at once; no enemy wears it | `seconds` | Pocket Watch: 2 s, recharging 45 s |
  | `BreakShotsUse` | every shot of its user's enemies in its user's room is gone in that tick, breaks outwards from the user, and what it carried never comes; pools, fields and walls fade, a black hole ends without its collapse, a field lets go of what it caught. It hurts nobody; beams, swings and lobs are no shots and stay, and so do its user's side's own and those turned back. Never refused; no enemy wears it | `shatter`, a `ShotShatter`: how they break | Singing Glass: recharging 45 s |

  An active relic with one of these is a `.tres` with other numbers. **A new effect is a new script** there that extends `UseEffect` (`refusal`: why the body cannot now, said to its player and nothing spent; `begin`; `problems`; `reach` and `takes` for one that takes its user somewhere, so an AI knows where it can come back). An effect belongs to the body once begun: dropping the relic, or taking it off, does not end it. It recharges from the press. Its test uses `tests/support/relic_rig.gd`'s `_check_active_relic`.
- **Enemies wear relics too** (the owner, 2026-12-22): an enemy lists ids in `EnemyBase.relics`, and they work in its own Inventory as a wizard's do. What an enemy cannot wear is refused by what the relic does, never by its name (`RelicBase.foe_problems`, checked by `Registry.validate_enemy_relics`): the self and team wards, walking the void, run stats, a use that opens a pocket or that no enemy may do (`UseEffect.foe_problem`), and spell relics on an enemy with no staff. An active one waits for its AI to use it: a plan in its profile (`AIProfile.relic_plans`, gameplay/ai/README.md); it recharges as a wizard's. **A new field of `RelicBase` that means nothing on an enemy gets its line there**; `tests/gameplay/actor/test_foe_relics.gd` puts every relic on an enemy.
- **Its tier** (`RelicBase.tier`, `LootTier`): 2 rare (the default), 3 very rare or 4 fabled; how it looks lying on the floor and in a chest (docs/milestones/run-loop.md, "Rarity tiers"). The checker refuses any other.
- A relic reacts to `core/` events and changes behaviour through the hooks `core/` provides. It never calls spells, enemies or other areas directly.
- Relics are owned per player (index 0–3). Rewards are rolled per player and never wait for anyone.
- It must be understandable from its description alone. Original name and text only.

## Allowed files

`.tres`, `.gd`, icon (`.png` or `.svg`), plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB for anything else. Typed GDScript only; no banned APIs.

## Steps

1. Copy the example folder and rename it (the folder, the `.tres`, its `id`, the test and its `ID`).
2. Edit the `.tres` values: name, description (one line, understandable alone), `tier`, its grafts and card changes. A new kind of thing a card does is engine work in `core/`, not a relic's.
3. Replace the icons (Claude's are drawn by `tools/icon_art.py`, a function and a line in its `ICONS`) and their lines in the folder's `assets.json`.
4. Write its test on the relic rig (`tests/support/relic_rig.gd`: `_check_relic`, `_wizard`, `_shots_of_cast`; a ward's `_check_ward`; a pass's `_foe`, `_watch`, `_landed_on`, `_cast_out`): what it changes in play, and where it does nothing.
5. Give it a line in each chest table and the shelf (content/rewards, at its tier), or leave it out of all of them and let the foe that wears it lay it by a chance (`EnemyBase.relic_drops`, content/enemies/README.md; Trailing Hem).
6. Run the checks below, then open a PR using the template.

## Example to copy

`content/relics/echoing_bell/`: `echoing_bell.tres` (one graft: `echo` on every payload's carrier), `icon@2x.svg`, `icon.svg`, `assets.json` and `test_echoing_bell.gd`. A trigger's graft with a copy of its carrier: `content/relics/splitting_seed/`. A ward: `content/relics/ember_ward/`. A pass (the self and team wards): `content/relics/hollow_mantle/`. A card change on one card's number (a black hole's `collapse_bang`, which its carrier reads): `content/relics/big_bang/`. A body that walks the void: `content/relics/void_step/`. An active one: `content/relics/thistledown/`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
godot --headless --path . --script res://tests/support/run.gd -- res://content/relics/<id>/test_<id>.gd
godot --headless --path . --script res://tests/support/run.gd -- res://tests/core/test_card_rules.gd   # every graft on every carrier
```

## Review questions

Besides the general review:

- Does it add build diversity, or is it a flat upgrade every build wants?
- Is it balanced: is the trade-off clear, and is it fine with 1 and with 4 players?
- Does it work with all existing spell components, without breaking the spell limits?
