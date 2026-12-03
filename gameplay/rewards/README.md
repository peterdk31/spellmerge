# Rewards

## Purpose

Per-player chests rolled from loot tables, fights' drops, unspent rewards, shops, fountains, coins and run stats ([docs/milestones/connected-biomes.md](../../docs/milestones/connected-biomes.md)). Tables are content data (`content/rewards/`, `RewardTable`, through the registry). Each player rolls their own rewards; nobody waits for anyone.

## What it does

- **A chest per player** (docs/milestones/run-loop.md, RL3b): on `room_rewards_due` (only the chest rooms' clears: treasure, challenge, secret, boss, and the reward room until RL6b; an ordinary fight's gives nothing, its drops are its reward) every seat with a wizard gets its own `RewardOffer`, rolled by `RewardRoll` (by weight, never one choice twice), `reward_choices` choices (run stat). Chance purpose `reward`, keyed by seat and counted, so one seat's roll never shifts another's.
- **A chest's cards:** a line of any card rolls its tier (`reward_tier`; a reroll's `reward_reroll_tier`; keyed by seat, the card's counter) by `LootRules.tier_weights` a tier richer than a drop (`CHEST_RICHER`) at the depth of the fights begun (`Loot.fights`) with the party's highest `loot_luck`, a tier with none of the line's cards falling lower, then higher; then its card by the build lean (`LootLean`, the party's highest `loot_lean`): `ChestOdds` (chest_odds.gd). A shop's shelf picks evenly, as before.
- **The first chest's sigil:** a seat that has taken no sigil (`_sigil_given`, a bit a seat, state, kept all run, so on a rejoin too) has its first chest's first choice rolled from the table's sigil lines only (`RewardRoll.fill`'s `first_kind`; purpose `reward`, the same key and count); offered is enough (a seat picking something else is owed no second), a typed room's first choice is the sigil too, and a reroll of that chest keeps it (`RewardOffer.first_kind`); a sigil taken from a chest or a shelf before ends it.
- **A reward room's type** (`RewardType`, core/base, from `room_rewards_due`'s `type`): each choice rolls the type's narrowest level first, widening to the whole table; each level under `RewardRoll.LEVEL_PURPOSES`. Cards come from `RewardCards` (core/base).
- **Here or not:** a present player's offer lies as an item at its seat's spot (`RewardOffer.lying`, `at`; `reward_item_changed`, with its tier: its best choice's, `RewardOffer.tier`, worked out from its choices and said again after a reroll; each choice's view carries its own `tier`, docs/milestones/run-loop.md, RL1); the seat's driven standing body within `REWARD_REACH` is told (`reward_near_changed`). An absent player's offer waits, lying nowhere. An unopened lying offer is lost with its biome (a new world or run start clears the floor); a waiting one waits all run.
- **Pick:** `reward_pick_requested(player, offer, choice)` (command) puts the choice in the seat's wizard's inventory (`reward_taken`); a full bag keeps it unspent (`reward_refused`).
- **Reroll:** `reward_reroll_requested(player, offer)` (command) spends one `RerollBase.REWARD` from the currency bag and re-rolls every choice from `RewardOffer.table` / `type_row` under purpose `reward_reroll` (`reward_rerolled`), else `reward_reroll_refused`. Each wizard starts a run with `start_reward_rerolls` and `start_coins`, once a run (`_funded`, also on rejoin).
- **A reward is an item:** a `RewardEntry` (item kind of `ItemKinds.RULES`, content id, count). Nothing here knows what an item does or how it looks (`ItemLooks`, core/items).
- **Run stats** (`RunStats`, core/base): the run's changes come with `run_stats_ruled`; `stat_of(seat, stat)` adds the relics' `RelicBase.stat_changes`. Other areas hear `run_stats_ruled` and use `RunStats` themselves. Told to the view by `run_stats_told`.
- **A shop's altars** (`altars.gd`, `Altars`; docs/milestones/run-loop.md, RL4): on `special_room_opened` the shop's spots are dealt in order to its table's altars (`RewardTable.altars`, `ShelfAltar`, core/base: in `shelf.tres` a carrier altar 2, a modifier altar 2 (modifiers, triggers, multicasts), an element altar 2, a sigil altar 1, a general altar 2 (potions, the reward reroll); a shop with fewer spots leaves the last out; a table with none is one altar of any line), each altar's items rolled once from its own lines (purpose `shop`, keyed by room, counted by `Altars._rolls`), a card by the build lean (`LootLean`, one tier: purpose `shop_tier`). An element altar's element is rolled first (`shop_element`, keyed by room, counted), leaning toward the party's elements; its first item is that element's card, and it is named for it ("Frost altar"). `shelf()` and `altars_view()` say them.
- **Prices:** a card's by its complexity (`Altars.card_price`: 8, 8, 12, 18, 26 for complexity 0 to 4+), anything else its line's `price`; times the buyer's `price_scale`, 1 at least. Later steps add staffs', levels' and relics'.
- **Buying:** `shelf_near_changed` within `SHELF_REACH` (an item; a spot of an altar standing empty: its view's kind `ALTAR_KIND`; a sign); at an altar its view adds `altar`, `altar_title` and `more`, what else the seat may do there (a reward reroll while it holds one, a sale of each card it holds, said again as that changes). `shelf_buy_requested(player, item)` (command; the first seat in a tick takes it): the buyer is the standing body the seat drives (its coins, reach, room); `shelf_changed` or `shelf_refused`. Walking over an item buys nothing.
- **Selling** (the owner's answer 7, second answer D): `card_sell_requested(player, card, level)` (command; level 1 until RL6a): the driven standing body within an altar's reach, holding the card (its bag, else a slot of its own staff, given back first), loses the copy and gains `sell_price_for` coins (a fifth of the card's price to it, 1 at least: `Altars.sell_price`) into its own stack (`card_sold`); else `card_sell_refused(player, reason)` (`Altars.REFUSED_*`: `reach`, `no_card`, `no_room`), nothing changed. A sold card is gone.
- **An altar's reroll** (the owner's answer N): `altar_reroll_requested(player, altar)` (command; the altar's number or one of its items'): the driven standing body within its reach spends one `RerollBase.REWARD` and the altar is stocked anew, apart from what it held while its lines have other items (`shop`, counted on; then `shop_fill`); an element altar keeps its identity, its element's card first again (the owner, 2026-12-03), the first seat in a tick (`altar_rerolled`); else `altar_reroll_refused(player, reason)` (`reach`, `no_reroll`, `taken`, `nothing`), nothing spent. **The reroll sign** (`SHELF_SIGN`, `sign_price(uses)`, purposes `shop_sign`, `shop_sign_fill`; `signs()`) stays, for coins: every altar of its shop stocked anew the same way.
- **A fountain:** on `special_room_opened` its pool fills with `POOL_HEALTH` × highest `fountain_pool`; hurt standing wizards in it draw `DRAW_RATE` per second via `health_gift_requested` (`fountain_changed`).
- **Coins** (the main reward since RL4: foes carry more, content/enemies): one stack in the wizard's currency bag (`CoinBase.ID`; `coins_of(seat)`; `spend(seat, amount)` from one's own only). A foe carries its coins in its own bag (`EnemyBase.coins`, `coins_most`). On `enemy_died`, by `coin_drop_chance` (purpose `coin_drop`, `_drops`) its carried coins (`Inventory.carried_kept`) land round it; the first standing wizard within `COIN_REACH` takes one and every player's stack gains one. A boss's always go to every player's stack; an add's never drop. Coins it took later drop as plain items (`Inventory.drop_taken`, `item_drop_requested`): no coin is made or lost. Keys it holds drop all or none by `EnemyBase.key_drop_chance` (purpose `key_drop`, `_key_drops`). A rejoining seat keeps its inventory and gets no second `start_coins`.
- **Drops** (`loot.gd`, `Loot`; docs/milestones/run-loop.md, RL3a; a fight's whole reward since RL3b): a fight room's budget is its foes as filled (`run_room_filled`, bosses left out) and, as its fight begins (`room_fight_begun`, Flow's), the present seats' `loot_cards` summed and rounded, frozen then. Each foe's death (`enemy_died`; not an add, not a boss) draws on its **home room's** budget (`Actor.home_room`, wherever it dies): `floor(due / left)` cards and one more with chance `frac(due / left)` (purpose `loot_drop`), so a fight gives exactly its budget. Each card's tier (`loot_tier`, `LootRules.tier_weights` at the room's depth, the fights begun before its own, with the party's highest `loot_luck`; a tier with no card falls to the next lower), then its card among that tier's (`loot_card`, `LootLean.weigh` with the party's highest `loot_lean`: its element, a carrier's wanted modifiers, a copy held; a complexity floor rising with the fights begun). All three keyed by the home room and counted. Each card goes out as `loot_drop_requested` for the Items area to lay where the foe fell: shared, first come.
- **Rooms with rewards left:** `rooms_rewards_left(left, again)`, read from the offers (`rewards_left()`), kept nowhere; `again` after a restore.
- **Pickups said:** `item_picked_up` (coin, shelf item, reward: `EventsScript.PICKUP_REWARD`).
- **State:** the drops' budgets and counters (`loot`), the altars, their items, spots, signs and rolls (`altars`), the seats owed no more first-chest sigil (`_sigil_given`), offers, rewards in reach, signs, shelves, roll/reroll/drop counters, funded seats, coins on the floor, pools, the run's changes: all hashed and snapshotted. `rebuild_derived` re-tells everything after a restore. Coins and potions are the wizard's inventory's.
- **Performance:** feet are found once a tick for all lying coins (`_find_takers`), not per coin.

## Contract

- **Public entry script:** `gameplay/rewards/rewards.gd`. Nothing else in the folder is public.
- **Dependency direction:** `core` ← `gameplay` ← `content`. Use `core/` and the registry only.
- **Events** (defined in `core/events/events.gd`; matches [gameplay/README.md](../README.md)):
  - Sends: `loot_drop_requested`, `card_sold`, `card_sell_refused`, `altar_rerolled`, `altar_reroll_refused`, `rooms_rewards_left`, `reward_item_changed`, `reward_near_changed`, `item_picked_up`, `reward_rolled`, `reward_taken`, `reward_rerolled`, `reward_reroll_refused`, `rewards_waiting_changed`, `coin_changed`, `shelf_changed`, `shelf_near_changed`, `shelf_refused`, `fountain_changed`, `run_stats_told`, `health_gift_requested`, `reward_refused`.
  - Listens to: `room_rewards_due`, `run_room_filled`, `room_fight_begun`, `special_room_opened`, `room_entered`, `enemy_died`, `run_stats_ruled`, and the HUD's commands `reward_pick_requested`, `reward_reroll_requested`, `shelf_buy_requested`, `card_sell_requested`, `altar_reroll_requested`.
- Every roll uses the run's chance under its own purpose, keyed and counted; never shift another roll.
- Areas never call each other directly; they talk through events. Shared rules: [gameplay/README.md](../README.md).

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs.

## Example to copy

`rewards.gd` (state, events, its step `Tick.STEPS` "Rewards"), `reward_offer.gd` (a row of state), `reward_roll.gd` (the roll policy), `chest_odds.gd` (how a chest weighs its cards), `altars.gd` (the shops' altars, prices and selling: a new altar is a `ShelfAltar` in a shop's table; a new kind of price is a line of `Altars`). A new kind of reward is a new item kind (`ItemKinds.RULES` row and its content, core/items); a new table is a file in `content/rewards/`; nothing here changes. Steps and test layout: [gameplay/README.md](../README.md).

## Tests

`tests/gameplay/rewards/test_rewards.gd`, `tests/gameplay/rewards/test_rerolls.gd`, `tests/gameplay/rewards/test_chests.gd` (the chests: the first chest's sigil, a tier richer, deeper richer), `tests/gameplay/rewards/test_loot.gd` (the drops, the tiers by depth), `tests/gameplay/rewards/test_altars.gd` (the altars' types, prices, selling, an altar's reroll), `tests/gameplay/rewards/test_shop_sign.gd`, `tests/content/rewards/test_reward_tables.gd` (the tables, only the chest rooms hold one).

```sh
tools/check.sh
ci/build/build.sh --quick
```

## Review questions

- Does each player get an independent roll? Are unspent rewards kept and never lost? Does nobody wait for another's choice?
- Does it keep to the dependency direction, without calling another area directly?

History and reasons: [docs/history/gameplay-rewards-README.md](../../docs/history/gameplay-rewards-README.md).
