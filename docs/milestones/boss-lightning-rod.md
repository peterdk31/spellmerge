# The Lightning Rod: a boss on the castle's roof

**Asked for by the owner, 2026-12-24:** "Any lightning themed boss or mini boss?" The owner then chose "A full boss" and "On the castle's roof", with sketches first.

**Status: the look is picked, and the first playable fight may start.** The owner, 2026-12-24:

- On the first pictures: "Change the look. It needs to be much much better looking". The fight's ideas stood.
- Of three new directions, the owner chose **C, the weathercock**.
- It must be beaten to reach the wizard, and a wall runs all round the roof.

Every number is a guess to start from, unless it says "measured".

The pictures are on the branch `shots/claude/lightning-rod` (not for merging):

| Pictures | Show |
| --- | --- |
| `look3/c_cockerel_calm.png`, `_charged`, `_dazed`, each with a `_3x` | **the look that was picked** |
| `look3/1_in_the_row.png`, `2_in_the_row_black.png` | it beside every other boss, in colour and in black |
| `look3/the_roof.png` | the roof's mood. In play it is flatter, with the sky a band at the top |
| `02_roof.png` to `07_intro.png` | the fight's ideas, **with the first, rejected look** |

## Who it is

**A copper staff with a weathercock on it, which the wizard stuck on the roof. Every storm struck it for years.**

> *It crowed at every flash until the wizard threw it out. The storm followed it down.*

- **The twist:** the storm came looking for it. Nobody else ever came looking for a thrown-out staff.
- **Why it is back on the roof:** the storm did not fit indoors.
- **How it talks:** it shouts, and it crows. Years of thunder have left it half deaf, and it hears you wrong.
- **What it wants:** to be the tallest thing around. It notices height first.

Its intro, three lines:

1. "What? Speak up! I had thunder in this ear."
2. "You came up by the stairs? Nobody comes up by the stairs."
3. "Stand back a bit. It always says hello to me first."

**Its line of lore** (the one at the top, not the intro) is 83 characters. Bosses' lines may have 90, by a change of its own (`claude/plain-texts`).

## How it looks

*It is a wizard's staff with a weathercock for a head: a long, whole, twisted shaft, about half of its whole length, and the proud copper cockerel on top.* In black it must still read as a staff that a wizard could hold (the owner, 2026-12-24). The bar it must pass is `docs/BOSS-DESIGN.md`.

About 165 units tall when it is calm, more than `docs/BOSS-DESIGN.md` allows, since the roof is its own room. A player is about 30, the Old Broom about 100. Its head must stay clear of the boss bar.

| Part | What it does | What it tells you |
| --- | --- | --- |
| **The whole bird** | swings round its shaft like a weathercock | **who it is after.** It turns to that player before each attack, and the turn is the wind-up |
| **Three great tail feathers** | lie low, and rise one by one | **its charge, 0 to 3.** You can count them in black, without seeing the colour |
| **Beak, brows, eyes** | the beak opens wide and its throat lights up | the crow: it calls the storm |
| **Comb of spikes** | small arcs jump between the points, always | where the lightning lands |
| **Wing** | folded; thrown open when it crows or claps | the Thunderclap is coming |
| **Twisted copper shaft, a leather grip, an iron point** | stays whole and nearly straight, and leans | it is a staff |
| **Iron clamps and a snapped earth wire** | the wire drags behind it | it was torn off the roof, and its charge has no way to the ground |

- **Dazed:** the tail droops, the head hangs, and the bird spins loosely round its shaft.
- **Colours:** the palette and at most three shades a material (docs/STYLE.md). The pictures used seven for the copper. The real art is drawn inside the rule first; if it clearly loses by it, both are put side by side and the owner decides.

## Where it stands

| Order in the castle | |
| --- | --- |
| 1 | The front door: the pair ([boss-duo.md](boss-duo.md)) |
| 2 | Fight rooms, with the Snuffer halfway. You may walk past it |
| 3 | **The stairs up, and the roof: the Lightning Rod** |
| 4 | Down again to the rest room, the Broom Cupboard |
| 5 | The wizard's room: the Favourite |

- **After the last fight room, before the rest room.** So you never meet two big bosses without a rest between them.
- **It must be beaten** (the owner, 2026-12-24). The wizard's door then opens when the pair and the Rod are both down. With this plan's yes, [wizards-castle.md](wizards-castle.md) is changed to say so: its last gate, its order and its step CS8.
- **The thrown-out ones each came back their own way:** the pair by the door, the Snuffer by a window, the Rod by the roof.
- **What the place gives:** the castle's halls are dark and closed. The roof is the one time you stand outside, just before the end.
- **A skylight** in the roof shows a warm room below, and the shadow of a hat. The wizard does not look up.

## The one idea: lightning takes the easiest way down

The Rod plants **small copper rods** round the roof. Every 14 s or so it stops, stands straight and **calls the storm**.

| When it calls, inside the big ring | What happens |
| --- | --- |
| **Every small rod stands** | the strike hits the Rod. One more tail feather rises, and its attacks get wilder |
| **One lies fallen** | the strike takes the fallen one, and the power goes into the floor. **All feathers drop, and the Rod is dazed for 2.2 s (3 until 2026-12-29): hit it now** |

**The call, step by step** (2.2 s in all):

1. It plants its foot, throws its head back and **crows**: beak wide, throat lit, and heard. It cannot move. A thin wide ring shows how far it reaches for a small rod, about 100 units.
2. A cloud's shadow gathers on the floor **where the strike will land:** under the Rod, or on the fallen rod. Knock one over in time and the shadow moves there.
3. A small ring round that spot, about 65 units, is what hurts. It locks 0.6 s before the strike. A rod knocked over after that counts for the next one, if it is still down.
4. The strike. It never costs the Rod health, though the card used hurts whoever casts it today.

**When all three feathers are up,** the next thing it does is let everything go in one burst. It is warned for 1.5 s. Then the feathers drop, and it is tired for 1.2 s. So a group that never touches a small rod still gets its chances, only smaller ones.

### Knocking a small rod over

Any one of these does it:

| How | For whom |
| --- | --- |
| **Three hits,** however small | fast and weak spells, pets, pools |
| **One heavy hit** (20 or more damage), or a big shove, as `heavy` gives. The small push of an ordinary bolt is a plain hit | slow and big spells, melee |
| **Walk against it** for 0.8 s | everybody, with no spell at all |
| **The Rod's own shots and strikes** | whoever leads them there |

- **A fallen rod gets up again after 10 s,** rocking for the last 2 s. Calls come every 14 s, so you cannot knock them all over once and be done: each call must be answered.
- **With two fallen, the strike takes the one nearest the Rod.** That one is burnt, and a new one is planted after 6 s, with its place shown first. The other stays as it is.
- At least two rods always stand or lie within reach of the ring when it calls. If not, it plants first.
- **A fallen rod also ends its fences.** So there are two reasons to push one.

### Fences

Lightning jumps between two small rods and stays there.

- **Warned for 1.0 s** by a lane with dotted edges, then live for 1.6 s. Touching it costs about 8 health and pushes you back.
- **There is always a way through.** Before a fence is even warned, the game walks over the roof on its grid, as if the fence stood there. If any piece of floor is cut off, or a gap is narrower than 48 units, that fence is dropped. Fences never close a ring round anybody.
- The check counts every fence that is live or warned, and a fence never moves once it is warned.
- Two rods joined by a fence stand at most 240 units apart, the length of a beam. The fence passes through bodies, so nobody can stand in it to shield the others.
- That check is the same on every machine, and it is spread over several ticks.

## The fight

About 110 s for two players. One attack at a time, besides the fences.

| Phase | Health | What is new |
| --- | --- | --- |
| **1. A Little Weather** | 100 to 65% | four small rods, one fence at a time, the first calls |
| **2. It Followed Me** | 65 to 30% | five rods, fences in pairs, ball lightning, water starts to matter |
| **3. Struck** | 30 to 0% | a strike it did not ask for hits it as the phase begins: it starts with two feathers up. New fences come one after another round the roof, and strikes come down on the floor. A daze lasts 3.5 s |

Between phases it cannot be hurt for a moment, and the roof is cleared of its shots and fences.

### The attacks

Each spell is made of cards that exist, and the staff compiler took every list with no card wasted. In a list, `·` stands before what a trigger casts.

| Attack | Cards | Warning | How to dodge | Phase |
| --- | --- | --- | --- | --- |
| **Fork** | `on_expire fence plus_three slow faster lightning bolt · plus_two bolt` (until 2026-12-29 `plus_two` and no `faster`: three bolts, half as slow again) | the bird turns to you, 0.6 s | stay close or far, not where the bolts split | 1 |
| **Thunderclap,** when you stay close | `bigger heavy lightning pulse` | a ring, 0.7 s | step out. It shoves small rods over too | 1 |
| **The call** | `bigger bigger lightning thunderbolt` | above, 2.2 s | leave the small ring | 1 |
| **Ball lightning** | `timer slow bigger bigger lightning bolt · lightning pulse` | the bird turns to you, 0.8 s, then a ring where the ball stops | walk away from it, or lead it to a small rod | 2 |
| **Let it all go** | `nova slow curl lightning bolt`, three times | a glow and a ring, 1.5 s | the bolts bend one way: walk with them | any, at three feathers |
| **Footsteps** | `skyfall lightning thunderbolt`, one after another | a ring each, 1.0 s | keep walking. Each in turn goes for a different player. Alone, all come for you | 3 |
| **Fences** | `pierce lightning beam` | a lane, 1.0 s | above | 1 |

**As built, 2026-12-28:** from phase 2 on it also leaves a feather standing in the roof ([below](#the-feather-in-the-roof)).

What each feather adds:

| Feathers up | |
| --- | --- |
| 0 | the attacks as they are |
| 1 | Fork and Ball lightning are warned 10% shorter, never under 0.5 s. Strikes, rings and fences never are |
| 2 | Fork throws two more, Ball lightning comes in twos |
| 3 | "Let it all go" comes next |

### The feather in the roof

As built, 2026-12-28. The owner wanted one more boss to have the wizard's trick, a pattern that goes on while its boss makes the next attacks. This is the Rod's own way to it: a weathervane, with the charge the storm gave it.

**What it does, in phases 2 and 3:**

1. It goes to the middle of the roof. A cross grows on the slates, with an arrow each way the sparks will leave. A charged feather leaves its tail, flies over and lands on its quill (1.1 s).
2. The feather stands for 7 s and casts four slow arms of sparks. It turns with them like a vane in a wind that shifts: a slow swing, about 50 degrees to either side.
3. The Rod attacks on meanwhile.
4. It falls over and goes out. (The tail has grown a new one by then: it shows the charges.)

**How it looks:** a third larger than in the tail, before its sparks and with a shadow of its own, its rim lit and light running up it; it bends with the turn and shivers at each cast. The cross is its own and not a `StandMarks` light: those spin by themselves, and its arrows must point where the sparks go.

**Its cost and its end:**

- In phase 2 it takes one charge. That phase begins with one, so it is seen at once. In the last phase it comes first too, takes none and is rare after that, so that "Let it all go" is not starved of its three charges.
- **The two small rods nearest it take its lightning as they fall** (130 px). So players can end it early the same way they answer the call. It shows who did it: a thick bolt out of the feather into that rod, the feather goes dark, stands a moment as a burnt one and falls that way. None is planted while one of the two lies there.
- What its sparks hit is never the Rod nor a small rod (`StaffBase.spares_own`; the static they leave on a player may still jump to the Rod): else it would fell the rods and end itself in four seconds.

**What steps back for it:**

- While it stands the small rods wake no new fence: the storm goes down through the feather. With four players a fence stands or is warned of for 12% of phase 2 (23% before) and 19% of the last (32%); with two 12% (31%) and 24% (33%).
- The Rod plants instead of a second ball or Fork; "Let it all go" still comes (33 of 52 fights; 20 of 52 before).
- In phases 2 and 3 ball lightning comes every 14 s (it was 10), the Fork and the Thunderclap less often, and the call's strike hurts a fifth less.
- After planting, the Rod waited a breath before its next attack (1.2 s, in phase 3 2 s; 0.2 s since 2026-12-29).

**Thought of and left out:** the small rods casting the pattern (too like the fences), and a bare spark left on the slates (the wizard's light in yellow).

**Where it is:** two staffs of `lightning_rod.tres` that cast together, `AttackPlan.plants`, `stays` and `charge_costs`, `StaffPlant.veers`, `SkyCall.drains`, and the look in `gameplay/actor/shed_feather.gd`.

**Measured:** whole fights of computer players on the trial run, before and after, the same seeds (`tests/screenshots/shot_boss_fight.gd`, `--grown=4 --scale=4`). Health a player lost to the Rod a minute, the small rods' fences not counted:

| Players | The whole fight | The last phase | Its length |
| --- | --- | --- | --- |
| 1, walks into everything (8 fights) | 58, now 55 | 60, now 54 | 77 s, now 77 s |
| 2, the same (8) | 123, now 112 | 131, now 115 | 74 s, now 76 s |
| 4, the same (24) | 95, now 95 | 89, now 99 | 61 s, now 63 s |
| 1, dodges (4) | 25, now 28 | 35, now 37 | 110 s, now 110 s |
| 2, dodges (4) | 58, now 44 | 59, now 50 | 85 s, now 83 s |
| 4, dodges (4) | 41, now 33 | 53, now 41 | 78 s, now 77 s |

One fight differs a lot from the next, so with four who walk into everything 24 were played: the last phase's 89 and 99 are each good to about 9 and 6. (Eight had hidden that the feather first made it 123: its sparks then hurt twice as much, and the Rod struck again at once after planting.) The feather comes once or twice in phase 2 and mostly once in the last. **Never shut in:** from every place of the roof there is a walk at a wizard's pace through all its sparks and the fences that still burn, without a hit (`test_every_place_has_a_way_through_its_arms`).

**On the web** ("4p roof web", three runs in turn, the middle one): 18.4 ms a frame and 6.8 a tick before, 18.2 and 6.6 now, 112 draws and now 117; limits 29.0, 7.7 and 133. In that row four wizards knock the small rods over at once, so no feather comes; with the rods left out of it (a build only for this) it stands for ten of its thirteen seconds: 18.2 ms, 6.5 and 120. The row had measured the Rod's first phase, and the Favourite's row his, since the benchmark found neither boss; it finds every boss now, and ends as failed if it finds none.

### Harder, and from afar too

The owner, 2026-12-29: late bosses are "simply not very difficult. And their attacks are very slow and has too much of a delay between attacks", "for a ranged character they are too easy", "bosses should hit harder"; chosen: "Clearly harder". One who stood far off had nothing to dodge for 69 % of this fight, and it was over in 30 s. Now:

- **The squall:** hail from one side of the roof, rows of large pale-gold stones in straight lines with room to stand between, shifting as it blows. It is there all through the fight, under everything else: from the west in phase 1, from the east and denser later. It is weather, not the Rod's lightning (`StaffBase.rains`): no feather stands for it, no fallen rod ends it, the fences go on under it, and it spares the Rod and its rods. No element: water would soak the slates, which carry the Rod's own lightning to everybody on them, and a bolt of storm is drawn as a thin streak, not as heavy as it hits (`throws_orbs`: a stone is drawn as large as it is).
- **The Fork's** fence is four faster bolts and not three, still joined by lightning, each bursting into three more. Pass round its end or let it by.
- **Crackle** (new, all phases): a stream of ten straight sparks, one every 0.2 s for 1.8 s, warned of for 0.7 s. It is dragged after you like a hose, 10 degrees a second (`AttackPlan.drags`), so keep walking one way. Standing still costs about all your health (89 to 107 of 100), a walk round it at 120 px next to nothing, at 70 px up to 27 (there you cross the stream close to the hand), and a walk away nothing, but straight down the stream's own line, which costs about a third of standing still. (Until 2026-12-29 each three sparks were aimed at where you were by then and bent after you: a walk round it cost as much as standing still, 105.)
- **Rolling Thunder** (new, all phases, and the first thing it does; the owner, 2026-12-29: "The lightning rod should cast parallel lightning bolts with on timer, thunderbolt as an attack"): a row of bolts side by side comes at you, 86 px apart, and every 0.65 s a thunderbolt comes down where each bolt is, up to five times on its way over the roof. A ring lies on the slates at each place, for 1.2 s before (the first ones for the 0.65 s there are) (`StrikeRings`, which knew only strikes at a shot's end). Stand between two bolts, or cross where no ring lies. Four bolts in phase 1; six later, and a second row 1.8 s after the first, aimed at where you went. The strikes fell none of its own rods (`spares_own`). Cards: `timer, five broadside, plus_three, bigger, slow, two faster, lightning bolt · thunderbolt` (later `plus_two` too).
- **St Elmo's Fire** (new, phase 1): while it calls the storm, which was 2 s of waiting, rings of quick small sparks leave it. (Not later: the feather needs that hand, and lost two of its four arms to it.)
- **It hardly pauses:** 0.4 s between two attacks (1.9 before), half a second after its burst.
- **It leads its aim,** a third of the way in phase 1 and most of it in phase 3 (`AIProfile.lead`).
- **Health 1950** (800 before), and a daze lasts 2.2 s (3), since every daze is a rest for you too: still long enough for a full round of any staff, at double damage.
- **What hit for 32 was not the Fork** but a chimney: brick struck by lightning held a charge, and the next shot at it, the player's own, threw it at whoever stood near. Brick holds no charge now (`roof_chimney.tres`, `resist_lightning`).
- **As felt** (after damage by place): a spark 9 of 100, a hailstone 12, a Fork's bolt some 13 and two of them 26, the feather's sparks 9, a bolt of Rolling Thunder 12 and its strike 35. Nothing limits what one cast may cost (the owner, 2026-12-29: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay").

**Measured** (`tests/bots/far_fights.gd`: computer players who keep their distance and dodge, two strong staffs, seeds 1 to 4, and 1 and 2 with no dash; "quiet" is the share of the time with nothing to dodge near, a bar is 100 health):

| | Fight | Quiet, by phase | Longest quiet | Between attacks | Bars lost, by phase |
| --- | --- | --- | --- | --- | --- |
| 1 player, before | 30 s | 69 % (88 / 56 / 61) | | 1.9 s | 1.1, most of it by chimneys |
| 1 player | 63 s | 41 % (45 / 40 / 38) | 6.5 s | 0.4 s | 1.2 (0.8 / 0.3 / 0.1) |
| 1 player, no dash | 63 s | 38 % (39 / 39 / 34) | 5.5 s | 0.4 s | 2.5 |
| 4 players, before | 27 s | 61 % | | | 0.4 each |
| 4 players | 59 s | 42 % (49 / 38 / 41) | 5.7 s | 0.4 s | 0.7 each |

About a third of the quiet left are the players' own dazes and the changes of phase.

### Water

Rain fills the roof's gutters and a few low places. They are always in the same spots, and always shown.

- Lightning that touches water runs through all of it: 4 damage every half second, for 0.8 s. A soaked player who is hit by lightning also sets off Current, 5 damage to those close by. Then the water is spent for 1.5 s. These are the game's own rules, unchanged.
- **New:** elsewhere a puddle dries after 12 s. Here the rain keeps these full.
- **It is the same for the Rod,** when a player's lightning lights the water it stands in: it is hurt and **loses one feather**, at most one in 8 s. Its own lightning and the sky's take no feather.
- **If a strike is to land on water, all the water joined to it is marked** for as long as the ring. So you see that you must leave the whole puddle, not only the ring.

## Is it fair?

| | |
| --- | --- |
| **Strikes** | the place is always shown first: 2.2 s for the call, 1.0 s for Footsteps, at any charge |
| **The edge** | a wall runs round the whole roof, and nobody can fall (the owner, 2026-12-24) |
| **Every build** | walking knocks a rod over, so no spell is needed |
| **Alone** | one fallen rod is enough. Fork, clap and fences leave time to walk to one between two calls |
| **Two to four** | 70% more health for each extra player, as for the castle's other bosses, one more small rod from three on. Someone pushes, someone hits, someone lights the water, and nobody has to. One player can do all of it |
| **Far apart** | its turning and Footsteps go round the players, so not all of it lands on one |
| **Off the screen** | an attack only starts at a player in view |

**If your own spells are lightning:**

- They hurt the Rod like any other spell. **They never charge it.** Only the sky does. So you are never punished for your build.
- They knock small rods over like any other hit.
- You can light the water yourself, and take a feather from it when it stands there. That is your bonus here.

## What moves, and its own effects

| Picture | What moves in the game |
| --- | --- |
| **02 the roof** | rain falls slanting and leaves small rings. Clouds pass over the far lights. The bird turns with the wind, overshoots and settles; the torn wire drags |
| **03 fences** | first dots run along the lane, then a thin thread, then the full arc, which shivers and hums. The slates under it glint. It dies from the middle out |
| **04 the strike** | the shadow gathers, it throws its head back and crows. Then it is lit white, squashes, and shakes. A feather rises with a clink. Slates jump in a ring and settle |
| **05 fallen** | the small rod tips, bounces and lies. Its wire glows, and the power runs off through the floor. The Rod's feathers drop, its head hangs, its eyes go round, and the bird spins loosely round its shaft |
| **06 wild** | the feathers buzz, the brows jump, small arcs leap from the comb to the tail. The rain near it lights up |
| **07 the intro** | a still, dark weathercock against the sky; then it turns its head, and two eyes open |

| Effect of its own | What it is |
| --- | --- |
| **Copper that glows** | from the comb down, a step for each charge, eased |
| **St Elmo's fire** | small forked flames at the comb, the feathers' ends and each small rod. They grow in the last second before a strike |
| **Rain that lights up** | drops flash pale for a moment with each strike |
| **Sparks on wet slates** | short, thin arcs that run out along the rows of slates |
| **Loose slates** | thunder lifts them in a ring. A few slide down and off the edge |

**How it ends.** One last strike hits it. It hums one long note, and goes quiet. The rain stops and the first stars come out. One small cloud comes down, settles over it, and rains only on it.

### Flashes

- The sky **brightens and fades** over a quarter of a second. It never blinks, and never more than twice a second.
- With the **"Flashes" setting off**, the sky does not brighten at all. The strike glows at its own place, slowly.
- A flash is **never the warning.** The rings, the cloud's shadow, the crow and the feathers are, and they are there in both settings.
- Today the setting covers only a few flashes (loot, wind and the hub's dark). The sky must be made to listen to it.

## What it costs to draw

| Piece | How it stays cheap |
| --- | --- |
| **Rain** | one batch of 320 drops, drawn in one go. The graphics card moves them, and the processor does nothing per drop |
| **Rain that lights up** | one number, sent when a strike lands |
| **Wet slates** | painted into the floor picture |
| **A strike's light** | the room's own brightness, one number. No light of its own for each small rod |
| **Fences, bolts, water** | the game's own batches, already drawn |

**Rain, measured:** the roof with four players and the Rod, in turns with and without rain, 72 frames each. This was the web's way of drawing, on a 4-core machine with no graphics card.

| | Without rain | With rain |
| --- | --- | --- |
| a whole frame, middle value | 34.8 ms | 34.5 ms |
| draw calls | 46 | 47 |

So the rain costs less than this test can see. **Not measured:** a real web build, a real graphics card, the whole fight, and the check for a way through.

## What the game lacks for it

| Piece | Size |
| --- | --- |
| **A charge on an enemy:** a count that changes its staffs and its look | small |
| **A strike that picks its place:** the Rod or a fallen rod, with the shadow moving | medium |
| **A beam from one small rod to the next,** ending there, and passing through bodies | medium |
| **The check for a way through** the fences. Nothing like it exists | medium, the hardest to get right |
| **Small rods:** standing, tipping, fallen, burnt. Mostly the game's props as they are, plus leaning on one | small |
| **Water that the rain keeps full,** and a feather lost in it | small |
| **A sky that brightens,** and hears "Flashes" | small |
| **The rain,** as a batch | small |
| **The roof:** room, floor, chimneys, wall | medium, art |

No change to the native module is planned.

## How it is measured

| What | Aim |
| --- | --- |
| **Health** | 400 to start, before the castle's growth (2.48 for two) and 70% for the second player. That is about 1,690, so 110 s if two players do 15 damage a second together, the sum in [mini-bosses.md](mini-bosses.md) |
| **Bots,** one to four of them, several seeds each | how long, how many downs, what hit them, how many strikes went into the floor |
| **Bots that never touch a small rod** | they can still win, but slower |
| **Knocking over** | a test with every carrier, and one with only walking |
| **Fences** | thousands of random rod places: every piece of floor still joined, no gap under 48 units |
| **Two machines, and a snapshot** | the same fight on both, as for every enemy |
| **Drawing** | the last phase with four players, on the web's way of drawing |

Then you play it, alone and with others.

## The steps

| Step | What | Needs |
| --- | --- | --- |
| **LR0** | Its body in parts, and strips of it: calm, one attack, the strike | the look, picked |
| **LR1** | **A first playable** from the developer menu's trial runs, in a roof room of its own: the call, small rods, fences with their check, Fork and Thunderclap, all three phases in simple form | **yes** (the owner, 2026-12-24) |
| **LR2** | The whole fight: ball lightning, footsteps, water, feathers. Bots | your yes to LR1 |
| **LR3** | Art, animation, effects, sound, intro and ending | LR2 |
| **LR4** | Its place in the castle | the castle's CS8 |

**LR1 as built** (2026-12-24):

- **Health is 260** on the roof, and 90% more for each extra player. Dodging bots take about 57 s alone (they lose two fights of three), 111 s as two and 58 s as four; their spells make each of them anything from half to twice that. The roof trial has none of the castle's growth. It is sized again when the Rod joins the castle.
- **It stays level with its players, or below them** (`AIProfile.most_below` 15), and stands off 48 px from the one it is after. It calls from about y 351 of the roof: the picture stops at the room's edge, and a call made 16 px farther north had its eyes under the boss bar.
- **The call is warned of for 2.15 s:** the staff's 2.0, the longest a staff may wind up, and the card's own 0.15.
- **A fallen rod takes the strike within 200 px,** not about 100: the farthest rod stands about 130 px from where it calls, and it may stop up to 64 px beside that place when a pool lies there.
- **A fence does not push.** It only hurts.
- **There are four small rods.** A fifth from phase 2 is left for LR2.
- **The strike costs about a third of a life.** Dazed by a strike on a fallen rod, it takes double damage.
- **The rain is 700 drops, and the wet slates are a shader** over the whole view, not a part of the floor's picture. The table under "What it costs to draw" is the plan's. Measured as built, with four players and the web's way of drawing, on a 4-core machine with no graphics card: 27.1 ms a frame without the storm and 32.4 ms with it (middle values), one draw call more. On the web build (`tools/web_budget.py`, row `4p roof web`, its last phase, three runs and more each, in turn) the storm's cost to the processor is too small to tell: 29 to 38 ms at the 95th percentile with it, 32 to 38 without. That tool leaves the pixels out, and a real graphics card is not measured.

**LR2 as built, so far** (2026-12-25):

- **The change of phase:** it throws off a daze (two whirls round its shaft), crows, and the clouds tear open: patches of moonlight cross the slates and the rain drives harder. Its crow into the second phase is seen: three rings go out over the roof, lift the slates they pass and press the rain aside, and the small rods hum and light, one after the other (`StormRings`, the cue's `storm_ring` part). From then on the storm is another one: the sky and the roof turn verdigris, more so in the last phase, and far lightning comes more often. Into the second phase a far lightning answers it. Into the last one the storm strikes it, unasked: it stands black for a moment, and two feathers rise as the strike lands. That strike hurts nobody.
- **Its feathers' charges are there from the phase's first moment** in the game's own count; only what you see waits for the strike. It stands protected and does nothing meanwhile.
- **More light:** some moonlight at all times, and each far lightning grazes the slates. With "Flashes" off there is no far lightning.
- **Two skylights** in the slates: a warm room below lights the slates round them, and now and then a hat goes by under the glass. They are flat: you walk over them.
- **Fork** has the Fence card: `on_expire fence plus_three slow faster lightning bolt · plus_two bolt`. Lightning runs between its bolts once they are 40 px apart, some 80 to 150 px out, so close to the bird there is no net yet.
- **Ball lightning,** from the second phase on, about every 10 s: a slow ball that hunts the nearest player, zaps what comes near and bursts in a ring where it runs out (`on_expire homing slow zap bigger bigger bigger lightning bolt · bigger lightning pulse`). A small rod in its way puts it out. It is drawn as a ball as large as it hits (`OrbLooks`): a white core, a halo that breathes, a jagged rim where it hurts, a tail, its light on the slates; in its last 1.6 seconds it swells and flickers faster. It has no Growth card: with it the ball hit three times as wide at the end as at the start.
- **In the last phase three balls come,** side by side and joined by lightning: a wall that flies straight at you and does not hunt (`on_expire fence plus_two broadside slow bigger bigger lightning bolt · bigger lightning pulse`), in place of the plan's two. With Homing the three drew together into one.
- **Its intro:** the three lines above, in the Arc green. The portrait is the bird from close by, made of its own parts: a still black weathercock, two eyes that open, then the crow with the lightning in its throat.
- **Its music** (`audio/music/boss_lightning_rod/`): D minor, a layer a phase. The tune is a cock's crow (two short notes, a long high one, a fall) over a gallop of low strings; the bass climbs a half step a bar as the storm counts, and the tune comes back at full weight as it strikes. Phase 2 adds the rain (racing violas, hide drums), the last phase the storm (low brass, men's voices, great drums).
- **Its sounds:** a strike of the storm is a crack, a blow and the whole shaft ringing (`sky_strike`, over the card's own crack); a sound for each wind-up (`rod_gathers`, `rod_claps`, `rod_unleashes`), its fall (`rod_falls`), the dark of its intro and the small rods' sparks. The roof has rain and far thunder of its own (`roof_ambience.tres`).

## Answered by the owner, 2026-12-24

| Question | Answer |
| --- | --- |
| Which look? | C, the weathercock |
| Must it be beaten? | yes |
| The roof's edge? | a wall all round |

No question is open.

## What was checked, and what the pictures staged

- **Every card list** here was compiled by the game's staff compiler: all cards exist and none is wasted. Fork, the call, Ball lightning and the wide burst were also cast in the pictures. How they play is not tested.
- **The rain's cost** is measured, as above. Everything else is a guess.
- **One renderer only:** OpenGL, which the web uses. The other one was not tried.

The first pictures (`01` to `07`) were drawn by the running game at 1280x720, from a throwaway copy. A script placed the bodies and told them when to cast. The pictures in `look3/` were drawn by scripts alone, not by the game (their sources are in `look3/source/`).

| Real, the game's own | Drawn or placed by the script |
| --- | --- |
| the players and the other bosses, the bolts, the big strike, the water, the dazed look, the boss bar, the light, the intro's frame | the Rod's art, the roof, the fences and their lane, the rings of the call and of Footsteps, St Elmo's fire, the sparks on the slates, the rain |

- The Cane in picture 01 is a rough stand-in, drawn after its own plan's sketch.
- The small rods stand still, and nobody knocked one over: the fallen one was laid there.
- In picture 04 the Rod is drawn in front of the strike. In the game today a strike is drawn over everything.
