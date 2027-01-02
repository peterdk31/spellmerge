# New enemies for the crypt: seven staffs, each with one trick

**Status (2027-01-02): built, and all seven are in the crypt's fights.** What the owner said is in quotes; the rest is Claude's. "As they came in" below has the numbers the game plays by; those further down are the mockup's and the plan's, kept for the reasons.

## The owner's words (2027-01-02)

- **"Let's design some new enemies"**, the crypt first. Its enemies also fight elsewhere.
- Chosen: more to react to. "Each has one clear trick with its own answer, so you play differently when it's in the room."
- On a corkscrew, a bell-ringer, a censer, a spyglass and a divining rod: **"Don't make them that thematic"**. So all of them are plain wizards' staffs, told apart by the shape of the head, the colour, and how they move and cast.
- On the first list: **"Also some of them could use some of the new modifier cards like "fence" with some infusions."** So three more came after the first six, and get their trick from a modifier and an element: Brand Stave, Tide Rod and Hoar Stave.
- Chosen from nine, by the question selector: **Brand Stave, Hoar Stave, Tide Rod, Whirl Rod, Glare Rod, Twain Staff and Root Stave**.
- On a dash through a fence: **"Keep it as it is"**. The card does not change.
- On the order: **"All at once"**: "Built side by side and put in together, so you meet them all in the same build."
- The Hoar Stave's totem is planted farther from it, so that the two never overlap (in the option the owner chose).
- Standing rules on looks: **"it should still resemble a staff that a wizard could hold"** (2026-12-24), and no body that would **"simply look like AI generated art"** (2026-12-25).

## The seven at a glance

| | Head | Trick | Answer | Health | Speed | Cost | From depth |
|---|---|---|---|---|---|---|---|
| **Brand Stave** | A burning iron crossbar with a red-hot point at each end | Three slow shots joined by a line of fire sweep the room | Get round its end, or let a pillar or a wall break it | 14 | 32 | 4 | 1 |
| **Tide Rod** | A blue-green orb with a yellow bolt in it | Wets the floor under you, then lightning falls on the puddle | Get out of the water, not only from under the bolt | 13 | 36 | 4 | 1 |
| **Hoar Stave** | A fan of five ice shards | Plants a totem, a frozen copy of itself, that shoots for it | Knock the totem over: any three hits | 14 | 34 | 3 | 0 |
| **Whirl Rod** | A toothed wheel | Its wheel rolls at you, then along the wall | Step aside, and keep off the walls | 14 | 38 | 3 | 0 |
| **Glare Rod** | A tall cut stone, pointed at both ends | A beam that follows you slowly | Keep walking one way, past its friends | 10 | 32 | 4 | 1 |
| **Twain Staff** | Two hooks in an S, half red, half grey | Trades places with you | Step aside, or let it trade and then hit it | 12 | 42 | 3 | 1 |
| **Root Stave** | A crown of crooked roots | Digs under and comes up at your feet | Walk away till it comes up short | 16 | 34 | 3 | 1 |

The crypt's nine today, to compare (health / speed / cost / from depth): Crypt Mite 4/70/1/0, Splinter 6/60/2/0, Bone Scepter 9/30/4/2, Cinder Rod 10/45/2/0, Rime Crook 10/40/3/1, Spitter 11/40/3/1, Storm Fork 12/35/3/1, Bone Husk 20/30/2/0, Tomb Cudgel 30/0/4/2. A wizard walks at 90.

The first three use cards no ordinary enemy has today: `fence` and `broadside`, `spill`, and `totem`. The other four use carriers none has: Saw, Beam, Swap and Burrow. Bosses use Fence, Broadside, Saw and Beam.

## As they came in

All seven together, as the owner asked ("All at once"). Changed from the plan after measuring:

| | Cost | From row | Most in a room | Changed from the plan |
|---|---|---|---|---|
| **Whirl Rod** | 4 | 3 | 2 | dearer, later, at most two |
| **Twain Staff** | 2 | 3 | 1 | cheaper, later |
| **Root Stave** | 4 | 4 | 1 | dearer, later, at most one |
| **Brand Stave** | 5 | 5 | 1 | dearer, later |
| **Tide Rod** | 4 | 5 | 1 | later |
| **Glare Rod** | 4 | 5 | 1 | later |
| **Hoar Stave** | 5 | 6 | 1 | dearer, later, at most one; its totem hits for 0.6 of a plain shot in place of 0.9 |

- **No more than two different ones in a room,** and so in a wave: `EnemyBase.has_trick` on each, `RoomFill.MOST_TRICKS`.
- **Rows 0 to 2 are as they were.** A beginner clears about 5 of the crypt's rooms, and learns to play in those.
- **Where they are met.** In the chamber run rows 4, 7 and 10 are rooms of rest and row 5 is the mini boss. So its fights bring the Whirl Rod and the Twain Staff in row 3, and all seven in rows 6, 8 and 9, each in a quarter to a third of the rooms. The open world's crypt has fights in every row.
- **Coins.** Dearer foes make a room hold about one fewer, and rooms past the mini boss would have paid 12 % fewer coins. So the six that cost 4 or 5 carry 3 to 5 each, and a room pays what it did (the Twain Staff 2 to 3, as the plan had for all). With that a player who steers gets the build as often as before (300 seeds: 91 % before, 88 ± 2 % after) and ends with the same coins (1046, 1048). The measures of the beginner's first runs below are from before this change, which can only help.
- **Why the Hoar Stave hits for less.** Its cost alone did not do it: each did 7 to 10 health to a beginner at any cost, where the worst of the old ones, the Cinder Rod, does about 3.6. Now it does about 6. Both bots leave its totem standing, so a person who breaks it loses less.

**How hard the crypt is, before and after,** the same seeds:

| | Before | After | |
|---|---|---|---|
| A beginner's first run, rooms cleared (96 runs, `tools/first_playthrough.py first 96`) | 5.5 | 5.9 | 0.3 more (from 0.2 fewer to 0.9 more): not harder |
| The same beginner's hands in one fight filled and as hard as row 4, 7 or 10 would be, its staffs always the same (72 fights): health lost | 8.5 | 11.8 | 3.3 more (0.5 to 6.1) |
| The good bot in such a fight (48): health lost | 2.6 | 3.7 | 1.0 more (0.4 less to 2.4 more): can't be told apart |
| ... and how long it took | 17.5 s | 17.5 s | the same |
| Four good bots in such a fight (30): health lost to foes, all four together | 2.9 | 2.3 | 0.6 less (2.7 less to 1.4 more) |
| ... and how long it took | 11.4 s | 10.2 s | 1.2 s shorter (0.5 to 2.0) |

- So a beginner's runs are no shorter, but one fight with the seven in it costs them some 3 health of 100 more. Most of that is the Root Stave's burst (4 each) and the Hoar Stave's totem (6), and both punish a bot that does not do what the answer asks.
- **What it costs to draw:** a full room of 16 foes, a quarter of them new, takes 0.73 ms of looks a frame where the old ones alone take 0.65 (`tests/benchmark/looks_cost.gd --enemies=16`, the kinds named by `--of`, the median of three runs each); 16 of the seven alone take 0.87, for they have more loose parts.

**Three against the good bot** (`tests/bots/enemy_duels.gd`, health lost): Root Stave 14.0, Hoar Stave 10.8 (16.1 before), Brand Stave 5.7, Whirl Rod 5.4, Glare Rod 2.7, Tide Rod 1.2, Twain Staff 0.1; the Rime Crook 2.5 and the Storm Fork 1.9, at cost 3. No room has three of any of them.

**The benchmarks' lists** (`CRYPT` in `foe_cost_runner.gd`, `STRAYS` in `looks_cost.gd`, the one in `ai_step.gd`) stay without the seven, so that their numbers can be held against the older ones.

**Left as it is: the Glare Rod's beam leaves its shaft, not its stone.** `hand_offset` on its body lifts it to the stone with data alone, but then it really starts up there and passes over friends who stand close by, which is half its trick (its test fails at 24 and at 34 px). To draw it from the stone and hit from the shaft, a beam's look would need a lift of its own, as a wind-up has (`BodyView.cast_rise`): engine work.

## The candidates

Each hurts its friends too, as every spell does. All seven open themselves after the trick with an opening that exists already (`AttackOpening`): they stand still and take half as much damage again.

### Brand Stave

- **Trick.** It sends three slow shots across the room side by side, with a line of fire burning between them. Whatever the line sweeps over catches fire, its friends too.
- **Tell.** The crossbar flares up for 1 s while it aims at you. Then the line comes, about 104 px wide. It starts faster than you walk and slows down on its way: from 170 px away it takes 1.5 s to reach you.
- **Answer.** Walk round its end, and start early: up close there is no time. The gaps between the shots are the trap, as that is where the fire is. A pillar or a wall that stops one of the shots takes that part of the line with it, and a Wall card stopped the whole of it. So does a body the shot runs into. You can't shoot an end down, as shots don't hit shots. Dash doesn't spare you either: of three dashes through the line two were burned, and the third slipped by while the line had just struck a mite (it strikes every 0.3 s). Leap goes over it unharmed.
- **Weak moment.** 2.2 s slumped over, while the line is still on its way.
- **Cards.** `fence`, `broadside` three times, `plus_two`, `slow`, `fire`, `bolt`. Crossing the line did 2.5 and set the wizard alight, 8.5 in all. It burned a Crypt Mite to death on the way.
- **Missing.** Nothing in AI or engine. Small. Its fire also set two pillars alight: pretty, but to be watched in a room with much to burn.

### Tide Rod

- **Trick.** It throws a big drop of water that leaves a puddle under you. About a second later lightning falls on the same spot, and everybody who still stands in the water is shocked.
- **Tell.** 0.8 s of wind-up, then the drop's landing mark, then the wet floor itself: the puddle is the warning, and shows just how far the lightning will reach.
- **Answer.** Leave the water at once. Stepping aside by a little isn't enough, as the whole puddle is live. Or lead it so that the drop lands among its friends.
- **Weak moment.** 2.6 s bent over, which begins just before the lightning falls. Get out first, then shoot.
- **Cards.** One cast: `on_expire`, `spill`, `water`, `lob`, `skyfall`, `spill`, `lightning`, `bolt`. The drop did 4.8; a wizard who stayed in the puddle took two shocks of 9 more.
- **To watch.** A puddle lies for 12 s, so two or three of them fill a small room with water, and any lightning wakes all of it. One in a room at most.
- **Missing.** Nothing in AI or engine. Small.

### Hoar Stave

- **Trick.** It plants a totem some 44 px ahead of itself, a frozen copy of its own head on a post, which shoots frost at you for 4 s. Three hits in a row freeze you.
- **Tell.** 0.8 s of wind-up, then the totem rises in a flash. Its shots come one about every 0.4 s and slow down as they fly, so there is time to step out of their way.
- **Answer.** Hit the totem three times; how hard doesn't matter. Or keep walking until it crumbles.
- **Weak moment.** 4.2 s, as long as its totem can stand: it does nothing but lean there. Break the totem first and the rest of the time is yours.
- **Cards.** `totem`, `slow`, `frost`, `bolt`, at nine tenths of the damage; 4.5 a shot. In the clip the knocked-back totem also shot its own maker once.
- **Missing.** Nothing in AI or engine: `staff_reach` 28 on its body plants the totem that far out (in the clips it was 0, and the two overlapped). Pushed back onto its maker the totem can still touch it, as one hit moves it 7 px. Small.

### Whirl Rod

- **Trick.** It throws the wheel off its own head. The wheel rolls through whoever is in its way, and runs on along the wall when it meets one.
- **Tell.** The wheel spins up for 0.8 s while the floor shows how wide it will roll. Then it rolls for up to 3.8 s, somewhat faster than a wizard walks.
- **Answer.** Step out of the lane rather than run ahead of it, and stay off the wall it is heading for.
- **Weak moment.** 2.3 s as a bare stick, until the wheel has grown back.
- **Cards.** `reach`, `bigger`, `saw`. In the clip it cut a wizard who stood still three times, for 2.6 each.
- **Missing.** Nothing in AI or engine. It is data, art and sound: small.

### Glare Rod

- **Trick.** It burns a beam across the room, through two bodies and into a third. While it burns the beam turns slowly after you, slower than you walk at the distance it keeps.
- **Tell.** The line on the floor follows you for 0.8 s, then stands still for 0.5 s. Then it burns for 1.2 s.
- **Answer.** Wait for the line to stop, then walk on in one direction. Turning back walks you into it. Pass behind its friends and the beam burns them.
- **Weak moment.** 1.8 s dimmed and bent over.
- **Cards.** `pierce`, `pierce`, `bigger`, `beam`, held. Without `pierce` a beam stops at the first body, and the trick with its friends would be lost. Each hit does 2.1; a wizard who stood still the whole time was hit twelve times, for 25. That is a lot, and the first number to tune.
- **Missing.** Its line on the floor gets a colour of its own, as beside the Whirl Rod's the two look the same. The slow turn is there (`AttackPlan.drags`). Small.

### Twain Staff

- **Trick.** It trades places with whatever its spark hits. You are suddenly among its friends, and it is where you stood.
- **Tell.** It leans back and glows for 0.9 s, and stops aiming for the last 0.25 s. The spark is quick, so the lean is the warning.
- **Answer.** Step aside. Or stand where you want it to be, and let it: the trade itself does only 1 damage.
- **Weak moment.** 1.9 s whirling dizzily, wherever it has landed.
- **Cards.** `swap`. It trades with its own friends as well, if one stands between you.
- **Missing.** Both are built. A line on the floor for Swap, as the other spells have: small (the Swap carrier doesn't say how far it reaches, so none is drawn today). And the wish to stand among its friends before it casts: medium, in the AI. Without that the trap is only sometimes a trap.

### Root Stave

- **Trick.** It digs itself under the floor and comes after you as a moving ridge of earth. It bursts up where you stand.
- **Tell.** It shakes for 0.7 s and digs in for 0.25 s. Then you see the ridge come, for up to 2 s, at about half your speed.
- **Answer.** Walk away from it and it comes up short. Standing still to shoot is what it punishes.
- **Weak moment.** 2.2 s stuck in the floor, tugging.
- **Cards.** `slow`, `burrow`; 8 damage. With `burrow` alone it is faster than a wizard, and bursts with no further warning. That isn't fair.
- **Missing.** Two small faults are mended with it. Nobody has met either, as no ordinary enemy burrows today; the clip ran with a one-line patch for each.
  - An ordinary enemy lets go of its burrow after about 0.2 s. It thinks only every few ticks, and the button it holds is cleared every tick underground (`FadeAway.step`, `AI.think`).
  - It is drawn standing while it digs. `SinkLook` leaves alone any body with loose parts, as a boss's bury themselves; a living staff's don't.

## Not built

- **Rune Stave** (stones that lie down as runes): their smoke hides the very runes you are to look for.
- **Hush Staff** (a field that holds every shot, then lets all go): the hardest to understand at first sight, and its volley hits for 20.
- **Bell** (a bell you ring over its friends): a struck bell hurts the foes of whoever cast it (`bell.gd`, `_ring`), so it would hurt you and none of them.

## Building them

Seven sessions side by side, one enemy and one PR each; an eighth puts them together. For a session that has read nothing else: read this section, your enemy's part above, `content/enemies/README.md`, and "Loose parts" in `docs/milestones/enemy-looks.md`.

**Where it starts.** All of it is on the branch `shots/claude/crypt-enemies` (never merged; `git fetch origin shots/claude/crypt-enemies`, then `git show FETCH_HEAD:script/<id>.py`):

- `script/<id>.py`: the body's drawing code. Copy it to `tools/enemy_parts/<id>.py` as it is; the file is found by itself.
- `script/<id>/<id>.tres` and `<id>.tscn`: the enemy as it ran: staff, cards, profile, `AttackPlan`, `AttackOpening`, manner, springs of its parts, stances, face and glow. Copy both to `content/enemies/<id>/`. Write its `assets.json` yourself, with what the drawing says (copy the Rime Crook's shape).
- Then `python3 tools/enemy_art.py <id>` writes its parts' pictures and `places.json`, and an import makes the `.import` files.
- `<id>_clip.png` is how it should play, `script/mock_foes.gd` how the clip was made (`film_<id>`).

Changed since the clips, because the enemies' shared tests asked for it: wider hitboxes for the Brand Stave (14.5), Twain Staff (14), Root Stave (13.5) and Hoar Stave (13), as a body may be drawn at most 35 % wider than it is hit; lighter glows for the Hoar Stave, Tide Rod and Root Stave, as a wind-up must be as bright as the plain flash; and the Hoar Stave's `staff_reach`. So all seven together pass `test_enemy_data.gd`, `test_loose_parts.gd` (with the mend below), `test_shared_pages.gd` and `test_world_pinned.gd`. Not run with them: the long determinism and snapshot tests.

**Each landed switched off:** `min_depth = 32`, deeper than any map, so no run meets it, `biomes = [&"crypt"]` alone. The eighth session set the depths for all seven at once ("As they came in"). Only the benchmark of a mixed crowd (`bench/biome_frames_runner.gd`, `--mixed`) takes them from the day they land, so its numbers before and after are not the same crowd.

**What each still needs:**

| | `most_in_room` | Coins | Its own work |
|---|---|---|---|
| Brand Stave | 1 | 2 to 3 | Keep an eye on how much of a room it sets alight |
| Hoar Stave | 0 | 2 to 3 | Something that marks the totem as the thing to hit |
| Tide Rod | 1 | 2 to 3 | Puddles lie 12 s: see that a room doesn't fill |
| Whirl Rod | 0 | 2 to 3 | None |
| Glare Rod | 1 | 2 to 3 | The floor line's own colour (a lane is drawn in its cast's tint, `gameplay/feel/lanes.gd`); the damage of a whole beam, 25, is too much |
| Twain Staff | 1 | 2 to 3 | `reach_of` for Swap (`core/spells/carriers/swap.gd`), its line; the wish to stand among its friends, as a behaviour in `gameplay/ai/behaviours/` |
| Root Stave | 0 | 2 to 3 | The two faults: `AI._thinks_every_tick` (`gameplay/ai/ai.gd`) and `SinkLook.has_parts` (`gameplay/feel/sink_look.gd`); the patches are `script/root_stave.patch` |

And for every one of them:

- **Elite look:** none of its own; the ring every elite has is enough.
- **Telegraph and sound:** the wind-up by its body and its cards' own cues and sounds come by themselves. The weak moment names a cue `<id>_open` that doesn't exist yet: make `content/cues/<id>_open.tres` with a small sound made from code, so that the moment to strike is heard too.
- **Tests:** its own, `content/enemies/<id>/test_<id>.gd`: the trick does what this plan says, the answer works, and the weak moment comes. Plus the shared ones named above, and the determinism and snapshot tests where it touches the simulation.
- **Worth:** add it to `KINDS` of `tests/bots/enemy_duels_runner.gd` on your own machine only, run the duels beside the Rime Crook and the Storm Fork, and put the result in the PR. Don't commit that line.
- **Room for art:** the crypt's texture page holds 862 rows of the 1,700 the guard allows, and 878 with all seven as drawn now, each about one frame of 64×64. That leaves some 410 frames, so at most 50 for each of the seven. The graveyard's page is at 1,668 rows: none of them may name it in `biomes`.

**One mend before the seven.** `test_a_tall_staff_winds_up_at_its_head` (`test_loose_parts.gd`) stands every enemy in one heap, where they lean on each other, so any new enemy makes another one fail by half a pixel (the Shepherd, or the Tomb Cudgel). Standing each alone, as `test_a_body_in_parts_is_as_wide_as_it_is_hit` does, mends it: tried, it passes with all seven. It should be on main before they start, or seven PRs meet it.

**Leave alone,** so that the seven PRs don't collide; the eighth session does all of these:

- Texts: `content/enemies/README.md`, this plan, `docs/milestones/enemy-looks.md`, `docs/DECISIONS.md`, `docs/LOG.md`.
- Lists in shared tests: `KINDS` (`tests/bots/enemy_duels_runner.gd`), `STRAYS`, `STYLES` and `GLOWS` (`tests/content/enemies/test_strays.gd`), `CRYPT` (`tests/benchmark/foe_cost_runner.gd`), `STRAYS` (`tests/benchmark/looks_cost.gd`), the list in `tests/benchmark/ai_step.gd`, and `FOES` (`tests/bots/elite_fights.gd`). None of them has to name a new enemy for the tests to pass.
- `PINNED_FOES` (`tests/support/world_hashes.gd`): nobody adds to it; it holds what the pinned worlds were made with.

**The eighth session** (done: "As they came in") sets the depths, writes the texts and lists, and adds the rule "no more than two different ones of the seven in a wave" to how a room is filled (`RoomFill.spend`, `gameplay/run/room_fill.gd`). It measures the crypt's fights before and after.

## Two or three in one room

- **Whirl Rod and Glare Rod.** The wheel makes the walls unsafe, the beam makes you walk. The clip showed one weak spot: when both warn at once, their lines on the floor look the same. The Glare Rod's gets a colour of its own.
- **Twain Staff and Glare Rod.** Trade places while the line stands still, and the Twain Staff is the one in the beam. Not tried yet.
- **Brand Stave and Hoar Stave.** The line makes you walk away from the totem you want to break, and it burns the totem's maker when that stands in its way. `pair_clip.png` shows it, and both stay easy to read.
- **Brand Stave and Tide Rod.** Water puts out fire, so a puddle should save you from the burning. Not tried yet.
- **To keep it readable:** `most_in_room` as in "Building them", and no more than two different ones of the seven in a wave, the rest plain fighters.

## What is real in the clips, and what is not

- **Real:** the crypt room, the enemies' own AI, their wind-ups, openings and poses, every card and carrier, all damage, and the enemies' deaths.
- **Faked:** the wizard is scripted and has 1000 health. The staffs on show have 400 health, so that they live through two rounds, and are weakened near the end of each clip. The Crypt Mites stand still where they are only there to be hit, or until the trade. Waits between two rounds are cut short. Root Stave runs with the two patches above. The light of the spells and candles is switched off (a setting the game has), to keep the files small, so the room looks brighter than it is; `sheet.png` and `sheet2.png` have the real light.
- **Not checked:** two or more players, other rooms and depths, how hard they are in a real run, sounds (none are made), and the web build.

## The pictures

On the branch `shots/claude/crypt-enemies` (never merged): `sheet.png` and `sheet2.png` (the bodies beside the crypt's others), `<id>.png` (the body) and `<id>_clip.png` (a moving picture) for each, `pair_clip.png` (Brand Stave and Hoar Stave) and `together_clip.png` (Whirl Rod and Glare Rod).
