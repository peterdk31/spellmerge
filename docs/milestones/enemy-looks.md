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

- **`StaffManner`** (gameplay/actor/staff_manner.gd): how a staff carries itself, as numbers. `CreatureLook.manner` names one of the presets in `content/enemies/manners/`: `stray`, `light` (small, quick), `heavy` (iron and stone), `planted` (stuck in the ground: it only bends), `hovering`, `bearer` (slow, a load before it). A new kind of carriage is a new `.tres`. With none, a look stands stiff as before (the bosses).
- **`StaffMotion`** (staff_motion.gd): the whole body's springs. `CreatureLook` steps one and draws its `Sprite` and its face by it.
- **`StaffPart`** (staff_part.gd): a loose part, a `BodyPart` on a spring of its own. It can hang plumb (`hang`), lag (`whip`), open with the wind-up (`opens`), be thrown by the cast (`snap`) or a hit (`flinch`), stir (`flutter`), and grow or fade in with the wind-up (`grows`, `fades`).
- **`CreatureLook.carried`:** the part the springs move, when not the whole `Sprite`. What hangs beside it stays put: the Pallbearer's slab, a `TurnedPart`, is drawn where it blocks, whatever the body behind it does, and every frame, a slow body's too.
- **`MendedPart`** (mended_part.gd): the upper half of something broken, a `StaffPart` that gets up as its body has come in (`folded`), slumps dazed (`slumps`) and strains off its break as it winds up (`lifts`).
- **Death:** a body in parts leaves them (`fling` says how far each flies); one picture breaks into its manner's `pieces` (gameplay/feel/remnants.gd).
- **An elite's ring** goes round every part (gameplay/actor/elite_look.gd), and a body in parts rises out of the floor by its whole height (gameplay/feel/spawn_motions/).

**Every enemy with a manner has the whole table above already**, with its old picture. That is every ordinary one.

**What it costs:** the looks of 48 strays and 4 wizards take about 1.9 ms a frame against 1.6 ms before (`tests/benchmark/looks_cost.gd`, headless, one core of a cloud machine, quiet; compare two trees run in turn, as that machine's speed drifts). What keeps it there, and what new art keeps to:

- **Slow is stepped every other frame.** While nothing of a body goes further than a pixel or two in two frames (`StaffMotion.slow`), its motion, its parts and its face wait one frame and take both at the next. A hit, a cast's strike and a landing are stepped every frame. A body off the screen is not stepped at all (`Actor.looks_due`).
- **A part is a sprite, and a cheap one:** some 1 µs a step, and none while it does not turn. Keep a body to about six parts, and leave a part that need not swing at zeros.
- **Parts draw with the crowd:** every part is on the shared page of the place it stands in (`CreatureLook._share_layers`). In a room of the web's load (`bench/draw_census.gd`) the change is 2,420 canvas items and 181 draw calls to 2,450 and 189.
- **The springs in the native module** come later, as a task of their own (`StaffMotion.step`, `StaffPart.show_pose`).

**Which piece is for what** (the Old Broom's pieces beside these, gameplay/actor/README.md):

| For | Use |
| --- | --- |
| how an ordinary enemy's whole body stands, walks, winds up, casts and is hurt | `StaffManner` on its `CreatureLook` |
| a part that swings, opens or grows on such a body | `StaffPart` |
| one kind of a boss's cast told from another by how it winds up | `BodyGesture` (`CreatureLook.gestures`), on a layered body with no manner |
| strands: a broom, a mop, a mane | `BrushBody` |
| a tall part that falls over its foot at a death | `BodyPart.topples` (`PartToppling`), on a `StaffPart` too |
| any other part at a death | it flies off by its `fling` |

**Room for art:** each place has a texture page of its own, 2048 px square (`TexturePage`); art met in two places is on both. `tests/core/test_shared_pages.gd` fails before a page is full. A frame here is 64×64 art pixels (a 32-unit cell). Parts take only the art they draw: the Splinter 3,044 art pixels with its gaps, the Rime Crook 4,248, about one frame each. Off the page, and so a draw call of its own: a picture over 1024 px wide or 512 px tall, and a part with its own material. The Pallbearer's slab is one: 48 ways round by 5 stages down, about 115 frames cropped tight.

| Place | Free for its foes | For each foe, at most |
| --- | --- | --- |
| Crypt alone: Splinter, Cinder Rod, Spitter | about 535 frames, with the six that fight in both | 55 |
| Crypt and graveyard: Rime Crook, Storm Fork, Tomb Cudgel, Bone Husk, Bone Scepter, Crypt Mite | counts on both | 22 |
| Graveyard alone: the Fallen Flame, Frost and Storm, Pallbearer, Grave Lantern | about 220 frames, with the six | 22 |

## Loose parts

How to draw an enemy in parts (copy the Splinter or the Rime Crook):

1. Describe its parts in `tools/enemy_parts/<id>.py`, in world units on its 32×32 cell (a taller one says its `room`), each with the point it turns about. The file is found by itself. Take its old function out of `tools/enemy_art.py`.
2. `python3 tools/enemy_art.py <id>` writes `content/enemies/<id>/<part>@2x.png`, each cut to what it draws, and `places.json`, the place of each.
3. In the scene, an empty `Sprite` holds a `StaffPart` a part, with the `position` and `offset` of `places.json` and `use_parent_material` on. The order of the nodes is the order they are drawn in.
4. List each picture in `assets.json`; delete the old picture.
5. Look at it: `tests/screenshots/shot_enemy_looks.gd -- --enemies=<id>`.

Rules:

- **Its outline tells it at a glance**, still and in motion, and it is drawn about as wide as it is hit (`tests/content/enemies/test_loose_parts.gd`).
- **What grows as it winds up stays close to the body:** it hides no shot, lane or wizard.
- **Parts, not frames:** three to nine parts, all on one page with the face; frames only for what no part can do, within the room above.

## Each enemy

**Done to the full:**

- **Splinter** (`light`): a split shard, drawn as large as it is hit. Its two prongs are jaws that gape as it winds up and snap at the cast; twigs flap at its sides; it comes apart by its split.
- **Rime Crook** (`stray`): a crook on a burl. Icicles swing in its curl; as it winds up, frost creeps over it and ice grows out of it, gone once the cast has left.
- **Fallen Flame**, **Fallen Frost**, **Fallen Storm** (`planted`): wizards' staffs, broken and grown together again by grave roots, each lashed its own way (coiled, an arch, one long root to a side). Each comes out of its mound folded over its break and rises on a spring; as it winds up it strains off the break, its roots stretching, its stone lights, and flames stand up, ice grows or the gap in its ring closes in lightning. At rest it is the very picture of its stuck staff: both are drawn by `tools/graveyard_art.py` (`fallen`, `stuck`).
- **Grave Lantern** (`hovering`): much of it was good and is kept: the crook, the lantern, the cold flame. The lantern now hangs on its crook and swings behind it, its flame and its light on it; its glass floods with light as a mending bolt comes.
- **Pallbearer** (`bearer`): its slab, its hat and its bulk are kept. The body behind the slab leans into it, stoops as it sets it down, and throws two root arms up over its head before the hammer comes down.

**Left, by set** (each enemy is its own folder and its own file in `tools/enemy_parts/`, so the sets share no file but the lines each takes out of `tools/enemy_art.py`):

Set 1, the wooden strays:

- **Cinder Rod** (`ember_imp`): its crown is a brazier. The flames in it stir, lean behind it as it walks, flare with the wind-up and go out as it dies, with embers rising off it.
- **Storm Fork** (`storm_fork`): its prongs spring apart and an arc runs between them, closer together as the cast comes. It comes in by `materialize`, whose lit rows are read off the `Sprite`'s own picture (gameplay/feel/spawn_motions/materialize.gd): teach that the parts first.
- **Spitter** (`spitter`): its head swells and its cheeks fill as it winds up; its beak opens and it spits itself back.
- **Tomb Cudgel** (`tomb_cudgel`): its slab head is a weight. It drags as it leans, lifts slowly off its collar and slams down with the cast; stone chips fly.

Set 2, the bones:

- **Bone Husk** (`bone_husk`): a skull loose on its stick. It lolls and rattles, its jaw drops as it winds up; it falls off first as it dies.
- **Bone Scepter** (`bone_scepter`): a glow in its hollow head, void motes drawn into it as it winds up, its knuckles turning one by one.
- **Crypt Mite** (`crypt_mite`): a bundle of splints on a strap. It scuttles, its legs patter, and it bunches up to spring.
