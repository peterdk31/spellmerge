extends Node
## The Rewards area (autoload `Rewards`; connected biomes CB10 and CB11, docs/milestones/connected-
## biomes.md, decisions 16 to 20 and 26): each player's rewards, the coins on the floor, the shops'
## shelves, the fountains' pools and the Spellmergers' stones (run loop RL6b). State like any area's, the same on every machine,
## saved and restored with everything else.
##
## - **A chest per player** (DESIGN rule 3; docs/milestones/run-loop.md, RL3b): as a room whose kind
##   holds a chest is cleared (`room_rewards_due`, Flow's, with the kind's table: a treasure room's
##   `treasure`, a challenge room's `challenge`, a secret room's `secret`, the boss's `boss`; rolled at the area's next step; an ordinary fight's clear
##   gives nothing, the owner's decision 3: only its foes' drops), however its foes left it (the
##   owner, 2026-11-19: a possessed foe killed elsewhere too), every seat with a wizard gets an offer
##   of its own (`RewardOffer`), its choices rolled from that table (content/rewards, `RewardRoll`),
##   as many as that player's `reward_choices` (`RunStats`: "pick 1 of 3", decision 17, the owner's 3 of 2026-11-19), said by
##   `reward_rolled`.
##   A chest's card of any card rolls its tier a tier richer than a drop, at the depth of the fights
##   begun so far, then its card by the build lean (`ChestOdds`, `LootRules`, `LootLean`). A seat's
##   first chest, while it has taken no sigil (`_sigil_given`, kept all run, so on a rejoin too),
##   rolls its first choice from the table's sigil lines only (decision 7: sigils found); a reroll of that chest keeps it (`RewardOffer.first_kind`). Offered is enough: a seat
##   that picks something else is owed no second one.
##   A seat whose wizard was in the room (`here`) has it lie as an item at its spot of the room
##   (`room_rewards_due`'s spots; the owner, 2026-11-19: nothing pops up; `reward_item_changed`), and
##   its own driven body in reach (REWARD_REACH; `reward_near_changed`) opens it with A (the HUD's);
##   one who was not there finds it waiting, an unspent icon on its corner panel (rule 4). An item
##   left lying is lost with its world (the owner, 2026-11-19; `_unlay_rewards`). The view is told
##   which rooms still hold a reward to take (`rooms_rewards_left`: one due there or an item lying in
##   it; a reward room's done look once its rewards are taken, the owner's of 2026-11-20). Nobody
##   waits: each player picks when they like, oldest first, and an offer stays until it is picked
##   (`rewards_waiting_changed`), all run long.
## - **A pick** (`reward_pick_requested`, a command at the tick's start): the offer it names, if it
##   is the seat's, puts the choice into the seat's own wizard's inventory and goes
##   (`reward_taken`). With no room in its bag it stays unspent.
## - **A reward reroll** (the owner, 2026-11-19: X in the reward picker, Y since the owner's of 2026-12-07; `reward_reroll_requested`,
##   a command at the tick's start): the offer it names, if it is the seat's and its wizard holds a
##   reward reroll (`RerollBase.REWARD`, its currency bag), spends one and rolls every choice again
##   from the table the offer came from (`RewardOffer.table`), as many as it offered, under its own
##   purpose (REROLL_PURPOSE, keyed by the seat and counted by `_rerolls`, so a reroll never shifts
##   the seat's later offers); only that offer changes (`reward_rerolled`). With none held, or a
##   roll that finds nothing, nothing is spent and nothing changes (`reward_reroll_refused`).
## - **A reward is an item** (the owner, 2026-11-19: "Every reward is something that can be placed
##   in a player's inventory"): a choice is an item kind, its id and a count (`RewardEntry`, a row
##   of `ItemKinds.RULES`): a card's copies, potions (a heal, more most health: drunk from the
##   inventory when the player likes, gameplay/player), coins. Its look is the item's own
##   (`ItemLooks`). A card upgrade waits for card levels.
## - **A shop** (CB11, decision 19; its altars since RL4, docs/milestones/run-loop.md): as a shop room
##   opens (`special_room_opened`, its shelf table and its spots), its spots are dealt to the table's
##   altars and each altar's items rolled once, of its type (`Altars`, altars.gd: purpose `shop`, keyed
##   by its room; a card priced by its complexity, anything else its line's `price`). At an altar a
##   seat may also sell a card it holds (`card_sell_requested`: a fifth of its price, `card_sold`) or
##   spend a reward reroll on the altar (`altar_reroll_requested`: stocked anew, `altar_rerolled`), each
##   refused with a reason and nothing changed (`card_sell_refused`, `altar_reroll_refused`). The item nearest a standing wizard's own feet,
##   within SHELF_REACH, is in their reach (`shelf_near_changed`), and A buys it (the owner,
##   2026-11-19: `shelf_buy_requested`, a command at the tick's start, so the first seat to ask
##   takes it; nobody waits): the standing body the seat drives (its wizard, or a foe it possesses:
##   the buyer, the owner's of 2026-11-19), with the price (times that player's `price_scale`) in
##   its own currency bag and room for it, takes it into its inventory, the coins come out of its
##   stack, and it is gone from the shelf for everyone; else `shelf_refused`. Walking
##   over an item buys nothing. The shelf keeps what is left all run (`shelf_changed`).
##   Its reroll sign (the owner, 2026-11-19; one a shop, numbered with its items, so A at it is a
##   `shelf_buy_requested` too): for `sign_price` of its uses (3, 5, 8, ...) times the player's
##   `price_scale`, every altar is stocked anew with items it did not hold (`_reroll_shelf`).
## - **The Spellmerger** (docs/milestones/run-loop.md, RL6b; `merger.gd`): as its room opens its stone
##   is set at the place Flow gives (`special_room_opened`'s `board`; `merger_shown`). A seat's driven
##   standing body within MERGER_REACH is told what it may merge (`merger_near_changed`, said again as
##   that changes), and merges with the command `card_merge_requested`: two copies of a card at a level
##   among its own bag and staffs and the price (`merge_price_for`) give one copy a level up where the
##   higher-placed copy was (`card_merged`), else `card_merge_refused` with the reason, nothing changed.
##   No chance; each seat on its own.
## - **A fountain** (CB11, decision 20): as a fountain room opens, its pool fills with POOL_HEALTH
##   times the highest `fountain_pool` of the players then, shared: every hurt standing wizard whose
##   own feet are in it draws DRAW_RATE health a second from it until they are whole or it runs dry
##   (`fountain_changed`). The pool counts what was asked of Combat (`health_gift_requested`), which
##   heals it as asked.
## - **Run stats** (`RunStats`): as a run of rooms begins (`run_stats_ruled`, the Run area's), the
##   meta's changes (meta progression MP3b: `StatEffect`s, the `stats` section of the run's ruling,
##   `Sim.meta_ruling`; a run's alone, never the hub's: the orchestrator, 2026-12-16), then the run's
##   own; a player's are those, then their relics' (those its
##   wizard wears, `RelicBase`: a relic carried and not worn does nothing). Read by name: `stat_of`. Each seat's are told to the view
##   (`run_stats_told`) as they may change and after a restore (a relic taken will tell them
##   when relics come, M3).
## - **Coins** (decision 18: shared income, own coins; the owner, 2026-11-19: "Coins are stacked
##   inventory items"): a player's coins are one stack in its wizard's currency bag (`CoinBase`,
##   content/coins). A foe carries its coins in its own currency bag (its data's, `Actor._carry_coins`);
##   as it dies (`enemy_died`, possessed or not), by its `EnemyBase.coin_drop_chance` (DROP_PURPOSE),
##   what it still carries of those (`Inventory.carried_kept`: a coin it took later, a player's
##   dropped one, drops as a plain coin for whoever walks over it, `Inventory.drop_taken`, so a drop never makes or loses coins) drops where it fell, and by a roll of their own (`EnemyBase.key_drop_chance`, `_drop_keys`) the keys it carries are laid as items (the owner, 2026-11-25; else they are lost with it; an add's keys roll too, a boss's are always laid) (of its coins, an add another body called, `Actor.is_add`, drops
##   none; a boss's go to every player at once, decision 25), each one coin anyone may take: the
##   first wizard (seat order) whose feet come within `COIN_REACH` takes it, and every player's coin
##   stack gains one. As a seat's wizard first comes in a run its stack gains its player's
##   `start_coins`, and its `start_reward_rerolls` (`RerollBase`, into the same bag; the owner,
##   2026-11-19), and its `start_keys` keys (`KeyBase.START_STAT`; meta progression MP14, the perk
##   Pocket Key) (nothing comes back from a run, and the hub has no coins to take along); a seat
##   that left and comes back has its coins in the inventory its wizard comes back with (Flow's
##   `LeftPlayers`; the owner, 2026-11-19), and no second `start_coins`. Spending is one's own (a shop's buy, `spend`).
##   The coins, shelves and pools are the world's: a new world (`room_entered` FIRST_ROOM) and a
##   run's start clear them; a cleared room's coins stay where they lie.
## - **Drops** (docs/milestones/run-loop.md, RL3a; the owner, 2026-12-02): a fight's foes drop about
##   a card for each player present as its fight began (`room_fight_begun`, Flow's), shared, first
##   come: the budget by the foe's home room (`Actor.home_room`), the tier and the build lean are
##   `Loot`'s (loot.gd); each card is laid where its foe fell by the Items area
##   (`loot_drop_requested`). A boss and an add drop none. The drops are a fight's whole reward.
## - **Said:** `coin_changed` as a coin is laid and goes (a player's coin stack is said by its
##   Inventory, `bag_changed`, as any bag), `shelf_changed` and `fountain_changed` as a shelf and a pool change. After a snapshot is
##   restored it says everything again (`rebuild_derived`).
##
## It knows nothing of the HUD, Flow or `net/`, and calls no other area: it hears events, reads the
## actor table and the bodies' public kit (gameplay/actor: an Inventory, its Health), and asks the
## projectile manager's wall grid where a coin may lie. A gift of health it asks of Combat.

## A staff with more cards built in than this only names them: what each does would fill the pop-up.
const BUILT_IN_TOLD: int = 2
const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const SEATS: int = 4
## Every seat, a bit each (an altar's ward lean is the party's, RL7b).
const ALL_SEATS: int = (1 << SEATS) - 1
## The registry folders of the reward tables (content/rewards) and of the relics (content/relics).
const TABLES: StringName = &"rewards"
const RELICS: StringName = &"relics"
## A shop's altars (CB11; RL4, altars.gd): how near a wizard's feet must come to an item to buy it, or
## to an altar's spot to sell a card or reroll the altar there, in pixels.
const SHELF_REACH: float = 12.0
## A fountain (CB11): the healing its pool holds (times the highest `fountain_pool`), and how fast a
## wizard in it draws on it, health a second.
const POOL_HEALTH: float = 120.0
const DRAW_RATE: float = 40.0
## The relics bag and the currency bag (the coins', beside the keys) of an Inventory (`ItemKinds.BAGS`).
const RELIC_BAG: StringName = &"relics"
const COIN_BAG: StringName = &"currency"
## How near a wizard's feet must come to a coin to take it, in pixels: every walk-over pickup's
## (`PickupReach`, MP5d).
const COIN_REACH: float = PickupReach.WALK_OVER
## Where an enemy's coins land round where it fell, in order (more than these: on its spot again).
const COIN_SPREAD: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(6.0, 0.0), Vector2(-6.0, 0.0), Vector2(0.0, 6.0), Vector2(0.0, -6.0),
	Vector2(5.0, 5.0), Vector2(-5.0, 5.0), Vector2(5.0, -5.0), Vector2(-5.0, -5.0),
	Vector2(12.0, 0.0), Vector2(-12.0, 0.0), Vector2(0.0, 12.0), Vector2(0.0, -12.0),
]
## The room a coin takes: it lies clear of walls this far round.
const COIN_RADIUS: float = 2.0
## How much clear floor a pile of Runedust has round it (world pixels; a chamber's door zone reaches 40 in from the lip),
## and the steps it is looked for in, and how many each way from where its foe fell.
const CLEAR_FLOOR: float = 48.0
const SEEN_STEP: float = 16.0
const SEEN_STEPS: int = 7
## The run's chance's purpose for whether a dying foe's coins drop (`EnemyBase.coin_drop_chance`),
## keyed by its actor key, counted by `_drops`; and for whether the keys it carries do
## (`EnemyBase.key_drop_chance`), counted by `_key_drops`.
const KEY_DROP_PURPOSE: StringName = &"key_drop"
## The same for each relic it may lay (`EnemyBase.relic_drops`), counted by `_relic_drops`.
const RELIC_DROP_PURPOSE: StringName = &"relic_drop"
## What a dying elite gives (`EliteSpoils`), and its chance's purpose, keyed as the coins' and counted by `_spoils`.
const SPOILS: EliteSpoils = preload("res://gameplay/rewards/elite_spoils.tres")
const SPOILS_PURPOSE: StringName = &"elite_spoils"
## How far below a seat's chest each of its bonus chests lies (world pixels; MP14's Lucky Start).
const BONUS_STEP: Vector2 = Vector2(0.0, 28.0)
## Where a world's start heals lie from the first wizard standing in it, the first, then each next a
## step to its right (world pixels; MP14's Second Wind).
const HEAL_SPOT: Vector2 = Vector2(-20.0, -36.0)
const HEAL_STEP: Vector2 = Vector2(20.0, 0.0)
## Where each seat's part of a freed folk's gift lies from its cage, by seat (world pixels): a row before it.
const GIFT_STEPS: Array[Vector2] = [Vector2(-26.0, 72.0), Vector2(26.0, 72.0), Vector2(-62.0, 72.0), Vector2(62.0, 72.0)]
const DROP_PURPOSE: StringName = &"coin_drop"
## The chance's purposes of a reward reroll (its lines and its cards of any card), apart from a clear's
## so a reroll never shifts the seat's later offers.
const REROLL_PURPOSE: StringName = &"reward_reroll"
const REROLL_CARD_PURPOSE: StringName = &"reward_reroll_card"
## How near the feet of the body a seat drives must come to its own reward item to open it, in pixels
## (the owner's ask of 2026-11-19).
const REWARD_REACH: float = 14.0
## A shop's reroll sign's view's words (the owner's ask of 2026-11-19; its purposes and prices are
## the altars', altars.gd).
const SIGN_NAME: String = "Reroll shop"
const SIGN_TEXT: String = "Puts new items in this shop. Costs more each time."
## The view's kind of an altar spot standing empty (a seat there may still sell and reroll), and the
## kinds of the further actions a near altar's view offers (`more`: a reward reroll, a sale).
const ALTAR_KIND: StringName = &"altar"
const MORE_REROLL: StringName = &"reroll"
const MORE_SELL: StringName = &"sell"
## How many values each action takes in `_more_key`'s row: what, id, a number, a card's level.
const MORE_WIDTH: int = 4
## `_pairs_key`'s width: id, level, price, whether it is paid for.
const PAIR_WIDTH: int = 4
const ALTAR_REROLL_NAME: String = "Reroll altar"
const ELEMENT_ALTAR: String = "%s altar"
## How near a Spellmerger's stone (its place) the own feet of a seat's driven body must be to merge
## there (run loop RL6b), in pixels.
const MERGER_REACH: float = 20.0
## How near a Sendoff's slingshot they must be: its stones keep feet farther off.
const SENDOFF_REACH: float = 52.0
## How near a standing wizard's feet must come to a rune shrine to open its own pick there (meta
## progression MP5c): the shrine is wider than a chest.
const SHRINE_REACH: float = 22.0
## What a shrine's pile of Runedust says of itself in the reward menu.
const PILE_NAME: String = "%d Runedust"
const PILE_TEXT: String = "Spend it in the hub. You keep it even if you lose the run. Each pile makes your next one bigger."

## Not state: services, set up again, and what this machine's looks were told (core/sim/README.md).
const DERIVED: Array[StringName] = [&"events", &"actors", &"projectiles", &"spells", &"registry", &"sim", &"_said_coins", &"_said_items", &"_said_rewards", &"_said_more", &"_said_pairs", &"_said_sendoff", &"_said_hat", &"_taker_at", &"_takers", &"_said_piles", &"_said_shrines", &"_said_sheets"]

## A saved run keeps (`RunKeep`, the record `RECORD`) what lies, what is owed and every roll's count, so what comes next is
## what would have. ANEW is what a run's start works out again, what is within reach, and what goes with a
## fight or a trick under way.
const RECORD: StringName = &"rewards"
const SAVED: Array[StringName] = [&"loot", &"altars", &"merger", &"sendoffs", &"dev_gifts", &"dust", &"sheets", &"shrines", &"finds", &"isle_gifts", &"_sigil_given", &"_offers", &"_next_offer", &"_due_rooms", &"_due_tables", &"_due_seats", &"_due_spots", &"_pool_rooms", &"_pool_areas", &"_pool_left", &"_pool_most", &"_rolls", &"_rerolls", &"_staff_rolls", &"_staff_rerolls", &"_funded", &"_drops", &"_key_drops", &"_spoils", &"_relic_drops", &"_bonus_tables", &"_heals_due", &"_coin_numbers", &"_coin_at", &"_next_coin"]
## What still holds in a new map (`RunCheckpoint.moved`): what the run paid and laid once, and how often it rolled.
const MOVES: Array[StringName] = [&"sendoffs", &"loot", &"dev_gifts", &"dust", &"sheets", &"finds", &"_sigil_given", &"_next_offer", &"_rolls", &"_rerolls", &"_staff_rolls", &"_staff_rerolls", &"_funded", &"_drops", &"_key_drops", &"_spoils", &"_relic_drops", &"_bonus_tables", &"_next_coin"]
const ANEW: Array[StringName] = [&"card_hat", &"handed_to", &"_run_changes", &"_shelf_near", &"_reward_near", &"_merger_near", &"_sendoff_near", &"_stats_ruled", &"_burst_lines", &"_burst_coins"]

## The services. Only tests set these, before adding the node; otherwise the autoloads.
var events: EventsScript = null
var actors: ActorsScript = null
var projectiles: ProjectilesScript = null
var spells: SpellsScript = null
var registry: RegistryScript = null
## The run's chance (core/sim/README.md, "Chance"): only tests set it; otherwise the Tick's,
## found at each roll (a run's start may deal another).
var sim: Sim = null

## The fights' drops: each room's card budget and the loot rolls (loot.gd).
var loot: Loot = Loot.new()
## The shops' altars, their items, spots and reroll signs, and their rolls (altars.gd).
var altars: Altars = Altars.new()
## The Spellmergers' stones (`merger.gd`, run loop RL6b).
var merger: Merger = Merger.new()
## The Sendoffs' slingshots and what was sent home (`sendoffs.gd`, kept staffs KS3).
var sendoffs: Sendoffs = Sendoffs.new()
## The Magician's hat, while his card trick is played (`card_hat.gd`).
var card_hat: CardHat = CardHat.new()
## The developer menu's gifts and their rolls (`dev_gifts.gd`; the owner, 2026-12-09).
var dev_gifts: DevGifts = DevGifts.new()
## The piles of Runedust on the floor and those waiting for a lair's clear (dust_piles.gd, meta
## progression MP5b).
var dust: DustPiles = DustPiles.new()
## The blueprints on the floor and the ids laid this run (blueprint_drops.gd, meta progression MP9).
var sheets: BlueprintDrops = BlueprintDrops.new()
## The seat every pile and blueprint comes to by itself (the run's ending), -1: whoever walks over it.
var handed_to: int = -1
## The Rune Hollows' shrines, their piles due and the seats' streaks (`rune_shrines.gd`, meta
## progression MP5c).
var shrines: RuneShrines = RuneShrines.new()
## The staffs behind a deed and which lay this run (staff_finds.gd).
var finds: StaffFinds = StaffFinds.new()
## The islands' gifts across a gap (docs/milestones/across-the-void.md, isle_gifts.gd).
var isle_gifts: IsleGifts = IsleGifts.new()
## The seats whose first chest held its sigil or who took a sigil, a bit each (RL3b: the first chest
## of a seat that has taken none rolls one choice from the sigil lines only).
var _sigil_given: int = 0
## The run's changes of the run stats, in order: the meta's (`StatsSection`), then the run's own
## (`run_stats_ruled`).
var _run_changes: Array[StatChange] = []
## The offers not yet picked, in the order rolled (numbers rising), every seat's.
var _offers: Array[RewardOffer] = []
## The number the next offer gets.
var _next_offer: int = 0
## The rooms due a roll since the last step (`room_rewards_due`) and the table each rolls from.
var _due_rooms: PackedInt32Array = PackedInt32Array()
var _due_tables: Array[StringName] = []
## The seats each is rolled for, a bit each (every seat's, but a trick's: `trick_rewards_due`).
var _due_seats: PackedInt32Array = PackedInt32Array()
## And where each seat's reward item lies in it (SEATS a room, one after the other; Vector2.INF: none).
var _due_spots: PackedVector2Array = PackedVector2Array()
## The fountains: each one's room, pool, healing left and most, by the same index.
var _pool_rooms: PackedInt32Array = PackedInt32Array()
var _pool_areas: Array[Rect2] = []
var _pool_left: PackedFloat32Array = PackedFloat32Array()
var _pool_most: PackedFloat32Array = PackedFloat32Array()
## By seat: the rolls it has had this run (its counter of the run's chance, `RewardRoll`).
var _rolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: the reward rerolls it has spent this run (REROLL_PURPOSE's counter, `RewardRoll`).
var _rerolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Rolled staffs made for each seat's chests (`StaffLines.CHEST_PURPOSE`'s roll number, keyed by the
## seat; docs/milestones/run-loop.md, RL5b), and for their rerolls (`StaffLines.REROLL_PURPOSE`'s,
## apart, so a reroll never shifts the seat's later chests).
var _staff_rolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _staff_rerolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: the shelf item, empty altar spot (its altar's number) or sign in reach of the standing body
## it drives, last said (`shelf_near_changed`), -1 for none.
var _shelf_near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## By seat: its own reward item (its offer's number) in reach of the standing body it drives, last
## said (`reward_near_changed`), -1 for none.
var _reward_near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## By seat: the Spellmerger's stone (its index in `merger`) in reach of the standing body it drives, -1
## for none.
var _merger_near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## By seat: the Sendoff's slingshot in reach, as `_merger_near`.
var _sendoff_near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## The seats whose starting coins came this run, a bit each.
var _funded: int = 0
## The drop rolls made this run (`DROP_PURPOSE`'s counter).
var _drops: int = 0
## How many key drop rolls were made (`KEY_DROP_PURPOSE`'s counter): state.
var _key_drops: int = 0
## How many rolls the elites' spoils took (`SPOILS_PURPOSE`'s counter): state.
var _spoils: int = 0
## How many relic drop rolls were made (`RELIC_DROP_PURPOSE`'s counter): state.
var _relic_drops: int = 0
## The reward tables whose run's first clear was rolled (meta progression MP14: a table's `first_bonus`
## gives its extra offers at that clear only), in the order they were.
var _bonus_tables: Array[StringName] = []
## Whether a world was begun in this run and its start heals (`biome_heals`, MP14's Second Wind) are
## still to lie, by the first seat's wizard to stand in it.
var _heals_due: bool = false
## Whether this run's stats were ruled (`run_stats_ruled`): a run of rooms, never the hub.
var _stats_ruled: bool = false
## The coins of each body that burst into pieces (`Actor.bursting`), kept as it crumbled until the last
## of its pieces falls (`burst_paid`): the body's actor id and its coins, side by side.
var _burst_lines: PackedInt32Array = PackedInt32Array()
var _burst_coins: PackedInt32Array = PackedInt32Array()
## The coins on the floor: each one's number and where it lies, by the same index, in the order laid.
var _coin_numbers: PackedInt32Array = PackedInt32Array()
var _coin_at: PackedVector2Array = PackedVector2Array()
## The number the next coin laid gets.
var _next_coin: int = 0
## The coin numbers this machine's looks were last told lie there (`coin_changed`): a restore tells
## them gone for those it no longer holds. Not state: what was said here.
var _said_coins: Dictionary = {}
## The shelf items and signs this machine's looks were last told lie there (`shelf_changed`), as
## `_said_coins`.
var _said_items: Dictionary = {}
## The piles of Runedust this machine's looks were last told lie there (`dust_pile_changed`), as
## `_said_coins`.
var _said_piles: Dictionary = {}
## The blueprints this machine's looks were last told lie there (`blueprint_changed`), as `_said_coins`.
var _said_sheets: Dictionary = {}
## The shrines said standing (by room), so a restore can say the rest gone.
var _said_shrines: Dictionary = {}
## The reward items (offer numbers) this machine's looks were last told lie there
## (`reward_item_changed`), as `_said_coins`.
var _said_rewards: Dictionary = {}
## By seat: what it might do at the altar in reach as last said (`_more_key`), so a change of what it
## may sell or reroll there is said again. Not state: what was said here.
var _said_more: Array[Array] = [[], [], [], []]
## By seat: what it may merge at the stone in reach as last said (`_pairs_key`), so it is said again as
## that changes. Not state: what was said here.
var _said_pairs: Array[Array] = [[], [], [], []]
## By seat: what was last said at a slingshot (`_sendoff_key`).
var _said_sendoff: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
## By seat: what it may give the Magician as last said (`_hat_key`; empty: not at his hat). Not state: what was
## said here.
var _said_hat: Array[Array] = [[], [], [], []]
## Scratch: each seat's standing body's place this tick, a bit a seat with one (`_find_takers`).
var _taker_at: PackedVector2Array = PackedVector2Array()
var _takers: int = 0


## An offer for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return RewardOffer.new()


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	for by_seat: PackedInt32Array in [_rolls, _rerolls, _staff_rolls, _staff_rerolls]:
		if by_seat.size() != SEATS:
			return "not one for each player"
	if _offers.has(null) or _due_spots.size() != _due_rooms.size() * SEATS:
		return "an offer that is none, or a clear's spots not one for each player"
	return RunKeep.uneven(self, [
		[&"_due_rooms", &"_due_tables", &"_due_seats"],
		[&"_pool_rooms", &"_pool_areas", &"_pool_left", &"_pool_most"],
		[&"_coin_numbers", &"_coin_at"],
	])


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	SimArea.join(self, &"Rewards").steps(&"Rewards", step).renewed_by(begin_run)
	if events == null:
		events = EventBus.of(self)
	if actors == null:
		actors = get_node_or_null("/root/Actors") as ActorsScript
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectilesScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if events == null:
		push_warning("Rewards: the Events autoload is missing, so nobody is rewarded.")
		return
	events.room_rewards_due.connect(_on_room_rewards_due)
	events.trick_rewards_due.connect(_on_trick_rewards_due)
	events.card_hat_told.connect(_on_card_hat_told)
	events.room_dust_due.connect(_on_room_dust_due)
	events.pocket_closed.connect(_on_pocket_closed)
	events.chamber_left.connect(_on_chamber_left)
	events.isle_gifts_due.connect(_on_isle_gifts_due)
	events.run_place_told.connect(_on_run_place_told)
	events.room_staffs_due.connect(_on_room_staffs_due)
	events.lodger_gift_due.connect(_on_lodger_gift_due)
	events.folk_gift_given.connect(_on_folk_gift_given)
	events.isle_bridged.connect(_on_isle_bridged)
	events.special_room_opened.connect(_on_special_room_opened)
	events.room_entered.connect(_on_room_entered)
	events.enemy_died.connect(_on_enemy_died)
	events.burst_paid.connect(_on_burst_paid)
	events.run_stats_ruled.connect(_on_run_stats_ruled)
	events.run_checkpoint_asked.connect(_on_run_checkpoint_asked)
	events.run_checkpoint_given.connect(_on_run_checkpoint_given)
	events.run_checkpoint_tried.connect(_on_run_checkpoint_tried)
	events.run_room_filled.connect(_on_run_room_filled)
	events.room_fight_begun.connect(_on_room_fight_begun)
	events.room_foes_changed.connect(_on_room_foes_changed)
	events.room_cleared.connect(_on_room_cleared)
	events.dev_run_marked.connect(_on_dev_run_marked)
	events.run_outcome_decided.connect(_on_run_outcome_decided)
	events.ending_opened.connect(_on_ending_opened)
	# A command, heard at the tick's start (core/events, online-ready N2).
	events.listen(&"reward_pick_requested", _on_reward_pick_requested)
	events.listen(&"shelf_buy_requested", _on_shelf_buy_requested)
	events.listen(&"reward_reroll_requested", _on_reward_reroll_requested)
	events.listen(&"card_sell_requested", _on_card_sell_requested)
	events.listen(&"altar_reroll_requested", _on_altar_reroll_requested)
	events.listen(&"card_merge_requested", _on_card_merge_requested)
	events.listen(&"staff_send_requested", _on_staff_send_requested)
	events.listen(&"card_give_requested", _on_card_give_requested)
	events.listen(&"dev_give_requested", _on_dev_give_requested)


## A run's start: every offer, coin, shelf and pool goes (each said), and the area is a fresh one's.
func begin_run() -> void:
	_clear_coins()
	_clear_piles()
	_clear_sheets()
	_clear_rooms()
	_unlay_rewards()
	SimFresh.renew(self)
	for seat in SEATS:
		_say_waiting(seat)
		_say_shelf_near(seat)
		_say_reward_near(seat)
		_say_merger_near(seat)
		_say_sendoff_near(seat)
		_say_hat_near(seat)
		_say_stats(seat)
	_say_rewards_left(false)


## The tick's step: the clears since the last step are rolled for; a seat whose wizard came gets
## its starting coins into its coin stack (once a run: one coming back after it left brings its
## coins in its inventory, Flow's `LeftPlayers`); each coin a wizard's feet reach is taken (seats in
## order, the first takes it); each seat's shelf item in reach is found; each fountain is drawn on.
func step(delta: float) -> void:
	if actors == null:
		return
	if not _due_rooms.is_empty():
		var rooms: PackedInt32Array = _due_rooms.duplicate()
		var tables: Array[StringName] = _due_tables.duplicate()
		var seats: PackedInt32Array = _due_seats.duplicate()
		var spots: PackedVector2Array = _due_spots.duplicate()
		_due_rooms.clear()
		_due_tables.clear()
		_due_seats.clear()
		_due_spots.clear()
		for at in rooms.size():
			var lie: PackedVector2Array = spots.slice(at * SEATS, at * SEATS + SEATS)
			if tables[at] == BossStaffs.TABLE:
				_roll_boss_staffs(rooms[at], lie)
			else:
				_roll_clear(rooms[at], tables[at], lie, seats[at])
		_out_from_under_chests()
		_say_rewards_left(false)
	for seat in SEATS:
		if _funded & (1 << seat) == 0 and actors.home_of_seat(seat) != ActorsScript.NONE:
			_funded |= 1 << seat
			_add_coins(seat, int(stat_of(seat, &"start_coins")))
			for id: StringName in RerollBase.START_STATS:
				var count: int = int(stat_of(seat, RerollBase.START_STATS[id]))
				if count > 0:
					_give(seat, ItemKinds.REROLL, id, count)
			var keys: int = int(stat_of(seat, KeyBase.START_STAT))
			if keys > 0:
				_give(seat, ItemKinds.KEY, KeyBase.ID, keys)
			_say_stats(seat)
			_say_shelf_near(seat)
	if _heals_due:
		_lay_start_heals()
	var at: int = 0
	var takers_found: bool = false
	while at < _coin_numbers.size():
		if not takers_found:
			# The standing wizards' feet, found once for every coin until one is taken (a take tells
			# the game, which may move or down a body; the performance pass, 2026-11-21).
			_find_takers()
			takers_found = true
		var taker: int = _taker_of(_coin_at[at])
		if taker != ActorsScript.NONE:
			takers_found = false
			var number: int = _coin_numbers[at]
			var where: Vector2 = _coin_at[at]
			_coin_numbers.remove_at(at)
			_coin_at.remove_at(at)
			_say_coin(number, where, false)
			_say_picked(actors.actor_of_seat(taker), ItemKinds.COIN, CoinBase.ID, where)
			for seat in SEATS:
				if actors.home_of_seat(seat) != ActorsScript.NONE:
					_add_coins(seat, 1)
		else:
			at += 1
	_take_piles()
	_take_blueprints()
	_look_at_shelves()
	_look_at_rewards()
	_look_at_mergers()
	_look_at_sendoffs()
	_look_at_hat()
	_draw_on_pools(delta)
	altars.end_tick()


# --- Asked ------------------------------------------------------------------------------

## Seat `seat`'s run stat `stat` (`RunStats.value_of`): its base, the run's changes, then the
## relics its wizard holds. For this area's own rules and tests: another area that reads a run stat
## (CB9's map, CB11's fountain) hears `run_stats_ruled` itself and works it out with `RunStats`, as
## areas never call each other.
func stat_of(seat: int, stat: StringName) -> float:
	return RunStats.value_with(stat, _run_changes, _effects_of(seat))


## The coins seat `seat`'s own wizard holds: the coin stack in its currency bag (0 with no wizard).
## A foe the seat possesses holds its own (a shop's buy spends the driven body's).
func coins_of(seat: int) -> int:
	return _coins_in(_wizard_of(seat)) if seat >= 0 and seat < SEATS else 0


## Spend `amount` of seat `seat`'s own coins (a shop's buy: the shop is this area's, CB11): false,
## and nothing changes, when it holds fewer. Not for other areas (they never call this one).
func spend(seat: int, amount: int) -> bool:
	if seat < 0 or seat >= SEATS or amount < 0 or coins_of(seat) < amount:
		return false
	_add_coins(seat, -amount)
	return true


## The shelf items lying in shops: each one's view (`number`, `room`, `at`, `price` as the run's own
## `price_scale` makes it, `altar` its altar's number and `choice`, a choice's view), in the order
## stocked.
func shelf() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in altars.item_numbers.size():
		out.append({"number": altars.item_numbers[at], "room": altars.item_rooms[at], "at": altars.item_at[at], "price": _shown_price(at), "altar": altars.item_altars[at], "choice": _item_view(at)})
	return out


## The shops' altars: each one's view (`number`, `room`, `title`, `element`: an element altar's, and
## `spots`: its spots' places), in the order stocked.
func altars_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in altars.altar_numbers.size():
		var spots := PackedVector2Array()
		for spot in altars.spot_at.size():
			if altars.spot_altars[spot] == altars.altar_numbers[at]:
				spots.append(altars.spot_at[spot])
		out.append({"number": altars.altar_numbers[at], "room": altars.altar_rooms[at], "title": _altar_title(at), "element": altars.altar_elements[at], "spots": spots})
	return out


## What seat `seat` pays for shelf item `item` (by number): its price times the player's
## `price_scale`, 1 at least; -1 for no such item.
func price_for(seat: int, item: int) -> int:
	var at: int = altars.item_numbers.find(item)
	if at < 0:
		var board: int = altars.sign_numbers.find(item)
		return altars.sign_price_of(board, stat_of(seat, &"price_scale")) if board >= 0 else -1
	return altars.price_of(at, stat_of(seat, &"price_scale"))


## What seat `seat` gets for selling card `card` at `level` (its price at an altar to them, a fifth, 1 at
## least; `Altars.sell_price`; run loop RL6a: by its level; times its `sell_scale`, MP14's Fence's Eye);
## -1 for no such card.
func sell_price_for(seat: int, card: StringName, level: int = CardLevels.FIRST) -> int:
	var cards: RewardCards = _cards()
	var at: int = cards.ids.find(card)
	return Altars.sell_price(cards.complexities[at], stat_of(seat, &"price_scale"), level, stat_of(seat, &"sell_scale")) if at >= 0 else -1


## The shops' reroll signs: each one's view (`number`, `room`, `at`, `uses` and `price` as the run's
## own `price_scale` makes it), in the order stocked.
func signs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in altars.sign_numbers.size():
		out.append({"number": altars.sign_numbers[at], "room": altars.sign_rooms[at], "at": altars.sign_at[at], "uses": altars.sign_uses[at], "price": _sign_shown_price(at)})
	return out


## A reroll sign's price after `uses` rerolls of its shelf, before a buyer's `price_scale` (`Altars`).
static func sign_price(uses: int) -> int:
	return Altars.sign_price(uses)


## The healing left in room `room`'s fountain (-1: no fountain there).
func pool_left(room: int) -> float:
	var at: int = _pool_rooms.find(room)
	return _pool_left[at] if at >= 0 else -1.0


## Seat `seat`'s offers not yet picked, oldest first (copies of their views).
func waiting_of(seat: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for offer: RewardOffer in _offers:
		if offer.seat == seat:
			out.append(_offer_view(offer))
	return out


## The coins on the floor: where each lies, in the order laid.
func coins_lying() -> PackedVector2Array:
	return _coin_at.duplicate()


## Lay one coin at `at` (over a hole: at the nearest ground). Returns its number.
func lay_coin(at: Vector2) -> int:
	if projectiles != null and projectiles.grid().touches_hole(at, COIN_RADIUS):
		at = projectiles.grid().nearest_ground(at, COIN_RADIUS)
	var number: int = _next_coin
	_next_coin += 1
	_coin_numbers.append(number)
	_coin_at.append(at)
	_say_coin(number, at, true)
	return number


## Say everything again (a snapshot restored: this machine's looks and HUD showed what was here
## before): gone for each coin it told of that no longer lies there, then every coin, shelf item and
## pool, and every seat's waiting offers (a coin stack is its Inventory's to say again).
func rebuild_derived() -> void:
	if events == null:
		return
	for number: int in _said_coins.keys():
		if not _coin_numbers.has(number):
			_said_coins.erase(number)
			events.coin_changed.emit(number, Vector2.ZERO, false)
	for at in _coin_numbers.size():
		_say_coin(_coin_numbers[at], _coin_at[at], true)
	for number: int in _said_piles.keys():
		if not dust.numbers.has(number):
			_said_piles.erase(number)
			events.dust_pile_changed.emit(number, Vector2.ZERO, 0, false)
	for at in dust.numbers.size():
		_say_pile(at, true)
	for number: int in _said_sheets.keys():
		if not sheets.numbers.has(number):
			_said_sheets.erase(number)
			events.blueprint_changed.emit(number, Vector2.ZERO, &"", 0, false)
	for at in sheets.numbers.size():
		_say_sheet(at, true)
	for room: int in _said_shrines.keys():
		if shrines.index_of(room) < 0:
			_said_shrines.erase(room)
			events.rune_shrine_changed.emit(room, Vector2.ZERO, 0, false)
	for at in shrines.rooms.size():
		_say_shrine(shrines.rooms[at])
	for number: int in _said_items.keys():
		if not altars.item_numbers.has(number) and not altars.sign_numbers.has(number):
			_said_items.erase(number)
			events.shelf_changed.emit(number, Vector2.ZERO, {}, 0, false)
	for at in altars.item_numbers.size():
		_say_item(at, true)
	for at in altars.sign_numbers.size():
		_say_sign(at, true)
	for number: int in _said_rewards.keys():
		if not _lies(number):
			_said_rewards.erase(number)
			events.reward_item_changed.emit(-1, number, Vector2.ZERO, false, EventsScript.GONE_QUIETLY, &"")
	for offer: RewardOffer in _offers:
		if offer.lying:
			_say_reward_item(offer, true)
	events.fountain_changed.emit(-1, Rect2(), 0.0, 0.0)
	for at in _pool_rooms.size():
		_say_pool(at)
	events.merger_shown.emit(-1, Vector2.ZERO, false)
	for at in merger.stone_rooms.size():
		events.merger_shown.emit(merger.stone_rooms[at], merger.stone_at[at], true)
	for seat in SEATS:
		_say_waiting(seat)
		_say_shelf_near(seat)
		_say_reward_near(seat)
		_say_merger_near(seat)
		_say_sendoff_near(seat)
		_say_hat_near(seat)
		_say_stats(seat)
	_say_rewards_left(true)


# --- Heard ------------------------------------------------------------------------------

## A new room is entered: what lies and what is owed, for a save.
func _on_run_checkpoint_asked(checkpoint: RunCheckpoint) -> void:
	checkpoint.take(RECORD, self)


## Whether a saved run's record can be read, before it is started.
func _on_run_checkpoint_tried(checkpoint: RunCheckpoint) -> void:
	checkpoint.try_on(RECORD, self)


## A saved run goes on: what lay and what was owed is back, and everything is said again.
func _on_run_checkpoint_given(checkpoint: RunCheckpoint) -> void:
	checkpoint.give_back(RECORD, self)
	# What this build has no more of is offered and sold no more.
	for at in range(_offers.size() - 1, -1, -1):
		if not _offers[at].settle(registry):
			_offers.remove_at(at)
	altars.settle(registry)
	rebuild_derived()


## The room `room` was cleared and its kind rewards it from `table`, each seat's reward item to lie
## at its spot of `spots` (by seat): rolled for at the next step.
func _on_room_rewards_due(room: int, table: StringName, spots: PackedVector2Array) -> void:
	_owe(room, table, spots, ALL_SEATS)


## A trick is over (Flow's `trick_rewards_due`, the Magician): the seats that won it each roll an offer of
## their own, and each seat takes its coins into its own stack.
func _on_trick_rewards_due(room: int, table: StringName, seats: int, coins: PackedInt32Array, spots: PackedVector2Array) -> void:
	if seats != 0:
		_owe(room, table, spots, seats)
	for seat in mini(SEATS, coins.size()):
		_add_coins(seat, coins[seat])


## A boss fell in room `room` (Flow's `room_staffs_due`): each player's pick of staffs (`BossStaffs`) is rolled at the
## next step, beside its chest.
func _on_room_staffs_due(room: int, spots: PackedVector2Array) -> void:
	_owe(room, BossStaffs.TABLE, spots, ALL_SEATS)


## Room `room` is of the run's `place`th place (Flow's): the staffs found in it are rolled as that place's.
func _on_run_place_told(room: int, place: int) -> void:
	loot.set_place(room, place)


## Room `room`'s clear is rolled at the next step from `table`, for the seats of `seats` (a bit each); once a table.
func _owe(room: int, table: StringName, spots: PackedVector2Array, seats: int) -> void:
	if not range(_due_rooms.size()).any(func(at: int) -> bool: return _due_rooms[at] == room and _due_tables[at] == table):
		_due_rooms.append(room)
		_due_tables.append(table)
		_due_seats.append(seats)
		for seat in SEATS:
			_due_spots.append(spots[seat] if seat < spots.size() else Vector2.INF)
		_say_rewards_left(false)


## The room `room`, just cleared, offers a shrine's pile of its kind's `dust`, its biome `deeper`
## biomes into the world (meta progression MP5c, Flow's `room_dust_due`, before its `room_rewards_due`):
## grown by the depth (`MetaRules.depth_pile`), it waits for the clear's roll.
func _on_room_dust_due(room: int, pile: int, deeper: int) -> void:
	shrines.due(room, _pool().meta_rules().depth_pile(pile, deeper))


## Room `room`'s clear: every seat of `seats` with a wizard rolls its own offer from the table `table_id`; one
## whose wizard is there has it lie as an item at its spot of `spots` (the owner's ask of
## 2026-11-19), one who is not finds it waiting.
func _roll_clear(room: int, table_id: StringName, spots: PackedVector2Array, seats: int) -> void:
	# A Rune Hollow's clear (MP5c): every seat's offer lies at its shrine, a pile of Runedust beside its
	# power rewards (none in a dev run); -1: an ordinary chest. Taken first, so a clear that rolls
	# nothing leaves no pile due for another room of its number.
	var pile: int = shrines.pile_due(room)
	if actors == null:
		return
	var table: RewardTable = _table(table_id)
	if table == null:
		push_warning("Rewards: no reward table '%s' (content/rewards), so a clear rewards nobody." % table_id)
		return
	var cards: RewardCards = _cards()
	var odds: ChestOdds = _chest_odds(cards, ChestOdds.TIER_PURPOSE, room)
	var shrine_at: Vector2 = _shrine_place(spots) if pile >= 0 else Vector2.INF
	if pile >= 0 and dust.barred:
		pile = 0
	if pile > 0:
		pile = RuneShrines.pile_for(_pool().meta_rules(), pile, DustSection.shares_of(_sim().meta_ruling), _players())
	# Lucky Start (meta progression MP14): the run's first clear rolled from a table that names a
	# `first_bonus` run stat gives each seat that many more offers (`first_treasure_bonus`: one more
	# chest each in the first treasure room), each lying a step below the last.
	var copies: int = 1
	if table.first_bonus != &"" and pile < 0 and not _bonus_tables.has(table_id):
		_bonus_tables.append(table_id)
		copies += maxi(roundi(_party_stat(table.first_bonus)), 0)
	for seat in SEATS:
		var body: Actor = _wizard_of(seat)
		if body == null or seats & (1 << seat) == 0:
			continue
		for copy in copies:
			var first: StringName = ItemKinds.SIGIL if _sigil_given & (1 << seat) == 0 else &""
			var offer := RewardOffer.new()
			offer.number = _next_offer
			offer.seat = seat
			offer.room = room
			offer.here = body.room == room or body.room == RoomGrid.NO_PLACE
			offer.shrine = shrine_at.is_finite() or pile >= 0
			var spot: Vector2 = shrine_at if offer.shrine else (spots[seat] if seat < spots.size() else Vector2.INF)
			if copy > 0 and spot.is_finite():
				# A bonus chest lies a step below the seat's own.
				spot += BONUS_STEP * float(copy)
			offer.lying = offer.here and spot.is_finite()
			offer.at = spot if offer.lying else Vector2.ZERO
			offer.table = table_id
			offer.first_kind = first
			# Its relic lines lean toward a ward of what its own casts can hit it with (RL7b).
			odds.relic_lean = _ward_lean(1 << seat)
			RewardRoll.fill(offer, table, _choices_of(seat, table), _sim(), seat, _rolls[seat], cards, RewardRoll.PURPOSE, RewardRoll.CARD_PURPOSE, [], odds, first)
			_rolls[seat] += 1
			_staff_rolls[seat] = StaffLines.roll_into(offer, 0, registry, _sim(), StaffLines.CHEST_PURPOSE, seat, _staff_rolls[seat], loot.place_of(room))
			if not offer.shrine:
				_put_find(offer)
			if pile > 0:
				# Always offered, in a slot of its own roll among the power choices (MP5d).
				offer.insert(shrines.pile_slot(_sim(), seat, offer.size()), MetaRules.PILE_KIND, MetaRules.PILE_KIND, pile)
			if offer.size() == 0:
				continue
			if first != &"" and offer.kinds.has(ItemKinds.SIGIL):
				_sigil_given |= 1 << seat
			_next_offer += 1
			_offers.append(offer)
			if events != null:
				var view: Dictionary = _offer_view(offer)
				var choices: Array[Dictionary] = []
				choices.assign(view["choices"])
				events.reward_rolled.emit(seat, offer.number, choices, offer.here)
			if offer.lying:
				if offer.shrine:
					shrines.stand(room, offer.at)
				else:
					_say_reward_item(offer, true)
			_say_waiting(seat)
	if shrines.index_of(room) >= 0:
		_say_shrine(room)


## Room `room`'s boss left every seat with a wizard its own pick of staffs (`BossStaffs`), lying at its spot of `spots`;
## one whose wizard is elsewhere finds it waiting, as its chest.
func _roll_boss_staffs(room: int, spots: PackedVector2Array) -> void:
	for seat in SEATS:
		var body: Actor = _wizard_of(seat)
		if body == null:
			continue
		var offer: RewardOffer = _offer_at(seat, room, spots[seat], BossStaffs.TABLE)
		offer.here = body.room == room or body.room == RoomGrid.NO_PLACE
		offer.lying = offer.here and spots[seat].is_finite()
		if not offer.lying:
			offer.at = Vector2.ZERO
		BossStaffs.roll_into(offer, _sim(), seat, room, loot.place_of(room), registry, loot.boss_of(room))
		_lay_offer(offer)


## Seat `player` picked choice `choice` of its offer `offer` (a command): into its wizard's
## inventory and gone, or kept (not its offer, no such choice; `reward_refused` for no wizard or no
## room in the bag).
func _on_reward_pick_requested(player: int, offer: int, choice: int) -> void:
	var at: int = -1
	for i in _offers.size():
		if _offers[i].number == offer and _offers[i].seat == player:
			at = i
			break
	if at < 0:
		return
	var row: RewardOffer = _offers[at]
	if choice < 0 or choice >= row.size() or not _may_open(row):
		return
	if row.kinds[choice] == MetaRules.PILE_KIND:
		_take_shrine_pile(at, choice)
		return
	var given: bool = _give_stack_to(_wizard_of(player), row.stack_of(choice)) if row.stack_of(choice) != null else _give(player, row.kinds[choice], row.ids[choice], row.counts[choice])
	if not given:
		if events != null:
			events.reward_refused.emit(player, offer)
		return
	_offers.remove_at(at)
	_took(player, row.kinds[choice])
	_say_taken(row, choice, _choice_view(row, choice))


## Offer `row` (gone from the offers) was picked for its choice `choice` (`view`, as it was taken): its
## look goes (a chest's, or its seat's pick at a shrine) and the pick is said.
func _say_taken(row: RewardOffer, choice: int, view: Dictionary) -> void:
	var player: int = row.seat
	var wizard: Actor = _wizard_of(player)
	if row.lying:
		if row.shrine:
			_say_shrine(row.room)
		else:
			_say_reward_item(row, false)
		_say_rewards_left(false)
	if wizard != null:
		_say_picked(wizard.id, EventsScript.PICKUP_REWARD, row.ids[choice], row.at if row.lying else wizard.local_place())
	if events != null:
		events.reward_taken.emit(player, row.number, choice, view)
	_say_waiting(player)
	_look_at_rewards()


## Seat's offer `at` (its index) picked for its pile of Runedust `choice` (MP5c): the pile at the seat's
## streak now is the save's (`dust_taken`), and the streak grows (said again with the seat's offers).
## Nothing for a seat with no wizard.
func _take_shrine_pile(at: int, choice: int) -> void:
	var row: RewardOffer = _offers[at]
	if _wizard_of(row.seat) == null:
		return
	var amount: int = shrines.shown_pile(_pool().meta_rules(), row.seat, row.counts[choice])
	var view: Dictionary = _choice_view(row, choice)
	_offers.remove_at(at)
	shrines.took(row.seat)
	if events != null and amount > 0:
		events.dust_taken.emit(row.seat, amount)
	# Said with the pile as it was taken, not as the grown streak would show it now.
	_say_taken(row, choice, view)


## Seat `player` asked to reroll its offer `offer` (a command; the class doc): one reward reroll
## spent from its wizard's currency bag and every choice rolled again from the offer's table, as
## many as it offered; refused (`reward_reroll_refused`), nothing spent, when the offer is not the
## seat's, its wizard holds none, or the roll finds nothing.
func _on_reward_reroll_requested(player: int, offer: int) -> void:
	var row: RewardOffer = null
	for each: RewardOffer in _offers:
		if each.number == offer and each.seat == player:
			row = each
			break
	if row == null or not _may_open(row):
		return
	var body: Actor = _wizard_of(player)
	var table: RewardTable = _table(row.table) if row.table != &"" and row.table != BossStaffs.TABLE else null
	var held: int = body.inventory.count_of(COIN_BAG, RerollBase.REWARD) if body != null and body.inventory != null else 0
	if held <= 0 or (table == null and row.table != BossStaffs.TABLE):
		_refuse_reroll(player, offer)
		return
	var fresh: RewardOffer = _rolled_anew(row, table)
	if fresh.size() == 0 or not body.inventory.take(COIN_BAG, RerollBase.REWARD):
		_refuse_reroll(player, offer)
		return
	row.kinds = fresh.kinds
	row.ids = fresh.ids
	row.counts = fresh.counts
	row.stacks = fresh.stacks
	if row.lying and not row.shrine:
		# Its look follows its best choice's tier.
		_say_reward_item(row, true)
	if events != null:
		var choices: Array[Dictionary] = []
		choices.assign(_offer_view(row)["choices"])
		events.reward_rerolled.emit(player, offer, choices)
	_say_waiting(player)


## Offer `row`'s choices rolled again from its `table` (null: a boss's staffs), as many as it offered.
func _rolled_anew(row: RewardOffer, table: RewardTable) -> RewardOffer:
	var player: int = row.seat
	var fresh := RewardOffer.new()
	fresh.seat = player
	var roll: int = _rerolls[player]
	_rerolls[player] += 1
	if row.table == BossStaffs.TABLE:
		BossStaffs.roll_into(fresh, _sim(), player, roll, loot.place_of(row.room), registry, loot.boss_of(row.room), BossStaffs.REROLL_PURPOSE)
		return fresh
	var cards: RewardCards = _cards()
	var odds: ChestOdds = _chest_odds(cards, ChestOdds.REROLL_TIER_PURPOSE, row.room, table.richer)
	odds.relic_lean = _ward_lean(1 << player)
	# A shrine's pile of Runedust (MP5c) is no roll: it stays, in its slot among the choices rolled anew.
	var pile: int = row.pile_choice()
	RewardRoll.fill(fresh, table, row.size() - (1 if pile >= 0 else 0), _sim(), player, roll, cards, REROLL_PURPOSE, REROLL_CARD_PURPOSE, [], odds, row.first_kind)
	if fresh.size() == 0:
		return fresh
	# Its staff choices rolled anew (RL5b), under the reroll's own purpose: a chest's counter moved on
	# here would shift the seat's next chest's staffs.
	_staff_rerolls[player] = StaffLines.roll_into(fresh, 0, registry, _sim(), StaffLines.REROLL_PURPOSE, player, _staff_rerolls[player], loot.place_of(row.room))
	if not row.shrine:
		_put_find(fresh)
	if pile >= 0:
		fresh.insert(pile, MetaRules.PILE_KIND, MetaRules.PILE_KIND, row.counts[pile])
	return fresh


## A staff behind a deed lies in the chest `offer`, if one falls to it (`StaffFinds`).
func _put_find(offer: RewardOffer) -> void:
	var found: StringName = finds.put_into(offer, offer.seat, _pool(), _sim())
	if found != &"" and events != null:
		events.find_laid.emit(found)


func _refuse_reroll(player: int, offer: int) -> void:
	if events != null:
		events.reward_reroll_refused.emit(player, offer)


## A new world (FIRST_ROOM entered): the coins, shelves and pools of the one before are gone with it.
func _on_room_entered(_room_id: StringName, room: int) -> void:
	if room == EventsScript.FIRST_ROOM:
		_clear_coins()
		_clear_piles()
		_clear_sheets()
		# A burst's line not finished in the world before is gone with it (its coins too): an id
		# reused later never meets a stale entry.
		_burst_lines.clear()
		_burst_coins.clear()
		_clear_rooms()
		_unlay_rewards()
		# A clear of the world before not yet rolled: rolled now, waiting, never at the old spots.
		for at in _due_spots.size():
			_due_spots[at] = Vector2.INF
		# A run's world begun (its stats ruled): its start heals lie once a wizard stands in it.
		_heals_due = _stats_ruled


## Seat `player` asked to buy shelf item `item` (a command): sold if it still lies on its shelf, in
## reach of the standing body the seat drives (its wizard, or a foe it possesses: the actor doing the
## buying, the owner's of 2026-11-19), which pays from its own coins and has room for it; else
## `shelf_refused` (an item gone or out of reach says nothing).
func _on_shelf_buy_requested(player: int, item: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var body: Actor = _driven_of(player)
	var board: int = altars.sign_numbers.find(item)
	if board >= 0:
		if body != null and body.is_present() and body.local_place().distance_squared_to(altars.sign_at[board]) <= SHELF_REACH * SHELF_REACH:
			_reroll_shelf(player, board, body)
		return
	var at: int = altars.item_numbers.find(item)
	if at < 0 or body == null or not body.is_present() or body.local_place().distance_squared_to(altars.item_at[at]) > SHELF_REACH * SHELF_REACH:
		return
	var price: int = altars.price_of(at, stat_of(player, &"price_scale"))
	var staff: ItemStack = altars.item_stacks[at]
	if _coins_in(body) < price or not (_give_stack_to(body, staff) if staff != null else _give_to(body, altars.item_kinds[at], altars.item_ids[at], altars.item_counts[at])):
		if events != null:
			events.shelf_refused.emit(player, item)
		return
	body.inventory.take(COIN_BAG, CoinBase.ID, price)
	_say_spent(player, price)
	_took(player, altars.item_kinds[at])
	_say_picked(body.id, altars.item_kinds[at], altars.item_ids[at], altars.item_at[at])
	_say_item(at, false)
	altars.remove_item(at)
	_look_at_shelves()


## Seat `player` asked to sell one copy of card `card` at level `level` (a command; docs/milestones/
## run-loop.md, RL4, the owner's answer 7): the standing body the seat drives, within an altar's reach,
## holding the card (in its card bag, else in a slot of a staff of its own, which gives it back first),
## loses that copy (of that level, run loop RL6a) and gains `sell_price_for` coins (by its level) in its
## own stack (`card_sold`); else `card_sell_refused` with the reason (`Altars.REFUSED_*`), nothing
## changed. A sold card is gone, never put on the shelf.
func _on_card_sell_requested(player: int, card: StringName, level: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var body: Actor = _driven_of(player)
	if body == null or not body.is_present() or body.inventory == null or altars.altar_near(body.local_place(), SHELF_REACH) < 0:
		_refuse_sale(player, Altars.REFUSED_REACH)
		return
	var price: int = sell_price_for(player, card, level)
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	if level < CardLevels.FIRST or level > CardLevels.TOP or price < 0:
		_refuse_sale(player, Altars.REFUSED_NO_CARD)
		return
	# Everything checked before anything changes: the coins must fit, and a card on a staff only comes
	# out through the bag (`Inventory.set_card` gives it back there), so the bag must have room for it.
	var coins: ItemStack = ItemStack.of(ItemKinds.COIN, CoinBase.ID, price)
	var in_bag: bool = body.inventory.count_of(bag, card, level) > 0
	var slot: Vector2i = Vector2i(-1, -1) if in_bag else _staff_slot_of(body, card, level)
	if not in_bag and slot.x < 0:
		_refuse_sale(player, Altars.REFUSED_NO_CARD)
		return
	if not body.inventory.has_room(coins) or (not in_bag and not body.inventory.has_room(ItemStack.card(card, 1, level))):
		_refuse_sale(player, Altars.REFUSED_NO_ROOM)
		return
	if not in_bag and body.inventory.set_card(slot.x, slot.y, &"") != Inventory.Refusal.NONE:
		_refuse_sale(player, Altars.REFUSED_NO_CARD)
		return
	body.inventory.take(bag, card, 1, level)
	body.inventory.add(coins)
	if events != null:
		events.card_sold.emit(player, card, price)


## Seat `player` asked to reroll altar `altar` (by number, or one of its items' numbers; a command, the
## owner's answer N): the standing body the seat drives, within its reach, holding a reward reroll
## (`RerollBase.REWARD`, its currency bag), spends one and the altar's items are rolled anew
## (`Altars.reroll_altar`; `altar_rerolled`), the first seat in a tick; else `altar_reroll_refused`
## with the reason, nothing spent.
func _on_altar_reroll_requested(player: int, altar: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var at: int = altars.altar_of(altar)
	var body: Actor = _driven_of(player)
	if at < 0 or body == null or not body.is_present() or body.inventory == null or not altars.reaches(at, body.local_place(), SHELF_REACH):
		_refuse_altar_reroll(player, Altars.REFUSED_REACH)
		return
	var number: int = altars.altar_numbers[at]
	if altars.rerolled_now(number):
		_refuse_altar_reroll(player, Altars.REFUSED_TAKEN)
		return
	if body.inventory.count_of(COIN_BAG, RerollBase.REWARD) <= 0:
		_refuse_altar_reroll(player, Altars.REFUSED_NO_REROLL)
		return
	var gone: Array[int] = _items_of_altar(number)
	if not altars.reroll_altar(at, _table(altars.altar_tables[at]), _sim(), _cards(), _shop_lean(), registry, _ward_lean(ALL_SEATS), loot.place_of(altars.altar_rooms[at])):
		_refuse_altar_reroll(player, Altars.REFUSED_NOTHING)
		return
	body.inventory.take(COIN_BAG, RerollBase.REWARD, 1)
	altars.mark_rerolled(number)
	_say_restocked(gone)
	if events != null:
		events.altar_rerolled.emit(number)


## The command `dev_give_requested` (the developer menu; the owner, 2026-12-09): seat `player`'s
## wizard gets the `kind` `id` (a card at `level`; `DevGifts`) as a reward's item would come, into its
## bag, or laid at its feet when the bag is full (`Inventory.give_or_drop`). Nothing for a seat with
## no wizard or an id with no content.
func _on_dev_give_requested(player: int, kind: StringName, id: StringName, level: int) -> void:
	var body: Actor = _wizard_of(player) if player >= 0 and player < SEATS else null
	if body == null or body.inventory == null:
		return
	var stack: ItemStack = dev_gifts.stack_for(player, kind, id, level, registry, _sim(), loot.place_of(body.room))
	if stack != null:
		body.inventory.give_or_drop(stack)


## Seat `player` asked to merge two copies of card `card` at level `level` (a command; docs/milestones/
## run-loop.md, RL6b): the standing body the seat drives, within MERGER_REACH of a Spellmerger's stone,
## holding two copies of the card at that level among its own bag and staffs and `merge_price_for`
## coins, gets one copy at `level + 1` where the higher-placed copy was (`Merger.merge`; `card_merged`);
## else `card_merge_refused` with the reason (`Merger.REFUSED_*`), nothing changed. No chance.
func _on_card_merge_requested(player: int, card: StringName, level: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var body: Actor = _driven_of(player)
	var stone: int = merger.stone_near(body.local_place(), MERGER_REACH) if body != null and body.is_present() and body.inventory != null else -1
	if stone < 0:
		_refuse_merge(player, Merger.REFUSED_REACH)
		return
	var price: int = merge_price_for(player, level)
	var answer: StringName = Merger.merge(body.inventory, card, level, price)
	if answer != Merger.MERGED:
		_refuse_merge(player, answer)
		return
	_say_spent(player, price)
	if events != null:
		events.card_merged.emit(player, card, level + 1, price, merger.stone_at[stone])


## What seat `seat` pays to merge two copies at `level` into one a level up (`Merger.price_for`, by its
## `price_scale` times its `merge_price_scale`, MP14's Merger's Thumb; -1 at the top).
func merge_price_for(seat: int, level: int) -> int:
	return Merger.price_for(level, stat_of(seat, &"price_scale") * stat_of(seat, &"merge_price_scale"))


## Seat `player` asked to send staff `number` home (a command; `Sendoffs`): the standing body the seat drives, within
## SENDOFF_REACH of a slingshot it has sent none from.
func _on_staff_send_requested(player: int, number: int, instead: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var body: Actor = _driven_of(player)
	var sling: int = _sling_of(body)
	var run: Sim = _sim()
	var hung: Dictionary[int, KeptStaff] = sendoffs.rack(run.meta)
	var inventory: Inventory = body.inventory if body != null else null
	var reason: StringName = sendoffs.refusal(player, inventory, sling, number, instead, hung)
	var kept: KeptStaff = sendoffs.send(player, inventory, sling, number, instead, hung, run.run_seed, _stick_casts) if reason == &"" else null
	if events == null:
		return
	if kept == null:
		events.staff_send_refused.emit(player, reason if reason != &"" else Sendoffs.REFUSED_NO_STAFF)
		return
	events.staff_sent_home.emit(player, kept, hung.get(sendoffs.down[-1]), sendoffs.sling_at[sling])


## Whether a walking stick holding `cards` at `levels` casts a spell first, and can pay for each of its casts.
func _stick_casts(cards: Array[StringName], levels: PackedInt32Array) -> bool:
	if spells == null:
		return false
	var made: CompiledStaff = spells.compile_staff(cards, Sendoffs.STICK, 1.0, 1, levels)
	if made.casts.is_empty() or made.casts[0].carrier_cards.is_empty():
		return false
	for cast: CompiledCast in made.casts:
		if cast.mana > Sendoffs.STICK.max_mana:
			return false
	return true


func _sling_of(body: Actor) -> int:
	return sendoffs.sling_near(body.local_place(), SENDOFF_REACH) if body != null and body.is_present() and body.inventory != null else Sendoffs.NONE


func _refuse_merge(player: int, reason: StringName) -> void:
	if events != null:
		events.card_merge_refused.emit(player, reason)


## The Magician's hat takes a card from other seats now (Flow's).
func _on_card_hat_told(room: int, middle: Vector2, seats: int) -> void:
	card_hat.open(room, middle, seats)


## Seat `player` gives the Magician one copy of card `card` at `level` (a command; docs/milestones/magician.md, "A
## card in the hat"): the standing body the seat drives, at his hat with its turn still to have, holding it in its
## card bag. The card goes, one of the six on its board comes out (`CardHat`) into the bag, each copy with no
## room there at its feet (`card_given`); else `card_give_refused` with the reason, nothing changed.
func _on_card_give_requested(player: int, card: StringName, level: int) -> void:
	if player < 0 or player >= SEATS:
		return
	var body: Actor = _body_at_hat(player)
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	if body == null:
		_refuse_card(player, CardHat.REFUSED_REACH)
		return
	if level < CardLevels.FIRST or level > CardLevels.TOP or body.inventory.count_of(bag, card, level) < 1:
		_refuse_card(player, CardHat.REFUSED_NO_CARD)
		return
	var way: int = card_hat.roll(player, _sim())
	var got: ItemStack = _board_of(player, card, level)[way]
	card_hat.given += 1
	card_hat.seats &= ~(1 << player)
	body.inventory.take(bag, card, 1, level)
	# Copy by copy: with room for one of two, that one is in the bag and only the other lies on the floor.
	for _copy in got.count if got != null else 0:
		body.inventory.give_or_drop(ItemStack.card(got.id, 1, got.level))
	if events != null:
		events.card_given.emit(player, card_hat.room, card, level, way, got.id if got != null else &"", got.level if got != null else 0, got.count if got != null else 0, body.place())


func _refuse_card(player: int, reason: StringName) -> void:
	if events != null:
		events.card_give_refused.emit(player, reason)


## What may come out for seat `seat`'s card (`CardHat.board_of`), from the run's own pool.
func _board_of(seat: int, card: StringName, level: int) -> Array[ItemStack]:
	return card_hat.board_of(seat, card, _card_tier(card), level, _cards(), _sim())


## Card `card`'s own rarity, whatever its level.
func _card_tier(card: StringName) -> int:
	return LootTier.of_item(ItemKinds.CARD, card, registry, spells)


## The standing body seat `seat` drives while it may give the Magician a card (null: it may not).
func _body_at_hat(seat: int) -> Actor:
	if card_hat.seats & (1 << seat) == 0:
		return null
	var body: Actor = _driven_of(seat)
	return body if body != null and body.is_present() and body.inventory != null and card_hat.takes_from(seat, body.local_place()) else null


func _refuse_sale(player: int, reason: StringName) -> void:
	if events != null:
		events.card_sell_refused.emit(player, reason)


func _refuse_altar_reroll(player: int, reason: StringName) -> void:
	if events != null:
		events.altar_reroll_refused.emit(player, reason)


## The first slot of a staff of `body`'s own holding card `card` at `level`: (its staff's number, the
## slot), or (-1, -1) for none.
static func _staff_slot_of(body: Actor, card: StringName, level: int) -> Vector2i:
	for number: int in body.inventory.numbers():
		var cards: Array[StringName] = body.inventory.cards_of(number)
		var levels: PackedInt32Array = body.inventory.levels_of(number)
		for slot in cards.size():
			if cards[slot] == card and CardLevels.level_at(levels, slot) == level:
				return Vector2i(number, slot)
	return Vector2i(-1, -1)


## A special room opened (Flow's, CB11): a shop's altars are stocked from `table` at `spots` with its
## reroll sign at `board`, a fountain's pool filled at `area`, a Spellmerger's stone set at `board`
## (RL6b). Once a room.
func _on_special_room_opened(room: int, fill: StringName, table: StringName, area: Rect2, spots: PackedVector2Array, board: Vector2) -> void:
	if fill == RoomKind.FILL_SHOP and not altars.has_shop(room):
		_stock_shelf(room, table, spots, board)
	elif fill == RoomKind.FILL_MERGER and not merger.has_stone(room):
		# A Spellmerger's stone, at `board` (run loop RL6b).
		merger.set_stone(room, board)
		if events != null:
			events.merger_shown.emit(room, board, true)
	elif fill == RoomKind.FILL_SENDOFF:
		sendoffs.set_sling(room, board)
	elif fill == RoomKind.FILL_FOUNTAIN and not _pool_rooms.has(room):
		var most: float = 0.0
		for seat in SEATS:
			if _wizard_of(seat) != null:
				most = maxf(most, stat_of(seat, &"fountain_pool"))
		_pool_rooms.append(room)
		_pool_areas.append(area)
		_pool_left.append(POOL_HEALTH * most)
		_pool_most.append(POOL_HEALTH * most)
		_say_pool(_pool_rooms.size() - 1)


## A foe died at `position` (possessed or not): by its `EnemyBase.coin_drop_chance` (the run's
## chance, `DROP_PURPOSE`, keyed by its actor key and counted), the coins in its own currency bag land
## there, spread round it (the owner, 2026-11-19: what it carries, less what a seat possessing it
## spent). The keys it carries (taken while a seat possessed it) are laid by a roll of their own
## (`_drop_keys`; the owner, 2026-11-25), whatever becomes of its coins.
func _on_enemy_died(_killer: int, enemy: Node, position: Vector2, _shot: int) -> void:
	var body := enemy as Actor
	if body == null:
		return
	if projectiles != null:
		position = BossBurial.beside(body.data, position, projectiles.grid())
	_drop_dust(body, position)
	if body.inventory != null:
		# The coins it took later (a player's dropped one, taken while possessed) drop where it fell as
		# plain coins, one's own to whoever walks over them (the owner, 2026-11-19), never shared and
		# never lost; only what it came carrying follows the shared rule below.
		body.inventory.drop_taken(ItemKinds.COIN)
		_drop_keys(body)
		_drop_staffs(body, position)
	if body.data == null or body.is_add:
		# An add (a boss's waves, boss plan OB13) drops no coins: waves without end would fill coin stacks.
		return
	# A boss's partner (the Crutch's Cane) may fall last: the room's boss is the boss.
	if body.data.boss and registry != null and registry.get_resource(&"bosses", body.data.id) != null:
		loot.set_boss(body.room, body.data.id)
	_drop_relics(body)
	_drop_loot(body, position)
	_drop_heal(body, position)
	# Only the coins it came carrying and held all along are shared (the owner, 2026-11-19: everything
	# is droppable): a coin a player dropped, taken by a possessed foe, is not made into one a player
	# then, so dropping never makes coins. Those dropped above, as plain coins.
	var carried: int = body.inventory.carried_kept() if body.inventory != null else 0
	if carried <= 0:
		return
	# The Runekeeper's Rich Dead (MP6): what it carried times the party's `coin_drop_scale` (1: as it
	# carried, no roll).
	carried = loot.coins(carried, _party_stat(&"coin_drop_scale"), _key_of(body), _sim())
	if carried <= 0:
		return
	if body.bursting:
		# It burst into pieces: its coins wait for the last of them (`_on_burst_paid`); an entry left
		# under its id (a line never finished) is replaced. Its loot, keys and staffs dropped above.
		var at: int = _burst_lines.find(body.id)
		if at >= 0:
			_burst_lines.remove_at(at)
			_burst_coins.remove_at(at)
		_burst_lines.append(body.id)
		_burst_coins.append(carried)
		return
	if body.data.boss:
		# A boss's coins go to every player at once (decision 25): its room's portal home opens as it
		# is cleared, and nobody should lose them to it. Always, whatever its drop chance (the owner,
		# 2026-11-19: a boss always pays), so no roll is made.
		for seat in SEATS:
			if actors != null and actors.home_of_seat(seat) != ActorsScript.NONE:
				_add_coins(seat, carried)
		return
	var roll: float = _sim().chance(DROP_PURPOSE, _key_of(body), _drops)
	_drops += 1
	if roll >= body.data.coin_drop_chance:
		return
	for i in carried:
		lay_coin(_coin_spot(position, i))


# --- Runedust's piles (meta progression MP5b) ---------------------------------------------------

## A foe fell at `position`: its drops (dust_piles.gd, `DustPiles.drops_of`: its own by id, else an
## elite's biome's) lie there, each by its own chance (its pile of Runedust, and its blueprints, MP9:
## round the pile, `_lay_blueprints`), or wait for its lair's clear; a body of the room's fight falling
## in a room a pile waits on moves where that pile will lie (its last body). An add drops none and moves
## none (a burst's pieces: `_on_burst_paid`); a dev run drops none.
func _drop_dust(body: Actor, position: Vector2) -> void:
	if body.is_add:
		return
	dust.fell_in(body.home_room, position)
	if dust.barred or body.data == null:
		return
	var pool: ContentPool = _pool()
	var drops: MetaDrops = DustPiles.drops_of(pool, body.data, body.is_elite())
	if drops == null:
		return
	var amount: int = DustPiles.amount_of(drops, pool.meta_rules(), DustSection.shares_of(_sim().meta_ruling))
	# Its blueprints by their own chance (rolled only when one could drop: the game with no blueprint
	# to find, as tests and bots play, rolls as before).
	var blueprints: int = 0
	var waiting: bool = drops.at_room_clear() and dust.waits_for(body.home_room, body.data.id)
	if drops.blueprints > 0 and not waiting and not pool.blueprints_unfound().is_empty() and loot.blueprints_come(drops.blueprint_chance, _key_of(body), _sim()):
		blueprints = drops.blueprints
	if drops.at_room_clear():
		dust.wait(body.home_room, body.data.id, amount, position, blueprints)
		return
	if blueprints > 0:
		_lay_blueprints(_seen_spot(position), blueprints, _key_of(body))
	if amount <= 0:
		return
	if drops.chance < 1.0:
		var roll: float = _sim().chance(DustPiles.PURPOSE, _key_of(body), dust.rolls)
		dust.rolls += 1
		if roll >= drops.chance:
			return
	_lay_pile(_seen_spot(position), amount)


## Room `room` was cleared: the piles waiting on it (a lair's) are due, laid at the step where its last
## body fell.
func _on_room_cleared(_room_id: StringName, room: int) -> void:
	dust.clear_room(room)


## The run is a dev run from now on (Progression's word): no pile lies or waits any more.
func _on_dev_run_marked() -> void:
	_offer_no_dust()


## The run's outcome is decided (Flow's `run_outcome_decided`, won or lost, as its departure for the
## hub begins; MP5d, the owner's answer of 2026-12-16: "No, they're lost"): a pile still on the floor,
## or waiting for a lair's clear, can no longer be taken and is gone, never gathered for the party;
## nothing more lies or waits.
func _on_run_outcome_decided(_victory: bool) -> void:
	_offer_no_dust()


## The run's own ending opened (Flow's `EndingHold`): nobody can walk over to what the last boss dropped any more, so
## it comes to them.
func _on_ending_opened(seat: int, _fell_at: Vector2, _ticks: int, fresh: bool, _farewell: bool) -> void:
	if fresh:
		handed_to = seat


## The run offers no Runedust from now on (a dev run, or its outcome reached): the piles lying are said
## gone, none lies or waits any more, and a shrine's piles not yet taken leave its offers.
func _offer_no_dust() -> void:
	dust.bar()
	_clear_piles()
	# Nor any blueprint (MP9: a dev run finds none; one left lying at the run's outcome is lost).
	sheets.bar()
	_clear_sheets()
	# A shrine's piles not yet taken are gone from its offers (MP5c); their power rewards stay.
	for offer: RewardOffer in _offers:
		var pile: int = offer.pile_choice()
		if pile < 0:
			continue
		offer.kinds.remove_at(pile)
		offer.ids.remove_at(pile)
		offer.counts.remove_at(pile)
		if pile < offer.stacks.size():
			offer.stacks.remove_at(pile)
		if events != null:
			# A menu open on it turns over to the choices left.
			var choices: Array[Dictionary] = []
			choices.assign(_offer_view(offer)["choices"])
			events.reward_rerolled.emit(offer.seat, offer.number, choices)
		_say_waiting(offer.seat)


## The dying foe `body` (no add) drops a healing potion where it fell by the party's `heal_drop` chance
## (the Runekeeper's Mending Drops, MP6; `Loot.heals`, no roll at 0); a foe with no home room (a
## placed dummy) none. The potion is `MetaRules.heal_drop_potion`'s (content/meta/meta_rules.tres), a
## walk-over drop the Items area lays and the first wizard with room in the bag takes (MP6b,
## `walk_over_drop_requested`; the owner, 2026-12-16: "Into the bag").
func _drop_heal(body: Actor, position: Vector2) -> void:
	if body.home_room < 0 or events == null:
		return
	if not loot.heals(_party_stat(&"heal_drop"), _key_of(body), _sim()):
		return
	var rules: MetaRules = _pool().meta_rules() if _pool() != null else null
	var potion: StringName = rules.heal_drop_potion if rules != null else MetaRules.new().heal_drop_potion
	events.walk_over_drop_requested.emit(ItemStack.of(ItemKinds.POTION, potion, 1), position, body.home_room)


## A world's start heals (meta progression MP14, the perk Second Wind: the party's run stat
## `biome_heals`): that many of `MetaRules.heal_drop_potion` laid as walk-over drops by the first seat's
## wizard standing in the world (over a hole: at the nearest ground), once a world. None at 0.
func _lay_start_heals() -> void:
	var body: Actor = null
	for seat in SEATS:
		body = _wizard_of(seat)
		if body != null:
			break
	if body == null:
		return
	_heals_due = false
	var count: int = roundi(_party_stat(&"biome_heals"))
	if count <= 0 or events == null:
		return
	for at in count:
		var where: Vector2 = body.place() + HEAL_SPOT + HEAL_STEP * float(at)
		if projectiles != null and projectiles.grid().touches_hole(where, COIN_RADIUS):
			where = projectiles.grid().nearest_ground(where, COIN_RADIUS)
		_lay_heal(where, body.room)


## A small healing potion dropped at `where` in room `room`, to be taken by walking over it.
func _lay_heal(where: Vector2, room: int) -> void:
	var rules: MetaRules = _pool().meta_rules() if _pool() != null else null
	var potion: StringName = rules.heal_drop_potion if rules != null else MetaRules.new().heal_drop_potion
	events.walk_over_drop_requested.emit(ItemStack.of(ItemKinds.POTION, potion, 1), where, room)


## `where`, or the nearest ground a thing can lie on.
func _ground_by(where: Vector2) -> Vector2:
	return projectiles.grid().nearest_ground(where, COIN_RADIUS) if projectiles != null else where


## A pile of `amount` laid at `where` and said.
func _lay_pile(where: Vector2, amount: int) -> void:
	if dust.lay(where, amount) >= 0:
		_say_pile(dust.numbers.size() - 1, true)


## Where what a foe drops for the save lies, seen by all: the nearest floor to where it fell (`where`) with CLEAR_FLOOR
## round it and no chest as near, walked to from there, so never in a wall, over a hole, behind a pillar, in a door's zone
## or across a pit; with less room round it where there is none within SEEN_STEPS.
func _seen_spot(where: Vector2) -> Vector2:
	if projectiles == null:
		return where
	var grid: RoomGrid = projectiles.grid()
	var fell: Vector2 = grid.nearest_ground(where, COIN_RADIUS)
	for clear: float in [CLEAR_FLOOR, CLEAR_FLOOR * 0.5, COIN_RADIUS]:
		var best := Vector2.INF
		var nearest: float = INF
		for y in range(-SEEN_STEPS, SEEN_STEPS + 1):
			for x in range(-SEEN_STEPS, SEEN_STEPS + 1):
				var spot: Vector2 = fell + Vector2(x, y) * SEEN_STEP
				var far: float = spot.distance_squared_to(fell)
				if far < nearest and _is_clear(grid, spot, clear) and not _by_a_chest(spot) and grid.line_clear(fell, spot) and grid.walk_clear(fell, spot):
					nearest = far
					best = spot
		if best.is_finite():
			return best
	return fell


## Whether the floor round `spot` is clear as far as `reach`: ring by ring, as a circle is only asked at its rim.
static func _is_clear(grid: RoomGrid, spot: Vector2, reach: float) -> bool:
	var ring: float = reach
	while ring > 0.0:
		if grid.circle_blocked(spot, ring, true):
			return false
		ring -= SEEN_STEP
	return true


## The chests of a clear have just come: a pile, and the blueprints round it, that one came over (a boss's, laid as it
## fell) lie beside them instead.
func _out_from_under_chests() -> void:
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	for where: Vector2 in dust.at:
		from.append(where)
		to.append(_seen_spot(where) if _by_a_chest(where) else where)
	for i in range(from.size() - 1, -1, -1):
		if to[i] != from[i]:
			var amount: int = dust.amounts[i]
			_say_pile(i, false)
			dust.take(i)
			_lay_pile(to[i], amount)
	for i in range(sheets.numbers.size() - 1, -1, -1):
		var where: Vector2 = sheets.at[i]
		var with: int = range(from.size()).find_custom(func(pile: int) -> bool: return where.distance_to(from[pile]) < CLEAR_FLOOR * 0.5)
		var spot: Vector2 = where + to[with] - from[with] if with >= 0 else (_seen_spot(where) if _by_a_chest(where) else where)
		if spot != where:
			var id: StringName = sheets.ids[i]
			var tier: int = sheets.tiers[i]
			_say_sheet(i, false)
			sheets.take(i)
			if sheets.lay(spot, id, tier) >= 0:
				_say_sheet(sheets.numbers.size() - 1, true)


## Whether a chest lies, or is about to, within CLEAR_FLOOR of `spot`.
func _by_a_chest(spot: Vector2) -> bool:
	for lies: Vector2 in _due_spots:
		if lies.is_finite() and lies.distance_to(spot) < CLEAR_FLOOR:
			return true
	return _offers.any(func(offer: RewardOffer) -> bool: return offer.lying and offer.at.distance_to(spot) < CLEAR_FLOOR)


## Each pile a standing wizard's feet reach is taken whole, by the first seat in order, for the party
## (`dust_taken`: Progression counts it for the run and the save). The piles due at a lair's clear are
## laid first.
func _take_piles() -> void:
	_lay_due_piles()
	if dust.numbers.is_empty():
		return
	_find_takers()
	var at: int = 0
	while at < dust.numbers.size():
		var taker: int = _taker_of(dust.at[at], DustPiles.REACH) if handed_to < 0 else handed_to
		if taker == ActorsScript.NONE:
			at += 1
			continue
		_take_pile(at, taker)


## The piles due at a lair's clear laid, each with its blueprints.
func _lay_due_piles() -> void:
	for due: Array in dust.due():
		var spot: Vector2 = _seen_spot(due[0] as Vector2)
		_lay_pile(spot, int(due[1]))
		_lay_blueprints(spot, int(due[2]), int(due[3]))


## Pile `at` (its index) taken whole by seat `taker`.
func _take_pile(at: int, taker: int) -> void:
	var amount: int = dust.amounts[at]
	_say_pile(at, false)
	dust.take(at)
	events.dust_taken.emit(taker, amount)


## How many choices seat `seat` rolls from `table`: the table's own count (a shrine's power rewards,
## MP5c), else the seat's `reward_choices`.
func _choices_of(seat: int, table: RewardTable) -> int:
	return table.choices if table.choices > 0 else int(stat_of(seat, &"reward_choices"))


## The seats with a wizard (a shrine's pile is the party's factor for them, MP5c).
func _players() -> int:
	var count: int = 0
	for seat in SEATS:
		if _wizard_of(seat) != null:
			count += 1
	return count


## Where a cleared room's shrine stands among its reward spots `spots` (`RuneShrines.place_of`), on the
## nearest clear ground; INF for none given.
func _shrine_place(spots: PackedVector2Array) -> Vector2:
	var where: Vector2 = RuneShrines.place_of(spots)
	if where.is_finite() and projectiles != null and projectiles.grid().touches_hole(where, COIN_RADIUS):
		where = projectiles.grid().nearest_ground(where, COIN_RADIUS)
	return where


## Room `room`'s shrine said standing, with the seats whose own pick still lies at it.
func _say_shrine(room: int) -> void:
	var at: int = shrines.index_of(room)
	if at < 0:
		return
	var waiting: int = 0
	for offer: RewardOffer in _offers:
		if offer.shrine and offer.lying and offer.room == room:
			waiting |= 1 << offer.seat
	_said_shrines[room] = true
	if events != null:
		events.rune_shrine_changed.emit(room, shrines.at[at], waiting, true)


## Room `room`'s shrine said gone (its world went).
func _say_shrine_gone(room: int) -> void:
	_said_shrines.erase(room)
	if events != null:
		events.rune_shrine_changed.emit(room, Vector2.ZERO, 0, false)


## Pile `at` (its index) said lying or gone.
func _say_pile(at: int, lying: bool) -> void:
	var number: int = dust.numbers[at]
	if lying:
		_said_piles[number] = true
	else:
		_said_piles.erase(number)
	if events != null:
		events.dust_pile_changed.emit(number, dust.at[at], dust.amounts[at], lying)


func _clear_piles() -> void:
	for at in dust.numbers.size():
		_say_pile(at, false)
	dust.clear()


# --- Blueprints (meta progression MP9) ----------------------------------------------------------

## `count` blueprints laid round `where` (`BlueprintDrops.SPREAD`; a spot in a wall or behind one: at
## `where`; over a hole: at the nearest ground), each a different one the save has not found and the
## run has not laid (`Loot.blueprints`, keyed by `key`), in its drawn thing's tier. None when barred.
func _lay_blueprints(where: Vector2, count: int, key: int) -> void:
	if count <= 0 or sheets.barred:
		return
	var pool: ContentPool = _pool()
	var picked: Array[StringName] = loot.blueprints(sheets.open_of(pool.blueprints_unfound()), count, key, _sim())
	for i in picked.size():
		var spot: Vector2 = where + BlueprintDrops.SPREAD[i % BlueprintDrops.SPREAD.size()]
		if projectiles != null:
			var grid: RoomGrid = projectiles.grid()
			if grid.circle_blocked(spot, COIN_RADIUS) or not grid.line_clear(where, spot):
				spot = where
			if grid.touches_hole(spot, COIN_RADIUS):
				spot = grid.nearest_ground(spot, COIN_RADIUS)
		if sheets.lay(spot, picked[i], pool.blueprint_tier(picked[i])) >= 0:
			_say_sheet(sheets.numbers.size() - 1, true)


## Each blueprint a standing wizard's feet reach is taken by the first seat in order, for the save
## (`blueprint_taken`: Progression keeps it), its pickup heard (`item_picked_up`, the BLUEPRINT kind).
func _take_blueprints() -> void:
	if sheets.numbers.is_empty():
		return
	_find_takers()
	var at: int = 0
	while at < sheets.numbers.size():
		var taker: int = _taker_of(sheets.at[at], BlueprintDrops.REACH) if handed_to < 0 else handed_to
		if taker == ActorsScript.NONE:
			at += 1
			continue
		_take_sheet(at, taker)


## Blueprint `at` (its index) taken by seat `taker`.
func _take_sheet(at: int, taker: int) -> void:
	var id: StringName = sheets.ids[at]
	var where: Vector2 = sheets.at[at]
	_say_sheet(at, false)
	sheets.take(at)
	events.blueprint_taken.emit(taker, id)
	_say_picked(actors.actor_of_seat(taker), ItemKinds.BLUEPRINT, id, where)


## Blueprint `at` (its index) said lying or gone.
func _say_sheet(at: int, lying: bool) -> void:
	var number: int = sheets.numbers[at]
	if lying:
		_said_sheets[number] = true
	else:
		_said_sheets.erase(number)
	if events != null:
		events.blueprint_changed.emit(number, sheets.at[at], sheets.ids[at], sheets.tiers[at], lying)


func _clear_sheets() -> void:
	for at in sheets.numbers.size():
		_say_sheet(at, false)
	sheets.clear()


## Where the `i`-th coin laid round `position` lands: its spread spot, or `position` itself when that
## spot is in a wall or behind one.
func _coin_spot(position: Vector2, i: int) -> Vector2:
	var spot: Vector2 = position + COIN_SPREAD[i % COIN_SPREAD.size()]
	if projectiles != null and (projectiles.grid().circle_blocked(spot, COIN_RADIUS) or not projectiles.grid().line_clear(position, spot)):
		return position
	return spot


## The last piece of the body `caller`'s burst fell at `position` (`burst_paid`): the coins it kept as
## it crumbled are paid as its death would have paid them: a boss's to every player, any other's laid
## where the last piece fell.
func _on_burst_paid(caller: int, data: EnemyBase, _killer: int, position: Vector2) -> void:
	# A lair's pile waiting for its foe lies where the last piece of its burst fell.
	if data != null:
		dust.burst_ended(data.id, position)
	var at: int = _burst_lines.find(caller)
	if at < 0:
		return
	var coins: int = _burst_coins[at]
	_burst_lines.remove_at(at)
	_burst_coins.remove_at(at)
	if data != null and data.boss:
		for seat in SEATS:
			if actors != null and actors.home_of_seat(seat) != ActorsScript.NONE:
				_add_coins(seat, coins)
		return
	# A foe that is no boss pays what it carried, unrolled: its death was its roll's moment, and it
	# held its coins back for the line instead.
	for i in coins:
		lay_coin(_coin_spot(position, i))


## The staffs of the dying foe `body` at `position`. A boss's never drop. A foe's that is no elite, and those an
## elite took (while possessed), lie where it fell as it held them, their cards and sigils on them
## (`Inventory.drop_staff`, `item_drop_requested`, laid by Items): shared, first come. An elite's own fall rarely
## (`_drop_spoils`, the first few of a room: `Loot.elite_pays`), but the cards and sigils a player put on them always do (`EliteDrops.added`).
func _drop_staffs(body: Actor, position: Vector2) -> void:
	if body.data != null and body.data.boss:
		return
	if not body.is_elite():
		for number in body.inventory.rolled_staffs():
			body.inventory.drop_staff(number)
		return
	for number in EliteDrops.taken(body):
		body.inventory.drop_staff(number)
	var falling: int = Inventory.NO_STAFF
	if not body.is_add and loot.elite_pays(body.home_room, SPOILS.most_a_room):
		falling = _drop_spoils(body, position)
	var added: Array[ItemStack] = EliteDrops.added(body, falling)
	if falling != Inventory.NO_STAFF:
		body.inventory.drop_staff(falling)
	if events != null:
		for stack: ItemStack in added:
			for _copy in stack.count:
				var one: ItemStack = stack.copy()
				one.count = 1
				events.item_drop_requested.emit(body.id, one)


## What the dying elite `body` gives beside what it carries (`EliteSpoils`; the owner, 2026-12-29): by its chance
## one of the staffs it fought with, whole, its cards and sigils on it; else one of their cards, a rarer one
## more likely, and a pile of coins. Returns the staff that is to fall (`Inventory.NO_STAFF`: none does). Two rolls an elite that gives (SPOILS_PURPOSE), whatever comes of them.
func _drop_spoils(body: Actor, position: Vector2) -> int:
	var dice := PackedFloat64Array()
	for _die in 2:
		dice.append(_sim().chance(SPOILS_PURPOSE, _key_of(body), _spoils))
		_spoils += 1
	var staffs: Array[int] = EliteDrops.own(body).keys()
	if not staffs.is_empty() and SPOILS.leaves_staff(dice[0]):
		return staffs[mini(floori(dice[1] * float(staffs.size())), staffs.size() - 1)]
	var tier_of: Callable = func(card: StringName) -> int: return spells.component_tier(card) if spells != null else LootTier.COMMON
	var card: StringName = EliteDrops.drawn(EliteDrops.fought_with(body), SPOILS, tier_of, dice[1])
	if card != &"" and events != null:
		events.loot_drop_requested.emit(ItemStack.card(card), position, body.home_room)
	for i in SPOILS.pile(_party_stat(&"coin_drop_scale")):
		lay_coin(_coin_spot(position, i))
	return Inventory.NO_STAFF


## The dying foe `body` (no add) draws on its home room's card budget (`Loot.draw`) and each card it
## drops is laid where it fell (`loot_drop_requested`, the Items area's). A boss drops none (its chest
## is the reward); a foe with no home room (a room's placed dummy, a row run's) none.
func _drop_loot(body: Actor, position: Vector2) -> void:
	if body.data.boss or body.home_room < 0 or events == null:
		return
	var room: int = body.home_room
	var count: int = loot.draw(room, _sim())
	if count <= 0:
		return
	var cards: RewardCards = _cards()
	var tiers: PackedInt32Array = _tiers_of(cards)
	var weights: PackedFloat64Array = LootLean.weigh(cards, _party_cards(), loot.depth_of(room), _party_stat(&"loot_lean"))
	var luck: float = _party_stat(&"loot_luck")
	for i in count:
		var id: StringName = loot.card(room, _sim(), cards, tiers, weights, luck)
		if id != &"":
			events.loot_drop_requested.emit(ItemStack.card(id), position, room)


## The odds a chest's cards are picked by (`ChestOdds`), its tier under `purpose`: a tier richer
## than a drop at the depth of the fights begun so far (and a tier more in a room whose loot is scaled
## up: a pocket world's chest, open-world OW13, `LootRules.richer_of` of room `room`'s loot scale), with
## the party's highest `loot_luck`, and the build lean at that depth with the party's highest
## `loot_lean`.
func _chest_odds(cards: RewardCards, purpose: StringName, room: int = -1, richer: int = 0) -> ChestOdds:
	var odds := ChestOdds.new()
	odds.tier_purpose = purpose
	odds.tier_weights = LootRules.tier_weights(_party_stat(&"loot_luck"), loot.fights(), LootRules.CHEST_RICHER + richer + LootRules.richer_of(loot.scale_of(room)))
	odds.tiers = _tiers_of(cards)
	odds.lean = LootLean.weigh(cards, _party_cards(), loot.fights(), _party_stat(&"loot_lean"))
	return odds


## Each card of `cards`' tier (`LootTier`), by its index.
func _tiers_of(cards: RewardCards) -> PackedInt32Array:
	var tiers := PackedInt32Array()
	for id: StringName in cards.ids:
		tiers.append(spells.component_tier(id) if spells != null else LootTier.COMMON)
	return tiers


## Seat `player` took an item of `kind` (a chest's choice, a shelf's item): a sigil ends its first
## chest's guarantee.
func _took(player: int, kind: StringName) -> void:
	if kind == ItemKinds.SIGIL and player >= 0 and player < SEATS:
		_sigil_given |= 1 << player


## The ward lean of the seats in `seats` (a bit a seat; RL7b, `LootLean.ward_lean`): every relic that
## wards an element their wizards' own casts can hit them with (`Spells.caster_wards`) and which they do
## not hold already, by id. An altar
## is the party's (ALL_SEATS), a chest its seat's.
func _ward_lean(seats: int) -> Dictionary[StringName, float]:
	var bits: int = 0
	for seat in SEATS:
		if (seats & (1 << seat)) == 0:
			continue
		var body: Actor = _wizard_of(seat)
		if body != null and spells != null:
			# A ward it holds already wards as a second would (copies count once): no lean to it; a self
			# ward held covers every element (RL7c): no lean at all.
			var held: RelicEffects = _effects_of(seat)
			if not held.passes_self():
				bits |= spells.caster_wards(body.id) & ~held.wards
	if bits == 0 or registry == null:
		var none: Dictionary[StringName, float] = {}
		return none
	return LootLean.ward_lean(_pool().relics(), bits)


## Every card the party's wizards hold now (one entry a copy): each seat's wizard's staffs' cards and
## its card bag, seats in order.
func _party_cards() -> Array[StringName]:
	var out: Array[StringName] = []
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	for seat in SEATS:
		var body: Actor = _wizard_of(seat)
		if body == null or body.inventory == null:
			continue
		for number: int in body.inventory.numbers():
			out.append_array(body.inventory.cards_of(number))
		for stack: ItemStack in body.inventory.stacks_in(bag):
			for copy in maxi(stack.count, 1):
				out.append(stack.id)
	return out


## The highest of the party's `stat` (the seats with a wizard; its base with none), as a fountain's
## pool takes the highest `fountain_pool`.
func _party_stat(stat: StringName) -> float:
	var found: bool = false
	var best: float = RunStats.base_of(stat)
	for seat in SEATS:
		if actors == null or actors.home_of_seat(seat) == ActorsScript.NONE:
			continue
		var value: float = stat_of(seat, stat)
		best = value if not found else maxf(best, value)
		found = true
	return best


## The run filled room `room` with `enemies`: its foes that drop cards (not a boss) are its budget's
## count, and `loot_scale` how much richer its drops are (`Loot.filled`; open-world OW2); an id the
## registry has no enemy of never stands, so never counts.
func _on_run_room_filled(room: int, enemies: Array[StringName], _scale: float, _group: int, _refill_at: int, _stagger: float, _elites: Array[StringName], _elite_staffs: Array, loot_scale: float) -> void:
	var foes: int = 0
	for id: StringName in enemies:
		var data: EnemyBase = _enemy_data_of(id)
		if data != null and data.scene != null and not data.boss:
			foes += 1
	loot.filled(room, foes, loot_scale)


## Room `room` has `foes` foes in place of those it was filled with, before its fight begins.
func _on_room_foes_changed(room: int, foes: int) -> void:
	loot.recount(room, foes)


## Room `room`'s fight began with the wizards of `seats` in it: its card budget, the sum of their
## `loot_cards` times the room's loot scale (`Loot.scale_of`; open-world OW2: a side fight's 1.5),
## rounded, frozen now (`Loot.begin`).
func _on_room_fight_begun(room: int, seats: PackedInt32Array) -> void:
	var due: float = 0.0
	for seat: int in seats:
		if seat >= 0 and seat < SEATS:
			due += stat_of(seat, &"loot_cards")
	loot.begin(room, roundi(due * loot.scale_of(room)))


## The enemy or boss `id` (`EnemyBase.FOLDERS`, in turn), or null.
func _enemy_data_of(id: StringName) -> EnemyBase:
	if registry == null:
		return null
	for folder: StringName in EnemyBase.FOLDERS:
		var data: EnemyBase = registry.get_resource(folder, id) as EnemyBase
		if data != null:
			return data
	return null


## The keys the dying `body` carries (taken while a seat possessed it; it has an inventory) are laid
## where it fell, as the items they are (`Inventory.drop_taken`: each its taker's own, by A), by its
## `EnemyBase.key_drop_chance` (the owner, 2026-11-25: "Drop by chance", a half): one roll a foe
## holding any (the run's chance, `KEY_DROP_PURPOSE`, keyed by its actor key, counted by
## `_key_drops`), all its keys or none; lost with it otherwise. An add rolls as any foe (a key was
## never made by its wave); a boss's are always laid, with no roll (a boss always pays), as a body's
## with no data.
func _drop_keys(body: Actor) -> void:
	if body.inventory.count_of(ItemKinds.bag_of(ItemKinds.KEY), KeyBase.ID) <= 0:
		return
	if body.data != null and not body.data.boss:
		var roll: float = _sim().chance(KEY_DROP_PURPOSE, _key_of(body), _key_drops)
		_key_drops += 1
		if roll >= body.data.key_drop_chance:
			return
	body.inventory.drop_taken(ItemKinds.KEY)


## The relics the dying `body` wears that its data may lay (`EnemyBase.relic_drops`; the owner,
## 2026-12-22): each by a roll of its own (`RELIC_DROP_PURPOSE`, keyed by its actor key, counted by
## `_relic_drops`), a boss's too, laid where it fell as the item it is
## (`Inventory.drop`: one it no longer holds is not), for whoever takes it.
func _drop_relics(body: Actor) -> void:
	if body.inventory == null:
		return
	for relic: StringName in body.data.relic_drops:
		var roll: float = _sim().chance(RELIC_DROP_PURPOSE, _key_of(body), _relic_drops)
		_relic_drops += 1
		if roll < body.data.relic_drops[relic]:
			body.inventory.drop(ItemKinds.bag_of(ItemKinds.RELIC), relic)


## What `body`'s rolls are keyed by (0 with no table or id): its actor key, or a prop's with its birth alone. A
## far prop gives its id back and takes another as its piece is laid again (gameplay/flow/README.md), so
## a key with the id in it would change what it drops with how often a player came by.
func _key_of(body: Actor) -> int:
	if actors == null or body.id == ActorsScript.NONE:
		return 0
	return actors.birth_of(body.id) * ActorsScript.ACTORS if body.prop != null else actors.key_of(body.id)


## The meta's changes of the run stats (the run's ruling's `stats` section, worked out at its start):
## a copy. Taken only as a run of rooms begins, so the hub never has them (boons are a run's).
func _meta_changes() -> Array[StatChange]:
	return StatsSection.changes_of(_sim().meta_ruling).duplicate()


## A run of rooms begins: the meta's changes of the run stats, then the run's own (the Run area's).
func _on_run_stats_ruled(changes: Array[StatChange]) -> void:
	_stats_ruled = true
	_run_changes = _meta_changes() + changes
	for seat in SEATS:
		_say_stats(seat)
		# A price in reach follows the player's `price_scale`.
		_say_shelf_near(seat)


# --- Inside -----------------------------------------------------------------------------

## Put `count` of the item `kind` `id` into seat `seat`'s wizard's inventory (a staff with no
## cards, as its content is). False, and nothing changes, when it has no wizard, the item no content
## of its kind, or its bag no room.
func _give(seat: int, kind: StringName, id: StringName, count: int) -> bool:
	return _give_to(_wizard_of(seat), kind, id, count)


## Put `count` of the item `kind` `id` into `body`'s inventory, as `_give` says.
func _give_to(body: Actor, kind: StringName, id: StringName, count: int) -> bool:
	if body == null or body.inventory == null:
		return false
	var stack: ItemStack = _stack_of(kind, id, count)
	if stack == null or not body.inventory.has_room(stack):
		return false
	return body.inventory.add(stack)


## A copy of `stack` (a chest's or an altar's: a rolled staff, RL5b, or a card of a higher level, RL6a)
## into `body`'s inventory. False, and nothing changes, with no body, no item (a staff with no staff) or
## no room in its bag.
func _give_stack_to(body: Actor, stack: ItemStack) -> bool:
	if body == null or body.inventory == null or stack == null or (stack.kind == ItemKinds.STAFF and stack.staff == null):
		return false
	var made: ItemStack = stack.copy()
	made.number = ItemStack.NO_NUMBER
	if not body.inventory.has_room(made):
		return false
	return body.inventory.add(made)


## `count` of the item `kind` `id` as a stack: a staff its content empty (copies, one a stack), any
## other kind just its kind, id and count; null for a staff the registry has none of.
func _stack_of(kind: StringName, id: StringName, count: int) -> ItemStack:
	if kind == ItemKinds.STAFF:
		var base := ItemLooks.content_of(kind, id, registry) as StaffBase
		if base == null:
			return null
		var staff: ItemStack = ItemStack.of_staff(base)
		staff.count = count
		return staff
	return ItemStack.of(kind, id, count)


## The wizard of seat `seat` (its own body, also while it drives another), or null.
func _wizard_of(seat: int) -> Actor:
	if actors == null:
		return null
	var id: int = actors.home_of_seat(seat)
	return actors.node_of(id) as Actor if id != ActorsScript.NONE else null


## The body seat `seat` drives now (its wizard, or a foe it possesses), or null.
func _driven_of(seat: int) -> Actor:
	if actors == null:
		return null
	var id: int = actors.actor_of_seat(seat)
	return actors.node_of(id) as Actor if id != ActorsScript.NONE else null


## The coins in `body`'s currency bag (0 for none, or no inventory).
static func _coins_in(body: Actor) -> int:
	return body.inventory.count_of(COIN_BAG, CoinBase.ID) if body != null and body.inventory != null else 0


## What the relics of seat `seat`'s wizard do (`RelicEffects`, run loop RL7c, its Inventory's: each copy
## counted); none for no wizard. Rewards reads its stat changes (`RunStats.value_with`) and its wards.
func _effects_of(seat: int) -> RelicEffects:
	var body: Actor = _wizard_of(seat)
	if body == null or body.inventory == null:
		return RelicEffects.new()
	return body.inventory.relic_effects()


## The cards a reward may give (the run's, `ContentPool.cards`: every card its meta unlocked, in the
## registry's order), with each one's kind and complexity.
func _cards() -> RewardCards:
	return _pool().cards()


## What may enter the run (core/base/content_pool.gd, meta progression MP4): the one place Rewards
## reaches its cards, relics, sigils and tables' lines, never the registry's lists.
func _pool() -> ContentPool:
	return _sim().pool_of(registry)


## The first seat (in order) whose driven wizard, standing, reaches `at` with its feet (as
## `_find_takers` last found them); NONE for none.
func _taker_of(at: Vector2, reach: float = COIN_REACH) -> int:
	for seat in SEATS:
		if _takers & (1 << seat) != 0 and _taker_at[seat].distance_squared_to(at) <= reach * reach:
			return seat
	return ActorsScript.NONE


## Where each seat's standing body stands, for `_taker_of` (`_takers`: a bit a seat with one).
func _find_takers() -> void:
	_takers = 0
	if _taker_at.size() != SEATS:
		_taker_at.resize(SEATS)
	for seat in SEATS:
		var id: int = actors.actor_of_seat(seat)
		if id == ActorsScript.NONE:
			continue
		var body := actors.node_of(id) as Actor
		if body != null and body.is_present():
			_takers |= 1 << seat
			_taker_at[seat] = body.place()


## Seat `seat`'s coin stack changed by `amount` (a fall takes no more than it holds): its wizard's
## currency bag, said by its Inventory (`bag_changed`). Nothing for a seat with no wizard.
func _add_coins(seat: int, amount: int) -> void:
	var body: Actor = _wizard_of(seat)
	if amount == 0 or body == null or body.inventory == null:
		return
	if amount > 0:
		body.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, amount))
	else:
		body.inventory.take(COIN_BAG, CoinBase.ID, mini(-amount, coins_of(seat)))


func _clear_coins() -> void:
	var numbers: PackedInt32Array = _coin_numbers.duplicate()
	var at: PackedVector2Array = _coin_at.duplicate()
	_coin_numbers.clear()
	_coin_at.clear()
	for i in numbers.size():
		_say_coin(numbers[i], at[i], false)


## Room `room`'s shop stocked from the table `table_id`: its altars, one item a spot of `spots`, rolled
## once (`Altars.stock`), and its reroll sign at `board`.
func _stock_shelf(room: int, table_id: StringName, spots: PackedVector2Array, board: Vector2) -> void:
	var table: RewardTable = _table(table_id)
	if table == null:
		push_warning("Rewards: no shelf table '%s' (content/rewards), so the shop stands empty." % table_id)
		return
	var items: int = altars.item_numbers.size()
	altars.stock(room, table_id, table, spots, board, _sim(), _cards(), _shop_lean(), registry, _ward_lean(ALL_SEATS), loot.place_of(room))
	for at in range(items, altars.item_numbers.size()):
		_say_item(at, true)
	_say_sign(altars.sign_numbers.size() - 1, true)


## The reward table `id` (content/rewards, or a lodger's own gift, `LodgerBase.gift_of`) as the run's pool
## leaves it (`ContentPool.table`: a line naming a locked item left out), or null.
func _table(id: StringName) -> RewardTable:
	if registry == null:
		return null
	return _pool().table(LodgerBase.gift_of(registry, id) if LodgerBase.is_gift(id) else registry.get_resource(TABLES, id) as RewardTable)


## The build lean an altar's cards are picked by (`LootLean.weigh`, by the cards' index): what the party
## holds now, at the depth of the fights begun so far, with its highest `loot_lean`.
func _shop_lean() -> PackedFloat64Array:
	return LootLean.weigh(_cards(), _party_cards(), loot.fights(), _party_stat(&"loot_lean"))


## The numbers of altar `number`'s items, before a restock (each said gone after it, `_say_restocked`).
func _items_of_altar(number: int) -> Array[int]:
	var out: Array[int] = []
	for at in altars.item_numbers.size():
		if altars.item_altars[at] == number:
			out.append(altars.item_numbers[at])
	return out


## After a restock of altars: each item of `gone` (numbers) no longer there said gone, each item now
## there said lying, and the seats' items in reach found again.
func _say_restocked(gone: Array[int]) -> void:
	for number: int in gone:
		if not altars.item_numbers.has(number):
			_said_items.erase(number)
			if events != null:
				events.shelf_changed.emit(number, Vector2.ZERO, {}, 0, false)
	for at in altars.item_numbers.size():
		if not _said_items.has(altars.item_numbers[at]):
			_say_item(at, true)
	_look_at_shelves()


## Seat `player`'s body `body`, at reroll sign `board` (its index), asked to reroll its shop's altars
## (the owner's ask of 2026-11-19): with the sign's price (`Altars.sign_price` of its uses, times the
## player's `price_scale`) in the body's own coins, the price comes off its coin stack and every altar
## of the shop is stocked anew (`Altars.reroll_shelf`); the sign's price rises. Else `shelf_refused`.
func _reroll_shelf(player: int, board: int, body: Actor) -> void:
	var room: int = altars.sign_rooms[board]
	var price: int = altars.sign_price_of(board, stat_of(player, &"price_scale"))
	var gone: Array[int] = []
	for at in altars.item_numbers.size():
		if altars.item_rooms[at] == room:
			gone.append(altars.item_numbers[at])
	if _coins_in(body) < price or not altars.reroll_shelf(board, _table(altars.sign_tables[board]), _sim(), _cards(), _shop_lean(), registry, _ward_lean(ALL_SEATS), loot.place_of(altars.sign_rooms[board])):
		if events != null:
			events.shelf_refused.emit(player, altars.sign_numbers[board])
		return
	body.inventory.take(COIN_BAG, CoinBase.ID, price)
	_say_spent(player, price)
	_say_restocked(gone)
	_say_sign(board, true)
	for seat in SEATS:
		if _shelf_near[seat] == altars.sign_numbers[board]:
			# Its price for them rose.
			_say_shelf_near(seat)


## Each seat's shelf item, empty altar spot or reroll sign in reach: the one nearest the own feet of
## the standing body it drives within SHELF_REACH (`Altars.nearest`), said as it changes, and said
## again as what it may sell or reroll there changes.
func _look_at_shelves() -> void:
	for seat in SEATS:
		var near: int = -1
		var body: Actor = _driven_of(seat)
		if body != null and body.is_present():
			near = altars.nearest(body.local_place(), SHELF_REACH)
		if near != _shelf_near[seat]:
			_shelf_near[seat] = near
			_say_shelf_near(seat)
		elif near >= 0 and altars.altar_of(near) >= 0 and _more_key(seat) != _said_more[seat]:
			_say_shelf_near(seat)


## Each seat's Sendoff's slingshot in reach, said as it changes, and again as what it may send does.
func _look_at_sendoffs() -> void:
	if sendoffs.sling_rooms.is_empty():
		return
	for seat in SEATS:
		var near: int = _sling_of(_driven_of(seat))
		if near != _sendoff_near[seat] or (near >= 0 and _sendoff_key(seat) != _said_sendoff[seat]):
			_sendoff_near[seat] = near
			_say_sendoff_near(seat)


## What `sendoff_near_changed` says for seat `seat`, cheap to compare each tick: its staffs' numbers, and how many staffs
## were sent (a seat's having sent, and the rack, follow it).
func _sendoff_key(seat: int) -> PackedInt32Array:
	var body: Actor = _driven_of(seat)
	var key: PackedInt32Array = body.inventory.numbers() if body != null and body.inventory != null else PackedInt32Array()
	key.append(sendoffs.sent.size())
	return key


func _say_sendoff_near(seat: int) -> void:
	_said_sendoff[seat] = PackedInt32Array()
	if events == null:
		return
	var near: int = _sendoff_near[seat]
	var staffs: Array[Dictionary] = []
	var hung: Array[Dictionary] = []
	var body: Actor = _driven_of(seat)
	if near < 0 or near >= sendoffs.sling_at.size() or body == null or body.inventory == null:
		events.sendoff_near_changed.emit(seat, false, Vector2.ZERO, staffs, hung)
		return
	_said_sendoff[seat] = _sendoff_key(seat)
	if not sendoffs.has_sent(near, seat):
		for number: int in body.inventory.numbers():
			var stack: ItemStack = body.inventory.staff(number)
			staffs.append({"number": number, "name": stack.shown_name(), "staff": stack.as_staff(), "numbers": stack.numbers(), "sigils": stack.sigils.duplicate(), "home": stack.is_lent()})
		var rack: Dictionary[int, KeptStaff] = sendoffs.rack(_sim().meta)
		if Sendoffs.is_full(rack):
			for peg: int in rack:
				if not rack[peg].is_given():
					hung.append(_hung_view(peg, rack[peg]))
	events.sendoff_near_changed.emit(seat, true, sendoffs.sling_at[near], staffs, hung)


## The plain view of `kept`, hanging on peg `peg`: named as its staff when it has no name of its own.
func _hung_view(peg: int, kept: KeptStaff) -> Dictionary:
	var staff: StaffBase = ItemKinds.content(ItemKinds.STAFF, kept.id, registry) as StaffBase
	var said: String = kept.numbers.name
	if said == "":
		said = staff.shown_name() if staff != null else String(kept.id).capitalize()
	return {"peg": peg, "name": said, "staff": kept.numbers.applied_to(staff) if staff != null else null, "numbers": kept.numbers, "sigils": kept.sigils.duplicate()}


## Each seat's Spellmerger's stone in reach (run loop RL6b): the one nearest the own feet of the
## standing body it drives within MERGER_REACH, said as it changes, and said again as what it may
## merge there changes.
func _look_at_mergers() -> void:
	if merger.stone_rooms.is_empty():
		return
	for seat in SEATS:
		var near: int = -1
		var body: Actor = _driven_of(seat)
		if body != null and body.is_present():
			near = merger.stone_near(body.local_place(), MERGER_REACH)
		if near != _merger_near[seat]:
			_merger_near[seat] = near
			_say_merger_near(seat)
		elif near >= 0 and _pairs_key(seat) != _said_pairs[seat]:
			_say_merger_near(seat)


## Say seat `seat`'s stone in reach and what it may merge there (`merger_near_changed`).
func _say_merger_near(seat: int) -> void:
	_said_pairs[seat] = []
	if events == null:
		return
	var near: int = _merger_near[seat]
	var pairs: Array[Dictionary] = []
	if near < 0 or near >= merger.stone_at.size():
		events.merger_near_changed.emit(seat, false, Vector2.ZERO, pairs)
		return
	var key: Array = _pairs_key(seat)
	_said_pairs[seat] = key
	for at in range(0, key.size(), PAIR_WIDTH):
		var level: int = int(key[at + 1])
		var view: Dictionary = _view_of(ItemKinds.CARD, key[at], 1, level + 1)
		view["from"] = level
		view["price"] = int(key[at + 2])
		view["afford"] = bool(key[at + 3])
		pairs.append(view)
	events.merger_near_changed.emit(seat, true, merger.stone_at[near], pairs)


## What seat `seat`'s driven body may merge as a flat row (id, level, price, whether it has the coins;
## PAIR_WIDTH a pair), cheap to compare each tick (`Merger.pairs_of`'s order).
func _pairs_key(seat: int) -> Array:
	var out: Array = []
	var body: Actor = _driven_of(seat)
	if body == null or body.inventory == null:
		return out
	var coins: int = _coins_in(body)
	var pairs: Array = Merger.pairs_of(body.inventory)
	for at in range(0, pairs.size(), 2):
		var price: int = merge_price_for(seat, int(pairs[at + 1]))
		out.append_array([pairs[at], pairs[at + 1], price, coins >= price])
	return out


## Each seat at the Magician's hat, and what it may give him: said as it changes.
func _look_at_hat() -> void:
	for seat in SEATS:
		var body: Actor = _body_at_hat(seat)
		if body == null and _said_hat[seat].is_empty():
			continue
		if _hat_key(body) != _said_hat[seat]:
			_say_hat_near(seat)


## What `body` (null: nobody) may give the Magician as a flat row, cheap to compare: its room's hat, then each card
## of its bag and level. Empty for nobody.
func _hat_key(body: Actor) -> Array:
	var out: Array = []
	if body == null:
		return out
	out.append(card_hat.room)
	for stack: ItemStack in body.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		out.append_array([stack.id, stack.level, stack.count])
	return out


## Say what seat `seat` may give the Magician, and what may come of each (`card_hat_near_changed`).
func _say_hat_near(seat: int) -> void:
	var body: Actor = _body_at_hat(seat)
	_said_hat[seat] = _hat_key(body)
	if events == null:
		return
	var shown: Array[Dictionary] = []
	if body == null:
		events.card_hat_near_changed.emit(seat, false, Vector2.ZERO, shown)
		return
	for stack: ItemStack in body.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		var view: Dictionary = _view_of(ItemKinds.CARD, stack.id, stack.count, stack.level)
		var board: Array[Dictionary] = []
		for out: ItemStack in _board_of(seat, stack.id, stack.level):
			board.append(_view_of(ItemKinds.CARD, out.id, out.count, out.level) if out != null else {})
		view["board"] = board
		view["rarest"] = _card_tier(stack.id) >= LootTier.FABLED
		shown.append(view)
	events.card_hat_near_changed.emit(seat, true, card_hat.middle + TrickLook.HAT_AREA.get_center(), shown)


## Each seat's own reward item in reach: the oldest of its lying offers nearest the own feet of the
## standing body it drives within REWARD_REACH, said as it changes.
func _look_at_rewards() -> void:
	for seat in SEATS:
		var near: int = -1
		var body: Actor = _driven_of(seat)
		if body != null and body.is_present():
			var best: float = SHRINE_REACH * SHRINE_REACH
			for offer: RewardOffer in _offers:
				if offer.seat != seat or not offer.lying:
					continue
				var gap: float = body.local_place().distance_squared_to(offer.at)
				var reach: float = SHRINE_REACH if offer.shrine else REWARD_REACH
				if gap <= reach * reach and gap <= best and (near < 0 or gap < best):
					best = gap
					near = offer.number
		if near != _reward_near[seat]:
			_reward_near[seat] = near
			_say_reward_near(seat)


## A pocket world closed for good (`pocket_closed`, Flow's; open-world OW13): a chest left unopened in
## its `area` is gone with it (nothing to come back to), as a world's are (`_unlay_rewards`).
func _on_pocket_closed(_source: int, area: Rect2) -> void:
	_unlay_rewards(area)


## Every reward item lying (in `area`, when it has one) is lost with its world (a new world, a run's
## start; the owner, 2026-11-19: an unopened chest is gone with the biome; a pocket world closed, open-
## world OW13): its offer goes, said gone. An offer waiting lying nowhere (its player was away, rule 4)
## still waits.
func _unlay_rewards(area: Rect2 = Rect2()) -> void:
	var changed: int = 0
	var at: int = 0
	while at < _offers.size():
		var offer: RewardOffer = _offers[at]
		if offer.lying and (not area.has_area() or area.has_point(offer.at)):
			changed |= 1 << offer.seat
			if offer.shrine:
				# A shrine's pick is never lost (MP5c, rule 4): it waits on its seat's corner panel.
				_let_wait(offer)
				at += 1
				continue
			_say_reward_item(offer, false, true)
			_offers.remove_at(at)
		else:
			at += 1
	for room: int in (shrines.clear_in(area) if area.has_area() else shrines.rooms.duplicate()):
		_say_shrine_gone(room)
	if not area.has_area():
		shrines.clear()
	for seat in SEATS:
		if changed & (1 << seat) != 0:
			_say_waiting(seat)
		if _reward_near[seat] >= 0:
			_reward_near[seat] = -1
			_say_reward_near(seat)
	if changed != 0:
		_say_rewards_left(false)


## The party left room `room` of a chamber run for good (`chamber_left`, Flow's; docs/milestones/chamber-
## runs.md, CH1e): every offer still lying there waits on its seat's corner panel instead (rule 4), and a
## clear there not yet rolled will. An island's chest nobody could reach on foot (`across`) is lost. What lies on its floor, Runedust
## too, is left behind (the owner, 2027-01-02: "No, you have to pick it up").
func _on_chamber_left(room: int) -> void:
	for due in _due_rooms.size():
		if _due_rooms[due] == room:
			for seat in SEATS:
				_due_spots[due * SEATS + seat] = Vector2.INF
	var changed: int = 0
	var lost: Array[RewardOffer] = []
	for offer: RewardOffer in _offers:
		if offer.lying and offer.room == room:
			changed |= 1 << offer.seat
			if offer.across:
				# Never reached (docs/milestones/across-the-void.md): it stays where it lies.
				lost.append(offer)
			else:
				_let_wait(offer)
	for offer: RewardOffer in lost:
		_say_reward_item(offer, false, true)
		_offers.erase(offer)
	if shrines.remove(room):
		_say_shrine_gone(room)
	if changed == 0:
		return
	for seat in SEATS:
		if changed & (1 << seat) != 0:
			_say_waiting(seat)
	_look_at_rewards()
	_say_rewards_left(false)


## The island of room `room` holds gifts (`isle_gifts_due`, Flow's; docs/milestones/across-the-void.md):
## each seat's chest, in sight across the gap from the first entry (`open` false; a seat come since gets
## its own as the island opens), or the pedestals' relic and staff, laid once it is open.
func _on_isle_gifts_due(room: int, holds: StringName, table_id: StringName, spots: PackedVector2Array, open: bool) -> void:
	var table: RewardTable = _table(table_id)
	if table == null:
		push_warning("Rewards: no reward table '%s' (content/rewards), so an island holds nothing." % table_id)
		return
	if holds == IsleKind.HOLDS_CHEST:
		_lay_isle_chests(room, table_id, table, spots)
	elif holds == IsleKind.HOLDS_PEDESTAL and open:
		var gifts: RewardOffer = IsleGifts.roll_pedestals(table, _sim(), room, _cards(), registry, loot.place_of(room))
		for at in mini(gifts.size(), spots.size()):
			var stack: ItemStack = gifts.stack_of(at) if gifts.stack_of(at) != null else _stack_of(gifts.kinds[at], gifts.ids[at], gifts.counts[at])
			if stack != null and events != null:
				events.item_place_requested.emit(stack, spots[at])


## Room `room`'s island's chest for every seat with a wizard that has not had it, at its spot of `spots`.
func _lay_isle_chests(room: int, table_id: StringName, table: RewardTable, spots: PackedVector2Array) -> void:
	var cards: RewardCards = _cards()
	var odds: ChestOdds = _chest_odds(cards, IsleGifts.CHEST_TIER_PURPOSE, room, table.richer)
	var laid: bool = false
	for seat in mini(SEATS, spots.size()):
		if _wizard_of(seat) == null or not isle_gifts.mark(room, seat):
			continue
		odds.relic_lean = _ward_lean(1 << seat)
		var offer: RewardOffer = _offer_at(seat, room, spots[seat], table_id)
		offer.across = true
		IsleGifts.roll_chest(offer, table, _choices_of(seat, table), _sim(), seat, room, cards, odds, registry, loot.place_of(room))
		if offer.size() > 0:
			_put_find(offer)
		laid = _lay_offer(offer) or laid
	if laid:
		_say_rewards_left(false)


## The lodger of room `room`'s cup gives seat `player` its gift, at `at` (`lodger_gift_due`, Flow's, once a seat).
func _on_lodger_gift_due(room: int, lodger: StringName, player: int, at: Vector2) -> void:
	var table_id: StringName = StringName(LodgerBase.GIFT + String(lodger))
	var table: RewardTable = _table(table_id)
	if table == null or _wizard_of(player) == null:
		return
	var cards: RewardCards = _cards()
	var odds: ChestOdds = _chest_odds(cards, LodgerGifts.TIER_PURPOSE, room, table.richer)
	odds.relic_lean = _ward_lean(1 << player)
	var offer: RewardOffer = _offer_at(player, room, at, table_id)
	LodgerGifts.roll(offer, table, _choices_of(player, table), _sim(), player, room, cards, odds)
	if _lay_offer(offer):
		_say_rewards_left(false)


## The folk `folk_id`, freed from its cage at `at` in room `room`, gives what its gift lays (`FolkGift`; Run's
## `folk_gift_given`): each player's pick from its table, rolled at the next step, and their healing potions, all by the
## cage.
func _on_folk_gift_given(folk_id: StringName, room: int, at: Vector2) -> void:
	var folk: FolkBase = registry.get_resource(FolkBase.FOLDER, folk_id) as FolkBase if registry != null else null
	if folk == null or folk.gift == null:
		return
	if folk.gift.table != &"":
		var spots := PackedVector2Array()
		for step: Vector2 in GIFT_STEPS:
			spots.append(_ground_by(at + step))
		_owe(room, folk.gift.table, spots, ALL_SEATS)
	for seat in SEATS:
		if _wizard_of(seat) == null:
			continue
		for more in folk.gift.potions:
			_lay_heal(_ground_by(at + GIFT_STEPS[seat] + HEAL_STEP * float(more)), room)


## An offer for seat `seat` to lie at `at` in room `room`, from the table `table_id`; its choices still to roll.
static func _offer_at(seat: int, room: int, at: Vector2, table_id: StringName) -> RewardOffer:
	var offer := RewardOffer.new()
	offer.seat = seat
	offer.room = room
	offer.here = true
	offer.lying = true
	offer.at = at
	offer.table = table_id
	return offer


## `offer`, rolled, is numbered, laid where it lies and said to its seat; false for one that rolled nothing.
func _lay_offer(offer: RewardOffer) -> bool:
	if offer.size() == 0:
		return false
	offer.number = _next_offer
	_next_offer += 1
	_offers.append(offer)
	if events != null:
		var choices: Array[Dictionary] = []
		choices.assign(_offer_view(offer)["choices"])
		events.reward_rolled.emit(offer.seat, offer.number, choices, offer.here)
	if offer.lying:
		_say_reward_item(offer, true)
	_say_waiting(offer.seat)
	return true


## The bridge to room `room`'s island rose (`isle_bridged`, Flow's): its chests are ordinary ones now.
func _on_isle_bridged(room: int) -> void:
	var changed: int = 0
	for offer: RewardOffer in _offers:
		if offer.room == room and offer.across:
			offer.across = false
			changed |= 1 << offer.seat
	for seat in SEATS:
		if changed & (1 << seat) != 0:
			_say_waiting(seat)


## Whether `offer`'s seat may open it from where the body it drives stands (`IsleGifts.may_open`).
func _may_open(offer: RewardOffer) -> bool:
	if not offer.across:
		return true
	var body: Actor = _driven_of(offer.seat)
	return body != null and body.is_present() and IsleGifts.may_open(offer, body.local_place(), REWARD_REACH)


## `offer` lies nowhere from now on: its look goes, and it waits on its seat's corner panel.
func _let_wait(offer: RewardOffer) -> void:
	_say_reward_item(offer, false, true)
	offer.lying = false
	offer.at = Vector2.ZERO


## Whether offer number `number` lies as an item.
func _lies(number: int) -> bool:
	for offer: RewardOffer in _offers:
		if offer.number == number:
			return offer.lying
	return false


## Each fountain `delta` seconds on: every hurt standing wizard whose own feet are in its pool draws
## on it (seats in order), until whole or the pool is dry.
func _draw_on_pools(delta: float) -> void:
	for at in _pool_rooms.size():
		if _pool_left[at] <= 0.0:
			continue
		var drawn: bool = false
		for seat in SEATS:
			var body: Actor = _wizard_of(seat)
			if body == null or not body.is_present() or body.health == null or not _pool_areas[at].has_point(body.local_place()):
				continue
			var missing: float = body.health.max_health - body.health.health
			var amount: float = minf(minf(DRAW_RATE * delta, missing), _pool_left[at])
			if amount <= 0.0:
				continue
			_pool_left[at] -= amount
			drawn = true
			events.health_gift_requested.emit(actors.home_of_seat(seat), amount, 0.0)
			if _pool_left[at] <= 0.0:
				_pool_left[at] = 0.0
				break
		if drawn:
			_say_pool(at)


## Shelf item `at`'s price as shown: the run's own `price_scale` (a buyer's relics may change theirs).
func _shown_price(at: int) -> int:
	return altars.price_of(at, RunStats.value_of(&"price_scale", _run_changes))


## Reroll sign `at`'s price as shown (the run's own `price_scale`).
func _sign_shown_price(at: int) -> int:
	return altars.sign_price_of(at, RunStats.value_of(&"price_scale", _run_changes))


## Altar `at`'s (its index) words ("Carrier altar"; an element altar's its element's, "Fire altar";
## empty for a table with no altars).
func _altar_title(at: int) -> String:
	var element: StringName = altars.altar_elements[at]
	if element != &"":
		return ELEMENT_ALTAR % String(ItemLooks.of(ItemKinds.CARD, element, registry, spells)["name"])
	return altars.title_of(at, _table(altars.altar_tables[at]))


## Every shelf, reroll sign and pool gone (each said gone).
func _clear_rooms() -> void:
	for at in altars.item_numbers.size():
		_say_item(at, false)
	for at in altars.sign_numbers.size():
		_say_sign(at, false)
	altars.clear()
	isle_gifts.clear()
	for seat in SEATS:
		if _shelf_near[seat] >= 0:
			_shelf_near[seat] = -1
			_say_shelf_near(seat)
	if not _pool_rooms.is_empty() and events != null:
		events.fountain_changed.emit(-1, Rect2(), 0.0, 0.0)
	_pool_rooms.clear()
	_pool_areas.clear()
	_pool_left.clear()
	_pool_most.clear()
	if not merger.stone_rooms.is_empty() and events != null:
		events.merger_shown.emit(-1, Vector2.ZERO, false)
	merger.clear()
	sendoffs.clear()
	card_hat.clear()
	_look_at_hat()
	for seat in SEATS:
		if _merger_near[seat] >= 0:
			_merger_near[seat] = -1
			_say_merger_near(seat)
		if _sendoff_near[seat] >= 0:
			_sendoff_near[seat] = -1
			_say_sendoff_near(seat)


func _sim() -> Sim:
	return sim if sim != null else Sim.found(self)


## The plain view of offer `offer`: its number, whether its player was there, whether it lies as an
## item in the room (opened there, not from the corner panel) and its choices' views.
func _offer_view(offer: RewardOffer) -> Dictionary:
	var choices: Array[Dictionary] = []
	for choice in offer.size():
		choices.append(_choice_view(offer, choice))
	return {"offer": offer.number, "here": offer.here, "lying": offer.lying, "across": offer.across, "choices": choices}


## The plain view of choice `choice` of `offer`: its kind, id, count, name and icon (a rolled staff's
## its stack's, `_staff_view`).
func _choice_view(offer: RewardOffer, choice: int) -> Dictionary:
	if offer.kinds[choice] == MetaRules.PILE_KIND:
		return _pile_view(shrines.shown_pile(_pool().meta_rules(), offer.seat, offer.counts[choice]))
	var stack: ItemStack = offer.stack_of(choice)
	if stack != null and stack.kind == ItemKinds.STAFF:
		return _staff_view(stack)
	return _view_of(offer.kinds[choice], offer.ids[choice], offer.counts[choice], stack.level if stack != null else CardLevels.FIRST)


## The plain view of a shrine's pile of `amount` Runedust (MP5c), as a choice's: no item, so no icon
## here (the HUD draws Runedust's own by its kind, `MetaRules.PILE_KIND`).
func _pile_view(amount: int) -> Dictionary:
	return {"kind": MetaRules.PILE_KIND, "id": MetaRules.PILE_KIND, "count": amount, "level": CardLevels.FIRST, "name": PILE_NAME % amount, "icon": null, "description": PILE_TEXT, "tier": LootTier.COMMON}


## The plain view of shelf item `at` (as a choice's).
func _item_view(at: int) -> Dictionary:
	var stack: ItemStack = altars.item_stacks[at]
	if stack != null and stack.kind == ItemKinds.STAFF:
		return _staff_view(stack)
	return _view_of(altars.item_kinds[at], altars.item_ids[at], altars.item_counts[at], stack.level if stack != null else CardLevels.FIRST)


## The plain view of the rolled staff `stack` (RL5b), as a choice's: its kind and head's id, its name
## (its roll's: "Quick Curl staff"), its head (the look Feel and the HUD draw it by, as Items' view of a
## lying staff), its numbers, cards and sigils, its numbers in words for the description
## (`StaffNumbers.lines`, then what is on it), the same told in parts for a card that leads with what it is best
## at (`strong`, then the `rest`, of which `comes_with` is what is on it), and its tier (`LootTier.of`: its worth, a
## sigil one up). One with cards built in leads with those, a unique one with a sigil on it with that, and then says what they do.
func _staff_view(stack: ItemStack) -> Dictionary:
	var numbers: StaffNumbers = stack.numbers()
	# What it has built in, or the sigil it always comes with, is what it is best at.
	var built_in: String = BuiltInLook.words_of(stack.as_staff(), registry)
	var leads_sigils: bool = built_in == "" and stack.staff.unique and not stack.sigils.is_empty()
	var does: String = BuiltInLook.lines_of(stack.as_staff(), registry) if stack.as_staff().built_in.size() <= BUILT_IN_TOLD else ""
	if leads_sigils:
		built_in = BuiltInLook.sigil_words_of(stack.sigils, registry)
		does = BuiltInLook.sigil_lines_of(stack.sigils, registry)
	var strongest: StringName = StaffLines.strongest(numbers, registry) if built_in == "" else &""
	var words := PackedStringArray(numbers.lines())
	var rest := PackedStringArray(numbers.lines(strongest))
	var on := PackedStringArray()
	for id: StringName in stack.cards:
		if id != &"":
			on.append(String(ItemLooks.of(ItemKinds.CARD, id, registry, spells)["name"]))
	for id: StringName in stack.sigils if not leads_sigils else ([] as Array[StringName]):
		on.append(String(ItemLooks.of(ItemKinds.SIGIL, id, registry, spells)["name"]))
	if built_in != "":
		words.insert(0, built_in)
	var comes_with: String = "Comes with %s" % ", ".join(on) if not on.is_empty() else ""
	if does != "":
		# After their names.
		comes_with = does if comes_with == "" else "%s. %s" % [does, comes_with]
		words.insert(1, comes_with)
		rest.insert(0, comes_with)
	elif comes_with != "":
		words.append(comes_with)
		rest.append(comes_with)
	var view: Dictionary = {
		"kind": ItemKinds.STAFF, "id": stack.id, "count": 1, "name": stack.shown_name(), "icon": null,
		"head": stack.staff.still_head(), "description": ". ".join(words), "tier": LootTier.of(stack, registry, spells),
		"strong": built_in if built_in != "" else numbers.words_of(strongest), "rest": ". ".join(rest), "comes_with": comes_with,
		"cards": stack.cards.duplicate(), "sigils": stack.sigils.duplicate(),
	}
	numbers.put_in(view)
	return view


## The plain view of a choice of `kind` `id`, `count` of it, at `level` (a card's, run loop RL6a): its
## kind, id, count and `level`, the item's own name, icon and description (`ItemLooks`; the reward
## menu's card shows only these), its name with its level above the first ("Bolt, level 2") and the
## count when there are more than one, and its rarity `tier` (`LootTier`: a level steps it up).
func _view_of(kind: StringName, id: StringName, count: int, level: int = CardLevels.FIRST) -> Dictionary:
	var look: Dictionary = ItemLooks.of(kind, id, registry, spells)
	var view: Dictionary = {"kind": kind, "id": id, "count": count, "level": level, "name": look["name"], "icon": look["icon"], "description": look["description"], "tier": LootTier.of_item(kind, id, registry, spells, level)}
	if level > CardLevels.FIRST:
		view["name"] = "%s, level %d" % [view["name"], level]
	if count > 1:
		view["name"] = "%s x%d" % [view["name"], count]
	return view


func _say_waiting(seat: int) -> void:
	if events != null:
		events.rewards_waiting_changed.emit(seat, waiting_of(seat))


func _say_item(at: int, lying: bool) -> void:
	var number: int = altars.item_numbers[at]
	if lying:
		_said_items[number] = true
	else:
		_said_items.erase(number)
	if events != null:
		events.shelf_changed.emit(number, altars.item_at[at], _item_view(at) if lying else {}, _shown_price(at), lying)


func _say_stats(seat: int) -> void:
	if events != null:
		events.run_stats_told.emit(seat, RunStats.all_with(_run_changes, _effects_of(seat)))


## Say seat `seat`'s shelf thing in reach (`shelf_near_changed`): a sign's view and its price for the
## seat; an item's view and its price for the seat; at an altar (an item of one, or a spot of it
## standing empty: kind ALTAR_KIND) also the altar's `altar` number and `altar_title`, and `more`, what
## else the seat may do there (`_more_of`: a reward reroll of the altar, a sale of each card it holds).
func _say_shelf_near(seat: int) -> void:
	_said_more[seat] = []
	if events == null:
		return
	var near: int = _shelf_near[seat]
	var at: int = altars.item_numbers.find(near)
	var board: int = altars.sign_numbers.find(near)
	if board >= 0:
		var shown: Dictionary = _sign_view()
		shown["price"] = altars.sign_price_of(board, stat_of(seat, &"price_scale"))
		events.shelf_near_changed.emit(seat, near, altars.sign_at[board], shown)
		return
	var altar: int = altars.altar_of(near)
	if near < 0 or altar < 0:
		events.shelf_near_changed.emit(seat, -1, Vector2.ZERO, {})
		return
	var view: Dictionary = {}
	var place: Vector2 = Vector2.ZERO
	if at >= 0:
		view = _item_view(at)
		view["price"] = altars.price_of(at, stat_of(seat, &"price_scale"))
		place = altars.item_at[at]
	else:
		view = {"kind": ALTAR_KIND, "id": &"", "count": 1, "name": _altar_title(altar), "icon": null, "description": ""}
		place = _spot_near(altar, seat)
	view["altar"] = altars.altar_numbers[altar]
	view["altar_title"] = _altar_title(altar)
	_said_more[seat] = _more_key(seat)
	view["more"] = _more_of(seat)
	events.shelf_near_changed.emit(seat, near, place, view)


## The spot of altar `at` (its index) nearest the body seat `seat` drives.
func _spot_near(at: int, seat: int) -> Vector2:
	var body: Actor = _driven_of(seat)
	var found: Vector2 = Vector2.ZERO
	var best: float = INF
	for spot in altars.spot_at.size():
		if altars.spot_altars[spot] != altars.altar_numbers[at]:
			continue
		var gap: float = body.local_place().distance_squared_to(altars.spot_at[spot]) if body != null else 0.0
		if gap < best:
			best = gap
			found = altars.spot_at[spot]
	return found


## What seat `seat`'s driven body may do at an altar besides buying, in order: a reward reroll of the
## altar while it holds any (`what` MORE_REROLL, `count` held), then a sale of each card it holds (bag
## first, then its staffs' slots; `what` MORE_SELL, `id`, `name`, `icon`, `coins`).
func _more_of(seat: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var key: Array = _more_key(seat)
	for at in range(0, key.size(), MORE_WIDTH):
		if key[at] == MORE_REROLL:
			out.append({"what": MORE_REROLL, "name": ALTAR_REROLL_NAME, "count": int(key[at + 2])})
		else:
			var level: int = int(key[at + 3])
			var look: Dictionary = ItemLooks.of(ItemKinds.CARD, key[at + 1], registry, spells)
			var named: String = ("%s, level %d" % [look["name"], level]) if level > CardLevels.FIRST else String(look["name"])
			out.append({"what": MORE_SELL, "id": key[at + 1], "level": level, "name": named, "icon": look["icon"], "coins": int(key[at + 2])})
	return out


## `_more_of`'s actions as a flat row (what, id, a number, a card's level; MORE_WIDTH a action), cheap to
## compare each tick. A card is sold by its level (run loop RL6a): each level it holds is its own action.
func _more_key(seat: int) -> Array:
	var out: Array = []
	var body: Actor = _driven_of(seat)
	if body == null or body.inventory == null:
		return out
	var rerolls: int = body.inventory.count_of(COIN_BAG, RerollBase.REWARD)
	if rerolls > 0:
		out.append_array([MORE_REROLL, &"", rerolls, 0])
	# Each card held once a level, in the order met (the bag first, then the staffs' slots).
	var seen: Array[StringName] = []
	var seen_levels := PackedInt32Array()
	for stack: ItemStack in body.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		_see_card(seen, seen_levels, stack.id, stack.level)
	for number: int in body.inventory.numbers():
		var cards: Array[StringName] = body.inventory.cards_of(number)
		var levels: PackedInt32Array = body.inventory.levels_of(number)
		for slot in cards.size():
			if cards[slot] != &"":
				_see_card(seen, seen_levels, cards[slot], CardLevels.level_at(levels, slot))
	for at in seen.size():
		var coins: int = sell_price_for(seat, seen[at], seen_levels[at])
		if coins > 0:
			out.append_array([MORE_SELL, seen[at], coins, seen_levels[at]])
	return out


## Note the card `id` at `level` in `seen` (and its level beside it) unless it is there already.
static func _see_card(seen: Array[StringName], seen_levels: PackedInt32Array, id: StringName, level: int) -> void:
	for at in seen.size():
		if seen[at] == id and seen_levels[at] == level:
			return
	seen.append(id)
	seen_levels.append(level)


## A reroll sign's view, as a shelf item's choice (its `kind` SHELF_SIGN, no icon: the view draws a sign).
static func _sign_view() -> Dictionary:
	return {"kind": EventsScript.SHELF_SIGN, "id": &"", "count": 1, "name": SIGN_NAME, "icon": null, "description": SIGN_TEXT}


func _say_sign(at: int, lying: bool) -> void:
	var number: int = altars.sign_numbers[at]
	if lying:
		_said_items[number] = true
	else:
		_said_items.erase(number)
	if events != null:
		events.shelf_changed.emit(number, altars.sign_at[at], _sign_view() if lying else {}, _sign_shown_price(at), lying)


## Say `offer` lying or gone; gone `quietly` (lost with its world, not picked: its look goes with
## no burst) is told by the tier `EventsScript.GONE_QUIETLY`.
func _say_reward_item(offer: RewardOffer, lying: bool, quietly: bool = false) -> void:
	if offer.shrine:
		# Its look is its room's shrine's (`_say_shrine`).
		return
	if lying:
		_said_rewards[offer.number] = true
	else:
		_said_rewards.erase(offer.number)
	if events != null:
		var tier: int = EventsScript.GONE_QUIETLY if quietly and not lying else offer.tier(registry, spells)
		events.reward_item_changed.emit(offer.seat, offer.number, offer.at, lying, tier, offer.table)


func _say_reward_near(seat: int) -> void:
	if events == null:
		return
	for offer: RewardOffer in _offers:
		if offer.number == _reward_near[seat]:
			events.reward_near_changed.emit(seat, offer.number, offer.at)
			return
	events.reward_near_changed.emit(seat, -1, Vector2.ZERO)


## Seat `player` paid `coins` (a buy, a reroll sign, a merge): `coins_spent`, for the run's tally (RL9).
func _say_spent(player: int, coins: int) -> void:
	if events != null and coins > 0:
		events.coins_spent.emit(player, coins)


## Actor `actor` picked up an item of `kind` `id` at `at` (for its sound: `item_picked_up`).
func _say_picked(actor: int, kind: StringName, id: StringName, at: Vector2) -> void:
	if events != null and actor != ActorsScript.NONE:
		events.item_picked_up.emit(actor, kind, id, at)


## The rooms still holding a reward to take, told to the view (`rooms_rewards_left`): 1 for each
## room with a clear due to be rolled or an offer lying in it, read from the state and kept nowhere.
func _say_rewards_left(again: bool) -> void:
	if events != null:
		events.rooms_rewards_left.emit(rewards_left(), again)


## By room number: 1 while room holds a reward to take (a clear due to be rolled there, or an offer
## lying in it), as `rooms_rewards_left` tells it; as long as the highest such room.
func rewards_left() -> PackedByteArray:
	var left := PackedByteArray()
	for room: int in _due_rooms:
		_mark(left, room)
	for offer: RewardOffer in _offers:
		if offer.lying:
			_mark(left, offer.room)
	return left


static func _mark(rooms: PackedByteArray, room: int) -> void:
	if room < 0:
		return
	if rooms.size() <= room:
		rooms.resize(room + 1)
	rooms[room] = 1


func _say_pool(at: int) -> void:
	if events != null:
		events.fountain_changed.emit(_pool_rooms[at], _pool_areas[at], _pool_left[at], _pool_most[at])


func _say_coin(number: int, at: Vector2, lying: bool) -> void:
	if lying:
		_said_coins[number] = true
	else:
		_said_coins.erase(number)
	if events != null:
		events.coin_changed.emit(number, at, lying)
