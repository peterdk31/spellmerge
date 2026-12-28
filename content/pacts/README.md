# content/pacts: the pacts

The pacts (meta progression MP13, docs/milestones/meta-progression.md, "Pacts"; the owner, 2026-12-15: pacts are optional harder run settings chosen in the hub, each paying more Runedust): chosen at the pact stone, the Binder's place on its islet. Found by the registry under `pacts`; nothing central lists one, so adding a pact is adding a folder, and deleting one is deleting it.

## Contract

- **A pact is one folder**, `<id>/`: `<id>.tres` (a `PactBase`, `core/base/pact_base.gd`), its icon `icon@2x.svg` (32×32 art pixels, 16×16 world units), its `assets.json` and its own test `test_<id>.gd`.
- **`PactBase`:** `id` (its folder's name, unique among every id of the content: a save keeps it; never reuse a deleted pact's), `display_name`, `description` (what it changes and what it pays, plainly), `icon`, `cost` (Runedust at the pact stone) or `deed` (a deed's id in `content/meta/deeds/`, done: unlocked free; a pact with no cost is its deed's alone), `effects` and `order` (its place in the stone's menu).
- **What it does** is its `effects`, `MetaEffect`s applied once while it is on, after the hub entries' (`MetaEffects.of`): any kind there is (`RuleEffect` for the run's rules, `StatEffect` for a run stat, `WizardEffect` for a wizard's base stat, below 0 to lower it, `WanderEffect` for the rule an enemy of no place comes by). **What it pays** is a `DustEffect` among them (every Runedust pile of the run that much richer: a shrine's, a boss's, a mini boss's, an elite's; answer 25), and a pact with none is a problem. A new kind of price is a new `MetaEffect` class in core/base, never a line here.
- **In play:** any seat buys a pact for sale (on at once: the owner's answer of 2026-12-16, "Buying turns it on") or turns an unlocked one on or off at the pact stone (the one place command; the last change wins). Pacts stack: every pact on applies, their dust bonuses added (answer 22). Stepping into the circle is each player's consent (answer 12): the run from the circle takes the pacts on with the hub's meta, and the circle's line says which ("Pacts: Thin Veil, Lean Purse"). The pacts on stay on: the save keeps them (the owner, 2026-12-16, "Stay on"), so every landing has them on, its wizards standing with them.
- **Meta content:** a pact for sale is `MetaContent` built at rank 1 when owned (as a blueprint built), so the Unlocked save has it; a deed's pact is unlocked there by its deed.

| Pact | Changes | Dust bonus | Unlocked by |
| --- | --- | --- | --- |
| `thin_veil` | the depth scaling's start and end × 1.25 (foes' health, the room budget) | +25% | 25 Runedust |
| `lean_purse` | `coin_drop_scale` × 0.7 | +20% | the deed `run_won` (beat the Favourite) |
| `brittle_staff` | every wizard's most health × 0.75 | +30% | the deed `old_broom_flawless` (the Old Broom downed, no wizard hit in its fight) |
| `lost_flock` | the Shepherd comes from the first place on (the third), in 60% of the fight rooms (25%), up to 2 together, 3 with three or four players (1), on top of the room's foes (in place of some) | +20% | 30 Runedust |

## Adding one

1. Copy `thin_veil/` to `<id>/`, rename its `.tres` and test, and set its fields and effects (a `DustEffect` among them).
2. Draw its icon (`icon@2x.svg`, palette colours, a one-pixel outline) and list it in its `assets.json`.
3. For a deed's pact, add the deed (`content/meta/deeds/<id>.tres`) if it is new.
4. Run its test and `tests/core/test_pacts.gd`, which checks every pact of the content (no problems, its deed exists, its id is no other content's).

## Allowed files

`.tres`, `.svg`, `.gd` (its test), `assets.json`, plus `.uid`, `.import` and `.license` files. 1 MB per file. Original names and art only.
