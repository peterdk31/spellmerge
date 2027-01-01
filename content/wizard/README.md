# The player's staffs (`content/wizard`)

The folder keeps its old name: the player character was a wizard until living staffs (2026-10-28); now the wizard is the villain.

## Purpose

Everything that customises the single base player. **Cosmetics** (`cosmetics/`) change looks only: hat, robe, colours, staff look. **Staffs** (`staffs/`) hold the player's cards: every player has four, one per button, and a staff sets how many slots it has and how fast it casts and recharges (docs/milestones/M2-staffs.md, "Staffs").

**Built in M4** (Polish and variety; see docs/ROADMAP.md). **The example to copy arrives with Claude's first player content in M4**; this README is updated then with its path.

## Contract

- There is one base player character, the floating staff (living staffs H3). No new characters or classes: a new staff is a new head and personality, not a class.
- Cosmetics are visual only and must never change gameplay or hitboxes.
- A staff is a `.tres` on `StaffBase` (`core/base/staff_base.gd`): `id` (the folder name), `display_name`, `slots` (1–64), `draw` (1–4), `wind_up` (0–2 s added to every cast's wind-up: an enemy's telegraph; docs/milestones/cast-timing.md), `cooldown` (0–5 s the staff waits after its cycle's last cast, after that cast's wind-down), `spread` (0–45°: how far each shot may leave its line, either side, at random), `max_mana` and `mana_regen` (0–1,000,000: the staff's own mana pool and what it gets back a second; owner 2026-11-01, every staff has its own pool; the starter heads 100 and 10, the `dev` staff a million each), `damage_mult` (above 0, no cap in practice; 1 by default, every staff here: what every spell cast from it deals as a factor, applied as the staff is compiled beside the cards' own factors; the owner, 2026-12-07: "a per staff base damage"; the builder shows it when not 1, "Damage 80%"; rolled staffs roll it, content/staff_rolls), and its look (living staffs H3): `head` (a sheet of 48×48 frames, 16 columns of directions clockwise from pointing right, 4 rows of player ramps, the grip at (24, 27); the player colour on the head only; at 2x detail, `head@2x.png`, 96×96 frames and the grip at (48, 54), drawn at half size: every head's since ART1, the curl's drawn by `tools/staff_art.py`, the others by `tools/head_art.py`, from shape and light rules), `face` (optional: a `FaceArt` of its own, worn while it is shown, in place of the shared eyes and brows; of the player's staffs only the Favourite has one; the others all wear the shared face, `art/faces/`), `tip` (0–32 px from the grip to where shots leave), `butt` (px the drawn staff runs on behind the grip, 10 by default: every head's shaft is 9–10; the swap's look covers the staff from there to the tip, S6 item 9; a test checks it against the art) and the personality, `face_style` and `resting_mood` (`gameplay/actor/face.gd`). The validator checks it (`SpellValidator.check_staff`). A player holds one staff per button: the four starter heads `staffs/curl/` (RB, the Optimist), `staffs/star/` (RT, the Show-off), `staffs/moon/` (LB, the Dozer) and `staffs/crystal/` (LT, the Sergeant), each 6 slots (the owner, 2026-11-20; 4 before) and 3° of `spread` (the owner, 2026-11-19: a starter staff's shots leave up to 3° off their line, seeded per cast, `tests/core/test_staff_spread.gd`); Play and the hub give a wizard the first two (RB and RT; items I2); `staffs/dev/` (the Cog staff: 20 slots, no cooldown, practically infinite mana; its own head, the cog: an upright eight-tooth cog in the player colour round a gold hub, `tip` 18) is the staff the hub rack's premade builds are on (content/items; the sandbox gave it on every button until crypt rework CR-S). Each staff file is used as it is: flow copies no numbers between staffs (owner, 2026-11-01). The cards in the slots belong to the player, not the staff. Staff types found in runs are M3.
- A staff that is **found, not rolled** names a `deed` (`content/meta/deeds/`): it lies in chests only on a save that did it. One whose face sits on a head of its own sets `face_at` (how far along the staff), a `face` whose origins are the face's middle, and `still` (its sheet with the eyes on, for menus and the ground). `nods_off` makes its rest after its row a nap (`StaffNap`; `nod_cue`, `wake_cue`): a look only, the rest is its `cooldown`. `favourite_staff/` is the example.
- **The walking stick** (`walking_stick/`, kept staffs KS3) is the staff of who sent their last one home (gameplay/rewards, "The Sendoff"): plain numbers, in no chest, starter or roll.
- A staff whose head **shows its mana** sets `store` (its sheet: a row of ripples a level, empty first) and `store_at` (the store's middle along the staff); its `head` is then the vessel alone and `still` the two together, for menus and the ground (`worn_head()`). `StaffStore` (gameplay/player) draws it. `rarity` (0 common to 4 fabled; -1 by its numbers) sets a staff's tier. `unique` marks a staff that cannot be upgraded (the owner, 2027-01-01: the Wellspring is the first). `wellspring/` is the example; `tools/wellspring_art.py` draws it.
- A staff with **cards built in** (the unique ones, docs/milestones/kept-staffs.md, "Unique staffs") lists them in `built_in`, each a `CardGraft` (core/base/card_graft.gd) as a relic's: a modifier or an infusion every spell it casts has, or a trigger with what it fires; they take no slot, cost no mana but for the shots they add, and nobody takes them out. `again` on an `on_kill` casts the whole spell again from where the foe fell. The compiler reads them from the staff (`StaffCompiler`), so nothing asks which staff it is. Every menu says them by the cards' own names and icons, never in words of the staff's own (`BuiltInLook`: "Built in: +2, Broadside"; a trigger with what it fires, "On Kill (the spell again)"; short enough for the builder's row: `tests/hud/test_built_in_shown.gd`). `broomstick/` and `last_word/` are the examples; `tools/boss_staff_art.py` draws them.
- **`empty_slot_damage`** (the Good Leg's 0.25, the one staff with words of its own in the menus): each of its slots with no card makes every spell it casts that share stronger, told as its own base stat.
- Each of the four players must stay recognisable: respect the player colours and keep the silhouette readable at 1× with 4 players on screen.
- Sprites follow `docs/STYLE.md` (a 32-unit grid, 64×64 a cell at 2x detail, palette, frame counts). Content is discovered by folder through `core/registry`.

## Allowed files

`.tscn`, `.tres`, `.gd`, sprites (`.png` or `.svg`), plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB for anything else. Typed GDScript only; no banned APIs.

## Steps

1. Copy the example folder into `cosmetics/` or `staffs/` and rename it.
2. Edit the `.tres` values; replace the sprites using the palette in `docs/STYLE.md`.
3. Add a line per asset to `art/manifest.json` (path, origin `human` or `ai`, author, license; for AI also tool and prompt).
4. Run the checks below, then open a PR using the template, with an image or short GIF.

## Example to copy

`content/wizard/base/wizard.tscn`, the base player scene, a floating staff (living staffs H3): an actor whose root runs `gameplay/actor/actor.gd` (ramp, team, `hand_offset` = the grip, `staff_reach`), with the kit's components as children (Health, the hurtbox, the mover, Caster), the player's own (`Downed`, the `PlayerController` seat, `StaffLook`), a `Face`, a collision shape and the `Sprite` (the body). Flow sets its seat, ramp, staffs and start cards (`PlayerController.seat_wizard`) before adding it. The body is the head sheet of the staff on show: a staff's `head` (see Contract), drawn by `StaffLook`; the face (eyes and brows, `art/faces/`, at 2x detail, drawn by `tools/face_art.py`) floats over it and takes the staff's personality. The style N wizard art (`wizard_idle@2x.svg` and the hats, at 2x detail since ART1; its walk, dash and staff, which nothing played, deleted) is no longer the player's: it is kept for the wizard, the villain of the intro (H6). A new staff is a new folder like `staffs/star/`: its `.tres`, its `head@2x.png` (96×96 frames, the grip at (48, 54)) and an `assets.json`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

Besides the general review:

- Is the look or playstyle distinct from existing cosmetics and staffs?
- Does it follow the style guide (`docs/STYLE.md`) and read well at 1×?
- For staffs: is the basic attack fun, and is the bonus small enough not to dominate spells?
