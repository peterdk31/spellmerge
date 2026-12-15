# Meta progression: runedust, blueprints, a hub that grows

**Status (2026-12-15): a plan, awaiting the owner's approval.** Planned with the owner on 2026-12-15 (the request and six answers, below). Nothing is built until the owner approves it; the open questions at the end are the owner's to answer first. Phase MP. It is M5 of [docs/PLAN.md](../PLAN.md) ("Meta-progression: hub, unlocks, saving; runs give lasting progression"), the area `gameplay/progression` ([gameplay/progression/README.md](../../gameplay/progression/README.md): "Hub, unlocks, currency and the codex"), built on the hooks the earlier plans left for it: run generation's RG6 (`RunRuleChange`, `RunUnlocks`), the save slots (`core/save`), the open world's first unlock (OW12, decision 18: `world_lower_vaults`), the run loop's run stats (`RunStats`) and the hub awakening's "Start small, grow later" (islets joined by bridges of runes). The DESIGN.md lines it changes are proposed in the same PR ("Changes to DESIGN.md").

## What the owner asked (2026-12-15)

> "let's begin designing a meta progression system! Let's keep it pretty simple at first, but easily expandable."

## Owner decisions (2026-12-15)

The owner's answers in the question selector, the same day:

1. **Earning is hybrid.** Deeds in a run (down a boss, find a reaction, win with four players...) unlock things, and a hub currency earned every run pays for hub growth and upgrades.
2. **What unlocks give:** hub growth (the island grows by islets joined by rune bridges, as in [hub-awakening.md](hub-awakening.md)'s growth mockups), and, in the owner's words: "More cards, relics and sigils can be unlocked when blueprints are found. Base stats can be increased at a tome. More cards to the starter builds at the armory. More starting gold. More enemy gold drop. Cards have a higher chance of dropping a tier higher. More health pickups can drop."
3. **Power:** small permanent boosts are allowed, not only variety.
4. **The start pool:** a new save starts with a core set of cards, relics and sigils; the rest are unlocked. The hub's cheat code (`allcards`) still gives everything.
5. **Also in the first plan:** rescued hub folk (characters found in runs move into the hub, each opening a place on a new islet: the tome, a blueprint table, ...); codex rewards (a codex records each reaction, combo and foe the first time; filling parts pays currency or blueprints); pacts (optional harder run settings chosen in the hub, each paying more currency); run perks (a free altar reroll, a cheaper Spellmerger merge, a faster co-op revive, a key at the start).
6. **Blueprints** are found in a run and kept even if the run is lost, but the card, relic or sigil only unlocks once it is built at the hub with the currency.

## What the players see

- **A run pays.** The run-end screen adds one line under the stats: the **runedust** the party earned (rooms cleared, bosses down, the win, the pacts' bonus), and any blueprint found, folk rescued or deed done, each with its icon. A lost run still pays for what it cleared, and keeps what it found.
- **Blueprints are loot.** Now and then a chest in a boss, secret, treasure or challenge room holds a **blueprint**: a rolled sheet of light in the tier colour of what it draws (a card, a relic, a sigil not yet unlocked). Taken, it is the save's at once ("Blueprint kept"), whatever happens to the run.
- **Folk are found.** A caged living staff sits in a special room (the first in the first biome's boss room). A wizard's spell striking the cage free sends it up in a beam: "See you at the Landing!" It moves into the hub once its islet is raised.
- **The hub grows.** At the Runekeeper, runedust raises an islet out of the void beside the island, its bridge of runes lighting one glyph after another. On each islet a rescued folk keeps a place: the **blueprint table** (blueprints built into unlocks), the **tome** (base stats), the **pact stone** (harder runs for more dust), the **codex** (what the party has found), the **perk satchel** (run perks). The first island stays as it is: the circle, the Armory, the campfire, the altar, the training ring and the Runekeeper.
- **New things come into runs.** A card built at the blueprint table can drop from the next run on; a tome rank makes every wizard a little sturdier; the Armory's starter builds get an extra card each.
- **Nothing is in the way.** Death to a new run stays about 3 seconds: every new place is on an islet off the first island, and the circle and the spawns do not move ("Short loops", docs/DESIGN.md).

## What is there (main, 2026-12-15)

- **The save** (`core/save`): three slots, each one `SaveFile` (a ConfigFile): flags (`has_flag`, `set_flag`, `flags_among`), the slot card's stats (`record_run`, playtime). The HUD's save keeper (`hud/panels/save_keeper.gd`) is the one writer during play, outside the simulation: it hears `run_summary_told` and `unlock_gained` after the steps and writes them, never while a replay plays (so a guest's machine, which plays the host's live replay, writes nothing).
- **The run's unlocks** (RG6): `RunUnlocks` (core/sim), at most 64 flags of 48 characters, worked out from the host's save (`Run.unlocks_now`: only the flags some `RunRuleChange` names, `RunDefinition.flags()`), carried in the replay's header (format 28 today; a replay of another format is refused), read as `Sim.unlocks`. **A recording starts at the hub** (`Flow._return_to_hub`: `frames.restart`); a run from the circle starts inside the hub's recording (`_start_run_from_stone`: `start_run`, then `Tick.begin_run`), so it takes the header's unlocks, the save as the hub started. A `RunRuleChange` (core/base, in `RunDefinition.changes`) changes one number of the run when its flag is set: a kind rule, the map, the scaling, a run stat (`RunStats.ROWS`), the world's biomes held.
- **The party into a run** is simulation state: Flow builds it from the hub (`Armory.party`) and hands it to `start_run(seat, party)`. This plan hands the hub's meta the same way.
- **The first unlock** (OW12, decision 18): `world_lower_vaults`, sent by the Run area once both bosses of a world of two are down, written by the save keeper; the next run's world holds one more biome.
- **Run stats** (`RunStats.ROWS`, each player's, the Rewards area's): `reward_choices`, `start_coins`, `price_scale`, `map_reveal`, `secret_sense`, `fountain_pool`, `start_reward_rerolls`, `loot_cards`, `loot_lean`, `loot_luck`. Relics and rule changes change them.
- **Session rules** (`SessionRules`, in the header): the bags' sizes and `relic_slots` (2, up to 10), each named there as "meta progression's hook".
- **The pools, by site:** foes' cards (`RewardCards.gather`, every card the registry has; `RunContent` holds the cards); chest tables (`content/rewards/*.tres`) naming relics and sigils line by line; staff rolls' own lists of cards and sigils (`content/staff_rolls/*.tres`); every relic gathered from the registry in `gameplay/rewards/rewards.gd`; sigils gathered in the inventory; the bots' shopping (`bench/bots/bot_shop.gd`). Loot tiers are five (`LootTier`). Coins come from foes (`EnemyBase.coins`, `coin_drop_chance`); potions only from chests and altars: no foe drops health today.
- **The run's tally** (`RunTally`, gameplay/run): per seat foes, damage, coins, cards, merges, rooms, times downed; the run's seed, outcome and time. No bosses, reactions or builds counted.
- **The hub** (hub awakening, built): a small island, about a screen, in a deep void; the Runekeeper, the great rune circle, the Armory (four starter builds, `content/starter_builds`), the training ring, the campfire, the altar; the island's shape (`content/rooms/hub/hub.shape.json`) already takes several outlines; growth by islets was chosen (its answer 23) and left to M5. The cheat code (`hud/widgets/cheat_code.gd`, `allcards`) gives every card in the hub, never in a run (RL8).
- **The progression area** (`gameplay/progression`): empty; its events are defined (`unlock_gained(unlock_id)`, `currency_changed(currency_id, amount)`), and it listens to `run_ended`.

## What changes for existing features

| Feature | Today | After the plan | Step |
| --- | --- | --- | --- |
| `SaveFile` | flags, a slot's stats, playtime | **kept**, and a `[meta]` section: runedust, entries built and their ranks, deeds done, blueprints found, folk rescued, the codex's seen ids and pages paid, the save's meta version. A save with no section reads as a new one's (plus the old-save grant, open question 2) | MP1 |
| `RunUnlocks` and the header | up to 64 flags | **kept** as the flags; **beside it** `RunMeta` (core/sim): the save's meta as the hub takes it, in the header; the format grows by one (older replays refused, as at every format change) | MP3a |
| A run from the circle | takes the hub's header | **kept**, and also takes the hub's meta state as it stands (purchases, pacts, perks), handed by Flow with the party | MP3a |
| `Run.unlocks_now` | the flags rule changes name | **kept**, and `meta_now` beside it, the frames service's meta source | MP3a |
| Every card, relic and sigil in every run | all of them | **changed:** only the unlocked ones enter any roll site (foes' cards, chest and altar lines, staff rolls, relic and sigil gathers, elites' staffs, bots), through one shared predicate; a card, relic or sigil with no blueprint rule is in the core set and always unlocked | MP4 |
| The cheat code | every card in the hub | **kept**, everything, locked or not, hub only | — |
| Starter builds | fixed | **kept**, and each lists its own rank cards, which the Armory's ranks add to its bag | MP11 |
| `RunStats.ROWS` | 10 rows | **kept**; **new:** `coin_drop_scale`, `heal_drop`, `merge_price_scale`, `start_keys`, `revive_scale` | MP6, MP14 |
| Foes' drops | coins, cards, keys | **kept**, and a small healing potion at the `heal_drop` chance (0 by default: nothing changes until a rank is built) | MP6 |
| `unlock_gained(unlock_id)` | the world's biome (a save flag) | **kept** for flags; a deed done is told as `deed_done(id)` and recorded in `[meta]`, carried by `RunMeta` (a bare flag would never reach a run: `unlocks_now` carries only flags a rule change names) | MP5 |
| `currency_changed(currency_id, amount)` | defined, unused | **used** by Progression with `&"runedust"` and the change (a payment's minus, an earning's plus); the save keeper adds it | MP5, MP6 |
| The run-end screen (`hud/panels/end`) | the run's stats | **kept**, and the run's earnings and finds | MP5 |
| The hub's shape | one island | **kept** as the first island; islets are outlines of their own, laid when built | MP7 |
| The awakening's ring 3 | reaches the island | **kept**, its reach grown to the farthest islet built; its "touches nothing else that matters" test covers the folk and their places | MP7 |
| The Runekeeper | wakes the island, speaks | **kept**, and sells islets and its boons | MP6, MP7 |
| Chest tables (`content/rewards`) | cards, staffs, sigils, relics, potions, coins | **kept**, and a blueprint line in `boss`, `secret`, `treasure` and `challenge` | MP9 |
| `world_lower_vaults` | its own rule change | **kept** as it is | — |

## The model

### Who owns what

| Part | Where | Why there |
| --- | --- | --- |
| The save's meta section, its reading and writing | core/save (`SaveFile`, `SaveMeta`) | the save is core's; only the view writes it |
| What an unlock or upgrade is (data) | core/base (`MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`, `PactBase`, `PerkBase`, `FolkBase`, `CodexPage`) | read-only content shared like a card |
| Unlock and upgrade content | `content/meta/<id>/`, and a blueprint rule in the content's own `.tres` | one folder each; no list |
| The run's meta (taken at a start, in the header) | core/sim (`RunMeta`) | as `RunUnlocks` |
| Earnings, deeds and their facts, the hub's payments, folk and blueprints met in a run | gameplay/progression (`progression.gd`, new) | the M5 area; simulation, hashed |
| Whether an item may enter a run | core/base (`MetaPools.allows(id, meta)`), called at every roll site | one predicate, many readers |
| Run stats a meta effect changes | gameplay/rewards (as now) and the areas that read the new rows | `RunStats` is theirs |
| Wizards' base stats | gameplay/player (at a seat's wizard's standing) | it stands the seats' wizards |
| The hub's islets and bridges | content/rooms/hub, core (sockets), gameplay/flow (the hub's layout), gameplay/feel (the look), tools (the bake) | as the hub is today |
| Menus at the hub's places, the codex's record, the run-end line | hud | per-player menus; the save keeper writes |

### An unlock or an upgrade is one folder

Every kind of unlock is new data in a new folder; nothing central is edited to add one ("New content = new files", AGENTS.md). Two shapes:

**1. A hub entry** (`content/meta/<id>/<id>.tres`, a `MetaEntry`, core/base, found by the registry under `meta`): one thing the save can gain, with its icon, its `assets.json` and its own test `test_<id>.gd`. Deleting the folder removes it from the hub and from every save's effect (a save that built it keeps the id, which then means nothing; the README forbids reusing a deleted entry's id).

| Field | Meaning |
| --- | --- |
| `id`, `display_name`, `description`, `icon` | as a card's; the text says the effect plainly ("+5% most health a rank") |
| `place` | the hub place that offers it: `runekeeper`, `armory`, or a folk's place (`FolkBase.place`: `blueprint_table`, `tome`, `pact_stone`, `perk_satchel`, `codex`). The known places are those two and every folk's; a new place comes with its folk's folder |
| `ranks` | how many times it can be built (1 for most; 3 for a tome stat) |
| `costs` | the runedust each rank costs, in order (`costs.size() == ranks`) |
| `earned_by` | `BUY` (runedust only, at its place), `DEED` (built free when its deed is done: `deed`, a `DeedRule`), `FOLK` (a folk rescued, then bought: an islet) |
| `needs` | entry ids built first (an islet before its place's entries); checked acyclic by the validator |
| `effects` | a list of `MetaEffect`, each applied once per rank built (below) |
| `order` | its place in its place's menu |

**A `MetaEffect`** (core/base) is one change, as data, of one of these kinds (a new kind is a row of `MetaEffect.KINDS`, its one consumer, and a test; never a change to the entries):

| Kind | What it changes | Read by | First used for |
| --- | --- | --- | --- |
| `RUN_STAT` | a `RunStats` row, set, add or times (a `StatChange`) | Rewards and the rows' readers, at the run's start (`run_stats_ruled`, as rule changes do now) | starting gold, enemy gold, the tier chance, health drops, perks |
| `RUN_RULE` | one number of the run definition (an embedded `RunRuleChange`, its flag the entry's) | Run (`RunDefinition.changed_by`) | pacts |
| `WIZARD_STAT` | a seat wizard's stat, times: `most_health`, `power`, `move_speed`, and `staff_regen` (every held staff's mana regen: a staff sets its pool and regen, docs/DESIGN.md, so it is read where a staff's pool is made) | Player as it stands a seat's wizard; the staff's pool for `staff_regen` | the tome |
| `STARTER_CARD` | the next of each starter build's own rank cards (`StarterBuild.rank_cards`, in the build's folder) joins its bag | Flow's Armory, as it hands a run the build's loadout | the Armory's ranks |
| `ISLET` | an islet of the hub (`islet`, a folder of `content/rooms/hub/islets/`) | Flow (the hub's layout) | hub growth |

Session rules (a relic slot, a bag's size) are left out of the first version: their place is where the meta's source is built (`meta_now`, written into the header's rules once), never Frames, so they are not applied twice; a later step adds the kind.

**2. A blueprint rule in the content's own folder.** A card, relic or sigil that is not in the core set says so in its own `.tres`: `blueprint` (a `BlueprintRule` sub-resource on `SpellComponent` and `ItemContent`): either **found** (the default: its blueprint drops in chests and is built at the blueprint table for `cost`, by default its tier's price) or **a deed** (`deed`, a `DeedRule`: unlocked free once done, no blueprint, no cost). No rule: the core set, unlocked on every save. So a new card is unlocked by default, and locking it is one line in its own file; deleting the card deletes its lock; no list of the core set exists to edit. There is one way to lock an item, and the pool predicate reads only this rule.

**Kinds of their own, each a folder with its test** (all found by the registry):

- **A pact** (`content/pacts/<id>/`, a `PactBase`): its text, its `changes` (`MetaEffect`s of kind `RUN_RULE`, `RUN_STAT` or `WIZARD_STAT`), its `bonus` (the runedust share it adds: 0.25 is +25%), the entry or deed that unlocks it.
- **A run perk** (`content/perks/<id>/`, a `PerkBase`): its text, its `effects` (`RUN_STAT` for its seat), the entry that unlocks it.
- **A folk** (`content/folk/<id>/`, a `FolkBase`, a living staff with its look and lines, as the Runekeeper's): the place it keeps, the islet it lives on, its `order` among the folk to rescue (the first is the Wright), its lines (rescued, at its place).
- **A codex page** (`content/codex/<id>/<id>.tres`, a `CodexPage`): what it records (`reactions`: every reaction of `content/spells/reactions.tres`; `foes`: every enemy and boss; `combos`, from MP12b) and its **milestones** (every N entries: runedust; the full page: a named blueprint).
- **An islet** (`content/rooms/hub/islets/<id>/`): its outline (shape JSON), its socket on the first island, its baked floor and rune field, the place zones its folk's props stand in. The first island offers fixed sockets round its coast (six); an islet names one, and the validator refuses two on one socket.

### Deeds

A deed (`DeedRule`, core/base, a field of the entry, pact or blueprint rule it unlocks) is a list of conditions on one run, all of which must hold, checked once at its end by Progression. Each condition is a `fact`, an `at_least` or an `at_most`, and an optional `id`. **The facts are Progression's own state**, counted in the run from events it hears (hashed, snapshotted), apart from the tally: `won`, `players` (seats that took part), `rooms` (the party's rooms cleared, each room once), `bosses_down` (by id), `reactions_found` (distinct reactions fired by seats' spells), `seats_downed` (times any seat went down), `distinct_builds` (different starter builds among the seats), `pacts_on`.

- "Down the Old Broom" is `bosses_down, id = old_broom, at_least 1`; "win with four players" is `won ≥ 1` and `players ≥ 4`; "down the Old Broom with no seat downed" adds `seats_downed ≤ 0`.
- **Done once, kept:** Progression tells `deed_done(id)` at the run's end; the save keeper records it in `[meta]`; `RunMeta` carries the deeds done, so a deed's unlock enters every later run by the same one way.
- The open world's `world_lower_vaults` stays its own `RunRuleChange`, as it is.

### The currency: runedust

**Proposed name: runedust** (open question 1): the glittering dust a run shakes loose from the runes of everything it breaks, gathered by the Runekeeper's island. It fits the hub's runes, the void's motes and the game's own words, and names nothing from another work. It is the save's, not a seat's, and it is never spent in a run: coins stay the run's money; runedust is counted in the run and paid out at its end.

**Earned per run, the party's** (one sum, however many play; the numbers are a first sketch, "Balance"):

| Source | Runedust |
| --- | --- |
| a room cleared (the party's, each room once) | 2 |
| a biome's boss down | 10 |
| the run won | 15 |
| each pact on | × (1 + its `bonus`), summed over pacts |
| a codex milestone (outside the run, as it is recorded) | the page's milestone |

- Worked out by Progression at `run_ended` from its facts and the run's pacts; told once (`meta_earned(dust, deeds, finds)`), shown on the run-end screen, written by the save keeper.
- **A run quit** to the main menu is a machine's own request (`main_menu_requested`, not a command), and no `run_ended` follows: it pays nothing; blueprints and folk found before the quit are kept, as they were written when found (open question 11).
- **Dev tools pay nothing:** a run in which a dev command was applied (`dev_give_requested`, `dev_spawn_requested` and the like, seen by Progression as the commands they are) earns no runedust and does no deeds; blueprints and folk are not offered in it. The hub's cheat code reaches no run already (RL8), and the codex records only in runs (open question 12).

### One writer: the save keeper

Everything that changes the save's meta reaches it as an event heard after the steps, and the save keeper alone writes it, **as a change, never a total**: `currency_changed(&"runedust", amount)` adds `amount` (a payment's minus, a run's plus), `meta_built` raises a rank, `deed_done`, `blueprint_found` and `folk_rescued` add an id. The codex keeper (below) hands its milestone payments to the save keeper the same way. So a codex payment made while the hub stands is never overwritten by the hub's balance, and nothing is written while a replay plays.

### Co-op: whose save

- **Local seats share the slot.** Every seat on the machine plays the slot in play; what any seat earns, finds or rescues is the slot's. Any local seat may spend at the hub's places (no-waiting rule 1: nobody's pick waits for or overrides another's). Two seats buying the last rank in one tick: the commands are applied in seat order, the lowest seat first; the second is refused ("Already built").
- **Online is the host's save.** As run generation's decision 3 already says: the hub takes the host's meta, every machine plays by it, and only the host's machine writes it. A guest's own save gains nothing (open question 3).
- **Who may spend online** (open question 4): the simulation knows a seat's machine only through what the header says, so `RunMeta` carries **the host's seats** (a mask, set by the host as it starts the hub's recording), and Progression refuses a purchase, pact or perk command from any other seat when the owner so decides.

### The pool filter (decision 4)

- **One predicate, every site:** `MetaPools.allows(id, meta)` (core/base, pure): true for an item with no blueprint rule, or one whose blueprint is built, or whose deed is done. Every roll site calls it: foes' cards (`RewardCards.gather` and `RunContent` take the meta), chest and altar lines that name relics and sigils (a line naming a locked item is skipped as a tier with nothing in it is), staff rolls' card and sigil lists (`StaffRoll`), the relic gather in `rewards.gd` and the sigil gather, elites' rolled staffs (they drop), the bots' shopping. Enemies' own staffs are content of their own and keep their cards.
- **A tier left with no item** falls to the next lower, as today (`LootTier`).
- **Tests and bots** run with a meta of everything built (`RunMeta.everything()`, the default of a test's host and of `tests/bots/playtest.gd`), so the existing reward, loot and combo tests are unchanged; `test_meta_pool.gd` plays every site with the core set alone and finds no locked id over many seeds.

**The core set** (open question 5; proposed): every card of complexity 1 (33) and every card of a starter build; the relics Ember Ward, Rime Ward, Spark Ward and Splitting Seed; the sigils `cast_when_hurt`, `cast_when_still`, `cast_when_full` and `staff_souls` (the Warden's). Locked: about 50 cards of complexity 2 and up, the relics Echoing Bell, Big Bang, Hollow Mantle, Kindred Braid and Void Step, the sigils `cast_when_close`, `cast_on_kill`, `cast_after_move`, `cast_when_drained` and `cast_every_beat`. A new save sees about half the game's cards; a few deeds (below) unlock a fabled card each.

### Blueprints (decision 6)

- **Where they drop:** a blueprint line in the `boss`, `secret`, `treasure` and `challenge` chest tables (about 12% of each, open question 9), and the codex's full pages. A line rolls among the found-kind blueprints the run's meta has neither found nor built (purpose `blueprint_pick`, keyed by room, counted), by the drawn thing's tier weights; none left: the line is a chest's coins. A run never offers one blueprint twice (the run's found list, Progression's state).
- **Taken, kept:** a blueprint is an item (`ItemKinds.BLUEPRINT`, its id the drawn thing's) that goes straight to the save: Progression tells `blueprint_found(seat, id)` as it is taken, the save keeper writes it after the steps; the run's end, won or lost, changes nothing. It takes no bag slot.
- **Built at the blueprint table** (the Wright's islet): the table lists the found blueprints with their cost (by default by tier: uncommon 20, rare 35, very rare 60, fabled 100); building one is the command `meta_build_requested(id)`, and the thing is in the pools from the next run.

### Hub folk (decision 5)

- **A cage in a run:** the prop `folk_cage` (content/props, a living staff in a rune cage) stands in a special room (treasure, secret, challenge; at most one a world), holding the first folk of `FolkBase.order` the meta has not rescued. **Only a seat's spell breaks it** (a foe's shot or a boss's sweep never does), so a fight never frees it by chance. **The first, the Wright** (the blueprint table), stands in the first biome's boss room until rescued, so the first boss down brings the first islet within reach.
- **Freed, kept:** `folk_rescued(seat, id)`, written at once as a blueprint is, run won or lost; the folk rises in a beam (Feel's departure look, its own).
- **At home:** a rescued folk makes its islet buyable at the Runekeeper (the islet entry's `earned_by = FOLK`, open question 8). Raised, the islet holds the folk and its place.
- **The first five** (roles proposed; names original): the **Wright** (blueprint table), the **Scribe** (the tome), the **Binder** (the pact stone), the **Archivist** (the codex), the **Steward** (the perk satchel).

### The hub's places

| Place | Where | Kept by | Offers | Step |
| --- | --- | --- | --- | --- |
| **The Runekeeper** | the landing, first island (as now) | the Runekeeper | runedust's balance; islets; its **boons**: starting gold, enemy gold, the tier chance, health drops | MP6, MP7 |
| **The Armory** | first island (as now) | — | the builds as now; ranks that add each build's rank cards | MP11 |
| **The blueprint table** | the Wright's islet | the Wright | building found blueprints | MP9 |
| **The tome** | the Scribe's islet | the Scribe | base stats by rank | MP10 |
| **The pact stone** | the Binder's islet | the Binder | pacts for the next run | MP13 |
| **The perk satchel** | the Steward's islet | the Steward | run perks | MP14 |
| **The codex** | the Archivist's islet | the Archivist | the pages; milestones paid | MP12 |

- **A place's menu** is per-player, as the builder and the Armory are: a seat's A at the place opens it for that seat only, the game going on for everyone (no-waiting rules 1 and 2). It lists the place's entries with their rank, cost and effect, greyed when the balance is short or a need is unmet.
- **A purchase is a command** (`meta_build_requested(entry)`, appended to `InputFrame.COMMAND_NAMES`), applied at the next tick's start by Progression in the hub: it checks the hub's meta state (the header's meta and everything bought since, hashed), takes the cost, raises the rank, and tells `meta_built(entry, rank)` and `currency_changed(&"runedust", -cost)`; the save keeper writes both after the steps. Every machine in the hub sees the same purchase.
- **A run from the circle takes the hub's meta state as it stands** (header meta, purchases, pacts, each seat's perk), handed by Flow to `start_run` beside the party, so what was bought a moment ago is in the run; the run's `Tick.begin_run` renews the hub's areas only after the hand-over. The next landing's recording reads the save, which holds the same.
- **An islet built** rises in the hub at once (its outline laid in a room layer as connected biomes lays a room, its bridge's runes lighting one glyph a frame from the coast out, Smooth), not at the next landing.
- **The places stand off the first island.** The circle, the spawns and the Armory never move; the hub awakening's rule holds ("every player spawn within 96 units of the circle's area"; "nothing new stands between a spawn and the circle"). The awakening's ring 3 reaches the farthest islet built (a reach per islet, a test pinning it to the farthest floor).

### Pacts (decision 5)

- **Chosen at the pact stone** by any seat (a per-player menu, each pact a toggle, the command `pact_toggled(pact)`): a party setting of the hub (`HubRules.pacts`, hashed), shown on the circle's line ("Pacts: Thin Veil, Lean Purse"). The run starts when everyone steps into the circle, as now: stepping in is each player's consent, the door rule (open question 6).
- **Into the run** with the hub's meta state (above); the Run area applies their changes after the save's (`RunDefinition.changed_by`), Progression their bonus at the end.
- **The first three** (proposed; numbers on existing targets only):

| Pact | Changes | Bonus | Unlocked by |
| --- | --- | --- | --- |
| **Thin Veil** | foes' health and the room budget × 1.25 (the depth scaling's start and end, `SCALE_DEPTH_START`/`END`) | +25% | the Binder rescued |
| **Lean Purse** | `coin_drop_scale` × 0.7 | +20% | a deed: win a run |
| **Brittle Staff** | each wizard's most health × 0.75 (`WIZARD_STAT`) | +30% | a deed: down the Old Broom with no seat downed |

### Run perks (decision 5)

- **How they apply is open question 7.** Recommended: **each seat picks one perk** for the next run at the perk satchel, as it picks a build at the Armory (`perk_picked(perk)`, a seat's own pick, never waiting for another's, carried with the hub's meta state). Perks are unlocked with runedust at the satchel; a second perk slot is an entry.
- **The first four** (proposed): **Spare Rune** (`start_reward_rerolls` +1: a reroll, which can also refresh an altar's items, run loop answer N), **Merger's Thumb** (`merge_price_scale` × 0.75), **Quick Hands** (`revive_scale` × 0.7: a revive takes 70% of its time; read by gameplay/coop), **Pocket Key** (`start_keys` +1).

### The codex (decision 5)

- **What it records:** each reaction that fires for a seat's spell and each foe and boss a seat downs, the first time on this save, **in runs only** (the hub's cheat code and training dummies never fill it). Combos follow in MP12b: today a card's `combos/<id>.json` is a test scenario, so a combo found needs a defined match (its `cards` as a contiguous run on one staff, told by Spells as it compiles the staff, `combo_cast(seat, combo)`) and the combos' cards loaded through `core/registry`.
- **Outside the simulation:** the HUD's codex keeper (beside the save keeper) holds the slot's seen ids in memory (read once as the slot is chosen), hears `reaction_triggered` and the downed foes after the steps, and shows its toast ("New in the codex: Shatter"). Nothing of it is in a run's state. It writes nothing itself: new ids and milestone payments go to the save keeper.
- **Paid by milestones:** each page's milestones (proposed: every 5 entries, 10 runedust; the full page, a named blueprint) are paid as they are reached; the hub shows them from its next start (each landing). The pages are read at the codex place, a per-player menu: what each entry is, where it was first met; unknown entries as their silhouette.
- **Guests online** see nothing written (their machine plays a replay); whether a guest's machine may keep its own codex is part of open question 3.

### Data in the run: `RunMeta`

**Every boost, pool filter, pact and perk enters a run one way:** from the host's save as the hub's recording starts, plus the hub's choices since, in the run's start; nothing is read from the save during a run (docs/DESIGN.md, "One game, the same everywhere"; core/sim/README.md, "A run's start").

- **`RunMeta`** (core/sim, plain data, beside `RunUnlocks`): the entries built and their ranks (sorted ids, a byte of rank each), the deeds done, the blueprints found but not built (for the drop pick), the folk rescued (for the cage pick), the runedust balance (for the hub's payments), the host's seats (a mask), and, for a run, the pacts and each seat's perk.
- **Its bytes** are read as strictly as a frame: plain ids, in order and each once, within limits (two-byte counts: up to 1,024 entries, 512 blueprints and 256 deeds, ids of 48 bytes); the header's format grows by one.
- **Two ways in, one shape:** a recording's start (the hub, at each landing; a replay's play) takes it from the header, which the host fills from `Run.meta_now` (the frames service's meta source: the save's `[meta]`, ids the registry has); a run from the circle takes the hub's meta state, handed by Flow with the party (above). A guest's machine never calls `meta_now`.
- **Its effects** are worked out from it once at the start, never stepped: `MetaEffects.of(meta, registry)` (core/base, pure) gives the run stats' changes, the rule changes, the wizards' stats, the starter cards, the pools' predicate and the islets, each handed to its reader as rule changes are now. Snapshots and hashes take `sim.meta` as they take `sim.unlocks`.

### Older saves

- **A save from before MP1** has flags, stats and playtime and no `[meta]` section: it reads as a new save's meta (no runedust, nothing built, the core set), its flags kept (`world_lower_vaults` still adds its biome).
- **The old-save grant** (open question 2, proposed): the first time such a slot is chosen for play (not when the menu reads the slots' cards), the save keeper adds 10 runedust a run recorded (`runs`), at most 300, and sets the meta version, once.
- **A later meta version** only adds keys; an id the registry no longer has is kept in the file and ignored (a card deleted, an entry removed), so a save never breaks on content changing.

## Balance: a first sketch

Numbers are the plan's first guess, data in the entries' folders, tuned at the owner's playtest (MP16). The aim: the first purchase after one or two runs, an islet every two or three, the whole first version owned in about 100 runs of the average kind (lost and won as players play them), no single boost large.

**Earnings** (the table above): a run lost in the first biome about 10 to 20; a won run of today's world (two biomes, two bosses) about 60 to 75; with all three pacts, about 1.75 times.

**Costs:**

| What | Ranks | Cost each rank | Effect a rank | All |
| --- | --- | --- | --- | --- |
| Islets (five) | 1 each | 40, 80, 120, 160, 200 by how many are built | a place | 600 |
| Runekeeper: Full Purse (starting gold) | 3 | 25, 50, 90 | `start_coins` +15 | 165 |
| Runekeeper: Rich Dead (enemy gold) | 3 | 30, 60, 100 | `coin_drop_scale` +0.1 | 190 |
| Runekeeper: Lucky Find (a tier higher) | 3 | 40, 80, 140 | `loot_luck` +0.15 | 260 |
| Runekeeper: Mending Drops (health) | 3 | 25, 50, 90 | `heal_drop` +0.03 a foe (a small healing potion) | 165 |
| Tome: Vitality, Might, Focus, Stride | 3 each | 30, 60, 100 | most health +5%, power +3%, staff regen +5%, move speed +3% | 760 |
| Armory: a rank card a build | 2 | 30, 60 | each build's next rank card in its bag | 90 |
| Blueprints (about 55 found-kind) | 1 | by tier: 20, 35, 60, 100 | the thing in the pools | about 2,000 |
| Perks (four) and a second slot | 1 | 40; the slot 120 | a perk | 280 |
| Pacts | — | unlocked by folk and deeds, free | — | — |
| **All** | | | | **about 4,500** |

**The power ceiling** (decision 3, small boosts): a wizard with every tome rank has +15% most health, +9% power, +15% staff regen, +9% move speed; every Runekeeper rank gives +45 starting coins, +30% coins, `loot_luck` +0.45 and a 9% healing drop a foe. The bots' clear times with and without are printed (MP15); the starter balance test, which compares builds with each other, holds with every build's rank cards in (MP11).

**Deeds** (first set, proposed, data in their folders): down the Old Broom (the relic Big Bang unlocked), win a run (the pact Lean Purse), win with four players (the fabled card `penta`), find ten reactions in one run (`possess`), clear a world with every seat on a different starter build (`portal`, `distinct_builds`).

## Events (first version)

All defined in `core/events/events.gd`, sent from the simulation (Progression) and heard by the HUD after the steps, as `unlock_gained` is today:

- `unlock_gained(unlock_id)` (kept): save flags, as now.
- `currency_changed(currency_id, amount)` (kept, now used): `&"runedust"` and the change, a payment's minus or a run's plus.
- `meta_earned(dust, deeds, finds)`: the run's pay, at its end (the run-end screen).
- `deed_done(id)`, `meta_built(entry, rank)`: the save keeper records them; Feel raises an islet built.
- `meta_build_refused(seat, entry, why)`: short, a need unmet, already built, not the host's seat.
- `blueprint_found(seat, id)`, `folk_rescued(seat, id)`: kept at once by the save keeper; the HUD's toast.
- `combo_cast(seat, combo)` (Spells, MP12b): the codex's.
- The commands `meta_build_requested(entry)`, `pact_toggled(pact)` and `perk_picked(perk)`, appended to `InputFrame.COMMAND_NAMES`, each byte by merge order.

## Determinism, snapshots, 1–4 players

- **One shape, two ways in:** the meta enters at a recording's start (the header) or a circle run's start (the hub's state, handed with the party) and nowhere else; `test_determinism.gd` and `test_content_determinism.gd` run with a full meta and the core set; `test_snapshot_game.gd` restores a run with pacts, ranks and perks; a test buys in the hub and starts from the circle while recording, and the run has the rank and the pact.
- **The hub's payments are commands** applied at a tick's start in seat order, so two machines in one hub agree, and a recording of the hub plays them back. Nothing is written by the simulation; the save keeper writes changes, not while a replay plays.
- **Fair from 1 to 4 players:** the pay is the party's and does not grow with seats (four players do not earn four times); perks are per seat; pacts and boosts are the party's.
- **Nobody waits:** every place's menu is a seat's own, the game going on; the islet rises while everyone plays.

## Changes to DESIGN.md

Proposed in this PR, with the owner's words of 2026-12-15:

- **"Starting cards"** gains, at its end: "A new save starts with a core set of them, and of the relics and sigils; the rest are unlocked by blueprints found in runs and built at the hub (the owner, 2026-12-15: "More cards, relics and sigils can be unlocked when blueprints are found"; [docs/milestones/meta-progression.md](milestones/meta-progression.md)). The hub's cheat code still gives every card."
- **"Growing power fantasy"** gains: "Across runs, meta progression adds small permanent boosts (the owner's answer of 2026-12-15: small permanent boosts are allowed, not only variety)."
- **"Meaningful choices"**: "relics and meta progression may add choices" becomes "relics add choices, and meta progression adds pacts (harder runs that pay more of the hub's currency) and run perks (the owner's answers of 2026-12-15)".
- **"Discovery"** becomes: "a codex of found reactions, combos and foes whose pages pay, secret interactions, blueprints found in runs, folk rescued who move into the hub, and unlocks through play (the owner's answers of 2026-12-15)."
- **"The hub is where builds are tried"** gains: "It grows with meta progression: islets joined by bridges of runes, each a place a rescued folk keeps (the owner, 2026-12-15)."

## Steps

One PR a step, one session each, each with its tests; in order unless "In parallel with" says otherwise. Every step comes after the owner approves this plan. A step that changes simulation state runs the determinism and snapshot tests.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| MP1 | **The save's meta:** `SaveMeta` (runedust, entries and ranks, deeds, blueprints found, folk rescued, codex seen and paid, meta version) in `SaveFile`'s `[meta]` section, written as changes; old saves read as new; the old-save grant if the owner wants it | core/save (`save_file.gd`, new `save_meta.gd`, README.md), tests/core/test_save_file.gd, new tests/core/test_save_meta.gd | — | MP2 |
| MP2 | **The data:** `MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`; the registry's `meta` folder and its validator (costs and ranks, needs acyclic, known places, named content exists); `content/meta/README.md` and one example entry (Full Purse) with its test; `blueprint` on `SpellComponent` and `ItemContent` (unset: no change) | core/base (new files, `spell_component.gd`, `item_content.gd`), core/registry, content/meta (new), tests/core | — | MP1 |
| MP3a | **`RunMeta` in the header and the circle run:** the bytes, the header's new format, `Sim.meta`, the frames service's meta source, `Run.meta_now`, the host's seats mask, Flow handing the hub's meta state to `start_run` with the party; `RunMeta.everything()` as tests' and bots' default | core/sim (`run_meta.gd`, `replay.gd`, `frames.gd`, `sim.gd`, `tick.gd`, README.md), gameplay/run (`run.gd`), gameplay/flow (`flow.gd`), tests/core (test_replay, test_determinism, new test_run_meta.gd), tests/support | MP1, MP2 | — |
| MP3b | **The effects:** `MetaEffects.of`, run stats and rule changes of entries applied at the start through the paths rule changes use | core/base (`meta_effects.gd`), gameplay/run, tests/core/test_meta_effects.gd | MP3a | — |
| MP4 | **The pool filter and the core set:** `MetaPools.allows` at every roll site (foes' cards, chest and altar lines, staff rolls, relic and sigil gathers, elites' staffs, bots); `blueprint` set on the locked cards, relics and sigils (data) | core/base (`meta_pools.gd`, `reward_cards.gd`, `run_content.gd`), core/items (`staff_roll.gd`), gameplay/rewards, gameplay/actor (the sigil gather), gameplay/run, bench/bots/bot_shop.gd, content/spells, content/relics, content/sigils (one line each), new tests/gameplay/rewards/test_meta_pool.gd | MP3b | — |
| MP5 | **Earning:** the Progression area born (`gameplay/progression/progression.gd`, joins the tick under a key of `Tick.STEPS`, its README's contract), its facts counted, deeds checked at `run_ended`, the pay worked out and told, dev commands paying nothing, the save keeper writing changes, the run-end screen's line | gameplay/progression (new), core/events/events.gd, core/sim/tick.gd, hud/panels/save_keeper.gd, hud/panels/end/end_panel.gd, tests/gameplay/progression, tests/hud/test_save_keeper.gd | MP3b | MP4 |
| MP6 | **Spending at the Runekeeper:** the place menu (a per-player HUD menu, generic for every place), the command `meta_build_requested`, Progression's hub payments in seat order, `meta_built`, `currency_changed`; the four boons (`start_coins`, new `coin_drop_scale` and `heal_drop` rows, `loot_luck`), foes' healing drop | hud/menus (new `place/`), core/sim/input_frame.gd, gameplay/progression, core/base/run_stats.gd, gameplay/rewards (`loot.gd`, `rewards.gd`), content/meta (four entries), content/props/runekeeper (its place zone) | MP5 | — |
| MP7 | **Islets and bridges:** an islet's folder (outline, socket, bake), the hub laid from the meta's islets, a bridge of runes walked across (`core/` sockets), the islet rising when built, the ring's reach per islet and its "touches nothing" test widened; the islet entries | content/rooms/hub (islets), tools (`ground_shape.py`, `magic_field.py`), gameplay/flow (the hub's layout), core (sockets), gameplay/feel (`hub_field.gd`, the rising), content/meta, tests/gameplay/flow | MP6 | — |
| MP8 | **Hub folk:** `FolkBase`, the `folk_cage` prop (broken only by a seat's spell), the cage's pick in a run, `folk_rescued` kept at once, the folk on their islets, the islet entries' `FOLK` need; the five folk's looks and lines | core/base, content/folk (new), content/props (`folk_cage`), gameplay/run (the cage's room), gameplay/progression, gameplay/feel, content/story | MP7 | — |
| MP9 | **Blueprints:** the blueprint item and its look (Feel, by the drawn thing's tier), the chest tables' line, `blueprint_found` kept at once, the blueprint table on the Wright's islet and building | core/items (`item_kinds.gd`), gameplay/rewards, gameplay/progression, content/rewards (four tables), content/props (`blueprint_table`), gameplay/feel, hud | MP8 | — |
| MP10 | **The tome:** `WIZARD_STAT` (most health, power, move speed, staff regen) applied as Player stands a seat's wizard and a staff's pool is made; the four stats' entries | gameplay/player, gameplay/actor (the stats and the pool), content/meta (four entries) | MP8 | MP11 |
| MP11 | **The Armory's ranks:** `StarterBuild.rank_cards` in each build's folder, `STARTER_CARD`, the Armory's loadout taking them; the starter balance test with every rank card in | core/base/starter_build.gd, gameplay/flow (the Armory), content/meta, content/starter_builds, tests/content/test_starter_balance.gd | MP6 | MP10 |
| MP12 | **The codex, reactions and foes:** `CodexPage`, the HUD's codex keeper and toast (runs only), milestones handed to the save keeper, the codex place's pages | core/base, content/codex (new), hud (codex keeper, codex menu), hud/panels/save_keeper.gd | MP8 | MP13 |
| MP12b | **The codex's combos:** the combo match (a combo's cards as a contiguous run on a staff), the combos' cards loaded through `core/registry`, `combo_cast` from Spells at compile, the combos page | core/registry, core/spells, content/codex, hud | MP12 | — |
| MP13 | **Pacts:** `PactBase`, the pact stone's toggles (`pact_toggled`, `HubRules.pacts`), the circle's line, the run taking them with the hub's meta state, their changes and bonus; the first three | core/base, content/pacts (new), gameplay/flow (`HubRules`), gameplay/run, gameplay/progression, hud | MP8 | MP12 |
| MP14 | **Run perks:** `PerkBase`, the satchel (as the owner answers question 7), the new rows (`merge_price_scale`, `start_keys`, `revive_scale`) and their readers; the first four and the second slot | core/base (`run_stats.gd`), content/perks (new), gameplay/flow, gameplay/rewards (merger, keys), gameplay/coop (revive), hud | MP8 | — |
| MP15 | **Deeds' first set and the bots:** the five deeds as data; the bots spend at the hub between runs in `tests/bots/playtest.gd` (a long bench of 20 runs printing dust earned, ranks bought and clear times, under the shared bench lock) | content/meta, content/spells and content/relics (deed rules), bench/bots, tests/bots | MP10 to MP14 | — |
| MP16 | **The owner's playtest:** a fresh save, five runs; the numbers tuned from it | content/meta (numbers) | MP15 | — |

## Tests (first version)

- **MP1:** a new save's meta empty; a pre-MP1 save reads with its flags and stats and an empty meta (and the grant once, when chosen for play); unknown ids kept and ignored; changes add, never overwrite.
- **MP2:** every entry's `problems()` empty; the validator refuses a cost list of the wrong size, a need cycle, an unknown place or a named item that is not there.
- **MP3a/b:** the meta's bytes round-trip and refuse bad input; two machines with the same header play the same run; a guest's own save never changes the run; a purchase in the hub reaches a circle run started while recording.
- **MP4:** with the core set alone, no locked id from any site over many seeds; with everything, every id can come.
- **MP5:** a won and a lost run pay as the table says; a deed is told once; a run with a dev command pays nothing; a replay writes nothing.
- **MP6 to MP14:** each place's purchase applies once, is refused when short, and survives a snapshot; each effect kind changes what it says and nothing else; with every islet, every spawn is within 96 units of the circle and the ring reaches the farthest islet without changing any folk or place.

## Not in this plan

Achievements on Steam (M7); more biomes unlocked by deeds (the open world's own steps); session rules raised by meta (relic slots, bags: a later kind); cosmetic unlocks (hats, staff heads); a second currency; trading between saves; a "prestige" or reset of the save.

## Open questions for the owner

1. **The currency's name.** Proposed: **runedust** (recommended: the hub's runes, original, says what it is). Others: glints, void pearls.
2. **Older saves:** start them at zero with the core set, or **grant 10 runedust a recorded run, at most 300, once** (recommended: a player who has played before gets a head start)?
3. **Online guests:** **the host's save only; guests gain nothing on their own saves** (recommended for the first version: one writer, no merging of two saves), or guests also earn runedust and keep their own codex from runs they join?
4. **Spending online:** may a guest's seat spend the host's runedust, toggle pacts and pick perks? Recommended: **purchases only by the host's seats** (guests see the menus); pacts and perks by anyone, since they are choices for the run, not the save.
5. **The core set:** as proposed (complexity 1 and the starter builds' cards, four relics, four sigils; about half the game locked), recommended; or a smaller core (about a third) for more to find?
6. **Pacts and the door rule:** any seat toggles a pact at the stone and stepping into the circle is everyone's consent (recommended: the door rule, no leader), or a pact needs every seat at the stone?
7. **Perks:** **each seat picks one for the run** (recommended: a choice each run, as the Armory's build), or every perk bought is always on for everyone?
8. **Islets and folk:** a folk rescued makes its islet buyable, then **runedust raises it** (recommended: both earning ways meet), or the islet rises free on the rescue?
9. **Where blueprints drop:** **chests only** (boss, secret, treasure, challenge; recommended), or also a very rare drop from elites?
10. **The pace:** **about 100 average runs** to own the first version's everything (recommended for a first sketch, tuned at MP16), or faster (about 50)?
11. **A quit run:** **pays nothing** (recommended: a quit is a machine's own request, and paying it would make quitting a way to bank dust), or pays as a loss (it then needs a command of its own)?
12. **Dev tools:** **a run with a dev command pays nothing and does no deeds** (recommended: keeps the save honest), or dev tools pay as normal?
