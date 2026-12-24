# content/isles: what an island across a gap holds

Some fight rooms have an island in a corner, across a gap no walk crosses (content/rooms/README.md, "An island across a gap" and "Ways across a gap"; docs/milestones/across-the-void.md, the owner, 2026-12-23). A folder here is one kind of thing it may hold: `<id>/<id>.tres`, an `IsleKind` (`core/base/isle_kind.gd`), found by its folder. Each island of a run rolls one by `weight`, from the run's seed.

- **`holds`**: `chest` (each seat's own chest, a tier richer), `shop` (a keeper and up to three wares, a shop as any other: gameplay/rewards), `pedestal` (a relic and a staff, the same for the party, first come). A new thing to hold is a value in `IsleKind.HOLDS` and an answer to it in Flow (`_open_isle_shop`, `_tell_isle_gifts`) and Rewards (`_on_isle_gifts_due`).
- **`table`**: its reward table in content/rewards (`isle_chest`, `isle_shelf`, `isle_relic`).
- No island stands in a pocket world, which closes for good (`MapRules.with_isles`, false in its rules).
- **`look`**, `frames`, `fps`, `frame_size`: its keeper, drawn only; **`line`**: what it says as the bridge rises (60 characters at most). The Peddler's look is drawn by `tools/folk_art.py`, listed in `shop/assets.json`.

Tests: `tests/content/rooms/test_isles_drawn.gd` (every kind is sound and fits every island), `tests/gameplay/flow/test_isles.gd` (played).
