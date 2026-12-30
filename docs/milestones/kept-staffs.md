# Kept staffs: staffs with a power, taken home to start later runs

**Status (2026-12-30): a plan, nothing built.** The owner asked for it on 2026-12-30. What the owner said is under "The owner's answers"; everything else is Claude's proposal, the owner's to overturn. The open questions are at the end.

In one paragraph: some staffs found in a run have a **power**, one thing no card does, that makes a build possible. At a run's end, won or lost, each player may take one such staff home with up to three of its cards at level 1. It then stands on a rack in the hub and any later run can start with it. Places are few, so keeping one may mean giving one up. Two kept staffs can be **joined**: one's power on the other's body.

## The owner's answers (2026-12-30)

- Asked for: "Can we maybe design a better system for selecting a starting build".
- What is wrong today: "Nothing to unlock" and "The builds are not that good. The stormcaller is very bad". "We can change the game if needed".
- The way chosen: "Keeping a staff seems decent. [...] I also like that a staff has a unique build enabling effect". Then, by the selector: plan it. Kept **win or lose**, with limited places, so a player chooses what to give up.
- Extra, chosen: **join two staffs** (give up two to put one's power on the other's body).
- Turned down for now: a leaning chosen before the run, trying a start before the pick, a challenge per start, staffs that remember, lost staffs. Not chosen: point-buy starts, three rolled starts, fixed versions of builds, a school with a skill tree.
- The same day: "Melee is too weak", and in chamber runs certain modifiers and the carrier a build wants are missed. Powers should help with both.

Why only the staff and a few cards go home, never the finished build: with a whole build kept, one strong combo (`on_hit, bolt, nova, bolt`) soon becomes everyone's only start.

## 1. What a power is

A **sigil** says *when* a staff casts by itself, and can be moved. A **power** says *what this staff's casts do*, and cannot.

| Rule | Why |
| --- | --- |
| One power a staff. It is born with it; it is never moved, sold apart or taken off (but for joining, in the hub). | The staff itself is the find. |
| It changes how the staff is played, never only a number. "+30% damage" is not a power. | Numbers are the staff's roll, cards and relics already. |
| It must make some cards much better than they are on a plain staff, and it names them ("cards it wants" below). | This is the test of "build enabling". A power whose list is "anything" is cut. |
| It works with three plain cards. Each power names its own default cards (at most three) that show it. | A kept start has three cards. |
| **Nothing that comes of a power's cast sets off a power**, its own or another's: not its hits, its triggers, its reactions, nor a sigil it wakes. | No endless loops, by one rule for all. |
| Each power has a hard limit (a count, a range or a wait), written in its file. | The danger column below. |

**How it is read.** Its name, one sentence of at most 90 characters, and its icon, on every card that shows the staff, where a plain staff shows its best number (mockup 3). On the staff: a small gold collar with a gem in the power's colour under the head, a soft glow and a few motes. The head and shaft are the staff's own art, so it still looks like a staff a wizard could hold.

**How it hooks in.** Three kinds, each on something the game has:

| Kind | Built on | Example |
| --- | --- | --- |
| **Graft**: a card added free when the staff's spell is worked out | `CardGraft`, which relics use, but for this staff only | Homecoming, Rune Line |
| **Cast**: counts this staff's casts, or makes one more | `Caster`, beside the sigils | Third Swing, Afterimage |
| **Event**: hears a hit, a miss, a dash or a trigger and answers with a cast | the core events, and standing a staff somewhere (`Spells.stand_staff`, which bosses use) | Step In, Answer |

**With the rest of the game:**

- **Modifiers and triggers** follow their own rules. A cast a power makes is an ordinary cast of the staff's next spell, so its cards apply.
- **Sigils** fit as on any staff. A cast a sigil makes counts for the power (unless a power's own cast woke the sigil): Third Swing on a staff that casts by itself works.
- **Souls** (the sigil that gives a staff to a helper) cast the staff with its power, each soul with counts of its own.
- **Copycat** copies the spell, not the power.
- **Foes** never hold one at first. Later (step 10), a rare elite carries one, uses it on you, and drops it: you learn a power by meeting it. That needs a clear warning before each use.

## 2. The first twelve

Cost: S is a graft or a few lines in the caster, M a new hook with its tests, L new engine work. **Bold** names are the five to build first.

| Power | On the card | The build it opens | Cards it wants | The danger | Cost |
| --- | --- | --- | --- | --- | --- |
| *Melee* | | | | | |
| **Third Swing** | Every third swing also casts the next spell for free. | A fighter whose swings pay for big spells | katana, claws, then one costly carrier (rocket, thunderbolt) | Fast claws and a very costly spell. The free cast still takes its cooldown. | M |
| **Step In** | A swing with nobody in reach first carries you to the nearest enemy. | Hammer and scythe that always arrive | hammer, scythe, heavy, on hurt | Free escape. At most 5 cells, only toward an enemy in sight, never over a pit or through a wall or door, once every 1.5 s. | M |
| Flying Edge | Your swings send their edge flying ahead. | Swings that use every shot card | katana, pierce, bounce, homing, triple | Many edges from one swing. One edge a swing, at half damage. | M |
| Grudge | Hits you take charge the staff. The next swing lets it all out around you. | A bruiser that wants to stand close | hammer, shield, siphon, on hurt | Hurting yourself on purpose. Only enemies' hits count, and the charge has a top. | M |
| *Shots* | | | | | |
| **Homecoming** | Shots that hit nobody come back and hit on the way. | Wide, wild sprays: a miss is a second chance | broadside, spray, triple, slow, on hit | Twice the shots on screen. Each comes back once, and never splits on the way. | S |
| Far Hand | This staff's next cast leaves from where its last spell ended. | Walking a spell across the room | teleport, pulse, nova, black hole | Fighting from off screen. It must end in your room and within sight; it fades after 3 s. | M |
| *Areas* | | | | | |
| **Rune Line** | Runes and pools you place are linked. Anyone crossing a line is hit. | Fences and corridors | rune, pool, linger, slow, bigger | A web of lines. Each links to its nearest two, and there are at most 8 lines. | S to M |
| Growing Ground | An area cast onto one of its kind joins it, and it grows. | One great pool in place of many | pool, field, linger, fire, frost | A pool as big as the room. At most three times the size, and joining never gives it more time: it ends when the first would have. | M |
| *Summons* | | | | | |
| Stand-In | Cast another staff and this one stays behind, casting its next three spells. | Two staffs fighting at once | totem, wisps, any costly spell | Going back and forth. It pays its own mana and must rest before it stands again. | M |
| *Elements* | | | | | |
| Kindling | A reaction this staff sets off spreads to everyone near it. | Two elements, whole groups | fire, frost, water, lightning, on reaction | A chain without end. The spread reactions do not spread. | M |
| *Triggers* | | | | | |
| Answer | When this staff's trigger goes off, your next staff casts its next spell there. | Two staffs as one machine | on hit, on kill, on wall, timer | Very many triggers a second. The next staff (the one on the button after it) pays its mana and cooldown. | L |
| *Movement* | | | | | |
| **Afterimage** | Your dash casts this staff where you started. | Hit and leave: dash through, spells behind | rune, pulse, nova, wall, hold | A dash with no wait. Only when the staff's cooldown is over, for its own mana. Two such staffs both cast, each by its own cooldown. | M |

The first five cover melee (two, as the owner finds it weakest), shots, areas and movement, and use each of the three kinds of hook once at least, so what comes after is mostly content.

As all spells do, what a power casts hurts everybody in its way, you and your friends too (DESIGN.md, "Everything hurts everything"). Only Step In looks for enemies, since it moves you and hits nobody itself.

**What melee gets:** Step In is for foes that are hard to reach, Grudge for the hits taken, Third Swing and Flying Edge for growing late in a run (every new costly or shot card now helps a swing).

**To check when Rune Line is built:** Fence is accepted on runes, pools and walls today, but no one has seen its lines strike between two runes in play. If they don't, it is an M.

## 3. Finding them in a chamber run

| Where | How often (first numbers) |
| --- | --- |
| The very first staff chest on a new save | Always one, whatever its tier. The game does this for its named finds already (`StaffFinds`). |
| A door that shows a staff | A rare staff 1 in 4, very rare 3 in 5, fabled always; common and uncommon never |
| The mini boss halfway through a level | One of the choices, always |
| A boss's pick of three | One of the three, always |

That is about one or two offered to each player in the first level and three to five over a full run. **A run that reaches the first mini boss has had one on offer,** so most losses still have one to take home.

**How a player aims for one:**

- The mini boss and boss are sure, and each player picks for themselves.
- Powers have a theme (melee, shots...). The offer leans to the party's build with the lean loot has already (`LootLean`), so a katana makes a melee power likelier.
- A staff door that holds a power shows the gem on its sign.
- No power is offered twice in a run before all have been seen.

If the build-steering plan (`claude/build-odds`) lands, its ways to steer cards can steer powers too. Nothing here waits for it.

## 4. Taking one home

**The moment** (mockup 2). The party is back in the hub, as after any run, won or lost. The run's end panel shows as today. By each player stand the staffs with a power they held when the run ended. Walking up and pressing A opens **Take one home**:

1. Pick one staff.
2. Pick up to three of the cards on it. A sensible choice is made already.
3. If the places are full, pick the staff it replaces, shown with its power and name.

Each player does this for their own staffs, in their own panel, whenever they like. **Nobody waits:** others can walk about, or hit the gong. A staff not chosen yet keeps waiting, also after the game is closed. It goes only when a later run brings that seat new staffs with a power, and the panel says so before the gong is hit.

**What is kept**

| | |
| --- | --- |
| Kept | The staff's look, its power, its character (what it is good and bad at), and up to three cards that were on it |
| Which cards | Common or uncommon ones, back at level 1; at least one must be a carrier (with none to pick, the power's own default carrier is given). Rarer cards stay behind, shown greyed. |
| Not kept | Sigils, relics, levels, rarer cards, the staff's tier, slots over six |

Three cards cannot hold the owner's example: tried in the game's own compiler, no three cards of `on_hit, bolt, nova` make that chain, since a trigger needs a second carrier after it. Smaller chains may fit (a trigger and two different carriers, not tried yet); section 7's search looks for them.

**How the numbers come down.** A roll's qualities have a worth from 0 to 1. Measured on 2026-12-30:

| Staff | Worth |
| --- | --- |
| The four starter builds' main staffs | 0.45 to 0.57 |
| A common staff in the first level | 0.56 |
| A very rare staff in the last | 0.88 |

A kept staff is brought to **0.55**: every quality moves by the same share, down or up, held inside what a first-level roll allows, and it has six slots whatever it had. A slow, mighty staff is still slow and mighty, only less so. The panel shows the numbers it will have at home, never the run's.

**Taken home again.** A kept staff that starts a run is already home. Carried to the end of that run, it is not offered again: it never makes a second one, for its owner or for a friend who picked it up, and its cards stay as they were. Giving up a place is done at the rack.

**Places.** Three on each rack, a fourth and a fifth for Runedust (40 and 80). Few enough to choose, enough for one of each way to play. The save has four racks, one a seat, in the seat's colour. Only the player in that seat can take from it, buy places on it or give up a staff there. A rack follows the seat, not the person: a friend who sits down as player 2 gets player 2's rack. Runedust is the save's one shared purse, as today.

**The odd ends**

| Case | What happens |
| --- | --- |
| Everyone down | A run's end like any other |
| The run given up from the menu | The same, but only once the first mini boss is beaten, or grabbing the first chest and giving up would be the quickest way to a full rack |
| A staff not found in this run (the hub's cheat code) | Can't be taken home |
| The game closed mid-run | Not an end: the run is saved and goes on later |
| One player leaves mid-run and the others finish | Their staffs with a power wait for that seat in the save |
| No staff with a power held | Nothing shows |
| Online | The host's save, as all progress today. A guest starts with one of the four builds; they can't take from the host's racks, take home or join, at first. Open question 5 asks about guests' own saves. |

## 5. Picking a start in the hub

**The rack** (mockup 1) stands by the Armory: one post-and-beam rack with a hole for each place. Kept staffs stand in it, an empty hole glows faintly, a locked one has a small plate with its price. Walk up, A, and the panel shows the power, the cards it starts with and its numbers; A again and the wizard holds it. The post shows the nearest wizard's rack, their colour on its beam; each player's panel always shows their own. Two may start with the same power.

Every kept start also has the Curl staff with a dash on RB, as the four builds have, so nobody starts without a way to move.

**The four builds stay** as the starts everyone has from the first minute, in the Armory, with its ranks as they are (each rank adds a card to a build's bag). They are the safe, taught starts; kept staffs are the ones you earned. Making the four better, the Stormcaller first, is a separate task.

**Something to look forward to from the first minutes:** the rack is there on a new save, empty, three holes glowing. Going near it, the Runekeeper says one line: "Bring a staff with a gem home." The first staff chest then holds one. After the first run, even a bad one, a new player has a start of their own.

**The codex** gets a page of powers: those met, with their sentence, and the rest as dark gems.

## 6. Joining two staffs

**Where:** a bench on the Wright's islet, beside the blueprint table (mockup 4). The Wright is freed by the first boss, so joining comes after a few runs, when a rack is filling.

**What happens:** one staff gives the **body** (look and numbers), the other the **power**. A button swaps them. Up to three cards are picked from both staffs' cards. Both staffs are given up, the other power is lost, and it costs 30 Runedust. The panel shows the result before A.

**What stops one best staff:**

- Never two powers on a staff.
- A kept staff's worth is set by the power on it, at each start (0.55, or the power's lower one, section 7). So joining changes a staff's character, never its strength.
- The cards stay three, common or uncommon, level 1.
- You give up two found staffs for one.

What it is for: the power you love is on a staff that fights it, such as Third Swing on a slow one.

## 7. Balance

**The aim:** a kept start is about as strong as a starter build in the first level. It opens a build; it does not win the first level.

- **The dummy test** (`test_starter_balance.gd` for the four builds today) gets a sister for powers: each power on a staff of worth 0.55 with its default cards must land within the starters' own spread (15% of the median, 25% for close fighters).
- **The ranks:** the starters are measured as they are on a new save, without the cards Armory ranks add. A fully ranked build is then a little ahead of a kept start, which pays for the ranks (question 3).
- **One knob a power:** its `home_worth`, 0.55 unless set lower. A power that measures too strong at home gets a weaker body at home, and stays exciting in a run.
- **The worst kit:** a search tries every legal three-card kit on each power (33 common and 52 uncommon cards today) on the dummy and lists the best ten, for a person to read. It is a tool, not a test on each PR.
- **What a dummy can't see** (Step In, Stand-In, Grudge) is checked with bots in a first-level fight: time to clear and health lost beside the starters'.
- **A power's strength late in a run** needs no cap from this plan beyond its hard limit: strong builds are the point (DESIGN.md, "Growing power fantasy").

**Old saves.** A kept staff is stored as ids and its rolled qualities, never as final numbers. So:

| Later change | The kept staff |
| --- | --- |
| A power, card or staff is tuned | Has the new numbers at the next start |
| One is renamed | Follows by the save's rename list (`SaveMeta.RENAMED`) |
| A power is removed | Is turned into a named other of the same theme, and the hub says so once |
| A card is removed or made rarer | Loses that card; with no carrier left it gets the power's default one |

## 8. How it fits the engine

| Part | What it needs |
| --- | --- |
| **Content** | One folder a power, `content/powers/<id>/`: its `.tres`, icon, `assets.json`, test. Found by the registry. The base class is in `core/`. |
| **On the staff** | `ItemStack.power`, one id, listed as saved state beside `sigils`, going the same way: item, inventory, `Caster`. |
| **State and snapshots** | A power's counts (swings, charge, wait) are ordinary state on the caster. Snapshots, hashes and the determinism tests cover them by themselves. No clocks or dice of their own. |
| **A run carried on** | The loadout gets a section of its own (tag 11). Older saved runs still load; they have none. |
| **Replays and online** | The replay's format number goes up by one. The run's start already carries what the save gives it (`RunMeta`); each seat's picked kept staff joins it, checked strictly, so every machine starts the same. Its size limit (4096 bytes) is far off: a kept staff is some tens of bytes. |
| **Hub requests** | Picking, taking home, giving up, joining: new commands at the end of `InputFrame.COMMAND_NAMES`. |
| **The save** | A new part of a slot's save, `[staffs]`: for each seat its places, the staffs in them and those waiting. Today's save holds only sets of ids and ranks, so this is its first list of records. Only the save keeper writes. |
| **Native kernels** | None changes. Powers are casts, grafts and events; shots, bodies and motes run as now. |
| **Drawing** | The gem, glow and motes are view only, drawn over the staff's art, so no new staff sheets. |

## 9. Build order

Each number or letter is one PR, but for 7a, which is several. Those with a letter can be built side by side.

| Step | What | Playable after it |
| --- | --- | --- |
| 1 | The power's base class, `ItemStack.power`, the caster's hooks, **Third Swing**, and its card and gem | A staff with a power, from the hub's cheat code |
| 2 | Finding: mini boss, boss, staff doors, the first chest | **The first playable: a run where you find one** |
| 3a, 3b, 3c | Afterimage and Step In; Homecoming and Rune Line; the balance test and kit search | Five powers |
| 4 | The save's `[staffs]`, the run's start and the loadout, with their tests, nothing shown | |
| 5 | Take one home | |
| 6 | The rack: pick a start, buy places, the Runekeeper's line | **The whole loop** |
| 7a, 7b | The other seven powers (a PR for each one or two); the codex page | |
| 8 | Joining, at the Wright's | |
| 9 | Guests' own saves online, if the owner wants it | |
| 10 | Elites that carry a power | |

Step 4 needs only step 1, so it can go beside 2 and 3. After step 2 the owner should play: if powers are not fun in a run, nothing after it is worth building.

## Lines of DESIGN.md that would change

Not edited here; each waits for the owner's yes.

| Line | Today | Proposed |
| --- | --- | --- |
| The spell rules, "The hub is where builds are tried" | "a run starts with a starter build each player picks at the hub's Armory" | "a run starts with a starter build, or a staff kept from an earlier run, that each player picks at the hub" |
| The build elements, the staffs' row | Staffs differ in their numbers | Add: "Some staffs also have one power, a thing no card does, that makes a build possible" |
| "Growing power fantasy" | "Across runs, meta progression adds small permanent boosts" | Add: "and kept staffs, which open other builds and start no stronger than a starter build" |
| "Meaningful choices" | Meta progression adds three choices | Add: which staff to take home, and which to give up |
| "Discovery" | Blueprints, folk, codex pages | Add: powers |

"Weak at the start, overpowered by the end" holds, by the 0.55 rule. If guests may keep staffs in their own save (question 5), the owner's answer in [meta-progression.md](meta-progression.md) that only the host's save progresses changes too.

## Mockups

Drawn in the game with its own art, palette and font by a throwaway script; the power icons, the gem and the rack are stand-ins. On the branch `shots/claude/kept-staffs-plan`:

1. `kept_1_hub.png`: the rack by the Armory, three staffs kept, one hole empty, one locked, and a kept staff's card
2. `kept_2_take_home.png`: take one home, with the places full
3. `kept_3_found.png`: a staff with a power in a boss's or mini boss's pick, and standing in the room
4. `kept_4_join.png`: joining two staffs at the Wright's

## Open questions for the owner

1. **How many cards go home?** Recommended: up to three, common or uncommon, level 1. Two makes the power matter more; four begins to be a finished build.
2. **How many places?** Recommended: three each, two more for Runedust.
3. **A kept start's strength?** Recommended: the same as a starter build. The other way is a little stronger, as a reward, which makes the four builds pointless sooner. A build with bought Armory ranks would be a little ahead of both.
4. **Do the four starter builds stay?** Recommended: yes, as the starts everyone has, with their ranks.
5. **Online guests:** recommended: at first only the host's save, as today; then, as a step of its own, a guest's staff goes to the guest's own save, since "take it home" means little if it stays at a friend's.
6. **Must a player hold the staff at the run's end, or is having found it enough?** Recommended: hold it (in a hand or the bag). Carrying it is part of the choice.
7. **May a run that is given up bring a staff home?** Recommended: only after the first mini boss.
8. **Joining's price:** recommended: both staffs and 30 Runedust, no undo.
9. **The first five powers:** Third Swing, Step In, Homecoming, Rune Line, Afterimage. Any to swap?
