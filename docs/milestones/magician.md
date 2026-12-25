# The Magician

**Asked for by the owner, 2026-12-24:** "An ideas for a boss is "The Magician" - a classic black wand with white ends - maybe moved by a hand in white gloves. It needs cool effects like confetti and it shows classical magical tricks." Asked then whether he is a boss or a character, the owner chose a character first and a boss later: "You meet him in a side room with a small stage, where he plays a trick with you for a reward. After you have met him a few times, he wants his grand finale: a boss fight."

**Status: MG1, MG2 and MG3 are built (2026-12-24): his room, him and his three tricks. The rest is a plan.** The owner on the pictures, 2026-12-24: "Yes, exactly like this". So he, his gloves, the hat and the stage stay as drawn, and the three hats come first (MG1). The same day the owner said of the bosses, "build [them] with a high level of VFX and good animations!", so he is to be a showman: see "How he plays to the room".

The pictures are on the branch `shots/claude/magician`. All but the first are at the size of play. "What the pictures staged", at the end, says what in them is real.

| Picture | Shows |
| --- | --- |
| `01_him.png` | him beside a player, at twice the size of play: at rest, waving, hat in hand, taking a bow |
| `02_crypt_card_in_the_hat.png` | his stage in the crypt's light, and the card trick with its board |
| `03_graveyard_confetti.png` | his stage in the graveyard's light, and the confetti |
| `04_three_hats.png` | two hats changing places under his gloves |
| `05_endless_scarf.png` | the scarf through the room, a player shooting at its knots |
| `06_finale_sketch.png` | the grand finale, a rough sketch: he is sawn in half |

## Who he is

A wand is a staff made for tricks, and the wizard threw him out like the rest. He used to do the tricks at dinner. One evening he made the dinner vanish and could not get it back. The wizard's old white gloves went down the hole with him, and they have kept him company since. He put up a stage where he landed. Hardly anybody has come.

He is glad to see you. He talks like a showman who has not had an audience for years: too eager, a little out of practice, and he forgets which part he is at.

- **His lore line:** *The wizard loved the trick with the vanishing dinner, until it was time to eat.*
- **What he says** (a line at a time in one box over him, as the Runekeeper's speech; it stops nothing, and any player can move it on):

| When | Line |
| --- | --- |
| The first time | Oh! People! Sit, sit. There are no chairs. Stand, then. |
| When you come back | You came back! I kept your places. |
| Before the hats | Keep your eyes on the star. I always lose it myself. |
| A wrong hat | Not that one! Oh, I have missed saying that. |
| Before the card | Any card you like, though I'd pick one you won't miss. |
| The rabbit comes out | That's the rabbit. He eats cards. I've asked him not to. |
| Before the scarf | This was a short scarf when I packed it. |
| After a trick | You can clap, you know. Knock something together. |
| He asks for his finale | There's one big trick left, and I've never got to the end. |

The lines follow the owner's new rules for the game's texts of the same day ("How the characters talk", in docs/STORY.md). There he is: *a showman who has had no audience for years; notices whether you are watching.*

## His look

- **The wand** is 49 units long, about twice a player's height. It is black, with white ends and a thin gold ring at each. It floats upright over its shadow. The white ends and the gloves carry his shape on a dark floor.
- **His face** is the game's own: two heavy-lidded eyes and two brows, floating in front of the wand, with no mouth.
- **The gloves** have nobody in them. They float beside him, trail him a little when he moves, and do all the acting: they wave, point, present, hold the hat, pull the scarf and push the hats about. Five hand shapes, each drawn for left and right, make every gesture. A glove turns and eases into the next shape through one frame between, so nothing pops.
- **The hat** is a black top hat with a gold band. He never wears it, because it would hide his white end.
- **The stage** is his own and looks the same wherever he stands: boards, a dark red curtain tied back with gold cord, brass footlights. Only the room's light changes on it.
- No player colour is used on any of it. The only player colours in the room are the small lamps that show who picked which hat.

### How he plays to the room

- **The curtain** opens as the first player comes near, and falls when the trick is over and he has bowed.
- **The gloves** tap each hat before it moves, push the hats about, and applaud at the end.
- **The limelights,** soft pools of light on the floor, follow the hats that change places, one for each hat that moves. They never single out the star's hat, and they lie under everything else.
- **The end has a flourish:** the hats lift one after another, then the confetti.
- **He reacts to what happened.** If somebody found the star, he throws up his gloves and claps. If nobody did, he covers his eyes with one glove, and then claps anyway, because it was a good try.
- **Sounds** are made by code, as the game's others are: a tap, a hat sliding, a drum roll, a chord for a win and a sadder one for a miss, the cannons.
- Every one of these eases from one state to the next, and none of it runs once the trick is over.

### Confetti

It comes when a trick ends, won or lost. While one runs there is only a pinch of it, under the bodies like the rest: 14 pieces as a knot of the scarf opens, 24 as a card comes out of the hat.

- Two small cannons at the sides of the stage throw about 480 pieces over two thirds of a second. The pieces are gold, white, ice, violet and orange. They spread, flutter down, lie still and fade. All of it is gone within five seconds. Nothing has to be swept up, and nothing is left to draw.
- **It never lies over a shot or a warning.** The game's motes are already drawn under both.
- **It never lies over a player,** and that needs one small thing: motes are drawn over bodies today. The confetti gets a small layer of its own at the floor, drawn only while pieces live.
- In the finale it comes only between two phases, once everything of his is out of the air.

## His room

A room kind of its own, `magician`, with a top hat as its sign on the map and over a door. There are no enemies in it, and it never seals. In the world run you can walk out in the middle of a trick.

- **Size:** about 480 by 352 units, one template for the crypt and one for the graveyard. The whole room then fits one view, so nobody loses sight of the hats and the camera needs nothing new. The map lays every room template mirrored both ways, so the stage may not lean on one wall. It stands free, and it and the hats fill one zone in the exact middle of the room. The zone is the same whichever way the room is laid, and the stage always faces down the screen.
- **In the world run:** a dead end off the way to the boss, on top of the other rooms, so it takes no fight's place and you can pass it by. At most one a run. Counted over 80 worlds, he is on the map in 43.
- **In the chamber run:** one of the two or three doors, from the level's third row on and at most once a run. Counted over 300 maps, a party choosing doors at random is offered his in 52 runs of 100. He is never the only door: that is a new rule for the map maker. **The doors stay dark while a trick runs,** or half the party could carry the other half off in the middle of it. Before and after it they are lit, so a party can walk straight on.
- **How often** is one number for every kind of run, `run_share` in `content/room_kinds/magician.tres` (0.6): the share of runs in which one level may have him. He is met less often than that: a map does not always have a place for him, and a chamber run's party can walk past his door.
- **One trick a visit.** A gold star lies on the floor before the stage. A player who stands on it for a second starts him, as standing at a door or at a hat chooses it; no button, and no shot starts him. The drum roll before the trick is 4 seconds and waits for nobody: a player who comes later plays the rounds that are left. After the trick he takes his bow, and the room counts as cleared: a new way for a room to end, `trick`.

### Rules for every trick

1. **Nobody waits.** A player who stands aside, arrives late, is downed or is in another room holds nothing up: only standing players in the room count, and every choice ends on a clock. A latecomer joins at the next round.
2. **What you see is what happens.** The star really is under the hat it is under, and the odds on the board are the odds that are rolled.
3. **You lose nothing you did not stake.** Only the card trick takes a stake.
4. **Another trick each time,** in a fixed order: hats, card, scarf, and round again. The first three meetings show all three. That needs his count in the save (MG4); until then the run's seed picks one of those he has.

### 1. Three hats

A gold star goes under one of three hats on the floor in front of the stage. The gloves shuffle them, and then you pick.

- **Three rounds, each faster.** The numbers are a first guess, to be tuned by play:

| Round | Swaps | Seconds a swap | What is new |
| --- | --- | --- | --- |
| 1 | 5 | 0.55 | one swap at a time |
| 2 | 7 | 0.42 | none: one follows the other at once (two swaps of three hats always share a hat, so they cannot overlap) |
| 3 | 9 | 0.32 | now and then all three move in a ring |

- **It is a game of looking, never of luck.** Every swap is a full path along the floor that you can follow. No hat jumps, none is hidden, and the star never changes hats.
- **Picking:** stand on the floor before a hat, where its limelight falls, so neither the hat nor what is under it covers anybody. Four fit side by side. A small lamp in your colour lights on it, as at a chamber door. The hats lift when every standing player near the hats has been before one for a second, but not before 2.5 seconds, or after 6 seconds. A player who walks off is out, and nobody waits for them. If nobody picks at all in a round, he takes his bow at once. Players may share a hat, and four can play as easily as one.
- **What it gives, each player their own:** three right is a pick from his table (below), two right 15 coins, one right 5 coins. A player who picked and never had it right gets one coin from behind the ear, thrown by a glove. A blind guess gets all three once in 27 tries.
- **The whole trick** takes about 40 seconds.

### 2. A card in the hat

You give one card, and something comes out. The board beside the hat shows six pictures, **each exactly one in six**, before you give anything. Two of the six are the same:

| On the board | What comes out |
| --- | --- |
| A rabbit | nothing: the card is gone |
| A card, twice on the board | another card of the same rarity and level |
| A card with an arrow | a card one rarity higher, at the same level |
| Two cards | your own card, and a copy of it |
| A card with two dots | your own card, one level up |

- **Is it fair?** It leans to the player. By the shop's own prices, what comes out is worth on average 1.6 times a common card and about 1.3 times the dearest. One time in six you lose the card.
- **How you play it:** step up to the hat and press A. A list of the cards in your bag opens, and over it the board with the six results for the very card you are on. A on a card asks once more, and A again gives it. B walks away with everything you had. The painted board on the stage shows the six kinds, and a light runs over it and stops at yours. Only cards in the bag can be given, never one on a staff.
- **One card a player a visit.** Each player has a turn of their own, in any order, and two may choose at once. The trick ends when every standing player in the room has had a turn, or 20 seconds after the last card was given or the trick began. A player who stands at the hat and has not had a turn holds that clock for 20 seconds more at most.
- **Edges:** a card at the top level comes back twice in place of a level up. A card of the highest rarity gives another of its own in place of a higher one. Where the save has unlocked no fitting card for a picture, of the same rarity or of a higher one, that picture shows your own card coming back. The board always shows what is true for the card you hold.
- **Nothing is lost on the way.** What the bag has no room for lies at your feet, each card by itself. A player downed with the menu open keeps the card and the turn. What came out is yours the moment you give, so being downed or leaving while he shows it takes nothing from you.
- **The cards come from the run's own pool,** as every drop does, so nothing locked can come out.

### 3. The endless scarf

My own, and the one you play with spells. He pulls a scarf out of the hat, and it does not end. It runs out through the room, tied in knots. **Any hit of any spell opens a knot.** Open them all before he runs out of scarf.

- **30 seconds.** The gloves pull hand over hand, and each pull brings three more knots into the room. One player gets 9 knots, and each further player in the room adds 3, one pull more. A pull comes every 4 seconds, or at once when every knot in the room is open, so a quick party does not wait.
- **Strength does not matter,** so a weak staff can win. Aim, spread and quick feet do. Every kind of carrier works, melee too.
- **The knots stand still, and the cloth sways between them.** A scarf that slides about under the shots would need moving bodies. That can come later, if this is too easy.
- **He runs it the same way each time,** over the stage's side and along the floor before it, each knot a little off its place. One player's nine knots fill the floor before the stage; more players' go on round the room's side.
- **What it gives:** this one is played together. If all the knots are open, each player who opened at least one gets a pick from his table. If at least half are, each of them gets 15 coins, and otherwise one coin from behind the ear.
- At the end the last knot turns out to be tied to the rabbit.

Left for later: a coin that vanishes, and a box you put a friend in.

### What you win

A pick is one of three, each player's own, as at a chest. It rolls from a table of his own, `magician`: a card at level 2, a rare or very rare staff, a ward or another relic, two reward rerolls, and sigils for a third of its weight, as in every chest. That is worth more than a treasure room's chest and about as much as a challenge room's, since you have to earn it. The coins drop as coins do.

## What remembers that you have met him

- **One number in the save: how many of his tricks this party has played to the end.** It is kept as a rank, the way a boon at the hub is (`SaveMeta`, `ranks`), under his own id. So the save's format does not change. In a run it comes from the host's save with everything else (`RunMeta`), so replays and online play hold it already.
- It is counted as the trick ends, whether the run is then won or lost. A room you looked into and left does not count, nor does a run made with the developer menu.
- The number picks the trick (its place in the order above) and his greeting. He is met once a run at most.
- **From the fourth meeting on he asks for his finale.** You have then seen all three tricks once, after about six runs. He is meta content with three ranks, as the boons are, so the fully unlocked save starts there and the finale can be tried at once. The map is made as a run begins, so the finale comes with a later run.

## The grand finale (a sketch)

When a run's map is made and the save has his three tricks, a larger room stands where his would in every other run: the same stage and sign, with a crown over the hat. In the runs between he still plays his tricks, so passing the fight by costs nothing. In the world run its door is a gather door, as a challenge room's, so nobody walks into it by mistake. In the chamber run it is a door like any other, marked with its sign, and the party's vote decides. He is an extra boss, and never the last boss of any place.

He grows to twice his size with the gloves to match. Each phase is a trick, cast from cards a player can hold. All these card lists were run through the game's staff compiler, and none wastes a card.

| Phase | What happens | Cards | What carries it today |
| --- | --- | --- | --- |
| **Pick a card** | fans of cards that hang in the air, then fly; some come back | `plus_three plus_two linger slow bolt`, `return plus_three bolt` | attacks in turn (`AttackPlan`) |
| **Three hats** | he goes under one of three, and they shuffle among you. Hit the right one and he is dazed; a wrong one lets rabbits out | `nova slow bolt` | adds that daze him as they fall (`EnemyAdds.dazes`), the shuffle of MG1 |
| **Sawn in half** | two halves, a glove each, and a saw rolling between them; then he joins again | `bigger saw`, `plus_two slow bolt` | partners that take turns (`EnemyBase.partners`) |
| **The vanish** | he blinks away and his shots come out of a portal | `on_cast teleport nova slow bolt`, `portal` | cards that exist |
| **The endless scarf** | he cracks it as a whip | `reach bigger whip` | a card that exists |
| **Rabbits** | small helpers out of the hat, all through the fight | | adds in waves (`EnemyAdds`) |

I would build four of these, not six: the fan, the hats, the saw and the vanish. The scarf's whip is one attack inside the vanish, and the rabbits belong to the hats.

**What is missing in the engine:**
- a body hidden inside one of its adds, that can be hurt only through that one (the hats);
- one body that parts in two and joins again on one health bar. The Shears in the castle gardens needs the same piece ([castle-gardens.md](castle-gardens.md), CG7), so it is built once for both;
- a room kind that names its boss. Today a boss's room takes one of its biome's bosses.

**What beating him gives:** the boss's chest for each player, and a deed that unlocks a relic of his own, the Top Hat. What it does is best decided with the fight. Afterwards he bows, the hat comes down over him, and under it there is nothing. In the next run he is back on his stage with a trick, and asks for his finale again only now and then.

## What it costs

| Piece | At rest | While it plays |
| --- | --- | --- |
| Him | nothing is stepped with no player in his room | 6 sprites (wand, two gloves, eyes, brows, shadow) and what he holds. He is drawn only: no body, no AI |
| The stage | part of the room's art; the curtain is one sprite | the curtain's frames as it opens and closes |
| Three hats | none | 3 hats, 3 shadows, a star: a few numbers of state a tick |
| A card in the hat | none | the board and the hat; one roll a player |
| The scarf | none | one strip of cloth of 70 to 180 points, and at most 18 knots in the room at once (four players who open none), each a prop that any hit opens |
| Confetti | none | 12 motes a frame for 40 frames, 480 at most alive. A frame may write 256, with 128 kept for moments like this. It thins with the "Particle amount" setting |

These are counts from the design. Measured for MG1 in a shuffle with two players (the build container, 2026-12-24): a frame of the view's stepping 0.12 to 0.15 ms, a tick of the rules 0.02 ms. What the drawing costs a graphics card is not measured.

**New in the engine:**

| Piece | Where | Modelled on |
| --- | --- | --- |
| A room fill `trick` and an end `trick`: which trick, who has picked what, when it is over | `gameplay/flow/trick_rooms.gd`, each trick a small class of its own | the puzzle rooms (`PuzzleRooms`) |
| A trick as data: its numbers, its lines, its rewards | `content/tricks/<id>/` | a puzzle's rules, a folk's lines |
| How he and his gloves are drawn | `gameplay/feel/` | the hub folk |
| Confetti: a mote kind, and its layer at the floor | `content/motes/confetti.tres`, `gameplay/feel/` | the motes there are |
| A menu that gives one card and shows six results | `hud/menus/card_hat/` | the Spellmerger's menu; both extend `hud/menus/list_menu.gd` |
| His count in the save | a rank under his id | the boons |
| Never the only door; doors dark while a trick runs | the chamber map maker, `ChamberDoors` | |

A fourth trick is then a class and a folder. No existing trick, and nothing in the room, changes for it.

All of a trick is simulation state: it is hashed, saved in snapshots and the same on every machine. Its shuffles and odds are rolled by the run's own chance. The gloves, the cloth and the confetti are drawn from it and never read back.

## What I would build first, and what I would leave

| Step | What | Needs |
| --- | --- | --- |
| **MG1** | His room in the crypt's light, him with his gloves and lines, the three hats, the confetti, his sounds and his table. Played from the developer menu (Tools, Trial runs) first; in the runs as above once a test shows that a party with a downed, absent or idle player always gets through and out. Until MG4 the graveyard borrows the crypt's room, as it does for its puzzles, and the run's seed picks the trick | the owner's yes to the pictures: given |
| **MG2** | The endless scarf | MG1 played |
| **MG3** | A card in the hat, with its menu | MG1 played |
| **MG4** | The graveyard's room, his count in the save | MG2, MG3 |
| **MG5** | The grand finale, planned on its own first | MG4, and the piece shared with the Shears |

The scarf comes before the card because it needs no new menu, and it shows whether playing tricks with spells is fun.

**I would leave out** for now: music of his own (his room keeps the biome's), a fourth trick, the stage folding out of a trunk as you arrive, and any place for him at the hub.

## Questions, answered 2026-12-24

The owner answered the first ("a real risk"); the orchestrator the other two, and the third is a number that is easy to change.

| # | Question | Answer |
| --- | --- | --- |
| 1 | Is it fine that the card trick can take a card for good, one time in six? | **Yes.** The board says so before you give anything, and without it there is no gamble |
| 2 | Two or more players, three hats: may they see each other's pick before the hats lift? | **Yes.** Talking about it is half the fun |
| 3 | How often should he turn up? | **In about half the runs,** at most once in one, so all three tricks are seen after about six runs and the finale comes after about eight |

## What the pictures staged

The running game drew all six, from a throwaway script that is not in the repository. A script drew his art, the stage, the hats, the board, the cards and the scarf, by the same rules as the game's other sprites. They were then placed by hand as still pictures.

- **Real:** the rooms, the light, the wizards and their shots, the confetti's flight, the Saw and the fan of bolts.
- **Borrowed:** the rooms are the two fountain rooms and the crypt's challenge room. His own is not drawn. In the graveyard, some graves and a lantern behind the stage were hidden.
- **The view** was moved up or down a little to show the stage, and the players' panels were hidden.
- **Not shown right:** the confetti in `03` is still drawn over bodies, though it touches nobody there. In `06` a hidden stand-in cast the shots, which is why they are not in the enemies' ochre, and the halves are the small art doubled.
