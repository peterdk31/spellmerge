# A mini boss for every place

**Status: a proposal, 2026-12-24. That every place has one, halfway, is the owner's wish. The three new ones are a first draft for the owner to say yes to; nothing is built.** The open questions are at the end.

> "In the chamber run, there should be a mini boss when halfway through each biome. So I think we are missing some bosses" (the owner, 2026-12-24)

| Place | Mini boss | Its one idea | Boss |
| --- | --- | --- | --- |
| Vaults | the Bound Three (built) | three heads take turns | the Old Broom |
| **Graveyard** | **the Spade** | **every grave it digs is its door, and your cover** | the Last Mourner |
| **Beach and jungle** | **the Fishing Rod** | **its hook takes the first thing in the way** | the Castaway |
| **Gardens** | **the Rake** | **you must step on it** | the Shears |
| Castle | the Snuffer (planned) | every candle is a leash | the Favourite |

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

**A short, sharp test of one thing.** One idea, two or three attacks, at most one change, and one clear moment to hit it. About 30 to 45 seconds.

- **It is a staff at a glance:** a long shaft, about half its height or more, with a grip and a tip. The head is what it was used for.
- **It is smaller than its place's boss.** The new ones are drawn 88 to 104 world units tall, on thin shafts. A player is about 30.
- **It has no intro.** Its name and its lore line show, and the fight starts.
- **It brings no helpers.** You only have one thing to read.
- **What it does to you, it can be made to do to itself.** Each has a mistake you can lead it into, and that is your opening.

In the card lists, modifiers stand before what they change. Every list below was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.

## The graveyard: the Spade

Lore line: *The Mourner gets the thanks. It did the digging.*

The wizard wanted to dig for treasure, once. There was none, and the Spade was thrown out for it. Down here it found work. docs/STORY.md says one grave is always open, and very neatly dug: this is who digs it. It is tired, it is thorough, and yours is next.

**Look** (picture 01). A worn blade with its point up, heavy eyelids, mud on its chin with a little grass in it. A long shaft with a green rag, and the D-shaped handle for a foot.

**Its idea: a grave is its door, and the heap beside it is your cover.**

- It digs a grave. The earth lands beside it as a heap.
- **The heap stops shots,** yours and its own. Stand behind it.
- **The Spade goes down into one grave and comes up out of another.** The earth over the right one shakes first.
- **Shoot a heap down, and the earth falls back in.** That door is shut, and your cover is gone.
- **If every grave is shut while it is under,** it is stuck. It bursts out where it is and lies dazed.

So each heap is a choice: keep it to hide behind, or spend it to close a door.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Dig** (opens) | none | 0.8 s, a grave's outline on the grass | a new grave and heap at the nearest free plot | step off the plot |
| **Throw** (main) | `plus_three plus_two bolt`, then `plus_two bigger lob` | 0.7 s, it leans back | a fan of six, then three clods whose rings show where they land | a heap stops the fan. The clods go over it: step out of the rings |
| **Up** | `bigger pulse` | 0.9 s, the earth shakes | it comes up, with a ring round it that shoves | step away from the shaking grave |

- **The room:** open grass with six plots, marked with pegs and string. Two are dug as you come in.
- **The change, at half health:** it digs every plot that is left, one after another. More doors for it, more cover for you.
- **Your opening:** it leans on its handle for 1.8 s after each Up. Shutting every grave gives 3 s.
- **Alone:** at most three graves stand open at once. **With four:** all six, and Throw turns to another player each time.
- **Its end:** it climbs into the last grave it dug, pulls the heap in after it, and only the tip of the blade shows. Neatly.
- **A grave never drops anybody.** You walk round it. The graveyard's plan already ruled a hole out as a second thing to watch.

**How it differs.** The Pallbearer carries its cover and swings a hammer; the Spade makes cover and leaves it to you. The Last Mourner hovers, fills the air and wakes the Fallen; so the Spade digs up nobody, and has no slam.

## The beach and jungle: the Fishing Rod

Lore line: *The wizard caught nothing. It was always the rod's fault.*

It came along on the same holiday as the Castaway. The wizard fished for a week, caught nothing, and broke it over one knee. It mended itself, and it is still trying. You will do.

**Look** (picture 04). A red and white float for a head, with one eye wide open and a feathered fly stuck in it. A cane shaft with brass rings, a reel, and a cork grip for a foot. The tip bends over, and the hook hangs from it.

**Its idea: the hook takes the first thing in its way.** If that is you, you are pulled across the sand to it. If something solid stands between you, the hook is stuck in that, the rod bends double, and it cannot do a thing.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Cast** (opens, main) | `reach bigger whip` | 0.9 s, a line on the sand that stops where the hook will | hooks the first one on the line and pulls them in | step off the line, or stand behind driftwood |
| **Whirl** | `reach bigger flail` | 0.6 s, a ring | the lead weight goes round it, once | do not be close. That is why it pulls you |

- **The room:** wet sand, four pieces of driftwood, two palms. The sea is on one side, and the rod stands on the dry side.
- **The tide helps it.** The wave comes every 15 s and pushes everyone up the beach, towards the rod and away from the driftwood.
- **The change, at half health: two hooks.** `double reach whip reach whip`, at two players, or either side of one.
- **Your opening:** a stuck hook holds it for 2.5 s. In the second half, one stuck hook is enough.
- **Alone:** the second hook comes half a second after the first, so one piece of driftwood can take both. **With four:** the two hooks go for two different players, so two must find cover.
- **It is never stuck for good:** hooks come loose by themselves. Driftwood does not break, so there is always an answer.
- **Its end:** it gets a bite. The line goes tight, out to sea. Its eyes go very wide. Something large pulls it off the beach, and it looks delighted.

**How it differs.** The Castaway keeps its place behind a parasol, and you go round it. The Rod wants you close, and you want something between you. The Rime Crook's whip pulls you too, from much nearer, and it does not live here.

## The gardens: the Rake

Lore line: *The wizard stepped on it. Once.*

It was left in the grass, teeth up, as one does. The wizard's nose healed in a week. The Rake was over the hedge in a minute, and has lain in the grass ever since, hoping for another go.

**Look** (picture 07). A leaf rake: nine springy brass tines like a crown, one of them broken, with leaves caught in them. An angry wooden neck with the face, and a long shaft with a red wrap.

**Its idea: you must step on it.** It lies flat (picture 09), and every shot passes over it. Step on the tines and the handle comes up, fast. Be gone by then, and it hits nothing, stands there trembling, and is yours for two seconds. Everybody knows this joke. Here you have to play it on purpose.

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Smack** | `bigger heavy katana` | 0.45 s from the step, a creak and its lane on the grass | the handle comes up and knocks you across the lawn | dash on through |
| **Comb** (main) | `burst plus_three plus_two slow bolt` | 0.8 s, six lines on the ground | three rows of shots, one behind another, all with the same gaps | stand in a gap, and stay there |

- **Comb goes through the flowers.** It gets up where a bed lies between you, and the rows take the bed's element (the rule of [castle-gardens.md](castle-gardens.md)). Burn or freeze the bed, and they are plain again.
- **A round goes:** it lies down, somebody steps on it, it trembles, it combs twice, it lies down elsewhere.
- **Nobody has to step on it.** After 5 s it gets up by itself and combs. You have only lost your opening.
- **The change, at half health:** it drags itself through the grass while it lies, slowly, towards the nearest player. The tines always show.
- **Your opening:** 2 s of trembling, only after a Smack that missed.
- **Alone:** as above. **With four:** one steps, and the others stand ready. Comb turns to another player each time.
- **Its end:** beaten, it falls flat. The last one to hit it hears one more creak. Nothing happens. It just wanted to see you jump.

**How it differs.** The Shears cuts your cover and charges down lanes. The Topiary also waits, but it turns shots back; the Rake lets them pass and wants your feet.

**It takes the small Rake's place.** The gardens' plan has a small foe called Rake that lies in wait. Two of them would spoil the joke. I would make the small one a **Hoe**: it walks up to you and hooks you, and does not hide. (Its card list there, `pull claws`, pulls the *caster* to what it hits, not you, so it leaps at you. That suits a Hoe too.)

## The two we have

- **The Bound Three, in the Vaults: they fit.** Taking turns is one clear idea, and the snapping cord is one change. **But they last too long.** Until the three have fallen, players must do about 630 damage (half of 640, and then 130, 95 and 85), more than twice what the table below aims at. I would start them at 300, and the three pieces at 60, 45 and 40.
- **The Snuffer, in the castle: it fits as planned.** The round, the candles and the leash are one idea. **Change its health,** from 700 to 300. Its three attacks may stay, since each is about the candles.

The Crutch and the Cane are no halfway bosses. They stand at the castle's front door.

## Health, and how long it lasts

| | Health to start from | For each extra player |
| --- | --- | --- |
| the Spade | 280 | +60% |
| the Fishing Rod | 280 | +60% |
| the Rake | 240 (it can be hit only when it is up) | +60% |
| the Bound Three, the Snuffer | 300 | +60% |

Where that comes from, for two players halfway through the first place:

- A foe's health also grows with how deep its room is. The Old Broom at the end of the first place has 1.75 times its own number ([chamber-runs.md](chamber-runs.md), "The bosses there, measured"). Halfway I count 1.35. So the Spade has about 280 × 1.6 × 1.35 = **605**.
- Two bots did about 10 damage a second there. They never use the cards they find, so people should do more. At 15 a second it lasts **40 s**; at the bots' 10 it lasts 60 s.

These are sums, not measurements. Each fight is measured with bots as it is built, and then by you.

## How a place names its mini boss

**It is there already, and needs no new data.** The mini boss names its place, not the other way round:

```
stagger = &"mini_boss"
biomes = Array[StringName]([&"graveyard"])
min_depth = 2
```

- `RunContent.mini_boss_pool(biome, depth)` finds every mini boss for a place. A new one is a new folder with that one line, and no list is edited.
- **Both runs ask the same question.** A room kind with `fill = &"mini_boss"` gets one from the pool: the world run's `lair` does it today, and the chamber run's halfway room should do the same, with no second list.
- **One place, one mini boss.** The Bound Three name the crypt and the graveyard today. The Spade's PR takes the graveyard away from them.
- **If a place has none yet,** the generator leaves its lair out today. The halfway row must do the same, or borrow the Vaults'.
- **`min_depth`** must be no deeper than the halfway row. 2 is safe in both.

**In the world run,** each place's hidden lair holds its own. A second one in the same place could later share the pool, and then chance picks.

**The room:** each of the three needs its own kind of floor: plots, driftwood, flower beds. So each brings one room, of the kind `lair` and of the halfway kind, used by both runs.

## What it costs to draw and to run

| | Loose parts | Art, in 64×64 frames | Most shots at once | Shared with others |
| --- | --- | --- | --- | --- |
| the Spade | 4: blade, shaft, rag, foot | at most 5, and 2 for the heap | about 20 | the open grave's picture, the lob, the ring |
| the Fishing Rod | 5: float, tip, shaft, reel, hook | at most 7, and 3 for the driftwood | 0 | the whip and the flail, the tide |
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
| **A heap and its grave are one:** when one breaks, the other fills | the Spade | props hear a neighbour's change (`PropTrigger`, NEIGHBOUR): data only |
| **Going under and coming up at a prop** | the Spade | fading away and coming back elsewhere (the Glimmer Cape, `RelicPlan`), but only to open floor |
| **An attack that can go wrong,** and dazes its caster: a hook in wood, a missed smack, no door left | all three | the daze, and the pause after an attack. What sets it off is new |
| **Lying still until somebody is near** | the Rake, the Topiary | planned with the gardens (CG4) |

**To check first for the Rod:** the whip stops at walls today, and strikes the first body on its line. Whether it also stops at a prop like driftwood was read in the code's notes, not tried.

## The steps

| Step | What | Needs |
| --- | --- | --- |
| **MB1** | The Spade: its body in parts, its room, its fight, its sounds, a test of the fight, measured with bots. The Bound Three leave the graveyard | your yes to the Spade |
| **MB2** | The Bound Three's health, measured before and after | nothing |
| **MB3** | The Fishing Rod | the beach's rooms (BJ4) |
| **MB4** | The Rake | the beds and the gardens' foes (CG1, CG4) |
| with the castle | The Snuffer | its plan (CS5) |

docs/STORY.md gets each one with its own PR.

## What the pictures staged

The running game drew the rooms, the light and the spells, from a throwaway copy of the open PR #1616 (for the flower beds).

| Real | Faked |
| --- | --- |
| the casts in 02, 03 and 08: the lists above, on a foe's staff | when they were cast, and where the foes stand. Nothing moves or decides yet |
| the heap stops part of the fan, as a tombstone does | it *is* a tombstone, with the heap's picture on it |
| the rows in 08 catch fire in the bed | nothing |
| the wave in 05 | the hook and its line, drawn by a script. Nobody is really pulled |
| the Last Mourner and the Castaway | the Shears, cut out of the gardens' plan's picture |
| | all three bodies: one still, rough picture each. The rooms are fight and trial rooms, not their own |

## Open questions for the owner

| # | Question | I would |
| --- | --- | --- |
| 1 | **The Spade** for the graveyard, with this idea and this look? | **Yes.** It is the first to be built |
| 2 | May the mini boss be **the Rake**, and the gardens' small Rake become a **Hoe**? | **Yes.** The joke works once |
| 3 | The beach's later list has a small fishing rod, **Long Line**. Drop it? | **Yes.** The mini boss is that idea done in full |
| 4 | May the **Bound Three** be cut to less than half of their health? | **Yes,** if they are to stand halfway in every run |
| 5 | Should a mini boss **come back** in the hidden lair of the same place, when the chamber run and the world run both have one? | **Yes.** They are different runs, so nobody meets it twice in one |
