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
- **Sigils are never seen:** two exist (`content/sigils/`, the inventory menu puts them on a staff), but each line weighs 0.25 against about 11 to 13 for the rest of the clear, treasure and challenge tables.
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

9. **Loot feels and looks impactful, by rarity and level** (the owner's addition of 2026-12-02: "When loot drops, it should feel and look impactful. Depending on rarity and level ofc."): every drop has a rarity tier, and its look and sound scale with it, so a very rare drop is unmistakable across the room and a common one stays quiet.

10. **Bigger biomes, a direct way or a long one** (the owner, 2026-12-02: "Could we add even more rooms to a biome? So players can choose a direct route to the boss or explore a lot of rooms?"): 20 to 28 rooms a biome (the crypt is 12 to 16 today), a direct way of about 5 fights to the boss, many side branches. Exploring pays: treasure rooms, the Spellmerger, shops and richer loot lie off the main way, so the long way trades time and risk for a stronger build. Biome build time at a run's start and memory are measured before it ships.
11. **Layouts: both new ones and repeats** (the owner, 2026-12-02): new crypt fight layouts are drawn, and a layout may repeat in another mirroring once the unique ones run out, so a biome never runs short; never two neighbours alike.
12. **Unvisited rooms are seen, dimmed** (the owner, 2026-12-02): their layout drawn darker and desaturated instead of the void; foes, loot and secret rooms and their hidden ways stay hidden; a whole-pixel, Smooth reveal on first entry. Measured on `tests/benchmark/split_views.gd` before and after; it merges only if frame time holds.

## What the players see

A fight's foes fall and leave coins (taken by walking, shared as now) and, across the fight, about one card for each player, lying where a foe fell, each with a glint and a short pillar of its kind's colour so it is seen across the room. The cards lean toward what the party already holds: a fire build sees more fire, more of the modifiers its carriers want, more copies of its own cards. Anyone may take any of them; a card one player leaves is there for the next. The room's clear itself gives nothing.

Treasure, challenge and boss rooms hold a chest for each player, a cell across, in clear colours, under a pillar of light with motes rising, with a sound as it appears; off-view an edge marker points at it, and the Y map shows its icon in its room. Opened, it bursts open (frames between, whole pixels) and offers its player 1 of 3 rarer things: a rolled staff, a sigil, a relic, a card of a higher level.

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
- **A fight's card budget:** as a fight room's fight begins (Flow's room life seals it one way and wakes its foes; Flow sends a new `room_fight_begun(room, seats)` at that moment, every fight room having one), Rewards keeps the room's card budget: `cards_due = present wizards × loot_cards` (`RunStats` row `loot_cards`, base 1.0, rounded), the wizards standing or down in the room at that tick, **frozen then**: a seat that joins or leaves later changes nothing; and `foes_left`, the room's enemies as filled (`run_room_filled`'s count; an add never counts and never drops). Both are state.
- **Each foe's death rolls once** (purpose `loot_drop`, keyed by room, counted by `_loot_rolls`): it drops `floor(cards_due / foes_left)` cards, and one more with chance `frac(cards_due / foes_left)`; then `foes_left` falls by one and `cards_due` by what it dropped. Drawing without replacement, so the fight gives **exactly** `cards_due` cards whatever its size (a 2-foe room with 4 players: two cards a foe), and the last foes are sure to drop what is left. Every way a foe leaves counts as a death here (killed, fallen into a hole: both are `enemy_died`); a foe that never dies (the room begun anew, the run ended) takes its share with it. A refill (`refill_at`) counts in `foes_left` from the start, since the room's enemies are known as it is filled.
- **Which card** (purpose `loot_card`, keyed by room, counted), after its tier (below, "Rarity tiers"): from that tier's cards of `RewardCards` by weight, `weight = base × (1 + loot_lean × fit)`, where `fit` (0 to 1) is how well the card fits the party now: the share of the party's held cards (every present wizard's staffs and bag, read from their inventories at the drop) that share its element, plus a part for a carrier's wanted modifiers (its kind's), plus a part for a copy of a card held (toward a merge). `loot_lean` is a `RunStats` row (base 2.0), so a relic can sharpen it. "Good": a floor on complexity as the run deepens (`room_levels`), never the dull cards only. A pure function, `LootLean.weigh(cards, held, depth, lean)` in core/base, beside `RewardCards`; it reads no node.
- **Where it lies:** at the foe's death place, through a new event `loot_drop_requested(stack, place, room)` that Items lays as it lays a dropped item (`DROP_STEPS`, the first free way). The same on every machine.
- **Shared, first come** (decision 2): a lying card is any seat's to take with A (Items' `item_take_requested`, the first seat in a tick wins a tie, as now: seats in order, so a true tie in one tick goes to the lower seat, a rare case since takes are a press each). Each card is tinted faintly toward the seat it fits best (Feel, a look only; no one is reserved anything). Nobody is offered anything, so nobody waits for anybody's pick; a player who wants none of it walks on. A card nobody takes lies until its biome ends (a new world or run start clears the ground, as now). At most `LOOT_LYING_MOST` (64) drops lie in a biome; past it the oldest untaken card is gone (a fade in frames, Feel), so the ground's state stays small.
- **The boss** drops no cards (its chest is the reward); an elite drops its staff (below) and counts as a foe for the card budget.
- **Code:** the drop budget and the lean live in a new script of the area, `gameplay/rewards/loot.gd`, called from `rewards.gd`'s handlers (as `reward_roll.gd` is); altars, the merger and the start pick each get their own script too (`altars.gd`, `merger.gd`, `start_pick.gd`), so `rewards.gd` stays the area's entry and its events, and the steps below touch different files.

### Rarity tiers (decision 9)

- **Four tiers:** common, uncommon, rare, very rare (`LootTier.TIERS`, core/items; open question 9). Every item that can drop or lie in a chest has one; coins, keys and potions are common and stay quiet.
- **An item's tier is a pure function of the item,** `LootTier.of(stack) -> int` (core/items), the one place it is worked out:
  - **a card:** its rarity (a new optional `SpellComponent.rarity`; unset, from its complexity: 0–1 common, 2 uncommon, 3 rare, 4 and up very rare), one tier up for each merge level above 1, at most very rare;
  - **a rolled staff:** from its roll's value against its tier's budget (`StaffRoll.value`: the bottom half common, then uncommon, rare, the top twentieth very rare), one tier up with a sigil on it;
  - **a sigil:** its own `SigilBase.tier` (uncommon or rare); **a relic:** its own `RelicBase.tier` (rare or very rare);
  - a premade staff (an elite's, the rack's): from its numbers as a rolled one's.
- **The tier is rolled with the drop:** a fight's card first rolls its tier (purpose `loot_tier`, keyed by room, counted), by the table's tier weights (`LootRules.tier_weights`, a `RunStats` row `loot_luck` shifting them, so a relic may), then its card among that tier's by the lean (`loot_card`). A chest line and an altar spot do the same under their own purposes' keys. **Proposed weights for a fight's card** (open question 9): common 70, uncommon 22, rare 7, very rare 1, so a very rare card falls about once a run for a party of two; deeper rooms shift a few points up (`room_levels`).
- **Told, never re-worked by the view:** Items' view of a lying item (`view_of`, in `ground_item_changed`) and Rewards' offers carry its `tier` as a plain int, so Feel and the HUD draw what the simulation decided.
- **How it lands, by tier** (Feel and the HUD, view only, whole pixels, Smooth: every change in at least 3 frames, no blur or fades; within the motes' and particles' limits, a very rare drop's burst the largest one allowed):

| | Common | Uncommon | Rare | Very rare |
| --- | --- | --- | --- | --- |
| Colour and outline | its own colours, no outline | a 1 px outline in the tier's colour | a 1 px outline and a 1 px glow ring | a 2 px outline, its ring stepping in and out by whole pixels |
| Its drop | a short hop | a hop and one bounce | an arc and two bounces | a high arc, a hang at its top, two bounces |
| Pillar of light | none | 1 cell tall, a few seconds | 3 cells, until taken | 6 cells, until taken, motes rising up it |
| Burst as it lands | none | a few motes | a ring of motes | a ring of motes and a burst of its colour, the most the limits allow |
| Sound | a soft tick | a light chime | its own rising sting | its own big sting, heard from any view on this machine |
| Name label | none | in the tier's colour, near it | in the tier's colour | in the tier's colour, larger |
| Edge marker off-view | no | no | yes | yes, pulsing by whole pixels |
| Y map icon | no | no | yes | yes |
| Flash or shake | no | no | no | a short flash and a small shake for the view that shows it (the screen-shake setting holds) |

  The tier colours (open question 9) come from the palette (docs/STYLE.md), never a player's colour. A chest's look takes the tier of its best choice, so a chest holding a very rare thing bursts open as one. Each tier's sound is a recipe in tools/ baked to `.ogg`, listed in `audio/manifest.json`.

### Chests: fewer, bigger, 1 of 3

- **Only in treasure, challenge and boss rooms** (decision 1), and in secret rooms only if the owner says so (open question 2; until then a secret room's table goes too): those kinds keep their `rewards` table; `fight` and `reward` lose theirs (decision 3; the `reward` kind leaves the crypt's kind table for the Spellmerger, open question 1). `content/rewards/clear.tres` and `reward.tres` go.
- **A chest is the existing `RewardOffer`, one for each player** (rolled per player under `reward`, keyed by seat and counted, as now): a chest is a player's own pick of 1 of 3, so nobody waits for anyone else's choice and nobody takes another's chest. This keeps no-waiting rules 3 and 4 for chests (below, "Changes to DESIGN.md").
- **Rarer things:** the chest tables are rebalanced toward what a fight never drops: a rolled staff (`kind = staff`, a line naming a roll tier, RL5), a sigil (weight raised to a third of the table), a relic (RL7), a level 2 card (RL6), a card from the lean with a higher complexity floor. Coins and potions stay as small lines.
- **A guaranteed early sigil** (decision 7): a chest may come late (a treasure room is in about 9 biomes in 10, and the first chest a seat meets may be the boss's), so the guarantee is the **first altar room's**: every shop's staff and sigil altar has at least one sigil, and the first shop of a run has one for each player (its spots rolled from the sigil lines only), at no more than a card's price. Besides, Rewards keeps a per-seat flag `sigil_given` (state, kept on a rejoin): the first chest offer of a seat that has taken no sigil rolls one choice from the sigil lines only (purpose `reward`, the same key and count).

### Altars: buying toward a build

- **The shop's shelf becomes altars by type** (decision 1): the shop's spots are grouped into altars, each with a type, a `RewardType` row (`CARD_KIND`, `ELEMENT` or `ITEM`, as the reward room's types are today): for example a carrier altar, a modifier and trigger altar, one element's altar, and a staff and sigil altar. Each altar's items are rolled from its type's narrowest level (purpose `shop`, keyed by room, as now), with the build lean for cards, so the party finds what it builds toward.
- **Which altars a shop has** is data: a new `ShelfAltar` list on the shop's table (`content/rewards/shelf.tres`: each altar's type, how many spots, which may roll its element at random), rolled once as the shop opens; the element altar's element leans toward the party's.
- Buying is as now (`shelf_buy_requested`, the first seat in a tick, own coins, `price_scale`); the reroll sign stays. Prices: cards by complexity and level, a rolled staff by its roll's value (`StaffRoll.value`), a sigil and a relic dear.
- The altars' looks (a plinth each with its type's symbol in its colour) are Feel's.

### Rolled staffs

- **The numbers travel with the stack** (core/items): `ItemStack.rolled`, a `StaffNumbers` (slots, max mana, mana regen, cooldown, wind-up, cast delay `first_wait`, spread), null for a premade or content staff. Every reader of a staff's numbers goes through `ItemStack.numbers()` (the rolled ones, else the `StaffBase`'s), so the Caster, the builder, the HUD and the AI see a rolled staff as any. The `StaffBase` stays the look (head, face, cues), picked by the roll.
- **The roll** is a pure function, `StaffRoll.roll(rules, dice) -> ItemStack` in core/items, from a tier's rules (`content/staff_rolls/<tier>.tres`, a `StaffRollRules`: each number's range, a **budget** that trades them off so no staff is best at everything, e.g. more slots buy a longer cooldown, the chance of a card or a sigil on it, the heads it may take, the words for its name). Its dice are the caller's, a purpose a source so no source's roll shifts another's: `staff_roll_chest` (keyed by seat), `staff_roll_shop` (by room), `staff_roll_elite` (by room, counted by the elites filled), `staff_roll_start` (by seat), each counted.
- **Named from its roll:** "Quick Oak Staff", "Heavy Ember Staff", from the rules' words by its strongest numbers, so a player reads what it is for.
- **Sources** (decision 5): a chest line (`kind = staff`, `id` a tier), an altar (the staff and sigil altar), and **an elite drops its staff**: an elite's staff is rolled as the room is filled (Run, `staff_roll_elite`, sent in `run_room_filled` as plain numbers with its elites, so the elite fights with what it will drop), and on its death its staff as it held it (its cards, its sigils) drops from its own `Inventory` by the path coins and keys already take (`Inventory.carried_kept`, `item_drop_requested`, laid by Items), shared as any drop. `loot_drop_requested` is only for what no body holds (a fight's cards). A boss's staffs never drop.
- **Determinism and snapshots:** `StaffNumbers` is plain state (floats and ints made by the roll, never changed after), walked and snapshotted with its stack; the roll reads nothing but its rules and dice.

### Card levels and the Spellmerger

- **A level is the stack's:** a card stack gets `level` (1 to 3), and a staff's slots `levels` beside `cards` (by slot, 1 for an old save's or a premade's). Two stacks of one card at different levels never join: the inventory's counts and stacking key on (id, level), and the spell compile cache and every hash of a staff's cards include `levels`, so a level 2 bolt never reads as a level 1. `ItemStack.copy`, the builder's tiles and the loadouts read it; a loadout or recording with no levels reads as level 1.
- **What a level does** (core/spells, the compiler, pure): a card at level 2 or 3 is compiled with its numbers scaled by its kind's row (`CardLevels.ROWS`: a carrier's damage ×1.3 and ×1.6, a modifier's `behaviour_strength` ×1.25 and ×1.5, an element's status strength and length, a trigger's and a multicast's mana cost ×0.85 and ×0.7), or by the card's own optional `levels` override where the kind's row means nothing for it. A level never changes what a card does, only how much (open question 4).
- **The Spellmerger** (decision 4): a new room kind, `content/room_kinds/spellmerger.tres`, fill `merger` (one more of `RoomKind.FILLS`: `core/base/room_kind.gd`, its README's table; the room opens with `special_room_opened` as a shop does, so Rewards knows where the stone is), no foes, its symbol on the bridge mouths and the Y map, in the crypt's kind table at exactly one a biome, at a middle depth (`KindRule`). Its room has an anvil-like stone at its middle (a prop's look, Feel's).
- **Merging is a command,** `card_merge_requested(player, card, level)` (listed in `InputFrame.COMMAND_NAMES`): the seat's driven standing body in the merger's reach (`MERGER_REACH`) with two copies of `card` at `level` among their own bag and staffs (never another seat's) and `merge_price(level) × price_scale` coins gets one copy at `level + 1` (where the higher-placed copy was: a staff's slot keeps its place), else `card_merge_refused` with the reason. No chance: merging is the same every time.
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

- **Where a stat is read mid-run:** a relic picked up mid-run changes its holder's stats at once; Rewards re-tells them (`run_stats_told`, as now on a change of relics) and an area that keeps a stat for a body hears that (Combat's `max_health_add`), never only `run_stats_ruled` at the run's start.
- **A change that needs the staff** (Patient Root): `CardChange` may name a staff condition (`staff_wind_up_above`), which the compiler checks against the staff it compiles (it has the staff's numbers, `ItemStack.numbers()`).
- **Spells' relic changes** are a state member of Spells (a per-actor list, walked and hashed), set again from the inventory in the Caster's `rebuild_derived` and on every change of its relics bag.
- A relic is found in chests and the staff and sigil altar, never dropped by a foe. RL7a adds the first four's lines to the treasure and boss tables, so they are found from the step that makes them.

### The start pick

- **Where:** the owner said "at the teleporter". The run's seed is dealt at `run_begun`, as the teleporter is used, so an offer made in the hub before it could not come from the run's seed and the run would not replay from its seed alone. **Proposed** (a change of the decision's place, open question 3): the pick lies at each player's landing in the start room, the first thing a player sees through the teleporter, rolled from the run's seed. If the owner keeps it in the hub, it is rolled under a hub purpose keyed by seat and its choice handed to the run in the run's start (`SessionRules`), and nothing else below changes.
- **What:** each seat with a wizard gets a start offer (a `RewardOffer` from `content/rewards/start.tres`, purpose `reward`, keyed by seat and counted), drawn as a small open chest: three choices, each a rolled staff of the `start` tier (`staff_roll_start`) or a starting card, so a pick may be three staffs, three cards or a mix, as the table's weights fall (the owner's "1 of 3 starting staffs or a starting card"; open question 3 asks whether to fix the mix instead). Not picked, it waits as an unspent icon, as a chest does. It is a pick of 1 of 3, the player's own; the others walk off whenever they like (nobody waits). A late joiner gets theirs as they land.
- Each player still starts with Play's dash and bolt as now.

### The run's end

- **A tally** (gameplay/run, `RunTally`, state, hashed and snapshotted): for each seat, foes downed, damage dealt and taken, coins gathered and spent, cards picked up, merges, rooms cleared, times downed; and for the run its seed, biome, time in ticks and outcome. Counted from events the run already hears (`enemy_died`, `item_picked_up`, `room_cleared`, `player_downed`, `damage_dealt`, `actor_hurt`): fixed-size counters by seat, added to, never allocated per hit. "The best of the party's" is worked out once, at the end.
- **The end:** Flow sends a new `run_outcome_reached(victory: bool)` as the portal home is taken or the last wizard is down; Run, the sender the existing `run_ended(victory)` already names, sends `run_ended` and then `run_summary_told(rows)` with plain values; back in the hub the HUD shows each player a panel over their own view (victory or defeat, the run's stats, the best of the party's), closed by that player's A, or by anyone stepping on the teleporter. A panel stops nothing (the hub plays on), so death to a new run stays under 3 seconds.

### Bigger biomes (decision 10)

- **The crypt's numbers** (`content/runs/crypt.tres`, `MapRules`): `rooms_min` 20, `rooms_max` 28 (from 12 and 16), `fights_on_way` 5 (from 4), more branching in its map style (open question 10). The boss gate already waits only for wizards in sealed fights (connected-biomes decision 25), so the direct way's rule does not change: a party may go for the boss after five fights while every side room stays unvisited.
- **Off the way:** a new `KindRule.off_way` (generator engine work, `gameplay/run/biome_generator.gd`): a kind with it is placed only in rooms off the way to the boss, at least `off_way_least` bridges from it (1 by default). The crypt sets it on treasure, the Spellmerger, the shop and the challenge room. Fights off the way are richer: a map number, `MapRules.off_way_loot` (1.5), multiplies a side fight's card budget and shifts its tier weights a step (`run_room_filled` carries the room's loot scale as a plain number; Rewards reads it for the budget).
- **More rooms, same rules:** depth, scaling, elites (from 3 bridges deep), the treasure keys and secret ways all work from the map as made; `rule_problems` checks the off-way rule over many seeds.
- **Measured before it ships:** biome build time at a run's start (`BiomeGenerator.generate` and the world's laying, with `ATTEMPTS` retries) and memory (the rooms' layers, cover and mist state) at 12–16 and at 20–28 rooms, on desktop and the web build, numbers in the PR; a run's start must stay within the death-to-new-run budget (under 3 s, DESIGN.md "Short loops"). Snapshot size is measured too, since every room's state is in it.

### Layouts that repeat (decision 11)

- **The rule changes** from "a template once per biome" (gameplay/run/README.md, "Rules every map keeps") to "**unique first, then mirrored repeats, never two neighbours alike**": the generator places every template it can once; when the room count wants more, it reuses a template in a mirroring that template has not yet had in this biome (`BiomeMap` already keeps each room's mirroring), and never in a room joined by a bridge, a seam or a rune to a room of the same template. A template with every mirroring used is out. `rule_problems` names a repeat placed while a unique template was free, a repeat in a mirroring already used, and two neighbours alike.
- **New crypt fight layouts** (16 arenas today): drawn as rooms are (content/rooms/crypt, the room editor's stand-ins, docs/STYLE.md), enough that most biomes of 20–28 rooms need few repeats (open question 11: how many). Each is its own step's content, one or a few a PR, as the crypt rework drew them.

### Unvisited rooms seen, dimmed (decision 12)

- **Feel only, view only:** the void's dark over an unvisited room (`gameplay/feel/unseen_dark.gd`, `unseen_rooms.gd`) becomes a dim: the room's floor, walls and props drawn darker and desaturated, in whole pixels, by the palette's dark ramp (docs/STYLE.md), no blur. What stays hidden is unchanged: foes and standing bodies (`unseen_standing.gd`), lying loot and chests, and secret rooms and their hidden ways (`unseen_mask.gd` keeps masking them as the void). The map reveal (CB9) is untouched: what the party has seen is still the simulation's.
- **The reveal on first entry** is Smooth: the dim lifts in at least 3 stepped frames from the doorway, by whole pixels, as the dark's dither does today.
- **Why it was hidden:** the owner hid unvisited rooms on 2026-11-21 for performance, before out-of-view culling existed (per-room batches and per-view culling, connected-biomes, the owner's decision of 2026-11-20). So the step measures `tests/benchmark/split_views.gd` (under the shared bench lock) before and after, in 1 to 4 views, and merges only if frame time holds.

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
| `run_summary_told(rows)` | run | hud |
| the existing `rooms_rewards_left(left, again)` | rewards (chests unopened, by room; unchanged) | feel (the done look, as now), hud (the Y map's chest icon, RL1) |

Notable lying loot (a card, a staff, a sigil, a relic) is Items', told by the existing `ground_item_changed`; Feel and the HUD draw its pillar, its edge marker and its Y map icon from that, so no new event is needed and Rewards never reports the ground.

### Determinism, snapshots, 1–4 players

- **Every roll** is the run's chance under its own purpose, keyed and counted, so one never shifts another: `loot_drop`, `loot_tier`, `loot_card` (by room), `staff_roll_chest`, `staff_roll_shop`, `staff_roll_elite`, `staff_roll_start` (one a source), `shop` (by room, as now), `reward` (chests and the start pick, by seat, as now). `LootLean`, `StaffRoll`, `CardLevels` and the merge are pure functions of state.
- **State:** the card budget by room (`cards_due`, `foes_left`), the loot counters, `sigil_given`, a stack's `rolled` and `level`/`levels`, the sigils' new ticks, Spells' relic changes, the tally. All walked by the state tests and snapshotted with no code of their own; Spells' relic changes are set again in the Caster's `rebuild_derived` from the inventory, as health is.
- **Tests that find new content by themselves** cover it: `test_content_determinism.gd` plays every card (levels included, RL6) and enemy; `test_card_rules.gd` plays every card on every carrier; `test_snapshot_game.gd` resumes a wave in every room (the Spellmerger's included).
- **1 to 4 players:** the card budget grows with the players present as the fight seals; chests and the start pick are one a player; altars and drops are first come; merging is each player's own. Nobody waits: no shared menu, no leader, no vote.

## Changes to DESIGN.md (proposed in this PR)

DESIGN.md is changed only with the owner's direction; these five lines carry the owner's decision of 2026-12-02 (shared, first-come loot is the decision itself; the owner's words quoted are its reason) and need the owner's approval with this plan.

- **No-waiting rule 3:** "Rewards are rolled per player." becomes "A chest is rolled per player, each player's own pick; loot in the world (foes' drops) is shared, first come: anyone may take any drop, and nobody waits for anyone to take or leave one (the owner, 2026-12-02)."
- **No-waiting rule 4:** "Unpicked rewards carry over as an unspent icon." becomes "An unpicked chest carries over as an unspent icon." (A chest and the start pick are the only offers left; a drop is no offer.)
- **What makes it fun, "Meaningful choices":** "every reward is pick 1 of 3 with trade-offs" becomes "a chest is pick 1 of 3 with trade-offs, and coins are spent at altars by type, toward a build; foes' drops lean toward the party's builds (the owner, 2026-12-02)".
- **Build elements, the Staffs row:** adds "rolled from the run's seed".
- **Build elements, the Spells row:** adds that two copies of a card merge into a stronger level at a Spellmerger, for coins.

Pillar 2 ("Nobody waits for anybody") and every other no-waiting rule stay as they are.

## Fit with the design

- **Deep spell building:** the lean and the altars let a player build toward something, merging rewards sticking with a card, rolled staffs give new shapes to fill, and card-changing relics push a build one way (relics README: "push a run in a direction").
- **Nobody waits:** drops are first come and offer nothing to choose; chests and the start pick are each player's own; menus (merging, a chest) never pause.
- **Readable chaos:** loot is seen at once, by pillars of light, sound and markers, in whole pixels, every change of look in frames between (Smooth).
- **One game everywhere:** every roll keyed and counted under a purpose of its own, every new member state, compiling pure.
- **Growing power fantasy:** levels and relics stack up across a run; the start pick gives a run its first direction.
- **Short loops:** the end screen stops nothing; the teleporter is there at once.

## Steps

One PR each, for one fresh session. "Files" are the main ones each step changes; steps that share none may run in parallel.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| RL1 | **Loot easy to see, by tier:** `LootTier` (cards, sigils, relics; `SpellComponent.rarity`, `SigilBase.tier`, `RelicBase.tier`) and the `tier` in Items' and Rewards' views (read-only of state); the rest Feel and HUD: the tiers' looks and sounds (table above), the chest a cell across in clear colours, bursting open in frames, a pillar of light with motes, its sound (a recipe in tools/ baked to `.ogg`), an edge marker off-view, the chest icon on the Y map from the existing `rooms_rewards_left`; lying notable items (cards, staffs, sigils, relics) with a glint, a short pillar in their kind's colour, an edge marker and a Y map icon from the existing `ground_item_changed`. No simulation change. | core/items/loot_tier.gd, core/base (the three `tier`/`rarity` fields), gameplay/items/items.gd (`view_of`), gameplay/feel/reward_items.gd, gameplay/feel/ground_items.gd, hud/panels (a new `loot_markers.gd`, the Y map's panel), tools/ sound recipes, audio/ | — | RL2 |
| RL2 | **Sigils: new conditions** (four to six, open question 5), each a folder with its icons, `WHENS` names and `sigil_holds` lines, their state in the Caster | gameplay/actor/caster.gd, content/sigils/ (the new folders) | RL1 (sigil_base.gd) | RL3a |
| RL3a | **Drops:** the card budget, `loot_drop`/`loot_tier`/`loot_card`, `LootRules` tier weights, run stat `loot_luck`, `LootLean`, the lying cap, `loot_drop_requested` laid by Items, `room_fight_begun` from Flow, run stats `loot_cards`, `loot_lean` | gameplay/rewards (`rewards.gd`, new `loot.gd`), core/base/loot_lean.gd, core/base/run_stats.gd, gameplay/items/items.gd, gameplay/flow (one send), core/events/events.gd | RL1 (items.gd) | RL2 |
| RL3b | **The switch:** the fight's and the reward room's tables gone, chests only in treasure, challenge and boss rooms (secret as the owner answers), tables rebalanced with sigils raised, the first chest's sigil; the DESIGN.md lines take effect | content/rewards, content/room_kinds, content/runs/crypt.tres, gameplay/rewards/rewards.gd | RL3a | RL5a |
| RL4 | **Coins and altars:** foes' coins raised, the shelf as altars by type (`ShelfAltar`), the first shop's sigils, prices | gameplay/rewards (`rewards.gd`, new `altars.gd`), content/rewards/shelf.tres, core/base/shelf_altar.gd, content/enemies (coins) | RL3b | RL5a, RL6a |
| RL5a | **Rolled staffs:** `StaffNumbers` on `ItemStack`, `numbers()` everywhere a staff's numbers are read, `StaffRoll` and its value, a staff's tier in `LootTier`, `content/staff_rolls/` tiers, names | core/items, gameplay/actor/caster.gd, hud/builder (numbers), content/staff_rolls/ | RL1 (loot_tier.gd), RL2 (caster.gd) | RL3a, RL3b, RL4 |
| RL5b | **Where staffs come from:** chest lines, the staff altar, elites' staffs rolled at fill and dropped from their inventory | gameplay/rewards, content/rewards, gameplay/run/run.gd (elites at fill), core/events/events.gd (`run_room_filled`) | RL4, RL5a | RL6a |
| RL6a | **Card levels:** `level` and `levels` on stacks, stacking by (id, level), a level's tier step in `LootTier`, `CardLevels` in the compiler and its cache, the builder's and inventory's pips | core/items/item_stack.gd, core/spells (compiler), hud/builder, hud/inventory | RL5a (item_stack.gd, hud/builder) | RL4, RL5b |
| RL6b | **The Spellmerger:** the room kind and fill `merger`, one a biome in the kind table, the merge command, its menu and look | core/base/room_kind.gd, content/room_kinds, content/runs/crypt.tres, gameplay/rewards (`rewards.gd`, new `merger.gd`), gameplay/run (kind table), hud (a new merge panel), gameplay/feel, core/events/events.gd | RL5b, RL6a | RL7a |
| RL7a | **Relics' engine and the first four:** `CardChange`, Spells' relic changes, new run stats, the relics README's example, Ember Heart, Split Twig, Magpie Pocket, Generous Pouch, their treasure and boss lines | core/base/relic_base.gd, core/spells, gameplay/actor/caster.gd, core/base/run_stats.gd, content/relics/, content/rewards (treasure, boss) | RL3b, RL5a, RL6a | RL6b |
| RL7b | **The rest of the relics** and their chest and altar lines | content/relics/, content/rewards | RL4, RL7a | RL8, RL9 |
| RL8 | **The start pick:** `start.tres`, the start offer at each landing, the `start` staff tier | gameplay/rewards (`rewards.gd`, new `start_pick.gd`), content/rewards/start.tres, content/staff_rolls/start.tres | RL6b (rewards.gd) | RL7b, RL9 |
| RL9 | **The run's end:** `RunTally`, `run_outcome_reached`, `run_ended`, `run_summary_told`, the HUD's panels | gameplay/run, gameplay/flow, hud (a new end panel), core/events/events.gd | RL6b (events.gd, flow) | RL7b, RL8 |
| RL10 | **Unvisited rooms dimmed** (Feel only): the dim in place of the void, the hidden things still hidden, the reveal in frames, `split_views.gd` measured before and after | gameplay/feel/unseen_dark.gd, gameplay/feel/unseen_rooms.gd | — (any time) | all (no other step touches its files) |
| RL11 | **Layouts repeat:** unique first, then mirrored repeats, never two neighbours alike; `rule_problems` and the generator's tests | gameplay/run/biome_generator.gd, gameplay/run/README.md, tests/gameplay/run/test_biome_generator.gd | — | RL1 to RL5b, RL10 |
| RL12 | **Bigger biomes:** the crypt to 20–28 rooms and 5 fights on the way, `KindRule.off_way`, richer side fights, build time, memory and snapshot size measured | content/runs/crypt.tres, core/base/kind_rule.gd, core/base/map_rules.gd, gameplay/run/biome_generator.gd, gameplay/rewards/loot.gd | RL11 (biome_generator.gd), RL6b (crypt.tres, the Spellmerger to place), RL3a (loot.gd) | RL7b, RL10 |
| RL13 | **New crypt fight layouts**, one or a few a PR (open question 11) | content/rooms/crypt/ (new rooms only) | — (any time; RL12 is measured with them) | all |

RL10, RL11 and RL13 may start at once, beside anything. RL1 comes first among the loot steps (its `LootTier` and the tier in the views are what every later step's drops carry); then RL2 and RL3a run at once; each later step names what it waits for. `gameplay/rewards/rewards.gd` (the area's entry and its events) is touched by RL3a, RL3b, RL4, RL5b, RL6b and RL8, which therefore run one after another; each puts its own logic in its own new script. Every step's PR comes with its tests (below) and, where it changes what is on screen, its screenshots.

## Tests

- **RL1:** `test_loot_tier.gd`: each card's, sigil's and relic's tier as the rules say, a level's step, never above very rare; Items' view carries it; the looks are drawn only (`test_sim_rules.gd` names nothing new); a screenshot each of a closed chest, a chest opening (three frames), a drop of each tier landing (its frames), an edge marker, the Y map's icon.
- **RL2:** a test per sigil (`test_<id>.gd` in its folder): holds and does not hold, in a fight; `test_state_declared.gd` and `test_snapshot.gd` for the new ticks.
- **RL3a:** `test_loot.gd`: the tiers fall by their weights (a measured share over many seeds) and a card is of the tier rolled; a fight of N foes with P players drops exactly P cards whatever the order of deaths; adds drop none; the lean prefers the party's element (a measured share over many seeds); two seeds give two drops, one seed the same; a drop is taken by the first seat in a tick; the determinism and snapshot tests.
- **RL3b:** `test_reward_tables.gd` updated; a fight's clear gives no offer; the first chest of a seat has a sigil.
- **RL4:** altars' types hold (every item at a carrier altar is a carrier); prices with `price_scale`.
- **RL5a:** `test_staff_roll.gd`: every rolled number within its range and the budget held over many seeds; a rolled staff casts with its numbers; a snapshot keeps them.
- **RL5b:** an elite's death lays its staff with its cards and sigils; a boss's never.
- **RL6a:** a level 2 bolt's damage is ×1.3; two stacks at different levels never join; `test_card_rules.gd` and `test_content_determinism.gd` at each level.
- **RL6b:** one Spellmerger a biome over many seeds (`test_biome_generator.gd`); a merge takes two copies and the coins and gives one a level up; refused without coins, copies or reach; four players merging in one tick.
- **RL7:** a test per relic in its folder; a card change applies only to the cards it names; a snapshot keeps Spells' relic changes.
- **RL8:** each present seat has a start offer at its landing; a late joiner gets one.
- **RL9:** a run's tally adds up over a scripted run; victory and defeat each tell a summary; the panel stops nothing.
- **RL10:** `split_views.gd`'s frame times before and after, in the PR; screenshots of a dimmed room beside a visited one, a hidden secret room's wall staying void, the reveal's frames; `test_sim_rules.gd` names nothing new.
- **RL11:** over many seeds of a made-up biome with few templates: every template used once before any repeat, no repeat in a used mirroring, no two neighbours alike, never "not made" for want of templates.
- **RL12:** over many seeds, 20–28 rooms, 5 fights on the way, every off-way kind off the way; a side fight's card budget scaled; build time, memory and snapshot size in the PR.
- **RL13:** each new room's own validation (its sockets, zones, kinds) as the crypt rework's rooms; `test_snapshot_game.gd` plays a wave in it.

## Open questions for the owner

1. **The reward room** (`reward` kind, each player's pick as the party steps in): drop it from the crypt's kind table, with the Spellmerger in its place (proposed), or keep it as a small chest room?
2. **Secret rooms:** add a chest there (a secret room is worth finding), or only treasure, challenge and boss as decided (the plan's default until answered)?
3. **The start pick's place:** you said "at the teleporter". Proposed instead: at each player's landing in the start room, so it is rolled from the run's seed and the run replays from its seed alone. Or keep it at the hub's teleporter (rolled under a hub purpose, handed to the run in its start rules)? And the mix: three choices each a staff or a card by the table's weights (proposed), or always staffs with a card as one choice?
4. **What a level does:** one rule a kind (proposed: carriers' damage ×1.3 and ×1.6, modifiers' strength ×1.25 and ×1.5, triggers' and multicasts' mana ×0.85 and ×0.7), or each card its own? Is level 3 the top?
5. **Which new sigil conditions:** all six of the table (on a kill, still, after a dash, full, drained, every beat), or four of them?
6. **The first relics:** the ten proposed, or others? Should any be an active relic (a d-pad use)?
7. **Coins against cards:** should a card a player leaves on the ground be sellable (picked up and sold at an altar), or is a drop only a find?
8. **Merge prices:** proposed 15 coins for level 2 and 40 for level 3, before `price_scale` (RL6b's numbers; the coins foes carry and the altars' prices are set from play in RL4).
9. **Rarity tiers** (your addition of 2026-12-02): the four tiers (common, uncommon, rare, very rare), their colours from the palette, and a fight's card chances (proposed 70 / 22 / 7 / 1, about one very rare card a run for two players; a chest's lines one tier richer)? Should the very rare flash and shake be there at all, or only its sound and pillar?
10. **Bigger biomes:** 20–28 rooms with 5 fights on the way; which kinds go off the way (proposed: treasure, the Spellmerger, the shop, the challenge room), and how much richer a side fight is (proposed: 1.5× the cards and a tier step)?
11. **New crypt layouts:** how many to draw (proposed: 8 more, 24 in all, so a biome of up to 24 rooms needs no repeat and 28 needs at most four)?
