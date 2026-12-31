# Online runs: join, leave and go on with a run as at one computer

Status: the plan, agreed 2026-12-30 (the orchestrator: "(b) it is"). Step 1 is built, and the benchmark behind the numbers (`tests/benchmark/run_join_cost.gd`).

## What the owner asked (2026-12-30)

"How about joining/leaving for online players?" Then, by the selector:

1. **How much:** "All of it, like at one computer". Friends join in the middle of a run with the room code, come back to their own wizard after a lost connection, and a saved run can be hosted and its wizards picked together.
2. **When they come in:** "As soon as they're ready". They see a loading screen, pick their wizard and appear next to you, even in the middle of a fight. The same rule as at one computer. If the wait gets too long, the owner is asked again.

You play on meanwhile, and nobody waits. This replaces "joining is only while the host is in the hub" (online-lobby.md, "What the players see", 10, and step L4).

And later the same day, told by the orchestrator:

3. **Where online is opened:** "So we can remove the online alter from the hub. And instead have them join on the slot screen - or a player can pause the game in run, and select "online" which then shows the code and another layer can enter it to join" (layer = player).
4. **The start screen with the four spots:** "Every time". "You always see it after choosing a save, also for a new game. You and your friends join there, at one computer or with the code, and start together. Alone it's just one extra press, since you're already in the first spot."
5. **A code's 15 minutes:** "I think 15 min for a code is fine. And then if needed, the host will generate a new one". So the room server stays as it is.
6. **Coming back by itself:** "The automatic reconnect would be good. So do that".

## In short

- **A machine that joins gets the state of the game as it is now**, in a strict form of its own, and goes on from there. 67 to 127 KB, however long the run is.
- **The wait is about 4 to 5 seconds after the machines are connected**, 8 to 11 on a machine half as fast. It doesn't grow with the run.
- **Tried, not guessed:** a fresh game sitting in the hub was given the state of a run 1, 3 and 60 minutes old and played on for 600 ticks. Its state was the same to the bit at every check.
- **The cost for those who play:** one pause as the state is copied. Today's copy takes 0.2 to 0.5 s, far too long. A small trial change halved it, and it has to come down to about a frame before this is turned on.
- **A friend whose link drops comes back by itself**, always within 7 minutes and mostly for longer. After that they need a new code from the host (section 3).

## 1. What happens online today

Tried on 2026-12-30 with two real game processes on one machine (`tools/online_room.sh` with a script that leaves, joins and picks), two players each. The rest is covered by tests that exist, or was only read in the code, as said.

| What | Today | How it is known |
| --- | --- | --- |
| A second player at a linked machine joins during a run | They choose, on every machine, in the right seat's corner. **Broken when they pick a wizard of another seat** (below) | tried |
| A guest's player leaves | Their wizard goes on every machine and waits for a player | tried |
| The host leaves | The guest's run goes on with the guest's own players | tried |
| A link drops in a fight | After 10 s of silence the seats leave, their wizards wait. The guest can't come back | tests, code |
| A run ends | Back in the hub, in a new recording, the party still together | tests, and tried once step 1 had mended the script, whose party no longer died: two runs from the stone, with the hub between, the same on both machines |
| A machine comes during a run | Turned away: "You can only join in the hub". Since step 4 it comes in | tests |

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

- **Whose wizard is whose.** The host gives each machine a random number as it joins, and the machine proves it when it comes back, without ever sending it. The host then gives its players the seats they had, if free, and the selector shows their own wizard first. If somebody else plays that wizard by now it stays theirs, and the returning player picks from those that wait.
- **Kept for a minute.** While its player's link is being tried again, a wizard is theirs: for one minute the others see it in the selector marked as waiting for its player and can't pick it. After that it is free to all.
- **A lost link.** The guest's screen says "Connection lost. Trying to get back in" and it tries by itself with the code it has, with a button to stop.
- **After a crash or a closed tab.** The machine keeps the last code and its number in `user://` until the run is over, for 15 minutes at most, and the main menu has "Join again".
- **The room is gone.** The screen says to ask the host for a new code, with the field to type it in. The machine's number still gives its players their own wizards first.
- **What a guest does today when the link drops** (play on alone in its copy of the run) is offered as "Play on alone", since a try to come back throws that copy away.

**The code and the server's 15 minutes.** The server closes a room 15 minutes after its last join, and that stays. So:

- **For players:** "Online" makes a code and shows it with the time it has left, and "New code" at any time. When it has run out it says so. Friends already in don't notice.
- **Unseen, for coming back:** while a friend's machine is in the game, or its link was lost and it didn't leave by choice, the host keeps a room open by itself and tells the friends' machines each new code over their links. With no friend in, nothing is opened.
- **How long a friend can be away.** A machine that is away can't be told a new code, so what counts is how old the last one it heard was. If the next room is only opened as the old one closes, a link that drops at a bad moment leaves seconds. So the next is opened when the room is 7 minutes old, and the old one is left open until the server closes it:
  - Away for **up to 7 minutes: always finds the way back**, whenever the link dropped (15 minus 7, less the time to notice).
  - Up to 15 minutes: depends on the moment. Longer: never by itself.
  - Trying again at once, which is nearly every lost link, always falls within that. What remains is a tab or game closed and opened again much later.
  - While a friend is away nothing is renewed early, since it couldn't be told.
  - It costs the server one more socket for each host with friends, for half of the time.
- **A guest that is only slow** isn't thrown out while it still says anything.

## 4. Opening the room, and starting together

- **The altar goes** (`content/props/hub_altar`), with its prompt, the code over it, the place beside it where a joining machine's players arrive, its lines and tests. The hub's empty place gets something that fits it, or its floor.
- **"Online" in the pause menu**, in a run and in the hub. It opens the room and shows the code, large and easy to read aloud, with who is there, the time left, "New code" and a way to close it. The game doesn't stop for the others meanwhile.
- **The start screen, every time.** The party screen (run saves RS6) comes after choosing a save, for a new game too. With no run in the save the spots show new wizards, their colours and nothing to pick. Start goes to the hub, and whoever is in stands there from the first moment.
- **"Online" on the start screen.** The code is shown there. A friend who joins by it while the host stands on that screen sees the same screen, takes a spot and picks there.
  - **The four spots are shared.** The host's machine decides who had a wizard first.
  - **On the wire:** a guest sends what its player did (join, scroll, pick, back). The host sends what the four spots show: a wizard's colour, staffs and health, as numbers of the game's own content. No save file crosses.
  - **The start** is the host's. The run begins on the host as with Play, and each guest comes in as in 2, on the seat of the wizard it picked. So there is one way into a run, not two, and no save on the wire.
- **Host in the main menu goes**, and with it the question "Hosting deletes it" for a save with a run in it, which can now be hosted. Join online stays.
- The save stays the host's, as today. A guest's own saves are never touched.

## 5. Another version of the game

Refused before anything else is read, with the words there are: "The host has a different version of the game. You both need the same one." This is checked for the header today. The room server's codes are read before that, so their form has to stay as it is; a test with the last release's messages holds it there.

## 6. The steps

Each is a PR of its own and useful by itself, in the order they are built (the orchestrator, 2026-12-30). The bold numbers are the steps' names, which the text above uses.

1. **1: mend today's online** (section 1): a player on any machine gets the wizard they pick, a returning player's seat, and a slow start throws nobody out nor slows a guest's presses. *Tests:* two machines in one process, each kind of pick (guest from guest, guest from host, host from guest, both choosing); a host silent for 30 s while it loads; the try with two processes kept as `tools/online_room.sh`'s own, a run's end with it. *Built, on `claude/online-seats-mended`.*
2. **1b: the start screen every time**, offline. *Built.* *Tests:* a new game and a saved run, alone and with four; the bots, screenshots and tests that start by the save picker press once more.
3. **1c: "Online" in the pause menu, the altar out of the hub.** The code there and on the start screen. *Tests:* a room opened, run out, renewed and closed; the hub without the altar. *Built, on `claude/online-in-the-menus`:* the heap of lost things stands where the altar did. A room can be opened in a run already; whoever tries to come in then is told to wait for the hub, until step 4. Linking two machines by swapping codes by hand stays for the tools and tests only (`tools/online_pair.sh`).
4. **2: the state copied quickly.** The change tried here first, then a native kernel, with the GDScript as its reference, compared to the bit. The tick has a thread of its own, so a copy made there between two ticks may cost the picture nothing: the ticks owed are caught up in a row. *The gate for step 4:* the host's longest frame and its longest gap between ticks, in the largest world with four players, with threads and in a browser. *Tests:* the snapshot tests as they are; every card, enemy and room copied by both ways and compared. *Built, on `claude/state-copied-quickly`:* `BodyKernel.state_copy`. Made on the main thread between two ticks: the tick's own thread would win nothing, since the main thread waits for that tick before it opens the next, so the picture would stand as long. So the pause is both the longest frame's and the longest gap between ticks' extra. Measured in the container (`tests/benchmark/snapshot_cost.gd`, four players, no picture): a chamber 54 to 61 ms (GDScript 96 to 113), a world 81 ms after a minute (143) and 137 to 150 ms after three, with 335 areas (257 to 264). Three quarters of that is the props standing in the world, about 0.24 ms each: one at rest as one short record is what is left to win. Not measured: a browser, and a player's machine.
5. **3: the state's wire form**, not used by the game yet. *Tests:* every snapshot the tests make goes through it and plays on the same; cut, changed and random bytes, huge counts, wrong types, numbers out of range: refused, nothing changed, no memory taken. A fresh reviewer tries to break the reader, as a stranger's machine would. *Built, on `claude/state-on-the-wire`:* `StateWriter`, `StateReader`, `StateForm`, `GameFiles` (core/sim/README.md, "The state on the wire"). With four players it is 63 to 84 kB packed, 9 to 10 MB unpacked. In the container it is written in 0.15 to 0.3 s, a piece at a time beside the game (the longest piece about 60 ms: for step 4 to put on another thread), and read behind the loading screen in 0.6 s (a chamber) to 1.1 s (a world after a minute) and 2 to 3.5 s (after three).
   - **2b: the pause made short enough to turn on.** What rests is copied in the ticks before (`SnapshotAhead`, core/sim/README.md, "Snapshots"), a room's queue with nothing in it is one word, and a dash's homing is made as a body first dashes. The aim: at most about two frames of the picture and three ticks owed in a world after five minutes. *Tests:* the same bytes as a copy made whole in that tick, whatever was hit, moved or gone since. *Built, on `claude/state-copied-ahead`:* in the container (`tests/benchmark/snapshot_cost.gd`, four players, no picture) a world after three minutes stands for 44 ms (141 without), after five 47 ms (139), a chamber 25 to 29 ms. In headless Chromium, drawing nothing, the world after three minutes stands for 47 ms (118). That is three ticks owed, and nearly three frames of the picture at 60 a second. What is made ready takes about 90 ms in all, a third of a millisecond a body. Not measured: a player's machine.
6. **4: into a run under way.** Turns it on: friends come in with the room code, and a machine whose link was lost comes back by typing it. "Only in the hub" goes. *Tests:* two and three machines, in a fight, in a boss's intro, in a loading room, in a world with players far apart; the joining machine lost halfway; hashes the same throughout; the host's longest frame measured. *Built, on `claude/into-a-run`:* the host records on from where it stands and makes the state ready beside the game (`StateOffer`); the friend's machine reads it behind its loading screen (`NetArrival`), catches up, and only then asks for seats. Its HUD and looks are told of the run by `rebuild_derived()` and `run_restored`, since a restore sends no `run_begun` or `room_entered`. In the container the host's longest frame while a friend came in was 57 ms, and a world after three minutes was read in 0.8 s; in headless Chromium the longest piece of the writing was 41 to 58 ms, and the world was read in 1 s. Two real processes stayed the same over every check, also with the run lost while the friend was new.

     **What the host sees of it**, with the picture drawn (software drawing in the container, a world after five minutes, four players, 322 areas; `tests/benchmark/offer_cost.gd`): the five longest frames are 245 to 259 ms with nobody coming, 258 to 293 ms as a friend comes in five times. In headless Chromium (a world after three minutes): 445 to 475 ms with nobody coming, 428 to 490 ms with a friend, so nothing to see over what the drawing varies by itself. The copy itself is one piece of about 47 ms: what may still be split off it is small and changes every tick, so it stays.

     **Awkward moments, each tested:** in a fight, a passage, a boss's intro and his fight, while the game is paused, as the run is lost and as it is won, in a hub the party leaves for a run, two friends at once, and a friend who gives up on the way or is lost there. The party plays on each time and the ticks stay the same. No enemy gets stronger, as at one computer. A parting on a machine that came in this way leaves no replay file there, since it has no beginning to play from; the host's has it if it recorded from the start. Not measured: a player's machine with a graphics card, and a real network.
7. **7: starting together on several machines** (RS8): the start screen's four spots, for a new game and a saved run. *Tests:* four spots over three machines, two picking one wizard at once, a machine lost while choosing. *Built, on `claude/starting-together`:* the host's start screen stays the one that decides; what it shows goes out as it changes (`PartyTold`: the wizards' staffs by id, their health, who stands where), and a friend's machine shows it and sends what its players do. Any of them starts, as at one computer. The friends' wizards stand there from the first tick, and each machine comes in as in step 4, onto the seat kept for it.
8. **5: coming back by itself** (section 3). *Tests:* a link dropped in a fight, twice in a row, with the wizard's minute running out, across a renewed code, after a crash, and with the room gone. *Built, on `claude/coming-back`:* net/README.md, "A lost link". Two real processes over WebRTC, the link cut in a run (`tools/online_room.sh 3500 1 0 0 1 1`): the friend was back by itself with its own wizards, and every check agreed. Three things as built: the copy of the run stands still while it tries, so nobody dies in it; the new code is typed in the main menu's box, one press away; a host that leaves by choice says so, and nobody tries to come back to it.

Coming back and brand new players are the same work with (b), so step 4 brings both.

## Left open

- **A machine with a graphics card.** The pause as a friend comes in is about 47 ms in the container's own time: three ticks, and nearly three frames of the picture at 60 a second. How it feels on a player's machine is still to be tried.
- **A replay of a run joined halfway** starts at the join, so a saved one can't be watched from the run's start on that machine.
