# content/tricks

The Magician's tricks (docs/milestones/magician.md). One folder is one trick: `content/tricks/<id>/<id>.tres`, a `TrickBase` (core/base/trick_base.gd) or a subclass with its numbers. A room kind names those it plays (`RoomKind.tricks`, with `fill` and `ends` `trick`), and the run's seed picks one; a trial run names its own (`RunDefinition.trick`).

- `greeting`, `before`, `wrong`, `after`: what he says, 60 characters a line at most (docs/STORY.md).
- `rewards`: the reward table (content/rewards) a player who did all of it picks from; `coins`: what a player who did less gets, by how much (the first for one who played and had nothing right; one who never picked gets none).
- `settle_seconds`, `roll_seconds`, `finale_seconds`: how long somebody stands on the star to start him, his drum roll, and the end before what it gives.
- `hats` (`HatsTrickBase`): the three hats. `swaps`, `swap_seconds` and `swap_pauses` are a row a round; `rings_from` and `ring_share` say when all three hats may move at once.
- `scarf` (`ScarfTrickBase`): the endless scarf. `knots_a_pull`, `pulls` and `pulls_a_player` say how many knots how many players get; `scarf_seconds`, `pull_seconds` and `slide_seconds` its times; `path` where the knots lie, from the stage's zone's middle, in the order they come; `good_share` how many must be open for the last of `coins`. `wrong` is said as he is nearly out of it.
- `card` (`CardTrickBase`): a card in the hat. `wait_seconds` is how long he waits for the next card, `choosing_seconds` how much longer while somebody stands at the hat, `show_seconds` how long he shows what one card came to. `wrong` is said as the rabbit comes out; `rewards` and `coins` are not used: what comes out of the hat is all it gives.

A new kind of trick needs its rules in Flow (a `TrickPlay`; gameplay/flow/README.md, "The Magician's rooms") and its show in Feel (a script extending `trick_show.gd`); another set of numbers for the hats is one new folder.

## Tests

`tests/gameplay/feel/test_trick_looks.gd` checks every trick's lines and numbers; `tests/gameplay/flow/test_trick_rooms.gd` plays the hats, `test_scarf_trick.gd` the scarf, `test_card_trick.gd` the card.
