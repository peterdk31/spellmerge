# content/lodgers: who lives in the wizard's cup

Somebody small lives in the big teacup of one of the castle's halls: a thing the wizard threw away, with a few words and a small gift (docs/milestones/wizards-castle.md, "Who lives in the cup"; the owner, 2026-12-26). Each run's castle has one of them, by its seed.

## Contract

- **A lodger is one folder**, `<id>/`, and nothing outside it names it: `<id>.tres` (a `LodgerBase`, `core/base/lodger_base.gd`), its body `body@2x.png` and what hangs on it (`LodgerPart`), `sounds/` with its voice and its knock against the china, and `assets.json`. A new folder is found by itself and lives in the castle from that day.
- **What all of them do alike is written once.** Where one lives, when it wakes and whom it gives to: `CupLodger` (gameplay/flow). The gift: `LodgerGifts` (gameplay/rewards). How it peeks, ducks, climbs out, looks and talks: `lodger_moves.gd`, drawn by `lodger_show.gd` (gameplay/feel). A lodger only sets numbers: `sways`, `sway_speed`, `quick`, `temper`, `brows`, `smoke`.
- **Its picture** is upright, its foot at the bottom middle, at 2x detail, with no eyes: the game draws them at `face` (art pixels on the picture), so they can look, blink and be startled.
- **Its lines:** at most 60 characters, dry (docs/STORY.md). At least 5 `greeting`, 8 `talk`, 3 `giving`, 3 `parting` and 3 `hint`. The hint, a word about who waits upstairs, is said in one castle of three.
- **Its gift** is a `RewardTable` in its own file, its id `gift_<id>`, a pick of two. Each player gets their own, once, in a small tin with a ribbon. Its best choice is worth about 11 coins at a shop's prices (a chest of cards: 17), all of them within 3 coins of each other (`test_cup_lodger.gd` rolls and prices them).

| Lodger | What it was | Manner | Gives |
| --- | --- | --- | --- |
| `stirrer` | a silver stirring wand with a sugar lump for a head | fussy about four o'clock | a vigor potion, or a large healing or max health one |
| `dipper` | a honey dipper things stick to | sorry about everything | two of: a card, a reward reroll, 8 coins |
| `match` | a burnt match | sour, short | a fire card or 8 coins |

## Adding one

1. Copy `stirrer/` to `<id>/`, rename its `.tres` and set its fields.
2. Draw it (the three here are drawn by `tools/castle_art/lodgers.py`), and list its files in its `assets.json`.
3. Write its two sounds' recipes in `sounds/` and run `python3 tools/sound.py bake <sound id>`.
4. Run `tests/content/lodgers/test_lodgers.gd` and `tests/gameplay/flow/test_cup_lodger.gd`; look at it with `tests/screenshots/shot_lodger.gd -- <id>`, which needs a trial of its own (optional: copy `content/runs/stirrer_trial.tres` and set `lodger`).

## Allowed files

`.tres`, `.png`, `.ogg`, `.json`, plus `.uid`, `.import` and `.license` files. 1 MB per image. Original names and art only.
