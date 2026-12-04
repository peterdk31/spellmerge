# content/sigils: sigils

A sigil is an inventory item put on a whole staff, not a card in it (docs/milestones/staff-language.md, L4; the owner, 2026-11-25): while its condition holds, the staff casts by itself, along its holder's aim, at its own cooldown and mana, and its holder may still press it. A chest (a sigil line of the treasure, challenge, secret and boss tables, a third of each; a seat's first chest holds one, docs/milestones/run-loop.md, RL3b) or the shop's shelf puts one in the sigils bag; the inventory menu puts it on one of its holder's staffs and takes it off again (the commands `sigil_put_requested` and `sigil_take_requested`). A staff holds at most 3, no two the same, and keeps them wherever it goes (`ItemStack.sigils`). An enemy's staff entry may name some (`StaffCards.sigils`; its staff must wind up, so its telegraph warns). The registry finds each under `sigils` (`ItemKinds.SIGIL`'s row).

## Contract

- **One folder each:** `<id>/` with `<id>.tres` (a `SigilBase`, `core/base/sigil_base.gd`), its `icon@2x.svg` (32 by 32 art pixels, `icon`) and `icon.svg` (16 by 16, `icon_small` for the HUD's small cells; both drawn by `tools/icon_art.py`), its `assets.json` and its own test `test_<id>.gd` (on `tests/support/sigil_rig.gd`: it holds and does not hold, at its staff's own pace, and its clocks come back through a snapshot). Deleting one is deleting its folder (and its lines in the reward tables and any enemy's staff entry).
- **`SigilBase`** (an `ItemContent`): `id` (the folder name), `display_name`, `description`, `icon`, `when` (a condition of `SigilBase.WHENS`: `hurt`, `close`, `kill`, `still`, `move`, `full`, `drained`, `beat`, `souls`), `amount` (its bounds and meaning by condition in `SigilBase.AMOUNTS`: a share of its holder's most health for `hurt` or of its staff's pool for `drained`, pixels for `close`, seconds for `kill`, `still`, `move` and `beat`, seconds between its souls for `souls`, unused for `full`), `tier` (its rarity, `LootTier`: 1 uncommon, the default, or 2 rare) and `words` (what the HUD says after "By itself"; a summoning sigil's whole line). `problems()` must be empty. A new condition is a name in `WHENS`, its bounds in `AMOUNTS` and a line in `Caster.sigil_holds` (a summoning one: `Caster._step_souls`); a condition that needs a clock keeps it in the Caster (`_kill_since`, `_move_since`, `_still_for`, `_beat_since`: state, run only while a staff holds a sigil).

| Sigil | Its staff casts by itself while |
| --- | --- |
| `cast_when_hurt` | its holder is below half health |
| `cast_when_close` | a foe is within 96 px of its holder (rare) |
| `cast_on_kill` | for 0.5 s after its holder's kill (rare) |
| `cast_when_still` | its holder has not moved for 0.4 s |
| `cast_after_move` | for 0.3 s after a move its holder's spell made ends |
| `cast_when_full` | that staff's pool is full |
| `cast_when_drained` | that staff's pool is below a quarter of its most (rare) |
| `cast_every_beat` | once every 3 s of its own, counted from its last cast by itself (rare) |

**A sigil that summons** (`when` `souls`, `SigilBase.SUMMONS`, `summons()`; the owner, 2026-12-04) is a kind of its own: its staff never casts by itself and its holder cannot cast it at all (`Caster.may_cast`: a press only puts it on show, an AI never weighs it; a wind-up or a sustained card of it on as the sigil goes on ends). Instead, while the staff is on a hand, it calls a soul every `amount` seconds (`entity_spawn_requested` of kind `SigilBase.SOUL`, its tag the hand) and Entities makes it while that staff has fewer than `SigilBase.MOST_SOULS` (4) out (each summoning staff its own: two give up to eight): pale blue-white ghosts of the staff that keep by their holder, fight by the enemies' AI on their holder's side and cast its cards at their own cooldown and mana; a fallen one comes back after a while. The staff leaving the hand, losing the sigil or being built again sends them away. The souls are gameplay/ai's (gameplay/ai/README.md, "Souls").

| Sigil | Its staff |
| --- | --- |
| `staff_souls` | calls a soul every 2.5 s, up to 4 per staff, which cast it; its holder never does (rare) |

## Allowed files

`.tres`, `.svg` or `.png` icons, `assets.json`, its `test_<id>.gd`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file.

## Example to copy

`cast_when_hurt/`.

## Validate

```sh
tools/check.sh
tools/ptest.sh 8 'sigil|test_item_kinds|test_reward_tables'
```
