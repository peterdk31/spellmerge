# Run saves: leave a run and come back to it

Status: RS1 (the checkpoint, its reader and its file), RS2 (chamber runs are told as they enter a room, and go on from that) RS3 (world runs the same) and RS4 (updates, wizards nobody took, another number of players) joining a run that is going, RS5 (the save keeper writes and takes away), RS6 (the party screen, and Play going on with a saved run) and RS7 (the card, the pause menu, giving up) built, 2026-12-30. RS5 to RS7 merge together. Only RS8 (continuing as an online host) is left, and it waits. The owner, the same day: "Just build it, when the plan is ready", so every step is built in turn, each on top of the last, and small questions are decided under "Decided for the owner".

## What the owner asked (2026-12-30)

"I need to be able to leave runs and come back later. The game should save when entering a new room, and I should continue directly when starting that save again".

## The owner's answers (2026-12-30, told by the orchestrator)

1. Leaving in the middle of a fight, to try it again too: "Yes, start the room again".
2. "When starting a saved game. There should be a screen after clicking the save, with spots for 4 players. They can then join again if they want to, or a subset can join and start".
3. "In the run, you pick "Give up run" and are asked if you're sure. It counts as a lost run, and you keep what you've earned for the hub, just like when you die." Only from the pause menu, never on the save picker.

4. The party screen: "When a player joins he can scroll through the available wizards and select one to play. If none are available, a new one is created".
5. Joining a run that is going: "This also applies when joining mid run. So after pressing to join, a small selector shows in the correct corner which allows for picking the correct wizard". When: "Right away, in both" (chamber and world runs): "The wizard appears next to you as soon as it's picked, even in the middle of a fight. The quickest way in, but enemies already in the room stay as many as they were." This replaces the rule of 2026-11-19 (nobody joins once the party has left the start room).

And the orchestrator's, the same day, on what the design left open:

- **Saved only at new rooms.** Leaving a cleared room plays it again, its rewards too, and the pause menu says so: "You'll continue from the start of this room".
- **Rooms not entered yet are filled again** for the number who play; rooms and doors stay as they are.
- **Continuing as an online host:** later.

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
| Rooms (Flow) | the room entered, and in a world where the first wizard came in; entered, cleared and seen rooms; opened gates, locks and rocks; keys and where they lie; joins, pockets, islands; solved puzzles and tricks; each biome's fixed scale | a fight under way in another room (co-op): its foes are fresh |
| Each seat | loadout (staffs, cards, levels, sigils, relics worn, potions, coins, quick slots), health, staff mana, recharges | statuses, shots, totems, a possession |
| Rewards, Items | rewards not taken yet, shelves with what is sold, rerolls, pools, every roll counter, items, coins and Runedust on the floor | |
| Progression | the run's facts for deeds, the Runedust counted | |
| Props (Flow, a world's) | which are gone or in another state (a barrel broken, a candle lit), in the rooms entered | how hurt one still standing is |
| The look | | floor marks, bodies lying |

- **Next rewards are the same** as in the run that went on, since rolls depend on the seed and the saved counters, not on time. Foes' drops are keyed by the body's birth number, so the actor table's count is saved too.
- **A downed wizard** comes back standing, with the health a revive gives.

## Where the pieces live

- **`RunCheckpoint`** (`core/sim`): named sections, one an area, with a version. JSON text, read through a strict typed reader (every type, range and length checked; unknown names skipped, missing ones their default). Never `bytes_to_var`. Godot's JSON gives a quarter of all fractions back a little off (49,210 of 200,000 measured), so a fraction is written as its 8 bytes in hex and only whole numbers as numbers.
- **Each area says what it keeps** in a list, `const SAVED`, beside its `DERIVED` and `VIEW`; one shared writer and reader walks it, so most areas have no save code. A test fails for a state member in the listed scripts that is in neither `SAVED` nor `ANEW`, so a new one isn't forgotten.
- **The Tick** collects the sections in a written order when Flow enters a new room, inside the step, on the state alone. It is told as an event, `run_checkpoint_told`.
- **The save keeper** (HUD) writes it after the step, on this machine only, never while a replay plays, nor in a trial run or a benchmark. The sandbox is gone.
- **`RunFile`** (`core/save`): one file a slot beside its `.cfg`, with a length and a checksum. Written to a second file which then takes the first one's name, so the save is the new one or the old one. `SaveSlots` makes the path and removes it with the slot.

## Continuing

1. Play on a slot with a run opens the party screen. Its start sends a new start, `run_continue_requested`, in place of `hub_requested`.
2. The frames service hands the checkpoint to the run's start as it does the party and the meta, and writes it in a recording's header (a new replay format). So a continued run still replays and stays the same on every machine.
3. The run area tells the saved map and fights by today's events (`run_room_filled`, `run_biome_chosen`) in place of making them. Flow lays them in its ordinary parts, behind the loading screen.
4. The areas take their sections back, the party stands at the entrance of the saved room, and the room is entered. From there everything is ordinary play.

## Once only

- The run's stats are written at its end, as today. The same write marks the run's id as ended, so a crash before its file is removed can't count it twice or bring it back.
- **Runedust is paid at once today**, so leaving and replaying a room would pay it again. The slot remembers how much this run has paid, in the same write as the balance, and pays only what goes past that. Blueprints, folk and deeds are sets, so they can't be paid twice.

## Updates

Built in RS4: `KnownItems` (core/items), `RunCheckpoint.moved`, `KeptRun.move_to`, `RoomRefill` (gameplay/run).

1. **The map still fits** (nearly always: new enemies, cards and rooms change nothing): the same run. An enemy, card or relic that is gone is left out, one renamed gets its new name. A room with a foe that is gone is filled again as it is entered.
2. **A room of the map is gone or its doorways moved:** a new map from the same seed. The party starts at the first room of the place it was in, with everything it owned, and the places before count as done, their doors open. A line on the screen says so (`run_moved_on`, shown from RS7).
3. **The run can't be read, or its kind is gone:** the card says so before anything is chosen, and Play goes to the hub. A run is never lost without a word.

## Several players and online

**The party screen** stands between the save picker and the run, for every save with a run in it.

- **A joined player scrolls** (left and right) through the saved wizards nobody has selected; each shows its colour, staffs and health. A press selects. A selected wizard leaves the others' lists at once: the first press has it, and another player's spot goes on to the next one.
- **Back** frees the selected wizard; Back again leaves the spot.
- **None available:** the player gets a new wizard at once, with what a run's start gives, and nothing to scroll.
- **Who chose the save has joined already**, on the first saved wizard. Alone with one saved wizard it is selected already, so one press starts.
- **The run starts** once every joined player has selected; a part of the party may start.
- **Selecting a wizard gives the player that wizard's seat**, so its colour, its corner and everything kept by seat stay as they are. The input manager can already seat a device on any free seat (`join_as`, `leave`). Joining by itself, the keyboard only takes this machine's first seat, so the keyboard elsewhere gets its own tests (an unplugged pad, the handover to a gamepad).
- **A saved wizard nobody took** stays in the run, out of the room (`LeftPlayers`, as for a player who leaves). Every later save holds it again, health included, so nothing is lost, shared out or doubled.
- **Another number of players:** each room is filled for the number who play as it is first entered; rooms and doors, and rooms already entered, stay. With the same number nothing is touched. (All at once took 0.19 s in a world of 128 rooms; one room takes 1 to 2 ms, the run's first such room 9 ms.)
- **Online:** the host's machine writes the save for free, and the host can continue it alone with Play. Continuing it as a host with guests is a later step. Until then Host on such a slot asks first, since a new run there replaces the saved one.

## Joining a run that is going

Right away, in chamber and world runs, in a fight too.

- **A press to join** shows a small selector in that seat's own corner, through the run's wizards nobody plays: saved ones not taken up, and those whose player left this run. None: a new wizard at once, and no selector.
- **The game never stops.** Until a wizard is picked, that player's input moves only the selector.
- **The picked wizard appears** beside a standing player, on free floor: never in a wall, over a pit or in a closed-off room.
- **A leaver's wizard keeps everything** and comes back with the health it left with; one who left while down comes back down.
- **Foes already laid stay as many**, and a boss's health in a begun fight stays. Rooms not entered yet are filled for the new number.
- If every standing player has left or is down, the run ends as it does today.
- **The pick is a command** in the input frame, so replays and online play agree. The selector and the party screen share one part that knows which wizards are free and who picked which.

## The menus

- **Party screen:** above.
- **Save picker's card:** "Continue: The Crypt, room 7 · World run · 2 players" as its first line.
- **Pause menu:** "Main menu" with "Your run is saved" and "You'll continue from the start of this room" under it, and "Give up run", which asks first. Giving up ends the run as lost, exactly as dying does: its tally is written, what was earned for the hub is kept, and the party goes there.
- **Deleting a slot** is a hold today and asks nothing (only overwriting asks). While a slot with a run is held, the prompt says that the run in progress goes too; the overwrite question says the same.
- Pictures go to the orchestrator before their PRs: the card, the pause menu, and the party screen alone and with three saved wizards of whom two have joined.

## Steps

Nothing is written to a player's disk until continuing works, since every merge ships.

1. **RS1:** the checkpoint, its reader, the `SAVED` lists and their test, `RunFile`. No change in play.
2. **RS2:** chamber runs put forward from a checkpoint; the new start, the replay header.
3. **RS3:** world runs: gates, keys, joins, pockets, shops, the floor. The rooms are filled from the saved map alone (`WorldMap.apart`).
4. **RS4:** updates; wizards nobody took, new players, another number of players. Then, in a PR of its own, joining a run that is going, with the selector in the corner.
5. **RS5:** the save keeper writes and removes; stats and Runedust once; the write measured on the web.
6. **RS6:** the party screen.
7. **RS7:** the card, Play continuing, the pause menu, giving up; a run that is to replace a saved one takes its file away as that is agreed to. This turns it on, so RS5 to RS7 merge together.
8. **RS8:** continuing as an online host. Waits.

## Tests

- For each run kind, with one and with two players: a scripted run to a room, saved; a fresh game from the file; the map, room, party, coins, next rooms and next rewards compared with the run that went on.
- A save from every earlier version kept as a fixture and read by every later build.
- A cut, changed or foreign file, huge counts and wrong types: refused with a reason, nothing changed.
- A boss's room: continued at the start of the fight, its intro skipped as after a first meeting.
- An enemy, a card and a room template taken away: each of the three update cases.
- Three saved, two continue: the third's things unchanged through two more saves, then taken up. Every spot joined, left and moved to by keyboard and by gamepad.
- The end counted once, and Runedust paid once, through a stop at every write.

## To measure

- **The write on the web.** `user://` is kept in IndexedDB and synced after the write, so a tab closed in that moment should leave the old save. Checked (RS5, 2026-12-30) with a page that wrote a save every frame and was ended three times in the middle of it, twice by crashing it: each time the next page read a whole save, up to 23 or so writes old (the browser's sync comes later than the write). In play a save comes once a room, so a tab closed within moments of entering a room may go on from the room before.
- **The whole way in a browser** (RS7, 2026-12-30, a real web build in Chrome): a new game, rooms entered, the tab closed, opened again, Play, Start: the same room and nothing of the save different, for a chamber run and a world run. It found that a teleport from the map ended the saving of a run.
- **The capture in the step**, on the web and with the largest world. A chamber run on the development machine (2026-12-30): 11 ms when the step wrote it as JSON, so the step only copies now (`RunCheckpoint.take`), 1.2 to 1.8 ms. Writing it after takes about 7 ms, 5 of them the map, some of it at a time (`encode_next`), and the text 1.5 to 2 ms more. A world of 129 rooms: 1.5 ms copied, about 8 ms written, 2 ms the text, 39 KB.

- **The cost on the web** (Chromium with no GPU on the development machine, tests running beside it, a drawn frame about 85 ms; the usual, then the worst of 12 saves): the step's copy 3 to 4 ms, 11 ms; the largest piece 2 to 6 ms, 11 ms; the file 2.5 to 3 ms, 10 ms. No frame stood out beside the others. Natively a piece is under 1 ms.

## Open questions for the owner

**Two tabs of the web game at once.** The older tab takes back what the newer one saved.

- **What happens:** a tab reads the browser's store once, as it opens. When it writes anything (choosing a slot is enough), the browser's store is made like that tab's own files, so what another tab saved since is lost. True of every save, not only a run, and older than run saves. The game cannot see it, so the check for a newer version's save helps on a desktop and not here.
- **How it was shown** (2026-12-30, a real web build in Chrome): a saved run in room 3; tab A opened and left at the main menu; tab B opened, played on to room 8 and closed; in tab A the slot was opened and left again; a third tab then went on in room 3.
- **The smallest guard proposed:** in `ci/build/web_shell.html` (the owner's file), before `engine.startGame`, ask the browser for a lock of the game's name (`navigator.locks.request` with `ifAvailable`), held for as long as the page lives. The browser lets it go when the tab closes or crashes. A tab that does not get it starts no game and says "Spellmerge is already open in another tab. Close that one, then load this page again." A browser without locks starts the game as today. Not built, so not tried.

## Decided for the owner

Small questions decided while building, by the owner's words above:

- **Bodies lying in a room** and marks on its floor are not saved. In a world, what you broke stays broken, what you lit stays lit, and what a boss's grave left stands there.
- **The party goes on together**: whoever was elsewhere in a world arrives beside the one who came into the new room.
- **A fight still going on in another room of a world** (only with several players) begins again with all its foes and props when somebody comes back to it. Cards it has dropped already are not dropped again.
- **A trick of the Magician's half played** is played again from its start; in the card trick, once somebody has given a card, it is over.
- **A continued run goes on with what it began with**: its seed, unlocks and what the hub had built then. Its rules (`SessionRules`: the tick rate, the shot cap and the like) are today's.
- **The run's first room is not saved.** Nothing has happened there yet; the first save is at the first new room.
- **Bodies that walk with a wizard** (a soul, a summon) are not saved: the wizard comes back without them.
- **A wizard's barrier** comes back as it was, and its start barrier is not given a second time.
- **What it cannot continue starts nothing**: a save of a run kind this build has not, or with a record that cannot be read, is refused with a reason and never half started.
- **In a new map after an update** the party keeps all it carries, its tally and the hub's Runedust; what still lay or was offered in the old rooms is gone. The places it had finished and those on the way stay finished.
- **When a player leaves**, the rooms entered after that are filled for those who are left, as they are for more when one joins.
- **Picking a wizard moves the player to its seat**: its colour and corner are the wizard's, not the ones the player first pressed in. The selector starts on the joining seat's own wizard. Two who still choose and pick each other's change places. A wizard is named by its colour ("Green wizard"), a number says little.
- **A joiner makes no enemy of a begun fight stronger**, a boss neither: each counts at most the players it was laid for. One who leaves makes them weaker, as before, and one who comes back gives that back.
- **Joining in the start room** goes by the same rule, so there is one rule for the whole run.
- **A wizard that left while down** comes back down and is revived as usual.
- **Joining while the party is on its way** to another room, or after the run's end, waits for that room or the hub.
- **A run's end is counted as the party goes home**, as before. Closing the game before that (while the loss or the ending is still on) leaves the last room to play again.
- **On the party screen** only the device that chose the save has joined; everyone else presses to join, those who had pressed something in the menu too. Any player who has picked may start once all have.
- **The spots have no number or colour of their own**: a player gets the wizard's.
- **A new wizard stays its player's** when a saved one becomes free again, until that player goes back to choose.
- **A guest cannot give the run up**: it ends the run for everyone, so it is the host's. A guest has Main menu, which leaves the party.
- **Giving up is for a run still going**: once it is won it cannot be lost.
- **The pause menu says what is true at that moment**: in the first room that the run is saved from the next one on, and it says so if the last save could not be written.
- **Hosting from a slot with a run in it** asks first and deletes that run, since a hosted game cannot go on with it yet (RS8). The save itself stays.
- **A run this version cannot go on with** is said so on its card. Play then goes to the hub, and the file stays until the next run's first save takes its place.
- **Alone on one's machine there is no Leave game**, online or not, host or guest (the orchestrator, 2026-12-30), since it reads as "I stop for today": Main menu does that and keeps the run. With several it says who leaves and that the wizard stays. When the last player is let go another way, the machine goes to the main menu and the run is kept, not lost. A host's machine doing so closes the party for its guests, as its Main menu does.
- **A newer version's save is never written over** by an older one still open: the older one says once that this run is not saved. Newer means the format's version (`RunFile.FORMAT`, `RunCheckpoint.VERSION`), not the build.
- **Agreeing to overwrite a slot, or to host from it, deletes its run whatever version wrote it**: the player was asked.
- **B on the selector of a joining player, the only one on its machine,** goes to the main menu, as any last seat let go.
- **A run with a developer command in it is saved too**, and goes on as one (no deeds, no Runedust), since a teleport from the map counts as such a command and anybody makes one. Only the developer menu's trial runs are not saved.
