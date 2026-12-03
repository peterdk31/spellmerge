# content/rewards: reward tables

A reward table is what a chest offers its choices from (connected biomes CB10, docs/milestones/connected-biomes.md, decisions 16 and 17; chests only in treasure, challenge, secret and boss rooms, docs/milestones/run-loop.md, RL3b: an ordinary fight's clear gives none, only its foes' drops) and what a shop's shelf is stocked from: one weighted line an item (every reward is an inventory item, the owner's decision of 2026-11-19). One file per table, `<id>.tres`, a `RewardTable` (`core/base/reward_table.gd`) of `RewardEntry` lines (`core/base/reward_entry.gd`); the registry finds it by its `id` under `rewards`. The Rewards area (`gameplay/rewards/`) rolls each player's own choices from it, as many as that player's `reward_choices` run stat (`core/base/run_stats.gd`), never one twice in an offer.

## Contract

- A line names an item: its `kind` is an item kind (a row of `ItemKinds.RULES`) and its `id` the content's: `card` (`count` copies of the card `id`, or with no id any card of `content/spells` of at most `max_complexity`, 0 for any), `potion` (`count` potions of `content/potions`: `small_healing`, `healing`, `large_healing`, `max_health`, `vigor`; kept in the inventory and drunk when the player likes), `coin` (`id = &"coin"`, `count` coins onto the player's own coin stack, content/coins), `staff` (docs/milestones/run-loop.md, RL5b: an `id` naming a roll tier of `content/staff_rolls/`, a staff rolled by that tier's rules as the chest or the altar is rolled, `StaffLines` in gameplay/rewards; an `id` naming a content staff gives that staff empty). `relic` (RL7b: `id` a relic of content/relics, `count` 1; a chest's and the altar's relic lines weigh a seat's matching ward `LootLean.WARD_LEAN` times its line when its own casts can hit it with that element, `LootLean.ward_lean`, `ChestOdds.weight_of`). A card line's `level` (2 or 3) gives its card at that level (RL6a); each chest has a modest such line, taken from its plain card's weight (RL6b, to be tuned), so a third stays sigils. The reward's card shows the item's own icon, name and description.
- `weight` is how likely the line is against the table's others (above 0). `price` (connected biomes CB11): what the line costs on a shop's shelf, in coins, before the buyer's `price_scale` run stat (read only by a shelf's table).
- **A chest's card of any card** rolls its tier first, a tier richer than a fight's drop and shifted up with the fights begun (`LootRules`), then its card among that tier's the line allows, by the party's build lean (`ChestOdds`, gameplay/rewards); a shelf's picks evenly.
- **Sigils are a third of every chest's weight** (RL3b, "Sigils found"), shared evenly among the sigil lines; a seat's first chest rolls its first choice from those lines only while it has taken no sigil. A new sigil is a line in each chest table, the sigil weights shared again so they stay a third (eight since RL2, 0.75 each since RL5b's staff lines).
- **Relics** (RL7b): every chest and the staff, sigil and relic altar have a line for each relic, at its tier (a ward rare, the self and team wards rare at the wards' weight and price, RL7c; Splitting Seed and Echoing Bell very rare), taken from the chest's plain card line so the sigils stay a third; a relic is never dropped by a foe. A new relic is a line in each chest table and the shelf.
- **Rolled staffs** (RL5b): each chest has staff lines (2 of its weight), richer the rarer the room; the shelf's staff and sigil altar sells them, priced by their worth (`StaffLines.price_of`), so a staff line's `price` is unread.
- `RewardTable.problems()` must be empty, and every item a line names must be there; only the chest rooms name a table, and a third of each chest is sigils (`tests/content/rewards/test_reward_tables.gd`).

| Table | What rolls from it |
| --- | --- |
| `treasure` | a treasure room's chest (behind its key door; a room kind names its table, `RoomKind.rewards`): a card (3.95), each ward (0.25: Ember, Rime and Spark Ward, Hollow Mantle, Kindred Braid), Splitting Seed and Echoing Bell (0.1 each), a card at level 2 (0.6), two cards of at most complexity 2 (2), 15 coins (1), two max health potions (1), an uncommon staff (1.2), a rare staff (0.8), each of the eight sigils (0.75) |
| `challenge` | a challenge room's chest, the bigger reward of an elite fight: a card (3.4), each ward (0.3), Splitting Seed and Echoing Bell (0.15 each), a card at level 2 (0.8), two cards (2), 20 coins (1), two max health potions (1), a rare staff (1.2), a very rare staff (0.8), each of the eight sigils (0.75) |
| `secret` | a secret room's chest (behind its cracked rock): a card (3.3), each ward (0.3), Splitting Seed and Echoing Bell (0.2 each), a card at level 2 (0.6), a card at level 3 (0.2), two cards (1), 20 coins (1), two max health potions (1), two healing potions (1), a rare staff (1), a very rare staff (0.8), a fabled staff (0.2), each of the eight sigils (0.75) |
| `boss` | the boss's chest, each player's: a card (2.2), each ward (0.3), Splitting Seed and Echoing Bell (0.2 each), a card at level 2 (0.6), a card at level 3 (0.3), two cards (3), 25 coins (1), two max health potions (1), a very rare staff (1.4), a fabled staff (0.6), each of the eight sigils (0.75) |
| `shelf` | a shop's altars (`RoomKind.shelf`; docs/milestones/run-loop.md, RL4): its `altars` (`ShelfAltar`, `core/base/shelf_altar.gd`) take the shop's spots in order, each selling one type of its lines, never one item twice: a carrier altar (2), a modifier altar (2: modifiers, triggers, multicasts), an element altar (2: an element rolled as the shop opens, leaning toward the party's, then other elements), a staff, sigil and relic altar (2: its first spot a sigil, `first_kind`, so every shop has one; each of the eight sigils (1, 15), a common (4), uncommon (3) or rare (1) staff, priced by its worth, each ward (1, 30), Splitting Seed and Echoing Bell (0.4, 45)), a general altar (2: the potions small healing (3), healing (6), vigor (9), large healing (11), max health (12), and a reward reroll (8), weight 1.5). A card's price is its complexity's (gameplay/rewards/altars.gd), so the card lines' `price` is unread |

## Allowed files

`.tres`, plus `.uid` and `.license` files. Limit: 1 MB per file.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```
