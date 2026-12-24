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

- **`StaffManner`** (gameplay/actor/staff_manner.gd): how a staff carries itself, as numbers. `CreatureLook.manner` names one of the presets in `content/enemies/manners/`: `stray`, `light` (small, quick), `heavy` (iron and stone), `planted` (stuck in the ground: it only bends), `hovering`, `springing` (wide and jumpy), `winding` (draws itself down a long way, and throws itself back). A new kind of carriage is a new `.tres`. With none, a look stands stiff as before (the bosses).
- **`StaffMotion`** (staff_motion.gd): the whole body's springs. `CreatureLook` steps one and draws its `Sprite` and its face by it.
- **`StaffPart`** (staff_part.gd): a loose part, a `BodyPart` on a spring of its own. It can hang plumb (`hang`), lag (`whip`), open with the wind-up (`opens`), be thrown by the cast (`snap`) or a hit (`flinch`), stir (`flutter`), and grow or fade in with the wind-up (`grows`, `fades`). What the cast throws is thrown as the wind-up ends, not at its press.
- **`FlamePart`** (flame_part.gd): a `StaffPart` that is a flame. It licks by itself (`lick`), flares with the wind-up (`swells`), sinks in a daze, keeps its red in the glow, and goes out where it burnt as its body dies (flame_leaving.gd).
- **Death:** a body in parts leaves them (`fling` says how far each flies); one picture breaks into its manner's `pieces` (gameplay/feel/remnants.gd).
- **An elite's ring** goes round every part (gameplay/actor/elite_look.gd), and a body in parts rises out of the floor, or is lit row by row, by its whole height (gameplay/feel/spawn_motions/).

**Every enemy with a manner has the whole table above already**, with its old picture. That is every ordinary one but the Pallbearer.

**What it costs:** the looks of 48 strays and 4 wizards take about 2.9 ms a frame against 1.6 ms before (`tests/benchmark/looks_cost.gd`, headless, one core of a cloud machine): some 15 µs a body and 2 to 3 µs a loose part that swings. Keep a body to about six parts, and leave a part that need not swing at zeros: it costs next to nothing. Parts that move together hang from one that swings (the Cinder Rod's fire), and one not grown yet costs next to nothing too. Set 1 adds about 0.2 ms for the same crowd (2.42 against 2.22 ms on one machine). Every part is on the shared page, so a crowd is still drawn from one texture. The springs of all bodies in one pass would suit the native module (`StaffMotion.step`, `StaffPart.show_pose`), should a crowd need it.

## Loose parts

How to draw an enemy in parts (copy the Splinter or the Rime Crook):

1. Describe its parts in `tools/enemy_parts/<id>.py`, in world units on its 32×32 cell, each with the point it turns about. The file is found by itself. Take its old function out of `tools/enemy_art.py`.
2. `python3 tools/enemy_art.py <id>` writes `content/enemies/<id>/<part>@2x.png`, each cut to what it draws, and `places.json`, the place of each.
3. In the scene, an empty `Sprite` holds a `StaffPart` a part, with the `position` and `offset` of `places.json` and `use_parent_material` on. The order of the nodes is the order they are drawn in. A part hung from another is placed in that part's art pixels, twice the world's (`under` in the parts file works it out).
4. List each picture in `assets.json`; delete the old picture.
5. Look at it: `tests/screenshots/shot_enemy_looks.gd -- --enemies=<id>`.

Rules:

- **Its outline tells it at a glance**, still and in motion, and it is drawn about as wide as it is hit (`tests/content/enemies/test_loose_parts.gd`).
- **What grows as it winds up stays close to the body:** it hides no shot, lane or wizard.
- **Parts, not frames:** the shared texture page is nearly full. Three to nine parts, all on one page with the face.

## Each enemy

**Done to the full:**

- **Splinter** (`light`): a split shard, drawn as large as it is hit. Its two prongs are jaws that gape as it winds up and snap at the cast; twigs flap at its sides; it comes apart by its split.
- **Rime Crook** (`stray`): a crook on a burl. Icicles swing in its curl; as it winds up, frost creeps over it and ice grows out of it, gone once the cast has left.
- **Cinder Rod** (`ember_imp`, `stray`): an iron brazier. Three flames stir over its coals, lean behind it as it walks, flare with the wind-up, sink to embers in a daze and go out as it dies; embers fly as its cast leaves.
- **Storm Fork** (`storm_fork`, `springing`): two prongs like raised arms on a burl. They spring apart as it winds up and arcs leap between them, one over the other; they clap together at the cast.
- **Spitter** (`spitter`, `winding`): a pitcher plant with a beak. It draws its head back, its throat swells with acid and its jaw drops; it spits itself back, its ruff shaking.
- **Tomb Cudgel** (`tomb_cudgel`, `heavy`): a maul with a gravestone for a head, yoked in wood, the haft driven through it. It rocks as it stands. The stone tips back off its collar as it winds up, its carving lights and its shackle swings; it slams over with the cast, and stone chips fly.

**Left, by set** (each enemy is its own folder and its own file in `tools/enemy_parts/`, so the sets share no file but the lines each takes out of `tools/enemy_art.py`):

Set 2, the bones:

- **Bone Husk** (`bone_husk`): a skull loose on its stick. It lolls and rattles, its jaw drops as it winds up; it falls off first as it dies.
- **Bone Scepter** (`bone_scepter`): a glow in its hollow head, void motes drawn into it as it winds up, its knuckles turning one by one.
- **Crypt Mite** (`crypt_mite`): a bundle of splints on a strap. It scuttles, its legs patter, and it bunches up to spring.

Set 3, the graveyard (the Fallen Staffs and the Grave Lantern drawn by `tools/graveyard_art.py`; the props that look like the Fallen Staffs must stay their very picture):

- **Fallen Flame**, **Fallen Frost**, **Fallen Storm** (`fallen_fire`, `fallen_frost`, `fallen_storm`): the earth round the foot cracks and crumbs fall as it strains to pull free; the stone in its head smoulders, frosts over or sparks as it winds up, over the old break in its shaft.
- **Pallbearer** (`pallbearer`): it has a body of parts and a slab already, and no manner: its slab stops shots where it is drawn, so its body may lean and bend but the slab must stay in its place. It strains as it lifts, sinks when it sets the slab down, and is bowled over backwards by what goes past it.
- **Grave Lantern** (`grave_lantern`): its lantern swings on its hook with its flame and its light; the crook bends under it.
