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
| 8 | **Is its size right beside a player?** | A player is 30 units tall. A mini boss is about 140 to 160 units tall, a boss 160 to 190, the last boss about 200 to 210. (The Broom, the Mourner and the Castaway are 90 to 130 and stay so: "Leave the sizes", the owner, 2026-12-24. The Spade, the Bound Three, the Crutch and the Cane keep their sizes of today too) An enemy is 30 to 50 |
| 9 | **Does its body do its fight?** | The part that hits you is the biggest or the brightest part of it. Nothing appears from nowhere |
| 10 | **Does a phase change its outline?** | Not only its colour. Told apart in black |
| 11 | **Do you see when it can be hit?** | Its opening is a pose of its own: the shaft bends or falls, or the head gets stuck |
| 12 | **Was it thrown out?** | One sign of that day. (The Favourite is the one exception: it never was) |
| 13 | **Can it be drawn cheaply?** | At most about 12 loose parts on its place's shared picture page, one batch, and a shader only when it really needs one |

The face: the main head's eyes at least 7 units across, sitting *in* the head (under a brow, a brim or a lid that belongs to the object), never floating on it. No mouth is drawn, but a part of the object may do a mouth's work.

## Showing it to the owner

**Put the old body beside the new one,** at the same size, in the same picture, and moving where there is movement. The Braid was picked from a board that showed only itself, and fell when the owner saw it move. A board of a new body also needs: a wizard holding it, a player beside it, its strongest attack and its opening.

## Designing its attacks: would a new card make it better?

A step of its own, before a boss's attacks are settled. The owner, on 2026-12-24, for all bosses: "When designing attacks for the bosses, please make sure to consider if new cards (any type, carrier, modifier etc) would allow for a better boss".

Ask of each attack:

1. **Would a new card make this attack better** than the cards there are? Try to build it from those first (`content/spells/`). A "no" is a good answer.
2. **What does the card do in a player's hands?** There are player cards only, none for enemies alone ([DECISIONS.md](DECISIONS.md)). It must be worth a place in a player's staff without the boss.
3. **How does it differ from the nearest card?** Name that card. Scatter and Relay were cut for being too close to others ([card-audit.md](milestones/card-audit.md)).
4. **The owner says yes before it is built.** Then it comes in a PR of its own, before the fight that uses it.

**The new cards the owner said yes to,** on 2026-12-24. Each is built by a session of its own, and the names are working names:

| Boss | Card | What it does |
| --- | --- | --- |
| **Rake** | Rank, a modifier | The next spell's shots fly side by side instead of in a fan. Its Comb's gaps then stay the same all the way across the room |
| **Snuffer** | Bell, a carrier | Drops a bell over a spot, and nobody and no shot gets in or out for a while. The owner's addition: "When hitting the bell, shockwaves comes out of it damaging nearby foes" |
| **Favourite** | Copycat, a sigil | The staff cannot use its own cards: it casts the closest enemy's last spell |
| **Fishing Rod** | Reel | Said in its own pull request |

Two others, Stitch (for the Shears) and Breaker, are not for now.

## Every boss today, judged

Judged before question 1 was written, so for their strength only. "A pole with a head on it" is no fault in itself: a thin pole with a small head is.

From the two sheets `1_all_bosses_now.png` and `2_all_bosses_now_silhouettes.png` on the branch `shots/claude/boss-design`.

| Boss | Judgement | Verdict |
| --- | --- | --- |
| **The Castaway** | The parasol is one huge shape, tilted, with three colours and a whole story on it, and the grumpy burl under it is somebody. Its foot is thin, but that makes the top look heavier. | Strong: keeps the body; new movement and effects |
| **The Last Mourner** | One closed shape, one light, one sad face, and nothing else: it is read in a blink. In black it is only a soft bell, so its power is in its light, and that is fine for a ghost. | Strong: leave it |
| **The Old Broom** | The block is a brow and the bristles are a robe, so it is a person at once, and the part that sweeps you is the biggest part. Its handle is a stiff pole straight up, the only weak line in it. | Strong: leave it |
| **The Crutch** | A good face, a wide pad for a head and an outline nobody else has. Under the pad it is all thin sticks, so half of it disappears in a dark hall. | Middling. The owner keeps the body: new movement and effects |
| **The Cane** | The crook as a nightcap and the one eyeglass are a real character. Its shaft is only a little thicker than a player's, and the pale crook is the only thing you see from afar. | Middling. The owner keeps the body: new movement and effects |
| **The Shears** | The best outline of the weaker ones: an X nobody else has, big and sharp. But the head is a plain ball with eyes pasted on it, both sides are the same, and in black it is a rabbit. | Half good: keep the X's sharpness, find the character |
| **The Favourite** | It is tall, gold and clean, which is right, but it is a spear with a tiny face half way up. The last boss of the game has the smallest face of all, and no part of it is vain. | Weak |
| **The Fishing Rod** | The float is a good face, and the hook tells you what it does. But it is a pole with a ball on it, and the bend, the one thing a fishing rod has, is a small ornament at the top. | Weak |
| **The Rake** | The crown of tines is a good start. The rest is a pole, its face is the size of a small enemy's, and nothing says that it lies in wait. | Weak |
| **The Spade** | Tired eyes in a mud beard: a good joke, too small to see. A narrow blade on a straight pole looks like an ordinary enemy that was stretched. | Weak. The owner keeps the body: livelier, and a new smack |
| **The Bound Three** | Three staffs tied together is a good story and a fan is a clear shape. But it is no bigger than ordinary enemies, only the middle one has a real face, and the cord, which is the story, is the smallest thing in it. | The owner likes it as it is: only livelier |
| **The Snuffer** | It has never been in the game: there is only its fight and "two pink eyes". | Designed below |

## The new designs

**Status, 2026-12-24:**

- **Picked, the looks to build** at the sizes they are drawn: the Long Bend, the King, the Crown, the Closed Leaf and the Dead Lantern.
- **The Closed Leaf's finish** (the owner, 2026-12-25): of the Shears in the game, "The current one is okay. Rework it a bit to make it look less ai". Shown a light and a firmer rework of the same creature, the owner picked the firmer: no noise, flat steel, grain round the eyes, heavy upper lids, a brow of bark, two clipped leaves, and red twine in place of the orange wrap and its brass bands. How it is done is "The finish", below; the other bosses that are redrawn follow it.
- **The Spade keeps its old body,** exactly as drawn and livelier, with a new smack by the `hammer` card: the shovel's blade is the hammer's head. This is newer than mini-bosses.md's "has no slam". The owner saw it beside the Stoop, and the Stoop is dropped.
- **The Spade's and the Long Bend's finish** (the owner, 2026-12-25): shown today's, a light and a firmer redraw of the same two creatures ("Same creatures, better drawn"), the owner picked the firmer for both, by "The finish", below. The Spade: a blade in two flat planes, its tip ground bright by digging and nicked once by a stone, one shoulder worn by the boot, two iron rivets, and the green rag tied over a split in its shaft; its lids still hang to the outside, for that is its tired face. The Fishing Rod: cane whose light, grain and joints run on through all six lengths, green thread wound beside the brass rings at the joints, a grip of cork discs, and line wound level on the reel. Their parts are drawn by `tools/enemy_parts/`; the designs in `tools/boss_designs/` keep the older finish.
- **The Castaway, the Crutch and the Cane keep today's bodies,** with new movement and effects.
- **The Castaway's finish** (the owner, 2026-12-25): of a light and a firmer rework, "Firmer, and fix the leaves". Calm wood with its grain round the eyes, heavy lids, flat stripes, one creeper up its pole; the parasol's leaves hang tip over stalk, with no rib down them, so grown over it is leaves and not stripes. The Bound Three was redrawn too and turned down: "Keep today's".
- **The Bound Three keep today's body:** the three crossed staffs and their tie exactly as drawn, with the new movement of the branch `claude/bound-three-moves`. The Braid had been picked from its pictures, but when the owner saw it move: "I actually liked the old "bound three" more".

The first proposals (the Huddle, the Walking Grave, the Angler and others) were turned down, because they were creatures and not staffs. Of the staffs, the Sheaf, the Braid, the Stoop, the Gravedigger, the Lure, the Mirror, the Iron Comb, the Horns, the Hood, the Swan Neck and the Keeper were not picked. All of them can still be seen on the branch `shots/claude/boss-design`, but not drawn from here. There, each design has a board (3x, or 2x for the Favourite; in a wizard's hand; real size beside a player; the strongest attack; the opening) and full screens in `rooms2/`. The rooms are put together from the game's own floors and props by a script; they are not the running game.

Each fight, joke and place stays as its own page says. Sizes are in world units. The parts are counted, not measured (a pair of eyes, lids or brows as one): every design is meant as one batch and no shader.

| Boss | The staff | Size | Parts |
| --- | --- | --- | --- |
| **Fishing Rod: the Long Bend** (`rod.bend`, picked) | One great arc from foot to tip, and in its crook a brass reel as big as a shield, with the face in it | 104 x 152 | 9 |
| **Favourite: the King** (`favourite.king`, picked) | The players' own curl as it would dream of itself: all gold, a powdered face, a short cloak with an ermine edge | 118 x 210 | 9 |
| **Rake: the Crown** (`rake.crown`, picked) | A springy staff with a crown of tines, that lies in the grass until somebody treads on it | 95 x 156 | 10 |
| **Shears: the Closed Leaf** (`shears.leaf`, picked) | Closed, its two handles are one long shaft and its blades one great leaf of steel, with an eye on each half | 44 x 155 | 10 |
| **Snuffer: the Dead Lantern** (`snuffer.lantern`, picked) | A street lamp that puts lights out: under its bell, where the light was, sits the dark | 69 x 166 | 8 |

**Against [mini-bosses.md](milestones/mini-bosses.md):** that page says a mini boss is 88 to 104 units, half of it shaft, and smaller than its place's boss. The new ones keep the shaft but are about 150 units tall, more than the Old Broom, the Last Mourner and the Castaway are today. For the look and the size of the picked ones, this page goes first.

### Building one

Each design in the table below is a function that takes its pose and gives a `Staff` (`tools/boss_designs/shapes.py`): its loose `pieces` by name, in the order they are drawn, its `points` and its `hits`, for each pose. This writes every piece as a picture of its own on one canvas, two art pixels a unit, and prints the points and boxes of that pose:

`python3 tools/boss_designs/render.py --pieces <folder> favourite.king.still rake.crown.still`

| Design | Poses | Pieces, back to front |
| --- | --- | --- |
| `rod.bend` | still, pull, open; `rod.hook.still` for the hook alone | line, rod, seat, crank, reel, eyes, lids, brows, hook |
| `favourite.king` | still, cast, admire, undone | shaft, cloak_left, cloak_right, curl, face, eyes, lids, brows, ruff |
| `rake.crown` | still, smack, lying, open | shaft, wrap, tines, bar, leaves, block, eyes, lids, brows, grass |
| `shears.leaf` | still, snip, open; `shears.half.left` and `.right` for each half alone | handle_right, blade_right, socket_right, eye_right, lid_right, brow_right, handle_left, blade_left, socket_left, eye_left, lid_left, brow_left, wrap, leaves, pin, grass |
| `snuffer.lantern` | still, slam, open | shaft, wrap, dark, eyes, arms, glow, bell, wax |

In world units from the `foot` (the end of the shaft, 0, 0), x to the right and y down, in the still pose. `ground` is what stands on the floor: the drawing reaches a little below the foot. A box is left, top, right, bottom:

| Design | Ground | Grip | Neck | Tip | Others | Hit boxes (to start from) |
| --- | --- | --- | --- | --- | --- | --- |
| `rod.bend` | 0, 10 | -11, -39 | -4, -110 | 70, -99 | reel 20, -99 | shaft -20, -110, 6, 0; reel -2, -121, 42, -77 |
| `favourite.king` | 0, 0 | 2, -74 | 7, -109 | 10, -189 | face 9, -151 | shaft -8, -109, 15, 0; head -41, -199, 59, -103 |
| `rake.crown` | 0, 4 | -16, -33 | -6, -75 | 9, -148 | face -3, -90 | shaft -21, -75, 5, 0; head -29, -112, 23, -66; tines -37, -157, 46, -97 |
| `shears.leaf` | 0, 3 | 8, -39 | 11, -78 | 17, -147 | face 12, -88 | shaft -8, -78, 19, 0; face -8, -104, 32, -72; blade_left -2, -150, 17, -90; blade_right 11, -149, 33, -89 |
| `shears.half.left` | 0, 3 | -5, -39 | 2, -76 | -7, -147 | face -9, -86 | shaft -12, -76, 7, 0; face -22, -100, 5, -73; blade_left -21, -149, 2, -86 |
| `shears.half.right` | 0, 3 | 5, -39 | 2, -76 | 10, -147 | face 12, -86 | shaft -5, -76, 12, 0; face -1, -100, 26, -73; blade_right 2, -149, 25, -86 |
| `snuffer.lantern` | 0, 0 | -3, -41 | -2, -84 | -9, -161 | face -3, -95; bell -4, -105 | shaft -10, -84, 7, 0; head -28, -112, 23, -72; bell -35, -155, 23, -98 |

- **The hit boxes are a suggestion**: plain boxes laid round the shaft and the head by eye, and tried in no fight. The Long Bend's upper arc and the King's cloak are left out on purpose, as thin or loose things that should not be hit.
- **The Long Bend's `line` and `hook`** are pieces of the still pose only. Thrown or stuck, the fight's own line runs from `tip` to the hook (`rod.hook.still`).
- **`rod.hook`** is a plain drawing with no pieces or points.
- **The Crown lying down** is stretched along the floor, so its boxes lie flat too. `grass` is a piece of that pose only (and of the Closed Leaf's `open`).
- **The Closed Leaf** loses its `wrap` (the twine) when it snips, for the handles come apart; its `foot`, `grip` and `tip` are then in the middle between the two. A half is made of the whole one's pieces with that side's name, and the `pin`.
- **The Dead Lantern throws its bell** (`bell` and `wax`): `slam` is the bell in the air, on its way down, and `open` is the bell landed over a candle. Its box, its `tip` and the point `bell` (the middle of the rim) go with it. This is how it does what [wizards-castle.md](milestones/wizards-castle.md) calls lowering its cap: it sets the bell over the candle, and cannot turn until it has it back. The rest of that fight is unchanged. Its head is then bare: `dark` stands up like a black flame, a shape of its own to grow into. `glow` is a piece of `open` only.
- **The Dead Lantern's bell stays brass, with its brim.** The owner saw it in silver without one too, and heard why: a yellow pointed hat over a black face with glowing eyes recalls the black mages of a known game series. So when its body is made, keep everything else as far from that look as the picked drawing allows, and never give it a robe or a coat.
- **A shaft that bends** is drawn in one piece here. For springs along it, cut it into lengths of the same line with a brass ring or the rag over each joint.
- **The slam, throw and pull poses** are the end of the move, not a frame to jump to: each eases in from the still pose.
- **The King's pinned cards** and the Long Bend's second hook and spilt line are described and not drawn.

### The finish

The same creature, better drawn. First made for the Shears; `tools/boss_designs/finish.py` has the surfaces.

1. **Keep the creature:** its outline, parts and face, and every file's name, canvas size and pivot. Change the surfaces first, the extras second, the shape last or never.
2. **No scattered noise.** Every mark is placed and has a cause. That is no random texture, not no texture: bare flat wood looks like plastic.
3. **Wood** (`wood`, `grain`, `knot`): big calm planes of light, a few long lines of grain along its length, and rings of grain round an eye, as round a knot.
4. **Sawn wood** (`sawn`): pale and flat, a few saw marks straight across.
5. **Steel** (`steel`): two or three flat planes along the blade, the ones that face the top-left the lightest, never round shading; at most one nick and two short honing marks a blade.
6. **Quiet parts** (`calm`: lids, brows, bands, twine, a pin): a base and its shadow, with no highlight of their own. One thing is loudest, and it is the face.
7. **Big white eyes are fine; the perfectly round stare is not.** A flat lid covers about the top quarter, lower at the nose, in every open frame of the eye and every gaze, and more of the narrowed one (`LID` and `FROWN` in `shears.py`).
8. **An extra stays only with a reason** that fits in a sentence (twine, because it was sawn in two), and shows the creature's habit (leaves clipped straight across).
9. **Look at it in its own room at the game's size,** beside the old one. If it is not plainly the same creature, it went too far.

A boss cut into pieces keeps each piece's box fixed (`BOXES` in `tools/shears_art.py`), so a piece whose drawing shrinks stays where its scene hangs it.

### What changes, and when it can be hit

| Boss | Phase to phase | Its opening |
| --- | --- | --- |
| The Long Bend | The reel runs wild, line spills out, and a second hook swings from the tip | The hook is stuck, and the rod is bent double |
| The King | Your cards are pinned on its cloak; then the curl comes undone, the cloak tears, and there is plain wood under the paint | It shuts its eyes to be admired |
| The Crown | It loses tines and its gold bar, and goes after you. Lying flat is a pose of its own (`rake.crown.lying`) | The smack missed: it trembles to its tines |
| The Closed Leaf | The pin pops out: Left and Right fight on, each half a staff with one eye (`shears.half`); then together again on a loose pin | Point down in the lawn |
| The Dead Lantern | Soot and wax grow on the bell, and at half health it cracks, so that light leaks out when it lands (not drawn) | It has thrown its own bell over a candle, and its head is bare |

### Those that stay

- **The Spade:** its old body, livelier, with the smack by `hammer`.
- **The Bound Three:** today's body, livelier.
- **The Castaway, the Crutch and the Cane:** today's bodies, with new movement and effects.
- **The Last Mourner and the Old Broom:** nothing. They keep their designs and their sizes, and the Broom its straight handle.
