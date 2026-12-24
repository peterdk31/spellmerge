# The Magician

**Asked for by the owner, 2026-12-24:** "An ideas for a boss is "The Magician" - a classic black wand with white ends - maybe moved by a hand in white gloves. It needs cool effects like confetti and it shows classical magical tricks." Asked then whether he is a boss or a character, the owner chose a character first and a boss later: "You meet him in a side room with a small stage, where he plays a trick with you for a reward. After you have met him a few times, he wants his grand finale: a boss fight."

**Status: a plan with pictures. Nothing here is built.** The owner looks at the pictures first. After a yes, step MG1 builds his room, him in it and the three hats.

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

A wand is a very short staff, and the wizard threw him out like the rest. He used to do the tricks at dinner. One evening he made the dinner vanish and could not get it back. The wizard's old white gloves went down the hole with him, and they have kept him company since. He put up a stage where he landed. Hardly anybody has come.

He is glad to see you. He talks like a showman who has not had an audience for years: too eager, a little out of practice, and he forgets which part he is at.

- **His lore line:** *Made the wizard's dinner vanish and is still looking for it.*
- **What he says** (a line at a time in one box over him, as the Runekeeper's speech; it stops nothing, and any player can move it on):

| When | Line |
| --- | --- |
| The first time | Oh! People! Sit, sit. There are no chairs. Stand, then. |
| When you come back | You came back! I kept your places. |
| Before the hats | Keep your eyes on the star, I always lose it myself. |
| A wrong hat | Not that one! Oh, I have missed saying that. |
| Before the card | Any card you like, though I'd pick one you won't miss. |
| The rabbit comes out | That's the rabbit. I've asked him to stop eating them. |
| Before the scarf | This was a short scarf when I packed it. |
| After a trick | You can clap, you know. Knock something together. |
| He asks for his finale | There's one big trick left, and I've never got to the end. |

The wording follows the new rules for the game's texts, which another session is writing. The lines are checked against them before they go in. He goes into docs/STORY.md with MG1.

## His look

- **The wand** is 49 units long, about twice a player's height. It is black, with white ends and a thin gold ring at each. It floats upright over its shadow. The white ends and the gloves carry his shape on a dark floor.
- **His face** is the game's own: two heavy-lidded eyes and two brows, floating in front of the wand, with no mouth.
- **The gloves** have nobody in them. They float beside him, trail him a little when he moves, and do all the acting: they wave, point, present, hold the hat, pull the scarf and push the hats about. Five hand shapes, each drawn for left and right, make every gesture. A glove turns and eases into the next shape through one frame between, so nothing pops.
- **The hat** is a black top hat with a gold band. He never wears it, because it would hide his white end.
- **The stage** is his own and looks the same wherever he stands: boards, a dark red curtain tied back with gold cord, brass footlights. Only the room's light changes on it. The curtain opens when the first player comes near and closes when the trick is over.
- No player colour is used on any of it.

### Confetti

It comes when a trick ends, won or lost, and at no other time.

- Two small cannons at the sides of the stage throw about 480 pieces over two thirds of a second. The pieces are gold, white, ice, violet and orange. They spread, flutter down, lie still and fade. All of it is gone within five seconds. Nothing has to be swept up, and nothing is left to draw.
- **It never lies over a shot or a warning.** The game's motes are already drawn under both.
- **It never lies over a player,** and that needs one small thing: motes are drawn over bodies today. The confetti gets a small layer of its own at the floor, drawn only while pieces live.
- In the finale it comes only between two phases, once everything of his is out of the air.

## His room

A room kind of its own, `magician`, with a top hat as its sign on the map and over a door. There are no foes in it, it never seals, and you can leave in the middle of a trick.

- **Size:** about 480 by 352 units, one template for the crypt and one for the graveyard. The whole room then fits one view, so nobody loses sight of the hats and the camera needs nothing new. The stage stands against the north wall, so the doorways are west, east and south.
- **In the world run:** a dead end off the way to the boss, on top of the other rooms, so it takes no fight's place and you can pass it by. At most one a biome, at a chance of 0.5. A first world holds two biomes, so a party that looks everywhere meets him about once a run.
- **In the chamber run:** one of the two or three doors, from the level's third row on and at most once a level. Never the only door: a room of one door never leads to him.
- **One trick a visit.** A bell stands at the front of the stage. The first player who strikes it, or steps up and presses A, starts the trick. After that he takes his bow and the room is cleared.

### Rules for every trick

1. **Nobody waits.** Each player plays for their own reward. A player who stands aside, arrives late or is downed holds nothing up, because every choice ends on a clock.
2. **What you see is what happens.** The star really is under the hat it is under, and the odds on the board are the odds that are rolled.
3. **You lose nothing you did not stake.** Only the card trick takes a stake.
4. **Another trick each time,** in a fixed order: hats, card, scarf, and round again. The first three meetings show all three.

### 1. Three hats

A gold star goes under one of three hats on the floor in front of the stage. The gloves shuffle them, and then you pick.

- **Three rounds, each faster.** The numbers are a first guess, to be tuned by play:

| Round | Swaps | Seconds a swap | What is new |
| --- | --- | --- | --- |
| 1 | 5 | 0.55 | one swap at a time |
| 2 | 7 | 0.42 | one starts before the last has ended |
| 3 | 9 | 0.32 | now and then all three move in a ring |

- **It is a game of looking, never of luck.** Every swap is a full path along the floor that you can follow. No hat jumps, none is hidden, and the star never changes hats.
- **Picking:** stand at a hat. A small lamp in your colour lights on it, as at a chamber door. The hats lift when every standing player has been at a hat for a second, or after 6 seconds. Players may share a hat, and four can play as easily as one.
- **What it gives, each player their own:** three right is a pick from his table (below), two right 15 coins, one right 5 coins, none only the confetti. A blind guess gets all three once in 27 tries.
- **The whole trick** takes about 40 seconds.

### 2. A card in the hat

You give one card, and something comes out. The board beside the hat shows the six things it can be, **each exactly one in six**, before you give anything:

| On the board | What comes out |
| --- | --- |
| A rabbit | nothing: the card is gone |
| A card, twice on the board | another card of the same rarity and level |
| A card with an arrow | a card one rarity higher, at the same level |
| Two cards | your own card, and a copy of it |
| A card with two dots | your own card, one level up |

- **Is it fair?** It leans to the player. By the shop's own prices, what comes out is worth on average 1.6 times a common card and about 1.3 times the dearest. One time in six you lose the card.
- **How you play it:** step up to the hat and press A. Your card bag opens, and you pick the card. The board then shows the six results for that very card, and A gives it. B walks away with everything you had. Only cards in the bag can be given, never one on a staff.
- **One card a player a visit.** Each player has a turn of their own, in any order, and two may choose at once.
- **Edges:** a card at the top level comes back twice in place of a level up. A card of the highest rarity gives another of its own in place of a higher one. Where the save has unlocked no other card of that rarity, that picture shows your own card coming back. The board always shows what is true for the card you hold.
- **The cards come from the run's own pool,** as every drop does, so nothing locked can come out.

### 3. The endless scarf

My own, and the one you play with spells. He pulls a scarf out of the hat, and it does not end. It runs out through the room, tied in knots. **Any hit of any spell opens a knot.** Open them all before he runs out of scarf.

- **30 seconds.** The gloves pull hand over hand, and each pull brings three more knots into the room. One player gets 9 knots, and each further player adds 4.
- **Strength does not matter,** so a weak staff can win. Aim, spread and quick feet do. Every kind of carrier works, melee too.
- **The knots stand still, and the cloth sways between them.** A scarf that slides about under the shots would need moving bodies. That can come later, if this is too easy.
- **What it gives:** all of them is a pick from his table for each player who opened at least one. At least half is 15 coins each.
- At the end the last knot turns out to be tied to the rabbit.

Left for later: a coin that vanishes, and a box you put a friend in.

### What you win

A pick is one of three, each player's own, as at a chest. It rolls from a table of his own, `magician`: a card at level 2, a rare or very rare staff, a ward or another relic, two reward rerolls, and sigils for a third of its weight, as in every chest. Its worth is that of a treasure room's chest, since this too is a room off the way. The coins drop as coins do.

## What remembers that you have met him

- **One number in the save: how many of his tricks this party has played to the end.** It is kept as a rank, the way a boon at the hub is (`SaveMeta`, `ranks`), under his own id. So the save's format does not change. In a run it comes from the host's save with everything else (`RunMeta`), so replays and online play hold it already.
- It is counted as the trick ends, whether the run is then won or lost. A room you looked into and left does not count, nor does a run made with the developer menu.
- The number picks the trick (its place in the order above) and his greeting. A second meeting in the same run counts on from the first.
- **From the fourth meeting on he asks for his finale.** You have then seen all three tricks once, after about three or four runs. A fully unlocked save starts there, so the finale can be tried at once.

## The grand finale (a sketch)

When a run's map is made and the save has his three tricks, a larger room stands where his would: the same stage and sign, with a crown over the hat. Its door is a gather door, as a challenge room's, so a party chooses the fight and nobody walks into it by mistake. Passing it by costs nothing. He is an extra boss, and never the last boss of any place.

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
| The scarf | none | one strip of cloth of about 100 points, and at most 9 knots in the room at once, each an ordinary breakable prop |
| Confetti | none | 12 motes a frame for 40 frames, 480 at most alive. A frame may write 256, with 128 kept for moments like this. It thins with the "Particle amount" setting |

These are counts from the design, not measurements. MG1 measures the room with the benchmark before and after.

**New in the engine:**

| Piece | Where | Modelled on |
| --- | --- | --- |
| A room fill `trick`: which trick, who has picked what, when it is over | `gameplay/flow/trick_rooms.gd`, each trick a small class of its own | the puzzle rooms (`PuzzleRooms`) |
| A trick as data: its numbers, its lines, its rewards | `content/tricks/<id>/` | a puzzle's rules, a folk's lines |
| How he and his gloves are drawn | `gameplay/feel/` | the hub folk |
| Confetti: a mote kind, and its layer at the floor | `content/motes/confetti.tres`, `gameplay/feel/` | the motes there are |
| A menu that gives one card and shows six results | `hud/` | the Spellmerger's menu |
| His count in the save | a rank under his id | the boons |

A fourth trick is then a class and a folder. No existing trick, and nothing in the room, changes for it.

All of a trick is simulation state: it is hashed, saved in snapshots and the same on every machine. Its shuffles and odds are rolled by the run's own chance. The gloves, the cloth and the confetti are drawn from it and never read back.

## What I would build first, and what I would leave

| Step | What | Needs |
| --- | --- | --- |
| **MG1** | His room in the crypt's light, him with his gloves and lines, the three hats, the confetti and his table. Played from the developer menu (Tools, Trial runs) and in no run yet | the owner's yes to the pictures |
| **MG2** | The endless scarf | MG1 played |
| **MG3** | A card in the hat, with its menu | MG1 played |
| **MG4** | The graveyard's room, his count in the save, his places in both kinds of run, his sounds | MG2, MG3 |
| **MG5** | The grand finale, planned on its own first | MG4, and the piece shared with the Shears |

The scarf comes before the card because it needs no new menu, and it shows whether playing tricks with spells is fun.

**I would leave out** for now: music of his own (his room keeps the biome's), a fourth trick, the stage folding out of a trunk as you arrive, and any place for him at the hub.

## Open questions for the owner

| # | Question | I would |
| --- | --- | --- |
| 1 | Is this him: the wand, the gloves, the stage? | build him as in the pictures |
| 2 | Is it fine that the card trick can take a card for good, one time in six? | **Yes.** The board says so before you give anything, and without it there is no gamble |
| 3 | Two or more players, three hats: may they see each other's pick before the hats lift? | **Yes.** Talking about it is half the fun |
| 4 | How often should he turn up? | **About once a run** if you look everywhere, so the finale comes after three or four runs |

## What the pictures staged

The running game drew all six, from a throwaway script that is not in the repository. A script drew his art, the stage, the hats, the board, the cards and the scarf, by the same rules as the game's other sprites. They were then placed by hand as still pictures.

- **Real:** the rooms, the light, the wizards and their shots, the confetti's flight, the Saw and the fan of bolts.
- **Borrowed:** the rooms are the two fountain rooms and the crypt's challenge room. His own is not drawn. In the graveyard, some graves and a lantern behind the stage were hidden.
- **The view** was moved up or down a little to show the stage, and the players' panels were hidden.
- **Not shown right:** `02` has no bell, and the confetti in `03` is still drawn over bodies, though it touches nobody there. In `06` a hidden foe cast the shots, which is why they are not in the enemies' ochre, and the halves are the small art doubled.
