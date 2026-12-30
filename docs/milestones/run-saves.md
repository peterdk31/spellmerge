# Run saves: leave a run and come back to it

Status: design, nothing built yet (2026-12-30).

## What the owner asked (2026-12-30)

"I need to be able to leave runs and come back later. The game should save when entering a new room, and I should continue directly when starting that save again".

## The choice: a checkpoint as data, with the map in it

A run is saved as a **checkpoint**: named values, no live state, taken in the moment a room is first entered and before anything of that room begins. Not a `Snapshot`, and not the seed alone.

- **A full snapshot** names scripts and members. The next build that changes one can't read it, and there are several builds a day.
- **The seed alone** doesn't work either. Measured on 2026-12-30 (seeds 0 to 2, `crypt` and `chambers`): with one enemy fewer in the content, all 6 maps came out different; with one room template fewer, all 6 had their rooms elsewhere. Every new enemy or room would put a saved run on another map.
- **So the map is saved as it was made**, with what fights in each room. It's plain rows of ids and numbers already (`BiomeMap`), and Flow only ever hears it told by the run area. As text it's about 28 KB for 139 rooms (5 KB packed), written in 0.7 to 1.0 ms and read in 0.4 to 0.6 ms on the development machine. The web isn't measured yet.
- **No mix with a snapshot.** Two ways to continue would be two things to test, and a room's start is a clean moment.

## What is saved

| Part | Kept | Not kept: new again |
| --- | --- | --- |
| The start | seed, rules, unlocks and meta by name, the run's definition, players it was made for | |
| Map (Run) | every row of the map, each room's fight as told, the cage, the tally, the unlock's bosses | |
| Rooms (Flow) | the room entered; entered, cleared and seen rooms; opened gates, locks and rocks; keys and where they lie; joins, pockets, islands; solved puzzles and tricks; each biome's fixed scale | a fight under way in another room (co-op): its foes are fresh |
| Each seat | loadout (staffs, cards, levels, sigils, relics worn, potions, coins, quick slots), health, staff mana, recharges | statuses, shots, totems, a possession |
| Rewards, Items | rewards not taken yet, shelves with what is sold, rerolls, pools, every roll counter, items, coins and Runedust on the floor | |
| Progression | the run's facts for deeds, the Runedust counted | |
| The look | | broken furniture, floor marks, burnt cover (a cleared room's candles are lit again) |

- **Next rewards are the same** as in the run that went on, since rolls depend on the seed and the saved counters, not on time. Foes' drops are keyed by the body's birth number, so the actor table's count is saved too.
- **Furniture:** I found no prop that drops anything, so whole barrels in a cleared room give nothing. If one ever does, its room's broken props must be saved.
- **A downed wizard** comes back standing, with the health a revive gives.

## Where the pieces live

- **`RunCheckpoint`** (`core/sim`): named sections, one an area, with a version. JSON text, 64-bit numbers as strings, read through a strict typed reader (every type, range and length checked; unknown names skipped, missing ones their default). Never `bytes_to_var`.
- **Each area says what it keeps** in a list, `const SAVED`, beside its `DERIVED` and `VIEW`; one shared writer and reader walks it, so most areas have no save code. A test fails for a state member in the listed scripts that is in neither `SAVED` nor `ANEW`, so a new one isn't forgotten.
- **The Tick** collects the sections in a written order when Flow enters a new room, inside the step, on the state alone. It is told as an event, `run_checkpoint_told`.
- **The save keeper** (HUD) writes it after the step, on this machine only, never while a replay plays, nor in a trial run or a benchmark. The sandbox is gone.
- **`RunFile`** (`core/save`): one file a slot beside its `.cfg`, with a length and a checksum. Written to a second file which then takes the first one's name, so the save is the new one or the old one. `SaveSlots` makes the path and removes it with the slot.

## Continuing

1. Play on a slot with a run sends the slot, then a new start, `run_continue_requested`, in place of `hub_requested`.
2. The frames service hands the checkpoint to the run's start as it does the party and the meta, and writes it in a recording's header (a new replay format). So a continued run still replays and stays the same on every machine.
3. The run area tells the saved map and fights by today's events (`run_room_filled`, `run_biome_chosen`) in place of making them. Flow lays them in its ordinary parts, behind the loading screen.
4. The areas take their sections back, the party stands at the entrance of the saved room, and the room is entered. From there everything is ordinary play.

## Once only

- The run's stats are written at its end, as today. The same write marks the run's id as ended, so a crash before its file is removed can't count it twice or bring it back.
- **Runedust is paid at once today**, so leaving and replaying a room would pay it again. The slot remembers how much this run has paid, in the same write as the balance, and pays only what goes past that. Blueprints, folk and deeds are sets, so they can't be paid twice.

## Updates

1. **The map still fits** (nearly always: new enemies, cards and rooms change nothing): the same run. An enemy, card or relic that is gone is left out, one renamed gets its new name. `Inventory.take_loadout` keeps unknown card ids today, so this needs a filter.
2. **A room of the map is gone or its doorways moved:** a new map from the same seed. The party starts at the first room of the place it was in, with everything it owned, and the places before count as done. A line on the screen says so.
3. **The run can't be read, or its kind is gone:** the card says so before anything is chosen, and Play goes to the hub. A run is never lost without a word.

## Several players and online

- The seats that have a controller start. A saved seat without one keeps its wizard's things (`LeftPlayers`, as for a player who leaves today).
- **Conflict with a rule:** since 2026-11-19 nobody can join once the party has left the start room, so a second player who picks up a controller after Play could never get in. My default: a seat of the save may join until the party enters the next new room.
- **Online:** the host's machine writes the save for free, and the host can continue it alone with Play. Continuing it as a host with guests is a later step. Until then Host on such a slot asks first, since a new run there replaces the saved one.

## The menus

- **Save picker's card:** "Continue: The Crypt, room 7 · World run · 2 players" as its first line.
- **Pause menu:** "Main menu" with "Your run is saved" under it, and "Give up run", which asks first. Giving up ends the run as lost, writes its tally and goes to the hub.
- Pictures go to the orchestrator before that PR.

## Steps

Nothing is written to a player's disk until continuing works, since every merge ships.

1. **RS1:** the checkpoint, its reader, the `SAVED` lists and their test, `RunFile`. No change in play.
2. **RS2:** chamber runs put forward from a checkpoint; the new start, the replay header.
3. **RS3:** world runs: gates, keys, joins, pockets, shops, the floor.
4. **RS4:** updates and missing players.
5. **RS5:** the save keeper writes and removes; stats and Runedust once; the write measured on the web.
6. **RS6:** the card, Play continuing, the pause menu. This turns it on, so RS5 and RS6 merge together.
7. **RS7:** continuing as an online host, if wanted.

## Tests

- For each run kind, with one and with two players: a scripted run to a room, saved; a fresh game from the file; the map, room, party, coins, next rooms and next rewards compared with the run that went on.
- A save from every earlier version kept as a fixture and read by every later build.
- A cut, changed or foreign file: refused with a reason, the old save kept.
- An enemy, a card and a room template taken away: each of the three update cases.
- The end counted once, and Runedust paid once, through a stop at every write.

## To measure

- **The write on the web.** `user://` is kept in IndexedDB and synced after the write, so a tab closed in that moment should leave the old save. Checked in RS5 by closing the page during writes.
- **The capture in the step**, on the web and with the largest world.

## Open questions for the owner

1. May a saved player who picks up a controller late still join, until the next new room? (My default: yes; it bends the rule of 2026-11-19.)
2. Should a world run also save when a room is cleared? It would lose less after going back through old rooms. (My default: no, only at new rooms, as asked.)
3. Continuing a run as an online host with guests: wanted now or later? (My default: later.)
