# Online runs: join, leave and go on with a run as at one computer

Status: the plan, 2026-12-30. Nothing of it is built yet but its benchmark (`tests/benchmark/run_join_cost.gd`).

## What the owner asked (2026-12-30)

"How about joining/leaving for online players?" Then, by the selector:

1. **How much:** "All of it, like at one computer". Friends join in the middle of a run with the room code, come back to their own wizard after a lost connection, and a saved run can be hosted and its wizards picked together.
2. **When they come in:** "As soon as they're ready". They see a loading screen, pick their wizard and appear next to you, even in the middle of a fight. The same rule as at one computer. If the wait gets too long, the owner is asked again.

You play on meanwhile, and nobody waits. This replaces "joining is only while the host is in the hub" (online-lobby.md, "What the players see", 10, and step L4).

## In short

- **A machine that joins gets the state of the game as it is now**, in a strict form of its own, and goes on from there. 67 to 127 KB, however long the run is.
- **The wait is about 4 to 5 seconds after the machines are connected**, 8 to 11 on a machine half as fast. It doesn't grow with the run.
- **Tried, not guessed:** a fresh game sitting in the hub was given the state of a run 1, 3 and 60 minutes old and played on for 600 ticks. Its state was the same to the bit at every check.
- **The cost for those who play:** one pause as the state is copied. Today's copy takes 0.2 to 0.5 s, far too long. A small trial change halved it, and it has to come down to about a frame before this is turned on.
- **The room server closes a room after 15 minutes without a join.** The game can get round that by itself, but the code then changes. Keeping one code for the whole run needs a small change on the server, which only the owner can put online.

## 1. What happens online today

Tried on 2026-12-30 with two real game processes on one machine (`tools/online_room.sh` with a script that leaves, joins and picks), two players each. The rest is covered by tests that exist, or was only read in the code, as said.

| What | Today | How it is known |
| --- | --- | --- |
| A second player at a linked machine joins during a run | They choose, on every machine, in the right seat's corner. **Broken when they pick a wizard of another seat** (below) | tried |
| A guest's player leaves | Their wizard goes on every machine and waits for a player | tried |
| The host leaves | The guest's run goes on with the guest's own players | tried |
| A link drops in a fight | After 10 s of silence the seats leave, their wizards wait. The guest can't come back | tests, code |
| A run ends | Back in the hub, in a new recording, the party still together | tests, and tried once step 1 had mended the script, whose party no longer died: two runs from the stone, with the hub between, the same on both machines |
| A machine comes during a run | Turned away: "You can only join in the hub" | tests |

**Broken today, mended first** in a small PR of its own:

1. **Picking another seat's wizard fails online.** At one computer the player's device moves to that seat. Online nobody moves it: a seat another machine plays is skipped. Two outcomes:
   - After half a second they get the wizard of the seat they sit on, not the one they picked (read in the code).
   - If somebody still chooses on the picked seat, that player gets the wizard instead, and the one who picked it is left with no wizard and no selector (tried: the guest picked wizard 3, the host's player got it).

   It is easily met: a player who leaves and comes back is given the lowest free seat, not their own.
2. **A slow run start throws every guest out.** While the host lays a run's rooms no ticks go out, and it says nothing else. A guest that hears nothing for 10 s leaves: "The host left". Seen three times on the development machine while it was busy and the start took 10 to 11 s. With nothing but the two games running it is quiet for 5 to 6 s, so a computer half as fast throws its guests out at each run's start.
3. **After each run start a guest's presses lag by up to a second.** The pings that waited while the host laid the rooms count as a slow link (tried: 5 s, and an input delay of 60 ticks in place of 5), until newer ones take their place.

## 2. How a machine comes into a run under way

### The three ways

- **(a) The run's last save, and every tick since.** The checkpoint of the last new room, then the frames from there.
- **(b) The state as it is now**, in a strict form for the wire.
- **(c) The run's recording from its start.** What the hub does today.

### Measured

Four players, one thread, no picture, on the development machine (4 cores). The long runs shared it with other work, so their times are on the high side. A tick costs a joining machine 2.3 ms in a chamber run and 2.7 ms in a world run (measured 3 minutes in; the frames' bots, which it does not run, taken out). "Half" is a machine half as fast, worked out as twice every time, with the run going on meanwhile. Connecting (1 to 3 s) and the game's first load are the same as today and come on top.

**Seconds until in:**

| | Chamber | Chamber, half | World | World, half |
| --- | --- | --- | --- | --- |
| **(b) at any time in the run** | **3.6** | **7.8** | **4.6** | **10.5** |
| (a) 1 minute in the room | 11 | 26 | 13 | 33 |
| (a) 5 minutes in the room | 48 | 115 | 60 | 150 |
| (c) 5 minutes into the run | 47 | 111 | 59 | 145 |
| (c) 20 minutes | 188 | 445 | 234 | 582 |
| (c) 60 minutes | 563 | 1,335 | 702 | 1,745 |

(a) and (c) are worked out from the tick's cost, with (a) given 1.5 to 2 s to set up. A tick gets dearer later in a run, so their long times are the least they could be.

**Bytes, and the state's size:**

| Into the run | State (b), packed | Bodies in it | Last save (a) | Frames from the start (c) |
| --- | --- | --- | --- | --- |
| Chamber, 1 min | 66 to 72 KB | 45 to 51 | 39 KB | 0.16 MB |
| Chamber, 5 min | 79 KB | 61 | 42 KB | 0.81 MB |
| Chamber, 20 min | 105 KB | 144 | 52 KB | 3.2 MB |
| Chamber, 60 min | 127 KB | 234 | 60 KB | 9.7 MB |
| World, 1 min | 72 KB | 134 | - | 0.16 MB |
| World, 5 min | 89 KB | 307 | 47 KB | 0.81 MB |
| World, 20 min | 123 KB | 418 | 64 KB | 3.2 MB |

The world run's 60 minutes were not reached. Nothing suggests a jump there.

**What (b) is made of:**

| | Chamber | World |
| --- | --- | --- |
| The host copies the state (one pause, today) | 180 to 460 ms | 270 to 540 ms |
| The same with the trial change (a chamber run, 30 s in) | 91 to 108 ms | not tried |
| The host writes and packs it (from the copy, so over many frames) | 80 to 200 ms | 110 to 260 ms |
| The joining machine starts its world | 0.9 to 1.2 s | 1.1 s |
| It takes the state in | 2.0 to 2.6 s | 2.6 to 2.7 s |
| It plays the ticks it missed | 0.4 s | 0.6 s |

### Compared

| | (a) Save and ticks | **(b) State** | (c) From the start |
| --- | --- | --- | --- |
| The wait | Grows with the time in the room | **Always the same** | Grows with the run |
| The same on every machine | **No.** See below | Yes, shown to the bit | Yes |
| The host's frames | A save's cost | One pause, to be brought down | Nothing much |
| Risk | High: the game would change for those who play | A new thing to read off the wire, and it is large | Low |
| Work | Much, and it shows | Much, and it doesn't show | None |

**Why (a) doesn't work.** A save is not the state. Going on from one makes these new: the fight in the room and in every other room of a world, shots, statuses, totems, props' damage, bodies and marks on the floor, and a downed wizard stands. So a machine that starts from the save isn't where the others are, unless **every** machine starts its recording anew from the save at that very moment, at each new room. That is a load of 1 to 3 s for everybody at each door, and in a world it would begin other players' fights again. It can't be done unseen.

**Recommended: (b).** It is the only one with a wait that stays short, and it was shown to work.

### The state on the wire

A snapshot already holds all of the state. It isn't fit for the wire, since it names scripts, scenes and nodes. The wire form is written and read by code of its own (`core/sim`, so `net/` only carries bytes):

- **Never a name or a path.** Scripts, resources and scenes are numbers in tables that both machines make from their own game. Build and content are checked to be the same before anything else, so the tables are too. A number outside its table is refused.
- **Only the simulation's own scripts.** The reader makes objects only of scripts the state walker finds in this game, and fills only the members it knows, each checked against its declared type.
- **Limits on everything:** the packed and unpacked size, how deep, how many objects, each list and text. Memory is asked for only after the count was checked against the bytes that are left.
- **Checked before it is used.** Read whole, then handed to the restore; nothing of the running game changes when it is refused. The tables the native code reads by index (projectiles, the room grid, combat, actors) are checked for size and range too, since a wrong number there is worse than a wrong picture.
- **Only a host sends it, only to a machine that asked, once.** A guest never sends state.
- **The host sends its hashes of that tick with it.** The joining machine compares before it shows anything, and the usual checks go on after.

### Joining, step by step

1. The machines link. The header goes first, so another version is refused at once (see 5).
2. The joining machine loads and starts its world behind the loading screen, then asks for the state. Asking late keeps the ticks it misses few.
3. The host copies its state between two ticks, writes and packs it over the next frames, and sends it in parts of 16 KB. It plays on. The ticks from there on follow.
4. The joining machine takes it in and plays the ticks it missed behind the loading screen, several times as fast as today's catching up, which leaves most of each frame unused.
5. Its players press join, choose in their corner as at one computer, and appear.

If the host records nothing yet (it plays alone with its room open), its recording begins at that moment, with the state in place of a start. Ticks from before are not needed by anybody.

## 3. Coming back

- **Whose wizard is whose.** The host gives each machine a random number as it joins, and the machine says it when it comes back. The host then gives its players the seats they had, if free, and the selector shows their own wizard first. If somebody else plays that wizard by now it stays theirs, and the returning player picks from those that wait.
- **A lost link.** The guest's screen says "Connection lost. Trying to get back in" and it tries by itself with the code it has, for a minute, with a button to stop. After that the main menu has "Join again" with the code filled in. A game that was closed keeps the code and its number in `user://` until the run is over, so this works after a crash too.
- **What a guest does today when the link drops** (play on alone in its copy of the run) is offered as "Play on alone", since a try to come back throws that copy away.
- **How long the room stays open:** as long as the host plays, in the hub and in runs. It closes with the host's game or by the host.
- **The room code and the server's 15 minutes.** The server closes a room 15 minutes after its last join (`server/signal/rooms.js`, `roomMs`), and most runs are longer. Two parts:
  - **In the game:** when a room is closed for its age, the host opens a new one at once and tells its guests the new code over their links, so a machine that drops later comes back by itself. A friend who was told the first code is told "There is no room with that code", so the host's screen shows the new one.
  - **On the server:** let a room live as long as its host's socket is open, with 12 hours as the most. The socket sleeps on the server meanwhile, as it does today. Then the code never changes. **The owner's to put online.** The game works without it.
- **A guest that is only slow** isn't thrown out while it still says anything.

## 4. Opening the room, and hosting a saved run

- **Opening a room in a run.** Today only the hub's altar does. The pause menu gets "Play online" in a run too, and shows the code while the room is open.
- **Hosting a saved run** uses the party screen that Play opens, with "Play online" on it.
  - **The four spots are shared.** A guest's machine shows the same screen. Its players take spots, scroll and pick there, and everybody sees every spot. The host's machine decides who had a wizard first.
  - **On the wire:** a guest sends what its player did (join, scroll, pick, back). The host sends what the four spots show: a wizard's colour, staffs and health, as numbers of the game's own content. No save file crosses.
  - **The start** is the host's. The run begins on the host as with Play, and each guest comes in as in 2, on the seat of the wizard it picked. So there is one way into a run, not two, and no save on the wire.
  - A friend who comes later joins the run under way and picks from the wizards that wait.
- The save stays the host's, as today. A guest's own saves are never touched.

## 5. Another version of the game

Refused before anything else is read, with the words there are: "The host has a different version of the game. You both need the same one." This is checked for the header today. The room server's codes are read before that, so their form has to stay as it is; a test with the last release's messages holds it there.

## 6. The steps

Each is a PR of its own and useful by itself.

1. **Mend today's online** (section 1): a player on any machine gets the wizard they pick, a returning player's seat, and a slow start throws nobody out nor slows a guest's presses. *Tests:* two machines in one process, each kind of pick (guest from guest, guest from host, host from guest, both choosing); a host silent for 30 s while it loads; the try with two processes kept as `tools/online_room.sh`'s own, a run's end with it. *Built, on `claude/online-seats-mended`.*
2. **The state copied quickly.** First the change tried here, then what else is needed for a pause of about one frame with the largest world. That last part probably means doing it in the native module, so its libraries are asked for then. *Tests:* the snapshot tests as they are; every card, enemy and room copied by both ways and compared.
3. **The state's wire form**, not used by the game yet. *Tests:* every snapshot the tests make goes through it and plays on the same; cut, changed and random bytes, huge counts, wrong types, numbers out of range: refused, nothing changed, no memory taken.
4. **Into a run under way.** Turns it on: friends come in with the room code, and a machine whose link was lost comes back by typing it. "Only in the hub" goes. *Tests:* two and three machines, in a fight, in a boss's intro, in a loading room, in a world with players far apart; the joining machine lost halfway; hashes the same throughout; the host's longest frame measured.
5. **Coming back by itself:** own wizard first, trying again, "Join again", the room open for the whole run. *Tests:* a link dropped in a fight, twice in a row, with the wizard taken meanwhile, after 15 minutes.
6. **A room opened in a run**, from the pause menu.
7. **Hosting a saved run** (RS8): the party screen on several machines. *Tests:* four spots over three machines, two picking one wizard at once, a machine lost while choosing.

The brief asked for coming back and continuing first and brand new players after. With (b) both are the same work, so step 4 brings both. Step 7 needs 4 but not 5 or 6, so it can go before them if saved runs matter more.

## Left open

- **The web.** Nothing here is measured in a browser, where the state's copy and its reading will take longer. Measured in step 4, before it is turned on there.
- **The host's pause.** If about one frame can't be reached in a large world, the orchestrator is told, with the number, before step 4.
- **A replay of a run joined halfway** starts at the join, so a saved one can't be watched from the run's start on that machine.

## For the owner

1. **The room server** (section 3): may a room stay open as long as its host plays, up to 12 hours? It's a small change that only the owner can put online. Without it the code changes every 15 minutes or so.

The wait doesn't need asking about again unless 4 to 5 s, or 8 to 11 s on a slow machine, is too long.
