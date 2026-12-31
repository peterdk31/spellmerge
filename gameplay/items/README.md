# Items

## Purpose

What lies on the ground, and picking it up ([docs/milestones/items.md](../../docs/milestones/items.md), "The ground" and "Picking up"): staffs, cards, potions, coins, keys, relics. What an item is (kinds, stacks) is `core/items/`; who holds stacks is the actor kit's `Inventory` (`gameplay/actor/`).

## Contract

- **Public entry script:** `gameplay/items/items.gd` (autoload `Items`). Other code uses only this script and its events; `PickupRule` and `GroundItem` are its own.
- **The ground** (`items.gd`): a row an item (`GroundItem`: its number, handed out once a run; where it lies; its stack, one copy, no piles), simulation state, snapshotted with the rest (`rebuild_derived` says everything again after a restore). A relic dropped mid-recharge keeps recharging on the ground (`ItemStack.step_recharge`). An item is no body: nothing hits, pushes or is blocked by it. A run's start clears the ground (`begin_run`, `Tick.RUN_ORDER`).
  - **Kept when the room is begun anew:** the ground is the frames service's ground source (`ground_now`, a `GroundLoadout`), written into a recording's header; a run in the same room lays exactly that (`lay_ground`), any other start the room's placements. A staff is carried whole: its cards and their levels, its mana, its sigils and, for a rolled one, its numbers and name (so its rarity). A walk-over drop's mark is not carried (only the hub's ground is laid from it, where no foe drops one).
  - **Laid** by the room (`room_items_placed`: each `ItemStandIn`, `ItemKinds.stack_of` its data) and by a drop (`item_drop_requested`), which lands `DROP_STEPS` from the body (a dying boss's with a burial: from beside its grave, `BossBurial.beside`, as Rewards' drops) at the first free way of `DIRECTIONS` (no item, wall or standing body there), at the feet when every way is blocked. The same on every machine. A foe's loot (`loot_drop_requested`, Rewards'; docs/milestones/run-loop.md, RL3a) lands the same way from where it fell, any seat's to take; at most `LOOT_LYING_MOST` (64) such drops lie in a biome, past it the oldest still lying is gone (`_loot`, state). A foe's walk-over drop (`walk_over_drop_requested`, Rewards'; meta progression MP6b: a Mending Drops potion) lands and counts the same way, its row marked `GroundItem.walk_over`.
  - **In reach:** its step (`Tick.STEPS` "Items", after the bodies) finds, for each seat's driven body, the item in reach (`PickupRule.nearest`; none for a body with no Inventory, or down) and says it as it changes (`item_near_changed`); a coin or a walk-over drop is never that item.
  - **Walked over:** first, in the same step, each seat's driven body (seats in order) takes every coin within `PickupRule.WALK_REACH` (every walk-over pickup's reach, `PickupReach.WALK_OVER` in core/base: 18 px since MP5d) into its own currency bag, no A; a row marked `walk_over` (a foe's walk-over drop) the same way, into the bag of the first with room for it. A dropped coin waits for its dropper's feet to leave it (`GroundItem.waits_for`). Keys and every other item need A.
  - **Taken:** `take(actor, item)` by actor id: the item must still lie in reach and the pickup rule must find room (`Take`: TAKEN, GONE, NO_HOLDER, OUT_OF_REACH, NO_ROOM). A seat's A is the command `item_take_requested`, applied at the tick's start seat by seat (the first seat wins a tie); no room is `item_refused` for that seat, anything else is silent.
- **A saved run** keeps what lies on the ground (the record `ground`, `run_checkpoint_asked`); as it goes on (`run_checkpoint_given`) that lies there in place of what the rooms place.
- **Looked at by an actor:** `ground_looked(actor, feet, reach, sight)` fills the asker's `GroundSight` (core/items) at once, nearest first, each marked in reach; `actor_take_requested(actor, item)` is an actor's take during the tick, silently. The AI never calls this area.
- **The pickup rule** (`pickup_rule.gd`, `PickupRule`): reach (`REACH`, from the feet), which item is in reach (the nearest; the lower number on a tie), which coin or walk-over drop a body walks over (`walks_over`, `walked_over`), what a take does (a staff onto a free hand, `Inventory.free_hand`/`put_on_hand`, else into its bag; anything else into its bag; no room, nothing). A new way to pick up is a change there only.
- **Views** (`view_of`): an item's name and icon as `ItemLooks` says them, its rarity `tier` (`LootTier.of`, read from the item; docs/milestones/run-loop.md, RL1), a staff's numbers (a rolled staff's own, its spread too); plain values in `ground_item_changed`. Feel draws the items (`gameplay/feel/ground_items.gd`), the HUD the hint (`hud/panels/item_hints.gd`).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Uses `core/` (the bus, the actor table, the projectile manager's walls, Spells for cards' names and icons) and the actor kit's Inventory; knows nothing of the HUD, the AI or `net/`.
- **Events** (`core/events/events.gd` owns the definitions; this list matches it and the table in [gameplay/README.md](../README.md)):
  - Sends: `ground_item_changed`, `item_near_changed`, `item_refused`.
  - Listens to: `run_checkpoint_asked`, `run_checkpoint_tried`, `run_checkpoint_given` (flow, run saves), `room_items_placed` (flow), `item_drop_requested` (an Inventory), `walk_over_drop_requested` (rewards), `loot_drop_requested` (rewards; flow too, a rift shard laid back down when no rift may open), `pocket_closed` (flow, open-world OW13: whatever lies in a pocket world closed for good, in its area, is dropped and said gone), `ground_looked` and `actor_take_requested` (ai), and the command `item_take_requested` (HUD, through `Events.listen`).

## Allowed files

`.gd`, plus `.uid` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

- **A new way to pick up:** change `PickupRule` only.
- **A new item to lie in a room:** an `ItemStandIn` in the room's scene (tools/), its `item` picked in the Inspector; a premade staff is a folder under `content/items/staffs/` (content/items/README.md).

## Example to copy

`content/items/staffs/wild_star/` (a premade staff), laid by an `ItemStandIn` (tools/item_stand_in.gd) in a room's scene; the hub places none since hub awakening HA-C.

## Validate

```sh
tools/ptest.sh 8 'test_items|test_relic_recharge|test_ai_pick_up|test_inventory|test_item_kinds|test_wild_star|test_flow_hub|test_content_determinism'
```

History and reasons: [docs/history/gameplay-items-README.md](../../docs/history/gameplay-items-README.md).
