# How a boss is designed

The bar for the look of every boss and mini boss. [STYLE.md](STYLE.md) says how anything is drawn (the grid, the palette, the outline, the light); this page says what makes a drawing a boss. It was asked for by the owner on 2026-12-24: "Are the other bosses better designed? If not, you must go over them again and really design them well".

## First: it is a staff

**Could a wizard hold it in one hand and walk with it?** Everything in this game that fights is a staff somebody threw away, and a boss is a GRAND staff: bigger, richer, with a strong head, a lean or a curve in its shaft, and a temper. It is never a new body. No basket, heap, crab, bird on legs or creature of rope.

The owner said so on 2026-12-24, of the first proposals, which broke this: "I feel like you are going away from the staff designs again", and "It is fine to stray a bit from the staff designs. But it should still resemble a staff that a wizard could hold".

- **One long shaft**, seen whole and unbroken from the grip to the foot, about half or more of the whole length (a rough guide: judge by eye).
- **A place for the hand**, and nothing in the way of it.
- **A head on top** that is what makes this one special. The face sits in the head.
- **What it does in the fight** (rope, line, earth, light, cloak) hangs from the staff or lies round it, and never replaces the shaft.
- **Size, light, movement and effects** make it a boss.

So start with this sentence: *"It is a staff whose head is a [thing], and its temper is [this], seen in [the bend of the shaft, the face, what hangs from it]."* The test is a picture: `tools/boss_designs/wizard.py` puts any design in a wizard's hand.

## The test

A design passes when every line is a yes. Look at it at the real size of play (one art pixel is one pixel of the 1280x720 picture), beside a player and beside the other bosses.

| # | Question | How to check |
| --- | --- | --- |
| 1 | **Could a wizard hold it in one hand and walk with it?** | Draw the wizard holding it. Then fill it black: everybody must say "a staff" |
| 2 | **Is its black silhouette unlike every other boss's?** | Put it in the row with the others, and ask somebody to name each. All are staffs, so the head and the bend of the shaft must differ |
| 3 | **Is there one strong head?** | Squint. One big shape at the top, and the shaft under it; the rest is small |
| 4 | **Is there a line of force?** | It is in the shaft: a lean, a bend or a twist that says where the staff is going |
| 5 | **Has it a temper?** | Take the eyes away: the way it stands should still say something. Not every boss may have the same tired eyes |
| 6 | **Three or four main colours, and real light and dark?** | One colour covers the most, one is the accent. Head and shaft have a lit side and a side in shadow, seen at real size |
| 7 | **Is its power seen while it stands still?** | A still picture should tell a new player what to be afraid of |
| 8 | **Is its size right beside a player?** | A player is 30 units tall. A mini boss is about 140 to 160 units tall, a boss 160 to 190, the last boss about 200 to 210. (The Broom, the Mourner, the Castaway and the pair are 90 to 130 today; the owner decides whether they grow) An enemy is 30 to 50 |
| 9 | **Does its body do its fight?** | The part that hits you is the biggest or the brightest part of it. Nothing appears from nowhere |
| 10 | **Does a phase change its outline?** | Not only its colour. Told apart in black |
| 11 | **Do you see when it can be hit?** | Its opening is a pose of its own: the shaft bends or falls, or the head gets stuck |
| 12 | **Was it thrown out?** | One sign of that day. (The Favourite is the one exception: it never was) |
| 13 | **Can it be drawn cheaply?** | At most about 12 loose parts on its place's shared picture page, one batch, and a shader only when it really needs one |

The face: the main head's eyes at least 7 units across, sitting *in* the head (under a brow, a brim or a lid that belongs to the object), never floating on it. No mouth is drawn, but a part of the object may do a mouth's work.

## Every boss today, judged

Judged before question 1 was written, so for their strength only. "A pole with a head on it" is no fault in itself: a thin pole with a small head is.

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

**Status: proposals, but for the Fishing Rod's Long Bend, which the owner picked and which is built (`tools/enemy_parts/fishing_rod.py`). The owner picks the others.** The first proposals of 2026-12-24 (the Huddle, the Walking Grave, the Angler and others) were turned down, because they were creatures and not staffs. These are the second ones. They are drawn by `tools/boss_designs/` (`python3 tools/boss_designs/render.py <folder> <module>.<function>.<pose>`) and shown on the branch `shots/claude/boss-design`: a board each (`20_` to `23_` and `25_` to `27_`: 3x, or 2x for the Favourite; in a wizard's hand; real size beside a player; the strongest attack; the opening), the first four in a row (`24_`) and every boss in a row (`28_`), in colour and in black, and full screens in `rooms2/`. The rooms are put together from the game's own floors and props by a script; they are not the running game.

Each fight, joke and place stays as its own page says. Sizes are in world units. The hit shape is the shaft and its foot, as for the staffs of today, unless the table says more. The parts are counted, not measured: every design is meant as one batch and no shader.

| Boss | The staff | Size | Parts | Hit shape |
| --- | --- | --- | --- | --- |
| **Bound Three A, the Braid** (`bound.braid`, my pick) | Three staffs tied together so long ago that they have grown into one twisted shaft. Whoever's turn it is leans out of the top | 98 x 152 | 8 | circle at the foot, about 14 as today |
| Bound Three B, the Sheaf (`bound.sheaf`) | Three straight staffs of three lengths under one long cord | 80 x 155 | 8 | circle at the foot, about 16 |
| **Spade A, the Gravedigger** (`spade.gravedigger`, my pick) | Blade up, lantern out: it wears the ground as a beard, keeps count on its brow, and stands on its T grip | 72 x 154 | 8 | shaft, and the blade above it |
| Spade B, the Stoop (`spade.stoop`) | The shaft has bent over like an old back, and the blade hangs from it | 113 x 149 | 7 | shaft, and the hanging blade |
| Fishing Rod A, the Lure (`rod.lure`) | A carved pike for a head, and its own rod grows from its brow with the bait before its nose | 91 x 155 | 10 | shaft, as today |
| **Fishing Rod B, the Long Bend** (`rod.bend`, my pick) | One great arc from foot to tip, and in its crook a brass reel as big as a shield, with the face in it | 104 x 152 | 10 | shaft and reel |
| **Rake, the Crown** (`rake.crown`) | A springy staff with a crown of tines, that lies in the grass until somebody treads on it | 95 x 156 | 9 | shaft and head |
| **Shears, the Closed Leaf** (`shears.leaf`) | Closed, its two handles are one long shaft and its blades one great leaf of steel, with an eye on each half | 44 x 155 | 8 | shaft |
| **Snuffer, the Hood** (`snuffer.hood`) | A long iron staff with a brass bell for a hood, and the night looks out of it | 97 x 153 | 7 | shaft and bell |
| **Favourite A, the Mirror** (`favourite.mirror`, my pick) | White and gold from top to toe, its gift bow still on, and its head is a mirror. It likes what it sees | 90 x 199 | 9 | shaft |
| Favourite B, the King (`favourite.king`) | The players' own curl as it would dream of itself: all gold, a powdered face, a short cloak with an ermine edge | 118 x 210 | 10 | shaft and cloak |

**Against [mini-bosses.md](milestones/mini-bosses.md):** that page says a mini boss is 88 to 104 units, half of it shaft, and smaller than its place's boss. These keep the shaft but are about 150 units tall, more than the Old Broom, the Last Mourner (about 90 each) and the Castaway (about 125) are today: either those bosses grow, or these are drawn smaller. If the owner picks them, "What a mini boss is" there changes with them; until then it stands.

### What changes, and when it can be hit

| Boss | Phase to phase | Its opening |
| --- | --- | --- |
| The Braid | At half health it springs open, and the three fight on alone, each a whole staff (`bound.apart`) | The heads knock together |
| The Sheaf | The cord loses its windings one by one; with the last one the three fight on alone | The cord has slipped down, and they come apart |
| The Gravedigger | The mud beard falls off, the edge shows sharp, and the tally fills the blade | It swung too hard and sees stars |
| The Stoop | The shaft cracks: it stoops lower and digs faster | Its nose is in the ground |
| The Lure | Its jaw hangs loose, and a second line drops from its brow | The hook is stuck, and it is pulled forward |
| The Long Bend | The reel runs wild, line spills out, and a second hook swings from the tip | The hook is stuck, and the rod is bent double |
| The Crown | It loses tines and its gold bar, and goes after you. Lying flat is a pose of its own (`rake.crown.lying`) | The smack missed: it trembles to its tines |
| The Closed Leaf | The pin pops out: Left and Right fight on, each half a staff with one eye (`shears.half`); then together again on a loose pin | Point down in the lawn |
| The Hood | Soot and wax grow on it with every candle it closes. In the dark only the eyes and the edge of the bell show | Stuck over a candle, the light leaking out under the rim |
| The Mirror | Your cards show in the glass; then it cracks, a loop of the bow falls, and there is plain wood under the paint | It shuts its eyes to be admired |
| The King | Your cards are pinned on its cloak (not drawn); then the curl comes undone, the cloak tears, and there is plain wood under the paint | It shuts its eyes to be admired |

### Those that stay

- **The Castaway and the Last Mourner:** nothing.
- **The Old Broom:** lean the handle back a few degrees, so that it has a line of force. No more.
- **The Crutch and the Cane:** the same parts, heavier (`12_crutch_and_cane_heavier.png`, `tools/boss_designs/pair.py`): posts and shaft about twice as thick, a wider sagging pad, a thicker crook, an old bent back. 105 x 120 and 75 x 128.

### What somebody who saw only the pictures said

One fresh reviewer (Claude, not a person) saw the first four unnamed, in black first, among players, enemies and bosses.

- **Held in one hand:** all eight new ones "barely", because of the big heads; none "no".
- **A boss?** The King 90% and the Mirror 80%. The mini bosses were called strong enemies: the light, the movement and the health bar must do the rest, or they need more yet.
- **Of each pair:** the Braid, the Gravedigger, the Lure and the King. I agree on the first two. I would take the Long Bend, since its bend is the staff, and the Lure is nearly a fish; and the Mirror, since the King's cloak hides the shaft.
- **Watch:** the Mirror and the King share a face and a shaft (only one will be built), and too many have the same half shut eyes.
