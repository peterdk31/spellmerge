# content/tricks

The Magician's tricks (docs/milestones/magician.md). One folder is one trick: `content/tricks/<id>/<id>.tres`, a `TrickBase` (core/base/trick_base.gd) or a subclass with its numbers. A room kind plays one by naming it (`RoomKind.trick`, with `fill` and `ends` `trick`).

- `greeting`, `before`, `wrong`, `after`: what he says, 60 characters a line at most (docs/STORY.md).
- `rewards`: the reward table (content/rewards) a player who did all of it picks from; `coins`: what a player who did less gets, by how much (the first for one who played and had nothing right; one who never picked gets none).
- `hats` (`HatsTrickBase`): the three hats. `swaps`, `swap_seconds` and `swap_pauses` are a row a round; `rings_from` and `ring_share` say when all three hats may move at once.

A new kind of trick needs its rules in Flow (gameplay/flow/README.md, "The Magician's rooms") and its look in Feel; another set of numbers for the hats is one new folder.

## Tests

`tests/gameplay/feel/test_trick_looks.gd` checks every trick's lines and numbers; `tests/gameplay/flow/test_trick_rooms.gd` plays the hats.
