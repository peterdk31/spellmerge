# A mini boss for every place

**Status: the owner said yes to the three new ones on 2026-12-24. The Spade, the Fishing Rod and the Rake are built (the Fishing Rod and the Rake are the halfway fights of the Lost Shore and the castle gardens in the chamber runs, and each has a trial run).** What was decided, and the one open question, are at the end.

> "In the chamber run, there should be a mini boss when halfway through each biome. So I think we are missing some bosses" (the owner, 2026-12-24)

| Place | Mini boss | Its one idea | Boss |
| --- | --- | --- | --- |
| Vaults | the Bound Three (built) | three heads take turns | the Old Broom |
| **Graveyard** | **the Spade** | **every grave it digs is its door, and your cover** | the Last Mourner |
| **Beach and jungle** | **the Fishing Rod** | **its hook takes the first thing in the way** | the Castaway |
| **Gardens** | **the Rake** | **you must step on it** | the Shears |
| Castle | the Snuffer | every candle is a leash | the Favourite |

The pictures are on the branch `shots/claude/mini-bosses` (not for merging). What they fake is in "What the pictures staged".

| Picture | Shows |
| --- | --- |
| `01_spade_beside.png` | the Spade, two players, the Last Mourner |
| `02_spade_throws.png` | its main attack: a heap stops part of the fan, and the lobs go over |
| `03_spade_comes_up.png` | it comes up out of a grave |
| `04_rod_beside.png` | the Fishing Rod, two players, the Castaway |
| `05_rod_pulls.png` | its main attack, as the tide comes in |
| `06_rod_snagged.png` | your opening: the hook is stuck in driftwood |
| `07_rake_beside.png` | the Rake, two players, the Shears |
| `08_rake_combs.png` | its main attack: rows of shots, set alight by a fire bed |
| `09_rake_lying.png` | the Rake lying in wait |

## What a mini boss is

**Halfway** means the middle row of a level. In the chamber run a level is 11 rows with the boss in the last, so it is about the fifth or sixth. That room does not exist yet: the branch `claude/chamber-mini-boss` builds it. Today a mini boss is met only in a hidden lair.

**A short, sharp test of one thing.** One idea, two or three attacks, at most one change, and one clear moment to hit it. About 30 to 45 seconds.

- **It is a staff at a glance:** a long shaft, about half its height or more, with a grip and a tip. The head is what it was used for.
- **It is smaller than its place's boss.** The new ones are drawn 88 to 104 world units tall, on thin shafts. A player is about 30.
- **It has no intro.** Its name and its one-line story show, and the fight starts. (The Snuffer's plan gives it one. I would drop that, so all five start alike.)
- **It brings no helpers.** You only have one thing to read.
- **What it does to you, it can be made to do to itself.** Each has a mistake you can lead it into, and that is your opening.

In the card lists, modifiers stand before what they change. Every list below was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.

## The graveyard: the Spade

One-line story: *After forty holes and no treasure, the wizard threw it down the last one.*

The wizard wanted to dig for treasure, once. After forty holes and no treasure, the Spade was thrown down the last one. At the bottom it found work. docs/STORY.md says one grave is always open, and very neatly dug: this is who digs it. It is tired, it is thorough, and yours is next.

**Look** (picture 01). A worn blade with its point up, heavy eyelids, mud on its chin with a little grass in it. A long shaft with a green rag, and the D-shaped handle for a foot.

**Its idea: a grave is its door, and the heap beside it is your cover.**

- It digs a grave. The earth lands beside it as a heap.
- **The heap stops shots,** yours and its own. Stand behind it.
- **The Spade goes down into one grave and comes up out of another.** The earth over the right one shakes first.
- **Shoot a heap down, and the earth falls back in.** That door is shut, and your cover is gone.
- **It is under for 1.5 s.** If the grave it is heading for is shut in that time, it picks another. If only the one it went down is left, it comes up there again.
- **If every grave is shut while it is under,** it is stuck. It bursts out where it is and lies dazed.
- **A heap takes about as much as a tombstone** before it falls. The first number is found in play: one player should bring one down in about two seconds, not by accident.

So each heap is a choice: keep it to hide behind, or spend it to close a door.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Dig** (opens) | none | 0.8 s, a grave's outline on the grass | a new grave and heap at the nearest free plot | step off the plot |
| **Throw** (main) | `plus_three plus_two bolt`, then `plus_two bigger lob` | 0.7 s, it leans back | a fan of six, then three clods whose rings show where they land | a heap stops the fan. The clods go over it: step out of the rings |
| **Up** | `bigger pulse` | 0.9 s, the earth shakes | it comes up, with a ring round it that shoves | step away from the shaking grave |

- **The room:** open grass with six plots, marked with pegs and string. One is dug as you come in, and it digs the second as its first move.
- **The change, at half health:** it digs one plot after another, up to the most it may have open. More doors for it, more cover for you.
- **Your opening:** it leans on its handle for 1.8 s after each Up. Shutting every grave gives 3 s.
- **The most graves open at once:** in the first half two, for any number of players. In the second half three alone, four with two players, five with three, six with four. A shut grave can be dug again.
- **With more players** Throw turns to another one each time.
- **Its end:** it climbs into the last grave it dug, pulls the heap in after it, and only the tip of the blade shows. Neatly.
- **A grave never drops anybody.** You walk round it. The graveyard's plan already ruled a hole out as a second thing to watch.

**How it differs.** The Pallbearer carries its cover and swings a hammer; the Spade makes cover and leaves it to you. The Last Mourner hovers, fills the air and wakes the Fallen; so the Spade digs up nobody. It does have a blow since the owner asked for one (2026-12-24): its own blade, for whoever stands close ("The Spade, as built").

## The beach and jungle: the Fishing Rod

Lore line: *It fished for a week and caught the wizard's hat. The wizard broke it over one knee.*

It came along on the same holiday as the Castaway. The wizard fished for a week, caught the hat, and broke the rod over one knee. It mended itself, and it is still trying. You will do.

**Look** (the Long Bend, which the owner picked on 2026-12-24 in place of picture 04; docs/BOSS-DESIGN.md). One great arc of cane from its foot to its tip, 104 x 152 units, with a brass ring at every joint and a cork grip. In the crook of it sits a brass reel as big as a shield, with the face on its line and a feathered fly for a brow. The hook hangs from the tip.

- **The bend is its meter:** the nearer the hook has come, the more the whole arc bends. Stuck in driftwood it is bent double, jerks and quivers, and its eyes are rings.
- **The face spins** with the line as it runs out and is wound in, and the crank with it.
- **From half its health** the reel runs wild: it spins free, loops of line spill out of it and hang there, and the second hook swings from the tip.
- **Before the fight** it dozes in the sand up to its eyes, its arc over it.

**Its idea: the hook takes the first thing in its way.** If that is you, you are pulled across the sand to it. If something solid stands between you, the hook is stuck in that, the rod bends double, and it cannot do a thing.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **The Shoal** (opens; always there) | rows of `bolt` with two Broadsides, `StaffBase.throws_fish` | 1 s, a pool opens where they come from | rows of fish leap out of the sea and swim over the whole beach, every second row half a gap aside | stand between two of them, then step over for the next row; driftwood stops them |
| **Cast** (main) | `reel reach reach bigger whip` | 0.65 s, a line on the sand that stops where the hook will | hooks the first one on the line, some 390 px off, and pulls them all the way in. It casts nothing else meanwhile | step off the line, or stand behind driftwood |
| **Flies** | `plus_two slow faster faster reach return void bolt` | 0.55 s, the line whirrs | three barbed lures fly out in a fan and are reeled in again | twice: going out and coming back |
| **Runaway Reel** | `nova slow faster reach bolt` | 0.6 s, the reel spins, sparks and screams | brass sparks off the reel in a turning wheel, out to the walls | walk round with an arm of it |
| **Whirl** | `bigger flail` | 0.55 s, a ring | the lead weight goes round it, once | do not be close. That is why it pulls you |
| **The Big One** (second half) | `timer bigger bigger bigger slow faster faster reach bolt nova slow reach bolt` | 0.8 s, a lane; it strains | slings a great fish over the beach, which spills a ring of small fry every half second | well aside of the lane, and watch the small fry |

- **The room:** wet sand, four pieces of driftwood, two palms. The sea is on one side, and the rod stands on the dry side.
- **The tide helps it.** The wave comes every 20 s or so, as in every beach room, and pushes everyone a few steps up the beach, towards the rod. You may have to find your driftwood again.
- **The change, at 55 % health:** the reel runs wild. **Two hooks,** each with its own aim and its own line on the sand, the second 0.8 s after the first. **The shoal comes from both sides,** silver out of the sea and coral back to it, half a gap apart. The reel throws two wheels that turn against each other, and the Big One is slung.
- **Your opening:** a stuck hook holds it for 2.5 s. In the second half, one stuck hook is enough.
- **Alone:** both hooks are for you, so stay behind your driftwood until the second has landed. **With two or more:** they go for two different players, so two must find cover.
- **It is never stuck for good:** hooks come loose by themselves. Driftwood does not break, so there is always an answer.
- **Its end:** it gets a bite. The line goes tight, out to sea. Its eyes go very wide. Something large pulls it off the beach, and it looks delighted.

### Harder, from afar too (2026-12-29)

> "I guess for a ranged character they are too easy" and "Also I think bosses should hit harder" (the owner, 2026-12-29); chosen: "Clearly harder"

A player who kept away and shot had nothing to do for 82 % of the fight and won in 8 s, without a scratch. Since then the Shoal, the Flies, the Runaway Reel and the Big One are there, the hook reaches half as far again, the pause between two attacks is about 0.3 s (0.9), and it has 560 health (145). Measured with a player who keeps away (`far_fights.gd`, a change of its own; four fights each, a strong ranged staff of the third place):

| Players | | Quiet | Longest quiet | Between attacks | Lost, in bars of 100 | Fight |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | before | 82 % | 3.9 s | 1.1 s | 0 | 8 s |
| 1 | now | 46 % | 5.2 s | 0.3 s | 0.4 | 30 s |
| 4 | before | 88 % | 5.3 s | 1.2 s | 0 | 13 s |
| 4 | now | 46 % | 4.5 s | 0.3 s | 0.5 | 39 s |

The longest quiet is the first seconds, in which its name is read; after them a player alone has nothing to do for about a third of the fight. Who dodges by walking alone, with no dash, loses 0.3 (four players: 0.2). A search (`wizard_perfect.gd`'s) finds a walk unhit through 10 s of each half. As felt at the third place a fish, a lure or a spark takes about 9 of 100 health, the hook 18, the Whirl 16, the Big One 22.

**A shot may be a fish** (`StaffBase.throws_fish`, silver or coral): it swims the way it flies, back up, and drips. **Whoever is on the hook is cast at by nothing else** until they are in, for they can dodge nothing: no new attack begins (`AIAttackPlans.draws_in`), and the shoal holds still (`AIStands`).

**How it differs.** The Castaway keeps its place behind a parasol, and you go round it. The Rod wants you close, and you want something between you. No other foe pulls you to it (the Rime Crook's Pull drags itself to you). **The pull is the Reel card,** which a player can have too (docs/CARRIERS.md, "Reel"); being held by driftwood is the Rod's own.

## The gardens: the Rake

Lore line: *The wizard trod on it on the way to a wedding, and has a purple nose in every picture.*

It was left in the grass, teeth up, as one does. The wizard's nose healed in a week. The Rake went over the hedge that same minute, thrown, and has lain in the grass ever since, hoping for another go.

**Look** (picture 07). A leaf rake: nine springy brass tines like a crown, one of them broken, with leaves caught in them. An angry wooden neck with the face, and a long shaft with a red wrap.

**Its idea: you must step on it.** It lies flat (picture 09), and every shot passes over it. Step on the tines and the handle comes up, fast. Be gone by then, and it hits nothing, stands there trembling, and is yours for two seconds. Everybody knows this joke. Here you have to play it on purpose.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Smack** | `bigger heavy katana` | 0.7 s from the step, a creak and its lane on the grass | the handle comes up along the shaft and knocks you across the lawn | step off to the side of the shaft. Walking is enough |
| **Comb** (main) | `burst plus_three plus_two slow bolt` | 0.8 s, six lines on the ground | three rows of shots, one behind another, all with the same gaps | stand in a gap, and stay there |

- **Comb goes through the flowers.** It gets up where a bed lies between you, and the rows take the bed's element (the rule of [castle-gardens.md](castle-gardens.md)). Spoil the bed (freeze a fire bed, burn a frost bed; a bed is never hurt by its own element), and they are plain again.
- **A round goes:** it lies down, somebody steps on it, it trembles, it combs twice, it lies down elsewhere.
- **Nobody has to step on it.** After 5 s it gets up by itself and combs. You have only lost your opening.
- **The change, at half health:** it drags itself through the grass while it lies, slowly, towards the nearest player. The tines always show.
- **Your opening:** 2 s of trembling, only after a Smack that missed.
- **Alone:** as above. **With four:** one steps, and the others stand ready. Comb turns to another player each time.
- **Its end:** beaten, it falls flat. The last one to hit it hears one more creak. Nothing happens. It just wanted to see you jump.

**How it differs.** The Shears cuts your cover and charges down lanes. The Topiary also waits, but it turns shots back; the Rake lets them pass and wants your feet.

**It takes the small Rake's place.** The gardens' plan has a small foe called Rake that lies in wait. Two of them would spoil the joke, so the small one is a **Hoe** now: it walks up to you, leaps the last stretch and hacks, and does not hide.

## The two we have

- **The Bound Three, in the Vaults: they fit.** Taking turns is one clear idea, and the snapping cord is one change. **But they last too long.** Until the three have fallen, players must do about 630 damage (half of 640, and then 130, 95 and 85), more than twice what the table below aims at. I would start them at 300, and the three pieces at 60, 45 and 40: about 295 in all.
- **The Snuffer, in the castle: it fits as planned.** The round, the candles and the leash are one idea. **Change its health,** from 700 to 150, since the castle is deep (below). Its three attacks may stay, since each is about the candles.

The Crutch and the Cane are no halfway bosses. They stand at the castle's front door.

## Health, and how long it lasts

A foe's health grows with how deep its room is and with the players. Two players do about 15 damage a second (below), so 40 s is about **600** in the room. Working back from that:

| | Where it stands | Grows there, for two | Health to start from | In the room, for two |
| --- | --- | --- | --- | --- |
| the Bound Three | halfway through the first place | 1.40 | 138 in all, measured (first guess: 295); 196 since 2026-12-29 | 300, 29 to 34 s |
| **the Spade** | halfway through the second | 2.12 | **180** | 610, 41 s |
| **the Fishing Rod** | the third place or later | 2.83 | **145**, measured (first 150, then 165); 560 since 2026-12-29, for strong staffs | 595, 45 to 52 s |
| **the Rake** | the third place or later | 2.48 | **130** (it can be hit only when it is up) | 515, 34 s of hitting |
| the Snuffer | the castle | 2.48 | 150 (built: 280, 65% more a player; 760 since 2026-12-29, when every late boss was made harder) | 595, 40 s |

- **Each extra player adds 60%,** as for the bosses. It is in the last column.
- **How it grows** is the chamber run's own rule (`content/runs/chambers.tres`): from 1 at the start to 2.9 at row 35 (2.25 at row 23, as before the third place), on by the same line to 3.55 at row 47, the gardens' end, and 1.1 for a second player. So halfway through the third place it is 2.83 for two, not the 2.48 of the table: the Fishing Rod has 595 there. Two bots with the cards of one level take 45 to 52 s for that (four fights in `shore_chambers`, its health raised to match; 50 to 59 s with the 165 it had). In the full run itself it is not measured: bots do not get past the second boss.
- **15 a second is a guess.** Two bots did about 10 at the end of the first place ([chamber-runs.md](chamber-runs.md), "The bosses there, measured"). They never use the cards they find, so people should do more, and more still in later places. At the bots' 10 the Spade lasts 62 s.

**The Bound Three, measured (2026-12-24):** two bots do about 10 damage a second there, not 15. With 140 for the bound staff, which comes apart at half, and 19, 21 and 28 for the three let loose (138 to deal in all, 630 before) the fight takes them 29 to 34 s in the Vaults and 34 to 49 s in the Graveyard, where the Bound Three stand in until the Spade is there. The numbers are in [chamber-runs.md](chamber-runs.md), "The mini boss halfway".

**A little more health, and a longer arm (2026-12-29):** a strong staff from far away had it down in 18 s, untouched. It has 200 now (27, 30 and 39 for the three let loose), so 25 s against that staff, alone and with four; weaker ones take longer in proportion. The Rime Mark's bolt ends after 264 px (422), so the frost lies down round a far player's feet and no more at the wall behind them (of ten casts none reached; now a quarter alone, and all with four), and the free Rime Staff throws its far Ice Wall first, where its own near one stood in its way. It stays gentle: nothing hits harder or comes faster.

**The rope unwinds (the owner, 2026-12-29: "One slow pattern. A slow, sparse row or ring of shots now and then crosses the room, with big gaps. It's easy to dodge, but teaches you to keep moving from the very first boss"):** a player who kept away still had nothing to dodge for 83 % of the fight (90 with four). Now the three share a fourth staff, **Three strands**: a thin ring of frost, one of stone and one of ember drift out from the knot one after another, each a third of a gap on from the last, so they braid as they open. It comes 4.4 s into the fight (one player alone may break the knot after 7), frost first, which burns nobody, and then with 8 s of rest; before each the rope strains for 1.1 s, a ring of gold light closing in on the knot from as far as the shots leave dense (`bound_unwind`). Cut loose, each staff keeps its own strand, in every second or third cast: the Flare Staff's embers open where its second rush ends, the Cairn Staff's stones where its second leap lands, the Rime Staff's frost after two needles. (From the hand a ring would make the chaser and the bruiser keep off as far as it flies.) A ring leaves from one point, so who stands against it as it opens takes most of it and pays for that (the owner, the same day: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay"); who walks off as the warning starts, straight away or out of the way of a rush or a leap, is struck by two shots at the most, and it is tested so. A shot takes 3 to 8 of 100 health, and what an ember burns; the gaps are about 75 px where a far player stands. A strong staff from afar has nothing to dodge for 73 % of the fight alone (16 s) and 62 % with four.

**The Spade, measured (2026-12-25):** alone in its room at the health its place gives it, with builds picked by the seed and bots that dodge, six fights each: one bot takes 56 s (31 to 110), two take 75 s (51 to 105), and nobody goes down. It has 200 to start from. Its `body_offset`, where bots aim, is 24 px over its feet and not its box's middle (42): from there the gravestones hide it from bots more often, and they hold their fire (74 and 84 s). People aim for themselves, so its health is not set by that. The Bound Three measured the same way in the Vaults: 15 s for one bot, 22 s for two, the three let loose counted, shorter than in a run, where bots have the hub's cards.

The rest are sums, not measurements. Each fight is measured with bots as it is built, and then by you.

## How a place names its mini boss

Settled with the session that builds the halfway room (branch `claude/chamber-mini-boss`). The mini boss names its places, not the other way round:

```
stagger = &"mini_boss"
biomes = Array[StringName]([&"graveyard"])
min_depth = 2
```

- **The first place it lists is its home.** A new mini boss is a new folder with that one line, and no run's file is touched.
- **In a chamber run,** the halfway room takes the mini boss whose home is that place. If none has its home there, it takes any that lists the place. So the Bound Three stand in until a place has its own.
- **In the world run,** the hidden lair draws from every mini boss that lists the place, as today (`RunContent.mini_boss_pool`; the halfway room's kind says `home_first`, the lair's does not). So the graveyard's lair may hold the Spade or the Bound Three.
- **`min_depth`** must be no deeper than the halfway row.

**The room:** each of the three needs its own kind of floor: plots, driftwood, flower beds. So each brings one room of its own, laid the way the halfway room is.

## What it costs to draw and to run

| | Loose parts | Art, in 64×64 frames | Most shots at once | Shared with others |
| --- | --- | --- | --- | --- |
| the Spade | 4: blade, shaft, rag, foot | at most 5, and 2 for the heap | about 20 | the open grave's picture, the lob, the ring |
| the Fishing Rod | 12: six lengths of the arc, the reel and what is wound on it, the crank, the brow, two looks of its eyes; and its hooks | at most 7, and 3 for the driftwood | 0 | the whip and the flail, the tide |
| the Rake | 4: tines, neck, shaft, wrap | at most 8, and 4 lying | 36 (two Combs) | the beds' rule |

- **Few draw calls.** Their parts lie on the shared picture page of their place, as the small foes' do, so they are drawn in the same batch. The page has room: the graveyard's had about 220 frames free when the foes were redrawn ([enemy-looks.md](enemy-looks.md)). No shader of their own.
- **For size:** the Castaway's art is about 95 such frames, the Old Broom's 44.
- **Little to compute.** A part's motion costs about 0.001 ms (the same file). The Last Mourner has up to 158 shots in the air; none of these passes 40.
- **To be measured** as each is built, on the web too. The graveyard's mist and lights will cost more than the Spade.

## New engine work

Small pieces, each general, none for one boss alone.

| Piece | For | What is there |
| --- | --- | --- |
| **An attack that sets a prop** ("the nearest plot becomes a grave") | the Spade, and the Shears, which cuts hedges | a *phase* can set props (`EnemyPhase.props`); an attack cannot |
| **A plot with three states:** pegged, open with its heap, filled in | the Spade | props have states, and a broken one can go to another. The heap and the grave are one prop, so breaking the heap fills the grave: data only, to be tried |
| **Going under and coming up at a prop** | the Spade | fading away and coming back elsewhere (the Glimmer Cape, `RelicPlan`), but only to open floor |
| **An attack that can go wrong,** and dazes its caster: a hook in wood, a missed smack, no door left | all three | the daze, and the pause after an attack. What sets it off is new |
| **A pull all the way in** | the Fishing Rod | the whip drags a small foe about 70 units, and heavier ones less. Cast reaches some 250. It needs a pull that goes on until you are close |
| **One attack, two casts, each with its own target,** half a second apart | the Fishing Rod | `double` casts both at once along one aim |
| **Lying still until somebody is near** | the Rake, the Topiary | planned with the gardens' small foes (CG4) |
| **Creeping while it lies** | the Rake | nothing |
| **Getting up where a bed lies between** | the Rake, the Dibber | planned with the Dibber (CG4) |

**To check first for the Rod:** by the code, the whip stops at walls and strikes the first body on its line, and a prop that can be hit is such a body. So driftwood should catch the hook. It was not tried.

## The steps

| Step | What | Needs |
| --- | --- | --- |
| first | The halfway room in the chamber run, with the Bound Three standing in (branch `claude/chamber-mini-boss`) | nothing |
| **MB1** | The Spade: its body in parts, its room, its fight, its sounds, a test of the fight, measured with bots | nothing |
| **MB2** | The Bound Three's health, measured before and after: done with the halfway room | nothing |
| **MB3** | The Fishing Rod: built, fought by its trial run (`rod_trial`) in a room of its own (`shore_snags`); the halfway fight of the Lost Shore, the chamber runs' third level. Two numbers differ from the table above, for fairness: the whirl has no `reach` (64 px, not 102: who is pulled in can walk out of it in its 0.6 s), and the second hook has a warning of its own once the first has left (0.7 s after it, not 0.5) | the beach's rooms (BJ4 in [third-place.md](third-place.md)) |
| **MB4** | The Rake: built ("The Rake, as built"), fought by its trial run (`rake_trial`) in a room of its own (`rake_lawn`); since 2026-12-25 the halfway fight of the gardens, the chamber runs' fourth level | the flower beds (CG1) in [castle-gardens.md](castle-gardens.md) |
| with the castle | The Snuffer | built, fought by its trial run (`snuffer_trial`): [wizards-castle.md](wizards-castle.md), "The mini boss: the Snuffer" |

docs/STORY.md gets each one with its own PR.

## What the pictures staged

The running game drew the rooms, the light and the spells, from a throwaway copy of PR #1616 before it was merged (for the flower beds).

| Real | Faked |
| --- | --- |
| the casts in 02, 03 and 08: the lists above, on a foe's staff | when they were cast, and where the foes stand. Nothing moves or decides yet |
| the heap stops part of the fan, as a tombstone does | it *is* a tombstone, with the heap's picture on it |
| the rows in 08 catch fire in the bed | nothing |
| the wave in 05 | the hook and its line, drawn by a script. Nobody is really pulled |
| the Last Mourner and the Castaway | the Shears, cut out of the gardens' plan's picture |
| | all three bodies: one still, rough picture each. The rooms are fight and trial rooms, not their own |

## The Spade, as built

`content/bosses/spade/`, its grave `content/props/dug_grave/`, its room `content/rooms/graveyard/grave_dug/`. All of the fight is data. Attacks that dig a prop and that go under the ground from one to another are general (gameplay/ai/README.md, `digs`, `burrows`). It has the graveyard to itself: the Bound Three keep the crypt.

**What differs from the plan above:**

- **It digs anywhere there is clear ground,** not at six pegged plots. The grave there as you come in is decor, not a door.
- **The pit is flat and walked over,** like the graveyard's other open graves. Only the heap blocks. So nothing it digs can shut anybody in: there is always free ground all round a heap, wider than a wizard (`tests/gameplay/flow/test_diggings.gd`).
- **Its own shots take nothing from its heaps.** They stop on them. Otherwise it shut its own doors.
- **It smacks with its own blade** (the owner, 2026-12-24: "a melee smack attack with the shovel head"): the `hammer` card, for whoever stands within 105 px. It bends back like a spring for a second, is held, and comes down flat on the warned lane, shaft and blade: all of the lane hits (`StaffBase.strikes_along`), and a step aside is enough. It is the one blow that breaks its own heaps too (`StaffBase.breaks_own`; the lane lies over the heap it will take): hide behind one from close by, and your cover goes and the grave is shut.
- **What it throws is earth** (`StaffBase.throws_clods`): brown clods with grass on them that break apart where they land. Its warnings stay in the enemies' own colour.
- **Every attack is wound up in its own way,** by the whole body (its `BodyGesture`s): it swings and flings, scoops, treads itself into the turf to dig, rocks loose as it comes up. Dazed, it wilts. From half health on, the cold light of its graves seeps from its blade.
- **Its face is lit** (`gleam@2x.png`: its eyes and a thin rim of light over the same drawing), so it reads in the graveyard's dark.
- **At its end** it sinks where it stands, and every grave is filled in.
- **Its sounds are its own** (`content/bosses/spade/sounds/`, a recipe each): the blade biting into turf, clods flung, heaved and breaking, the shaft bending back and the smack, the grave shaking, the Spade going down and bursting up, the clang when it comes up stuck, a grave shut, its second half and its fall. Coming up stuck, the clang is heard in place of the burst.
- **Its music** (`audio/music/boss_spade/`) is a tired digger's: in every bar it works, the blade bites on one, the low strings heave through two and three, and the clods land on four. A bassoon has the tune; low voices take it up with the first four notes of the graveyard's own, and once a round it leans on its handle. From half health a second layer digs the same bars at double the pace.

**Measured with bots** that walk clear of what they see and carry cards drawn at random, at the health it has halfway through the second place, ten fights each:

| Players | Median | Shortest and longest | Bots downed |
| --- | --- | --- | --- |
| one | 49 s | 27, 61 s | 0 |
| two fighters | 30 s | 21, 51 s | 0 |
| a fighter and a healer | 65 s | 42, 123 s | 0 |
| four (one of them a healer) | 38 s | 23, 55 s | 0 |

Its health is 200, and 30% more for each extra player. The healer of a pair hardly hits, so that pair takes longer; tuning for it would make every other fight too short.

**On the web** (`tools/web_budget.py`, row `4p spade web`: four players together, its second half, cloud machine, three runs each in turn): 25.2 ms a frame against 24.4 before the smack, the worst second 28.7 against 28.2, 106 draw calls against 111. The second from the smack's blow takes 21 to 26 ms a frame, no more than the rest of the fight.

**Clearly harder, also from far away** (the owner, 2026-12-29: the bosses "are simply not very difficult", with "too much of a delay between attacks", and "should hit harder"). It is the second place's, so milder than the later ones:

- **Every grave it dug gives something back up** (`LightRound.dug`, its own pattern; no rows from the room's sides, which other bosses have): one after another, in the order they were dug, the earth over an open grave shakes for a second and eight sheaves of three clods come slowly out of it, the next time turned a little. A second round goes from grave to grave a place ahead of the first: pale lights, one sheaf of them straight at a player, the next one each time. So the field fills as the fight goes on, and where it digs matters. Two graves throw at once at the most.
- **What to do about it:** the ways between the sheaves widen as they go out. A heap shot down shuts its grave for good (110 health, 24 before: four players' stray shots shut every grave as it opened), and with none open nothing comes. **Who stands in a grave as it shakes and does not walk off pays:** the whole ring comes up under them. The second of shaking is as long as it takes to walk out from its very middle (test_spade_ways.gd). All of it holds its breath while the Spade is under the ground.
- **It flings as it digs** (Spoil: sheaves of clods all round, one at its target). A dig was a second of free time.
- **It comes up by whoever stays away** (`BurrowMove.seeks`), out of the grave nearest a player drawn by lot, with a ring of clods round its pulse. It is under for about 1 s, not 1.5; the earth still shakes for 0.9 s first.
- **It digs to the side** of the line to its target (`PropDig.aside`). On the line itself every shot fired at the Spade shut its graves, and it hardly ever went under.
- Pauses of 0.1 to 0.6 s (0.4 to 1.2 before), 430 health (200 before) and 45% more for each extra player (30% before), a little faster on its foot. As felt there: a shot takes 6 to 8 of 100 health, its smack 15.
- **The light on its blade shows now:** its motes named a kind there is not.

**Measured** (`tests/bots/far_fights.gd`: a player who keeps 235 px away with a strong staff, eight fights, at its place):

| | Quiet | Longest quiet | Between attacks | It lives | It costs, of 100 health |
| --- | --- | --- | --- | --- | --- |
| One player, before | 84% | 7.4 s | 2.8 s | 14 s | nothing |
| One player | 36% | 4.1 s | 0.35 s | 35 s | 0.1 bar |
| Four players, before | 92% | 6.6 s | 3.5 s | 9 s | nothing |
| Four players | 55% | 4.3 s | 0.25 s | 26 s | 0.5 bar each (one stood in a grave) |

`tests/bots/spade_perfect.gd` finds a walk of 20 s in each half in which nobody is hit, with no dash. The stress row draws 116 calls (122 before), its simulation takes 5.9 ms a tick (6.5 before).

The bots' table above and what follows are from before this.

In thirty fights at the health before this (180, and 40% more) a way was worked out that is never hit, at a walk and without a dash, from the first moment to the last. The smack came after that, and is in none of those thirty.

## The Rake, as built

`content/bosses/rake/`, its room `content/rooms/gardens/rake_lawn/`, its trial run `rake_trial` (developer menu, Tools, Trial runs). Its look is the Crown (`tools/boss_designs/rake.py`). All of the fight is data; lying in wait (`AttackPlan.lies`) and the furrows (`FurrowLook`) are general (gameplay/ai/README.md).

**What differs from the plan above:**

- **Shots fly over it, but not everything does.** What strikes along the floor or comes down on it reaches it as it lies: a sword, a hammer, a pool, a rune, a lob. So a melee player is not shut out.
- **Any weight on its tines springs it:** a foot, a summoned thing, one of its own side, a hammer's blow, a bell. The smack goes where the lane shows.
- **It lies at most 2.6 s** (not 5; 3 until 2026-12-29), then gets up, cross.
- **It falls toward the player who has trodden on it least,** so the joke goes round.
- **The smack is the `hammer` card,** along the whole shaft (`StaffBase.strikes_along`), and it throws you back over its foot (`flings_over`). When it lands, the Rake laughs for a second. When it does not, it trembles for two, with a ring round it.
- **The Comb is Broadside** (`broadside broadside broadside plus_three plus_two faster reach bolt`), a card made after the plan: six rows straight ahead, about 50 px apart, room to stand in. The tines scratch six furrows into the ground as it winds up, and the shots fly along them. The furrows stay a while, and are the only warning: no lane is drawn. A flower bed's border breaks them off. As the shots leave, the lawn itself rises along each furrow with its shot, clods and turf in one line, like a comb.
- **The second half:** it is torn, two tines gone and the bar broken. Trodden on, it is up in 0.55 s, not 0.7. Lying, it drags itself after whom it wants, tines first, leaving furrows. Whoever stands close is raked (`bigger bigger claws`).
- **It lies shut-eyed,** long grass over its shaft, its tines a little in the turf. One eye opens when somebody comes near its head; both fly open when it is trodden on. A shot that passes over it makes the grass rustle, so that one sees it did not hit.
- **The blow** dents the lawn where its head was, its head leaves a swish behind it, and its tines ring with small glints. Whoever it hit sees stars for a moment: a look only, nothing is taken from the player.
- **Its last joke is on itself.** It staggers, one fan of its tines drops off beside its foot, it treads on that, and at 1.25 s it is hit in the face. It stands a moment and falls to the side with no flower bed, flat at 2.6 s. There the rest of its tines spring off one by one, and its two leaves drift down.
- **The Comb through a bed** takes the bed's element, as every shot does. It does not look for a bed to get up behind.
- **Its sounds are its own** (`content/bosses/rake/sounds/`, a recipe each): the tines combing through the grass as it lies down, one bright tooth of brass as a foot springs it, the shaft bowing catch by catch, and the smack, a round wooden bonk with the whip in the air behind it. It laughs in rattles, trembles for as long as it is dazed, and gets up cross when nobody came. The Comb is heard being drawn through the lawn, catching quicker and quicker, until it tears out. Both long warnings last until their blow. Its last joke is the same bonk, a little higher, as it treads on itself; then it lies flat, and three tines spring off, a small note each.
- **Its music** (`audio/music/boss_rake/`) is the gardens' own minuet (`gardens_rooms`) on tiptoe and half as fast again: a bassoon has the tune, its steps cut short with holes between them, and a small, dry wood block falls into the holes, now and then on the wrong beat (never the smack's own bonk, which is low and round). From half health a second layer runs under it: low strings, drums, horns, a snip of brass.

**Measured with bots** that walk clear of the shots and carry cards drawn at random, at the health it has halfway through the third place, ten fights each but for four players (`tests/bots/mini_boss_fights.gd --treads`: the one it lies in wait for steps on it and aside, as a player who knows the joke would):

| Players | Median | Shortest and longest | Bots downed |
| --- | --- | --- | --- |
| one | 40 s | 32, 73 s | 0 |
| two fighters | 33 s | 23, 50 s | 0 |
| four (one of them a healer), thirty fights | 39 s | 23, 81 s | 5, one each in five fights |

The bots of that table held no ready-made staff, and its healers no attack. Since 2026-12-25 `mini_boss_fights.gd` hands it to them, a stronger start than a chamber run gives: ten fights each, one takes 25 s (20, 61) and a fighter with a healer 24 s (16, 36), where the same dice took 40 s (31, 66) and 53 s (41, and one not over at 120) without.

That was at 200 health, and 25% more for each extra player. **Since the gardens are the chamber runs' fourth level its health is 400, and 55% more for each extra player** (2026-12-25): a wizard who comes there after three bosses has a better staff than those bots had, and felled it in 10 to 20 s. With staffs as grown as that (`tests/screenshots/shot_boss_fight.gd --grown=4`, four fights each): one 25 to 45 s, two 29 to 39 s, four 33 to 40 s. Bots that never step aside take nearly every smack: a lone one is often down after 35 to 60 s, a team is not.

### Harder, also from far away (2026-12-29)

The owner, on the late bosses: "simply not very difficult. And their attacks are very slow and has too much of a delay between attacks. ... I guess for a ranged character they are too easy", and "bosses should hit harder". The Rake was the clearest case: its joke needs a foot, and a player with a strong staff never comes near. So the joke stays as it was for whoever treads on it, and everybody else is **raked**:

- **It rakes the leaves in, all fight long** (`StaffPlant.beyond`; no rows from the room's sides, which other bosses have): the lawn stirs behind somebody, at its far edge or this side of a hedge, the tines' tracks run from there to the Rake, and the leaves are drawn in along them, past whoever stands between. They are aimed anew each time, at one player after another, so the tracks turn with it and with them, and the gaps wander. A hedge close behind one is cover.
- **What it raked together goes out again:** a ring of violet blossom stars bursts from the Rake between the rows, wherever it is. So the question is always both: what comes from behind, and what comes from it.
- **It rakes from where it lies:** as it waits, five furrows at a time run out from its head to each player in turn, every 0.65 s. It waits 2.6 s. A foot on it breaks them off, and they never spring it.
- **The Comb has a second half:** the quick rows down the furrows, then slow rows down the gaps between them, each time at another player. So the place that was safe is where one may not stay.
- **The Heap** (new): it tosses three leaf heaps where one stands, and each bursts in a ring of leaves.
- **The Swirl** (new, from half its health): rings of leaves that curl round it, one after another, with furrows through them.
- **Its Smack and its Scratch** are as they were, and hit harder.
- **Its health** is 650 (400 before), 55% more for each extra player. Its small shots take 9 to 13 of 100 health at the fourth place, the Smack 31 (19 before).
- **There is a way through all of it at once:** `tests/bots/rake_perfect.gd` finds a walk of 20 s in each half in which a wizard is never hit, with no dash, shield or healing.

**Measured** (the far player's measure, `far_fights.gd`, a change of its own): a player who keeps 235 px away with a strong staff, eight fights, hits as at the fourth place.

| | Alone, before | Alone, now | Four, before | Four, now |
| --- | --- | --- | --- | --- |
| A fight | 21 s | 30 s | 19 s | 26 s |
| Nothing to dodge (quiet) | 86% | 37% | 94% | 37% |
| The longest quiet | 7.4 s | 2.7 s | 8.5 s | 4.6 s |
| From one attack to the next | 2.9 s | 0.2 s | 3.2 s | 0.2 s |
| Wind-ups | 1.15 s | 0.8 s | 1.15 s | 0.8 s |
| Health each lost a fight, of 100 | 0 | 50 to 80 | 0 | 40 |

That bot sees every shot and dashes only where the place is free. With four fights a cell the health lost swings by about half a bar. The longest quiet is the change to its second half.

**On the web** (`tools/web_budget.py`, row `4p rake web`: four players together, its second half, three runs): 18.1 ms a frame, the worst second 21.2, 116 draw calls. (Before the lawn rose with its Comb: 17.4, 21.3 and 110; the Spade in that hour: 18.3, 21.1 and 106.) Harder, raking its leaves in (2026-12-29, the same row played by a desktop build, before and after): 119 and 113 draw calls, the simulation 5.37 and 5.85 ms a tick.

## Decided, and still open

The owner saw the pictures on 2026-12-24 and said yes to all three:

- **The Spade, the Fishing Rod and the Rake** as they are here. The Spade is built first; the other two wait for their places.
- **The gardens' small Rake becomes a Hoe** ([castle-gardens.md](castle-gardens.md)).
- **The beach's small Long Line is dropped** ([third-place.md](third-place.md)).

**Still open:** may the Bound Three go from about 630 health in all to 138? It is built so, by the bots' numbers above; the hidden lair's fight gets shorter with it.
