# The enemies' looks

The owner, 2026-12-23: "Also rework every enemy, to give them more animations and better looks/VFX where appropriate!" This is the language every ordinary enemy moves by, what each gets from the shared pieces with no work of its own, and what is left for each, in sets that sessions can take side by side. Bosses keep their own looks.

All of it is drawing: no state, timing or number of the game changes, so a replay stays the same.

## What was missing

Rendered in every state (`tests/screenshots/shot_enemy_looks.gd`), every ordinary enemy was one still picture with a face, moved in whole pixels:

- **Standing and walking:** it bobbed or hopped straight up. It never leaned, bent or squashed.
- **Winding up:** its picture went brighter in two steps. The body said nothing of what was coming.
- **Casting:** no recoil.
- **Hurt:** a flash, the same from every side.
- **Dazed, or its wind-up broken:** it stood as if nothing had happened.
- **Dying:** a puff of motes, the same for wood, bone and iron.

## The language

An enemy is a **living staff**: a stick with a face, standing on its tip. Everything it does turns about that tip, on springs, so it overshoots and settles and nothing jumps (docs/STYLE.md, "Smooth").

| State | What it does |
| --- | --- |
| Stands | sways on its tip and breathes, each a little apart from its neighbours |
| Walks | leans into its way, hops, rocks from hop to hop, squashes as it lands |
| Winds up | rears back from its aim, bows, crouches and draws back; glows in its eyes' colour, pulsing faster and brighter; trembles for the last part |
| Casts | whips over into its aim and is knocked back |
| Is hurt | is knocked over the way the hit went, and shoved along |
| Has its wind-up broken, or is dazed | reels |
| Is frozen | is held as it stands |
| Dies | breaks: a body in parts comes apart by them, one picture snaps across into bands, with its material's motes |
| Arrives | is held upright, then springs up as it has come in |

**A warning only gets clearer:** a wind-up is told by the glow, the body's whole outline, the face, and Feel's lane and ring as before.

## The shared pieces

- **`StaffManner`** (gameplay/actor/staff_manner.gd): how a staff carries itself, as numbers. `CreatureLook.manner` names one of the presets in `content/enemies/manners/`: `stray`, `light` (small, quick), `heavy` (iron and stone), `planted` (stuck in the ground: it only bends), `hovering`, `springing` (wide and jumpy), `winding` (draws itself down a long way, and throws itself back), `rickety` (loose bones: slow to settle), `hopping` (small and quick, on its tip), `lancing` (light, but it does not whip into its cast: a staff that runs foot first), `bearer` (slow, a load before it), `bending` (tall and springy, its foot planted: it leans but keeps its shape; the Fishing Rod). A new kind of carriage is a new `.tres`. With none, a look stands stiff as before.
- **`StaffMotion`** (staff_motion.gd): the whole body's springs. `CreatureLook` steps one and draws its `Sprite` and its face by it.
- **`StaffPart`** (staff_part.gd): a loose part, a `BodyPart` on a spring of its own. It can hang plumb (`hang`), lag (`whip`), open with the wind-up (`opens`), be thrown by the cast (`snap`) or a hit (`flinch`), stir (`flutter`), and grow or fade in with the wind-up (`grows`, `fades`). What the cast throws is thrown as the wind-up ends, not at its press.
- **`FlamePart`** (flame_part.gd): a `StaffPart` that is a flame. It licks by itself (`lick`), flares with the wind-up (`swells`), sinks in a daze, ducks at a hit (`ducks`) and burns low while its body is soaked (`drowns`), keeps its red in the glow, and goes out where it burnt as its body dies (flame_leaving.gd).
- **`StaffStance`** (staff_stance.gd; `CreatureLook.stances`, played by `StancePlayer`): how the whole body stands in one of its moments, laid over its motion: as it WINDS up, RUNS (a dash), is OPEN after an attack (by the opening's cue), or for some seconds AFTER a cast. It leans, sinks, rises, goes along its aim, shakes and tugs harder and harder (a cue at each), whirls round its shaft, shows a mood, and is squashed with a cue as it ends. This is what acts a weak moment of a body in loose parts, which plays no gestures. A body without one pays nothing. It may also stand so while it RESTS: it holds its fire, having just turned a foe (`BodyView.rests`).
- **A flame that is thrown** (`FlamePart.thrown_for`): it goes out as a cast leaves and catches again after so many seconds; its `lamp` follows it and keeps a smoulder (`smoulders`). Put the lamp beside the flame, not under it.
- **`StaffFlight`** (staff_flight.gd; the owner, 2026-12-24: "They can also be drawn like a witches broom, horizontally"): a staff that flies lying down. With `lies` above 0 its `StaffManner` lays it level, head first, about its `grip`, which flies `flies_at` px over its feet: its head and body are drawn where it is hit, and only the shaft trails out. It turns round by swinging up over its tail, so it is never upside down; its nose goes up and down with its way up and down the screen; it rears up as it winds up (`rears_up`), hangs from its head while it is dazed, and comes in standing. The face is moved and never turned, so it reads both ways. The manners `fluttering` and `darting` fly.
- **`FlightPart`** (flight_part.gd): a `StaffPart` of such a staff: it trails as the flight turns (`trails`), or is a wing (`side`, `beats`, `sweeps`), or bursts open as a cast leaves (`bursts`, `stays_open`). As the body lies down, the wing under it folds up past it, so level both beat above.
- **`CreatureLook.carried`:** the part the springs move, when not the whole `Sprite`. What hangs beside it stays put: the Pallbearer's slab, a `TurnedPart`, is drawn where it blocks, whatever the body behind it does, and every frame, a slow body's too.
- **`MendedPart`** (mended_part.gd): the upper half of something broken, a `StaffPart` that gets up as its body has come in (`folded`), slumps dazed (`slumps`) and strains off its break as it winds up (`lifts`).
- **Death:** a body in parts leaves them (`fling` says how far each flies); one picture breaks into its manner's `pieces` (gameplay/feel/remnants.gd).
- **An elite's ring** goes round every part (gameplay/actor/elite_look.gd), and a body in parts rises out of the floor, or is lit row by row, by its whole height (gameplay/feel/spawn_motions/).

**Every enemy with a manner has the whole table above already**, with its old picture. That is every ordinary one.

**What it costs:** the looks of 48 strays and 4 wizards take about 0.3 ms a frame more than before, with every enemy in parts: 2.26 ms against 1.97 ms (`tests/benchmark/looks_cost.gd`, headless, one core of a cloud machine, quiet; compare two trees run in turn, as that machine's speed drifts). What keeps it there, and what new art keeps to:

- **Slow is stepped every other frame.** While nothing of a body goes further than a pixel or two in two frames (`StaffMotion.slow`), its motion, its parts and its face wait one frame and take both at the next. A hit, a cast's strike and a landing are stepped every frame. A body off the screen is not stepped at all (`Actor.looks_due`).
- **A part is a sprite, and a cheap one:** some 1 µs a step, and none while it does not turn. Keep a body to about six parts, and leave a part that need not swing at zeros.
- **Parts draw with the crowd:** every part is on the shared page of the place it stands in (`CreatureLook._share_layers`). In a room of the web's load (`bench/draw_census.gd`) the change is 2,420 canvas items and 181 draw calls to 2,450 and 189.
- **The springs run in the native module** (`BodyKernel.staff_step`, `staff_swing`), one call a body and one for all its loose parts, over rows of numbers (`StaffSprings`, gameplay/actor/staff_springs.gd, which has the twins that run without it). A part that does more than swing (grows, burns, gets up) says so (`StaffPart.moves_by_itself`) and does that part in GDScript (`move_by`). A manner's and a part's numbers are read once, as its motion or its row is made: changing them later changes nothing. Measured in turn with the springs in GDScript: on the web 48 strays and 4 wizards 3.01 to 2.67 ms a frame, 12 strays 1.04 to 0.92 ms (medians of nine).

**Which piece is for what** (the Old Broom's pieces beside these, gameplay/actor/README.md):

| For | Use |
| --- | --- |
| how an ordinary enemy's whole body stands, walks, winds up, casts and is hurt | `StaffManner` on its `CreatureLook` |
| a part that swings, opens or grows on such a body | `StaffPart` |
| a body that jumps as its blow leaves, and what it throws up where it lands | `CreatureLook.leaps`, `lands_cue` |
| a wind-up at another place than the head, or a glow that would wash pale art out | `CreatureLook.winds_at`, `glows` |
| a flame on such a body | `FlamePart` |
| a part of such a body there in some moments only: asleep, up, with one cast, with what a flower bed lends | `MomentPart` |
| an elite with a look of its own | `EnemyBase.elite_scene`: a second scene, the same body but for its look, its parts in `tools/enemy_parts/<id>_elite.py` and `content/enemies/<id>/elite/` |
| a staff that flies lying down, and its wings | `StaffManner.lies` (`StaffFlight`), `FlightPart` |
| one kind of a boss's cast told from another by how it winds up | `BodyGesture` (`CreatureLook.gestures`), on a layered body with no manner |
| strands: a broom, a mop, a mane | `BrushBody` |
| a tall part that falls over its foot at a death | `BodyPart.topples` (`PartToppling`), on a `StaffPart` too |
| any other part at a death | it flies off by its `fling` |

**Room for art:** each place has a texture page of its own, 2048 px square (`TexturePage`); art met in two places is on both. `tests/core/test_shared_pages.gd` fails before a page is full. A frame here is 64×64 art pixels (a 32-unit cell). Parts take only the art they draw: the Splinter 2,400 art pixels with its gaps, the Rime Crook 4,248, about one frame each. Off the page, and so a draw call of its own: a picture over 1024 px wide or 512 px tall, and a part with its own material. The Pallbearer's slab is one: 48 ways round by 5 stages down, about 115 frames cropped tight.

| Place | Free for its foes | For each foe, at most |
| --- | --- | --- |
| Crypt alone: Splinter, Cinder Rod, Spitter, the seven | about 535 frames, with the six that fight in both | 55; the seven 50 |
| Crypt and graveyard: Rime Crook, Storm Fork, Tomb Cudgel, Bone Husk, Bone Scepter, Crypt Mite | counts on both | 22 |
| Graveyard alone: the Fallen Flame, Frost and Storm, Pallbearer, Grave Lantern, Moth Rod | about 220 frames, with the six | 22 |

## Loose parts

How to draw an enemy in parts (copy the Splinter or the Rime Crook):

1. Describe its parts in `tools/enemy_parts/<id>.py`, in world units on its 32×32 cell (a taller one says its `room`), each with the point it turns about. The file is found by itself. Take its old function out of `tools/enemy_art.py`.
2. `python3 tools/enemy_art.py <id>` writes `content/enemies/<id>/<part>@2x.png`, each cut to what it draws, and `places.json`, the place of each.
3. In the scene, an empty `Sprite` holds a `StaffPart` a part, with the `position` and `offset` of `places.json` and `use_parent_material` on. The order of the nodes is the order they are drawn in. A part hung from another is placed in that part's art pixels, twice the world's (`under` in the parts file works it out).
   A part with `carries_face` takes the face with it. A steady stream of motes is a `MoteSource` on a node under the `Sprite`, with `mote_follow` (the Bone Husk's crumbs): keep it to one or two a second.
4. List each picture in `assets.json`; delete the old picture.
5. Look at it: `tests/screenshots/shot_enemy_looks.gd -- --enemies=<id>`.

Rules:

- **One that lies in wait** (`AIProfile.wakes_within`) wears, as a `MomentPart` that is there LYING, the very picture and ground shade of the thing it lies as, so nothing but what is put on it on purpose tells it: no eyes, no sway, no shadow of its own, no elite's ring until it is up. What it is comes UP a part after another; `CreatureLook.wake_cue` plays with it.
- **An enemy is a staff first** (the owner, 2026-12-24): a long slim shaft, at least about half of its height, with a place to grip it (a band, a pair of rings, bare wood) and a tip (its ferrule) it stands on, and at its top the head it was made for, about as wide as it is hit. It may be taller than its cell. No arms, legs or animal bodies: what would be one is part of the head, or a side branch of the shaft. That it was thrown away is told by its shape alone: no worn grip cloth, price tag, mending or dirt added to say so.
- **Its outline tells it at a glance**, still and in motion, and it is drawn about as wide as it is hit (`tests/content/enemies/test_loose_parts.gd`).
- **What grows as it winds up stays close to the body:** it hides no shot, lane or wizard.
- **Parts, not frames:** three to nine parts, all on one page with the face; frames only for what no part can do, within the room above.

## Each enemy

**Done to the full:**

- **Splinter** (`light`): a plain long staff, its upper third split down the middle. The two halves, raw wood inside, are jaws that gape as it winds up and snap at the cast; a snapped twig flaps at its side; it comes apart by its split.
- **Rime Crook** (`stray`): a crook on a burl. Icicles swing in its curl; as it winds up, frost creeps over it and ice grows out of it, gone once the cast has left.
- **Cinder Rod** (`ember_imp`, `stray`): a torch, a small brazier on a long iron-shod rod, no wider than it is hit. Three flames stir over its coals, lean behind it as it walks, flare with the wind-up, sink to embers in a daze and go out as it dies; embers fly as its cast leaves.
- **Storm Fork** (`storm_fork`, `springing`): a long staff whose head is a tuning fork, a bolt for its tip. Its two prongs spring apart as it winds up and arcs leap between them, one over the other; they clap together at the cast.
- **Spitter** (`spitter`, `winding`): a snake staff. A horned viper is wound up a tall wooden shaft and rears off its top. It draws its head back, its throat swells with acid and its jaw drops; it spits itself back, the rattle of its tail shaking low on the shaft.
- **Tomb Cudgel** (`tomb_cudgel`, `heavy`): a maul on a long, stout haft, its head a small gravestone yoked in wood, the haft driven through it. It rocks as it stands. The stone tips back off its haft as it winds up, its carving lights and its shackle swings; it slams over with the cast, and stone chips fly.
- **Bone Husk** (`rickety`): a skull on a staff of one long thigh bone. It lolls and its jaw, hung from one hinge, rattles after it (the face rides the skull: `carries_face`). A long rib lies along the shaft and is its katana: swung out wide of it as it winds up, whipped back in with the cut. Bone crumbs fall from its neck; its skull flies furthest as it dies.
- **Bone Scepter** (`stray`): a slim ivory shaft with rings of void, and at its head two small tusks round a drop of the void, which its eyes look out of. As it winds up the tusks draw apart and the void flares behind it; they clap shut at the cast. The knuckle under its head turns loose, and wisps of void rise off it.
- **Crypt Mite** (`hopping`): the end of a staff, snapped off: a short stick on its ferrule, one eye in a knot of the wood under the splints of its break. It hops on its tip; it bunches up, its bone splint out wide, and springs. Three parts, for it comes in crowds.
- **Fallen Flame**, **Fallen Frost**, **Fallen Storm** (`planted`): wizards' staffs, broken and grown together again by grave roots, each lashed its own way (coiled, an arch, one long root to a side). Each comes out of its mound folded over its break and rises on a spring; as it winds up it strains off the break, its roots stretching, its stone lights, and flames stand up, ice grows or the gap in its ring closes in lightning. At rest it is the very picture of its stuck staff: both are drawn by `tools/graveyard_art.py` (`fallen`, `stuck`).
- **Grave Lantern** (`hovering`): much of it was good and is kept: the crook, the lantern, the cold flame. The lantern now hangs on its crook and swings behind it, its flame and its light on it; its glass floods with light as a mending bolt comes.
- **Pallbearer** (`bearer`): its slab, its hat and its bulk are kept. The body behind the slab leans into it, stoops as it sets it down, and throws two root arms up over its head before the hammer comes down.
- **Shepherd** (`herding`; the owner, 2026-12-28: "A, and its hook shows the wool"): a herder's crook under a hood of fleece, a bell at its neck. The wool in its hook says whether it can throw: there, it can; gone with the ball, it grows back (`MomentPart.grows_back`) before the next. While somebody is a sheep it stands pleased and rings its bell (a `StaffStance` RESTS).
- **Paddle** (`heavy`): an oar, its pale blade hauled back as it winds up while a wave crests over it; the rope at its neck swings after it.
- **Blowpipe** (`winding`): a bamboo tube that swells with breath, leans its mouth at its aim and slides its dart out, then whips back as it blows; a tuft of red feathers stirs at its side.
- **Rain Stick** (`stray`): a storm-blue drum on a long shaft of the same. Strings of drops rattle from its cap at all it does; the cap tips back as it winds up and a great drop gathers on it.
- **Moth Rod** (`fluttering`): a dark rod with a moth for a head, a purple eye on each pale wing, and a thin cold rim round it for the dark. It lies level nearly always, both wings beating above it and its shaft swinging behind; it rears half up to cast, and lies down again.
- **Parasol** (`darting`): a beach parasol in teal and white, a small relative of the Castaway. It flies shut and level, like a dart; it swings upright, draws tighter and shakes as it winds up, which is its warning by outline alone, bursts wide open in the step its ring leaves, stays so a moment and shuts again.
- **Palm Crook** (`casting`): a bent palm trunk, its coconut under a crest of fronds. The trunk is in three lengths, each joint under a ring of its bark, so it bends as the coconut is hauled back; the fronds hang from the nut, whip over after the swing and settle. Its face rides the nut.
- **Torch** (`stray`): green bamboo, a woven bowl and a tall flame. The flame leans behind it as it goes, flares as it winds up, ducks at a hit and burns low while it is soaked (it still casts).
- **The crypt's seven** ([crypt-enemies.md](crypt-enemies.md)), each slumped, whirling or stuck after its trick (a `StaffStance` OPEN, heard once as it begins: `start_cue`):
  - **Brand Stave** (`stray`): an iron crossbar on a tall shaft, a red-hot point at each end. The fire along the bar flares up as it winds up.
  - **Tide Rod** (`stray`): a blue-green orb in a pale cup, a yellow bolt in it, three yellow points on top.
  - **Hoar Stave** (`heavy`): a fan of five ice shards in a knot of dark wood. The long middle one goes into its totem, which wears a copy of its head on a post.
  - **Whirl Rod** (`heavy`): a toothed wheel of bone on a red-wrapped pole. The wheel is gone while it rolls and grows back.
  - **Glare Rod** (`stray`): a tall cut stone of light on a slim black rod. It is dim once the beam is over. The beam leaves its shaft, below the stone ([crypt-enemies.md](crypt-enemies.md), "As they came in").
  - **Twain Staff** (`springing`): two hooks in an S, half red, half grey, which whirl dizzily after a trade.
  - **Root Stave** (`winding`): a crown of crooked roots on a stout stick. It sinks into the floor and bursts out of it, then tugs to get free.

Every ordinary enemy is done.
