# New enemies for the crypt: six staffs, each with one trick

**Status (2027-01-02): proposed, nothing is in the game.** What the owner said is in quotes; the rest is Claude's proposal. Every number is the mockup's, not balance. Pictures and clips: "The pictures", at the end.

## The owner's words (2027-01-02)

- **"Let's design some new enemies"**, the crypt first. Its enemies also fight elsewhere.
- Chosen: more to react to. "Each has one clear trick with its own answer, so you play differently when it's in the room."
- On a corkscrew, a bell-ringer, a censer, a spyglass and a divining rod: **"Don't make them that thematic"**. So all six are plain wizards' staffs, told apart by the shape of the head, the colour, and how they move and cast.
- Standing rules on looks: **"it should still resemble a staff that a wizard could hold"** (2026-12-24), and no body that would **"simply look like AI generated art"** (2026-12-25).

## The six at a glance

| | Head | Trick | Answer | Health | Speed | Cost | From depth |
|---|---|---|---|---|---|---|---|
| **Whirl Rod** | A toothed wheel | Its wheel rolls at you, then along the wall | Step aside, and keep off the walls | 14 | 38 | 3 | 0 |
| **Glare Rod** | A tall cut stone, pointed at both ends | A beam that follows you slowly | Keep walking one way, past its friends | 10 | 32 | 4 | 1 |
| **Twain Staff** | Two hooks in an S, half red, half grey | Trades places with you | Step aside, or let it trade and then hit it | 12 | 42 | 3 | 1 |
| **Root Stave** | A crown of crooked roots | Digs under and comes up at your feet | Walk away till it comes up short | 16 | 34 | 3 | 1 |
| **Rune Stave** | Three marked stones afloat over a pale post | Throws runes that lie in wait | Watch the floor and go round | 12 | 36 | 3 | 1 |
| **Hush Staff** | A wide, empty teal hoop | Holds the shots that fly into its field, then lets them all go | Step aside, or shoot into the field: your shots fly on, into it | 13 | 32 | 4 | 2 |

The crypt's nine today, to compare (health / speed / cost / from depth): Crypt Mite 4/70/1/0, Splinter 6/60/2/0, Bone Scepter 9/30/4/2, Cinder Rod 10/45/2/0, Rime Crook 10/40/3/1, Spitter 11/40/3/1, Storm Fork 12/35/3/1, Bone Husk 20/30/2/0, Tomb Cudgel 30/0/4/2. A wizard walks at 90.

None of the six carriers is used by an ordinary enemy today. Bosses use four of them (Saw, Beam, Rune, Field).

## The candidates

Each hurts its friends too, as every spell does. All six open themselves after the trick with an opening that exists already (`AttackOpening`): they stand still and take half as much damage again.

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

### Rune Stave

- **Trick.** The three stones over its head fly out and lie down around you as runes. A rune bursts under the first one who steps on it.
- **Tell.** The stones rise for 0.8 s, then fly in an arc to rings drawn on the floor. Each rune lies for a second before it can go off.
- **Answer.** Leave the rings, as a stone also hits where it lands. Then see where the runes lie, and go round. They are gone after 8 s. A push should send an enemy onto them (not tried).
- **Weak moment.** 2.4 s with no stones, until they have grown back.
- **Cards.** `on_expire`, `plus_two`, `lob`, `rune`, with a spread of 50; 8 damage a rune, and 6 on the card for a stone that lands on you. A wizard who walked where two runes overlapped took both.
- **Missing.** A quieter landing: the stones' smoke and scorch marks half hide the runes in the clip, and two of the three land nearly on one spot. Small. Enemies walk round runes by themselves, so they step on one only when pushed.

### Hush Staff

- **Trick.** It opens a round field that holds every shot that flies in, yours and its own. Three seconds later they all fly on at once, each the way it was going. Lobs, beams and saws aren't held.
- **Tell.** 0.7 s of wind-up, then the field stands for 3 s and grows with each shot in it. You can count what is coming.
- **Answer.** Stop firing and leave the line, or shoot into it on purpose: your shots fly on out of the other side, where it stands, and hit it all together.
- **Weak moment.** 1.8 s, which begins just before the field lets go.
- **Cards.** One staff with `field`, one with `bolt`. Its own four bolts came out as one volley for 20, a lot for an ordinary enemy; fewer bolts, or weaker ones, would be the first thing to tune.
- **Missing.** Nothing. Small, but it is the hardest of the six to understand at first sight.

## Dropped: Bell

The offered trick was a bell you shoot so that it rings over its friends. Today a struck bell hurts the foes of whoever cast it (`bell.gd`, `_ring`). An enemy's bell that you strike would hurt you and none of them. It would need a change to the Bell card's own rule: medium. Saw and Swap took the place.

## Which first

1. **Whirl Rod.** No engine work, may come from the first room, and its warning, weak moment and answer are all drawn on its own body.
2. **Glare Rod.** No engine work, and the best play with its friends.
3. **Twain Staff.** The biggest surprise of the six for one small card. It is better with the AI part.
4. Then **Root Stave** (its two faults first), **Rune Stave** and **Hush Staff**.

One PR each, so each can be played before the next is made.

## Two or three in one room

- **Whirl Rod and Glare Rod.** The wheel makes the walls unsafe, the beam makes you walk. The clip showed one weak spot: when both warn at once, their lines on the floor look the same. One of them should get a colour of its own (small).
- **Twain Staff and Glare Rod.** Trade places while the line stands still, and the Twain Staff is the one in the beam. Not tried yet.
- **Root Stave and Rune Stave.** You must keep walking, and mind where. Not tried yet.
- **To keep it readable:** at most one Glare Rod, one Hush Staff and one Twain Staff in a room (`EnemyBase.most_in_room`, which exists). No more than two different ones of the six in a wave, the rest plain fighters. The rule on two kinds needs a small addition to how a wave is filled.

## What is real in the clips, and what is not

- **Real:** the crypt room, the enemies' own AI, their wind-ups, openings and poses, every card and carrier, all damage, and the enemies' deaths.
- **Faked:** the wizard is scripted and has 1000 health. The staffs on show have 400 health, so that they live through two rounds, and are weakened near the end of each clip. The Crypt Mites stand still where they are only there to be hit, or until the trade. Waits between two rounds are cut short. Root Stave runs with the two patches above. The light of the spells and candles is switched off (a setting the game has), to keep the files small, so the room looks brighter than it is; `sheet.png` has the real light.
- **Not checked:** two or more players, other rooms and depths, how hard they are in a real run, sounds (none are made), and the web build.

## The pictures

On the branch `shots/claude/crypt-enemies` (not for merging): `sheet.png` (all six beside Cinder Rod, Rime Crook and Storm Fork), `<id>.png` (the body) and `<id>_clip.png` (a moving picture) for `whirl_rod`, `glare_rod`, `twain_staff`, `root_stave`, `rune_stave` and `hush_staff`, and `together_clip.png`. The bodies' drawing code and the mockup script are under `script/` there.

## Open questions for the owner

1. Which of the six do you want, and is there one whose look or trick should change?
2. Is Whirl Rod first, then Glare Rod, the right order?
3. Should the Twain Staff wait until it can choose to stand among its friends?
4. Hush Staff: is a room where shooting can be the wrong thing to do fun, or only annoying?
