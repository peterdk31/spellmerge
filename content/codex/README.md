# content/codex: the codex's pages

The codex (meta progression MP12, docs/milestones/meta-progression.md, "The codex", decision 5 and answer 28): what the party has found, a page a kind, read at the Archivist's place (`codex`, `content/folk/archivist`). Found by the registry under `codex`; nothing central lists a page, so adding one is adding a folder.

## Contract

- **A page is one folder**, `<id>/<id>.tres`: a `CodexPage` (`core/base/codex_page.gd`, a `PlaceRow` of the place `codex`), with `id` (its folder's name), `shown_name`, `order` (its place in the codex's list, lowest first), its `source` and its milestones.
- **Its source** (a `CodexSource`, a sub-resource) says what it records and lists its entries from the content, never from a list: `CodexReactions` (every reaction of its `table`, `content/spells/reactions.tres`), `CodexFoes` (every enemy and boss that names a biome), `CodexCombos` (MP12b: every combo of the cards' combo files, `content/spells/**/combos/<id>.json`, read by the registry as `ComboRecipe`s, `Registry.combos`; by name, its detail its cards, "Fire + Bolt", its look its cards' icons). A new kind of entry is a new `CodexSource` subclass (and its kind in `CodexSource.KINDS`, with the find the HUD's codex keeper hears for it).
- **A combo is found** when a seat's staffs make it: each of its runs (the distinct card lists of its casts) a contiguous run of cards on one of the caster's staffs (empty slots skipped; a run split across two staffs, or with another card inside, is not it; `ComboRecipe.on_staffs`), told by Spells as one of those staffs is built (`combo_cast(caster, combo)`, `Spells.install_staff`) and heard by the codex keeper for a seat's caster.
- **Seen ids** are the source's kind and the entry's id (`reaction:shatter`, `foe:old_broom`, `combo:burning_bolt`), kept in the save's `codex_seen` set; two pages of one kind share what was seen.
- **Milestones** (answer 28: a little Runedust, never a blueprint): every `every` entries seen pays `every_pays`; the whole page seen pays `full_pays`. Their ids are `codex_<page>_<count>` and `codex_<page>_full`, kept in the save's `milestones` set, each paid once on a save.
- **Recorded in runs only**, view-side (the HUD's codex keeper, `hud/panels/codex_keeper.gd`): never in the hub, a dev run or while a replay plays; nothing of it is in a run's state.

| Page | Order | Source | Every | Pays | Full page |
| --- | --- | --- | --- | --- | --- |
| `reactions` | 0 | `CodexReactions` | 5 | 10 | 30 |
| `foes` | 1 | `CodexFoes` | 5 | 10 | 30 |
| `combos` | 2 | `CodexCombos` | 5 | 10 | 30 |

## Adding one

1. Copy `foes/` to `<id>/`, rename its `.tres`, set its fields (a free `order`) and its source.
2. Run `tests/core/test_codex_page.gd`.

## Allowed files

`.tres`, plus `.uid` and `.license` files. 1 MB per file.

## Tests

`tests/core/test_codex_page.gd`, `tests/core/test_combo_match.gd`, `tests/hud/test_codex_keeper.gd`; screenshots `tests/screenshots/shot_codex.gd`, `tests/screenshots/shot_codex_combos.gd`.
