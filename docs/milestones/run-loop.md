# The run loop: loot you can see, a reward model for builds, rolled staffs, the Spellmerger, relics, a start and an end

**Status (2026-12-02): planned with the owner on 2026-12-02, not yet approved.** Phase RL. It replaces the reward model of [connected-biomes.md](connected-biomes.md) (CB10, CB11: a roll per player on every clear, pick 1 of 3) with drops in the world and coins spent toward a build, and builds the parts of M3's run structure a run still lacks: staffs to find, relics, a run's start and its end. The design changes it needs are proposed in the same PR, in [docs/DESIGN.md](../DESIGN.md) (below, "Changes to DESIGN.md"). The numbers below are proposals; those that are really the owner's are under "Open questions for the owner".

## What the owner asked (2026-12-02)

> "Reward chests are difficult to spot. Rewards rng makes it difficult to focus on a build. New wands can't be obtained atm. Sigils are not implemented. Anything else missing? And what can we do to make a run feel better?"
>
> "Not sure the reward system is even right for this game."

("Wands" means staffs.)

## What is there (main, 2026-12-02)

- **A reward chest is hard to see:** drawn as 10 × 8 px rectangles (`gameplay/feel/reward_items.gd`, `CHEST`), a third of a cell, with no light, no sound and no marker.
- **Rewards scatter a build:** every fight's clear gives each player a `RewardOffer`, pick 1 of 3 (gameplay/rewards, `content/rewards/*.tres`), and a card line picks uniformly from all ~128 cards (`RewardCards`, only a `max_complexity` filter). Nothing leans toward what a player is building, so a run's cards are a lottery.
- **Sigils are never seen:** two exist (`content/sigils/`, the inventory menu puts them on a staff), but their weight is 0.25 against about 13 in the clear, treasure and challenge tables.
- **No new staffs:** 11 premade staffs (`content/items/staffs/`), on the hub's rack only; no table, shop or drop gives one.
- **No relics:** the item kind and `RelicBase` exist (stat changes, an active use); `content/relics/` is empty.
- **No end:** no run-end or summary screen (gameplay/run/README.md, "later"); the run just drops everyone back in the hub.

## Owner decisions (2026-12-02)

1. **The reward model is a blend** of "coins and altars" and "loot in the world". Fights drop coins (the main reward) and a little loot in the world: about one card per player per fight, good, and leaning toward the party's builds. Fewer, bigger chests, only in treasure, challenge and boss rooms (pick 1 of 3, rarer things: staffs, sigils). Altars (the shop) sell by type, so players buy toward a build.
2. **Loot in the world is shared, first come:** anyone may take any drop. This changes docs/DESIGN.md ("Rewards are rolled per player", "Unpicked rewards carry over as an unspent icon", "every reward is pick 1 of 3"); the no-waiting rules stay: nobody waits for anyone's pick.
3. **An ordinary fight room's clear gives nothing extra** (no chest, no coin burst): only what its foes dropped.
4. **Duplicate cards merge into stronger versions** (level 2, level 3), but only at a **Spellmerger**, for coins. The Spellmerger is its own kind of special room, one a biome, shown on the map (as the shop and the fountain are).
5. **New staffs are rolled:** made from the run's seed (slot count, mana, regen, cooldown, wind-up within ranges, sometimes with a card or a sigil on). They come from chests and shops, and an elite drops its staff.
6. **Chests and notable loot are easy to see:** a chest about a cell in size in clear colours that bursts open, a pillar of light with motes, a sound, an edge marker when off-view, an icon on the Y map. Drops in the world are easy to spot too (Smooth, whole pixels; docs/STYLE.md, "Smooth").
7. **Sigils are actually found** (raised weights, a guaranteed early one), and 4 to 6 new conditions (on a kill, standing still, after a dash, full or low mana, every N seconds).
8. **Also in this milestone:** the first relics (8 to 10 passives, on run-stat changes and card tags), a run-end screen (victory or defeat, the run's stats, back to the hub), and a start-of-run pick (each player picks 1 of 3 starting staffs or a starting card).

## What the players see

A fight's foes fall and leave coins (taken by walking, shared as now) and, across the fight, about one card for each player, lying where a foe fell, each with a glint and a short pillar of its kind's colour so it is seen across the room. The cards lean toward what the party already holds: a fire build sees more fire, more of the modifiers its carriers want, more copies of its own cards. Anyone may take any of them; a card one player leaves is there for the next. The room's clear itself gives nothing.

Treasure, challenge, boss and secret rooms hold a chest for each player, a cell across, in clear colours, under a pillar of light with motes rising, with a sound as it appears; off-view an edge marker points at it, and the Y map shows its icon in its room. Opened, it bursts open (frames between, whole pixels) and offers its player 1 of 3 rarer things: a rolled staff, a sigil, a relic, a card of a higher level.

Coins buy toward a build: the shop's altars each sell one type (carriers, modifiers and triggers, an element, staffs and sigils), so a player who wants frost goes to the frost altar. Once a biome there is a Spellmerger, where two copies of a card and some coins make it level 2, two level 2s make level 3. The run starts with a pick of 1 of 3 in the start room and ends on a screen of the run's stats, back in the hub.

## The model

### Who owns what

| Part | Area | Why there |
| --- | --- | --- |
| Foes' drops (coins as now, cards, an elite's staff), the build lean, chests' offers, altars, the Spellmerger's merge, the start pick's offer | gameplay/rewards | it already rolls every reward and owns coins, shelves and offers |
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
- **A fight's card budget:** as a fight room seals, Rewards hears it (`room_fight_begun(room, seats)`, below) and keeps the room's card budget: `cards_due = present wizards × loot_cards` (`RunStats` row `loot_cards`, base 1.0, rounded), and `foes_left`, the room's enemies as filled (`run_room_filled`'s count; an add never counts and never drops). Both are state.
- **Each foe's death rolls once** (purpose `loot_drop`, keyed by room, counted by `_loot_rolls`): it drops a card with chance `cards_due / foes_left`, then `foes_left` falls by one (and `cards_due` too when it dropped). Drawing without replacement, so the fight gives **exactly** `cards_due` cards whatever its size, and the last foes are sure to drop what is left. A refill (`refill_at`) counts in `foes_left` from the start, since the room's enemies are known as it is filled.
- **Which card** (purpose `loot_card`, keyed by room, counted): from `RewardCards` by weight, `weight = base × (1 + loot_lean × fit)`, where `fit` (0 to 1) is how well the card fits the party now: the share of the party's held cards (every present wizard's staffs and bag, read from their inventories at the drop) that share its element, plus a part for a carrier's wanted modifiers (its kind's), plus a part for a copy of a card held (toward a merge). `loot_lean` is a `RunStats` row (base 2.0), so a relic can sharpen it. "Good": a floor on complexity as the run deepens (`room_levels`), never the dull cards only. A pure function, `LootLean.weigh(cards, held, depth, lean)` in core/base, beside `RewardCards`; it reads no node.
- **Where it lies:** at the foe's death place, through a new event `loot_drop_requested(stack, place, room)` that Items lays as it lays a dropped item (`DROP_STEPS`, the first free way). The same on every machine.
- **Shared, first come** (decision 2): a lying card is any seat's to take with A (Items' `item_take_requested`, the first seat in a tick wins a tie, as now). Nobody is offered anything, so nobody waits for anybody's pick; a player who wants none of it walks on. A card nobody takes lies until its biome ends (a new world or run start clears the ground, as now).
- **The boss** drops no cards (its chest is the reward); an elite drops its staff (below) and counts as a foe for the card budget.

### Chests: fewer, bigger, 1 of 3

- **Only in treasure, challenge, boss and secret rooms** (decision 1; secret proposed, open question 2): those kinds keep their `rewards` table; `fight` and `reward` lose theirs (decision 3; the `reward` kind leaves the crypt's kind table for the Spellmerger, open question 1). `content/rewards/clear.tres` and `reward.tres` go.
- **A chest is the existing `RewardOffer`, one for each player** (rolled per player under `reward`, keyed by seat and counted, as now): a chest is a player's own pick of 1 of 3, so nobody waits for anyone else's choice and nobody takes another's chest. This keeps no-waiting rules 3 and 4 for chests (below, "Changes to DESIGN.md").
- **Rarer things:** the chest tables are rebalanced toward what a fight never drops: a rolled staff (`kind = staff`, a line naming a roll tier, RL5), a sigil (weight raised to a third of the table), a relic (RL7), a level 2 card (RL6), a card from the lean with a higher complexity floor. Coins and potions stay as small lines.
- **The first chest of a run has a sigil among its three** (decision 7, the guaranteed early one): Rewards keeps a per-seat flag `sigil_given` (state); the first chest offer of a seat without it rolls one choice from the sigil lines only (purpose `reward`, the same key and count). A rejoin keeps the flag.

### Altars: buying toward a build

- **The shop's shelf becomes altars by type** (decision 1): the shop's spots are grouped into altars, each with a type, a `RewardType` row (`CARD_KIND`, `ELEMENT` or `ITEM`, as the reward room's types are today): for example a carrier altar, a modifier and trigger altar, one element's altar, and a staff and sigil altar. Each altar's items are rolled from its type's narrowest level (purpose `shop`, keyed by room, as now), with the build lean for cards, so the party finds what it builds toward.
- **Which altars a shop has** is data: a new `ShelfAltar` list on the shop's table (`content/rewards/shelf.tres`: each altar's type, how many spots, which may roll its element at random), rolled once as the shop opens; the element altar's element leans toward the party's.
- Buying is as now (`shelf_buy_requested`, the first seat in a tick, own coins, `price_scale`); the reroll sign stays. Prices: cards by complexity and level, a rolled staff by its roll's value (`StaffRoll.value`), a sigil and a relic dear.
- The altars' looks (a plinth each with its type's symbol in its colour) are Feel's.

### Rolled staffs

- **The numbers travel with the stack** (core/items): `ItemStack.rolled`, a `StaffNumbers` (slots, max mana, mana regen, cooldown, wind-up, cast delay `first_wait`, spread), null for a premade or content staff. Every reader of a staff's numbers goes through `ItemStack.numbers()` (the rolled ones, else the `StaffBase`'s), so the Caster, the builder, the HUD and the AI see a rolled staff as any. The `StaffBase` stays the look (head, face, cues), picked by the roll.
- **The roll** is a pure function, `StaffRoll.roll(rules, dice) -> ItemStack` in core/items, from a tier's rules (`content/staff_rolls/<tier>.tres`, a `StaffRollRules`: each number's range, a **budget** that trades them off so no staff is best at everything, e.g. more slots buy a longer cooldown, the chance of a card or a sigil on it, the heads it may take, the words for its name). Its dice are the caller's: purpose `staff_roll`, keyed by its source (a chest's seat, a shop's room, an elite's room) and counted.
- **Named from its roll:** "Quick Oak Staff", "Heavy Ember Staff", from the rules' words by its strongest numbers, so a player reads what it is for.
- **Sources** (decision 5): a chest line (`kind = staff`, `id` a tier), an altar (the staff and sigil altar), and **an elite drops its staff**: on an elite's `enemy_died`, its staff as it held it (its cards, its sigils) lies at its death place (`loot_drop_requested`), shared as any drop. A boss's staffs never drop.
- **Determinism and snapshots:** `StaffNumbers` is plain state (floats and ints made by the roll, never changed after), walked and snapshotted with its stack; the roll reads nothing but its rules and dice.

### Card levels and the Spellmerger

- **A level is the stack's:** a card stack gets `level` (1 to 3), and a staff's slots `levels` beside `cards` (by slot, 1 for an old save's or a premade's). Two stacks of one card at different levels never join. `ItemStack.copy`, the inventory's counts and the builder's tiles read it.
- **What a level does** (core/spells, the compiler, pure): a card at level 2 or 3 is compiled with its numbers scaled by its kind's row (`CardLevels.ROWS`: a carrier's damage ×1.3 and ×1.6, a modifier's `behaviour_strength` ×1.25 and ×1.5, an element's status strength and length, a trigger's and a multicast's mana cost ×0.85 and ×0.7), or by the card's own optional `levels` override where the kind's row means nothing for it. A level never changes what a card does, only how much (open question 4).
- **The Spellmerger** (decision 4): a new room kind, `content/room_kinds/spellmerger.tres`, fill `merger` (one more of `RoomKind.FILLS`), no foes, its symbol on the bridge mouths and the Y map, in the crypt's kind table at exactly one a biome, at a middle depth (`KindRule`). Its room has an anvil-like stone at its middle (a prop's look, Feel's).
- **Merging is a command,** `card_merge_requested(player, card, level)` (listed in `InputFrame.COMMAND_NAMES`): the seat's driven standing body in the merger's reach (`MERGER_REACH`) with two copies of `card` at `level` (bag or staffs) and `merge_price(level) × price_scale` coins gets one copy at `level + 1` (where the higher-placed copy was: a staff's slot keeps its place), else `card_merge_refused` with the reason. No chance: merging is the same every time.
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

  Each condition reads the simulation only (ticks, mana, the body's place), never real time. Six is the decision's most; open question 5 asks which.

### Relics

- **Two kinds of change,** both data on `RelicBase` (`content/relics/<id>/`, the README's example arrives with the first): `stat_changes` (as now, `RunStats` rows, plus new rows: `loot_cards`, `loot_lean`, `max_health_add`, `merge_price_scale`) and new **`card_changes`** (a `CardChange`: which cards by kind, element or id, which number, how). The compiler applies the holder's card changes after a card's own numbers and level; the Caster hands Spells its body's relic changes as it hands health (`Spells.sense_relics(actor, changes)`, state in Spells, set again on any inventory change), so compiling stays pure and the same on every machine.
- **Proposed first relics** (open question 6; original names, each understandable from its text):

| Relic | Text | Change |
| --- | --- | --- |
| Ember Heart | Fire cards hit 25% harder. | card change, element fire, damage ×1.25 |
| Rime Locket | Frost lasts half again as long. | card change, element frost, status length ×1.5 |
| Split Twig | Multicast cards cost a third less mana. | card change, kind multicast, mana ×0.67 |
| Patient Root | Staffs with a wind-up cast 20% harder. | card change, carriers on a staff whose wind-up is above 0, damage ×1.2 |
| Magpie Pocket | Drops lean harder toward your build. | `loot_lean` +2 |
| Generous Pouch | Altars ask 15% less. | `price_scale` ×0.85 |
| Merger's Thumb | Merging costs half. | `merge_price_scale` ×0.5 |
| Lantern Eye | The map shows two rooms further, and secret rooms nearby. | `map_reveal` +2, `secret_sense` +256 |
| Thick Bark | 20 more most health. | `max_health_add` +20 (Combat reads it at `run_stats_ruled`) |
| Fourth Choice | Chests offer one more choice. | `reward_choices` +1 |

- A relic is found in chests and the staff and sigil altar, never dropped by a foe.

### The start pick

- **In the start room** as a run begins (decision 8): for each seat with a wizard, Rewards lays a start offer (a `RewardOffer` from `content/rewards/start.tres`: two rolled staffs of the `start` tier and one starting card, or three cards; purpose `reward`, keyed by seat and counted) at the seat's landing spot, drawn as a small open chest. It is a pick of 1 of 3, the player's own; the others walk off whenever they like (nobody waits). A late joiner gets theirs as they land.
- Not in the hub: the run's seed is dealt at `run_begun`, so a pick in the hub could not come from it (open question 3).
- Each player still starts with Play's dash and bolt as now.

### The run's end

- **A tally** (gameplay/run, `RunTally`, state, hashed and snapshotted): for each seat, foes downed, damage dealt and taken, coins gathered and spent, cards picked up, merges, rooms cleared, times downed; and for the run its seed, biome, time in ticks and outcome. Counted from events the run already hears (`enemy_died`, `item_picked_up`, `room_cleared`, `player_downed`, `damage_dealt`, `actor_hurt`).
- **The end:** Flow sends `run_finished(outcome)` as the portal home is taken (`victory`) or the last wizard is down (`defeat`); Run answers `run_summary_told(rows)` with plain values; back in the hub the HUD shows each player a panel over their own view (victory or defeat, the run's stats, the best of the party's), closed by that player's A, or by anyone stepping on the teleporter. A panel stops nothing (the hub plays on), so death to a new run stays under 3 seconds.

### Events

Defined in `core/events/events.gd`, each in its area's README list:

| Event | Sender | Heard by |
| --- | --- | --- |
| `room_fight_begun(room, seats)` | flow (as a fight seals) | rewards |
| `loot_drop_requested(stack, place, room)` | rewards | items |
| `card_merge_requested(player, card, level)` (command) | hud | rewards |
| `card_merged(player, card, level)`, `card_merge_refused(player, reason)` | rewards | hud, feel |
| `merger_near_changed(player, near)` | rewards | hud |
| `run_finished(outcome)` | flow | run |
| `run_summary_told(rows)` | run | hud |
| `rooms_loot_left(left)` | rewards (chests unopened, notable loot lying, by room) | hud (the Y map's icons) |

### Determinism, snapshots, 1–4 players

- **Every roll** is the run's chance under its own purpose, keyed and counted, so one never shifts another: `loot_drop`, `loot_card` (by room), `staff_roll` (by source), `shop` (by room, as now), `reward` (chests and the start pick, by seat, as now). `LootLean`, `StaffRoll`, `CardLevels` and the merge are pure functions of state.
- **State:** the card budget by room (`cards_due`, `foes_left`), the loot counters, `sigil_given`, a stack's `rolled` and `level`/`levels`, the sigils' new ticks, Spells' relic changes, the tally. All walked by the state tests and snapshotted with no code of their own; Spells' relic changes are set again in the Caster's `rebuild_derived` from the inventory, as health is.
- **Tests that find new content by themselves** cover it: `test_content_determinism.gd` plays every card (levels included, RL6) and enemy; `test_card_rules.gd` plays every card on every carrier; `test_snapshot_game.gd` resumes a wave in every room (the Spellmerger's included).
- **1 to 4 players:** the card budget grows with the players present as the fight seals; chests and the start pick are one a player; altars and drops are first come; merging is each player's own. Nobody waits: no shared menu, no leader, no vote.

## Changes to DESIGN.md (proposed in this PR)

DESIGN.md is changed only with the owner's direction; these lines carry the owner's words of 2026-12-02 and need the owner's approval with this plan.

- **No-waiting rule 3:** "Rewards are rolled per player." becomes "A chest is rolled per player, each player's own pick; loot in the world (foes' drops) is shared, first come: anyone may take any drop, and nobody waits for anyone to take or leave one (the owner, 2026-12-02)."
- **No-waiting rule 4:** "Unpicked rewards carry over as an unspent icon." becomes "An unpicked chest carries over as an unspent icon."
- **What makes it fun, "Meaningful choices":** "every reward is pick 1 of 3 with trade-offs" becomes "a chest is pick 1 of 3 with trade-offs, and coins are spent at altars by type, toward a build; foes' drops lean toward the party's builds (the owner, 2026-12-02)".
- **Build elements:** the Staffs row adds "rolled from the run's seed"; the Spells section adds that two copies of a card merge into a stronger level at a Spellmerger, for coins.

Pillar 2 ("Nobody waits for anybody") and every other no-waiting rule stay as they are.

## Fit with the design

- **Deep spell building:** the lean and the altars let a player build toward something, merging rewards sticking with a card, rolled staffs give new shapes to fill, and card-changing relics push a build one way (relics README: "push a run in a direction").
- **Nobody waits:** drops are first come and offer nothing to choose; chests and the start pick are each player's own; menus (merging, a chest) never pause.
- **Readable chaos:** loot is seen at once, by pillars of light, sound and markers, in whole pixels, every change of look in frames between (Smooth).
- **One game everywhere:** every roll keyed and counted, every new member state, compiling pure.
- **Growing power fantasy:** levels and relics stack up across a run; the start pick gives a run its first direction.
- **Short loops:** the end screen stops nothing; the teleporter is there at once.

## Steps

One PR each, for one fresh session. "Files" are the main ones each step changes; steps that share none may run in parallel.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| RL1 | **Loot easy to see** (Feel and HUD only): the chest a cell across in clear colours, bursting open in frames, a pillar of light with motes, its sound (a recipe in tools/ baked to `.ogg`), an edge marker off-view, the chest icon on the Y map from `rooms_rewards_left`; drops (cards, staffs) with a glint and a short pillar in their kind's colour. No simulation change. | gameplay/feel/reward_items.gd, gameplay/feel/ground_items.gd, hud (markers, map), tools/ sound recipe, audio/ | — | RL2, RL5a |
| RL2 | **Sigils: new conditions** (four to six, open question 5), each a folder with its icons, `WHENS` names and `sigil_holds` lines, their state in the Caster | core/base/sigil_base.gd, gameplay/actor/caster.gd, content/sigils/ | — | RL1, RL3a |
| RL3a | **Drops:** the card budget, `loot_drop`/`loot_card`, `LootLean`, `loot_drop_requested` laid by Items, `room_fight_begun` from Flow, new run stats `loot_cards`, `loot_lean` | gameplay/rewards, core/base/loot_lean.gd, core/base/run_stats.gd, gameplay/items/items.gd, gameplay/flow (one send), core/events | — | RL1, RL2 |
| RL3b | **The switch:** fights' and the reward room's tables gone, chests only in treasure, challenge, boss and secret rooms, tables rebalanced with sigils raised, the first chest's sigil, `rooms_loot_left`; the DESIGN.md lines take effect | content/rewards, content/room_kinds, gameplay/rewards | RL3a | RL5a |
| RL4 | **Coins and altars:** foes' coins raised, the shelf as altars by type (`ShelfAltar`), prices | gameplay/rewards (shop), content/rewards/shelf.tres, core/base, content/enemies (coins) | RL3b | RL5a, RL6a |
| RL5a | **Rolled staffs:** `StaffNumbers` on `ItemStack`, `numbers()` everywhere a staff's numbers are read, `StaffRoll`, `content/staff_rolls/` tiers, names | core/items, gameplay/actor/caster.gd, hud (builder numbers), content/staff_rolls/ | RL2 (shares caster.gd) | RL1, RL3a, RL3b |
| RL5b | **Where staffs come from:** chest lines, the staff altar, elites drop their staff | gameplay/rewards, content/rewards | RL4, RL5a | RL6a |
| RL6a | **Card levels:** `level` and `levels` on stacks, `CardLevels` in the compiler, the builder's and inventory's pips | core/items/item_stack.gd, core/spells (compiler), hud | RL5a (shares item_stack.gd) | RL4, RL5b |
| RL6b | **The Spellmerger:** the room kind and fill `merger`, its place in the kind table, the merge command, its menu and look | content/room_kinds, content/runs/crypt.tres, gameplay/rewards, gameplay/run (kind table), hud, gameplay/feel | RL5b, RL6a | RL8 |
| RL7a | **Relics' engine and the first four:** `CardChange`, `Spells.sense_relics`, new run stats, the relics README's example, Ember Heart, Split Twig, Magpie Pocket, Generous Pouch | core/base/relic_base.gd, core/spells, gameplay/actor/caster.gd, core/base/run_stats.gd, content/relics/ | RL6a, RL5a | RL8, RL9 |
| RL7b | **The rest of the relics** and their chest and altar lines | content/relics/, content/rewards | RL7a, RL6b | RL9 |
| RL8 | **The start pick:** `start.tres`, the start offer at each landing, the `start` staff tier | gameplay/rewards, content/rewards/start.tres, content/staff_rolls/start.tres | RL5b | RL7a, RL9 |
| RL9 | **The run's end:** `RunTally`, `run_finished`, `run_summary_told`, the HUD's panels | gameplay/run, gameplay/flow, hud, core/events | — (any time) | RL1 to RL8 but RL6b's flow and hud files |

The first lane (RL1, RL2, RL3a) runs at once; each later step names what it waits for. Every step's PR comes with its tests (below) and, where it changes what is on screen, its screenshots.

## Tests

- **RL1:** the chest and drop looks are drawn only (`test_sim_rules.gd` names nothing new); a screenshot each of a closed chest, a chest opening (three frames), a drop's pillar, an edge marker, the Y map's icon.
- **RL2:** a test per sigil (`test_<id>.gd` in its folder): holds and does not hold, in a fight; `test_state_declared.gd` and `test_snapshot.gd` for the new ticks.
- **RL3a:** `test_loot.gd`: a fight of N foes with P players drops exactly P cards whatever the order of deaths; adds drop none; the lean prefers the party's element (a measured share over many seeds); two seeds give two drops, one seed the same; a drop is taken by the first seat in a tick; the determinism and snapshot tests.
- **RL3b:** `test_reward_tables.gd` updated; a fight's clear gives no offer; the first chest of a seat has a sigil.
- **RL4:** altars' types hold (every item at a carrier altar is a carrier); prices with `price_scale`.
- **RL5a:** `test_staff_roll.gd`: every rolled number within its range and the budget held over many seeds; a rolled staff casts with its numbers; a snapshot keeps them.
- **RL5b:** an elite's death lays its staff with its cards and sigils; a boss's never.
- **RL6a:** a level 2 bolt's damage is ×1.3; two stacks at different levels never join; `test_card_rules.gd` and `test_content_determinism.gd` at each level.
- **RL6b:** one Spellmerger a biome over many seeds (`test_biome_generator.gd`); a merge takes two copies and the coins and gives one a level up; refused without coins, copies or reach; four players merging in one tick.
- **RL7:** a test per relic in its folder; a card change applies only to the cards it names; a snapshot keeps Spells' relic changes.
- **RL8:** each present seat has a start offer at its landing; a late joiner gets one.
- **RL9:** a run's tally adds up over a scripted run; victory and defeat each tell a summary; the panel stops nothing.

## Open questions for the owner

1. **The reward room** (`reward` kind, each player's pick as the party steps in): drop it from the crypt's kind table, with the Spellmerger in its place (proposed), or keep it as a small chest room?
2. **Secret rooms:** keep a chest there (proposed: a secret room is worth finding), or only treasure, challenge and boss as decided?
3. **The start pick's place:** in the start room as the run begins (proposed, rolled from the run's seed), or at the hub's teleporter before the run (then rolled from the hub's chance, not the run's seed)? And what is on offer: two staffs and a card (proposed), or the player's choice of kind?
4. **What a level does:** one rule a kind (proposed: carriers' damage ×1.3 and ×1.6, modifiers' strength ×1.25 and ×1.5, triggers' and multicasts' mana ×0.85 and ×0.7), or each card its own? Is level 3 the top?
5. **Which new sigil conditions:** all six of the table (on a kill, still, after a dash, full, drained, every beat), or four of them?
6. **The first relics:** the ten proposed, or others? Should any be an active relic (a d-pad use)?
7. **Coins against cards:** should a card a player leaves on the ground be sellable (picked up and sold at an altar), or is a drop only a find?
8. **Merge prices:** proposed 15 coins for level 2 and 40 for level 3, before `price_scale`.
