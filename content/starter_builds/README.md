# Starter builds (`content/starter_builds`)

## Purpose

The Armory's builds (run loop RL8, [docs/milestones/run-loop.md](../../docs/milestones/run-loop.md), "The start: the Armory"; the owner: "Staffs. With starter builds. Like melee or ranged. Balance is important."): each player picks one at a stand in the hub, and a run starts with it. A fixed set, hand-made and tuned together. The registry finds them under `starter_builds` (`StarterBuild.FOLDER`).

## Contract

- **One folder each:** `<id>/<id>.tres` (a `StarterBuild`, core/base/starter_build.gd) and its own test `test_<id>.gd` (extends `tests/support/starter_checks.gd`). Deleting one is deleting its folder; its stand in the hub goes with it (the stands hold the builds in order, `Armory`).
- **`StarterBuild`:** `id` (the folder name), `display_name`, `play_word` (one word under its stand: melee, ranged, area, summons), `description`, `emblem` (a strip of 8 frames, `emblem@2x.png` in its folder: a little scene of how it plays, beside its stand, still until a wizard comes near; drawn by `tools/hub_art.py`), `order` (its place in the row; the lowest is the default build, which a seat with no pick takes), `staffs` (1 to 4 `StaffItem`s, staff `i` on hand `i`: RB, RT, LB, LT), `bag` (card ids, each a copy), `rank_cards` (card ids, in order: the Armory's ranks put the first N in its bag, meta progression MP11, `StarterCardEffect`; at least one a rank of `content/meta/armory_kit`), `rank_staff` (the hand of the staff they are made for: the balance test measures them in front of its cards, `StarterBuild.ranked`; the staff must have the slots for its cards and every rank card), `measured_damage` (false for a build whose strength is not its damage: the balance test does not hold its damage a second). `problems()` must be empty.
- **A staff** may carry sigils (`StaffItem.sigils`, content/sigils), which the loadout carries as a staff's (`PlayerLoadout.set_staff_sigils`). It is a content staff of `content/wizard/staffs/` as it is, or a `StaffBase` of the build's own in its file whose `id` names the content staff it is drawn as and whose name (letters and spaces) and numbers are the build's: it travels as a rolled staff's numbers (`PlayerLoadout.set_staff_rolled`).
- **The run takes the build itself** (`StarterBuild.loadout`): its staffs, hands and bag as a `PlayerLoadout`, with its id as the pick. Nothing is rolled; a recording carries the staffs and cards, so a later change to a build never changes an old recording.
- **Every build has Play's dash** (a player always has a move), fair staffs (a starter's pool and a cooldown, never the dev staff) and wastes no card (`starter_checks.gd`). A build may hit its own caster (the owner dropped that rule on 2026-12-03).
- **A staff's damage** (`StaffBase.damage_mult`, the owner, 2026-12-07) tunes a build's strength in place of its pace: the Marksman's Long staff keeps its quick 0.35 s at 90% damage (75% until 2026-12-30: its fights took twice as long as the other builds'). The Warden's Haunt staff keeps 1: its cooldown paces its souls' shared turns, and its damage is not held.
- **Rank cards** (meta progression MP11): a rank card is given by the rank, locked or not; whether it also drops is its own blueprint rule's. Choose cards the build means to cast, on its rank staff, that keep the set's balance with every rank in.
- **Balance** (`tests/content/test_starter_balance.gd`, the daily suite, under the shared bench lock): fighter bots play every build through one fixed set of waves at 1 and 4 players and a training dummy is struck by each; each build's damage a second on the dummy is within 15% of the set's median (not the Warden's; the Brawler's within 40%: melee takes more risk, so it may deal more, the owner's choice of 2026-12-20, at 25%; 40% since the weapons were raised on 2026-12-30, a number the owner has yet to confirm), at every count of rank cards from none to every one (the fights are played with none and with every one), and the bots' clear time and damage taken are printed (`STARTER BALANCE:` lines), not held (the owner, 2026-12-03: until the bots shop and merge; measured again at RL9b, the fights still spread far past 15% from seed to seed, so they stay reported). The same file holds every melee card alone to at least 55% of a plain Bolt's damage a second from the same staff, next to the dummy (the owner, 2026-12-30: "Melee is too weak"). Real fights, the builds of a run too: `tests/bots/build_fights.gd`.

| Build | Play | Staffs (RB, RT, LB) | Bag | Rank cards (on RT) |
|---|---|---|---|---|
| `brawler` (the default) | melee | Curl: shield, dash · Maul staff (6 slots, cooldown 0.05): swing, swing, hammer | none | reach, faster_casting |
| `marksman` | ranged | Curl: dash · Long staff (6 slots, cooldown 0.35, damage 90%): fire, bolt | none | bounce, bigger |
| `stormcaller` | area | Curl: dash · Storm staff (6 slots, cooldown 1): zap, rune | none | growth, bigger |
| `warden` | summons | Curl: dash · Haunt staff (6 slots, cooldown 0.4, the Staff Souls sigil: up to 4 souls cast it from its one pool and cooldown, never the Warden): bolt | none | bounce, bigger |

## Allowed files

`.tres`, `.gd` (the tests), plus `.uid` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs.

## Steps

1. Copy `brawler/` and rename the folder, the `.tres` and the test.
2. Set its id, name, play word, order, staffs and bag.
3. Run the checks below; the balance test says whether the set still holds together (its numbers go in the PR).

## Example to copy

`brawler/`: the Brawler, melee.

## Validate

```sh
tools/check.sh
tools/ptest.sh 8 'test_brawler|test_marksman|test_stormcaller|test_warden|test_armory'
flock -w 1200 /tmp/spellmerge-bench.lock tools/ptest.sh 1 'test_starter_balance'
```
