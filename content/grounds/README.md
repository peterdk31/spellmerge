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
| `flagstone` | the crypt's floor | large irregular flagstones of one cool, quiet Stone, softly jointed, grit toward the floor's edges |
| `dust` | areas (drifts) | dust and grit lying thick enough to hide the stone, a shade darker than the swept stone, in soft patches, heaped a little paler toward the floor's edge (`toward_edge`) |
| `swept` | areas (the broom's ring) | flagstones swept clean, the strokes of a broom round the area's middle |
| `causeway` | the crypt's west-east walkways (connected biomes CB12) | narrow dressed stones laid across the walkway in courses, smaller and more even than the flagstones, each lit along its upper joint, grit toward its sides |
| `causeway_ns` | the crypt's north-south walkways and a corner walkway's north arm (connected biomes CB13) | the causeway laid the other way: the same stones, each wider than tall, so the courses still run across the walkway; the light still from the upper left |

How a material is drawn is `tools/ground_materials.py`. Areas are drawn in order, a later one over an earlier one (the broom's ring: `dust` over the hall, then `swept` inside it).

## Allowed files

`ground.json` and this README. Limit: 1 MB.

## Steps

- **A new material:** copy `turf/`, rename the folder, change its colours, name it in a shape file and draw the room again (`python3 tools/ground_shape.py <shape file>`).
