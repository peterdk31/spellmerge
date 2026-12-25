# The wizard: the very last boss

**Status: third round, 2026-12-25. A design to choose from; nothing is built.** Every number is a guess to start from. The Favourite's fight before him and the first ending are in [wizards-castle.md](wizards-castle.md).

**What the owner has said:**

- You fight him only "After the first win", right after the Favourite. The run already counts as won. It is enough that one of the players has won before.
- He is the man (choice B of the first pictures). "He should just be insanely difficult to beat. So no need to have any funny quirks." So the tripping, the hitting back, the hiding and the jokes are gone.
- No Toss: nothing of his may look like a staff you dropped.
- The newer bosses "simply look like AI generated art", and "The last mourner was a great designed boss". So he must be able to stand beside the Mourner.

**In one sentence: he plays your own cards better than anybody, always in the same order, and you learn him like a piece of music.**

Pictures, on the branch `shots/claude/wizard-boss-design` (not for merging):

| Picture | Shows |
| --- | --- |
| `15_beside_the_mourner.png` | he, a player and the Mourner in his room, at play size |
| `16_phase_1_the_hand.png` | phase 1: the blade and the ring arrive together |
| `17_phase_2_the_room.png` | phase 2: his eyes are open, and shots hang in the air |
| `18_phase_3_the_night.png` | phase 3: the candles are out, the robe is wide open |
| `19_the_robe_opens.png` | the robe closed, half open and open, larger |

## The look

**A tall man in a robe the colour of night, and inside the robe is the shaft he threw you down.**

- **One closed shape.** The hat runs into the brim, and the brim into a straight robe down to the floor. No belt, no stars, no jewels, no staff in his hand. He never needed one.
- **One family of colours, one light.** Dark violet, and his long white beard is the only bright thing. Your eye finds his face first.
- **A quiet face.** Two closed, level eyes. They open once, in phase 2, and stay open.
- **The detail that tells the story.** When the robe opens there is no lining. There is a black shaft, and in it the eyes of everybody he ever threw away, blinking and looking up at you. The more it opens, the more of them are awake.
- **He moves as one body.** He leans from the floor to the tip of the hat. When he strikes, the whole body is over you as the blade lands, stays there for a moment, and then draws back. An arm never moves alone.

He is about 190 units tall, twice the Mourner and a little less than the Favourite, so that he still reads as a man in his own room, beside his own desk. He is the one boss that is not a staff. He is drawn as she is, by a shader on the pixel grid, so he can lean, open and breathe without a new picture for each pose.

**Judged beside the Mourner:** he holds up in shape, calm and colour. Two weak sides. With his robe closed he is still everybody's idea of a wizard, a pointed hat and a beard; what is his own shows only when the robe opens. And his hem is stiffer than hers, so it needs her care in the build.

The wizard at the desk today, with a green robe and a yellow hat, does not fit him. He would have to be drawn again in this robe, before the player's first win too.

## How it starts

1. The Favourite falls. He writes on.
2. The scratching of the pen stops.
3. He gets up and turns round. It takes a while, because there is so much of him.
4. "I never needed a staff."

That is the only line in the fight. Any player's A moves it on. Everybody is on their feet, with full health.

## What makes it hard, and what keeps it fair

| Hard | Fair |
| --- | --- |
| **He does two or three things at once.** Each is easy alone | **Every attack is shown first,** at least 0.5 seconds before, in the same way each time |
| **Each phase adds one more thing to watch,** and drops nothing | **Always the same order.** No dice. What killed you comes at the same moment next time |
| **He strikes on a beat, and sometimes waits half a beat** | **Nothing kills from full health.** A hit costs 12 to 20 of 100, the hammer 35. **One cast never costs one player more than 35,** however many of its shots hit. The Favourite's copies have such a limit already |
| **Little time to breathe:** one rest of 3 seconds after each big pattern | **No chain of blows.** The game gives no protection after a hit, so the fight must: for 1 second after the hammer or the scythe, no other blow lands |
| **His big patterns fill the room** | **A big pattern is not aimed at you, and there is always a way through it at walking speed.** No dodge card is needed |

**No luck, and he never heals or calls for help.** You can hit him the whole time.

**The hole** stays open and costs what every pit costs. He floats over it, as the Favourite does. He never pulls you toward it, and no way through a big pattern leads across it.

**His head.** He is so tall that it leaves the picture when you stand far below him. While he strikes, he keeps a little below the lowest player, as the Favourite does, so you see his face. In the big patterns he stands still and you walk all the way round him. Then his head may leave the picture for a moment, but his chest, where every shot and every glow begins, does not.

## The fight

He has 3,600 health alone. The Favourite has 1,920.

### Phase 1, the hand: 100 to 70%

**What you learn: his beat.** He walks to you and strikes. Two blades come on the beat, and then the hammer comes half a beat late.

**The order:** blade, blade, hammer, ring. Then the same with the ring between the two blades. Then again from the start. At 70% comes the Lesson.

| What he casts | Cards | Warning | What you do |
| --- | --- | --- | --- |
| **The blade,** twice | `bigger katana` | he leans back, 0.5 s | step out of its reach, then back in |
| **The hammer,** late | `bigger heavy hammer` | he rises, 0.8 s, and a ring on the floor | wait for it. Whoever leaves on the beat walks back into it |
| **The ring** | `nova plus_three slow reach bolt` | a glow at his chest, 0.8 s | stand in a gap |
| **Big pattern: the Lesson,** 12 seconds | the ring every 1.2 s, and arms that turn: `faster_casting faster_casting nova slow reach void bolt` | he stops in the middle and lifts both hands | walk round him with the arms, and through each ring |

- **What kills a good player:** the hammer. You have learned the two blades and move too early. And the ring that comes while you look at the blade (picture 16).
- **A perfect player** stays close. The space beside him is the safest in the room, and the only one from which every build can hit him.

### Phase 2, the room: 70 to 35%

**What you learn: to think of where you will stand.** His eyes open. Everything from phase 1 goes on, and now his shots stop in the air, wait, and fly on.

**The order:** hanging ring, blade, blade, needle. Seals, blade, hammer. The answer. Then again from the start. At 35% comes the Breath.

| What is new | Cards | Warning | What you do |
| --- | --- | --- | --- |
| **The hanging ring** | `nova plus_three linger bolt` | a glow at his chest, 0.8 s | do not stand behind a shot that hangs. It will move again |
| **The five seals** | `penta rune` | five signs on the floor | leave by the way that is still open |
| **The needle** | `reach javelin` | a thin lane, 0.7 s | one step aside, late |
| **The answer** | `deflect bigger scythe` | he leans back with both arms wide, 0.9 s, then turns three times in 1.5 s | **stop shooting.** Shots that meet the blade fly back at you. Beams, blades and pools do not |
| **Big pattern: the Breath,** 14 seconds | the hanging ring every 1.2 s, the turning arms, and a ring from the void: `nova slow reach void bolt` | he lifts both hands, and his robe opens half way | walk with the arms, and pass a hanging ring while it hangs |

- **What kills a good player:** the needle, into the one gap you had chosen. And your own build, if you never stop shooting.
- **A perfect player** keeps two ways out open and lets the blade come first, since it shows where he will stand.

What flies back can never cost you more than 20 in one answer, however strong your build is.

### Phase 3, the night: 35 to 0%

**What you learn: to do all of it in the dark.** The candles go out one by one. His robe is wide open, and the eyes in it, the shots and the players are the light that is left. Every shot and every warning glows, so nothing that can hurt you is ever hard to see.

**The order:** hanging ring, scythe, three quick shots. Seals, needle, hammer. The pull, alone. Then again from the start, without the pull the second time. At 10% comes Everyone.

| What is new | Cards | Warning | What you do |
| --- | --- | --- | --- |
| **The scythe,** in place of the blades | `bigger scythe` | he leans far back, 0.6 s | step far out. It goes all the way round him, so no side is safe, and close to him is the worst place |
| **The pull** | `black_hole` | a dark spot grows, 1.0 s | walk away from it early. He does not strike while it pulls |
| **Three quick shots** | `faster plus_two void bolt` | his hand points, 0.6 s | keep moving, one way |
| **Big pattern: Everyone,** 18 seconds, at 10% | four voices, one after another: the turning arms; `nova plus_three linger bolt`; `nova plus_three slow reach void bolt`; `nova plus_two linger reach void bolt` | he stands still, and all the eyes in the robe open | everything you have learned, in the order you learned it |

**Everyone is the end of the fight.** The first three voices you know from the Lesson and the Breath. The fourth is new, and puts two of them together: a ring from the void that hangs. They come in 3 seconds apart. You can hit him throughout. If he still stands afterwards, he begins it again.

- **What kills a good player:** hurry. He has 10% left, and you stop dodging to finish him.
- **A perfect player** does not hurry. The last 18 seconds are walked like the first 12.

## How long, how many tries

| | Guess |
| --- | --- |
| One win, a normal build | about 4 minutes, of which about 45 seconds are big patterns |
| Tries for a good player | 20 to 40 |
| The first try | ends in phase 1, after about 40 seconds |

**The way back is the real problem.** He comes at the end of a whole run, so one try a run would mean 20 to 40 won runs. **I would give three tries a visit.** That is still 7 to 14 won runs before you beat him for the first time. It is a lot, and right for the hardest fight in the game, but it is the owner's to say. If you fall, he goes back to his desk, you stand up at the door, and he begins again from the start: his health full, yours full, your build as it was. After the third try he drops you down the hole. The run stays won.

**A strong build does not skip him:**

- **Each phase ends with its big pattern.** His health stops at 70, 35 and 10%, he casts it at once, and his health moves again when it is over. In Everyone it moves again after 9 seconds, so you can win during it. A mark on his health bar shows it, so nobody thinks the damage is lost by mistake.
- **More damage makes the fight shorter, not empty.** The strongest build still meets all three big patterns, about 35 seconds in which he cannot be beaten.
- **The answer** punishes a build that shoots without looking. It does nothing to blades and beams, which have to come close or stand still.
- **Shields, dodges and healing work on him** as on everybody else. A shield takes some of a big pattern, not all of it: there are more shots than it can hold. Not tried yet, and the first thing to measure with real builds.

**One to four players:**

| | Alone | Each extra player |
| --- | --- | --- |
| His health | 3,600 | plus 50%, as the Favourite |
| Blades, hammer, needle | at you | he turns to the next player after each set of three, always in the same order |
| Seals | one set | two sets with two or more players |
| Big patterns | the same | **the same.** More shots would close the ways through |
| A fallen player | the try is over | can be helped up as always, but not during a big pattern |

## His sigils

He may use sigils, as the Favourite does. **I would give him none.** I looked at `copycat`, which casts what you cast. The Favourite's fight already does that, right before him. And a sigil that rolls dice would break "always the same order".

## Would a new card make him better?

**No, I would build none.** The four questions of [BOSS-DESIGN.md](../BOSS-DESIGN.md) were asked of each attack:

- **What he needs is there.** Rings, turning arms, hanging shots, seals, pulls and blades are all player cards already.
- **It is stronger for the story.** He beats you with your own cards. Everything that killed you, you can build yourself one day. A few of the cards, such as `penta`, must be unlocked first.
- **The nearest thing to a wish** is a card that makes a ring with an opening on one side. `nova` with fewer shots does nearly the same, so it would be too close.

## How it ends

He is not killed, and there is no joke.

1. He stands still. The shots in the air go out like candles.
2. His robe falls open, all the way, and he cannot close it.
3. **They climb out.** First one, then ten, then all of them, everybody he ever threw away. They walk past him to the door. Nobody looks back at him.
4. What is left is a small old man in a robe that is too big. It is just a robe now.
5. He looks at you, for the first time properly. He says nothing. He sits down at the desk, and does not pick up the pen.
6. The credits roll over the open door, in the morning.
7. After the credits you stand at the edge of the hole. Far down, somebody blinks. **You jump.**

So the next run starts with a jump and not with a fall: there are still some down there, and now you go to fetch them. [STORY.md](../STORY.md) keeps its first ending, and gets this as its second.

## What you get

**No power.** Whoever has beaten him needs none, and so nobody has to fight him to get stronger.

- **A strip of his robe,** tied round your staff. In it, now and then, a pair of eyes blinks. Everybody in the room with you can see it. It is a look, and changes nothing.
- **The Landing is no longer empty.** In the dark round it there are eyes now, like stars, one more pair for each win over him.
- **Each player who was there gets it,** also one who lay on the floor at the end.

## What it costs

A session is one task given to Claude, from start to finished pull request. These are guesses.

| Work | Sessions |
| --- | --- |
| His look and movement: the shader, the lean, the robe, the eyes, the desk drawn again | 2 |
| The fight: three phases, the fixed order, the health that waits for the big pattern | 2 |
| Three tries, the start and the ending, the strip and the eyes at the Landing | 2 |
| Sound, music on the same beat, tuning with one to four players, the web | 2 |
| **Together** | **8** |

All of it waits for the wizard's room and the Favourite's fight to be finished.

## Risks

| Risk | What I would do first |
| --- | --- |
| **Hard, but not fair.** The big patterns were tested alone, the strikes with shots between them were not proven fair | Before any art: a grey body, the fixed order and a player who has never seen it |
| His head leaves the picture in the big patterns | Look at it with real players. If it disturbs them, he bows while he casts them. The camera is never moved or zoomed |
| Too dark in phase 3 | Shots, warnings and players are drawn over the dark, never under it |
| A dead friend waits a long time | Tries are short: most end within two minutes |
| Web speed. **Not measured** | The pattern Everyone had up to 195 shots in the air at once. Measure this one first, with four players |

## Ideas not taken

- **A, the giant** on his knees, and **C, the shadow** on the floor (first round, pictures 03, 04, 07, 08). The owner chose B.
- **He trips, hit it back, hide behind it** (second round, pictures 05, 06, 09 to 14). The owner: "no need to have any funny quirks".
- **Toss.** The owner: "No! You can already drop a staff, this will only be confusing."

## Questions for the owner

| Question | I would |
| --- | --- |
| 1. Is this his look, with the shaft and the eyes inside his robe? | yes |
| 2. Shall the wizard at the desk be drawn again in this robe? | yes |
| 3. How many tries does one visit give? With three, a first win over him takes about 7 to 14 won runs | three |
| 4. Does he end like this: they all climb out, and you jump by yourself? | yes |
| 5. Is a strip of his robe and the eyes at the Landing enough as a reward, with no power? | yes |
| 6. No new card for him? | none |

## What was checked, and what the pictures fake

- **The card lists** on this page were put through the game's own staff compiler: all cards exist and none is wasted.
- **The three big patterns were cast in the real game,** in a throwaway copy. A search looked for a way through each one on the open carpet at a player's normal speed, and found one. A player then walked that way in the game, and was hit 0 times in all three.
- **A way exists; no person has tried it.** And the ways are narrow: there is room for a mistake of about 6 units in the Lesson and in Everyone, and about 3 in the Breath. Harder versions with more and faster rings left no way on the carpet, so they are not here.
- **They are only the same each time if they begin at the same angle.** When the patterns ran in another order, the same walk was hit. So the fight must set the angle itself.
- **The strikes with shots in between were tried with a dodging bot,** in earlier versions, for 16 seconds and three times each. Phase 1 hit it 4, 9 and 15 times, phase 2 18 to 20 times, phase 3 21 to 83 times. The bot reads blades badly, so this says little about people. But phase 3 was clearly too much, so here the pull, the scythe and the quick shots never come together.
- **Not tried:** the fixed order as a whole, the limit on what one cast may cost, the three tries, the answer against real builds, the ending, four players.
- **The pictures are frames from the real game.** Changed for them: he wears the new look, the wizard at the desk is hidden, he was moved by a script, and phase 3 is darkened by a simple dark sheet that leaves the shelves too bright. In 15 the Mourner was placed there by hand. His health bar stands at 100% in all of them. In 18 one candle still burns. The violet eyes over the candles are the hex that void shots leave on what they hit. In 17 the pattern was cut to 9 seconds so that his face is in view.
