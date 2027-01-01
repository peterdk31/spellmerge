# Audio

## Purpose

Shared sound used by more than one thing: music (`music/`), sound effects (`sfx/`) and the rooms' sound under the music (`ambience/`: the loops and accents an `Ambience` names). Sound that belongs to a single item (a spell's cast sound) lives in that item's folder under `content/`, not here. The rules for how it sounds (families, loudness, variants) are in [docs/STYLE.md](../docs/STYLE.md), "Sound".

## Contract

- Audio depends on nothing. It holds files only, no logic.
- **`.ogg` only.** No `.wav`, `.mp3` or other formats.
- Every asset has an entry in `audio/manifest.json`, or, for the sounds of one content folder, in an `assets.json` in that folder in the same shape. A generated sound's entries are written by the tool (below).
- Music and ambience loops loop without a click and are imported to loop (`loop=true` in their `.import`). An ambience accent starts and ends at silence and does not loop. Sound effects are short, sharp and light, never piercing (docs/STYLE.md, "Sound"), and balanced with the others.
- Names are original. No ripped game audio, no samples of other works.
- Audio is CC-BY-SA-4.0 by default; a file may declare CC0-1.0 or CC-BY-4.0 with a `<file>.license` file.

## Sound ids

- A sound's id is its file's name (`zap` for `audio/sfx/zap.ogg`), found anywhere under `audio/` and under any content item's `sounds/` folder.
- Or `<id>.tres`, an `AudioStreamRandomizer` naming its baked variants in `variants/` beside it (`audio/sfx/<id>/<id>.tres`, `variants/1.ogg` ...); nothing under `variants/` is an id. An `.ogg` and a `.tres` of one id is a registry warning and a test failure.
- Cues (`content/cues`), enemy data (`death_sound`, a phase's held `sound`) and music tracks (`MusicTrack.layers`) name ids; an id with no file is silent, so the game may name a sound before it is made.
- Every sound plays through the Audio service (core/audio) on its bus of `default_bus_layout.tres`: music on `MusicDuck`, effects on `SFX`, rooms on `Ambience`, menus on `UI`.
- A held sound loops while its moment lasts; a track's layers start together, so make them the same length. Ambience ids start `amb_`.

## How soon a sound is heard

A cast or a hit must sound as it is seen (the owner, 2026-12-22). What core/audio does for it:

- **A placed voice (but a bed's accent) starts in the call that plays it** (`PlacedVoice`). Godot's `AudioStreamPlayer2D.play()` alone waits for its next physics step, up to a drawn frame later.
- **A voice plays a variant's own `.ogg`** (`SoundVariants` picks it and its jitter), never the `AudioStreamRandomizer` (but for a bed's accents). In a browser an `.ogg` plays as a sample, at once; Godot has to mix a randomizer itself, behind the web's 50 ms buffer.
- **Every effect is loaded, and on the web decoded, behind the first loading screen** (`sound_warmup.gd`, a LoadTask in `Flow.play_tasks`): everything but `music/` and `ambience/`. So keep an effect or a held loop under 10 s (a test holds it): decoded, a second is about 0.35 MB of the browser's memory, 165 MB for all of them (2026-12-22).
- **In a browser a voice plays an effect's stand-in** (`SampleStreams`): Godot sets up an `.ogg`'s decoder on every play, though the browser plays its own decoded copy: 0.9 ms of the 1.2 a start took, about once a frame in a fight. The stand-in is a moment of silence, readied as the effect is decoded (a menu sound heard before that keeps its own). New code that plays an effect plays `SampleStreams.of(it)`.
- **In a browser no sound says where it is in its play** (`head_include` of both web presets, `export_presets.cfg`): the engine has each sounding sample send the page's main thread a message some 350 times a second, up to 14,000 a second in a crowd, for a position the game never reads. So `get_playback_position()` of an effect stays at its start in a browser: game code never asks it (it is real time, too).
- **In a browser a sound plays from the samples it holds** (`ci/smbot/webswap.py`, on every web export): the engine copies a whole sound each time it starts, 0.2 ms for half a second of it and 1 ms for five, on the page's main thread. Music and the beds are mixed, never samples, so they are not part of it.
- **Music and the rooms' beds are streamed** (`PLAYBACK_TYPE_STREAM`), or a browser would decode each whole on the main thread as it starts, and the game stands still. They go through the 50 ms buffer, which nobody hears in a bed. Leave `audio/driver/output_latency.web` at Godot's 50: lower risks crackling, and nothing that must be on time goes through it.
- A recipe's own attack counts too: a cast or a hit should reach its loudness within a few milliseconds.

What is left is the machine's: the browser's and the system's own buffers, and the headphones. Bluetooth ones add 100 to 200 ms. To tell in ten seconds: play with the computer's speakers or a wired headphone; if the delay goes, it was the headphones.

## How loud a sound is

A file is baked to its family's level (docs/STYLE.md, "Sound"), and the game keeps the balance between the families (the owner, 2026-12-22):

- **A placed sound in the middle of the picture plays at its own level** (`PlacedVoice.MIDDLE`): Godot's pan takes 6 dB off there, and it is put back. Don't make up for it in a file or a call.
- **Everything plays 3 dB down together** (`HEADROOM`, `core/audio/buses.gd`): room for a crowd, since a browser's samples pass no limiter. Measured with four players' spells in a full room over the fight's music, 19 s: no second over full scale, the loudest twentieth at -0.6 dB (at 0 dB down, 47% of the seconds went over).
- A crowd has all 12 one-shot voices busy, so another effect takes a voice, not room. Held loops (16) do add: keep many alike to one or two loops.

## Allowed files

`.ogg` audio, plus Godot's `.import` files, `.license` files and the manifest; and for generated sound a recipe (`<id>.sound.json`), the `AudioStreamRandomizer` of its variants (`<id>.tres`), a sound folder's `assets.json`, shared instruments (`patches/<name>.patch.json`) and a music track's score (`<track>.score.json`). Limits: **5 MB per `.ogg`**, 1 MB for anything else.

## The origin manifest

`audio/manifest.json` is `{"assets": [ ... ]}`, one entry per asset (sorted by `path` by convention):

```json
{
  "path": "audio/sfx/zap.ogg",
  "origin": "ai",
  "author": "Your Name",
  "license": "CC-BY-SA-4.0",
  "tier": "good",
  "tool": "name of the generator",
  "prompt": "the full prompt"
}
```

- `path`, `origin` (`human`, `ai` or `placeholder`), `author`, `license` (an SPDX identifier allowed for assets), `tier` (`placeholder`, `good` or `final`).
- For `origin: "ai"` also `tool` and `prompt`. The tool's terms must allow commercial use; the prompt must not name living artists or franchises.
- Optional: `github` and `source`. Never touch a `quarantined` field.

### Generated sound

A sound made by `tools/sound.py` (tools/README.md) has a folder of its own (`sfx/<id>/`, or a content item's `sounds/<id>/`) holding its recipe `<id>.sound.json`; the bake writes `variants/1.ogg` ... and `<id>.tres` (a one-shot) or `<id>.ogg` (a held loop), and `assets.json`.

- **Never write the baked files by hand:** change the recipe and run `tools/sound.py bake <id>`.
- Sounds are physical models and an orchestra; tools/README.md, "Sound", has how to make a good one, and docs/milestones/sound-remake.md what each element and each kind of sound starts from. A recipe's, score's or patch's `version` is 2.
- Entries add `recipe_hash` (recipe, patches, its family's row in docs/STYLE.md, and the pieces of the engine it is played by), `audio_hash`, `loudness`, `peak`; `prompt` is the recipe's path. `tools/sound.py check` compares them.
- A rebake keeps `tier` while `audio_hash` stays; a changed sound goes from `final` back to `good`.
- The bake fails a sound off its family's level or over its peak (docs/STYLE.md, "Sound"); fix the recipe.
- Hear it before a PR: `tools/sound.py sheet <id> --out <a folder outside the repository>`, and attach the sheet's `.mp4`.
- Variants differ by the recipe's `vary` (seed, pitch, time); for variants that differ in character, name its layers (`name`) and give `each`, one entry a variant (`variants` of them): its `notes`, its `layers` (a named layer's changes, or null to leave it out), its `add` (more layers), its `seconds`, and its `room` and `master`; a change only adds or overwrites keys (`tools/sound_schema.py`, `variant_recipe`).
- Music is a score (`music/<track>/<track>.score.json`: instruments from `patches/`, sections of written lines, the form they are played in, layers); `tools/sound.py bake <track>` writes `<layer id>.ogg` a layer, every one a loop of the same length.

## Steps

1. Add the sound in `sfx/`, `music/` or `ambience/` (a generated one: its recipe, then bake).
2. Add its entry to `audio/manifest.json` (the bake writes a generated one's `assets.json`).
3. Run the checks below, then open a PR with a short video or a note of where it plays, how loud and how it loops.

## Example to copy

- A one-shot: `sfx/enemy_death/` for a blow (its recipe; the bake made the rest), `content/spells/elements/frost/sounds/frost_hint/` for an element's voice, `frost_hum/` beside it for a loop, `content/spells/carriers/bolt/sounds/` for a cast and a hit from one source each.
- Ambience: `ambience/amb_crypt_air/` (a held loop) and `amb_crypt_drip/` (an accent), named by `content/rooms/crypt/crypt_ambience.tres`; the graveyard's are `amb_graveyard_*`, the beach's `amb_shore_*`, the jungle's `amb_jungle_*` and the wizard's castle's `amb_castle_*`. What moves in a room's art has its small sounds on the same voices, few at a time and never over a sound of the fight (`gameplay/feel/room_noises.gd`).
- Menus: `sfx/ui_choose/`, `sfx/ui_back/`, `sfx/ui_deny/`. Pickups: `sfx/pickup_*/`.
- A card's own sounds: in its folder's `sounds/` (`content/spells/carriers/<id>/sounds/<id>_cast/`, named by its `cast_sound`; docs/milestones/sound.md, "Carrier sounds").
- **Patches:** `low_brass`, `horns`, `piano_felt`, `harp_low`, `timpani`, `cymbal_swell`; each one's `notes` say its range and how it is played. The `cello`, `strings`, `choir`, `crowd` and `hide` need none: a score names them as a `source`.
- Music: `music/boss_broom/boss_broom.score.json` (two stacked layers), `music/graveyard_rooms/`, `music/shore_rooms/` and `music/gardens_rooms/` (two: a quiet room, and what a fight adds) and `music/staff_graveyard/` (four, picked by the fight's stage: `MusicTrack.mixes`). `music/castle_rooms/` and `music/boss_snuffer/` have layers heard only as far as the room's candles are lit (`MusicTrack.by_light`). Music made before its place is listed in `WAITING_MUSIC` (gameplay/feel/sound_names.gd). Copy a score's folder, rename it and its layers, and bake.

## Validate

```sh
tools/check.sh                     # the hard rules (file types, sizes, licenses), on your changes
ci/build/build.sh --quick --tests  # import, smoke test and every unit test in Godot
python3 -m unittest discover -s tools   # the sound tool's tests
```

`tools/check.sh` does not check manifest entries; the reviewer does.

## Review questions

Besides the general review (bugs, edge cases, 1–4 players, performance, clarity, fun):

- Does it fit the game's mood, and is it still pleasant on the hundredth listen? Does it sit low, under the fight, or does it cut through?
- Is the volume balanced with the other sounds, and does music loop cleanly?
- Is the origin recorded honestly in the manifest?

History and reasons: [docs/history/audio-README.md](../docs/history/audio-README.md).
