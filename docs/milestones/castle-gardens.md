# The castle gardens

**Status: being built, since 2026-12-24.** The place and its turn in the order are decided ([third-place.md](third-place.md)). The owner's answers of 2026-12-24:

- **"Build the place now."** The trial room is no gate any more. Beds and hedges stay easy to tune.
- **Hedges: "Only the Shears".** They are solid walls until the boss snips them, which makes its fight stand out more. No spell, fire or element of a player or a small foe cuts, burns or changes one.

Everything else here is the plan's own recommendation, and holds until the owner says otherwise. The questions are at the end.

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

The pictures are on the branch `shots/claude/gardens-plan` (not for merging). What they fake is in the last section.

| Picture | Shows |
| --- | --- |
| `01_room_at_dusk.png` | a fight in a garden room |
| `02_a_flower_bed.png` | a shot before and after a bed, a foe's too, and a bed's five looks |
| `03_the_enemies.png` | the new foes in a row, beside two from today |
| `04_the_shears_whole_and_apart.png` | the boss, one staff and two |
| `05_the_shears_cutting_the_hall.png` | the boss at the hedges, four already cut |
| `06_the_rooms.png` | eight fight rooms, the rest room and the boss's hall, as small maps |

## What it is

**Night** (dusk until 2026-12-25; "He is watching", below). Hedges cut dead straight, raked gravel, lawn in stripes, and stone statues of the wizard looking wise. The staffs here still have a job, and would like you off the grass.

| Place | What you play with |
| --- | --- |
| Vaults | the room's shape |
| Graveyard | cover that you use up |
| Beach and jungle | cover that grows back, and a floor that moves |
| **Gardens** | **where you stand decides what your spell is** |

No other place changes your spell. In the gardens a plain bolt can be a fire bolt, if you stand behind the right flowers. So can the enemy's.

## The flower beds

**The rule in one sentence: a shot that crosses a flower bed takes the bed's element, on top of what it has.** It is one rule for players and foes (picture 02).

- **The shot keeps its own element.** A frost bolt through tulips is frost and fire, and sets off the reaction those two already have. The same element twice does nothing more. Two beds in a row give both.
- **It keeps what it took until it ends,** and may collect all three. It wears the flames or frost of each, and the colour of its own first element.
- **Three beds to start:** fire, frost and lightning.

### Which spells take it

The rule follows the tags of [CARRIERS.md](../CARRIERS.md), so a new carrier fits in by itself.

| Kind of spell | When it takes the element |
| --- | --- |
| Shots that fly: bolt, swap, rocket, chakram, saw, wisps | when their middle enters the bed |
| Beam | where it crosses the bed. What it hits before the bed gets nothing |
| Swings and strikes, spray, pulse, thunderbolt | when the caster stands in the bed |
| Dash | when it crosses the bed |
| Lob, skyfall, leap | never in the air, only if it lands in the bed |
| Things that stay: rune, pool, wall, field, portal, black hole, totem | if it is placed in the bed |
| A spell let go by a trigger | only if it crosses a bed itself |

### What happens to a bed

**What flies over a bed never hurts it. Only what lands in it does.** With four players shooting, a bed that every fire bolt burned would be gone in seconds. A spell lands where it touches the floor: a lob, a blast, a pool, a rune, or a bolt that hits a foe standing in the flowers.

| What lands | On an open bed | On a burnt bed | On a frozen bed |
| --- | --- | --- | --- |
| **Fire** | burns: bare soil for 12 s, then 3 s of buds, then flowers | nothing | thaws it, no more |
| **Frost** | freezes it for 6 s | nothing | freezes it for 6 s again |
| **Water** | the buds on the rim open: one square wider for 10 s | grows back at once | nothing |
| **Lightning, void, plain** | nothing | nothing | nothing |

- **Only open flowers lend.** Bare soil, buds and frozen flowers lend nothing.
- **A bed's own element never hurts it.** Fire does not burn a fire bed, frost does not freeze a frost bed.
- **Feet** bend the flowers, and they spring back. This is only how it looks.
- **Taking comes first.** A fire lob that lands in a lightning bed is fire and lightning, and then the bed burns.

So burning the bed an enemy shoots across is a real move, and so is watering the one you use. The times are first numbers.

### How you see it before you cast

- **Each element has its own flower shape,** not only its colour: a tulip with petals of flame for fire, a round daisy for frost, a kinked spike for lightning.
- **No sign stands by a bed** (the owner, 2026-12-24: "I'm not really into the element cards in the flower beds"). The flowers say it themselves (built, CG3): the tulips have petals of flame that sway a little over a warm glow, an ember rising now and then; the daisies have ice-blue tips, frost at their feet, a glint and a low mist; the spikes go from a dark foot to a near white tip and throw a small arc to their neighbour.
- **Aim across a bed,** and the flowers on your line lean and glow, and your aim mark takes the icon. Two beds in a row show two icons, the nearer first. A wall or a tall hedge ends the line; a cut hedge does not (built, CG2: `gameplay/feel/bed_aim.gd`).
- **After the bed,** the shot looks like a shot of that element: its colour, its flames, its trail.

The shape, what the flowers do and the icon on your aim mark work without seeing colour.

### What I would not do

| Other idea | Why not |
| --- | --- |
| The bed **replaces** the shot's element | It takes away what you built. Mixing makes a new spell |
| Check the aim line once, when you cast | Cheaper, but wrong for every shot that turns, bounces or comes back |
| A bed gives its element only to who **stands** in it | Everyone would stand in the flowers. A bed to shoot across makes a line, and a line can be blocked |
| Build a bed as a Field, the card | A Field's check runs on every shot, every step. It costs more and needs new native code |

## The engine work

**The surprise: the shots' hot loop does not have to change.** The sketch in third-place.md expected it would. But the two halves are already in the game.

1. **Knowing that a shot entered a new square.** Shots with an element already leave a trail on the floor, and the native code already hands back each one that enters a new 16-unit square (`ShotKernel.trail_pass`, read in `SpellStrikes`). In a room with beds, plain shots are marked for that list too. The walk goes along the shot's way in steps of 16 units, so a fast shot cannot jump over a bed.
2. **Giving a flying shot an element.** Portals and fields do it today (`CarrierKit.infuse_shot`).

So for shots that fly, a bed is one look-up on a small map of the room. The shot takes the element one step after it enters (1/60 s), so a foe right at the bed's near edge may still be hit by the plain shot. The rough version below worked this way, with the native code as it is.

| Piece | Where |
| --- | --- |
| A bed is a new ground cover, as grass and leaves are: its states, regrowing, spreading water | `content/cover/`, `gameplay/cover/` |
| "This cover lends an element", and "only what lands changes it" | `core/base/` (`CoverState`, `CoverTrigger`) |
| The map of beds, one byte a square, filled by the cover and read by the spells | `core/spells/` |
| Shots that fly | `SpellStrikes`, beside the trails |
| Beams, swings, spray, dash, lobs and things placed | a small hook each, where they already touch the floor |

**The same on every machine:** no dice, no angles, no clock. **Snapshots:** the bed's state is the cover's, and saved already. A shot's element is in its hit, and saved already. The map is worked out again after a snapshot (`rebuild_derived`).

### What it costs

Measured with a rough version of the rule for bolts, in plain GDScript with no native code. One room, six beds, on the 4-core machine this was written on. Two runs.

| Shots in the air | The beds, a step | The shots' own step, beside it | Worst single step for the beds |
| --- | --- | --- | --- |
| about 60 | 0.005 ms | 0.03 to 0.04 ms | not noted |
| about 600 | 0.03 to 0.04 ms | 0.13 to 0.16 ms | 0.5 ms |
| about 2,000 | 0.10 to 0.11 ms | 0.45 to 0.46 ms | 1.8 ms |

- **In a room without beds:** nothing runs but one check of whether the room has any. By design, not measured.
- **One thing it must do:** a shot with a new element needs new hit data. Make each kind once and use it again; the test needed four kinds. Without that, the worst step was 3 to 4 ms at 2,000 shots.
- **Not measured:** beams, swings and the rest; the flowers being drawn; the web build. CG1 measures the flowers, CG2 the beams and swings, and a playtest build the web.

**Measured as built** (CG1, `tests/benchmark/bed_cost.gd`, a slower machine than the one above; its speed differs by a third from run to run). The trial room, 24 foes; a whole step of the game, the median:

| In the air | No beds | Every flower closed | Open | No beds, every shot with a fire card |
| --- | --- | --- | --- | --- |
| about 600 bolts | 8.2 ms | 8.6 ms | 10.0 ms | 10.5 ms |
| about 2,000 bolts | 12.1 ms | 13.7 ms | 19.2 ms | 19.8 ms |
| 40 beams | 6.1 ms | 6.3 ms | 6.9 ms | not measured |
| 40 swings | 5.8 ms | 5.7 ms | 5.9 ms | not measured |

- **An open bed costs about what the elements it gives cost anyway:** shots with an element mark the floor and give their status. Only watching plain shots is new: 0.26 ms at 600, 0.8 ms at 2,000.
- **In a world without beds** the pass over the shots takes 0.005 ms.
- **On the web** (`tools/web_budget.py`, rows `1p beds web` and `1p beds off web`: one player, 12 foes): 20.8 ms a frame against 20.2 without, a step 7.8 ms in both. A dense fight of 600 shots is not measured there.

**Build the cheap part first.** Bolts and the other shots that fly are most of the play, and cost the least work. CG1 builds only them. The rest follows in CG2, once the idea has shown it is fun.

## Hedges

- **A hedge is a wall.** It stops feet and shots, and makes the long lanes.
- **Only the Shears cuts one** (the owner, 2026-12-24). Nothing a player or a small foe does changes a hedge: no hit, no fire, no water, no status, no black hole.
- **Cut, it is a low hedge,** with its clippings round it: it stops feet, but shots fly over. It stays low for the rest of the fight, and a hedge is never quite gone. The clippings on the floor may still catch fire, on their own or from a player's fire flying over, which keeps a use for fire in the Shears's last phase; the hedge itself never burns (the session's decision of 2026-12-24, not yet the owner's word; built with the fight, CG8).
- **Every room can be walked through with all its hedges tall.** A test holds this for every room.

A hedge comes in long pieces, 128x32 across, 32x128 down and a 32x32 corner, each one body and one picture, and the Shears cuts a whole piece at once. It is data of its own (`content/props/hedge/`; every piece on the same states and stats): two states, `tall` and `cut`, and the boss asks for the second. The beach's thickets are another prop, and still burn.

## Enemies

**Most of them shoot plain shots, on purpose.** The bed gives them their element, so taking the bed away makes them weaker.

Cost is how much of a fight's budget one takes.

| Enemy | Cost, health | Does | Cards | Your choice |
| --- | --- | --- | --- | --- |
| **Dibber** (new). Makes holes for bulbs | 2, 11 | Walks until a bed is between you, so its three shots arrive with that element | `plus_two bolt` | Spoil the bed (burn or freeze it), step off the line, or shoot back through it |
| **Hoe.** The melee one | 3, 14 | Walks up to you, creaks, leaps the last stretch and hacks | `pull claws` | Step aside when it creaks, or stop it on its way |
| **Watering Can** | 3, 16 | Slow shots that follow you. Waters burnt beds | `homing slow water bolt`; `slow water lob` | Break it first, or see your work undone |
| **Topiary.** A staff in a clipped bush | 4, 30 | Only a bush, until you pass it. Its ring turns shots back. Fire hurts it double | `deflect pulse` | Hold your fire when it breathes in, or go close |

Beside them today: the Cinder Rod costs 2 with 10 health, the Tomb Cudgel 4 with 30.

**From today's game,** by adding the place to their list: Storm Fork (a garden fork), Spitter (a weed), Splinter, Crypt Mite.

**What I changed from the sketch**

- **Hoe** was a small **Rake** that lay in wait. The Rake is the gardens' mini boss now ([mini-bosses.md](mini-bosses.md)), and the joke works once (the owner said yes on 2026-12-24). The Hoe keeps the place's melee foe. Its `pull` drags itself to what it hits, not you.
- **Topiary** had `deflect nova bolt`. A ring of bolts turns back only the shots that happen to meet one. `deflect pulse` turns back all of them, and you can see it coming.
- **Watering Can** has a second spell, so that watering is something it does, and you can stop it.
- **Dibber** is new: without it, no foe used the beds.

**It needs three small pieces of AI:** lie still until somebody is near (Topiary, and the mini boss Rake), stand so that a bed is between it and its target (Dibber), and pick a burnt bed to water (Watering Can).

**Fair:** the Hoe creaks for half a second before it leaps. A sleeping Topiary is told from the other bushes by one small thing: a bird's nest on the cone, a tuft that sits wrong and trembles on the elite's bush of three balls. Until it wakes, no spell seeks it: homing, chains, wisps and the like pass it over as they do a bush, so none gives it away; a shot that hits it by itself wakes it.

**How they look** (the owner, 2026-12-24): the Dibber is a bulb whose warm heart and whose petals, opening one by one, take the bed's colour when its shots will cross one, and its wind-up gathers in its bloom (its shots start at its hand, 12 px up, as every tall foe's: a shot is drawn where it hits); the Hoe a goose neck of steel with a blade for a face, which jumps as it hacks and leaves a furrow; the Watering Can an enamelled can whose water stays level in its window, a small rainbow over what it waters; the Topiary a bush clipped as the wizard himself, and as an elite a peacock whose tail opens with its ring. No shears on either: those are the boss's.

## In the world run

Since 2026-12-25 the gardens are the world run's fourth place (`content/runs/crypt.tres`), after the Lost Shore: every world holds all four, the first run's too.

- **One gets there** as to every later place: over the bridge out of an earlier boss's hall, once that boss is down, into the Gardener's Bench. The Shears is the boss, the Rake may be in a secret lair, and a pocket world opened here is one of garden rooms.
- **The last gate** opens when all four bosses are down, in the hall the last of them fell in (the owner, 2026-12-25: "opens where the last boss fell"). No gate stands in any hall before. It moves when the castle is built (the owner).
- **Its walkways** are up to 128 px long, 64 in the other places: the gardens' doorways lie deeper in, and with short ones no world with them could be made.
- **How hard:** the steps between places stay as they were (0.125 a join and 0.125 a boss down), so the first three places are as hard as before and the gardens go on by the same line: 1.75 times for a fourth place entered last at the end of a chain (1.5 at the least, where it hangs on the Vaults themselves), where the Shore was the last with 1.5. The chamber runs went on by their line too. A fight's budget is 14, as there. **The owner has not judged it.**
- **The layouts:** "hub", every place round the Old Broom's hall, is still in the list but can no longer be made: the hall has three doorways, one of them its own way in, and three places need three more. Nor can a branching world with all three there. The generator rolls another layout then. A fourth doorway alone made 1 hub in 120 worlds (tried, not kept): the places are too big to lie round one hall. The owner said "keep all layouts" ([third-place.md](third-place.md), answer 8), so what becomes of it is **an open question**: drop it, or make the places smaller.
- **How long** (four bots, `tests/bots/playtest.gd --players=4 --sturdy=1000 --grown --measure --limit=5400`; 1,000 health each, staffs grown as a person's might be; 2026-12-25; all won, nobody down):

  | Party | Whole run | Fights | After the last boss | Waiting at gather doors before that, at the most | Without those two |
  | --- | --- | --- | --- | --- | --- |
  | exploring, seed 3 | 49 min | 65 of 71 | 4.7 min | 7.2 min | 37 min |
  | exploring, seed 7 | 60 min | 74 of 82 | 5.0 min | 8.1 min | 47 min |
  | exploring, seed 5 | 70 min | 85 of 90 | 10.7 min | 6.5 min | 53 min |
  | straight for the bosses (`--direct`), seed 3 | 29 min | 31 of 71 | 3.3 min | not measured | |

  The waiting is a gather door's: bots spread out, and the door opens once every wizard of that place is there. While some wait another is always on the way, so the time is the most a party that keeps together would save. The Shears took 68 to 74 s. The bots read nothing and lose no time to dying, as people do. How long a run should be is **an open question**.
- **After the last boss** the bots of these runs walked back to the last gate, then still in the first place, and cleared what was left on the way. Since 2026-12-25 it opens where the last boss fell, so that walk is gone; the runs were not timed again.
- **Actor ids** with four players in four places, before any foe (24 worlds, seeds 0 to 23): 547 to 832 open, of 1,024. 832 is the most there can be, the last 192 being kept free of far props; four worlds reach it, and leave out some far props until ids are free. In the whole runs above 832 to 914 were open at the most.

## In the chamber runs

Since 2026-12-25 the gardens are the fourth level of `chambers` and `chambers_long` (content/runs), after the Lost Shore. `gardens_chambers` is that level alone, to walk through from a fresh start.

- **Its rows** are every level's: the Gardener's Bench (rest), three fights, a breather, the Rake, a fight, a breather, two fights, a rest room, the Shears.
- **One gets there** as to every level: the boss before it down, its door leads on.
- **Its foes** are its own four alone; a fight's budget is 14, a little under the other levels' 16, since the run was at its hardest here until the castle came after it. The scaling is the line the first three levels had, going on: 2.9 at the Shore's end, 3.55 at the Shears.
- **No prices of its own;** what the gardens have no room for (a Rune Hollow among them) is borrowed from the crypt.
- **Its two bosses** have the health a wizard of the fourth level needs: the Rake 650 (400 when the bots below played it) and 55% more for each extra player, the Shears 1,400 (1,200 when the bots below played it) and 35% more.
- **Bots play it to the end** (`tests/bots/playtest.gd --run=chambers --measure --grown`, 2026-12-25; staffs grown as a person's might be, healed as they go). With 1,000 health each, nobody fell:

  | Players | Runs won | The gardens level | The Rake's room | The Shears | A whole run |
  | --- | --- | --- | --- | --- | --- |
  | one | 2 of 2 | 6.7 to 6.9 min | 35 s | 107, 109 s | 21.6 to 22.8 min |
  | two | 3 of 3 | 5.4 to 6.4 min | 36 to 43 s | 99, 99, 144 s | 19.8 to 23.7 min |
  | four | 3 of 3 | 4.9 to 6.3 min | 31 to 38 s | 89, 97, 184 s | 20.4 to 21.2 min |

  With their own 100 health (healed, the Shears's share then 28%): one never got past the Castaway (0 of 2), two won 1 of 2, four 2 of 2, with 17 and 24 falls.
- **A start** of the run takes about 0.7 s longer than with three levels (about 2.8 to 3.5 s for the longest tick, headless, other work running beside it).
- **Taking turns with the Shore** instead, if a playtest says four levels are too long: the run's `chambers` list, one entry fewer, and `scale_depth` 35 with the curve's end 2.9 again.

## The boss: the Shears

Lore line: *Its hedges were perfect. The wizard wanted a view.*

**One long staff, sawn in two along its length** to make the handles of garden shears. It kept these gardens for years and never cut a hedge crooked. Then the wizard wanted to see the moon rise from the window, and a hedge was in the way. The Shears would not cut it. So it was thrown out, over that same hedge. It has cut its way back in, and it is still angry with the hedge (pictures 04 and 05).

**Its intro**

1. "Hold still. You are uneven."
2. "The wizard wanted a view. I had made a hedge."
3. "I will start at the top."

**What makes the fight its own: it cuts your cover, and the hall opens.** You start among tall hedges and end with nothing to hide behind: every shot flies over what is left. It never cuts the flowers, not even when angry. So the beds are what you have left.

| Phase | Health | What happens | Attacks |
| --- | --- | --- | --- |
| **1. A Light Trim** | 100 to 70% | One staff. Hedges in its way are cut low | **Snip:** two wide cuts that turn shots back, `bigger deflect katana`. **Hedge run:** it opens, draws a line, runs along it and shuts at the end, `on_expire plow dash bigger katana`. **Leaves:** a slow fan, `plus_three plus_two slow bolt` |
| **2. In Two** | 70 to 25% | The pin pops out. Left and Right fight apart, one eye each | **Throw:** each blade, in turn, `slow bigger chakram`. **Shut:** they stand on two sides of you, a thin line shows between them, and they snap together along it. Then they are stuck for 2 s: hit them |
| **3. Nothing Left Standing** | 25 to 0% | Together again, loosely. It spins once round the hall, and every hedge left is cut low | **Mow:** `reach bigger heavy scythe`. **Both blades:** `mirror slow bigger chakram`. **Clippings:** `nova slow chakram` |

**Alone** (until 2026-12-29, as the table): in phase 2 the halves take turns to throw, and the other only walks. Shut needs both. **With four:** both throw at once, and Shut picks a new target each time. A line that crosses two players is a reason to spread out.

**Harder** (the owner, 2026-12-29: "simply not very difficult. And their attacks are very slow and has too much of a delay between attacks. [...] I guess for a ranged character they are too easy"; and "bosses should hit harder"; picked: "Clearly harder"). The table above is the first design, its cards and its turns replaced by these; this is what it plays now, `content/bosses/shears/`:

- **Its shots are the hedges' own leaves** (`StaffBase.throws_leaves`): clipped, turning, silver at the edge and dark round it, so they are read on lawn, gravel and in a hedge's shade. Three figures, each always the same: an **edge** (leaves side by side, flying off a cut), a **ring** (opens round it, turned half a gap each time) and a **row** (five abreast across the hall, slow, with room to stand between two leaves; seven until 2026-12-29, but where they did not fit the outermost flew as one, their damage added).
- **No attack asks nothing of a wizard far away,** but the Nip, which is for one who comes near a half. A test holds that.

| Phase | Attacks |
| --- | --- |
| **1. A Light Trim** | **Leaves:** rings, with an edge between them. **Snip:** a cut, its edge flying on, a ring behind it. **Hedge run:** along its line, a ring, then a Snip from where it stopped, stuck 1.2 s. **Flicks** (a party only) |
| **2. In Two** | The halves go to the two ends of the hall (`AIProfile.rest_at`, the half's across the room), each with the same attacks at its own time, so what they throw crosses: **Teeth and Leaves:** rows and rings by turns. **Throw:** two blades out of rings. **Shut:** from 230 px on either side, a ring, then a Nip from where they met, stuck 1 s. **Nip** within 120 px. **Flicks** (a party only), after a thrown blade |
| **3. Nothing Left Standing** | Always two things at once: **Whirl:** rings and rows. **Mow**, **Clippings** and **Snip with its edge**, each out of rings. **Both blades** through rings and rows. **Flicks** (a party only), then both blades |

- **How hard a hit is:** set for the fourth place of a run (a boss's damage goes up by place, 1.7 times there): a leaf about a tenth of a wizard's 100 health, a thrown blade 15 to 18, a Snip or a Nip 20, what is seen coming from far (the Hedge run, Shut, the Mow) 30.
- **Its health** is 1,400 (1,200 before), so the fight stays about as long though it now stays where it can be shot.
- **Its body** puts more behind a cut: drawn back farther, held still longer before it strikes, thrown farther and jarred harder; its blades open wider.
- **With more players** each half goes for another one (`AIProfile.parts_targets`), and in the last phase each attack turns to whom it aimed at longest ago (`turns`).
- **Flicks, for two players or more** (`AttackPlan.players_least`, 2026-12-29): one attack that aims at a different player with each staff, one as the last has left: four short edges of leaves in phase 1, three of them and both blades in phase 3, and from each half a thrown blade and two edges, then a ring for all. A leaf of it is as strong as a Snip's edge. One aim among four left each of them aimed at a fifth of the time, where one alone is most of it, and what is aimed is what hits a wizard far away.
- **One player alone** (2026-12-29): since the halves never go for each other (`Actor.fights_beside`), both go for whoever is alone, which was too much. So they take turns at one player: while one makes a big attack, the other waits, or nips whoever comes near it. Shut, which they make together, comes at least 9 s apart for one player (`AttackPlan.players_most`). A party meets both at once. Alone, a far player loses 1.2 bars in a fight (0.3 to 2.9), one of four 0.7 (0.1 to 1.7), eight fights with each of two staffs; the table below is older.
- **No limit, but every blow is warned** (the owner, 2026-12-29: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay"). What one cast may cost has no ceiling any more. Instead the aim stands from the first tick of a warning (`aim_lock` over its longest wind-up), and whoever walks from then on is out of every single blow, from 65 px off; nearer, it may well hit. The cut at the end of the Hedge run and of Shut showed in no warning: now the body stops first, and a cut with a warning of its own follows.
- **Nothing of the hall silences it** (2026-12-29): a heap of clippings lies too low to stop a shot (one by its resting place ate every ring, up to 10 s long), and a half's thrown blade cuts the hedges it is behind. A player's fire flies on over a heap too, and lights it as it passes (a hammer's blow or a beam's middle does not).
- **There is a way out of every attack aimed once,** by walking or with one dash (a card, which not every player has), from wherever a player stands as it begins, the aim standing for the last half second (`tests/support/attack_ways.gd`).
- **It stays in the picture:** at most 20 px over the lowest wizard's feet (`most_below`).
- **Its thrown blades** are drawn whole, with a white edge and a dark rim, as every enemy's chakram in flight (`StandInView.ring_foe`): what hurts most is seen best.
- **Measured** (the far player's measure, `far_fights.gd`, a change of its own): a player who keeps 235 px away with a strong staff, eight fights, hits as at the fourth place.

  | | Alone, before | Alone, now | Four, before | Four, now |
  | --- | --- | --- | --- | --- |
  | A fight | 71 s | 74 s | 48 s | 56 s |
  | Nothing to dodge (quiet) | 76% | 44% | 86% | 40% |
  | in phases 1, 2, 3 | 54, 87, 80% | 47, 54, 30% | 86, 94, 77% | 46, 44, 30% |
  | The longest quiet | 20.4 s | 4.0 s | 19.9 s | 4.7 s |
  | From one attack to the next | 1.00 s | 0.22 s | 1.07 s | 0.40 s |
  | Wind-ups | 1.02 s | 0.60 s | 1.04 s | 0.60 s |
  | Health each lost a minute | 12 | 104 | 2 | 83 |
  | in phases 1, 2, 3 | 21, 15, 0 | 76, 69, 168 | 1, 0, 7 | 47, 79, 122 |

  That bot also dashed without looking. One that dashes only where it sees a free place lost 69 a minute alone and 29 each with four, one that never dashes 104 and 33.

  The change of phase (2.7 and 3.3 s, always quiet) is in it. The wizard himself takes 412 a minute from the same player.

  Filled again the same day (phase 1, a party), by the neutral measure, damage by place on: eight seeds, two staffs (Lance, Seeker), a dash only to a free place. Bars are what each lost in the whole fight.

  | | Alone, before | Alone, now | Four, before | Four, now |
  | --- | --- | --- | --- | --- |
  | Bars lost, mean (range) | 1.5 (0.1-4.5) | 1.1 (0.0-2.3) | 0.3 (0.0-0.8) | 0.7 (0.1-1.5) |
  | Lance, Seeker | 2.6, 0.4 | 1.6, 0.6 | 0.5, 0.15 | 1.0, 0.35 |
  | Quiet | 40% | 41% | 45% | 42% |
  | in phases 1, 2, 3 | 49, 45, 25% | 45, 47, 29% | 53, 48, 36% | 39, 47, 38% |
  | The longest quiet | 6.1 s | 4.1 s | 6.5 s | 5.6 s |
  | From one attack to the next | 0.22 s | 0.18 s | 0.60 s | 0.17 s |
  | A fight | 74 s | 68 s | 55 s | 55 s |

**Its end.** The pin drops and rolls away. Both blades fall point down in the lawn and stand there, dead straight. Behind them is the castle before a huge moon. It is a good view.

**As built** (`content/bosses/shears/`, its hall `content/rooms/gardens/boss_shears/`, the run `shears_trial`): the look is the Closed Leaf (the owner's pick): shut, one staff and one big leaf of steel, which splits from top to bottom to snip.

- **Health:** 1,400, plus 35% for each extra player (1,200 until 2026-12-29; 800 and 75% until the gardens joined the chamber runs, 2026-12-25). Bots' damage grows far less than their number: about 37, 54 and 77 a second for one, two and four. Phases at 70% and 25%.
- **Openings:** 1.2 s stuck after a Hedge run, 1 s after a Shut (1.5 and 2 s until 2026-12-29).
- **Phase 2:** the halves share one bar. The game's rule that a shot hits whatever it meets holds for them too: a wizard between them can make them cut each other.
- **Phase 3:** the whirl cuts every hedge, the clippings fall in heaps, and one of them catches fire every 2.2 s: smoke first, then flames. A hedge never burns.
- **The hedges** go down only by its blades and the edge of leaves a Snip throws on, so a wizard can lure it into cutting a way.
- **The split:** it strains against its pin, its eyes on each other; the pin springs out and lies in the gravel till the end; a line of light runs down from the points and it tears along it; both halves hop for their balance and blink.
- **How long it lasts** in a whole run: "In the chamber runs", above. Before, at 800 health: bots that read the lanes, six seeds each (21-26, 2026-12-25), each with its ready-made staff in hand: one: won 3 of 6, in 43 to 82 s (60 on average, 69 with the lost ones); two: won 6 of 6, in 62 to 173 s (108 on average); four: won 6 of 6, in 57 to 116 s (85 on average). Nowhere behind a hedge is safe: a wizard held still at eight such places was hit first within 2.5 to 10.4 s.
- **The view:** as the last hedges fall, the castle comes up behind them before a huge moon (`content/props/castle_view/`; the owner, 2026-12-25: "A huge moon over the castle", in place of the sunset), and is still there at its end.
- **Its sounds** (`content/bosses/shears/sounds/`, a recipe each): two blades shutting on one bright note, D, and everything else round it. A wind-up is held until its blow: the pin ticking as the blades part, a lower strain before a run or a Shut, leaves gathering, one blade drawn back for a Nip or a Throw, air cut round and round for the Mow, and blades chattering for Both blades and Clippings. When it splits, the pin flies up, tinkles down on the gravel, and the two halves ring a half step apart; whole again, they shut on one D. A cut hedge lands softly under it (`hedge_lands`, at most one in 0.1 s).
- **Its music** (`audio/music/boss_shears/`, `content/bosses/shears/music.tres`) is the gardens' own minuet, loud, level and cut on the beat. While it is one staff the tune is in one piece; in two, the same tune is dealt out a note each, a clarinet far left and a bassoon far right, their blades a half step apart; whole again, the tune is back with strings running, drums, trombones and voices.

**What it is built from**

| Piece | From |
| --- | --- |
| Two bodies in one fight, taking turns | the plan for two bosses ([boss-duo.md](boss-duo.md)) |
| A phase that sets the room's props ("all hedges low") | PR #1604, merged |
| One health bar for two bodies | **new, small** |
| An attack that cuts the props it meets | **new, small** |
| The front that stops shots (PR #1604) | not used. The Shears turns shots back with the Deflect card |

## Rooms

Eight fight rooms, each with one idea (picture 06):

| Room | Its idea |
| --- | --- |
| **The Long Walk** | One long lane with two beds right across it. Teaches the rule |
| **The Crossing** | A statue in the middle, and a bed on each way in |
| **The Small Maze** | Tall hedges: walk round, and find the lane that has a line of fire |
| **The Avenue** | A lane between four ranks of bushes to the wizard's statue. Two of the bushes are Topiaries |
| **The Kitchen Garden** | Many small beds in rows: line up two and get both |
| **The Knot** | Low hedges only: every shot passes, no feet do |
| **The Blind Corner** | Tall hedges hide what is next, and Rakes lie in the gravel |
| **The Round Pond** | Water in the middle: shots cross it, feet go round |

- **The rest room, the Gardener's Bench:** a lamp, a bench, and one of each bed to try your staff on in peace.
- **The boss's hall, the Great Lawn:** tall hedges on every side. Behind the ones to the north is the view.
- **Statues** of the wizard stop everything and cannot be broken. Each one is a little more flattering than the last.
- **The fountain room** is the first special room of its own: a stone wizard pouring water from a hat.
- **The rest** (built with CG5): a potting shed as the shop, a Spellmerger, a challenge, three treasure rooms and two secret ones, each as big and with the same doorways as the Graveyard's.
- **No two rooms have one outline** (the orchestrating session, 2026-12-25): a round end, a cut corner, a step in the edge.
- **One small untidy thing in each room**, the garden forgotten for a while: a fallen pot, a rake left lying, a hedge half clipped with the ladder still by it, weeds in a corner. Nobody has kept it since the Shears was thrown out.

How many rooms a run gets here is still decided after the playtest, for all places at once.

## Look, light and sound

- **Look.** Straight lines everywhere, unlike every place before. Three quiet materials: striped lawn, raked gravel, dark hedge. The flowers are the only strong colours on the ground, so you find them at once.
- **Light.** Night, since 2026-12-25 ("He is watching", below; before that a low sun). The moon stands in the west: long shadows to the east, painted into the room's floor (a hedge's is drawn live and shortens as it is cut). The room is dim (`ambient` 0.6), and the lamps along the walks, the beds and the castle's windows truly light the ground round them. **Shots must stay the brightest thing.** The lawn is dark, so this is easier than on the beach. CG1 tests every element over every bed.
- **Moving things.** Flowers sway, petals lift when a shot passes, moths circle the lamps, leaves fall from a cut hedge.
- **Music** (built: `audio/music/gardens_rooms/`, played by a room that names `content/rooms/gardens/gardens_music.tres`). Written as a score and made by the game's own tool (`tools/sound.py`). A slow, polite minuet in G minor: a small music box and plucked strings, a little too neat, over a bass that sinks by half steps. Once in every round the dance stops for eight bars, and what is under the lawn is heard. A fight adds low strings, drums, horns and a ticking snip on the beat. The Shears has its own ("As built", above).
- **Sounds,** from the game's own sound recipes: gravel, snips, a creak before a Hoe leaps, a soft chime when a shot takes an element, one for each element. Evening insects behind it all. Built: the evening (`content/rooms/gardens/gardens_ambience.tres`): crickets and the flowers' faint hum all the time, and now and then gravel raked, shears clipping behind a hedge, and drops of water. The foes' own (each in its folder's `sounds/`): the Hoe creaks, springs and bites, the Can tips, spurts and pours, the Dibber's flower opens a note a petal, the Topiary bristles and sheds. A shot that takes a bed's element chimes softly, a chime for each element (`lent_chime` of `ElementBase`), at most one in 0.2 s.

Nothing comes from other files or other games.

### He is watching

**Decided 2026-12-25.** The owner: "the garden look extremely bland". Of three pictures they picked "He is watching", with both extras asked about: "An overgrown corner in each room" and "The wizard's shadow moves". It takes the place of the dusk and the low sun of CG3.

**A moonlit garden kept too perfectly, with the castle's tall lit windows lying across the lawn, and in one of them the wizard's own shadow.** How each part is laid: content/rooms/README.md, "The castle gardens".

- **The materials.** Blue-green lawn, slate gravel in raked furrows, and yew: dark blue-green, moonlight only on its edges. Yew, Moonlight and Slate are rows of their own in the palette ([STYLE.md](../STYLE.md)). The flowers are still the only strong colours on the ground.
- **Hedges are cut like battlements,** and low ones shallower. The Shears cuts them as before.
- **The castle's own wall** stands along the north edge of every room, with its towers and lit windows; but not of the Shears's hall, where the castle itself comes up at the end.
- **The windows** lie across the ground, two to four in a fight room, one or two in a small one, placed by hand: the biggest where the walks lead.
- **The wizard's shadow** stands in one of them in six of the twenty rooms (and in the trial room): the Long Walk, the Knot, the Corner, the Rake's lawn, the Shears's hall and one treasure room. So he is met now and then, and never twice in a room. Mostly he only stands there. Every 12 to 28 seconds he turns his head, leans closer, or walks off and leaves the window empty for a while. It is drawn only: he sees nothing, and no rule of the game knows of him.
- **One neglected corner in each room:** high grass, thorns, ivy, and often a lamp that has gone out. It creeps out of its corner along the edges, uneven, over the gravel and round the lamp, and thins out into the mown lawn, in a shape of its own in each room (the owner, 2026-12-25: "Yes, with wilder corners"). It stops nobody and hides nobody: bodies walk over it, and it lies on no flower bed and at no doorway.
- **He comes to watch, and is gone during the ambush** (the owner's picks, 2026-12-26): on the Rake's lawn and in the Shears's hall his window is empty until the boss wakes; then he walks up to the glass and watches the fight. Whenever the Rake lies hidden in the grass he walks off, and his window is empty until it is up again: a quiet hint that something is wrong. Which side he leaves by says nothing of where it lies.
- **The Rake's lawn** (the owner's pick, 2026-12-25: "corners and statue"): the loose hedge bars are four L-shaped corners, and the wizard's statue stands between two lamps at the far end.

## The steps

A session each.

| Step | What | Needs |
| --- | --- | --- |
| **CG1** (built: developer menu, Tools, Trial runs, "The gardens' trial") | The bed rule for shots that fly, three beds, and one hedge, in a test room with rough art. Every element over every bed. Measured | nothing |
| **CG2** (built) | The glow on your aim line (the rule for beams, swings, spray, dash, lobs and things placed came with CG1) | CG1 |
| **CG3** (built: "The gardens' trial" dressed, and a first fight room, `gardens_crossing`) | The art: lawn, gravel, hedges, beds, statues, lamps, bushes; the light at dusk: the sun still up, the lamps already lit (picked from two pictures, 2026-12-24; night since 2026-12-25, "He is watching"). How a room is dressed: content/rooms/README.md, "The castle gardens" | CG1 |
| **CG4** | Dibber, Hoe, Watering Can and Topiary, with the three pieces of AI. Built first (2026-12-25): what stops feet and what stops shots are one question for every prop, by its state (`PropState.blocks`, `hittable`), so a foe shoots across the pond, a low wall, a cut hedge and a bed and takes none for cover | CG1 |
| **CG5** (built; since 2026-12-25 the fourth level of the chamber runs, the last until the wizard's castle came after it on 2026-12-27, "In the chamber runs" below; and the fourth place of the world run, "In the world run") | Eight fight rooms, a rest room, a fountain, the boss's hall; the test that every room can be walked through; the place in every run | CG3, CG4, and the beach in every run (BJ4) |
| **CG6** | The Shears's body and look, for you to review alone | nothing |
| **CG7** | The two new pieces for the boss | PR #1604 and the duo's shared pieces |
| **CG8** | The fight, its entrance, intro and end | CG5, CG6, CG7 |
| **CG9** | Music, sounds, evening air; docs/STORY.md | CG8 |
| **CG10** | A playtest and tuning with you; the benchmark | CG9 |

CG1 and CG6 can start side by side: the Shears is a boss with or without the beds.

## Open questions for the owner

| # | Question | I would |
| --- | --- | --- |
| 1 | A shot with its own element crosses a bed: does it get **both**, or does the bed's **replace** it? | **Both.** It makes new spells, and never takes away what you built |
| 2 | Bosses are staffs that were thrown out. May the **small foes** here still have a job? | **Yes.** They guard the way to the castle, and it is funnier. The Shears is the one that lost its job |
| 3 | May players **cut the hedges**, or only the Shears? | **Answered 2026-12-24: "Only the Shears"** |
| 4 | A **void bed** from the start? | **Later.** Three are enough to learn, and dark flowers are the hardest to see at dusk |
| 5 | When the Shears is in two: **one health bar**, or one each? | **One.** You can hit whichever is near, and nobody has to count |
| 6 | May the **front door of the castle** show in the Shears's end, or should the castle stay hidden until you get there? | **Show it.** It is the first time you see where you are going |
| 7 | With no hedges to grow, is mending burnt beds **enough for the Watering Can**? | **Give it one thing more:** with no burnt bed near, it waters an open one, whose rim then opens for 10 s, one square wider all round (the bed's own rule already). Nothing new to build but which bed it picks. Going ahead so since 2026-12-24 (the session's decision, not yet the owner's word) |

## What was checked, and what the pictures staged

- **Every card list** here was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.
- **The rule** in picture 02 really runs, in a rough version, for bolts only.
- **The times** in "What it costs" are measured. All other numbers are guesses to start from.

The running game drew pictures 01 to 05, from a throwaway copy. A script drew the first-draft art, placed the foes, which stand still, and told them when to cast.

| Picture | Faked |
| --- | --- |
| `01_room_at_dusk.png` | the long shadows are painted on the floor |
| `02_a_flower_bed.png` | enlarged; the bed's five looks are drawings, not states |
| `03_the_enemies.png` | nobody fights; both looks of the Rake (now a mini boss) and the Topiary are separate foes |
| `04_the_shears_whole_and_apart.png` | the halves are two still foes |
| `05_the_shears_cutting_the_hall.png` | the flying leaves are a still picture, the cut hedges were placed cut, and no part of the fight is built |
| `06_the_rooms.png` | drawn by a script, not the game. No room is built or walked |
