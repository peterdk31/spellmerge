# Starter builds (`content/starter_builds`)

## Purpose

The Armory's builds (run loop RL8, [docs/milestones/run-loop.md](../../docs/milestones/run-loop.md), "The start: the Armory"; the owner: "Staffs. With starter builds. Like melee or ranged. Balance is important."): each player picks one at a stand in the hub, and a run starts with it. A fixed set, hand-made and tuned together. The registry finds them under `starter_builds` (`StarterBuild.FOLDER`).

## Contract

- **One folder each:** `<id>/<id>.tres` (a `StarterBuild`, core/base/starter_build.gd) and its own test `test_<id>.gd` (extends `tests/support/starter_checks.gd`). Deleting one is deleting its folder; its stand in the hub goes with it (the stands hold the builds in order, `Armory`).
- **`StarterBuild`:** `id` (the folder name), `display_name`, `play_word` (one word under its stand: melee, ranged, area, summons), `description`, `order` (its place in the row; the lowest is the default build, which a seat with no pick takes), `staffs` (1 to 4 `StaffItem`s, staff `i` on hand `i`: RB, RT, LB, LT), `bag` (card ids, each a copy), `measured_damage` (false for a build whose strength is not its damage: the balance test does not hold its damage a second). `problems()` must be empty.
- **A staff** is a content staff of `content/wizard/staffs/` as it is, or a `StaffBase` of the build's own in its file whose `id` names the content staff it is drawn as and whose name (letters and spaces) and numbers are the build's: it travels as a rolled staff's numbers (`PlayerLoadout.set_staff_rolled`).
- **The run takes the build itself** (`StarterBuild.loadout`): its staffs, hands and bag as a `PlayerLoadout`, with its id as the pick. Nothing is rolled; a recording carries the staffs and cards, so a later change to a build never changes an old recording.
- **Every build has Play's dash** (a player always has a move), fair staffs (a starter's pool and a cooldown, never the dev staff), wastes no card, and **none of its casts can hit its own caster** (the builder's self-hit test: no blast on the caster, no `return` or `orbit`; `starter_checks.gd`, `test_starter_balance.gd`).
- **Balance** (`tests/content/test_starter_balance.gd`, the daily suite, under the shared bench lock): fighter bots play every build through one fixed set of waves at 1 and 4 players and a training dummy is struck by each; each build's damage a second on the dummy is within 15% of the set's median (not the Warden's), and the bots' clear time and damage taken are printed (`STARTER BALANCE:` lines; held to 15% too with `HOLD_FIGHTS`, the owner's open question of RL8).

| Build | Play | Staffs (RB, RT, LB) | Bag |
|---|---|---|---|
| `brawler` (the default) | melee | Curl: shield, dash · Maul staff (4 slots, cooldown 0.05): overcharge, swing, bigger, slam | heavy |
| `marksman` | ranged | Curl: dash · Long staff (3 slots, cooldown 0.2): faster, pierce, bolt | homing |
| `stormcaller` | area | Curl: dash · Storm staff (6 slots, cooldown 7): lightning, chain, bolt, lightning, nova, bolt · Rune staff (2 slots, cooldown 4.5): lightning, rune | bigger |
| `warden` | summons | Curl: dash · Ward staff (4 slots): timer, familiar, frost, bolt · Frost wall staff (3 slots): decoy, frost, wall | slow |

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
