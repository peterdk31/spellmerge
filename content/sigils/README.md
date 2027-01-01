# content/sigils: sigils

A sigil is an inventory item put on a whole staff, not a card in it (docs/milestones/staff-language.md, L4; the owner, 2026-11-25): while its condition holds, the staff casts by itself, along its holder's aim, at its own cooldown and mana, and its holder may still press it. A chest (a sigil line of the treasure, challenge, secret and boss tables, a third of each; a seat's first chest holds one, docs/milestones/run-loop.md, RL3b) or the shop's shelf puts one in the sigils bag; the inventory menu puts it on one of its holder's staffs and takes it off again (the commands `sigil_put_requested` and `sigil_take_requested`). A staff holds at most 3, no two the same, and keeps them wherever it goes (`ItemStack.sigils`). An enemy's staff entry may name some (`StaffCards.sigils`; its staff must wind up, so its telegraph warns). The registry finds each under `sigils` (`ItemKinds.SIGIL`'s row).

## Contract

- **One folder each:** `<id>/` with `<id>.tres` (a `SigilBase`, `core/base/sigil_base.gd`), its `icon@2x.svg` (32 by 32 art pixels, `icon`) and `icon.svg` (16 by 16, `icon_small` for the HUD's small cells; both drawn by `tools/icon_art.py`), its `assets.json` and its own test `test_<id>.gd` (on `tests/support/sigil_rig.gd`: it holds and does not hold, at its staff's own pace, and its clocks come back through a snapshot). Deleting one is deleting its folder (and its lines in the reward tables and any enemy's staff entry).
- **`SigilBase`** (an `ItemContent`): `id` (the folder name), `display_name`, `description`, `icon`, `when` (a condition of `SigilBase.WHENS`: `hurt`, `close`, `kill`, `still`, `move`, `full`, `drained`, `beat`, `souls`, `copy`, `leave`, `shapes`), `amount` (its bounds and meaning by condition in `SigilBase.AMOUNTS`: a share of its holder's most health for `hurt` or of its staff's pool for `drained`, pixels for `close`, seconds for `kill`, `still`, `move` and `beat`, seconds between its souls for `souls`, how far it copies in pixels for `copy`, unused for `full`, `leave` and `shapes`), `tier` (its rarity, `LootTier`: 1 uncommon, the default, or 2 rare) and `words` (what the HUD says after "By itself"; the whole line of a sigil that summons, copies or shapes, `says_own_line()`), and for one that shapes `grafts` and `empty_slot_damage`. `problems()` must be empty. A new condition is a name in `WHENS`, its bounds in `AMOUNTS` and a line in `Caster.sigil_holds` (a summoning one: `Caster._step_souls`; a copying one: `Caster._step_copies`; one that leaves its staff behind: `Caster._step_left_behind`); a condition that needs a clock keeps it in the Caster (`_kill_since`, `_move_since`, `_still_for`, `_beat_since`: state, run only while a staff holds a sigil).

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

**A sigil that copies** (`when` `copy`, `SigilBase.COPIES`, `copies()`; the owner, 2026-12-24: "the staff can't use its own cards, but instead it will cast the last spell cast from the closest enemy") puts its staff's own cards to sleep: the staff casts the last spell (all the cards of one cast, with their levels) of the closest foe within `amount` pixels and in sight that has cast one its whole pool can pay.

- **The copy is its holder's own spell:** built on the holder's staff with its relics, so its owner, side, damage, mana, spread, wind-up and cooldown are what a player's build of those cards has. Only cards are copied, never a boss's own rules; elements lent to the holder (`Caster.lend`) are not added to it. The spell may be longer than the staff has slots.
- **What it holds:** the closest foe's spell, following the closest one now; with no such foe near, the last one it held. Before the first, a press fizzles for free. It lets go as the staff leaves the hand or loses the sigil; its own cards then wake.
- **When it changes:** `Caster` looks once someone has cast since its last look (one int compared a step, `Spells.casts_told`; every `Caster.COPY_EVERY` at most) and every `Caster.COPY_HOLD` (1 s) for a foe that came closer. A spell taken stays that second at least, so among several foes there is time to see it and cast it, and a press casts the spell held, never one it has just taken over it. No change while the staff is in a cast, nor while a new build would end shots of it still alive.
- **A copy is never copied** (`CompiledStaff.copied`): a caster's last own cast stands (`Spells.last_cast`). Several may copy one foe. An enemy or a boss with the sigil copies the closest wizard's.
- **With the others:** a sigil that casts by itself casts the copy, and does nothing before the first; with `staff_souls` the souls cast the copy (none comes before the first) and its holder still casts nothing.

| Sigil | Its staff |
| --- | --- |
| `copycat` | casts the last spell of the closest enemy within 320 px, not its own cards (rare); a boss's copy is kept fair by its staff (`StaffBase.copies_at_most`) |

**A sigil that leaves its staff behind** (`when` `leave`, `SigilBase.LEAVES`; kept staffs, KS12) casts once, not while something holds: as its holder's own dash, teleport, leap or burrow begins, from any staff (`caster_move_requested`, `SigilBase.LEAVING_MOVES`; what moves the holder otherwise, a pull, a swap or a recoil, does not count), a ghost of the staff stays where the holder stood and casts its next spell there, along the aim the holder had then.

- **Cast by that spot** (`Spells.cast_from_spot`), as a payload whose shot is gone is: a wind-up, a beam, a swing (its stand-in's) and an orbit stay there whatever the holder does next, a returning shot comes back to it, and a totem is planted there. It casts while a leap has its holder in the air.
- **At the staff's own cooldown and mana,** and nothing is saved up: a staff that is busy, holds a sustained spell or lacks the mana casts nothing at that dash. So a staff that holds the dash itself is busy with it.
- **It never moves its holder:** a next spell with a dash, teleport, leap, burrow, swap or pull in it, payloads too, is not cast and not paid (`Carrier.moves_caster`, `SpellCasts.moves_body`).
- **A sustained spell has one life,** as long as without its Hold card, and is not held (one a payload of it fires later is held as ever).
- **It spares its holder** as a cast of their own does: a dash along the aim runs through the beam or the swing unhurt. A shot is as any other of its caster's: once it has left them it can hurt them, so a dash straight into one's own line of fire is hit from behind.
- **With the others:** with `copycat` it casts the copy; with `staff_souls` nothing, as its holder never casts that staff; a sigil that casts by itself goes on doing so.

| Sigil | Its staff |
| --- | --- |
| `left_behind` | casts its next spell once from where its holder's dash, teleport, leap or burrow began (rare) |

**A sigil that shapes** (`when` `shapes`, `SigilBase.SHAPES`, `shapes()`; the owner, 2027-01-01: "everything that changes HOW a staff works is a sigil") is in every spell its staff makes and casts nothing by itself: it adds cards to each (`grafts`, `CardGraft` as a relic's, free of mana, in no slot; `again` on an `on_kill` casts the whole spell again from where the foe fell) makes them hit harder for each slot with no card in it (`empty_slot_damage`), or sends the edge of every strike from the hand flying ahead (`edge`, a `FlyingEdge`; [docs/CARRIERS.md](../../docs/CARRIERS.md), "A strike's flying edge"). `Caster` hands it to the compiler with the staff (`StaffShaping`, core/README.md) and builds the staff anew as such a sigil goes on or off.

- **With the others:** a sigil that casts by itself casts the spell so; the souls of `staff_souls` cast it so (and are sent away as it goes on or off); a copied spell is shaped too, by the staff's own empty slots, whatever it copies. A lent element fills none of them. `tests/gameplay/actor/test_sigil_pairs.gd` holds every pair to that, a new sigil's by itself.
- **Where they come from:** `last_word` and `travel_light` only on the staff of a boss (content/staff_rolls: `last_word`, `good_leg`), in no table; `flying_edge` as any other.

| Sigil | Its staff |
| --- | --- |
| `last_word` | casts a spell again, whole and free, from where each enemy it kills falls (rare; the Last Mourner's) |
| `travel_light` | deals 25% more damage for every empty slot, with no limit (rare; the Crutch's) |
| `flying_edge` | sends the edge of each swing, slam, thrust or lash flying ahead, with every shot card in the spell on it, for half its damage and no mana (rare) |

## Allowed files

`.tres`, `.svg` or `.png` icons, `assets.json`, a `.gdshader` (and what it includes) for a shot of its own, its `test_<id>.gd`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file.

## Example to copy

`cast_when_hurt/`.

## Validate

```sh
tools/check.sh
tools/ptest.sh 8 'sigil|test_item_kinds|test_reward_tables'
```
