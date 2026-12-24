# content/islets: the hub's islets

The hub's islets (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and islets"; the owner's answer 14: "Rescue raises it. But the first time a player needs to interact, to raise it in a cool animation"): small slabs of ground off the first island, each joined to it by a bridge of runes, where a rescued folk keeps its place. Found by the registry under `islets`; nothing central lists one, so adding an islet is adding a folder, and deleting one is deleting it.

(The plan put them under `content/rooms/hub/islets/`; they have a folder of their own because everything the registry finds under `rooms` is a room, `RoomBase`, which the rooms' checks and many readers hold to.)

## Contract

- **An islet is one folder**, `<name>/`: `<name>_islet.tres` (an `IsletBase`, `core/base/islet_base.gd`), `<name>_islet.shape.json` (its ground's shape: one small outline in a canvas of void, `"void": "hole"`, the hub's `landing` edge and `landing_moss` ground, a `field` and its place's rune rings in `places`) and the ground `tools/ground_shape.py` draws from that shape (`<name>_islet_ground.tscn` beside it, its art in `art/grounds/<name>_islet/`).
- **`IsletBase`:** `id` (`<name>_islet`: its place's id and its meta id; never reuse a deleted one's), `shown_name` ("the Wright's islet"), `folk` (the folk whose rescue makes it ready, MP8's `content/folk`), `place` and `place_at` (the place its folk keeps on it and where, in its ground's pixels), `socket` (the number of the first island's coast socket it is joined at: the hub's `CoastSocket`s, `Coast1` to `Coast6` numbered 0 to 5, content/rooms/README.md, "The hub"), `bridge` (its bridge's length over the void, pixels), `landing` (the point of its own coast the bridge meets, in its ground's pixels) and `ground` (its drawn ground scene).
- **Raised once, free:** its folk rescued makes it ready; the first seat's A at its coast socket (the one place menu, its one row) raises it, with no Runedust. The hub's layout (gameplay/flow, `HubIslets`) lays every islet the registry has from the meta, the raising plays on the tick, and the Unlocked save holds every islet raised (`IsletBase` is `MetaContent`).
- **Where it may stand:** its floor inside the hub's room (1600 by 1088), clear of every other islet's floor, off the great circle and its spawns, its socket its own (one islet a socket). `tests/gameplay/flow/test_hub_islets.gd` checks each.

| Islet | Folk | Place | Socket |
| --- | --- | --- | --- |
| `wright_islet` | `wright` | `blueprint_table` | 0 (west) |
| `scribe_islet` | `scribe` | `tome` | 1 (north-west) |
| `binder_islet` | `binder` | `pact_stone` | 2 (north) |
| `archivist_islet` | `archivist` | `codex` | 3 (north-east) |
| `steward_islet` | `steward` | `perk_satchel` | 4 (east) |

Socket 5 (south) is free.

## Adding one

1. Copy `wright/` to `<name>/` and rename its three files (`<name>_islet.*`).
2. In the `.tres`: its `id`, `shown_name`, `folk`, `place`, a free `socket`; its `landing` the middle of its outline's side facing the island (the outline's `centre` and `radii` in the shape: a west socket's islet lands on its east side, `centre.x + radii.x`).
3. Draw its ground: `python3 tools/ground_shape.py content/islets/<name>/<name>_islet.shape.json`, and set its `ground` to the scene drawn.
4. Run `tests/gameplay/flow/test_hub_islets.gd`.

## Allowed files

`.tres`, `.tscn`, `.json`, plus `.uid`, `.import` and `.license` files; its art (`art/grounds/<name>_islet/`) is drawn by the tool. 1 MB per file.

## Tests

`tests/gameplay/flow/test_hub_islets.gd`, `tests/gameplay/feel/test_islet_rise.gd`; screenshots `tests/screenshots/shot_hub_islets.gd`.
