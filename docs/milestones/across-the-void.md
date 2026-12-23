# Across the void

**Status: built (2026-12-23), for the owner's playtest.** The owner, 2026-12-23: "Some rooms can have some void, that blocks a player if he does not have hover, or teleport or any other mean of crossing it. A chest or key could be a reward. Or a secret shop or something else cool".

## What it is

An island in a fight room's corner, across a gap of 56 px, seen from the start and never on the way. Six templates have one (four in the crypt, two in the graveyard), which came to 13% of the rooms over 24 made worlds (about 7 a world; one fight room in four or five), never a boss's hall.

1. **Warded.** While the room's fight is on, a ring of runes keeps everybody off: nobody shoots from an island at foes that cannot answer, and foes neither queue at the gap nor walk in.
2. **Open.** The clear takes the ward. Faint glyphs over the gap show where a bridge would be. Whoever has a way across goes: the table of them is in content/rooms/README.md ("Ways across a gap"), each proven by a test.
3. **Bridged.** A wizard on the island's plate raises the bridge for good: how the others come over, and the way home of one whose hover ran out. A swap brings nobody (it trades two), so the bridge is what a party needs.

A fall costs what a fall costs anywhere.

## What lies there

| Kind | Weight | What |
| --- | --- | --- |
| `chest` | 3 | Each player's own chest, a tier richer than a treasure room's. Seen from the start, opened at the chest; from any side once the bridge is up. One who joins after the clear has none there, as with any chest room. |
| `shop` | 2 | The secret shop: the Peddler, three wares at 0.6 of a shop's prices: a rift shard (sold nowhere else), then rare staffs and cards a level or two up. Not in a pocket world. |
| `pedestal` | 2 | A relic and a rare or better staff, one of each for the party, first come. |

Rolled from the run's seed under purposes of their own, so no other roll moved.

## Chamber runs

The same rooms are used. A chest left on an island waits for its player only if the bridge was up; one nobody could reach stays behind.

## Later

- **A price**: a shrine that takes health or a card and gives something wild.
- **Someone stranded**: a hub folk or an old staff with a line to say and a gift, or one to bring home.
- **A treasure key**, where the run has a locked treasure left to open.
- Islands in walkways, and a wider gap only a hover or a teleport of more reach crosses.

## Tests

`tests/content/rooms/test_ways_across.gd` (every way), `test_isles_drawn.gd` (every island, mirrored each way; how many a run has), `tests/gameplay/flow/test_isles.gd` (played, snapshots, chamber runs), `tests/bots/test_bot_isles.gd` (bots and foes keep off the edge), `tests/gameplay/feel/test_isle_looks.gd`. Pictures: `tests/screenshots/shot_isles.gd`.
