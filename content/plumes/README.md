# content/plumes: kinds of smoke plume

A plume is a soft, billowing column of smoke that Feel raises where something smokes: a stream of puffs, each born small and dense, pushed off its source, rising, wandering, growing, thinning and fading out (`gameplay/feel/plumes.gd`, drawn by `plume.gdshader`; nothing in the game reads it). A kind is one `PlumeKind` file (`core/base/plume_kind.gd` documents every field), named `<id>.tres`; the registry finds it by `id` under `plumes`. A new use is a new file; no list is edited.

## Contract

- **What raises it** (a kind may name several, or none):
  - `carriers`: the carrier cards whose flying shots trail it, born `behind` the shot back along its way and spread over `streak` pixels. The card draws its shots with its own shader (`CarrierCard.look_shader`); Feel finds them by it.
  - `statuses`: the statuses (`ElementBase.status_id`) whose bodies give it off while they have one, `lift` pixels over where the body is drawn.
  - A cue's `plume` part (`core/base/cue_base.gd`): it stands where the cue played for its `seconds`, thinning as they run out (a burst's smoke).
  - A `MoteSource` naming it (`MoteSource.plume`, `core/base/mote_source.gd`): a prop in one of its states or a room's art raises it from the middle of where that source's motes leave, while it gives off.
- **Its look is numbers**: `colours` (1 to 3, evenly over a puff's life, alpha its thickness; the last alpha 0, so a puff thins to nothing), `rate` (puffs a second from one source), `size` (across at birth and at the end), `life`, `eject` and `drag` (its push off its source), `rise`, `drift`, `spread`, `billow`, `fade_in`. A new look is a new file, never a shader edit (up to `PlumeKind.KINDS_MOST` kinds).
- **Smooth** (docs/STYLE.md): a puff fades in over `fade_in` of its life and out through its colours; its softness is an effect's.
- **Cost**: Low effects give off 0.4 of every rate, Medium 0.7 (`EffectsQuality.plume_share`), times the "Particle amount"; with particles off none. Every puff is one row of one batch (at most `Plumes.CAP` alive).

## Kinds

`rocket_trail` (the Rocket's flight), `burst_smoke` (the Rocket's burst, `rocket_burst`, and a Blast card's, `fireball`: their cues' `plume` parts), `burn_smoke` (a burning body, status `burn`), `fire_pit_smoke` (a lit fire pit, its `MoteSource`). Each file says what it is by its fields.

## Allowed files

`.tres` and `.uid` files, and this README. Limit: 1 MB per file.

## Example to copy

`burst_smoke.tres`: a new `id` and file name, what raises it, its numbers.

Tests: `tests/gameplay/feel/test_plumes.gd` (every file's `problems()`, what raises each, the settings' share, the ring); sheet `tests/screenshots/shot_plumes.gd`.
