# Meta progression: runedust, blueprints, a hub that grows

**Status (2026-12-15): a plan, awaiting the owner's approval.** Planned with the owner on 2026-12-15: the request and six answers ("Owner decisions"), then the plan's open questions answered the same day, in four rounds, and a fifth for development ("The owner's answers"). Nothing is built until the owner approves it. Phase MP. It is M5 of [docs/PLAN.md](../PLAN.md) ("Meta-progression: hub, unlocks, saving; runs give lasting progression"), the area `gameplay/progression` ([gameplay/progression/README.md](../../gameplay/progression/README.md): "Hub, unlocks, currency and the codex"), built on the hooks the earlier plans left for it: run generation's RG6 (`RunRuleChange`, `RunUnlocks`), the save slots (`core/save`), the open world's first unlock (OW12, decision 18: `world_lower_vaults`), the run loop's run stats (`RunStats`) and the hub awakening's "Start small, grow later" (islets joined by bridges of runes). The DESIGN.md lines it changes are proposed in the same PR ("Changes to DESIGN.md").

## What the owner asked (2026-12-15)

> "let's begin designing a meta progression system! Let's keep it pretty simple at first, but easily expandable."

## Owner decisions (2026-12-15)

The owner's answers in the question selector, the same day:

1. **Earning is hybrid.** Deeds in a run (down a boss, find a reaction, win with four players...) unlock things, and a hub currency earned every run pays for hub growth and upgrades. (Answers 25 to 28: the currency is picked up in runs, from the Rune Hollow's shrine and bosses' and mini bosses' piles, and paid by the codex's milestones; nothing for a room or a win.)
2. **What unlocks give:** hub growth (the island grows by islets joined by rune bridges, as in [hub-awakening.md](hub-awakening.md)'s growth mockups), and, in the owner's words: "More cards, relics and sigils can be unlocked when blueprints are found. Base stats can be increased at a tome. More cards to the starter builds at the armory. More starting gold. More enemy gold drop. Cards have a higher chance of dropping a tier higher. More health pickups can drop."
3. **Power:** small permanent boosts are allowed, not only variety.
4. **The start pool:** a new save starts with a core set of cards, relics and sigils; the rest are unlocked. The hub's cheat code (`allcards`) still gives everything.
5. **Also in the first plan:** rescued hub folk (characters found in runs move into the hub, each opening a place on a new islet: the tome, a blueprint table, ...); codex rewards (a codex records each reaction, combo and foe the first time; filling parts pays currency or blueprints); pacts (optional harder run settings chosen in the hub, each paying more currency); run perks (a free altar reroll, a cheaper Spellmerger merge, a faster co-op revive, a key at the start). (Answer 25 narrows the pacts' currency: a pact makes the run's Runedust piles richer; answers 19 and 28: a codex milestone pays Runedust only, never a blueprint.)
6. **Blueprints** are found in a run and kept even if the run is lost, but the card, relic or sigil only unlocks once it is built at the hub with the currency.

## The owner's answers (2026-12-15)

To the plan's open questions, the same day (the question selector, through the orchestrator):

7. **The currency is Runedust.**
8. **Older saves get nothing:** a save from before meta progression starts it from zero, with no grant.
9. **Online guests gain nothing:** only the host's save progresses.
10. **Anyone buys:** every seat in the hub, a guest's online too, may spend the host's runedust.
11. **A small core:** a new save has only the starter builds' cards, 2 relics and 2 sigils; the rest starts locked.
12. **Pacts:** any seat toggles one at the pact stone, and stepping into the circle is consent (the door rule).
13. **Perks are unlocks in groups**, in the owner's words: "These are unlocks instead. But only one per group can be selected at once." The example groups, kept: **Greed** (an altar reroll free, cheaper Spellmerger merges, items sold for more), **Grit** (a faster co-op revive, an extra health pickup each biome, a small shield at the start), **Pathfinder** (a key at the start, special rooms seen on the map, a bonus chest in the first treasure room).
14. **Islets are raised by the rescue**, in the owner's words: "Rescue raises it. But the first time a player needs to interact, to raise it in a cool animation." No runedust: a rescue makes the islet ready, and a player's first interaction with it in the hub raises it.
15. ~~Blueprints drop from chests only.~~ Taken back the same day (answer 19).
16. ~~The pace: about 20 runs for an average party to own everything.~~ Eased the same day (answer 24): a slower pace today, rising as bosses are added.
17. **A quit run pays what was earned so far.** (With answer 25, whatever Runedust was taken is the save's at once, so a quit keeps it all.)
18. **A run with a dev command pays nothing and does no deeds** (the orchestrator's technical decision, as the plan recommended).

The second round, the same day:

19. **Blueprints drop from bosses and mini bosses,** not chests, in the owner's words: "I actually take my answer from previously back. Blueprints should drop from bosses and mini bosses. To increase blueprint drops, we should instead focus on adding more of those (which will come naturally in the future)".
20. **The core set's relics are Ember Ward and Splitting Seed.**
21. **Perks:** one active perk per group for the whole party, set by any seat, the last change winning.
22. **Pacts stack:** any number on at once, their bonuses added.

The third round, the same day:

23. **Elites are mini bosses, rarely:** an elite drops a blueprint at a small chance, in its own data.
24. **A boss drops 2 blueprints and a mini boss 1.** The owner accepts a slower pace today, which rises as bosses are added.
25. **Runedust is a choice, never automatic**, in the owner's words: "Collecting rune dust should not happen automatically. It should be a collectible. And the player should have to choose it over other rewards. Does he want to be stronger in the current run or use it to enhance future runs". No payout per room, boss or win: Runedust is taken in a run, and taking it always costs something of that run. (Answer 26 adds bosses' and mini bosses' piles, whose cost is the fight.)

The fourth round, the same day:

26. **Where Runedust comes from**, in the owner's words: "A new room type with rune dust as a reward. Also bosses and mini bosses will still drop runedust". No pile in chests and no rune well: a room kind of its own, and bosses and mini bosses.
27. **Runedust taken is kept when the run is lost.**
28. **The codex's milestones pay a little Runedust** (the owner chose this over unlocks).

For development, the same day:

29. **A fully unlocked save from the main menu**, in the owner's words: "I need a way to unlock everything during development. The allcards cheatcode should probably just do that", then, offered a choice between the cheat code unlocking everything for a session or writing it into the save: "Maybe just make it a main menu entry instead. It creates a fully unlocked save and start the game from that".

## What the players see

- **Power now, or Runedust for later.** Once or twice a biome, a side room off the way, the **Rune Hollow**, glows behind a sealed door: a hard fight of elites, and at its end a shrine where each player picks for themselves **Runedust or a power reward**. Bosses and mini bosses also drop a pile of Runedust where they fall, beside their blueprints. Whatever a player takes is the party's and the save's at once, kept even if the run is lost. The run-end screen adds one line: the Runedust taken, and any blueprint found, folk rescued or deed done, each with its icon.
- **Blueprints are trophies.** A boss or a mini boss going down (and, rarely, an elite) drops **blueprints** where it falls: rolled sheets of light each in the tier colour of what it draws (a card, a relic, a sigil not yet unlocked). Taken by anyone, each is the save's at once ("Blueprint kept"), whatever happens to the run.
- **Folk are found.** A caged living staff sits in a special room (the first in the first biome's boss room). A wizard's spell striking the cage free sends it up in a beam: "See you at the Landing!"
- **The hub grows.** Back at the Landing, a rescued folk waits at the island's coast beside a dark rune. The first player to press A there **raises its islet**: the islet climbs out of the void, its bridge of runes lighting one glyph after another toward the coast, the folk crossing to its place. On each islet a rescued folk keeps a place: the **blueprint table** (blueprints built into unlocks), the **tome** (base stats), the **pact stone** (harder runs with richer Runedust offers), the **codex** (what the party has found), the **perk satchel** (the party's perks). The first island stays as it is: the circle, the Armory, the campfire, the altar, the training ring and the Runekeeper.
- **New things come into runs.** A card built at the blueprint table can drop from the next run on; a tome rank makes every wizard a little sturdier; the Armory's starter builds get an extra card each.
- **Nothing is in the way.** Death to a new run stays about 3 seconds: every new place is on an islet off the first island, and the circle and the spawns do not move ("Short loops", docs/DESIGN.md).

## What is there (main, 2026-12-15)

- **The save** (`core/save`): three slots, each one `SaveFile` (a ConfigFile): flags (`has_flag`, `set_flag`, `flags_among`), the slot card's stats (`record_run`, playtime). The HUD's save keeper (`hud/panels/save_keeper.gd`) is the one writer during play, outside the simulation: it hears `run_summary_told` and `unlock_gained` after the steps and writes them, never while a replay plays (so a guest's machine, which plays the host's live replay, writes nothing).
- **The run's unlocks** (RG6): `RunUnlocks` (core/sim), at most 64 flags of 48 characters, worked out from the host's save (`Run.unlocks_now`: only the flags some `RunRuleChange` names, `RunDefinition.flags()`), carried in the replay's header (format 28 today; a replay of another format is refused), read as `Sim.unlocks`. **A recording starts at the hub** (`Flow._return_to_hub`: `frames.restart`); a run from the circle starts inside the hub's recording (`_start_run_from_stone`: `start_run`, then `Tick.begin_run`), so it takes the header's unlocks, the save as the hub started. A `RunRuleChange` (core/base, in `RunDefinition.changes`) changes one number of the run when its flag is set.
- **The party into a run** is simulation state: Flow builds it from the hub (`Armory.party`) and hands it to `start_run(seat, party)`. This plan hands the hub's meta the same way.
- **The first unlock** (OW12, decision 18): `world_lower_vaults`, sent by the Run area once both bosses of a world of two are down, written by the save keeper; the next run's world holds one more biome.
- **Run stats** (`RunStats.ROWS`, each player's, the Rewards area's): `reward_choices`, `start_coins`, `price_scale`, `map_reveal`, `secret_sense`, `fountain_pool`, `start_reward_rerolls`, `loot_cards`, `loot_lean`, `loot_luck`. Relics and rule changes change them.
- **Session rules** (`SessionRules`, in the header): the bags' sizes and `relic_slots` (2, up to 10), each named there as "meta progression's hook".
- **The pools, by site:** foes' cards (`RewardCards.gather`, every card the registry has; `RunContent` holds the cards); chest tables (`content/rewards/*.tres`) naming relics and sigils line by line; staff rolls' own lists of cards and sigils (`content/staff_rolls/*.tres`); every relic gathered from the registry in `gameplay/rewards/rewards.gd`; sigils gathered in the inventory (`gameplay/actor/inventory.gd`); the bots' shopping (`bench/bots/bot_shop.gd`). Loot tiers are five (`LootTier`). Coins come from foes (`EnemyBase.coins`, `coin_drop_chance`); potions only from chests and altars: no foe drops health today.
- **The run's tally** (`RunTally`, gameplay/run): per seat foes, damage, coins, cards, merges, rooms, times downed; the run's seed, outcome and time. No bosses, reactions or builds counted.
- **The starter builds' cards** (`content/starter_builds`): `dash`, `shield`, `swing`, `slam`, `fire`, `bolt`, `zap`, `rune` (8 of the 87 cards); the Warden's Haunt staff carries the sigil `staff_souls`.
- **The hub** (hub awakening, built): a small island in a deep void; the Runekeeper, the great rune circle, the Armory, the training ring, the campfire, the altar; the island's shape (`content/rooms/hub/hub.shape.json`) already takes several outlines; growth by islets was chosen (its answer 23) and left to M5. The cheat code (`hud/widgets/cheat_code.gd`, `allcards`) gives every card in the hub, never in a run (RL8).
- **The progression area** (`gameplay/progression`): empty; its events are defined (`unlock_gained(unlock_id)`, `currency_changed(currency_id, amount)`), and it listens to `run_ended`.

## What changes for existing features

| Feature | Today | After the plan | Step |
| --- | --- | --- | --- |
| `SaveFile` | flags, a slot's stats, playtime | **kept**, and a `[meta]` section: runedust, entries built and their ranks, deeds done, blueprints found, folk rescued, islets raised, the codex's seen ids and milestones reached, the save's meta version. A save with no section reads as a new one's (answer 8: no grant) | MP1 |
| `RunUnlocks` and the header | up to 64 flags | **kept** as the flags; **beside it** `RunMeta` (core/sim): the save's meta as the hub takes it, in the header; the format grows by one (older replays refused, as at every format change) | MP3a |
| A run from the circle | takes the hub's header | **kept**, and also takes the hub's meta state as it stands (purchases, pacts, perks), handed by Flow with the party | MP3a |
| `Run.unlocks_now` | the flags rule changes name | **kept**, and `meta_now` beside it, the frames service's meta source | MP3a |
| Every card, relic and sigil in every run | all of them | **changed:** only the unlocked ones enter any roll site (foes' cards, chest and altar lines, staff rolls, relic and sigil gathers, elites' staffs, bots), through one shared predicate; a new save has the starter builds' cards, 2 relics and 2 sigils | MP4 |
| The cheat code | every card in the hub | **kept**, everything, locked or not, hub only; it unlocks nothing (answer 29: the unlocked save does) | — |
| The main menu (`hud/menus/main_menu`) and the save picker | Play, Host, Join; three slots | **kept**, and an entry **Unlocked save**: a slot chosen, a fully unlocked save written to it, the game started from it (answer 29) | MP4b |
| Starter builds | fixed | **kept**, and each lists its own rank cards, which the Armory's ranks add to its bag | MP11 |
| `RunStats.ROWS` | 10 rows | **kept**; **new:** `coin_drop_scale`, `heal_drop` (MP6); `merge_price_scale`, `sell_scale`, `revive_scale`, `biome_heals`, `start_barrier`, `start_keys`, `special_reveal`, `first_treasure_bonus` (MP14) | MP6, MP14 |
| Foes' drops | coins, cards, keys | **kept**, and a small healing potion at the `heal_drop` chance (0 by default: nothing changes until a rank is built) | MP6 |
| `unlock_gained(unlock_id)` | the world's biome (a save flag) | **kept** for flags; a deed done is told as `deed_done(id)` and recorded in `[meta]`, carried by `RunMeta` (a bare flag would never reach a run: `unlocks_now` carries only flags a rule change names) | MP5 |
| `currency_changed(currency_id, amount)` | defined, unused | **used** by Progression with `&"runedust"` and the change (a payment's minus, a pile taken's plus); the save keeper adds it | MP5b, MP6 |
| The run-end screen (`hud/panels/end`) | the run's stats | **kept**, and the Runedust taken and the finds | MP5 |
| Room kinds (`content/room_kinds/`) | fights, boss, shop, fountain, treasure, secret, lair, challenge, Spellmerger, puzzle | **kept**, and a new kind, the **Rune Hollow** (`rune_hollow`): a sealed elite trial off the way, its shrine each seat's pick of Runedust or a power reward; a line in each biome's kind table (`content/runs/crypt.tres`, as every kind joins a run) and crypt templates that host it | MP5b |
| The hub's shape | one island | **kept** as the first island; islets are outlines of their own, laid when raised | MP7 |
| The awakening's ring 3 | reaches the island | **kept**, its reach grown to the farthest islet raised; its "touches nothing else that matters" test covers the folk and their places | MP7 |
| The Runekeeper | wakes the island, speaks | **kept**, and sells its boons | MP6 |
| Bosses, mini bosses and elites (`content/bosses`: the Old Broom; the Bound Three in the lair; any enemy standing as an elite) | their drops and the boss's chest | **kept**, and each drops blueprints where it falls (`EnemyBase.blueprints`; an elite at `EnemyBase.elite_blueprint_chance`); bosses and mini bosses also a pile of Runedust (`EnemyBase.dust`) | MP5b, MP9 |
| Chest tables (`content/rewards`) | cards, staffs, sigils, relics, potions, coins | **kept** as they are: no Runedust (answer 26) and no blueprints (answer 19); a new `rune_hollow` table for the shrine's power picks | MP5b |
| `world_lower_vaults` | its own rule change | **kept** as it is | — |

## The model

### Who owns what

| Part | Where | Why there |
| --- | --- | --- |
| The save's meta section, its reading and writing | core/save (`SaveFile`, `SaveMeta`) | the save is core's; only the view writes it |
| What an unlock or upgrade is (data) | core/base (`MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`, `PactBase`, `PerkBase`, `FolkBase`, `CodexPage`) | read-only content shared like a card |
| Unlock and upgrade content | `content/meta/<id>/`, `content/perks/<id>/`, `content/pacts/<id>/`, and a blueprint rule in the content's own `.tres` | one folder each; no list |
| The run's meta (taken at a start, in the header) | core/sim (`RunMeta`) | as `RunUnlocks` |
| Deeds and their facts, the Runedust taken in a run, the hub's payments and choices, islets raised, folk and blueprints met in a run | gameplay/progression (`progression.gd`, new) | the M5 area; simulation, hashed |
| Runedust's offers in a run (the Rune Hollow's shrine, bosses' and mini bosses' piles) | gameplay/rewards (as chests and drops are now), telling Progression what was taken | it owns rewards, drops and offers |
| Whether an item may enter a run | core/base (`MetaPools.allows(id, meta)`), called at every roll site | one predicate, many readers |
| Run stats a meta effect changes | gameplay/rewards (as now) and the areas that read the new rows | `RunStats` is theirs |
| Wizards' base stats | gameplay/player (at a seat's wizard's standing) | it stands the seats' wizards |
| The hub's islets and bridges | content/rooms/hub, core (sockets), gameplay/flow (the hub's layout), gameplay/feel (the look), tools (the bake) | as the hub is today |
| Menus at the hub's places, the codex's record, the run-end line | hud | per-player menus; the save keeper writes |

### An unlock or an upgrade is one folder

Every kind of unlock is new data in a new folder; nothing central is edited to add one ("New content = new files", AGENTS.md). Two shapes:

**1. A hub entry** (`content/meta/<id>/<id>.tres`, a `MetaEntry`, core/base, found by the registry under `meta`): one upgrade the save can gain, with its icon, its `assets.json` and its own test `test_<id>.gd`. Deleting the folder removes it from the hub and from every save's effect (a save that built it keeps the id, which then means nothing; the README forbids reusing a deleted entry's id).

| Field | Meaning |
| --- | --- |
| `id`, `display_name`, `description`, `icon` | as a card's; the text says the effect plainly ("+5% most health a rank") |
| `place` | the hub place that offers it: `runekeeper`, `armory`, or a folk's place (`FolkBase.place`: `blueprint_table`, `tome`, `pact_stone`, `perk_satchel`, `codex`). The known places are those two and every folk's; a new place comes with its folk's folder |
| `ranks` | how many times it can be built (1 for most; 3 for a tome stat) |
| `costs` | the runedust each rank costs, in order (`costs.size() == ranks`) |
| `earned_by` | `BUY` (runedust only, at its place) or `DEED` (built free when its deed is done: `deed`, a `DeedRule`) |
| `needs` | entry ids built first; checked acyclic by the validator |
| `effects` | a list of `MetaEffect`, each applied once per rank built (below) |
| `order` | its place in its place's menu |

**A `MetaEffect`** (core/base) is one change, as data, of one of these kinds (a new kind is a row of `MetaEffect.KINDS`, its one consumer, and a test; never a change to the entries):

| Kind | What it changes | Read by | First used for |
| --- | --- | --- | --- |
| `RUN_STAT` | a `RunStats` row, set, add or times (a `StatChange`) | Rewards and the rows' readers, at the run's start (`run_stats_ruled`, as rule changes do now) | starting gold, enemy gold, the tier chance, health drops, perks |
| `RUN_RULE` | one number of the run definition (an embedded `RunRuleChange`, its flag the entry's) | Run (`RunDefinition.changed_by`) | pacts |
| `WIZARD_STAT` | a seat wizard's stat, times: `most_health`, `power`, `move_speed`, and `staff_regen` (every held staff's mana regen: a staff sets its pool and regen, docs/DESIGN.md, so it is read where a staff's pool is made) | Player as it stands a seat's wizard; the staff's pool for `staff_regen` | the tome, a pact |
| `STARTER_CARD` | the next of each starter build's own rank cards (`StarterBuild.rank_cards`, in the build's folder) joins its bag | Flow's Armory, as it hands a run the build's loadout | the Armory's ranks |

Session rules (a relic slot, a bag's size) are left out of the first version: their place is where the meta's source is built (`meta_now`, written into the header's rules once), never Frames, so they are not applied twice; a later step adds the kind.

**2. A blueprint rule in the content's own folder.** A card, relic or sigil that is not in the core set says so in its own `.tres`: `blueprint` (a `BlueprintRule` sub-resource on `SpellComponent` and `ItemContent`): either **found** (the default: its blueprint comes from chests and is built at the blueprint table for `cost`, by default its tier's price) or **a deed** (`deed`, a `DeedRule`: unlocked free once done, no blueprint, no cost). No rule: the core set, unlocked on every save. So a new card is unlocked by default, and locking it is one line in its own file; deleting the card deletes its lock; no list of the core set exists to edit. There is one way to lock an item, and the pool predicate reads only this rule.

**Kinds of their own, each a folder with its test** (all found by the registry):

- **A pact** (`content/pacts/<id>/`, a `PactBase`): its text, its `changes` (`MetaEffect`s of kind `RUN_RULE`, `RUN_STAT` or `WIZARD_STAT`), its `dust_bonus` (the share it adds to every Runedust offer of the run: 0.25 is +25%), what unlocks it (`cost` at the pact stone, or a `deed`).
- **A perk** (`content/perks/<id>/`, a `PerkBase`): its text, its `group` (a plain id: `greed`, `grit`, `pathfinder`; a new group is a perk naming a new one, no list), its `effects` (`RUN_STAT`, every seat's), what unlocks it (`cost` at the perk satchel, or a `deed`). A group's shown name is its id's, capitalised.
- **A folk** (`content/folk/<id>/`, a `FolkBase`, a living staff with its look and lines, as the Runekeeper's): the place it keeps, the islet it lives on, its `order` among the folk to rescue (the first is the Wright), its lines (rescued, waiting at the coast, at its place).
- **An islet** (`content/rooms/hub/islets/<id>/`): its folk, its outline (shape JSON), its socket on the first island, its baked floor and rune field, the place zones its folk's props stand in. The first island offers fixed sockets round its coast (six); an islet names one, and the validator refuses two on one socket.
- **A codex page** (`content/codex/<id>/<id>.tres`, a `CodexPage`): what it records (`reactions`: every reaction of `content/spells/reactions.tres`; `foes`: every enemy and boss; `combos`, from MP12b) and its **milestones** (every N entries and the full page: a little Runedust, answer 28).

### Deeds

A deed (`DeedRule`, core/base, a field of the entry, pact, perk or blueprint rule it unlocks) is a list of conditions on one run, all of which must hold, checked once at its end by Progression. Each condition is a `fact`, an `at_least` or an `at_most`, and an optional `id`. **The facts are Progression's own state**, counted in the run from events it hears (hashed, snapshotted), apart from the tally: `won`, `players` (seats that took part), `rooms` (the party's rooms cleared, each room once), `bosses_down` (by id), `reactions_found` (distinct reactions fired by seats' spells), `seats_downed` (times any seat went down), `distinct_builds` (different starter builds among the seats), `pacts_on`.

- "Down the Old Broom" is `bosses_down, id = old_broom, at_least 1`; "win with four players" is `won ≥ 1` and `players ≥ 4`; "down the Old Broom with no seat downed" adds `seats_downed ≤ 0`.
- **Done once, kept:** Progression tells `deed_done(id)` at the run's end; the save keeper records it in `[meta]`; `RunMeta` carries the deeds done, so a deed's unlock enters every later run by the same one way.
- The open world's `world_lower_vaults` stays its own `RunRuleChange`, as it is.

### The currency: Runedust, a choice (answers 7, 25)

Glittering dust of old runes, a collectible found in a run and gathered by the Runekeeper's island. It is the save's, not a seat's, and it is never spent in a run: coins stay the run's money. **There is no payout for a room or a win** (answer 25): it is picked up in a run, from the Rune Hollow's shrine and the piles bosses and mini bosses drop (answer 26), and taking it costs something of that run: "Does he want to be stronger in the current run or use it to enhance future runs".

**Where it comes from** (answer 26):

**1. The Rune Hollow** (proposed name; kind `rune_hollow`, `content/room_kinds/rune_hollow.tres`): a room whose reward is Runedust, and where taking it costs this run three ways at once (recommended; alternatives in open question 1):

- **A detour:** it is a **dead end off the way** (`dead_end`, `off_way`), so going there is time and risk spent away from the way to the boss and from the treasure, shop and Spellmerger rooms; a party that skips it loses nothing but the dust.
- **A trial:** its door is a **gather door** (every standing wizard at it, as the challenge room's), the room **seals**, and it is filled with **elites** (`fill = elites`, as the challenge room; its budget the room's, scaled by depth): health, potions and the chance of going down are spent on it.
- **A choice at the end:** cleared, a **rune shrine** (a prop of the room) offers **each seat its own pick** (rule 3: nobody waits for or picks for anyone): **a pile of Runedust, or one of two power rewards** rolled from the `rune_hollow` table (a level 2 card, a relic, a rolled staff, a sigil). The pick not taken is gone. An unpicked shrine carries over as the unspent icon (rule 4).
- **How often** (the crypt's kind table, one line, proposed; open question 2): `least = 1`, `chance = 0.25`, `max_per_run = 2` (per biome: one always, a second in about one biome in four), `first_row = 2` (not in a biome's first rooms), `dead_end = true`, `off_way = true`, `weight = 1`, `required = true` once MP5b has tagged its templates (as the challenge room's line, otherwise). Its templates: crypt rooms whose `kinds` list `rune_hollow` (two existing fight templates tagged, and one made for it later).
- **The pile:** the kind's own number, `RoomKind.dust` 20, grown by half for each biome deeper in the world (the biome's world depth, open world decision 16): **20 in the first biome, 30 in the second**, each seat's own (then × the run's `dust_scale`, below). Its rewards table is the kind's `rewards = &"rune_hollow"`, as the challenge room's is `challenge`.
- **Beside the challenge room:** the Hollow is the challenge room's sibling (the same elite fill and gather door, the door rule: shared decisions are made by walking), told apart by its reward: the challenge room's chest of rarer things, the Hollow's shrine of dust or power. A biome may hold both; each is its own line of the kind table and its own off-way dead end. (Making the challenge room the Hollow instead is open question 1 (d).)

**2. Bosses and mini bosses** (answer 26): each drops **a pile of Runedust** where it falls, beside its blueprints, said in its own data (`EnemyBase.dust`, a whole number; 0 for others): **a boss 15, a mini boss 8** (proposed). A mini boss of several bodies (the Bound Three) pays its pile and its blueprints once, as its last body falls (the lair's clear), never once a body. It lies in the world, shared, first come (rule 3), the party's whoever takes it. Its cost is the fight itself; the mini boss's lair is a detour of its own. Elites drop none (open question 3): the Hollow is the elites' dust.

**3. The codex's milestones** (answer 28): every 5 entries of a page, 10 Runedust; a full page, 30; paid as they are reached, outside runs.

- **No waiting:** the shrine's pick is each seat's own, as a chest's is; a pile on the floor is first come, as every drop.
- **The party's pool:** whoever takes it adds it to the party's Runedust, the slot's (local seats share it; online it is the host's, answer 9). Rewards tells Progression what a seat took (`dust_taken(seat, amount)`: a shrine's pile picked, a boss's pile taken); Progression tells the save keeper (`currency_changed(&"runedust", amount)`), which writes it after the steps.
- **Kept, whatever the run does** (answer 27): taken, it is the save's at once, as a blueprint is, so a lost run keeps it and **a quit keeps it all** (answer 17 holds by itself; nothing is paid at a quit). This does not break the choice: its price, the power not taken, was paid in the run, and a run lost because of it is part of that price.
- **One scale for every pile:** every pile (a shrine's, a boss's, a mini boss's) is × the run's `dust_scale`, rounded down, worked out once at the run's start (Rewards' state): × (1 + the pacts' dust bonuses, added; answer 22, below) and, for a shrine's pile (each seat's own), × the party's size (1 player 2, 2 players 1, 3 players 0.67, 4 players 0.5: two piles' worth shared among the seats), so a party of any size takes the same Runedust for the same share of its power; a boss's pile is the party's and is not scaled by seats. Until pacts exist (MP13) the pacts' part is 1.
- **Dev tools:** in a run in which a dev command was applied (`dev_give_requested`, `dev_spawn_requested` and the like, seen by Progression as the commands they are) no Runedust, blueprint or folk is offered (the shrine offers only its power rewards, and no pile drops) and no deed is done (answer 18). The hub's cheat code reaches no run already (RL8), and the codex records only in runs.
- **The run-end screen** shows the Runedust taken, the blueprints found, the folk freed and the deeds done (`meta_told(dust, deeds, finds)`, Progression's at `run_ended`); deeds are checked at a run's end, so a quit run does none.

### One writer: the save keeper

Everything that changes the save's meta reaches it as an event heard after the steps, and the save keeper alone writes it, **as a change, never a total**: `currency_changed(&"runedust", amount)` adds `amount` (a payment's minus, a pile taken's plus), `meta_built` raises a rank, `deed_done`, `blueprint_found`, `folk_rescued` and `islet_raised` add an id. The codex keeper (below) hands its milestone payments to the save keeper the same way. So a codex payment made while the hub stands is never overwritten by the hub's balance, and nothing is written while a replay plays.

### Co-op: whose save

- **Local seats share the slot.** Every seat on the machine plays the slot in play; what any seat takes, finds or rescues is the slot's.
- **Online is the host's save** (answer 9). As run generation's decision 3 already says: the hub takes the host's meta, every machine plays by it, and only the host's machine writes it. A guest's own save gains nothing, its codex included.
- **Anyone buys** (answer 10): every seat in the hub, a guest's online too, may spend the host's runedust and change the party's pacts and perks (no-waiting rule 1: nobody's pick waits for another's). Two seats buying the last rank in one tick: the commands are applied in seat order, the lowest seat first; the second is refused ("Already built").

### The pool filter (decisions 4, answer 11)

- **One predicate, every site:** `MetaPools.allows(id, meta)` (core/base, pure): true for an item with no blueprint rule, or one whose blueprint is built, or whose deed is done. Every roll site calls it: foes' cards (`RewardCards.gather` and `RunContent` take the meta), chest and altar lines that name relics and sigils (a line naming a locked item is skipped as a tier with nothing in it is), staff rolls' card and sigil lists (`StaffRoll`), the relic gather in `rewards.gd` and the sigil gather, elites' rolled staffs (they drop), the bots' shopping. Enemies' own staffs are content of their own and keep their cards.
- **A tier left with no item** falls to the next lower, as today (`LootTier`); with nothing unlocked at any tier a line gives its chest's coins.
- **Tests and bots** run with a meta of everything built (`RunMeta.everything()`, the default of a test's host and of `tests/bots/playtest.gd`), so the existing reward, loot and combo tests are unchanged; `test_meta_pool.gd` plays every site with the core set alone and finds no locked id over many seeds.

**The core set** (answer 11): the starter builds' cards (`dash`, `shield`, `swing`, `slam`, `fire`, `bolt`, `zap`, `rune`: 8 of 87), **2 relics** (answer 20: Ember Ward and Splitting Seed) and **2 sigils** (`staff_souls`, which the Warden starts with, and `cast_when_hurt`). Everything else starts locked: 79 cards, 7 relics, 7 sigils (93 items: 89 by blueprints, 4 by deeds). The Armory's rank cards (MP11) are given in a build's bag by the rank itself; whether they also drop follows their own blueprint rule, as any card's.

**What a small core means for the first runs:** a new save's foes drop only those 8 cards, so the early runs are about merging them (level 2, level 3) and finding blueprints. The first boss down is the turn: it drops the first blueprints and frees the Wright, who brings the blueprint table. Until then the Runedust taken buys the Runekeeper's boons. The pace is set by bosses, mini bosses and elites (below, and "Balance"); more of them later raise the rate by themselves (answers 19, 24).

### Blueprints (decision 6, answers 19, 23, 24)

- **Bosses and mini bosses** (answer 19). **A boss** is a biome's boss (`content/bosses/`, its room the `boss` kind: today the Old Broom). **A mini boss** is an enemy of the `mini_boss` kind (its stagger kind `mini_boss`, filling a room of the `lair` kind: today the Bound Three, in the crypt's lair, which replaces a secret room at a chance of 0.33, at most one a biome). **Elites, rarely** (answer 23): any enemy standing as an elite (a fight's, about one fight in four from depth 3, or the challenge room's).
- **How many, in each one's own data** (answer 24): `EnemyBase.blueprints`, a whole number dropped every time (0 for an ordinary enemy): **a boss 2, a mini boss 1**; and `EnemyBase.elite_blueprint_chance`, the chance of one when the enemy stands as an elite: **0.05** (proposed, open question 3), the same default for every enemy, which a tougher one may raise in its own file. They fall where it falls, as its other drops do, each rolled among the found-kind blueprints the run's meta has neither found nor built (purposes `blueprint_pick` and `elite_blueprint`, keyed by the body and counted), by the drawn thing's tier weights; none left: none drop. A run never drops one blueprint twice (the run's found list, Progression's state). A new boss or mini boss with its number set is a new source, and the rate grows with it; nothing else changes.
- **Taken, kept:** a blueprint is an item (`ItemKinds.BLUEPRINT`, its id the drawn thing's) lying in the world, shared, first come (no-waiting rule 3); whoever takes it, it goes straight to the save: Progression tells `blueprint_found(seat, id)` as it is taken, the save keeper writes it after the steps; the run's end, won, lost or quit, changes nothing. It takes no bag slot. One left lying is lost with the run, as any drop.
- **Built at the blueprint table** (the Wright's islet): the table lists the found blueprints with their cost (by tier: common 6, uncommon 8, rare 12, very rare 20, fabled 30); building one is the command `meta_build_requested(id)`, and the thing is in the pools from the next run.

### Hub folk and islets (decision 5, answer 14)

- **A cage in a run:** the prop `folk_cage` (content/props, a living staff in a rune cage) stands in a special room (treasure, secret, challenge; at most one a world), holding the first folk of `FolkBase.order` the meta has not rescued. **Only a seat's spell breaks it** (a foe's shot or a boss's sweep never does), so a fight never frees it by chance. **The first, the Wright** (the blueprint table), stands in the first biome's boss room until rescued, so the first boss down brings the first islet.
- **Freed, kept:** `folk_rescued(seat, id)`, written at once as a blueprint is, run won, lost or quit; the folk rises in a beam (Feel's departure look, its own).
- **Waiting at the coast:** at the next landing the folk stands at its islet's socket on the first island's coast beside a dark rune (its islet ready, not raised). Nothing else in the hub waits on it.
- **Raised by a player** (answer 14): the first seat's A there is the command `islet_raise_requested(islet)`, applied by Progression on the tick: the islet is raised (`islet_raised(id)`, kept by the save keeper) and **the raising plays** on the tick, the same on every machine: the islet climbs out of the void under the socket (laid in its room layer from the start, its body rising by whole art pixels over about 2 seconds, Smooth), its bridge's runes light one glyph a frame from the coast outward, a held chord (`islet_rise`), motes off its underside, and the folk walks the bridge to its place, which works once the bridge is lit. No runedust. Every landing after shows it raised; the island's ring 3 reaches it.
- **The first five** (roles proposed; names original): the **Wright** (blueprint table), the **Scribe** (the tome), the **Binder** (the pact stone), the **Archivist** (the codex), the **Steward** (the perk satchel).

### The hub's places

| Place | Where | Kept by | Offers | Step |
| --- | --- | --- | --- | --- |
| **The Runekeeper** | the landing, first island (as now) | the Runekeeper | runedust's balance; its **boons**: starting gold, enemy gold, the tier chance, health drops | MP6 |
| **The Armory** | first island (as now) | — | the builds as now; ranks that add each build's rank cards | MP11 |
| **The blueprint table** | the Wright's islet | the Wright | building found blueprints | MP9 |
| **The tome** | the Scribe's islet | the Scribe | base stats by rank | MP10 |
| **The pact stone** | the Binder's islet | the Binder | pacts for the next run; pacts to unlock | MP13 |
| **The perk satchel** | the Steward's islet | the Steward | perks to unlock; the party's perk in each group | MP14 |
| **The codex** | the Archivist's islet | the Archivist | the pages; milestones paid | MP12 |

- **A place's menu** is per-player, as the builder and the Armory are: a seat's A at the place opens it for that seat only, the game going on for everyone (no-waiting rules 1 and 2). It lists the place's entries with their rank, cost and effect, greyed when the balance is short or a need is unmet.
- **A purchase is a command** (`meta_build_requested(entry)`, appended to `InputFrame.COMMAND_NAMES`), applied at the next tick's start by Progression in the hub: it checks the hub's meta state (the header's meta and everything bought since, hashed), takes the cost, raises the rank, and tells `meta_built(entry, rank)` and `currency_changed(&"runedust", -cost)`; the save keeper writes both after the steps. Every machine in the hub sees the same purchase.
- **A run from the circle takes the hub's meta state as it stands** (header meta, purchases, islets raised, pacts, perks), handed by Flow to `start_run` beside the party, so what was bought a moment ago is in the run; the run's `Tick.begin_run` renews the hub's areas only after the hand-over. The next landing's recording reads the save, which holds the same.
- **The places stand off the first island.** The circle, the spawns and the Armory never move; the hub awakening's rule holds ("every player spawn within 96 units of the circle's area"; "nothing new stands between a spawn and the circle"; a folk waiting at the coast stands at a socket, out of the way). The awakening's ring 3 reaches the farthest islet raised (a reach per islet, a test pinning it to the farthest floor).

### Pacts (decision 5, answer 12)

- **Chosen at the pact stone** by any seat (a per-player menu, each unlocked pact a toggle; they stack, their bonuses added, answer 22; the command `pact_toggled(pact)`; the last change wins): a party setting of the hub (`HubRules.pacts`, hashed), shown on the circle's line ("Pacts: Thin Veil, Lean Purse"). The run starts when everyone steps into the circle, as now: stepping in is each player's consent, the door rule.
- **Into the run** with the hub's meta state (above); the Run area applies their changes after the save's (`RunDefinition.changed_by`). **Their reward is richer piles, not a payout** (answer 25): each pact's `dust_bonus` raises every Runedust pile of the run (a shrine's, a boss's, a mini boss's), the bonuses of the pacts on added (answer 22).
- **The first three** (proposed; numbers on existing targets only):

| Pact | Changes | Dust bonus | Unlocked by |
| --- | --- | --- | --- |
| **Thin Veil** | foes' health and the room budget × 1.25 (the depth scaling's start and end, `SCALE_DEPTH_START`/`END`) | +25% | 25 Runedust at the pact stone |
| **Lean Purse** | `coin_drop_scale` × 0.7 | +20% | a deed: win a run |
| **Brittle Staff** | each wizard's most health × 0.75 (`WIZARD_STAT`) | +30% | a deed: down the Old Broom with no seat downed |

### Perks: unlocks in groups (decision 5, answer 13)

- **Perks are unlocks:** each is bought at the perk satchel (or earned by a deed) once, for good.
- **One active perk a group, for the party** (answer 21): at the satchel any seat sets the party's perk in a group (the command `perk_set(group, perk)`, or none; the last change wins, as pacts), a party setting of the hub (`HubRules.perks`, a group to a perk, hashed), shown on the circle's line under the pacts. It applies to every seat in the run, carried with the hub's meta state.
- **The first nine** (the owner's example groups, kept; proposed numbers; new rows of `RunStats` read where their thing is):

| Group | Perk | What | How |
| --- | --- | --- | --- |
| **Greed** | Spare Rune | an altar's first reroll is free | `start_reward_rerolls` +1 (a reroll can refresh an altar's items, run loop answer N) |
| | Merger's Thumb | Spellmerger merges cost less | `merge_price_scale` × 0.75 (Rewards' merger) |
| | Fence's Eye | items sell for more | `sell_scale` × 1.5 (Rewards' altars) |
| **Grit** | Quick Hands | a downed teammate is revived faster | `revive_scale` × 0.7 (gameplay/coop) |
| | Second Wind | an extra health pickup each biome | `biome_heals` +1: a small healing potion lies in each biome's start room (Rewards) |
| | Warded Start | a small shield at the start | `start_barrier` +2: two barrier charges as each biome begins (Combat's barrier) |
| **Pathfinder** | Pocket Key | a key at the start | `start_keys` +1 (Rewards' keys) |
| | Cartographer | special rooms seen on the map | `special_reveal` 1: special rooms' kinds on the Y map from the start (the map's reveal, as `map_reveal` is) |
| | Lucky Start | a bonus chest in the first treasure room | `first_treasure_bonus` +1: one more chest, each player's, in the run's first treasure room (Rewards) |

### The codex (decision 5)

- **What it records:** each reaction that fires for a seat's spell and each foe and boss a seat downs, the first time on this save, **in runs only** (the hub's cheat code and training dummies never fill it). Combos follow in MP12b: today a card's `combos/<id>.json` is a test scenario, so a combo found needs a defined match (its `cards` as a contiguous run on one staff, told by Spells as it compiles the staff, `combo_cast(seat, combo)`) and the combos' cards loaded through `core/registry`.
- **Outside the simulation:** the HUD's codex keeper (beside the save keeper) holds the slot's seen ids in memory (read once as the slot is chosen), hears `reaction_triggered` and the downed foes after the steps, and shows its toast ("New in the codex: Shatter"). Nothing of it is in a run's state. It writes nothing itself: new ids and milestone payments go to the save keeper. A guest's machine plays a replay and writes nothing (answer 9).
- **Milestones pay a little Runedust** (answer 28; never a blueprint, answer 19): every 5 entries of a page, 10; a full page, 30; paid as they are reached, handed to the save keeper; the hub shows them from its next start (each landing). The pages are read at the codex place, a per-player menu: what each entry is, where it was first met; unknown entries as their silhouette.

### Data in the run: `RunMeta`

**Every boost, pool filter, pact and perk enters a run one way:** from the host's save as the hub's recording starts, plus the hub's choices since, in the run's start; nothing is read from the save during a run (docs/DESIGN.md, "One game, the same everywhere"; core/sim/README.md, "A run's start").

- **`RunMeta`** (core/sim, plain data, beside `RunUnlocks`): the entries built and their ranks (sorted ids, a byte of rank each), the deeds done, the blueprints found but not built (for the drop pick), the folk rescued and the islets raised (for the cage pick and the hub's layout), the perks unlocked, the runedust balance (for the hub's payments), and, for a run, the pacts on and the perk of each group.
- **Its bytes** are read as strictly as a frame: plain ids, in order and each once, within limits (two-byte counts: up to 1,024 entries, 512 blueprints and 256 deeds, ids of 48 bytes); the header's format grows by one.
- **Two ways in, one shape:** a recording's start (the hub, at each landing; a replay's play) takes it from the header, which the host fills from `Run.meta_now` (the frames service's meta source: the save's `[meta]`, ids the registry has); a run from the circle takes the hub's meta state, handed by Flow with the party (above). A guest's machine never calls `meta_now`.
- **Its effects** are worked out from it once at the start, never stepped: `MetaEffects.of(meta, registry)` (core/base, pure) gives the run stats' changes (entries' and perks'), the rule changes (entries' and pacts'), the wizards' stats, the starter cards, the pools' predicate and the islets, each handed to its reader as rule changes are now. Snapshots and hashes take `sim.meta` as they take `sim.unlocks`.

### A fully unlocked save (answer 29)

- **A main menu entry, "Unlocked save"**, beside Play: it opens the save picker (a used slot asks before it is overwritten, as a New game does), writes a **fully unlocked save** to the chosen slot and starts the game from it, as Play does with that slot. Nothing else differs: it is an ordinary save, so the run's meta, the header and every rule work as for any save, and what is tested on it is what players get.
- **Fully unlocked:** every card, relic and sigil's blueprint built and every deed done (so the pools are everything), every hub entry at its top rank (the boons, the tome, the Armory's rank cards), every folk rescued and every islet raised, every perk and pact unlocked, the intro marked seen, and **999 Runedust** to test anything bought later. Worked out from the registry, never from a list: `SaveMeta.everything(registry)` (core/save) walks the same folders the game does, so a new card, entry, perk, pact, folk or islet is in it by being added. The slot's card says so ("Unlocked").
- **Dev runs:** the save itself is no dev command, so its runs play and pay as any run's (a tester sees the real rewards); the dev menu's commands still mark a run as a dev run (answer 18).
- **Built early, grown by each step:** MP4b, right after the pool filter, so every later step is tested on a full save; each later step that adds a kind of unlock (islets, folk, perks, pacts, the codex) fills it into `SaveMeta.everything` in the same PR, and `test_save_meta.gd` checks that a fully unlocked save leaves nothing of the registry locked.
- **In every build** (open question 6): as the cheat code is (docs/PLAN.md: no demo flag; every build shows every card).

### Older saves (answer 8)

- **A save from before MP1** has flags, stats and playtime and no `[meta]` section: it reads as a new save's meta (no runedust, nothing built, the core set), its flags kept (`world_lower_vaults` still adds its biome). No grant.
- **A later meta version** only adds keys; an id the registry no longer has is kept in the file and ignored (a card deleted, an entry removed), so a save never breaks on content changing.

## Balance: a first sketch (answers 24, 25)

Numbers are the plan's first guess, data in the folders, tuned at the owner's playtest (MP16). **It now takes about 30 runs for an average party to own everything today** (answer 24: slower, rising as bosses are added). Blueprints set that pace; the Runedust costs are sized to it, so a party that trades a fair share of its power for Runedust has the dust to build each blueprint as it is found. Assumed, as before: about two players; a third of runs lost in the first biome, a third in the second, a third won.

**Blueprints found** (answers 23, 24): an average run downs about one boss (none in a run lost in the first biome, one in the second, two in a won run), finds the lair in about one biome in three (about 0.55 a run), and meets about 6 to 7 elites (assumed: about one fight in four from depth 3 has an elite, and a challenge room, all elites, in about half the biomes): about 1 × 2 + 0.55 × 1 + 6.5 × 0.05, **about 2.9 blueprints a run**, so the 89 found-kind blueprints in **about 30 runs**; the other 4 locked items by deeds. Each new boss adds 2 a run where it is reached, each new lair about 0.3: a third biome with its boss and lair, reached in about one run in three, would bring it to about 24 runs.

**Runedust taken** (answers 26 to 28; a party of two): an average run passes through about 1.7 biomes and so meets about 2 Rune Hollows, of which a party takes on about three in four (about 1.5); at each shrine each player takes the pile about half the time (about 1.5 piles a run for two, about 25 each: **about 38**); bosses and mini bosses drop about 1 × 15 + 0.55 × 8: **about 19**; the codex's milestones about 8 a run while the pages fill: **about 65 a run** in all. A solo player meets the same Hollows and its shrine's piles are × 2, so the same; a party that always takes the power pick still gets the bosses' and the codex's (about 27 a run), and for it the dust, not the blueprints, sets the pace (about 60 runs): the Hollow's choice is the knob. Pacts raise every pile (all three on: × 1.75).

**The pace, plainly: about 30 runs today** to own everything, set by the blueprints (89 at about 2.9 a run); the Runedust for everything (about 1,700) comes in about 26 runs, so it keeps up. Each new boss adds 2 blueprints and a pile where it is reached, each new lair 1 and a smaller pile; a third biome with its boss, lair and Hollows, reached in about one run in three, would bring it to about 24 runs.

**Costs** (about **1,700** in all):

| What | Ranks | Cost each rank | Effect a rank | All |
| --- | --- | --- | --- | --- |
| Islets (five) | — | free: a rescue makes one ready, a player raises it (answer 14) | a place | 0 |
| Runekeeper: Full Purse (starting gold) | 3 | 10, 20, 30 | `start_coins` +15 | 60 |
| Runekeeper: Rich Dead (enemy gold) | 3 | 10, 20, 30 | `coin_drop_scale` +0.1 | 60 |
| Runekeeper: Lucky Find (a tier higher) | 3 | 10, 20, 30 | `loot_luck` +0.15 | 60 |
| Runekeeper: Mending Drops (health) | 3 | 10, 20, 30 | `heal_drop` +0.03 a foe (a small healing potion) | 60 |
| Tome: Vitality, Might, Focus, Stride | 3 each | 15, 30, 45 | most health +5%, power +3%, staff regen +5%, move speed +3% | 360 |
| Armory: a rank card a build | 2 | 20, 40 | each build's next rank card in its bag | 60 |
| Blueprints (89 found-kind) | 1 | by tier: common 6, uncommon 8, rare 12, very rare 20, fabled 30 (about 10 on average) | the thing in the pools | about 900 |
| Perks (nine) | 1 | 10 (the second of a group 15, the third 20) | a perk to set | 135 |
| Pacts (three) | 1 | Thin Veil 25; the others by deeds | a pact to toggle | 25 |
| **All** | | | | **about 1,700** |

The first boons can be bought after the first run that takes a shrine's pile or downs a boss; the first blueprints come with the first boss down (with the Wright and the table).

**The power ceiling** (decision 3, small boosts): a wizard with every tome rank has +15% most health, +9% power, +15% staff regen, +9% move speed; every Runekeeper rank gives +45 starting coins, +30% coins, `loot_luck` +0.45 and a 9% healing drop a foe. The bots' clear times with and without are printed (MP15); the starter balance test, which compares builds with each other, holds with every build's rank cards in (MP11).

**Deeds** (first set, proposed, data in their folders): down the Old Broom (the relic Big Bang unlocked), win a run (the pact Lean Purse), win with four players (the fabled card `penta`), find ten reactions in one run (`possess`), clear a world with every seat on a different starter build (`portal`, `distinct_builds`).

## Events (first version)

All defined in `core/events/events.gd`, sent from the simulation (Progression) and heard by the HUD after the steps, as `unlock_gained` is today:

- `unlock_gained(unlock_id)` (kept): save flags, as now.
- `currency_changed(currency_id, amount)` (kept, now used): `&"runedust"` and the change, a payment's minus or a pile taken's plus.
- `dust_taken(seat, amount)` (Rewards to Progression): a seat took Runedust (a shrine's pile, a boss's or mini boss's pile).
- `meta_told(dust, deeds, finds)`: the run's Runedust taken and finds, at its end (the run-end screen).
- `deed_done(id)`, `meta_built(entry, rank)`, `islet_raised(id)`: the save keeper records them; Feel plays an islet's raising.
- `meta_build_refused(seat, entry, why)`: short, a need unmet, already built.
- `blueprint_found(seat, id)`, `folk_rescued(seat, id)`: kept at once by the save keeper; the HUD's toast.
- `combo_cast(seat, combo)` (Spells, MP12b): the codex's.
- The commands `meta_build_requested(entry)`, `islet_raise_requested(islet)`, `pact_toggled(pact)` and `perk_set(group, perk)`, appended to `InputFrame.COMMAND_NAMES`, each byte by merge order.

## Determinism, snapshots, 1–4 players

- **One shape, two ways in:** the meta enters at a recording's start (the header) or a circle run's start (the hub's state, handed with the party) and nowhere else; `test_determinism.gd` and `test_content_determinism.gd` run with a full meta and the core set; `test_snapshot_game.gd` restores a run with pacts, ranks and perks; a test buys in the hub and starts from the circle while recording, and the run has the rank, the pact and the perk.
- **The hub's payments, raisings and choices are commands** applied at a tick's start in seat order, so two machines in one hub agree, and a recording of the hub plays them back; an islet's raising is the tick's, its look Feel's from it. Nothing is written by the simulation; the save keeper writes changes, not while a replay plays.
- **Fair from 1 to 4 players:** Runedust comes from each seat's own choices, so more players can take more, but each pays for it in its own power; blueprints are the party's drops, so their number does not grow with seats; pacts, perks and boosts are the party's.
- **Nobody waits:** every place's menu is a seat's own, the game going on; an islet rises while everyone plays.

## Changes to DESIGN.md

Proposed in this PR, with the owner's words and answers of 2026-12-15:

- **"Starting cards"** gains, at its end: "A new save starts with a core set of them, and of the relics and sigils; the rest are unlocked by blueprints found in runs and built at the hub (the owner, 2026-12-15: "More cards, relics and sigils can be unlocked when blueprints are found"; [docs/milestones/meta-progression.md](milestones/meta-progression.md)). The hub's cheat code still gives every card."
- **"Growing power fantasy"** gains: "Across runs, meta progression adds small permanent boosts (the owner's answer of 2026-12-15: small permanent boosts are allowed, not only variety)."
- **"Meaningful choices"**: "relics and meta progression may add choices" becomes "relics add choices, and meta progression adds three: Runedust taken in a run in place of power now (the owner, 2026-12-15: "Does he want to be stronger in the current run or use it to enhance future runs"), pacts (harder runs with richer Runedust piles) and run perks, one of each group at a time (the owner's answers of 2026-12-15: "only one per group can be selected at once")".
- **"Discovery"** becomes: "a codex of found reactions, combos and foes whose pages pay a little Runedust, secret interactions, blueprints found in runs, folk rescued who move into the hub, and unlocks through play (the owner's answers of 2026-12-15)."
- **"The hub is where builds are tried"** gains: "It grows with meta progression: islets joined by bridges of runes, each a place a rescued folk keeps (the owner, 2026-12-15: "Rescue raises it. But the first time a player needs to interact, to raise it in a cool animation.")."

## Steps

One PR a step, one session each, each with its tests; in order unless "In parallel with" says otherwise. Every step comes after the owner approves this plan. A step that changes simulation state runs the determinism and snapshot tests.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| MP1 | **The save's meta:** `SaveMeta` (runedust, entries and ranks, deeds, blueprints found, folk rescued, islets raised, codex seen and milestones reached, meta version) in `SaveFile`'s `[meta]` section, written as changes; old saves read as new | core/save (`save_file.gd`, new `save_meta.gd`, README.md), tests/core/test_save_file.gd, new tests/core/test_save_meta.gd | — | MP2 |
| MP2 | **The data:** `MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`; the registry's `meta` folder and its validator (costs and ranks, needs acyclic, known places, named content exists); `content/meta/README.md` and one example entry (Full Purse) with its test; `blueprint` on `SpellComponent` and `ItemContent` (unset: no change) | core/base (new files, `spell_component.gd`, `item_content.gd`), core/registry, content/meta (new), tests/core | — | MP1 |
| MP3a | **`RunMeta` in the header and the circle run:** the bytes, the header's new format, `Sim.meta`, the frames service's meta source, `Run.meta_now`, Flow handing the hub's meta state to `start_run` with the party; `RunMeta.everything()` as tests' and bots' default | core/sim (`run_meta.gd`, `replay.gd`, `frames.gd`, `sim.gd`, `tick.gd`, README.md), gameplay/run (`run.gd`), gameplay/flow (`flow.gd`), tests/core (test_replay, test_determinism, new test_run_meta.gd), tests/support | MP1, MP2 | — |
| MP3b | **The effects:** `MetaEffects.of`, run stats and rule changes of entries applied at the start through the paths rule changes use | core/base (`meta_effects.gd`), gameplay/run, tests/core/test_meta_effects.gd | MP3a | — |
| MP4 | **The pool filter and the core set:** `MetaPools.allows` at every roll site (foes' cards, chest and altar lines, staff rolls, relic and sigil gathers, elites' staffs, bots); `blueprint` set on the 79 locked cards, 7 relics and 7 sigils (data) | core/base (`meta_pools.gd`, `reward_cards.gd`, `run_content.gd`), core/items (`staff_roll.gd`), gameplay/rewards, gameplay/actor (`inventory.gd`), gameplay/run, bench/bots/bot_shop.gd, content/spells, content/relics, content/sigils (one line each), new tests/gameplay/rewards/test_meta_pool.gd | MP3b | — |
| MP4b | **The unlocked save** (answer 29): `SaveMeta.everything(registry)`, the main menu's "Unlocked save" entry through the save picker (overwrite asked), the game started from it, the slot card's tag; each later step adds its kind to it | core/save (`save_meta.gd`, `save_slots.gd`), hud/menus/main_menu, hud/menus/save_picker, tests/core/test_save_meta.gd, tests/hud/test_save_picker.gd | MP4 | MP5 |
| MP5 | **Progression and deeds:** the Progression area born (`gameplay/progression/progression.gd`, joins the tick under a key of `Tick.STEPS`, its README's contract), its facts counted, deeds checked at `run_ended`, a run with a dev command marked, the save keeper writing changes, the run-end screen's line (its Runedust part hidden until MP5b) | gameplay/progression (new), core/events/events.gd, core/sim/tick.gd, hud/panels/save_keeper.gd, hud/panels/end/end_panel.gd, tests/gameplay/progression, tests/hud/test_save_keeper.gd | MP3b | MP4 |
| MP5b | **Runedust in runs:** the Rune Hollow (`content/room_kinds/rune_hollow.tres`, its line in the crypt's kind table, two crypt templates tagged), its rune shrine (a prop; each seat's pick of a pile or one of two power rewards from a new `rune_hollow` table), `EnemyBase.dust` (the Old Broom 15, the Bound Three 8) and the pile on the floor, `dust_taken`, the run's `dust_scale` (the party's size now; the pacts' part, 1 until MP13), nothing offered in a dev run | content/room_kinds, content/runs/crypt.tres, content/rooms/crypt (two templates' `kinds`), content/props (`rune_shrine`), content/rewards (`rune_hollow.tres`), core/base (`enemy_base.gd`), content/bosses (two numbers), gameplay/rewards, gameplay/progression, hud (the shrine's pick in the reward menu), gameplay/feel (the pile's and the shrine's looks), tests/gameplay/rewards, tests/gameplay/run | MP5 | — |
| MP6 | **Spending at the Runekeeper:** the place menu (a per-player HUD menu, generic for every place), the command `meta_build_requested`, Progression's hub payments in seat order, `meta_built`, `currency_changed`; the four boons (`start_coins`, new `coin_drop_scale` and `heal_drop` rows, `loot_luck`), foes' healing drop | hud/menus (new `place/`), core/sim/input_frame.gd, gameplay/progression, core/base/run_stats.gd, gameplay/rewards (`loot.gd`, `rewards.gd`), content/meta (four entries), content/props/runekeeper (its place zone) | MP5b | — |
| MP7 | **Islets and bridges:** an islet's folder (folk, outline, socket, bake), the hub laid from the meta's islets raised, a bridge of runes walked across (`core/` sockets), the command `islet_raise_requested` and the raising played on the tick, the ring's reach per islet and its "touches nothing" test widened | content/rooms/hub (islets), tools (`ground_shape.py`, `magic_field.py`), gameplay/flow (the hub's layout), gameplay/progression, core (sockets), core/sim/input_frame.gd, gameplay/feel (`hub_field.gd`, the raising), tests/gameplay/flow | MP6 | — |
| MP8 | **Hub folk:** `FolkBase`, the `folk_cage` prop (broken only by a seat's spell), the cage's pick in a run, `folk_rescued` kept at once, the folk waiting at the coast and walking to its place; the five folk's looks and lines | core/base, content/folk (new), content/props (`folk_cage`), gameplay/run (the cage's room), gameplay/progression, gameplay/feel, content/story | MP7 | — |
| MP9 | **Blueprints:** `EnemyBase.blueprints` (the Old Broom 2, the Bound Three 1) and `elite_blueprint_chance` (0.05), the blueprint item dropped where a boss, mini boss or elite falls and its look (Feel, by the drawn thing's tier), `blueprint_found` kept at once, the blueprint table on the Wright's islet and building | core/base (`enemy_base.gd`), core/items (`item_kinds.gd`), gameplay/rewards (`loot.gd`), gameplay/progression, content/bosses (two numbers), content/props (`blueprint_table`), gameplay/feel, hud | MP8 | — |
| MP10 | **The tome:** `WIZARD_STAT` (most health, power, move speed, staff regen) applied as Player stands a seat's wizard and a staff's pool is made; the four stats' entries | gameplay/player, gameplay/actor (the stats and the pool), content/meta (four entries) | MP8 | MP11 |
| MP11 | **The Armory's ranks:** `StarterBuild.rank_cards` in each build's folder, `STARTER_CARD`, the Armory's loadout taking them; the starter balance test with every rank card in | core/base/starter_build.gd, gameplay/flow (the Armory), content/meta, content/starter_builds, tests/content/test_starter_balance.gd | MP6 | MP10 |
| MP12 | **The codex, reactions and foes:** `CodexPage`, the HUD's codex keeper and toast (runs only), milestones' Runedust handed to the save keeper, the codex place's pages | core/base, content/codex (new), hud (codex keeper, codex menu), hud/panels/save_keeper.gd | MP8 | MP13 |
| MP12b | **The codex's combos:** the combo match (a combo's cards as a contiguous run on a staff), the combos' cards loaded through `core/registry`, `combo_cast` from Spells at compile, the combos page | core/registry, core/spells, content/codex, hud | MP12 | — |
| MP13 | **Pacts:** `PactBase`, the pact stone's toggles (`pact_toggled`, `HubRules.pacts`), the circle's line, the run taking them with the hub's meta state, their changes and their dust bonus in `dust_scale`; the first three, with their two deeds as data | core/base, content/pacts (new), gameplay/flow (`HubRules`), gameplay/run, gameplay/progression, hud | MP8 | MP12 |
| MP14 | **Perks:** `PerkBase` with its group, perks bought at the satchel, the party's perk a group (`perk_set`, `HubRules.perks`), the circle's line, the eight new rows and their readers; the first nine | core/base (`perk_base.gd`, `run_stats.gd`), content/perks (new), gameplay/flow (`HubRules`), gameplay/rewards (altars, merger, keys, chests, the start room's potion), gameplay/coop (revive), gameplay/combat (the start barrier), hud (the Y map's reveal, the satchel) | MP8 | — |
| MP15 | **Deeds' first set and the bots:** the five deeds as data; the bots spend at the hub between runs in `tests/bots/playtest.gd` (a long bench of 30 runs from a new save printing Runedust taken, blueprints found, ranks bought and clear times, under the shared bench lock): the 30-run pace measured | content/meta, content/spells and content/relics (deed rules), bench/bots, tests/bots | MP10 to MP14 | — |
| MP16 | **The owner's playtest:** a fresh save, five runs; the numbers tuned from it and MP15's bench | content/meta, content/perks, content/pacts, content/rewards (numbers) | MP15 | — |

## Tests (first version)

- **MP1:** a new save's meta empty; a pre-MP1 save reads with its flags and stats and an empty meta, no grant; unknown ids kept and ignored; changes add, never overwrite.
- **MP2:** every entry's `problems()` empty; the validator refuses a cost list of the wrong size, a need cycle, an unknown place or a named item that is not there.
- **MP3a/b:** the meta's bytes round-trip and refuse bad input; two machines with the same header play the same run; a guest's own save never changes the run; a purchase in the hub reaches a circle run started while recording.
- **MP4b:** a fully unlocked save leaves no card, relic, sigil, entry rank, perk, pact, folk or islet of the registry locked; the entry asks before overwriting a used slot; the game starts on the slot.
- **MP4:** with the core set alone, no locked id from any site over many seeds; with everything, every id can come.
- **MP5, MP5b:** no Runedust from a room, a win or a fight but the Hollow's shrine and a boss's or mini boss's pile; a pile taken is the save's at once, kept through a loss and a quit; the Hollow appears at least once a biome, off the way, a dead end; a pact raises the piles; a deed is told once; a dev run offers no Runedust and does no deeds; a replay writes nothing.
- **MP5b:** one seat's pick at the shrine leaves every other seat's untouched; the same Runedust for one and two players taking the same share.
- **MP9:** a boss drops 2 and a mini boss 1 different blueprints; an elite at its chance over many seeds; none left, none drop; never one twice a run; kept after a loss and a quit.
- **MP6 to MP14:** each place's purchase applies once, is refused when short, and survives a snapshot; each effect kind changes what it says and nothing else; an islet raised by a seat rises the same on two machines and survives a snapshot mid-rise; one perk a group at most; with every islet, every spawn is within 96 units of the circle and the ring reaches the farthest islet without changing any folk or place.

## Not in this plan

Achievements on Steam (M7); more biomes unlocked by deeds (the open world's own steps); session rules raised by meta (relic slots, bags: a later kind); cosmetic unlocks (hats, staff heads); a second currency; trading between saves; online guests progressing on their own saves (answer 9); a "prestige" or reset of the save.

## Open questions for the owner

Answered on 2026-12-15 ("The owner's answers", 7 to 29). Left for the plan's approval:

1. **How the Rune Hollow costs the run.** Recommended: **all three: a detour off the way, a sealed elite trial, and a shrine where each seat picks Runedust or a power reward.** Alternatives: (a) the detour and the trial only, the dust given to all (simpler, but then taking it costs no power, only risk); (b) the shrine also takes an item: a seat may lay a card or a relic on it for a bigger pile (a second way to trade power, later); (c) a shrine with no fight, a plain side room (a weaker cost: only the time); (d) no new kind: the challenge room's chest becomes the dust-or-power shrine (one room fewer, but the owner asked for a new room type).
2. **Its name and how often:** **the Rune Hollow, one a biome always and a second in about one in four, from the third room on** (recommended), or rarer (only a chance, like the lair)?
3. **Do elites drop Runedust?** Recommended: **no**: they are common, and the Hollow, a room of elites, is where they pay in dust; bosses (15) and mini bosses (8) do.
4. **An elite's blueprint chance:** **0.05** (recommended) or 0.1?
5. **The piles** (a shrine's 20 in the first biome and 30 in the second, each seat's; a boss's 15, a mini boss's 8; the codex 10 and 30): as proposed (recommended, about 65 a run for a party taking the pile about half the time, the dust keeping up with the blueprints' 30 runs), or richer?
6. **The "Unlocked save" entry in every build** (recommended: as the cheat code, every build shows everything, and a player who wants it all at once may have it), or only in development builds?
