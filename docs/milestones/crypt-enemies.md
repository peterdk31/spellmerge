# New enemies for the crypt: nine staffs, each with one trick

**Status (2027-01-02): proposed, nothing is in the game.** What the owner said is in quotes; the rest is Claude's proposal. Every number is the mockup's, not balance. Pictures and clips: "The pictures", at the end.

## The owner's words (2027-01-02)

- **"Let's design some new enemies"**, the crypt first. Its enemies also fight elsewhere.
- Chosen: more to react to. "Each has one clear trick with its own answer, so you play differently when it's in the room."
- On a corkscrew, a bell-ringer, a censer, a spyglass and a divining rod: **"Don't make them that thematic"**. So all of them are plain wizards' staffs, told apart by the shape of the head, the colour, and how they move and cast.
- On the first list: **"Also some of them could use some of the new modifier cards like "fence" with some infusions."** So three more came after the first six, and get their trick from a modifier and an element: Brand Stave, Tide Rod and Hoar Stave.
- Standing rules on looks: **"it should still resemble a staff that a wizard could hold"** (2026-12-24), and no body that would **"simply look like AI generated art"** (2026-12-25).

## The nine at a glance

The first three are the new ones.

| | Head | Trick | Answer | Health | Speed | Cost | From depth |
|---|---|---|---|---|---|---|---|
| **Brand Stave** | A burning iron crossbar with a red-hot point at each end | Three slow shots joined by a line of fire sweep the room | Get round its end, or let a pillar or a wall break it | 14 | 32 | 4 | 1 |
| **Tide Rod** | A blue-green orb with a yellow bolt in it | Wets the floor under you, then lightning falls on the puddle | Get out of the water, not only from under the bolt | 13 | 36 | 4 | 1 |
| **Hoar Stave** | A fan of five ice shards | Plants a totem, a frozen copy of itself, that shoots for it | Knock the totem over: any three hits | 14 | 34 | 3 | 0 |
| **Whirl Rod** | A toothed wheel | Its wheel rolls at you, then along the wall | Step aside, and keep off the walls | 14 | 38 | 3 | 0 |
| **Glare Rod** | A tall cut stone, pointed at both ends | A beam that follows you slowly | Keep walking one way, past its friends | 10 | 32 | 4 | 1 |
| **Twain Staff** | Two hooks in an S, half red, half grey | Trades places with you | Step aside, or let it trade and then hit it | 12 | 42 | 3 | 1 |
| **Root Stave** | A crown of crooked roots | Digs under and comes up at your feet | Walk away till it comes up short | 16 | 34 | 3 | 1 |
| **Rune Stave** | Three marked stones afloat over a pale post | Throws runes that lie in wait | Watch the floor and go round | 12 | 36 | 3 | 1 |
| **Hush Staff** | A wide, empty teal hoop | Holds the shots that fly into its field, then lets them all go | Step aside, or shoot into the field: your shots fly on, into it | 13 | 32 | 4 | 2 |

The crypt's nine today, to compare (health / speed / cost / from depth): Crypt Mite 4/70/1/0, Splinter 6/60/2/0, Bone Scepter 9/30/4/2, Cinder Rod 10/45/2/0, Rime Crook 10/40/3/1, Spitter 11/40/3/1, Storm Fork 12/35/3/1, Bone Husk 20/30/2/0, Tomb Cudgel 30/0/4/2. A wizard walks at 90.

The first three use cards no ordinary enemy has today: `fence` and `broadside`, `spill`, and `totem`. The other six use carriers none has: Saw, Beam, Swap, Burrow, Rune and Field. Bosses use Fence, Broadside, Saw, Beam, Rune and Field.

## The candidates

Each hurts its friends too, as every spell does. All nine open themselves after the trick with an opening that exists already (`AttackOpening`): they stand still and take half as much damage again.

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

- **Trick.** It plants a totem beside itself, a frozen copy of its own head on a post, which shoots frost at you for 4 s. Three hits in a row freeze you.
- **Tell.** 0.8 s of wind-up, then the totem rises in a flash. Its shots come one about every 0.4 s and slow down as they fly, so there is time to step out of their way.
- **Answer.** Hit the totem three times; how hard doesn't matter. Or keep walking until it crumbles.
- **Weak moment.** 4.2 s, as long as its totem can stand: it does nothing but lean there. Break the totem first and the rest of the time is yours.
- **Cards.** `totem`, `slow`, `frost`, `bolt`, at nine tenths of the damage; 4.5 a shot. In the clip the knocked-back totem also shot its own maker once.
- **Missing.** Nothing in AI or engine. The totem is drawn larger than the staff beside it; something should mark it as the thing to hit, as it looks so like its maker: small.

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
- **Missing.** Nothing. The slow turn is `AttackPlan.drags`. Small.

### Twain Staff

- **Trick.** It trades places with whatever its spark hits. You are suddenly among its friends, and it is where you stood.
- **Tell.** It leans back and glows for 0.9 s, and stops aiming for the last 0.25 s. The spark is quick, so the lean is the warning.
- **Answer.** Step aside. Or stand where you want it to be, and let it: the trade itself does only 1 damage.
- **Weak moment.** 1.9 s whirling dizzily, wherever it has landed.
- **Cards.** `swap`. It trades with its own friends as well, if one stands between you.
- **Missing.** Two things, and it works without either. A line on the floor for Swap, as the other spells have: small (the Swap carrier doesn't say how far it reaches, so none is drawn today). And the wish to stand among its friends before it casts: medium, in the AI. Without that the trap is only sometimes a trap.

### Root Stave

- **Trick.** It digs itself under the floor and comes after you as a moving ridge of earth. It bursts up where you stand.
- **Tell.** It shakes for 0.7 s and digs in for 0.25 s. Then you see the ridge come, for up to 2 s, at about half your speed.
- **Answer.** Walk away from it and it comes up short. Standing still to shoot is what it punishes.
- **Weak moment.** 2.2 s stuck in the floor, tugging.
- **Cards.** `slow`, `burrow`; 8 damage. With `burrow` alone it is faster than a wizard, and bursts with no further warning. That isn't fair.
- **Missing.** Two small faults first. Nobody has met either, as no ordinary enemy burrows today; the mockup runs with a one-line patch for each, not in this PR.
  - An ordinary enemy lets go of its burrow after about 0.2 s. It thinks only every few ticks, and the button it holds is cleared every tick underground (`FadeAway.step`, `AI.think`).
  - It is drawn standing while it digs. `SinkLook` leaves alone any body with loose parts, as a boss's bury themselves; a living staff's don't.

### Rune Stave (not recommended)

**Why not:** it works, but the stones' smoke hides the very runes you are to look for. It is here in case the owner picks it.

- **Trick.** The three stones over its head fly out and lie down around you as runes. A rune bursts under the first one who steps on it.
- **Tell.** The stones rise for 0.8 s, then fly in an arc to rings drawn on the floor. Each rune lies for a second before it can go off.
- **Answer.** Leave the rings, as a stone also hits where it lands. Then see where the runes lie, and go round. They are gone after 8 s. A push should send an enemy onto them (not tried).
- **Weak moment.** 2.4 s with no stones, until they have grown back.
- **Cards.** `on_expire`, `plus_two`, `lob`, `rune`, with a spread of 50; 8 damage a rune, and 6 on the card for a stone that lands on you. A wizard who walked where two runes overlapped took both.
- **Missing.** A quieter landing: the stones' smoke and scorch marks half hide the runes in the clip, and two of the three land nearly on one spot. Small. Enemies walk round runes by themselves, so they step on one only when pushed.

### Hush Staff (not recommended)

**Why not:** it works, but it is the hardest of the nine to understand at first sight, and its volley hits for 20. It is here in case the owner picks it.

- **Trick.** It opens a round field that holds every shot that flies in, yours and its own. Three seconds later they all fly on at once, each the way it was going. Lobs, beams and saws aren't held.
- **Tell.** 0.7 s of wind-up, then the field stands for 3 s and grows with each shot in it. You can count what is coming.
- **Answer.** Stop firing and leave the line, or shoot into it on purpose: your shots fly on out of the other side, where it stands, and hit it all together.
- **Weak moment.** 1.8 s, which begins just before the field lets go.
- **Cards.** One staff with `field`, one with `bolt`. Its own four bolts came out as one volley for 20, a lot for an ordinary enemy; fewer bolts, or weaker ones, would be the first thing to tune.
- **Missing.** Nothing. Small, but it is the hardest of the nine to understand at first sight.

## The six earlier ones with a modifier or an element

Suggestions only; none has been tried.

- **Rune Stave with `fence` and `lightning`** is clearly better, I think. The runes that lie near each other would be joined by a humming line, so the danger is the line you see and not a mark under the smoke, and the answer becomes finding the open side. A rune can hold a fence, if the stones land 40 to 96 px apart (wider than in the clip), and an enemy's fence always leaves a way out at least 40 px wide. It would then be close to Brand Stave: one sweeps, one lies still. Build one first and see.
- **Whirl Rod with `fire`** would set alight what it rolls over. That only makes it stronger and adds nothing to react to, so leave it plain.
- **The others** are clear as they are.

## Dropped: Bell

The offered trick was a bell you shoot so that it rings over its friends. Today a struck bell hurts the foes of whoever cast it (`bell.gd`, `_ring`). An enemy's bell that you strike would hurt you and none of them. It would need a change to the Bell card's own rule: medium. It was given up before the first six were done.

## Which first

1. **Brand Stave.** No engine work, the clearest picture of all nine, and the one that changes most how you move. It is the fence the owner asked for.
2. **Hoar Stave.** No engine work, may come from the first room, and it makes you choose what to shoot.
3. **Whirl Rod.** No engine work either, its wheel shows the warning and the weak moment, and its lane is drawn on the floor.
4. Then **Tide Rod** and **Glare Rod**, **Twain Staff** (better with the AI part) and **Root Stave** (its two faults first). **Rune Stave** and **Hush Staff** are not recommended; their sections say why.

One PR each, so each can be played before the next is made.

## Two or three in one room

- **Whirl Rod and Glare Rod.** The wheel makes the walls unsafe, the beam makes you walk. The clip showed one weak spot: when both warn at once, their lines on the floor look the same. One of them should get a colour of its own (small).
- **Twain Staff and Glare Rod.** Trade places while the line stands still, and the Twain Staff is the one in the beam. Not tried yet.
- **Brand Stave and Hoar Stave.** The line makes you walk away from the totem you want to break, and it burns the totem's maker when that stands in its way. `pair_clip.png` shows it, and both stay easy to read.
- **Root Stave and Rune Stave.** You must keep walking, and mind where. Not tried yet.
- **Brand Stave and Tide Rod.** Water puts out fire, so a puddle should save you from the burning. Not tried yet.
- **To keep it readable:** at most one Brand Stave, one Tide Rod, one Glare Rod, one Hush Staff and one Twain Staff in a room (`EnemyBase.most_in_room`, which exists). No more than two different ones of the nine in a wave, the rest plain fighters. The rule on two kinds needs a small addition to how a wave is filled.

## What is real in the clips, and what is not

- **Real:** the crypt room, the enemies' own AI, their wind-ups, openings and poses, every card and carrier, all damage, and the enemies' deaths.
- **Faked:** the wizard is scripted and has 1000 health. The staffs on show have 400 health, so that they live through two rounds, and are weakened near the end of each clip. The Crypt Mites stand still where they are only there to be hit, or until the trade. Waits between two rounds are cut short. Root Stave runs with the two patches above. The light of the spells and candles is switched off (a setting the game has), to keep the files small, so the room looks brighter than it is; `sheet.png` and `sheet2.png` have the real light.
- **Not checked:** two or more players, other rooms and depths, how hard they are in a real run, sounds (none are made), and the web build.

## The pictures

On the branch `shots/claude/crypt-enemies` (not for merging): `sheet.png` (the first six beside Cinder Rod, Rime Crook and Storm Fork), `sheet2.png` (the three new ones beside Cinder Rod, Whirl Rod and Twain Staff), `<id>.png` (the body) and `<id>_clip.png` (a moving picture) for `brand_stave`, `tide_rod`, `hoar_stave`, `whirl_rod`, `glare_rod`, `twain_staff`, `root_stave`, `rune_stave` and `hush_staff`, and two clips of two at once: `pair_clip.png` (Brand Stave and Hoar Stave) and `together_clip.png` (Whirl Rod and Glare Rod). The bodies' drawing code and the mockup script are under `script/` there.

## Open questions for the owner

1. Which of the nine do you want, and is there one whose look or trick should change?
2. Is Brand Stave first, then Hoar Stave and Whirl Rod, the right order?
3. Should a dash pass a fence unhurt? Today it mostly doesn't, for anybody. If it should, that is a rule for the card, not for this enemy.
4. Should the Twain Staff wait until it can choose to stand among its friends?
5. Hush Staff: is a room where shooting can be the wrong thing to do fun, or only annoying?
