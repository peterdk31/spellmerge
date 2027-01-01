# content/statuses: how a status looks on a body

Each status (`Combat.STATUSES`) is a thing on or round the body that has it (the owner, 2026-12-24: "Make new VFX that actually shows the status (like a block of ice when frozen etc)"). One folder a status, named by its id: a `StatusLook` file (`<id>.tres`; `core/base/status_look.gd` documents every field) and its shaders. The registry finds it by `id` under `statuses`, so a new status's look is a new folder and no list is edited. Drawn by `gameplay/feel/status_looks.gd` ([gameplay/feel/README.md](../../gameplay/feel/README.md), "Statuses on bodies"), which knows no status by name. Nothing in the game reads it.

## Contract

- **Told apart by shape alone**, also in grey, and from across the room. It shows what the status does.
- **Up to two drawings**, each a shader: `front`, over the body, and `floor`, under every body round its feet (a puddle; the far half of what goes round it). A front includes `gameplay/feel/status_front.gdshaderinc`, a floor `status_look.gdshaderinc`; it says `STATUS_ROW` in its vertex stage and starts from `Body b = STATUS_BODY;` (a front) or `STATUS_FLOOR` (a floor): where the body's line, outline, eyes and floor are, how strong the status is, how much of it is left, how far it has come or gone.
- **It sits on the body**: `on_body` and `edge_at` give a place on the body's own outline (`gameplay/feel/body_outlines.gd`). A bigger body gets more things, and somewhat bigger ones (`b.k`), never the same ones blown up.
- **The eyes stay clear.** A `front` ends with `COLOR = eyes_clear(b, drawn)` and then `COLOR *= tops_shown()` (it goes behind a tall prop with its body; `STATUS_BEHIND` in its vertex stage), and its parts keep off with `off_eyes`, so nothing looks cut. Only a look the body is seen through (`see_through`: the ice) may leave it out; `StatusLook.problems()` names any other.
- **Smooth** (docs/STYLE.md): it comes (`b.shown`), holds and goes (`b.gone`) in motion, and is seen to run out (`b.left`, over its last `ebbs` seconds).
- **A smallest form** (`b.small`): with three or more statuses on one body only the strongest is drawn in full.
- **Less in a crowd**: the uniform `detail` falls from 1 to 0 as more are drawn; leave out what is extra, never what tells the status.
- Colours are two palette materials (`material`, `second`: the shader's `shades`). No textures. Both renderers must compile it.

## Looks

| Status | What it does | Look | Runs out |
|---|---|---|---|
| `burn` | damage over time | one sheet of flame fed by all of the body: it streams up it, joins over its crown, tears off above and trails behind it as it moves; pale and hot near the body, red at its tips (the owner's pick of 2026-12-31; its grain and colours: `gameplay/feel/flame.gdshaderinc`, for anything that burns; its smoke: content/plumes, `burn_smoke`) | the flames sink |
| `chill` | slows; three stacks freeze | ledges of snow with icicles, from the foot to the crown, more with each stack; cold breath; hoarfrost on the floor | the ledges shrink |
| `freeze` | holds still | a rough block of ice frozen to the floor, with lumps at its foot, clouds and air in it and snow on it; the body seen through it | cracks spread; it bursts into shards |
| `soak` | puts fire out, conducts, boosts heals | small drops that run down the body and fall, a wet shine, a puddle of the floor's own water with a ring in it | the puddle shrinks |
| `static` | the next hit jumps to someone near | arcs leaping over the body, round its eyes, and to the floor; its fibres stand up; splinters hover | fewer arcs |
| `gust` | shoves throw it further | a whirl of wind and leaves round its foot | the whirl calms |
| `hex` | hits hurt more and pull it | an ill eye over its head that looks at it and blinks; a ring of runes that keeps drawing in | the eye blinks more |

## Allowed files

`.tres`, `.gdshader`, `.gdshaderinc` and `.uid` files, and this README. Limit: 1 MB per file.

## Example to copy

`soak/`: a front and a floor. Copy it, give it the status's id, and draw from `Body`.

Tests: `tests/gameplay/feel/test_status_looks.gd` (every status has a sound look, what is on is drawn); `tests/smoke/status_eyes.gd` (no pixel over the eyes; needs a display); sheets `tests/screenshots/shot_status_looks.gd`.
