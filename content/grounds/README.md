# content/grounds: ground materials

What the floor of a room's ground is made of, as data (hub rework, [docs/milestones/hub-rework.md](../../docs/milestones/hub-rework.md), "Built for every room"): turf, trodden earth, later flagstones and stepping stones. One folder a material, `content/grounds/<id>/`, holding `ground.json`. A room's shape file names the material of its floor (`"ground": "turf"`) and of each area in it (`"areas": [{"ground": "earth", ...}]`), and `tools/ground_shape.py` draws them (content/rooms/README.md, "A room's ground from a shape"). Since connected biomes CB4 the game reads them too, through the registry (`Registry.get_data`), to draw a room's ground again as it is laid out (gameplay/feel/README.md, "The ground, drawn as a room is laid out").

## Contract

`ground.json`:

| Field | What it is |
|---|---|
| `base` | The colour most of it is. |
| `patches` | Optional: soft patches of another colour (`colour`) wherever smooth noise of these `scales` (pixels, the largest first) is above `above` (0 to 1). |
| `speckle` | Flecks: `[colour, share]` pairs, each that share of its pixels (0.025: one in forty). |
| `fine` | Optional: what only the 2x art shows (ArtDetail), never drawn at 1x: `grains`, `[top, under, share]` triples, a fleck of `top` with a fleck of `under` right below it (a blade of grass, a grain lit from above) on `share` of the 2x pixels. Everything else is drawn at 2x by the same numbers, in world pixels: the same slabs, patches and grit in the same places, with finer joints, lips and flecks (`tools/ground_materials.py`). |
| `slabs` | Optional: irregular flagstones from a seeded cell pattern, never a tile: their `size` (pixels), how far each slab's middle strays (`jitter`, 0 to 1), how much flatter than wide (`squash`), a colour each slab's tone leans toward by chance (`tone`, up to `vary`), the joints' colour and width (`joint`, `joint_width`) and a lit upper edge (`light`, `light_width`). |
| `toward_edge` | Optional: a colour mixed in by noise, more of it the nearer the floor's edge, a wall's or a pit's alike (dust and grit: a material, not a shadow): within `reach` pixels, at most `most` of a pixel, its noise's `scales`. |
| `strokes` | Optional: faint broken arcs going round the area's middle (`centre`; the room's middle for its floor) in `colour`: rings `spacing` pixels apart, a pixel wide, wavering with the angle, `share` of each ring drawn in pieces about 40 px long, from `inner` pixels out (a broom's sweeping, round and round). |
| `marks` | A floor material's own: the colours of what a room's `marks` leave on it ("Marks"): `stone` (its flagstones' tone: anything darker than seven eighths of it is a joint), `worn` (a path's stones, its joints), `edge` (lit, shaded), `earth` (a missing stone's bed, crumbs last), `inlay` (dark, pale, groove), `root` (lit, bark), and one for each thing a stain is `of`. |
| `about` | A line saying what it is (optional). |

A colour is a palette material's shade (`leaf.shadow`) or `#rrggbb`; the hub's grounds may go past docs/STYLE.md's palette (the owner, 2026-11-16). A floor under ground cover is darker than the cover's tufts, so they show over it.

| Material | Used by | Look |
|---|---|---|
| `landing_moss` | the hub's floor and its islets' (docs/milestones/hub-look.md) | cool moss on old stone, in soft patches, clearly lighter than the void |
| `landing_path` | the hub's paths | small worn stones, warmer and paler than the moss |
| `landing_square` | the hub's square and hearth | big old flagstones, the palest ground of the island |
| `black` | none now (the hub's floor until its new look) | one flat near-black, a step off the void's dark; the magic field lives on it (`tools/magic_field.py`) |
| `turf` | none now (the hub's floor until hub awakening HA4) | dark turf, a meadow at night, in soft patches, flecked with Leaf |
| `grave_turf` | the graveyard's floor | grass by night, a cold slate blue, darker than Stone base; the bodies on it are lifted out of the dark (`RoomBase.body_lift`) |
| `grave_earth` | the graveyard's worn patches and paths | `earth`, darker and greyer |
| `earth` | areas (clearings, paths) | trodden earth in Wood's shades, flecked with pebbles |
| `roof_slates` | the castle's roof | wet slates by night in even rows, cool blue and dark, a lit lip on each |
| `flagstone` | the castle's trial (the crypt's floor until its new look) | large irregular flagstones of one cool, quiet Stone, softly jointed, grit toward the floor's edges |
| `dust` | none now (the crypt's drifts until its new look; test fixtures) | dust and grit lying thick enough to hide the stone, a shade darker than the swept stone, in soft patches, heaped a little paler toward the floor's edge (`toward_edge`) |
| `swept` | none now (the broom's ring until its new look; test fixtures) | flagstones swept clean, the strokes of a broom round the area's middle |
| `tomb_flagstone` | the crypt's floor (docs/milestones/crypt-looks.md, "The candle bank") | large irregular flagstones of pale, dusty bone-grey stone (Tomb), a shade under what makes warnings dark (`GroundGlare`) |
| `tomb_setts`, `tomb_flagstone_broad` | the crypt's areas | small worn setts, a shade darker; broad slabs, a little paler |
| `tomb_dust`, `tomb_swept` | the crypt's drifts and the broom's ring | dust thick enough to hide the stone; flagstones swept clean, the strokes of a broom round the area's middle |
| `tomb_causeway`, `tomb_causeway_ns` | the crypt's walkways, west-east and north-south | narrow dressed stones laid across the walkway in courses, the light from the upper left in both |
| `sand`, `wet_sand`, `shallows` | the beach's rooms (docs/milestones/third-place.md) | bright noon sand, the darker sand the sea has just left, and the sea's edge. A ground as pale as these (`GroundGlare.GLARE_FROM`) makes the warnings on it dark, so they show; the shots look as on any ground, their light the fainter the paler it is: check a new pale ground with `tests/screenshots/shot_ground_contrast.gd` |
| `jungle_moss`, `jungle_path`, `jungle_sand` | the jungle's rooms (docs/milestones/third-place.md, BJ2) | deep moss in green shade, quieter than the leaves on it, the damp earth feet have worn through it, and the sandy earth where beach and jungle meet |
| `lawn`, `lawn_light`, `raked_gravel`, `garden_kerb` | the castle gardens' rooms (docs/milestones/castle-gardens.md, CG3) | mown grass in two greens, laid as straight stripes 32 units wide; pale honey gravel (pale enough to glare: the warnings are drawn dark on it, as on sand), its raked lines lying on it (`content/rooms/gardens/lying/`); the narrow edging along the walks |
| `castle_marble`, `castle_tiles` | the castle's halls (docs/milestones/wizards-castle.md, CS2) | the near-black under the marble and the tiles, which are laid over it (content/rooms/castle/lying) |

How a material is drawn is `tools/ground_materials.py`. Areas are drawn in order, a later one over an earlier one (the broom's ring: `tomb_dust` over the hall, then `tomb_swept` inside it).

## Marks

What time and hands left on a room's floor (the owner, 2026-12-23), named in its shape file's `marks`, drawn in order by `tools/ground_marks.py` and in the game by the native module (`native/src/ground_marks.cpp`), whose reference is `gameplay/feel/ground/ground_marks.gd`, the same bytes (change one and you change all three), over the finished floor and before its pits. The room's own floor (its `ground`) must have the `marks` colours above, and a paving's stones must be lighter than its joints' limit. Drawing only. Each has a `kind` and its points `at` (world pixels); they only tint the floor, so its joints show through and it stays quieter than any shot. No two rooms are alike (`tests/gameplay/feel/test_ground_marks.gd`).

| `kind` | What it is |
|---|---|
| `path` | Where feet went: along the points `at`, `width` across; stones a little paler, joints filled with dust. |
| `stain` | Something soaked in, round its point: its `radii`, and what it is `of` (`damp`, `soot`, `wine`, `moss`). |
| `sunk`, `lifted`, `gone` | The flagstone at each point: sunk, lifted, or missing, earth in its bed. A point on a joint takes the nearest stone it finds (a mirrored room's own stones lie elsewhere). Name them before a path, whose dust hides the joints. |
| `inlay` | A worn pattern let into the floor, `radius` out from its point: `star`, `moon`, `squares`, `cross`, `sun` or `rosette`, where a room has a middle. |
| `roots` | A root from the first point toward the second, thinning, finer ones off it. |

## Allowed files

`ground.json` and this README. Limit: 1 MB.

## Steps

- **A new material:** copy `turf/`, rename the folder, change its colours, name it in a shape file and draw the room again (`python3 tools/ground_shape.py <shape file>`).
