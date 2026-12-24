# How a boss is designed

The bar for the look of every boss and mini boss. [STYLE.md](STYLE.md) says how anything is drawn (the grid, the palette, the outline, the light); this page says what makes a drawing a boss. It was asked for by the owner on 2026-12-24: "Are the other bosses better designed? If not, you must go over them again and really design them well".

## The one mistake to avoid

**A real object with eyes stuck on it.** A pole with a head on top is what an ordinary enemy looks like. The bosses that work have an idea that changes the object: the broom's bristles are a robe, the parasol is a body with a jungle on it, the mourner's ring is a hooded face.

So start with this sentence, and do not draw before it is true: *"It is a [thing], but it looks like a [creature or person], because of [the part that does it]."*

## The test

A design passes when every line is a yes. Look at it at the real size of play (one art pixel is one pixel of the 1280x720 picture), beside a player and beside the other bosses.

| # | Question | How to check |
| --- | --- | --- |
| 1 | **Is its black silhouette unlike every other boss's?** | Fill it black, put it in the row with the others, and ask somebody to name each |
| 2 | **Is there one big shape?** | Squint. One mass should hold about half of what is drawn. Thin parts hang from it; they are not the body |
| 3 | **Is there a line of force?** | One curve or slant runs through the whole body and says where it is going. Never a straight pole with a head on top |
| 4 | **Does one idea turn the object into a character?** | The sentence above. Take the eyes away: it should still look like somebody |
| 5 | **Three or four main colours, and real light and dark?** | One colour covers the most, one is the accent. The big shape has a lit side and a side in shadow, seen at real size |
| 6 | **Is its power seen while it stands still?** | A still picture should tell a new player what to be afraid of |
| 7 | **Is its size right beside a player?** | A player is 30 units tall. A mini boss is about 90 to 130 units at its longest and at least 60 the other way; a boss 100 to 190, and at least 70; the last boss about 200. An enemy is 30 to 50 |
| 8 | **Does its body do its fight?** | The part that hits you is the biggest or the brightest part of it. Nothing appears from nowhere |
| 9 | **Does a phase change its outline?** | Not only its colour. Told apart in black |
| 10 | **Do you see when it can be hit?** | Its opening is a pose of its own: the big shape falls, opens or gets stuck, and the soft part shows |
| 11 | **Is it still a staff that was thrown out?** | You can find the shaft, the grip and the tip, and one sign of the day it was thrown out. (The Favourite is the one exception: it never was) |
| 12 | **Can it be drawn cheaply?** | At most about 12 loose parts on its place's shared picture page, one batch, and a shader only when the big shape really needs one |

The face: the main head's eyes at least 8 units across, sitting *in* the shape (under a brow, a brim or a lid that belongs to the object), never floating on it. No mouth is drawn, but a part of the object may do a mouth's work.

## Every boss today, judged

From the two sheets `1_all_bosses_now.png` and `2_all_bosses_now_silhouettes.png` on the branch `shots/claude/boss-design`.

| Boss | Judgement | Verdict |
| --- | --- | --- |
| **The Castaway** | The parasol is one huge shape, tilted, with three colours and a whole story on it, and the grumpy burl under it is somebody. Its foot is thin, but that makes the top look heavier. | Strong: leave it |
| **The Last Mourner** | One closed shape, one light, one sad face, and nothing else: it is read in a blink. In black it is only a soft bell, so its power is in its light, and that is fine for a ghost. | Strong: leave it |
| **The Old Broom** | The block is a brow and the bristles are a robe, so it is a person at once, and the part that sweeps you is the biggest part. Its handle is a stiff pole straight up, the only weak line in it. | Strong: lean the handle back, no more |
| **The Crutch** | A good face, a wide pad for a head and an outline nobody else has. Under the pad it is all thin sticks, so half of it disappears in a dark hall. | Middling: make it heavier |
| **The Cane** | The crook as a nightcap and the one eyeglass are a real character. Its shaft is only a little thicker than a player's, and the pale crook is the only thing you see from afar. | Middling: make it heavier |
| **The Shears** | The best outline of the weaker ones: an X nobody else has, big and sharp. But the head is a plain ball with eyes pasted on it, both sides are the same, and in black it is a rabbit. | Half good: keep the X's sharpness, find the character |
| **The Favourite** | It is tall, gold and clean, which is right, but it is a spear with a tiny face half way up. The last boss of the game has the smallest face of all, and no part of it is vain. | Weak |
| **The Fishing Rod** | The float is a good face, and the hook tells you what it does. But it is a pole with a ball on it, and the bend, the one thing a fishing rod has, is a small ornament at the top. | Weak |
| **The Rake** | The crown of tines is a good start. The rest is a pole, its face is the size of a small enemy's, and nothing says that it lies in wait. | Weak |
| **The Spade** | Tired eyes in a mud beard: a good joke, too small to see. A narrow blade on a straight pole looks like an ordinary enemy that was stretched. | Weak |
| **The Bound Three** | Three staffs tied together is a good story and a fan is a clear shape. But it is no bigger than ordinary enemies, only the middle one has a real face, and the cord, which is the story, is the smallest thing in it. | Weakest |
| **The Snuffer** | It has never been drawn: there is only its fight and "two pink eyes". | To be designed |

## The new designs

**Status: proposals of 2026-12-24. The owner picks; nothing here is built.** They are drawn by `tools/boss_designs/` (`python3 tools/boss_designs/render.py <folder> <module>.<function>.<pose>`), and shown on the branch `shots/claude/boss-design`: a board each (3x, real size beside a player, the strongest attack, the opening), two full screens each in `rooms/`, and the whole row before and after (`1_`, `2_`, `13_`). The rooms are put together from the game's own floors and props by a script; they are not the running game.

Each fight, joke and place stays as its own page says. Sizes are in world units. Hit shapes are suggestions to start from. The parts are counted, not measured: every design is meant as one batch and no shader.

| Boss | The idea | Size | Parts | Hit shape |
| --- | --- | --- | --- | --- |
| **Bound Three A, the Huddle** (my pick) | The cord has grown into a body: three staffs in one big scarf, holding on to each other | 112 x 117 | 8 | circle, 14 to about 24 |
| Bound Three B, the Wheel | They take turns, so they turn: the head that rolls to the top casts next | 99 x 128 | 7 | circle, 14 to about 22 |
| Spade A, the Undertaker | Turned over: the blade is a long face, the treads a hat's brim, the broken shaft the hat. It measures you with one eye | 84 x 120 | 8 | circle, about 20 |
| **Spade B, the Walking Grave** (my pick) | The blade is a headstone with a tally on it, and the heap goes where it goes | 126 x 110 | 9 | wide and low, the heap: about 50 x 24 |
| Fishing Rod A, the Catch | Bent double under everything it ever caught, the wizard's hat on top | 131 x 115 | 12 | the reel: about 50 x 50 |
| **Fishing Rod B, the Angler** (my pick) | The basket has learned to open by itself: floats for eyes, hooks for teeth, the rod for a lure | 124 x 119 | 12 | the basket: about 80 x 60 |
| **Rake, the Scorpion** | The tines are its legs, and the shaft is the tail that gets you in the nose | 114 x 116 | 10 | the head: about 44 x 36 |
| **Shears, the Heron** | A bird: the blades are its beak, the two halves of the staff its legs, all it ever clipped its feathers | 154 x 130 with the beak | 10 | the body: circle, about 22 |
| **Snuffer, the Night Bell** | A sooty brass bell with all the dark it ever made living under it | 80 x 117 | 7 | circle, about 26 |
| **Favourite A, the Mirror** (my pick) | A hand mirror in a gold sun, still in its gift bow. It likes what it sees | 125 x 196 | 10 | the shaft and bow: about 60 x 90 |
| Favourite B, the King | The players' own curl staff, as it would dream of itself: seven times as tall, all gold, in ermine | 152 x 200 | 12 | the cloak: about 90 x 60 |

**Against [mini-bosses.md](milestones/mini-bosses.md):** that page says a mini boss is 88 to 104 units with a long shaft about half its height, smaller than its place's boss. These proposals are wider and heavier, and in the Walking Grave and the Angler the shaft is a side piece. The Walking Grave is also wider than the Last Mourner is tall. If the owner picks them, "What a mini boss is" there changes with them; until then it stands.

### What changes, and when it can be hit

| Boss | Phase to phase | Its opening |
| --- | --- | --- |
| The Huddle, the Wheel | The cord wears thin, and at half health it snaps: the same three heads fight on alone | The Huddle's cord cinches and the heads knock together; the Wheel falls flat, the stone head on the pile |
| The Undertaker | The hat splits and the mud beard falls off: the bare sharp point shows | Its chin is stuck, and the hat has slid over one eye |
| The Walking Grave | The heap grows, with pegs and bones in it, and the tally fills the blade | The heap slides off: a big head on a thin crooked shaft |
| The Catch | The net tears, and the rod springs up higher with two hooks | The hook is snagged and the net pulls it down |
| The Angler | The lid breaks from its strap and gapes, and a second lure swings out | The hook is snagged and the lid has snapped shut |
| The Scorpion | It loses tines, and drags itself after you while it lies flat | The smack missed: bolt upright, trembling |
| The Heron | The pin pops out, and Left and Right hop apart with one blade, one eye and one leg each; then together again without leaves, on a loose pin | The beak is stuck in the lawn |
| The Night Bell | Soot and wax grow on it with every candle. In the dark only the eyes and the rim's edge show | It sits over a candle, and the light leaks out under the rim |
| The Mirror | Your cards show in the glass; then the glass cracks, a loop of the bow falls, and there is wood under the paint | It shuts its eyes to be admired |
| The King | Your cards are pinned along its cloak (not drawn); then the curl comes undone and the cloak tears | It shuts its eyes to be admired |

### Those that stay

- **The Castaway and the Last Mourner:** nothing.
- **The Old Broom:** lean the handle back a few degrees, so that it has a line of force. No more.
- **The Crutch and the Cane:** the same parts, heavier (`12_crutch_and_cane_heavier.png`, `tools/boss_designs/pair.py`): posts and shaft about twice as thick, a wider sagging pad, a thicker crook, an old bent back. 105 x 120 and 75 x 128.

### What people who saw only the pictures said

Three fresh reviewers (Claude, no people) saw unnamed figures at real size, in black first, among players and enemies.

- Every new design was called a boss, except the Snuffer: twice about even between boss and enemy. The first time it was also said to look like a talking hat from a well-known book, so it was drawn again as a bell. Its eyes were made larger after the last look, and nobody has judged that yet.
- The Angler, the Huddle and the Walking Grave won their pairs each time they were compared. The Mirror won over the King, for being vain in its very shape.
- The Catch, the Wheel and the Undertaker were called the weakest. They are kept as the second directions that were asked for.
- The heavier Crutch was called a boss, the heavier Cane a player or a bystander, once each. The Cane may need more yet.
- The Last Mourner was called an ordinary enemy all three times, and the Broom the one time it was shown. Their size is the reason I see: they are the smallest of the bosses now. Worth a thought when the others grow.
