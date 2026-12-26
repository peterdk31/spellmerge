# content/edges: edge styles

How the edge of a room's ground looks, as data (hub rework, [docs/milestones/hub-rework.md](../../docs/milestones/hub-rework.md), "Built for every room"): a coast against the void, the walls of a crack, the rim of a pit. One folder a style, `content/edges/<id>/`, holding `edge.json`. A room's shape file names its style (`"edge": "magic"`), and `tools/ground_shape.py` draws every edge of that room in it (content/rooms/README.md, "A room's ground from a shape"). What the generator drew is in the room's ground scene and its art (the motes written into that scene as `MoteSource` data, which Feel reads); since connected biomes CB4 the game also reads these files, through the registry (`Registry.get_data`), to draw a room's ground again as it is laid out, mirrored or not (gameplay/feel/README.md, "The ground, drawn as a room is laid out"): a style changed here changes the game's drawing at once, and the baked art when the room is drawn again.

## Contract

`edge.json`. Required: `full_width`, `deep` and `lip`; every other part is optional, and an edge without it has none (a `drip` needs a `seam`: the drips take its bands' colours) (the crypt's walls have no seam, glow, rock face or motes; its floating rooms' edge no seam, glow, top or face):

| Field | What it is |
|---|---|
| `full_width` | A crack this many pixels wide or wider has the whole edge (lip, seam, glow, rock face); narrower, each of them fades smoothly with the width, to nothing at a hairline. |
| `deep` | The colour shown down a crack too thin to cut out of the floor (drawn into it, opaque). |
| `seam.colours` | The palette materials (core/base/palette.gd: `fire`, `ice`, ...) the edge's own pixels are drawn in, in bands along the rim, in this order and round again. Never a player's colour nor Blight. |
| `seam.band_length` | How long a band is along the rim, in pixels; the rim's motes take the same bands (`MoteSource.band_length`). |
| `seam.reach` | How far from the rim a pixel still takes the nearest band (cracks and the rock face), in pixels. |
| `lip.width`, `lip.shades` | The band of ground inside the seam, its width at the whole edge and its two colours (dark, then the fleck). |
| `lip.pebbles` | Pebbles on the lip: one every so many seam pixels (`every`), three colours (outline, base, light). |
| `lip.rubble` | Stones and grit fallen along the edge: one every so many edge pixels (`every`), `sizes` pixels across (smallest, largest), three colours (`shades`: the dark row under it, its base, its lit top row). |
| `top` | Where the void is wall, the wall's own top (tools/ground_walls.py): rough stone in `shades` (dark, stone), flecked with `joint`, a lit `rim` along the floor's edge, falling into `deep` from `fade[0]` to `fade[1]` pixels from the floor. |
| `face` | The face of a wall above the floor, the wall the camera looks at: `height` pixels of masonry in courses `course` high and blocks `block` wide, from `shades[0]` at its foot to `shades[1]` at its top, its joints `joint`, a lit top row `light` under a dark `cap`; `foot`: `[colour, rows]`, the floor's rows under it mixed toward that colour (its contact shadow). Outlines only, never a pit. |
| `rock.depth` | The rock face under an edge that faces down: its depth in pixels, from the first to the second number by noise along the edge. |
| `rock.shades`, `rock.strata`, `rock.roots` | Its two stone colours, the colour of its banded strata and of the roots hanging from it. |
| `glow.blurs` | The glow over the edge: `[radius, strength]` pairs, each a blur of the seam at half size (radius in half-size pixels), added together. |
| `rim.kind`, `rim.per_100px`, `rim.every` | The mote kind (content/motes) rising off the rim, how many a second for every 100 px of rim, and how many pixels of edge apart the rim's points are. `rim.colours` (optional): the palette materials its motes take, at random, instead of the seam's bands. A rim round a pit runs with the pit on its left, so its motes go into the pit. |
| `drip.kind`, `drip.per_100px` | The mote kind falling off the bottom of the rock face, and how many a second for every 100 px of it. |
| `shaft` | A pit style's (`pit_edge`): its pits drawn as holes one sees are deep, over the finished ground ("A pit's shaft"). |

**A pit's shaft** (`shaft`; the owner, 2026-12-23: the holes redesigned). Drawn by `tools/ground_pits.py` and in the game by the native module (`native/src/ground_pits.cpp`), whose reference is `gameplay/feel/ground/ground_pits.gd`, the same bytes, after the ground's own drawing: change one and you change all three. It is drawn from the hole's own 8 px cells, not from the shape's oval, so **the edge one sees is the edge one falls from**: the broken lip wanders 4 px at most from its cells' sides. A style with a `shaft` leaves out `seam`, `rock` and `glow`, gives its `lip` no `width`, and its rooms' shapes run no cracks from their pits. Lengths are art pixels (2 a world pixel); shares are per cent.

| `shaft.` | What it is |
|---|---|
| `deep` | The dark at the bottom. |
| `cut` | The floor's own broken thickness, seen under the north lip: its lit top row, the four rows of its face (it breaks 3 to 7 thick), and three of the dark under it, which reach further down where a slab hangs over. The masonry begins level below it. |
| `lip` | The flagstones round the opening (none set on the north side: there the room's own floor is broken off, its joints running out through the edge): their `tones` (the last also the second row in from a lit edge), a lit edge (`light`: the south and east lips, a stone's top and left) and a shaded one (`dark`), a `sunk` stone's tone, how long (`length`) and how deep on the floor (`depth`) a stone is, the share `gone` and the share that `sinks`, and `loose`: how many stones of the lip have a sunk or lifted one out on the floor beyond them. |
| `wall` | The shaft's far wall: the height of each course of stone (`courses`, shorter as they go down), how far each has gone into the dark (`fade`) and what share of its blocks is `missing` (one number a course each), the `block`s' least and most width, their `faces`, the lit top row (`light`) and the `joint`, how far the west side's shadow falls over it (`shade`), and the `most` of the pit's height the wall may fill (a low pit takes fewer courses, through the whole fade). |
| `things` | The colours (light, middle, dark) of what a pit may name in its shaft: `wood` (a `beam`), `stone` (a `stair`'s stump, a broken `pillar`) and `root` (`roots`: two). |
| `below` | The storey far below: the cold light on it (`glow`, three colours, the edge first) and the stones fallen there (`rubble`: top, side). |

A pit that runs out of its room (an island's gap) opens out into the void: no lip and no wall where there is no floor beyond its cells.

A pit of a room's shape names what sticks out of its shaft: `"shaft": [{"kind": "beam", "at": 25}]`, `at` how far along the pit (per cent; it leans toward the middle, and is mirrored with the room). A pit drawn by `points` names a `centre` too, a place inside it, for this alone. Every pit has something of its own, no two alike (`test_ground_pits.gd`).

A colour is a palette material's shade (`leaf.base`, `stone.shadow`) or `#rrggbb`. The hub's styles may go past docs/STYLE.md's palette (the owner, 2026-11-16).

| Style | Used by | Look |
|---|---|---|
| `landing` | the hub and its islets (docs/milestones/hub-look.md) | `magic`'s seam and motes, a broad mossy stone lip with pebbles and rubble, a deep lit rock face |
| `magic` | none now (the hub until its new look) | the elements' light in long bands round the coast, a thin dark stone lip with pebbles, a banded stone face with roots, embers rising and drips falling (`rim_ember`, `rim_drip`) |
| `crypt_wall` | the crypt's halls (`edge`) | a ragged masonry edge, its face of stone courses, a rough top falling into the dark, rubble along its foot; no seam, glow, rock face or motes |
| `grave_edge` | the graveyard's rooms (`edge`; docs/milestones/graveyard.md, "The last light") | `crypt_edge` in the evening's violet: the same slab of earth hanging in the dark |
| `tomb_edge`, `tomb_pit` | the crypt's rooms and holes (`edge`, `pit_edge`) | `crypt_edge` and `crypt_pit` in the crypt's own bone-grey stone (Tomb) |
| `crypt_edge` | the shore's rooms and the castle's trial; the crypt's and the graveyard's until their new looks (`edge`; the owner's second round, crypt rework CR-G) | a slab of floor hanging in the dark: a broken flagstone lip with stones and grit fallen along it, the slab's rock underside hanging under its south edges with roots, dust falling off its edge (`pit_dust`); no masonry, no top or face, no seam or glow. The shape's `void` stays `"wall"`, so its edge is an invisible wall |
| `crypt_pit` | the holes of rooms on `crypt_edge` (`pit_edge`) | the floor fallen in: thick flagstones broken off, their south and east lips lit, the shaft's far wall going down in courses into the dark, cold light on the storey far below, a few stones sunk or lifted round it, dust falling in (`pit_dust`); no seam, no glow, no cracks |
| `garden_edge` | the castle gardens' rooms (docs/milestones/castle-gardens.md, CG3) | a thin, dead straight slate lip with the moon on it, the terrace's dark wall under its south side with creepers down it, and a wide blue-green glow round it: the lawns below, falling off into the night. The shape's `void` stays `"wall"` |
| `castle_dark` | the castle's halls (docs/milestones/wizards-castle.md, CS2) | straight, and only a dark line: the walls and the south board are the room's own pieces (content/rooms/castle/wall) |

A shape file names one style for its outlines and frame (`edge`) and may name another for its pits and the cracks from them (`pit_edge`); each pixel's edge is drawn in the style of the open ground nearest it.

## Allowed files

`edge.json` and this README. Limit: 1 MB.

## Steps

- **A new style:** copy `magic/`, rename the folder, change the numbers and colours, name it in a room's shape file, and draw the room again (`python3 tools/ground_shape.py <shape file>`). `python3 -m unittest discover -s tools` fails while a room drawn in a changed style is not drawn again.
