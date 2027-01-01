# Story

## Purpose

Words in the game: **lore** (`lore/`) for world descriptions, **dialogue** (`dialogue/`) for conversations, and **events** (`events/`) for short in-run story moments. Items without a description become writing tasks.

**Built in M2, from part 23** (see docs/milestones/M2-spell-system.md), now that `docs/STORY.md` exists. **A card's description is part of the card** (since 2026-11-05): the one line the builder shows lives in the card's own `.tres` (`description`, content/spells/README.md), so a card is one folder. Dialogue, events and other lore come with their own schema and validator when the first ones are written. The intro's captions (living staffs H6) live in `gameplay/flow/intro.gd` until then; they follow `docs/STORY.md`'s canon.

## Contract

- **A card's description** (`description` in `content/spells/<kind>s/<id>/<id>.tres`): one or two whole sentences on one line, at most **90 characters** (the builder's note shows every card's whole, at both text sizes: `tests/hud/test_radial_builder.gd`), that say truthfully what the card does and nothing else (docs/STORY.md, "What a card says"). No line breaks, no spaces at either end. The validator (`SpellValidator.check_descriptions`, with the line rules of `core/story/story_validator.gd`; run by `tests/content/story/test_lore.gd` and at start in a debug build) reports empty or over-long text and a line that is not one line; a card with none only warns, so a card PR is not blocked by its words. Speech lines are limited to 60 characters: the first speech is what a boss says in its intro (`BossIntro.lines` in the boss's `.tres`, at most three lines; docs/milestones/boss-intro.md), checked by `StoryValidator.check_speech` with the rest of the story (`Registry.validate_story`, `tests/content/story/test_lore.gd`).
- **What a guide says** (hub awakening HA-N, docs/milestones/hub-awakening.md, "The Runekeeper"): a `GuideLines` resource (`core/base/guide_lines.gd`) of its own here, `content/story/<prop id>.tres`, named by the prop's `lines` field (a prop of the role `guide`): `stirs` (at most two: a line as each pulse before the last goes out), `intro` (at least one line, said once it is awake) and `reach` (how near a seat's wizard stands to be talked to). Every line is speech (at most 60 characters, one line), checked by `StoryValidator.check_guide` with the rest of the story (`Registry.validate_story`; `tests/content/story/test_guide_lines.gd`). The first is the Runekeeper's (`runekeeper.tres`).
- **What the Staffsmith says** (docs/milestones/staffsmith.md): `staffsmith.tres`, a `SmithLines` (`core/base/smith_lines.gd`): `greets`, `struck` and `refused`, each said in turn, one line of at most `StoryValidator.MAX_SPEECH_CHARS`.
- **What a hub folk says** (meta progression MP8): its lines live in its own folder, in its `FolkBase` (`content/folk/<id>/<id>.tres`: `rescued`, `waiting`, `at_place`), as a card's description lives in the card's, so a new folk is one folder. Every line is speech (at most 60 characters, one line, at most three a field), checked by `FolkBase.problems` (`StoryValidator.check_speech`; `tests/content/folk/test_folk_data.gd`).
- It must fit the canon and tone in `docs/STORY.md` (written by Claude before this area opens). Do not contradict established lore.
- Text is short and readable by all 4 players at once. Nothing makes one player wait for another, and no choice blocks the others.
- Original writing only: no quotes, names or characters from other works, and no real people.
- Story files, when they exist, are `.json`, are discovered by folder through `core/registry`, refer to other content by id and never call other areas.

## Allowed files

`.json`, a guide's lines as a `GuideLines` `.tres` (above), plus `.license` files. Limit: 1 MB per file (small is better). No code. A card's description is a line in its `.tres` (content/spells/README.md).

## Steps

1. For a card's description: edit the `description = "..."` line of its `.tres`.
2. Keep the structure and ids valid.
3. Run the check below, then open a PR using the template.

## Example to copy

`content/spells/carriers/bolt/bolt.tres`:

```
description = "Fires one shot straight ahead."
```

The text appears in the builder when a player points at the card.

## Validate

```sh
tools/check.sh
```

## Review questions

Besides the general review:

- Does it fit the canon and tone in `docs/STORY.md`?
- Is it concise, clear and free of spelling mistakes?
- Does it add something (character, world, humour) rather than repeat existing text?
