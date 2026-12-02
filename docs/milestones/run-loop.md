# The run loop: loot you can see, a reward model for builds, rolled staffs, the Spellmerger, relics, a start and an end

**Status (2026-12-02): planned with the owner on 2026-12-02, not yet approved; the owner answered the plan's open questions the same day, in two rounds ("The owner's answers" and "The owner's second answers", below); what is still open is under "Open questions for the owner".** Phase RL. It replaces the reward model of [connected-biomes.md](connected-biomes.md) (CB10, CB11: a roll per player on every clear, pick 1 of 3) with drops in the world and coins spent toward a build, and builds the parts of M3's run structure a run still lacks: staffs to find, relics, a run's start and its end. The design changes it needs are proposed in the same PR, in [docs/DESIGN.md](../DESIGN.md) (below, "Changes to DESIGN.md"). The numbers below are proposals; those that are really the owner's are under "Open questions for the owner".

## What the owner asked (2026-12-02)

> "Reward chests are difficult to spot. Rewards rng makes it difficult to focus on a build. New wands can't be obtained atm. Sigils are not implemented. Anything else missing? And what can we do to make a run feel better?"
>
> "Not sure the reward system is even right for this game."

("Wands" means staffs.)

## What is there (main, 2026-12-02)

- **A reward chest is hard to see:** drawn as 10 × 8 px rectangles (`gameplay/feel/reward_items.gd`, `CHEST`), a third of a cell, with no light, no sound and no marker.
- **Rewards scatter a build:** every fight's clear gives each player a `RewardOffer`, pick 1 of 3 (gameplay/rewards, `content/rewards/*.tres`), and a card line picks uniformly from all ~128 cards (`RewardCards`, only a `max_complexity` filter). Nothing leans toward what a player is building, so a run's cards are a lottery.
- **Sigils are never seen:** two exist (`content/sigils/`, the inventory menu puts them on a staff), but each line weighs 0.25 against about 11 to 13 for the rest of the clear, treasure and challenge tables.
- **No new staffs:** 11 premade staffs (`content/items/staffs/`), on the hub's rack only; no table, shop or drop gives one.
- **No relics:** the item kind and `RelicBase` exist (stat changes, an active use); `content/relics/` is empty.
- **No end:** no run-end or summary screen (gameplay/run/README.md, "later"); the run just drops everyone back in the hub.

## What changes for existing features

The owner, 2026-12-02: "I think we should also describe what the plan changes of existing features, to get those questions out of the way". Every existing feature the plan touches, checked against the code on main: kept, changed (how) or removed (and what replaces it). Nothing is removed silently.

| Feature | Today | After the plan | Step | Open question |
| --- | --- | --- | --- | --- |
| A clear's offer, pick 1 of 3 (`RewardOffer`, `room_rewards_due`, `reward_pick_requested`, `RewardRoll`) | every room kind with a table rolls each seat an offer on its clear (fights from `clear`) | **changed:** only chests (treasure, challenge, boss, secret rooms) make offers; a fight's clear gives none, its foes' drops are the reward | RL3b | — |
| The unspent icon and `rewards_waiting_changed` | an absent player's offer waits all run, the HUD shows it | **kept,** for chests | — | — |
| Reward rerolls (`RerollBase.REWARD`, `start_reward_rerolls` 1 a run, X in the picker) | reroll a seat's offer | **kept,** for chests, still sold by the shop; **and** one can refresh an altar's items (the owner's answer N) | RL4 | — |
| The shop's reroll sign (`SHELF_SIGN`, `shop_sign`) | rerolls the shelf, its price rising | **kept:** rerolls the altars' items | RL4 | — |
| The reward room kind (`content/room_kinds/reward.tres`, the `reward` table) | each wizard's offer as the party steps in | **removed:** out of the crypt's kind table, its kind file and table deleted; the Spellmerger takes its place | RL3b, RL6b | — |
| A room's reward type (`RewardType`, `roll_type`, `typed_rewards`) | narrows a reward room's rolls | **kept** for chest kinds that use it, and **reused** for the altars' types | RL3b, RL4 | — |
| Reward tables (`content/rewards/`) | `clear`, `reward`, `challenge`, `treasure`, `secret`, `boss`, `shelf` | **changed:** `clear` and `reward` deleted; `challenge`, `treasure`, `secret`, `boss` rebalanced toward rarer things (staffs, sigils, relics, level 2 cards); `shelf` becomes the altars; a new `start` table is not needed (the Armory) | RL3b, RL4 | — |
| The chest's look (`gameplay/feel/reward_items.gd`, `CHEST`) | 10 × 8 px rectangles, no light or sound | **changed:** a cell across, by tier, bursting open in frames, a pillar, a sound, a marker, a Y map icon | RL1 | — |
| Coins (`EnemyBase.coins`, `coin_drop_chance`, walked over, every player's stack gains one, `start_coins` 0) | a little income | **kept** as they work, with more of them (the main reward); selling a card adds to the seller's own stack | RL4 | — |
| Keys from foes (`key_drop_chance`) | dropped all or none | **kept** | — | — |
| The shop's shelf and prices (one item a spot, the first buyer, `price` × `price_scale`; cards, potions, the reward reroll) | one shelf | **changed:** altars by type; potions and the reward reroll on a general altar; selling at any altar | RL4 | — |
| The fountain | a shared pool | **kept;** placed as now (not off the way) | — | — |
| Treasure rooms and keys (up to 3, generic keys in random rooms) | behind a key door | **changed:** off the way to the boss, and behind a gate (a key door is one) | RL12, RL14 | — |
| Secret rooms, `secret_sense`, `map_reveal` | behind cracked rock, a reward table | **changed:** a chest of rarer things; markers only once found or sensed; sometimes a pocket world's portal | RL3b, RL1, RL19 | — |
| Elites (`elite_card` on its staff, about 1 fight in 4 from 3 bridges deep; the challenge room) | an elite card and look | **changed:** an elite also gets a rolled staff, fights with it (its elite card on it) and drops it | RL5b | — |
| Run stats (`RunStats.ROWS`) | `reward_choices`, `start_coins`, `price_scale`, `map_reveal`, `secret_sense`, `fountain_pool`, `start_reward_rerolls` | **kept** (`reward_choices` now for chests); **new:** `loot_cards`, `loot_lean`, `loot_luck`, `merge_price_scale` | RL3a, RL6b | — |
| The start room and the teleporter stone | a run starts at the stone | **kept;** a run starts with each seat's Armory build | RL8 | — |
| The hub's rack (11 premade staffs) | taken into a run | **changed:** for trying builds only; never reaches a run | RL8 | — |
| The hub's bag and the cheat code's every card | taken into a run with the hub inventory | **changed:** hub only; never reaches a run | RL8 | — |
| The run's loadout (`PartyLoadout` from the hub's wizards' loadouts; a rejoin's `LeftPlayers`) | the hub inventory goes into the run | **changed:** the starter build's loadout; a rejoin unchanged | RL8 | — |
| The portal home after the boss | ends the run | **kept** for the last biome; an earlier boss opens the portal onward | RL18a | — |
| The boss's reward (`boss` table, each player's) | an offer | **kept,** as the boss's chest | RL3b | — |
| One-way seals (connected-biomes decision 10) | every fight room | **kept** for fight rooms; open rooms never seal | RL16a | — |
| A template once a biome | a rule of every map | **changed:** unique first, then mirrored repeats (a rare safety net, the owner's answer K), never two neighbours alike | RL11 | — |
| 12 to 16 rooms, 4 fights on the way | the crypt's `MapRules` | **changed:** 20 to 28, 5 | RL12 | — |
| The void's dark over unvisited rooms (`unseen_dark.gd`) | a room is black until seen | **changed:** dimmed; foes, loot, chests and secret rooms still hidden | RL10 | — |
| The map's teleport (`MapTeleport`) | to a cleared room of the biome | **kept;** across biomes too | RL18b | — |
| The Y map | rooms, kinds, the seen rooms | **kept,** with new icons: chests, rare loot, gates' needs, landmarks, the Spellmerger's symbol | RL1, RL6b, RL14, RL16b | — |
| The two sigils and their weights (0.25) | almost never seen | **kept,** weights raised, a first-shop sigil, six new sigils | RL2, RL3b, RL4 | — |
| Putting sigils on and taking them off (the inventory menu) | two commands | **kept** as is | — | — |
| Potions (healing, most health) | lines of the clear and treasure tables, the shelf | **kept:** small chest lines and the general altar; no longer from a fight's clear | RL3b, RL4 | — |
| Relics (`RelicBase`, active relics with a recharge) | the kind and its use, no relics | **kept;** two build-enabling relics (grafts) and five element wards (Combat), all passive | RL7a, RL7b | P, Q |
| The reward menu (`hud/menus/reward/`) and item hints (`hud/panels/item_hints.gd`) | the picker; a hint for an item in reach | **kept:** the picker for chests; hints show the tier's colour | RL1 | — |
| The rooms' done look (`rooms_rewards_left`) | rooms with offers left | **kept,** from chests | — | — |
| Bots and rewards (`bench/bots/bot.gd` answers offers; the AI takes ground items through `ground_looked`) | bots pick from every clear's offer | **changed:** bots answer chests' offers, take drops, buy at altars and merge at the Spellmerger (the owner's answer O) | RL3a, RL9b | — |
| Tests that change | `test_rewards.gd`, `test_reward_items.gd`, `test_reward_items_look.gd`, `test_special_rooms.gd`, `test_reward_tables.gd`, `test_runs.gd`, `test_biome_generator.gd`, `test_bot.gd`, `tests/bots/playtest.gd`, `shot_reward_items.gd`, `shot_reward_cards.gd` | fights' offers, the reward room and the template rule | **replaced** in the step that changes each (a fight's clear gives no offer; the reward room gone; repeats allowed) | RL1, RL3b, RL11 | — |

## Owner decisions (2026-12-02)

1. **The reward model is a blend** of "coins and altars" and "loot in the world". Fights drop coins (the main reward) and a little loot in the world: about one card per player per fight, good, and leaning toward the party's builds. Fewer, bigger chests, only in treasure, challenge and boss rooms (pick 1 of 3, rarer things: staffs, sigils). Altars (the shop) sell by type, so players buy toward a build. (Secret rooms hold a chest too: the owner's answer 2.)
2. **Loot in the world is shared, first come:** anyone may take any drop. This changes docs/DESIGN.md ("Rewards are rolled per player", "Unpicked rewards carry over as an unspent icon", "every reward is pick 1 of 3"); the no-waiting rules stay: nobody waits for anyone's pick.
3. **An ordinary fight room's clear gives nothing extra** (no chest, no coin burst): only what its foes dropped.
4. **Duplicate cards merge into stronger versions** (level 2, level 3), but only at a **Spellmerger**, for coins. The Spellmerger is its own kind of special room, one a biome, shown on the map (as the shop and the fountain are).
5. **New staffs are rolled:** made from the run's seed (slot count, mana, regen, cooldown, wind-up within ranges, sometimes with a card or a sigil on). They come from chests and shops, and an elite drops its staff. (The shop's staff and sigil altar is one of the shops: RL5b.)
6. **Chests and notable loot are easy to see:** a chest about a cell in size in clear colours that bursts open, a pillar of light with motes, a sound, an edge marker when off-view, an icon on the Y map. Drops in the world are easy to spot too (Smooth, whole pixels; docs/STYLE.md, "Smooth").
7. **Sigils are actually found** (raised weights, a guaranteed early one), and 4 to 6 new conditions (on a kill, standing still, after a dash, full or low mana, every N seconds).
8. **Also in this milestone:** the first relics (8 to 10 passives, on run-stat changes and card tags), a run-end screen (victory or defeat, the run's stats, back to the hub), and a start-of-run pick (each player picks 1 of 3 starting staffs or a starting card). The owner's answers below reshape the relics (five, build-enabling) and the start (an Armory of starter builds in the hub).

9. **Loot feels and looks impactful, by rarity and level** (the owner's addition of 2026-12-02: "When loot drops, it should feel and look impactful. Depending on rarity and level ofc."): every drop has a rarity tier, and its look and sound scale with it, so a very rare drop is unmistakable across the room and a common one stays quiet.

10. **Bigger biomes, a direct way or a long one** (the owner, 2026-12-02: "Could we add even more rooms to a biome? So players can choose a direct route to the boss or explore a lot of rooms?"): 20 to 28 rooms a biome (the crypt is 12 to 16 today), a direct way of about 5 fights to the boss, many side branches. Exploring pays: treasure rooms, the Spellmerger, shops and richer loot lie off the main way, so the long way trades time and risk for a stronger build. Biome build time at a run's start and memory are measured before it ships.
11. **Layouts: both new ones and repeats** (the owner, 2026-12-02): new crypt fight layouts are drawn, and a layout may repeat in another mirroring once the unique ones run out, so a biome never runs short; never two neighbours alike.
12. **Unvisited rooms are seen, dimmed** (the owner, 2026-12-02): their layout drawn darker and desaturated instead of the void; foes, loot and secret rooms and their hidden ways stay hidden; a whole-pixel, Smooth reveal on first entry. Measured on `tests/benchmark/split_views.gd` before and after; it merges only if frame time holds.

13. **A more open world** (the owner's addition of 2026-12-02, folded into this milestone rather than a plan of its own: "How can we make the game more open world? Like ... where a player can come back later. The biomes feel a bit restricted. Any ideas?"). The owner chose all four parts:
    - **A. Come back with the right build:** places in a biome a player can see (the dimmed rooms, decision 12) but not reach until their build can: the secret rock one element breaks, key doors, holes (crossed by teleport and portal cards) and new gates such as water a frost card freezes to walk on. The rewarding rooms (treasure, secret chests) sit behind them; the way to the boss never needs one, and every gate's need is something the run's loot can give. The map's teleport to cleared rooms makes coming back quick.
    - **B. Open ground:** some areas are not sealed fights: wide open spaces with roaming foes and wandering elites a party may fight or avoid, and small landmarks with loot. Sealed fights stay for the rooms that matter.
    - **C. Biomes joined into one world, with a way back:** after a biome's boss the run goes on into the next biome instead of the portal home; the way back stays open, and a biome left keeps its state (cleared rooms stay cleared, loot left on the floor stays: a reason to come back with merge duplicates). A rest room between biomes (shop, Spellmerger, campfire). A second biome is M6 content, so the plan starts with the crypt in two levels, its cost in state, snapshots and memory measured.
    - **D. Pocket worlds:** a rare portal (in a secret room, or a top-tier drop) to a small, harder side area with its own loot and a quick way out.

## The owner's answers (2026-12-02)

To the open questions of this plan's first version, all on 2026-12-02:

1. **The reward room kind is dropped;** the Spellmerger takes its place in the crypt's kind table.
2. **Secret rooms hold a chest** (rarer things), so finding one always pays.
3. **The start is an Armory of starter builds in the hub:** "Staffs. With starter builds. Like melee or ranged. Balance is important." and "At the hub. The current staffs are only there for testing atm. So we could add an armory in the hub". Each player picks one hand-made, balanced starter build (a staff or staffs and their cards) before the run, from a fixed set tuned together and checked for balance. It is not rolled from the run's seed: the chosen build is part of the run's start, in the loadout the replay header already carries. The rack's premade staffs are test content.
4. **Levels:** one rule a kind now (the proposed numbers), a card's own override possible later. Level 3 is the top.
5. **Sigils:** all six new conditions.
6. **Relics are build-bending:** fewer stat bumps; relics that change how cards behave, so each shapes a build (every projectile splits once, fire leaves burning ground, multicasts also cast backwards...), each understandable from its text. Passive only for now.
7. **Selling:** any card can be sold at an altar or the shop for a few coins.
8. **Merge prices:** 15 coins for level 2 and 40 for level 3, before `price_scale`.
9. **Rarity has five tiers:** a top tier above very rare, much rarer, for the biggest moments. The look still scales with the tier.
10. **Off the way:** as proposed: treasure, the Spellmerger, the shop and the challenge room off the way; a side fight 1.5× the cards and one tier step.
11. **New crypt layouts:** 4 more (20 in all), so mirrored repeats (never neighbours) come in sooner in a biome of 20 to 28 rooms.

## The owner's second answers (2026-12-02)

To the questions A to M the first answers and the review raised (E stays open for the final approval), all on 2026-12-02:

- **A. Fabled** a bit more common: about 0.6% for a fight's card (about one run in five or six for two players exploring), the other four tiers rebalanced to fit. The name "fabled" and its look stand; only fabled shakes, very rare only flashes.
- **B. Relics cut to five,** each really build-enabling: "Let's maybe cut it down to 5. And let's make sure those are really build enabling / game bending". No number bumps; each opens a build that cannot be played without it. (Then cut further and wards added: the owner's third answer B.)
- **C. Starter builds:** the four as proposed: Brawler, Marksman, Stormcaller, Warden.
- **D. Selling:** a fifth of the altar price, at least 1 coin.
- **F. More gates, and puzzle gates:** more build gates, and "puzzle gates should also be a thing": puzzles any build can solve, with co-op in mind and never a wait for another player; deterministic, state, snapshotted. Every treasure room and secret chest stays behind a gate, and never a gate on the way to the boss. (The list as written: the owner's third answer F.)
- **G. Open rooms:** 3 to 5 a biome, and the direct way crosses one.
- **H. Lightning arcs along water now,** in the water step.
- **I. Run length:** kept: the direct way about 30 minutes, full exploring longer by the player's choice.
- **K. Layouts:** enough unique layouts; rare repeats are fine, the repeat rule only a safety net so a biome never runs short.
- **L. The direct way and the economy:** the rest room carries it: all spending stays off the direct way; rushing trades build for speed.
- **M. The boss gate in a joined world:** it brings every standing wizard from anywhere (another biome, the rest room, a pocket), and the last boss's portal home ends the run, as now.
- **J. Pocket worlds:** as proposed: a portal in about one secret room in four, a fabled rift shard, two scaling steps harder.

## The owner's third answers (2026-12-02)

To B, F, N and O, all on 2026-12-02 (E stays open for the final approval):

- **B. Relics:** Splitting Seed and Echoing Bell are kept ("very powerful"); Looking Glass, Thirsty Root and Sympathy Knot are dropped. **Element immunity relics** are added: "I think the game also needs some relics that make the player immune to elements. Say fire immunity (so the player can put "return, firebolt" in a wand without damaging themselves. So if a player wants builds that would otherwise hurt them, they need to look for relics + a matching modifier". It rests on DESIGN.md's "Everything hurts everything": a spell hurts its caster too, so a self-hitting build (return, orbit, a nova round you, a blast at your feet) becomes something built toward: a ward relic and a matching modifier. (The final list and tiers, and what a ward covers, are open questions P and Q.)
- **F. Gates:** the list as written.
- **N. Rerolls:** kept, and a reward reroll can also refresh an altar's items.
- **O. Bots:** now: bots also buy at altars and merge at the Spellmerger in this milestone, so they keep up with the players' builds (a step of its own, RL9b).

## What the players see

A fight's foes fall and leave coins (taken by walking, shared as now) and, across the fight, about one card for each player, lying where a foe fell, each with a glint and a short pillar of its kind's colour so it is seen across the room. The cards lean toward what the party already holds: a fire build sees more fire, more of the modifiers its carriers want, more copies of its own cards. Anyone may take any of them; a card one player leaves is there for the next. The room's clear itself gives nothing.

Treasure, challenge, boss and secret rooms hold a chest for each player, a cell across, in clear colours, under a pillar of light with motes rising, with a sound as it appears; off-view an edge marker points at it, and the Y map shows its icon in its room. Opened, it bursts open (frames between, whole pixels) and offers its player 1 of 3 rarer things: a rolled staff, a sigil, a relic, a card of a higher level.

Coins buy toward a build: the shop's altars each sell one type (carriers, modifiers and triggers, an element, staffs and sigils), so a player who wants frost goes to the frost altar. Once a biome there is a Spellmerger, where two copies of a card and some coins make it level 2, two level 2s make level 3. Any card can be sold at an altar for a few coins. A run starts with a starter build each player picked at the hub's Armory (melee, ranged, area...), and ends on a screen of the run's stats, back in the hub.

## The model

### Who owns what

| Part | Area | Why there |
| --- | --- | --- |
| Foes' drops (coins as now, cards, an elite's staff), the build lean, chests' offers, altars and selling, the Spellmerger's merge | gameplay/rewards | it already rolls every reward and owns coins, shelves and offers |
| The Armory: which starter build each seat has picked, and the run's start taking it along | gameplay/flow (the hub's rules) | Flow owns the hub and says what a run's start takes along (`Frames.set_party_source`) |
| Starter builds | content/starter_builds | content, a folder each |
| Lying loot, first-come takes | gameplay/items | it already owns the ground and picking up; a drop is one more `GroundItem` |
| A rolled staff's numbers (`StaffRoll`, `StaffNumbers` on `ItemStack`) | core/items | a stack is core's; everything that reads a staff's numbers reads them there |
| A card's level (on its stack and in a staff's slots), what a level does | core/items, core/spells (the compiler) | compiling is core's and pure |
| Relics' card changes | core/spells (the compiler), core/base (`RelicBase`) | the compiler applies them, handed the holder's relics as it is handed health |
| New sigil conditions | gameplay/actor (`Caster.sigil_holds`), core/base (`SigilBase.WHENS`) | where the two conditions are today |
| The Spellmerger room kind, its place on the map | content/room_kinds, content/runs, gameplay/run (the generator's kind table only) | a new kind is a new file and a line in the run's kind table |
| The run's tally and its end | gameplay/run (`RunTally`), gameplay/flow (when it ends) | Run owns the run's lifecycle; Flow already knows when everyone is down or through the portal |
| Looks, sounds, edge markers, the Y map's icons, the end screen | gameplay/feel, hud | drawn only |

Areas talk through `core/` events only (below, "Events"); no area calls another.

### Drops: coins and a card for each player

- **Coins stay as they are** (CB10: a foe's carried coins land round it by `coin_drop_chance`, walked over, every player's stack gains one), with more of them: foes' `coins` raised so coins are the main reward (RL4 sets the numbers with the altars' prices).
- **A fight's card budget:** as a fight room's fight begins (Flow's room life seals it one way and wakes its foes; Flow sends a new `room_fight_begun(room, seats)` at that moment, every fight room having one), Rewards keeps the room's card budget: `cards_due = present wizards × loot_cards` (`RunStats` row `loot_cards`, base 1.0, rounded), the wizards standing or down in the room at that tick, **frozen then**: a seat that joins or leaves later changes nothing; and `foes_left`, the room's enemies as filled (`run_room_filled`'s count; an add never counts and never drops). Both are state.
- **Each foe's death rolls once** (purpose `loot_drop`, keyed by room, counted by `_loot_rolls`): it drops `floor(cards_due / foes_left)` cards, and one more with chance `frac(cards_due / foes_left)`; then `foes_left` falls by one and `cards_due` by what it dropped. Drawing without replacement, so the fight gives **exactly** `cards_due` cards whatever its size (a 2-foe room with 4 players: two cards a foe), and the last foes are sure to drop what is left. Every way a foe leaves counts as a death here (killed, fallen into a hole: both are `enemy_died`); a foe that never dies (the room begun anew, the run ended) takes its share with it. A refill (`refill_at`) counts in `foes_left` from the start, since the room's enemies are known as it is filled. The budget is the foe's **home room's** (the room it was filled into, kept on the foe as state), so a foe that dies elsewhere (a roaming one, decision 13B) still draws on its own room's budget.
- **Which card** (purpose `loot_card`, keyed by room, counted), after its tier (below, "Rarity tiers"): from that tier's cards of `RewardCards` by weight, `weight = base × (1 + loot_lean × fit)`, where `fit` (0 to 1) is how well the card fits the party now: the share of the party's held cards (every present wizard's staffs and bag, read from their inventories at the drop) that share its element, plus a part for a carrier's wanted modifiers (its kind's), plus a part for a copy of a card held (toward a merge). `loot_lean` is a `RunStats` row (base 2.0), so a relic can sharpen it. "Good": a floor on complexity as the run deepens (`room_levels`), never the dull cards only. A pure function, `LootLean.weigh(cards, held, depth, lean)` in core/base, beside `RewardCards`; it reads no node.
- **Where it lies:** at the foe's death place, through a new event `loot_drop_requested(stack, place, room)` that Items lays as it lays a dropped item (`DROP_STEPS`, the first free way). The same on every machine.
- **Shared, first come** (decision 2): a lying card is any seat's to take with A (Items' `item_take_requested`, the first seat in a tick wins a tie, as now: seats in order, so a true tie in one tick goes to the lower seat, a rare case since takes are a press each). Each card is tinted faintly toward the seat it fits best (Feel, a look only; no one is reserved anything). Nobody is offered anything, so nobody waits for anybody's pick; a player who wants none of it walks on. A card nobody takes lies on (with biomes joined, decision 13C, a biome left keeps its ground: Items' ground becomes a list a biome, kept in the biome's rest data; a run's start still clears it all). At most `LOOT_LYING_MOST` (64) drops lie in a biome, the cap a biome; past it the oldest untaken card is gone (a fade in frames, Feel), so the ground's state stays small.
- **The boss** drops no cards (its chest is the reward); an elite drops its staff (below) and counts as a foe for the card budget.
- **Code:** the drop budget and the lean live in a new script of the area, `gameplay/rewards/loot.gd`, called from `rewards.gd`'s handlers (as `reward_roll.gd` is); altars and selling, and the merger each get their own script too (`altars.gd`, `merger.gd`), so `rewards.gd` stays the area's entry and its events, and the steps below touch different files.

### Rarity tiers (decision 9, the owner's answer 9)

- **Five tiers:** common, uncommon, rare, very rare and, far rarer, **fabled** (`LootTier.TIERS`, core/items; the name and look by the owner's second answer A). Every item that can drop or lie in a chest has one; coins, keys and potions are common and stay quiet.
- **An item's tier is a pure function of the item,** `LootTier.of(stack) -> int` (core/items), the one place it is worked out:
  - **a card:** its rarity (a new optional `SpellComponent.rarity`; unset, from its complexity: 0–1 common, 2 uncommon, 3 rare, 4 and up very rare; fabled only by its own `rarity`), one tier up for each merge level above 1, at most fabled;
  - **a rolled staff:** from its roll's value against its tier's budget (`StaffRoll.value`: the bottom half common, then uncommon, rare, the top twentieth very rare, the top two hundredth fabled), one tier up with a sigil on it;
  - **a sigil:** its own `SigilBase.tier` (uncommon or rare); **a relic:** its own `RelicBase.tier` (rare, very rare or fabled);
  - a premade staff (an elite's, the rack's): from its numbers as a rolled one's.
- **The tier is rolled with the drop:** a fight's card first rolls its tier (purpose `loot_tier`, keyed by room, counted), by the table's tier weights (`LootRules.tier_weights`, a `RunStats` row `loot_luck` shifting them, so a relic may), then its card among that tier's by the lean (`loot_card`); a tier with no card of it falls to the next lower. A chest line and an altar spot do the same under their own purposes' keys. **Weights for a fight's card** (the owner's second answer A: fabled about 0.6%): common 67, uncommon 23, rare 7, very rare 2.4, fabled 0.6. A party of two gets about 10 cards on the direct way and about 30 exploring a whole biome: at 30 cards about three runs in five see a very rare card or better and about one in six a fabled one; on the direct way about one in four and one in seventeen. Chests roll one tier richer, and deeper rooms and side fights shift a few points up.
- **The cards must fill the tiers:** by complexity alone the very rare tier holds one card and the fabled none (33 cards at complexity 1, 42 at 2, 10 at 3, 1 at 4). So RL1 sets `rarity` by hand on a few: proposed very rare `triple`, `burst`, `plus_three`, `overcharge`, `echo`, `mirror`; fabled `possess`, `penta`, `portal` (proposed; tuned in RL1). A fight drops level 1 cards only; a merged card steps up a tier (a merged common shows as uncommon), as do chests' level 2 lines.
- **Told, never re-worked by the view:** Items' view of a lying item (`view_of`, in `ground_item_changed`) and Rewards' offers carry its `tier` as a plain int, so Feel and the HUD draw what the simulation decided.
- **How it lands, by tier** (Feel and the HUD, view only, whole pixels, Smooth: every change in at least 3 frames, no blur or fades; within the motes' and particles' limits, the top tiers' bursts the largest ones allowed):

| | Common | Uncommon | Rare | Very rare | Fabled |
| --- | --- | --- | --- | --- | --- |
| Colour and outline | its own colours, no outline | a 1 px outline in the tier's colour | a 1 px outline and a 1 px glow ring | a 2 px outline, its ring stepping in and out by whole pixels | a 2 px outline cycling through the palette's spell hues a whole step at a time, its ring stepping |
| Its drop | a short hop | a hop and one bounce | an arc and two bounces | a high arc, a hang at its top, two bounces | a rise from the foe, a hang, a slow fall and a ground ring |
| Pillar of light | none | 1 cell tall, a few seconds | 3 cells, until taken | 6 cells, until taken, motes rising up it | to the top of the view, until taken, motes spiralling up it |
| Burst as it lands | none | a few motes | a ring of motes | a ring of motes and a burst of its colour | the largest burst the limits allow, and the room's light tinted toward its colour for a moment |
| Sound | a soft tick | a light chime | its own rising sting | its own big sting, heard from any view on this machine | its own fanfare-like sting, the music ducked under it |
| Name label | none | in the tier's colour, near it | in the tier's colour | in the tier's colour, larger | in its cycling colour, larger, with the tier's name |
| Edge marker off-view | no | no | yes | yes, pulsing by whole pixels | yes, pulsing, on every view of this machine |
| Y map icon | no | no | yes | yes | yes |
| Flash or shake | no | no | no | a short flash for the view that shows it | a short flash and a small shake for the view that shows it (the screen-shake setting holds) |

  Only the fabled tier shakes; very rare flashes only (the owner's second answer A). A flash is a stepped brightening and back over at least 3 frames, never a full-screen white; a **flash setting** beside the screen-shake one turns flashes off (photosensitivity), a view setting only. The tier colours come from the palette (docs/STYLE.md), never a player's colour. A chest's look takes the tier of its best choice, so a chest holding a fabled thing bursts open as one. Each tier's sound is a recipe in tools/ baked to `.ogg`, listed in `audio/manifest.json`.

### Chests: fewer, bigger, 1 of 3

- **Only in treasure, challenge, boss and secret rooms** (decision 1; secret rooms by the owner's answer 2, so finding one always pays): those kinds keep their `rewards` table, the secret table rebalanced toward rarer things as the others; `fight` loses its table (decision 3), and the `reward` kind leaves the crypt's kind table, the Spellmerger in its place (the owner's answer 1). `content/rewards/clear.tres` and `reward.tres` go.
- **A chest is the existing `RewardOffer`, one for each player** (rolled per player under `reward`, keyed by seat and counted, as now): a chest is a player's own pick of 1 of 3, so nobody waits for anyone else's choice and nobody takes another's chest. This keeps no-waiting rules 3 and 4 for chests (below, "Changes to DESIGN.md").
- **Rarer things:** the chest tables are rebalanced toward what a fight never drops: a rolled staff (`kind = staff`, a line naming a roll tier, RL5), a sigil (weight raised to a third of the table), a relic (RL7), a level 2 card (RL6), a card from the lean with a higher complexity floor. Coins and potions stay as small lines.
- **A guaranteed early sigil** (decision 7): a chest may come late (a treasure room is in about 9 biomes in 10, and the first chest a seat meets may be the boss's), so the guarantee is the **first altar room's**: every shop's staff and sigil altar has at least one sigil, and the first shop of a run has one for each player (its spots rolled from the sigil lines only), at no more than a card's price. Besides, Rewards keeps a per-seat flag `sigil_given` (state, kept on a rejoin): the first chest offer of a seat that has taken no sigil rolls one choice from the sigil lines only (purpose `reward`, the same key and count).

### Altars: buying toward a build

- **The shop's shelf becomes altars by type** (decision 1): the shop's spots are grouped into altars, each with a type, a `RewardType` row (`CARD_KIND`, `ELEMENT` or `ITEM`, as the reward room's types are today): for example a carrier altar, a modifier and trigger altar, one element's altar, and a staff and sigil altar. Each altar's items are rolled from its type's narrowest level (purpose `shop`, keyed by room, as now), with the build lean for cards, so the party finds what it builds toward.
- **Which altars a shop has** is data: a new `ShelfAltar` list on the shop's table (`content/rewards/shelf.tres`: each altar's type, how many spots, which may roll its element at random), rolled once as the shop opens; the element altar's element leans toward the party's.
- Buying is as now (`shelf_buy_requested`, the first seat in a tick, own coins, `price_scale`); the reroll sign stays. Prices: RL4 prices cards by complexity and its staff and sigil altar sells sigils only; RL5b adds staffs (priced by `StaffRoll.value`), RL6a levels and RL7b relics, each with its own prices.
- **A reward reroll refreshes an altar** (the owner's answer N): a command `altar_reroll_requested(player, altar)` (in `InputFrame.COMMAND_NAMES`) spends one `RerollBase.REWARD` from the seat's currency bag and rolls that altar's items anew (purpose `shop`, the same key, counted on), the first seat in a tick; the reroll sign (coins) stays beside it for the whole shop.
- **Selling** (the owner's answer 7): any card can be sold at an altar for a few coins: a command `card_sell_requested(player, card, level)` (listed in `InputFrame.COMMAND_NAMES`; asked from the shelf's hint panel at an altar, `level` 1 until RL6a), the seat's driven standing body within an altar's reach (`SHELF_REACH`) and holding the card (bag or own staff), gets `sell_price` coins into its own stack and loses the copy (`card_sold`, else `card_sell_refused` with the reason). `sell_price` is a fifth of what that card would cost at an altar, at least 1 (the owner's second answer D), so selling never pays for a reroll by itself. A sold card is gone, never put on the shelf.
- The altars' looks (a plinth each with its type's symbol in its colour) are Feel's.

### Rolled staffs

- **The numbers travel with the stack** (core/items): `ItemStack.rolled`, a `StaffNumbers` (slots, max mana, mana regen, cooldown, wind-up, cast delay `first_wait`, spread), null for a premade or content staff. Every reader of a staff's numbers goes through `ItemStack.numbers()` (the rolled ones, else the `StaffBase`'s), so the Caster, the builder, the HUD and the AI see a rolled staff as any. The `StaffBase` stays the look (head, face, cues), picked by the roll.
- **The roll** is a pure function, `StaffRoll.roll(rules, dice) -> ItemStack` in core/items, from a tier's rules (`content/staff_rolls/<tier>.tres`, a `StaffRollRules`: each number's range, a **budget** that trades them off so no staff is best at everything, e.g. more slots buy a longer cooldown, the chance of a card or a sigil on it, the heads it may take, the words for its name). Its dice are the caller's, a purpose a source so no source's roll shifts another's: `staff_roll_chest` (keyed by seat), `staff_roll_shop` (by room), `staff_roll_elite` (by room, counted by the elites filled), each counted.
- **Named from its roll:** "Quick Oak Staff", "Heavy Ember Staff", from the rules' words by its strongest numbers, so a player reads what it is for.
- **Sources** (decision 5): a chest line (`kind = staff`, `id` a tier), an altar (the staff and sigil altar), and **an elite drops its staff**: an elite's staff is rolled as the room is filled (Run, `staff_roll_elite`, sent in `run_room_filled` as plain numbers with its elites, so the elite fights with what it will drop), and on its death its staff as it held it (its cards, its sigils) drops from its own `Inventory` by the path coins and keys already take (`Inventory.carried_kept`, `item_drop_requested`, laid by Items), shared as any drop. `loot_drop_requested` is only for what no body holds (a fight's cards). A boss's staffs never drop.
- **Determinism and snapshots:** `StaffNumbers` is plain state (floats and ints made by the roll, never changed after), walked and snapshotted with its stack; the roll reads nothing but its rules and dice.

### Card levels and the Spellmerger

- **A level is the stack's:** a card stack gets `level` (1 to 3), and a staff's slots `levels` beside `cards` (by slot, 1 for an old save's or a premade's). Two stacks of one card at different levels never join: the inventory's counts and stacking key on (id, level), and the spell compile cache and every hash of a staff's cards include `levels`, so a level 2 bolt never reads as a level 1. `ItemStack.copy`, the builder's tiles and the loadouts read it; a loadout or recording with no levels reads as level 1.
- **What a level does** (core/spells, the compiler, pure): a card at level 2 or 3 is compiled with its numbers scaled by its kind's row (`CardLevels.ROWS`: a carrier's damage ×1.3 and ×1.6, a modifier's `behaviour_strength` ×1.25 and ×1.5, an element's status strength and length, a trigger's and a multicast's mana cost ×0.85 and ×0.7), A level never changes what a card does, only how much. One rule a kind now; a card's own override (`levels` on the card) may come later (the owner's answer 4). **Level 3 is the top.**
- **The Spellmerger** (decision 4): a new room kind, `content/room_kinds/spellmerger.tres`, fill `merger` (one more of `RoomKind.FILLS`: `core/base/room_kind.gd`, its README's table; the room opens with `special_room_opened` as a shop does, so Rewards knows where the stone is), no foes, its symbol on the bridge mouths and the Y map, in the crypt's kind table at exactly one a biome, at a middle depth (`KindRule`). Its room has an anvil-like stone at its middle (a prop's look, Feel's).
- **Merging is a command,** `card_merge_requested(player, card, level)` (listed in `InputFrame.COMMAND_NAMES`): the seat's driven standing body in the merger's reach (`MERGER_REACH`) with two copies of `card` at `level` among their own bag and staffs (never another seat's) and `merge_price(level) × price_scale` coins (15 for level 2, 40 for level 3: the owner's answer 8) gets one copy at `level + 1` (where the higher-placed copy was: a staff's slot keeps its place), else `card_merge_refused` with the reason. No chance: merging is the same every time.
- **The look:** a merge plays in at least 3 stepped frames (the two copies drawn into one at the stone), Feel's.
- **Nobody waits:** each player merges from their own menu at the stone (a menu never pauses: no-waiting rule 2); four may merge at once.

### Sigils found, and new conditions

- **Found:** the chest tables' sigil lines raised (above), the first chest's guaranteed sigil, and the staff and sigil altar.
- **New conditions** (decision 7; each a name in `SigilBase.WHENS` and a line in `Caster.sigil_holds`, a new folder in `content/sigils/` with its icons):

| Sigil | Its staff casts by itself while | State it needs (Caster, hashed and snapshotted) |
| --- | --- | --- |
| `cast_on_kill` | for `amount` seconds (0.5) after its holder's kill | the tick of the holder's last kill, from `enemy_died`'s `killer` (heard by the actor kit) |
| `cast_when_still` | its holder has not moved for `amount` seconds (0.4) | ticks still, from the body's own move in its step |
| `cast_after_dash` | for `amount` seconds (0.3) after its holder's move carrier ends | the tick its last move ended (`caster_move_finished`) |
| `cast_when_full` | that staff's pool is full | none (its mana) |
| `cast_when_drained` | that staff's pool is below `amount` of its most (0.25) | none |
| `cast_every_beat` | once each `amount` seconds (3), the count its own | ticks since its last auto cast, by staff |

  Each condition reads the simulation only (ticks, mana, the body's place), never real time. All six are built (the owner's answer 5).

### Relics (the owner's answers 6 and B: build-enabling relics and element wards)

- **What a relic does is mostly to cards,** so each one shapes a build; stat bumps are few. Passive only for now (no `active_use` on these). Data on `RelicBase` (`content/relics/<id>/`, the README's example arrives with the first):
  - **`grafts`** (new, `CardGraft`): cards the relic adds to every cast that matches, as if they stood in the staff, free of mana: which carriers (by trait, `CarrierTraits`, e.g. a projectile; by kind or element), which card is added and where (a modifier on that carrier, or a trigger and a payload after it). A graft is compiled by the ordinary rules, so it does what the card does on that carrier and is wasted where the card is (docs/CARRIERS.md); the builder shows each grafted card on its carrier's row with the relic's small icon, so a player sees what changed.
  - **`card_changes`** (new, `CardChange`): numbers changed on matching cards (by kind, element or id; which number; how), after a card's own numbers and level.
  - `stat_changes` (as now, `RunStats` rows), kept for the few relics that bend the run rather than the spells.
- **The compiler applies the build-enabling ones** (core/spells, pure): the holder's grafts and changes are handed to Spells by the Caster as it hands health (`Spells.sense_relics(actor, relics)`), a state member of Spells (a per-actor list, walked and hashed), set again from the inventory in the Caster's `rebuild_derived` and on every change of its relics bag. So compiling stays pure and the same on every machine, and `test_card_rules.gd` plays every graft on every carrier as it plays every card.
- **The relics** (the owner's second and third answers B; the final list is open question Q): two build-enabling relics and a ward for each element that hurts. Each understandable from its text; original names.

| Relic | Text | How | The build it opens | Tier (proposed) |
| --- | --- | --- | --- | --- |
| Splitting Seed | Your projectiles split in two once, as they end. | graft: on projectiles, `on expire` and a smaller copy of the carrier, split | one slow, heavy shot becomes a cluster: single-carrier staffs turn into area builds | very rare |
| Echoing Bell | Every payload is cast a second time, a moment later. | graft: `echo` on every payload's carrier | trigger chains doubled at every link: deep `on hit` / `on expire` staffs become the strongest | very rare |
| Ember Ward | Fire never hurts you. | ward: fire | `return` · fire bolt, a fire nova round you, fire blasts at your feet, walking in your own burning oil | rare |
| Rime Ward | Frost never hurts or slows you. | ward: frost | frost orbits and novas that chill everything round you but you | rare |
| Spark Ward | Lightning never hurts you. | ward: lightning | lightning that arcs back through you, chains off your own body, and lightning along water you stand by (RL15) | rare |
| Gale Ward | Storm never hurts or shoves you. | ward: storm | storm blasts at your feet that throw foes and never you; gusts against walls you stand near | rare |
| Hollow Ward | Void never hurts or pulls you. | ward: void | void pulls and hexes centred on you: a body that drags foes in and is never hexed itself | rare |

  Mend heals and so needs no ward; water and oil do little harm of their own (oil burns as fire, so Ember Ward covers burning oil), so they get none (open question Q). Spell damage with no element is never warded: a ward is for building toward one element.
- **A ward** (`RelicBase.ward`, an element id): its holder takes no damage and no status from that element (open question P: from any source, proposed, or only its own and its teammates' spells). **Combat applies it** (gameplay/combat): each actor's wards are a small state member of Combat (a bit an element, set from the holder's relics bag as it changes, as the Caster hands Spells its relic changes; walked, hashed, snapshotted, set again in `rebuild_derived`), read where a hit's damage and status are applied: a hit of a warded element on its holder does nothing to it (no damage, no status, no knockback from storm), and still does its full work to everything else it touches. The same on every machine, no new dice.
- **The HUD and the builder:** the corner panel shows each ward held as a small icon in its element's colour; the builder marks a staff whose cast can hit its own caster (`CastSense.blast_on_caster`, and `return`, `orbit`, a nova on the caster) with the element's small warning sign, struck through when a ward covers it, so a player sees what they are building toward.
- **The lean favours the matching ward:** when a seat's staffs hold a cast that can hit its caster with an element (the same test), a chest's relic line and the relic altar weigh that element's ward higher for that seat (`LootLean`, a `ward_lean` factor), so a player building a self-hitting fire staff finds Ember Ward sooner.
- **Where a stat is read mid-run:** a relic picked up mid-run changes its holder's spells and stats at once; Rewards re-tells the stats (`run_stats_told`, as now on a change of relics), and Spells recompiles the holder's staffs as for a change of cards.
- A relic is found in chests and the staff and sigil altar, never dropped by a foe. Their chest and altar lines come with RL7b.

### The start: the Armory (the owner's answer 3)

- **An Armory in the hub** (the Landing, docs/milestones/hub-rework.md): a row of stands, one for each **starter build**, each showing its staffs and a word for its play (melee, ranged, area...). A player walks to a stand and presses A to take that build for the next run (`starter_pick_requested(player, build)`, a command in `InputFrame.COMMAND_NAMES`; `starter_picked` told to the HUD and Feel). Each player picks their own; a player may change their pick any time in the hub; nobody waits for anybody's pick: a seat that has not picked when the teleporter is used takes the default build (the set's first).
- **A starter build** is content, one folder each, `content/starter_builds/<id>/` with its own test: a `StarterBuild` (its name, its play word, its description, its staffs as `StaffItem`s with their cards and hands, its bag's cards; `problems()`). A fixed set tuned together: **Brawler** (melee: a slow two-slot staff with swing and slam, and a dash staff with shield), **Marksman** (ranged: a long staff with bolt, faster and pierce, and dash), **Stormcaller** (area: a staff with lightning nova and chain, and a rune staff), **Warden** (summons and control: familiar and decoy, a frost wall staff, and dash) (the owner's second answer C).
- **Balance is checked** (the owner: "Balance is important"): `tests/content/test_starter_balance.gd` plays each build with the bots' AI in the enemy arena against one fixed set of waves at 1 and at 4 players, measuring clear time, damage taken and damage per second on a training dummy, and fails when any build's numbers are more than 15% off the set's median. The numbers are written into the step's PR, and the test runs in the daily suite. A build whose strength is not its damage (Warden: summons and control) is measured on clear time and damage taken only, its damage per second not held to the median. The test is about eight bot runs (a minute or two) and runs in the daily suite, not on a PR.
- **It is the run's start, not a roll:** Flow keeps each seat's pick in the hub (state, hashed and snapshotted), and the party source it already gives the frames service (`Frames.set_party_source`, a `PartyLoadout` of a `PlayerLoadout` for each seat) becomes each seat's starter build's loadout instead of the wizard's hub inventory. So a run's start, its replay and a machine joining mid-run all carry it as loadouts are carried today; nothing is rolled from the run's seed. **The pick outlives a run:** every run ends with a restart to the hub (gameplay/flow/README.md), so the pick is kept where the hub's own loadout is kept across that restart (the frames service's hub party, a byte for the build in the seat's hub loadout), and after a death the same pick stands: the teleporter can be used at once (under 3 seconds from death to a new run, tested in RL8). A seat that joins mid-run starts with the default build; one that joins in the hub has none until it picks, and takes the default if the teleporter is used first.
- **The rack's premade staffs stay in the hub for trying builds** (the hub is where builds are tried, DESIGN.md), and so do the hub's bag and the cheat code's cards, but none of them is taken into a run: a run starts with the starter build only. The rack's staffs stay test and showcase content (and `test_content_determinism.gd`'s).
- Each starter build includes Play's dash, so a player always has a move.

### The run's end

- **A tally** (gameplay/run, `RunTally`, state, hashed and snapshotted): for each seat, foes downed, damage dealt and taken, coins gathered and spent, cards picked up, merges, rooms cleared, times downed; and for the run its seed, biome, time in ticks and outcome. Counted from events the run already hears (`enemy_died`, `item_picked_up`, `room_cleared`, `player_downed`, `damage_dealt`, `actor_hurt`): fixed-size counters by seat, added to, never allocated per hit. "The best of the party's" is worked out once, at the end.
- **The end:** Flow sends a new `run_outcome_reached(victory: bool)` as the portal home is taken or the last wizard is down; Run, the sender the existing `run_ended(victory)` already names ("later" in gameplay/run/README.md; the AI's entities already clear on it, gameplay/ai/entities.gd, so RL9 checks that timing), sends `run_ended` and then `run_summary_told(rows)` with plain values, **before** the restart to the hub clears the run's state. The HUD keeps the rows (view only) and, back in the hub, shows each player a panel over their own view (victory or defeat, the run's stats, the best of the party's), closed by that player's A, or by anyone stepping on the teleporter. A machine that joins in the hub afterwards has no panel. A panel stops nothing (the hub plays on), so death to a new run stays under 3 seconds (tested in RL9 with a panel up).

### Bigger biomes (decision 10)

- **The crypt's numbers** (`content/runs/crypt.tres`, `MapRules`): `rooms_min` 20, `rooms_max` 28 (from 12 and 16), `fights_on_way` 5 (from 4), more branching in its map style. The boss gate already waits only for wizards in sealed fights (connected-biomes decision 25), so the direct way's rule does not change: a party may go for the boss after five fights while every side room stays unvisited.
- **Off the way:** a new `KindRule.off_way` (generator engine work, `gameplay/run/biome_generator.gd`): a kind with it is placed only in rooms off the way to the boss, at least `off_way_least` bridges from it (1 by default). The crypt sets it on treasure, the Spellmerger, the shop and the challenge room. Fights off the way are richer: a map number, `MapRules.off_way_loot` (1.5), multiplies a side fight's card budget and shifts its tier weights a step (`run_room_filled` carries the room's loot scale as a plain number; Rewards reads it for the budget).
- **More rooms, same rules:** depth, scaling, elites (from 3 bridges deep), the treasure keys and secret ways all work from the map as made; `rule_problems` checks the off-way rule over many seeds.
- **Measured before it ships:** biome build time at a run's start (`BiomeGenerator.generate` and the world's laying, with `ATTEMPTS` retries) and memory (the rooms' layers, cover and mist state) at 12–16 and at 20–28 rooms, on desktop and the web build, numbers in the PR; a run's start must stay within the death-to-new-run budget (under 3 s, DESIGN.md "Short loops"). Snapshot size is measured too, since every room's state is in it.

### Layouts that repeat (decision 11)

- **The rule changes** from "a template once per biome" (gameplay/run/README.md, "Rules every map keeps") to "**unique first, then mirrored repeats, never two neighbours alike**": the generator places every template it can once; when the room count wants more, it reuses a template in a mirroring that template has not yet had in this biome (`BiomeMap` already keeps each room's mirroring), and never in a room joined by a bridge, a seam or a rune to a room of the same template. A template with every mirroring used is out. `rule_problems` names a repeat placed while a unique template was free, a repeat in a mirroring already used, and two neighbours alike.
- **New crypt fight layouts** (16 arenas today): **4 more, 20 in all** (the owner's answer 11), drawn as rooms are (content/rooms/crypt, the room editor's stand-ins, docs/STYLE.md), one or a few a PR, as the crypt rework drew them. A biome of 20 to 28 rooms has about 12 to 19 fight rooms, so the 20 fight layouts seldom repeat; mirrored repeats (never neighbours) are a safety net so a biome never runs short (the owner's answer K).

### Unvisited rooms seen, dimmed (decision 12)

- **Feel only, view only:** the void's dark over an unvisited room (`gameplay/feel/unseen_dark.gd`, `unseen_rooms.gd`) becomes a dim: the room's floor, walls and props drawn darker and desaturated, in whole pixels, by the palette's dark ramp (docs/STYLE.md), no blur. What stays hidden is unchanged: foes and standing bodies (`unseen_standing.gd`), lying loot and chests, and secret rooms and their hidden ways (`unseen_mask.gd` keeps masking them as the void). The map reveal (CB9) is untouched: what the party has seen is still the simulation's.
- **The reveal on first entry** is Smooth: the dim lifts in at least 3 stepped frames from the doorway, by whole pixels, as the dark's dither does today.
- **Why it was hidden:** the owner hid unvisited rooms on 2026-11-21 for performance, before out-of-view culling existed (per-room batches and per-view culling, connected-biomes, the owner's decision of 2026-11-20). So the step measures `tests/benchmark/split_views.gd` (under the shared bench lock) before and after, in 1 to 4 views, and merges only if frame time holds.

### A more open world (decision 13)

#### A. Come back with the right build: gates

- **A gate** is what stands between a way and a room until it is passed. Two families (the owner's second and third answers F):
  - **Build gates,** passed by what a build holds. The existing ones become gates by rule: a **secret rock** (`RoomKind.DOOR_SECRET`, broken by one element), a **key door** (`door = key`), a **hole** across a bridge or a room's mouth (crossed by a move card that passes holes: teleport, portal; walked round otherwise). New ones: **still water** a frost card freezes (below, RL15); **thorn vines** fire burns away (they stay burnt); a **heavy block** a pushing card moves (any hit with knockback: blast, recoil, pull, slam), sliding a cell a push along the room grid; a **dark way** a light reveals (a fire or lightning shot passing through lights its lamps, which stay lit), dark meaning the way is shown only lit, never a wall.
  - **Puzzle gates** (RL15b), solvable by **any** build and by one player alone, so nobody ever waits for another; others may help. **Rune order:** runes on the floor stepped on in the order a clue on the wall shows (the order rolled with the room, purpose `puzzle`, keyed by room). **Braziers:** every brazier in the room lit (any shot lights one) within `BRAZIER_SECONDS` of the first, each burning down in stepped frames. **Pressure plates:** each held down by a weight: a body, a decoy, a familiar or a stone that lies in the room for it (pushed by walking into it), so one player alone can always hold them all. A puzzle's state (runes stepped, braziers' timers, plates held, the stones' cells) is room state on the tick, hashed, snapshotted and kept in a biome's rest data; a wrong step resets it in stepped frames, never a punishment.
- **Placed by the generator** (`MapRules.gates`, a `GateRule` list: which gate, how often, on which kinds), only on side ways: a gate is never on a room's way to the boss (`rule_problems` checks every gate against the way, over many seeds). Behind gates sit the rewarding kinds: every treasure room and every secret room's chest (a secret room is behind its rock already), sometimes a Spellmerger's way (the owner's second answer F); a fight never stands behind one alone. A biome mixes build and puzzle gates (`GateRule` weights), so a run whose build passes few gates still opens some by puzzles.
- **A build gate's need is in the run's loot** (a puzzle gate needs none): each gate names its need (an element, a card, a card trait such as "crosses holes"); the generator only places a gate whose need is in the biome's drop and altar pools (`RewardCards` and the tables, at least `gate_need_least` cards that meet it), so a run can always find the answer. The need is shown on the gate (its symbol, the element's colour) and on the Y map, dimmed until a seat holds a card that meets it (Feel and the HUD read the seat's inventory, as the builder does).
- **Coming back is quick:** the map's teleport (`MapTeleport`: to any cleared room, alone, out of a fight) already exists; a gate passed once is marked passed (its state in the room, hashed and snapshotted: its need mark on the Y map goes, and a rock or key door stays open for the others).
- **Seen before reached:** the dimmed rooms (decision 12) show what lies behind a gate (a treasure room's shape and symbol), never its foes or loot; a secret room stays hidden until found, as now.

#### Still water (RL15)

- **A new cell kind, water,** on the room grid (as holes are a kind of cell, docs/milestones/hub-rework.md): not walked on, not fallen into (a body stops at its edge, as at a wall's foot); shots fly over it.
- **Frost freezes it:** a frost hit (a status `frost` applied to the cell, as fire burns cover) turns the water cells within its reach to ice for `ICE_SECONDS` (20), freezing in at least 3 stepped frames from the hit outward, walked on and slid on; ice melts back in stepped frames too (Smooth), and a body still on it when it melts is pushed to the nearest dry cell (never drowned: a fair rule). **The water comes back:** a water gate counts as passed once frozen (its Y map mark goes), but the water returns, so a player on the far side freezes it again (whoever crossed with frost still holds it) or leaves by the map's teleport. The freeze is state on the grid (a per-cell timer, like cover's), hashed and snapshotted; **Lightning arcs along water** (the owner's second answer H, built in RL15): a lightning hit on water runs through every water cell joined to it (a flood over the grid, bounded by `ARC_CELLS_MOST`) and strikes each body standing within one cell of that water or on ice joined to it, once (a step's hits of one spell on one body are one hit); the arc is drawn along the cells in stepped frames.
- Water lies only where a room's template has it (the room editor's stand-in), and as a gate across a side way's bridge.

#### B. Open ground

- **A new room kind, `open`** (`content/room_kinds/open.tres`), fill `roaming` (one more of `RoomKind.FILLS`), **no seal** (`ends` none; connected-biomes decision 10, "fight mouths seal one way", keeps for every fight room and only those): a wide room, larger than a fight's, from new open templates (RL17).
- **Its foes are spawned at its first wake** from its budget (as a fight's, by depth and players), in small groups at its template's spawn zones, and **roam**: each group walks a patrol among the room's zones (rolled at fill, purpose `roam`, keyed by room and counted) and fights whoever comes within its sight. Nothing ends the room: it is "quiet" when its foes are down, and shows the done look then.
- **Wandering elites:** an elite in an open room has a longer patrol, across the open rooms joined to its own by bridges (its route of room ids rolled at fill under `roam`). A foe crossing a mouth stands in that room for room life, as bodies already move across mouths (connected-biomes CB3), but keeps its **home room** (state) for its loot budget and its leash. **A leash:** a roaming foe never enters a room that is not open (a fight, a special room); chasing a wizard, it stops at such a room's mouth and turns back to its patrol, so nothing roams into a sealed fight or a shop.
- **Room life and sleeping:** an open room wakes and sleeps as any (CB3: awake while a wizard is near, asleep and frozen otherwise); a wandering elite asleep in a sleeping room waits there until a wizard wakes that room, so the whole biome never steps at once. Everything is in the tick, state, and the same on every machine.
- **The camera** is the Voronoi camera as now: an open room is only a large room.
- **Loot:** an open room's card budget is set at its first wake (the wizards present then, as a fight's at its seal), drawn without replacement over the foes whose home it is; a wandering elite drops its staff as any. **Spawning** at first wake uses the dice rooms already spawn by (RoomSpawning's purpose, keyed by room and counted). **Landmarks:** small places in an open room's template (a ruined shrine, a fallen statue) with a cache (a lying item of common to rare, rolled at the room's first wake under `landmark`, keyed by room), shown on the Y map as a small symbol once seen.
- **How many:** 3 to 5 open rooms a biome by the kind table, and the direct way crosses one (the owner's second answer G). An open room on the way does not count toward `fights_on_way` (5), since it never seals; its card budget counts as a fight's.

#### C. Biomes joined into one world, with a way back

- **A run is its definition's biomes in order** (`RunDefinition.biomes`, a `MapRules` each, already a list): every biome's map is made at the run's start (purpose `biome_map`, keyed by the biome's index, so the second biome never shifts the first; made then, not when reached, so no machine generates mid-run), but a biome is only laid when the party first reaches it; all in **one world space**, far from each other (the first biome's rooms and the next's never overlap; `BiomeWorld` keeps an offset a biome). The run's start's build time is measured with every map made.
- **After a biome's boss** its room opens a **portal onward** (the last biome's opens the portal home, as now) into a **rest room** (a new kind, `rest`: a campfire that heals, a small shop and a Spellmerger, no foes), and from the rest room a bridge to the next biome's start room. The portal is two-way and stays open: anyone may walk back. **The rest room is the direct way's economy** (the owner's answer L): every shop, Spellmerger and chest room stays off the way, so a party that rushes spends its coins, merges and sells here, between biomes; rushing trades build for speed.
- **Nobody waits:** each player walks through when they like; players may stand in different biomes at once (the Voronoi camera splits by distance, as now). The next biome's boss gate still gathers everyone (connected-biomes decision 25), so a fight for the run's end never leaves anyone behind. The gate counts and brings every standing wizard wherever they are (another biome, the rest room, a pocket), as decision 25 brings everyone now, and the last boss's portal home ends the run (the owner's answer M).
- **A biome left keeps its state:** its rooms' life (cleared stays cleared, a gate passed stays passed), its ground (loot left stays, the lying cap a biome), its shops' shelves and its fountains' pools. A biome with no wizard in it is **put to rest**: its nodes freed (layers, cover, mist, batches), its state kept as data (`BiomeWorld` rows, as a snapshot already holds them), laid again from that data when a wizard comes back (the same as a restore lays a world). The map's teleport reaches any cleared room of any biome reached.
- **Starting without a second biome's content** (a second biome is M6 content): the crypt in two levels, **the Vaults** and **the Deep Vaults**: the same templates and enemies, the second level's `MapRules` deeper (scaling starts where the first ended, more elites, its own map style and light). A real second biome slots in later as one more `MapRules` in the list.
- **Measured before it ships:** memory with two biomes made (one at rest), snapshot size and the time to put a biome to rest and lay it again (the walk back through the portal must not hitch: at most one frame over the budget), on desktop and the web build, numbers in the PR.
- **The run's length** grows: DESIGN.md asks for runs of 20–30 minutes. The direct way (about 5 fights and the boss a biome) is meant to keep a run of two levels near 30 minutes; RL18a measures it with bot runs and writes the times in its PR. Exploring is the player's choice to play longer (the owner's second answer I).

#### D. Pocket worlds

- **A rare portal** to a pocket world (the owner's second answer J): in about one secret room in four (`MapRules.pocket_chance` 0.25, rolled with the map) or from a **rift shard**, a top-tier usable item (fabled) that opens a portal where it is used.
- **A pocket world** is a small biome (2 to 4 rooms) from its own `MapRules` (`pocket_*`), made as its portal first opens (purpose `pocket`, keyed by the portal's source and counted), laid in its own place in the world space like any biome (C's machinery), harder than its depth (two scaling steps up, more elites), ending in a chest room of rarer things (one tier richer).
- **A quick way out:** a portal back to where it was entered stands in every pocket room. Once its last room is cleared, the pocket closes when no wizard is in it, standing or down (a downed one is not left behind: it closes only after the last body is out); its state and any loot left in it are dropped, nothing to come back to (unlike a biome, 13C). The portal's opening and closing play in at least 3 stepped frames. Nobody waits: each player goes in and out on their own.

### Bots keep up (the owner's answer O)

- **Bots take, buy and merge** in this milestone, so a bot's build grows as a player's does. A bot is an actor driven by the AI (gameplay/ai, "bots on the same AI"); `bench/bots/bot.gd` answers its menus.
- **Through the same commands as a player:** a take is the AI's ground pickup (`actor_take_requested`, as now); a buy, a merge, a sale and an altar's reroll are the seat's commands (`shelf_buy_requested`, `card_merge_requested`, `card_sell_requested`, `altar_reroll_requested`), sent by the bot as its seat's input, so a bot can do nothing a player could not, and online it is input frames like any seat.
- **How a bot decides,** from state only, in the tick (a new AI behaviour, `gameplay/ai/shopper.gd`, beside its fighting behaviours, used only out of a fight):
  - **Take:** a drop in reach whose fit for its own build (`LootLean.fit` over its own inventory) is above its `take_fit` (or any card while its bag has room and no teammate is nearer the drop: it never races a player to a drop, the nearer wizard first).
  - **Buy:** in a shop, the altar item of best fit per coin it can pay for, keeping `bot_reserve` coins for a merge; one buy per visit to each altar.
  - **Merge:** at a Spellmerger, every pair it holds that it can pay for, the card of its staffs first.
  - **Sell:** a card of fit 0 for its build, when its bag is full.
  - **Ties** go to the lowest id; no dice of its own (no chance purpose needed). Its walk to an altar or the stone is the AI's movement as any.
- **Nobody waits for a bot,** and a bot waits for nobody: it shops while players do, the first seat in a tick winning a tie as for players.

### Events

Defined in `core/events/events.gd`, each in its area's README list:

| Event | Sender | Heard by |
| --- | --- | --- |
| `room_fight_begun(room, seats)` | flow (as a fight seals) | rewards |
| `loot_drop_requested(stack, place, room)` | rewards | items |
| `card_merge_requested(player, card, level)` (command) | hud | rewards |
| `card_merged(player, card, level)`, `card_merge_refused(player, reason)` | rewards | hud, feel |
| `merger_near_changed(player, near)` | rewards | hud |
| `run_outcome_reached(victory)` | flow | run (which then sends the existing `run_ended`) |
| `card_sell_requested(player, card, level)` (command) | hud | rewards |
| `altar_reroll_requested(player, altar)` (command) | hud | rewards |
| `card_sold(player, card, coins)`, `card_sell_refused(player, reason)` | rewards | hud, feel |
| `starter_pick_requested(player, build)` (command) | hud | flow |
| `starter_picked(player, build)` | flow | hud, feel |
| `gate_passed(room, gate)` | flow | feel, hud (the Y map) |
| `biome_reached(index)`, `biome_rested(index)`, `biome_woken(index)` | flow | run, feel, hud |
| `pocket_opened(source, place)`, `pocket_closed(source)` | flow | feel, hud |
| `pocket_open_requested(actor, place)` (a rift shard's use) | player (the inventory's use) | flow |
| the existing `run_room_filled` gains plain numbers: each elite's rolled staff (RL5b) and the room's loot scale (RL12) | run | flow, rewards |
| `run_summary_told(rows)` | run | hud |
| the existing `rooms_rewards_left(left, again)` | rewards (chests unopened, by room; unchanged) | feel (the done look, as now), hud (the Y map's chest icon, RL1) |

Notable lying loot (a card, a staff, a sigil, a relic) is Items', told by the existing `ground_item_changed`; Feel and the HUD draw its pillar, its edge marker and its Y map icon from that, so no new event is needed and Rewards never reports the ground. **Only for rooms the party has seen:** an edge marker and a Y map icon show a chest or notable loot only in a room the party has entered or the map reveals (CB9's seen rooms, `map_reveal`), and in a secret room only once it is found or sensed (`secret_sense`); the dimmed rooms (decision 12) never give one away (RL1 and RL10 test it).

### Determinism, snapshots, 1–4 players

- **Every roll** is the run's chance under its own purpose, keyed and counted, so one never shifts another: `loot_drop`, `loot_tier`, `loot_card` (by room), `staff_roll_chest`, `staff_roll_shop`, `staff_roll_elite` (one a source), `shop` (by room, as now), `reward` (chests, by seat, as now), `roam`, `landmark` and `puzzle` (by room), an open room's spawning under the rooms' existing spawning purpose (by room), `biome_map` (by biome index), `pocket` (by source). The Armory rolls nothing. `LootLean`, `StaffRoll`, `CardLevels`, the gate-needs check and the merge are pure functions of state.
- **State:** the card budget by home room (`cards_due`, `foes_left`) and each foe's home room, the loot counters, the lying loot and its age order for the cap (a biome each), `sigil_given`, a stack's `rolled` and `level`/`levels`, the sigils' new ticks, Spells' relic changes, the Armory's picks, the tally; gates passed, the ice timers, puzzles' runes, braziers, plates and stones, blocks' cells, vines burnt, lamps lit, open rooms' woken flags, patrols and route places, landmark caches; each biome's offset and rest data; a pocket's map and its rooms while it is open. All walked by the state tests and snapshotted with no code of their own; Spells' relic changes are set again in the Caster's `rebuild_derived` from the inventory, as health is. **A biome put to rest** keeps all of its rooms' state in its rest data (each step that adds room state, RL14 to RL16b, adds it there, and RL18b tests a round trip of each).
- **Tests that find new content by themselves** cover it: `test_content_determinism.gd` plays every card (levels included, RL6) and enemy; `test_card_rules.gd` plays every card on every carrier; `test_snapshot_game.gd` resumes a wave in every room (the Spellmerger's included).
- **1 to 4 players:** the card budget grows with the players present as the fight seals; chests are one a player and the Armory's pick is each player's own; altars and drops are first come; merging is each player's own. Nobody waits: no shared menu, no leader, no vote.

## Changes to DESIGN.md (proposed in this PR)

DESIGN.md is changed only with the owner's direction; these six lines carry the owner's decisions of 2026-12-02 (shared, first-come loot is the decision itself; the owner's words quoted are its reason). They are written into DESIGN.md in this PR so the owner can read them in place, and stand only once the owner approves this plan (open question E). The exact wording is the PR's DESIGN.md diff; in short:

- **No-waiting rule 3:** "Rewards are rolled per player." becomes: a chest is rolled per player, each player's own pick; loot in the world (foes' drops) is shared, first come, and nobody waits for anyone to take or leave one.
- **No-waiting rule 4:** "Unpicked rewards carry over as an unspent icon." becomes "An unpicked chest carries over as an unspent icon." (a chest is the only offer left).
- **What makes it fun, "Meaningful choices":** a chest is pick 1 of 3 with trade-offs, coins are spent at altars that sell by type, toward a build, and foes' drops lean toward the party's builds.
- **Build elements, the Staffs row:** adds "rolled from the run's seed".
- **Build elements, the Spells row:** adds that two copies of a card merge into a stronger level at a Spellmerger, for coins.
- **Spell rules, the hub:** a run starts with a starter build each player picks at the hub's Armory; for trying builds the hub keeps Play's dash and bolt in the bag, the cheat code's cards and the rack.

Pillar 2 ("Nobody waits for anybody") and every other no-waiting rule stay as they are.

## Fit with the design

- **Deep spell building:** the lean and the altars let a player build toward something, merging rewards sticking with a card, rolled staffs give new shapes to fill, relics graft cards onto a build, and element wards make self-hitting builds something to build toward (relics README: "push a run in a direction").
- **Nobody waits:** drops are first come and offer nothing to choose; chests and the Armory's pick are each player's own; menus (merging, a chest) never pause.
- **Readable chaos:** loot is seen at once, by pillars of light, sound and markers, in whole pixels, every change of look in frames between (Smooth).
- **One game everywhere:** every roll keyed and counted under a purpose of its own, every new member state, compiling pure.
- **Growing power fantasy:** levels and build-bending relics stack up across a run; the starter build gives a run its first direction.
- **Short loops:** the end screen stops nothing; the teleporter is there at once.

## Steps

One PR each, for one fresh session. "Files" are the main ones each step changes; steps that share none may run in parallel. **Two lists are exempt:** `core/events/events.gd` and `InputFrame.COMMAND_NAMES` (`core/sim/input_frame.gd`) are append-only, so steps that each add lines may run side by side, the later to merge keeping both (a trivial conflict); a command's byte is its place in the list as merged, so the commands come in the order their steps merge.

The steps run in three lanes, each in order, beside two steps that may start any time:

- **Loot and economy** (each touches `gameplay/rewards/rewards.gd`): RL1 → RL3a → RL3b → RL4 → RL5b → RL6b → RL7b, then RL8 → RL9, and RL9b after RL7b.
- **Spells and items** (each touches `gameplay/actor/caster.gd`, `core/items` or the builder): RL2 → RL5a → RL6a → RL7a (RL6a also waits for RL5b, whose staff prices are in `altars.gd`).
- **The world** (each touches the generator or `content/runs/crypt.tres`): RL11 → RL12 → RL14 → RL15 → RL15b → RL16a → RL16b → RL17 → RL18a → RL18b → RL19.
- **Any time:** RL10 (the dimmed rooms, Feel only) and RL13 (new crypt layouts, new files only).

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| RL1 | **Loot easy to see, by tier:** `LootTier` (cards, sigils, relics; `SpellComponent.rarity` set on the proposed cards, `SigilBase.tier`, `RelicBase.tier`) and the `tier` in Items' and Rewards' views (read-only of state); the rest Feel and HUD: the tiers' looks, sounds and flash setting, the chest a cell across bursting open in frames, pillars, edge markers and Y map icons for seen rooms only | core/items/loot_tier.gd, core/base (`sigil_base.gd`, `relic_base.gd`, the cards' `rarity`), content/spells (a few `.tres`), gameplay/items/items.gd (`view_of`), gameplay/feel/reward_items.gd, gameplay/feel/ground_items.gd, hud/panels (a new `loot_markers.gd`, the Y map's panel), the settings menu (flash), tools/ sound recipes, audio/ | — | RL10, RL11, RL13 |
| RL2 | **Sigils: the six new conditions,** each a folder with its icons, `WHENS` names and `sigil_holds` lines, their state in the Caster | core/base/sigil_base.gd, gameplay/actor/caster.gd, content/sigils/ (new folders) | RL1 (sigil_base.gd) | RL3a, RL3b, RL4, RL10, RL11, RL13 |
| RL3a | **Drops:** the card budget by home room, `loot_drop`/`loot_tier`/`loot_card`, `LootRules` tier weights, run stats `loot_luck`, `loot_cards`, `loot_lean`, `LootLean`, the lying cap, `loot_drop_requested` laid by Items, `room_fight_begun` from Flow | gameplay/rewards (`rewards.gd`, new `loot.gd`), core/base/loot_lean.gd, core/base/run_stats.gd, gameplay/items/items.gd, gameplay/flow (one send), events.gd | RL1 (items.gd) | RL2, RL5a, RL10, RL11, RL13 |
| RL3b | **The switch:** the fight's and the reward room's tables gone, the reward room out of the kind table, chests in treasure, challenge, boss and secret rooms, tables rebalanced with sigils raised, the first chest's sigil (assumes the owner has approved the DESIGN.md lines) | content/rewards, content/room_kinds, content/runs/crypt.tres, gameplay/rewards/rewards.gd | RL3a | RL2, RL5a, RL10, RL13 |
| RL4 | **Coins and altars:** foes' coins raised, the shelf as altars by type (`ShelfAltar`), sigils on the first shop, prices by complexity, selling a card, a reward reroll refreshing an altar | gameplay/rewards (`rewards.gd`, new `altars.gd`), core/base/shelf_altar.gd, content/rewards/shelf.tres, content/enemies (coins), hud/panels (the shelf's hint), events.gd, input_frame.gd | RL3b | RL2, RL5a, RL10, RL13 |
| RL5a | **Rolled staffs:** `StaffNumbers` on `ItemStack`, `numbers()` everywhere a staff's numbers are read, `StaffRoll` and its value, a staff's tier in `LootTier`, `content/staff_rolls/`, names | core/items, gameplay/actor/caster.gd, hud/builder (numbers), content/staff_rolls/ | RL1 (loot_tier.gd), RL2 (caster.gd) | RL3a, RL3b, RL4, RL10, RL13 |
| RL5b | **Where staffs come from:** chest lines, the staff altar and its prices, elites' staffs rolled at fill, carried as stacks in their inventory, fought with and dropped | gameplay/rewards, content/rewards, gameplay/run/run.gd, gameplay/flow (`room_spawning.gd`), gameplay/ai (the elite's staff), events.gd (`run_room_filled`) | RL4, RL5a | RL10, RL13 |
| RL6a | **Card levels:** `level` and `levels` on stacks, stacking by (id, level), a level's tier step, `CardLevels` in the compiler and its cache, the builder's and inventory's pips, levels' prices | core/items/item_stack.gd, core/spells (compiler), hud/builder, hud/inventory, gameplay/rewards/altars.gd (prices) | RL5a (item_stack.gd, hud/builder), RL5b (altars.gd) | RL10, RL13 |
| RL6b | **The Spellmerger:** the room kind and fill `merger`, one a biome in the kind table, the merge command, its menu and look | core/base/room_kind.gd, content/room_kinds, content/runs/crypt.tres, gameplay/rewards (`rewards.gd`, new `merger.gd`), gameplay/run (kind table), hud (a new merge panel), gameplay/feel, events.gd, input_frame.gd | RL5b, RL6a | RL7a, RL10, RL13 |
| RL7a | **Relics' engine and the build-enabling two:** `CardGraft` and `CardChange`, Spells' relic changes, the builder's grafted tiles, the relics README's example, Splitting Seed, Echoing Bell (given by tests and the hub's cheat code; their table lines come in RL7b) | core/base/relic_base.gd, core/base/card_graft.gd, core/spells, gameplay/actor/caster.gd, hud/builder, content/relics/ | RL6a | RL6b, RL10, RL13 |
| RL7b | **The wards:** `RelicBase.ward`, Combat's wards, the five ward relics, the corner panel's icons, the builder's warning signs, `ward_lean`; every relic's chest and altar lines and prices | core/base/relic_base.gd, gameplay/combat/combat.gd, content/relics/, content/rewards, hud (corner panel, builder), core/base/loot_lean.gd | RL6b, RL7a | RL8, RL10, RL13 |
| RL8 | **The Armory:** `StarterBuild`, the four builds (Brawler, Marksman, Stormcaller, Warden), their stands in the hub, the pick kept across a restart, the run's start taking the build along, `test_starter_balance.gd`, a new run under 3 s | core/base/starter_build.gd, content/starter_builds/, content/rooms/hub (the stands), gameplay/flow (`hub_rules.gd`, the party source), hud (a new armory hint), events.gd, input_frame.gd | RL6b | RL7b, RL10, RL13 |
| RL9 | **The run's end:** `RunTally`, `run_outcome_reached`, `run_ended`, `run_summary_told` before the restart, the HUD's panels, a new run under 3 s with a panel up | gameplay/run, gameplay/flow, hud (a new end panel), events.gd | RL8 (flow) | RL7b, RL10, RL13 |
| RL9b | **Bots keep up:** `shopper.gd` (take, buy, merge, sell, an altar's reroll) through the seat's commands, `bot.gd`'s menus; a bot run's build measured against a player's | gameplay/ai (a new `shopper.gd`, the brain's behaviour list), bench/bots/bot.gd, tests/bots | RL7b | RL8, RL9, RL10, RL13 |
| RL10 | **Unvisited rooms dimmed** (Feel only): the dim in place of the void, foes, loot, chests and secret rooms still hidden, the reveal in frames, `split_views.gd` measured before and after | gameplay/feel/unseen_dark.gd, gameplay/feel/unseen_rooms.gd | — (any time) | all |
| RL11 | **Layouts repeat:** unique first, then mirrored repeats, never two neighbours alike; `rule_problems` and the generator's tests | gameplay/run/biome_generator.gd, gameplay/run/README.md, tests/gameplay/run/test_biome_generator.gd | — | RL1 to RL5b, RL7a, RL10, RL13 |
| RL12 | **Bigger biomes:** the crypt to 20–28 rooms and 5 fights on the way, `KindRule.off_way`, richer side fights (the loot scale in `run_room_filled`), build time, memory and snapshot size measured with RL13's layouts in | content/runs/crypt.tres, core/base/kind_rule.gd, core/base/map_rules.gd, gameplay/run (`biome_generator.gd`, `run.gd`), gameplay/rewards/loot.gd, events.gd | RL11, RL13, RL6b (crypt.tres, the merger to place), RL5b (run.gd) | RL7a, RL7b, RL8, RL10 |
| RL13 | **New crypt fight layouts:** 4 more (20 in all), one or a few a PR | content/rooms/crypt/ (new rooms only) | — (any time) | all but RL12 |
| RL14 | **Gates:** `GateRule`, gates placed only off the way, their needs checked against the biome's loot, gates passed, their looks and Y map need marks | core/base/gate_rule.gd, core/base/map_rules.gd, gameplay/run/biome_generator.gd, content/runs/crypt.tres, gameplay/flow (a new `gates.gd`), gameplay/feel, hud (the Y map), events.gd | RL12, RL10 (the dimmed rooms), RL9 (hud and flow lane done) | — |
| RL15 | **Still water and the build gates:** the water cell, frost freezing it, ice melting, a body put on a dry cell, lightning arcing along water, its look; water gates; thorn vines, the heavy block, the dark way; the walk and ray kernels mirrored in C++ and `native/bin/` rebuilt | core (the room grid's cells), native/ (`BodyKernel`, `ShotKernel`), gameplay/combat (frost on cells), gameplay/feel, gameplay/run/biome_generator.gd (water gates), content/rooms/crypt (water in a few templates) | RL14 | — |
| RL15b | **Puzzle gates:** rune order, braziers, pressure plates and their stones, a wrong step's reset, their looks; their state in the room | gameplay/flow (a new `puzzles.gd`), core/base/gate_rule.gd, gameplay/run/biome_generator.gd (puzzle gates placed), gameplay/feel, content/rooms/crypt (puzzle zones in a few templates) | RL15 | — |
| RL16a | **Open ground's engine:** the `open` kind and fill `roaming`, no seal, groups that roam, wandering elites across open rooms, the leash, home rooms, the card budget at first wake, open rooms in the kind table; open spawn and landmark zone names | core/base/room_kind.gd, content/room_kinds/open.tres, content/runs/crypt.tres, gameplay/flow (`room_life.gd`, `room_spawning.gd`), gameplay/ai (patrols, leash), gameplay/rewards/loot.gd | RL15b | — |
| RL16b | **Landmarks:** caches, their symbols on the Y map | gameplay/rewards (a new `landmarks.gd`), gameplay/feel, hud (the Y map) | RL16a | RL17 |
| RL17 | **Open templates:** wide crypt rooms with open spawn and landmark zones, a few with water | content/rooms/crypt/ (new rooms only) | RL16a (zone names), RL15 (water) | RL16b |
| RL18a | **Two levels:** the run's biomes in order, every map made at the start, one world space, the portal onward, the rest room, the Deep Vaults' rules (with gates, open rooms and `pocket_chance`), the run's end at the last boss, the direct way timed by bot runs | gameplay/run (run.gd), gameplay/flow (`biome_world.gd`, `departure.gd`), content/runs/crypt.tres, content/room_kinds/rest.tres, events.gd | RL16b, RL17, RL9 | — |
| RL18b | **The way back:** biomes put to rest and laid again with all their rooms' state (gates, ice, puzzles, open rooms, landmarks, ground), the teleport across biomes; memory, snapshot size and the walk back measured | gameplay/flow (`biome_world.gd`, `map_teleport.gd`), gameplay/items/items.gd (a ground a biome) | RL18a | — |
| RL19 | **Pocket worlds:** the portal in secret rooms, the rift shard and its use, pocket maps, the way out and the close | core/base/map_rules.gd, gameplay/run, gameplay/flow, gameplay/items (the shard's portal), content/items (the rift shard), content/rewards, events.gd | RL18b, RL1 (fabled) | — |

## Tests

- **RL1:** no marker or Y map icon for a chest or loot in an unseen room or an unfound secret room; `test_loot_tier.gd`: each card's, sigil's and relic's tier as the rules say, a level's step, never above fabled; Items' view carries it; the looks are drawn only (`test_sim_rules.gd` names nothing new); a screenshot each of a closed chest, a chest opening (three frames), a drop of each tier landing (its frames), an edge marker, the Y map's icon.
- **RL2:** a test per sigil (`test_<id>.gd` in its folder): holds and does not hold, in a fight; `test_state_declared.gd` and `test_snapshot.gd` for the new ticks.
- **RL3a:** `test_loot.gd`: the tiers fall by their weights (a measured share over many seeds) and a card is of the tier rolled; a fight of N foes with P players drops exactly P cards whatever the order of deaths; adds drop none; the lean prefers the party's element (a measured share over many seeds); two seeds give two drops, one seed the same; a drop is taken by the first seat in a tick; the determinism and snapshot tests.
- **RL3b:** `test_reward_tables.gd` updated; a fight's clear gives no offer; the first chest of a seat has a sigil.
- **RL4:** altars' types hold (every item at a carrier altar is a carrier); prices with `price_scale`. Selling: a card sold gives `sell_price` to the seller's own stack and is gone; refused out of reach or without the card.
- **RL5a:** `test_staff_roll.gd`: every rolled number within its range and the budget held over many seeds; a rolled staff casts with its numbers; a snapshot keeps them.
- **RL5b:** an elite's death lays its staff with its cards and sigils; a boss's never.
- **RL6a:** a level 2 bolt's damage is ×1.3; two stacks at different levels never join; `test_card_rules.gd` and `test_content_determinism.gd` at each level.
- **RL6b:** one Spellmerger a biome over many seeds (`test_biome_generator.gd`); a merge takes two copies and the coins and gives one a level up; refused without coins, copies or reach; four players merging in one tick.
- **RL7:** a ward makes its holder take no damage or status from its element and still hurts everything else; Combat's wards through a snapshot; the lean favours the matching ward for a self-hitting staff; a test per relic in its folder; a graft is wasted where its card is (`test_card_rules.gd` with every graft on every carrier); a card change applies only to the cards it names; a snapshot keeps Spells' relic changes; the builder shows a grafted card.
- **RL9b:** a bot takes a fitting drop, buys the best fit per coin, merges a pair, sells a useless card when full, never races a nearer wizard; the same bot run twice is the same; a 4-bot run's builds grow (levels, relics) by the boss.
- **RL8:** a restart after a death keeps each pick, and a new run starts under 3 s; `test_starter_balance.gd` (each build within 15% of the median at 1 and 4 players); a pick changes the party source; a seat with no pick takes the default; a run started from a recording carries each build; nothing from the rack or the hub's bag reaches a run.
- **RL9:** a new run starts under 3 s with a summary panel up; the AI's entities clear on `run_ended` at the right time; a run's tally adds up over a scripted run; victory and defeat each tell a summary; the panel stops nothing.
- **RL10:** `split_views.gd`'s frame times before and after, in the PR; screenshots of a dimmed room beside a visited one, a hidden secret room's wall staying void, the reveal's frames; `test_sim_rules.gd` names nothing new.
- **RL11:** over many seeds of a made-up biome with few templates: every template used once before any repeat, no repeat in a used mirroring, no two neighbours alike, never "not made" for want of templates.
- **RL12:** over many seeds, 20–28 rooms, 5 fights on the way, every off-way kind off the way; a side fight's card budget scaled; build time, memory and snapshot size in the PR.
- **RL13:** each new room's own validation (its sockets, zones, kinds) as the crypt rework's rooms; `test_snapshot_game.gd` plays a wave in it.
- **RL14:** over many seeds, no gate on any way to the boss, every gate's need met by the biome's pools; a gate passed stays passed through a snapshot.
- **RL15b:** each puzzle solved by one player alone with the starter builds; a wrong step resets; a puzzle's state through a snapshot and a biome's rest; determinism.
- **RL15:** lightning on water strikes each body by the water once; thorn vines burn, the heavy block slides a cell a push, the dark way lights; `test_body_walk.gd`, `test_wall_slide.gd`, `test_body_move.gd`, `test_grid_rays.gd` and `test_native_kernel.gd` byte for byte with water and ice; a frost hit freezes water within its reach, ice is walked on and melts in frames, a body on melting ice is put on a dry cell; the grid's state through a snapshot; determinism.
- **RL16:** an open room never seals; groups roam and fight; a wandering elite crosses only open rooms and sleeps with a sleeping room; the card budget drawn exactly; `test_snapshot_game.gd` in an open room; determinism with roaming foes.
- **RL18:** two levels played in order; the second map never shifts the first's rolls; a left biome's cleared rooms and ground come back the same; memory, snapshot size and the walk back's frame times in the PR.
- **RL19:** a pocket from a secret room and from a shard, its way out, its close; its rolls keyed apart.

## Open questions for the owner

Three rounds are answered (above). Still open:

E. **The six DESIGN.md lines** ("Changes to DESIGN.md"; the exact wording in this PR's diff): approved as written? They stand only once you approve the plan.
P. **What a ward covers:** no damage and no status from its element from **any** source, its own, teammates' and foes' (proposed: simple to read, and a strong find), or only from its own and its teammates' spells (it then enables self-hitting builds without making a player safe from foes of that element)?
Q. **The final relics and their tiers:** Splitting Seed and Echoing Bell (very rare), and five wards (rare): Ember (fire, burning oil too), Rime (frost), Spark (lightning), Gale (storm), Hollow (void); none for mend, water or oil. This list, or wards for water and oil too, or fewer?
