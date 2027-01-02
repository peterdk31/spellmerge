# content/folk: the hub folk

The hub folk (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and islets"; the owner, 2026-12-15: "Rescued hub folk: characters found in runs (a lost merchant, a smith) move into the hub, each opening a place on a new islet"): living staffs found caged in runs, who move into the hub once freed and keep a place there, each on its own islet (`content/islets/`). Found by the registry under `folk`; nothing central lists one, so adding a folk is adding a folder.

## Contract

- **A folk is one folder**, `<id>/`: `<id>.tres` (a `FolkBase`, `core/base/folk_base.gd`), its look `look@2x.png` and its `assets.json`.
- **`FolkBase`:** `id` (its folder's name, its meta id; never reuse a deleted one's), `shown_name` ("the Wright"), `order` (its place among the folk to rescue, lowest first, each its own), `islet` (the `IsletBase` it moves to, whose `folk` names it back) and `place` (the islet's `place`, the place it keeps: its menu comes with its step, MP9 to MP14), `cage_kinds` (the room kinds its cage may stand in) and `first_biome` (only in the run's first biome), its look (`look`, `frames`, `fps`, `frame_size` in art pixels at 2x detail, its feet at each frame's bottom middle), its `gift` and its lines: `caged` (what it calls out once its guards are down), `rescued` (as its cage breaks, in a world run), `waiting` (to a seat beside its dark rune at the coast) and `at_place` (as it reaches its place). Every line is speech: one line of at most 60 characters (`StoryValidator.check_speech`), at most three a field. A folk's words live in its folder, as a card's description lives in the card's (content/story/README.md).
- **Caged in a run:** a run's cage (`content/props/folk_cage`, a prop a folk) holds the first folk by `order` the run's meta has not rescued, in a room of one of its `cage_kinds` (gameplay/run, `FolkCages`); in a chamber run in the rescue room, and the Wright with the first boss until the others are home ([docs/milestones/rescue-room.md](../../docs/milestones/rescue-room.md)). Only a seat's spell breaks the cage; the folk is kept at once (`folk_rescued`), whatever the run's end, never in a dev run.
- **Its gift** (`gift`, a `FolkGift`, `core/base/folk_gift.gd`; the owner, 2027-01-02: "when first encountering them in a run, they should give a relevant reward if it makes sense"): what the party has of it for the rest of the run, in either kind of run. `effects` (as a hub entry's, `MetaEffect`), with the `picture` seen going to every wizard for them, a reward `table` each player picks one thing from and `potions` a player, any of them together; `line` (what it says as it gives, speech) and `sign_text` (what was given, at most 32 letters).
- **At the hub:** its islet is ready at the next landing; the folk waits beside its dark rune at the coast until a seat raises it, then walks the bridge to its place (gameplay/feel, `hub_folk.gd`).
- **Meta content:** a `FolkBase` is `MetaContent` (held in the meta's FOLK set), so the Unlocked save has every folk rescued.

| Folk | Order | Islet | Place | Caged in (a world run) | Gift |
| --- | --- | --- | --- | --- | --- |
| `wright` | 0 | `wright_islet` | `blueprint_table` | the first biome's boss room | a relic, one of three |
| `scribe` | 1 | `scribe_islet` | `tome` | a treasure, secret or challenge room | every stat +10% |
| `binder` | 2 | `binder_islet` | `pact_stone` | a treasure, secret or challenge room | a level 2 card, one of three |
| `archivist` | 3 | `archivist_islet` | `codex` | a treasure, secret or challenge room | one more choice in every chest |
| `steward` | 4 | `steward_islet` | `perk_satchel` | a treasure, secret or challenge room | two healing potions a player |

## Adding one

1. Copy `scribe/` to `<id>/`, rename its `.tres`, set its fields (a free `order`), and write its lines.
2. Draw its look: add its function to `tools/folk_art.py` (`LOOKS`) and run it, which draws it in its cage too; list the look in its `assets.json`, and add its cage (`content/props/folk_cage/folk_cage_<id>.tres`, copied from another's).
3. Add its islet (`content/islets/README.md`), naming it as its `folk`.
4. Run `tests/content/folk/test_folk_data.gd` and `python3 -m unittest tools.test_folk_art`.

## Allowed files

`.tres`, `.png`, `assets.json`, plus `.uid`, `.import` and `.license` files. 1 MB per file. Original names and art only.

## Tests

`tests/content/folk/test_folk_data.gd`, `tests/gameplay/run/test_folk_cages.gd`, `tests/gameplay/feel/test_hub_folk.gd`, `tools/test_folk_art.py`; screenshots `tests/screenshots/shot_hub_folk.gd`.
