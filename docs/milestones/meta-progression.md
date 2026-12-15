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
- **Blueprints are loot.** Now and then a chest, a boss or a secret room holds a **blueprint**: a rolled sheet of light in the tier colour of what it draws (a card, a relic, a sigil not yet unlocked). Taken, it is the save's at once ("Blueprint kept"), whatever happens to the run.
- **Folk are found.** A caged living staff sits in a special room (the first in the first run's boss room). Striking the cage free sends it up in a beam: "See you at the Landing!" It moves into the hub as soon as its islet is raised.
- **The hub grows.** At the Runekeeper, runedust raises an islet out of the void beside the island, its bridge of runes lighting one glyph after another. On each islet a rescued folk keeps a place: the **tome** (base stats), the **blueprint table** (blueprints built into unlocks), the **pact stone** (harder runs for more dust), the **codex** (what the party has found), the **perk satchel** (a perk for the next run). The first island stays as it is: the circle, the Armory, the campfire, the altar, the training ring and the Runekeeper.
- **New things come into runs.** A card built at the blueprint table can drop from the next run on; a tome rank makes every wizard a little sturdier; the Armory's starter builds get an extra card each.
- **Nothing is in the way.** Death to a new run stays about 3 seconds: every new place is on an islet off the first island, and the circle and the spawns do not move ("Short loops", docs/DESIGN.md).

## What is there (main, 2026-12-15)

- **The save** (`core/save`): three slots, each one `SaveFile` (a ConfigFile): flags (`has_flag`, `set_flag`, `flags_among`), the slot card's stats (`record_run`, playtime). The HUD's save keeper (`hud/panels/save_keeper.gd`) is the one writer during play, outside the simulation: it hears `run_summary_told` and `unlock_gained(flag)` after the steps and writes them, never while a replay plays.
- **The run's unlocks** (RG6): `RunUnlocks` (core/sim), at most 64 flags of 48 characters, taken at a run's start from the host's save (`Run.unlocks_now`: only the flags some `RunRuleChange` names), carried in the replay's header (format 28 today), read as `Sim.unlocks`. A `RunRuleChange` (core/base, in `RunDefinition.changes`) changes one number of the run when its flag is set: a kind rule, the map, the scaling, a run stat (`RunStats.ROWS`), the world's biomes held.
- **The first unlock** (OW12, decision 18): `world_lower_vaults`, sent by the Run area once both bosses of a world of two are down, written by the save keeper; the next run's world holds one more biome.
- **Run stats** (`RunStats.ROWS`, each player's, the Rewards area's): `reward_choices`, `start_coins`, `price_scale`, `map_reveal`, `secret_sense`, `fountain_pool`, `start_reward_rerolls`, `loot_cards`, `loot_lean`, `loot_luck`. Relics and rule changes change them.
- **Session rules** (`SessionRules`, in the header): the bags' sizes and `relic_slots` (2, up to 10), each named there as "meta progression's hook".
- **The pools:** every card is in every run (`RewardCards.gather`, every card the registry has); relics and sigils come from the chest tables and altars; staffs are rolled (`StaffRoll`) and may carry a card or a sigil; elites drop their rolled staffs. Loot tiers are five (`LootTier`). Coins come from foes (`EnemyBase.coins`, `coin_drop_chance`); potions only from chests and altars: no foe drops health today.
- **The hub** (hub awakening, built): a small island, about a screen, in a deep void; the Runekeeper, the great rune circle, the Armory (four starter builds, `content/starter_builds`), the training ring, the campfire, the altar; the island's shape (`content/rooms/hub/hub.shape.json`) already takes several outlines; growth by islets was chosen (its answer 23) and left to M5. The cheat code (`hud/widgets/cheat_code.gd`, `allcards`) gives every card in the hub, never in a run (RL8).
- **The progression area** (`gameplay/progression`): empty, its events defined (`unlock_gained`, `currency_changed`; it listens to `run_ended`).

## What changes for existing features

| Feature | Today | After the plan | Step |
| --- | --- | --- | --- |
| `SaveFile` | flags, a slot's stats, playtime | **kept**, and a `[meta]` section: runedust, entries built and their ranks, blueprints found, folk rescued, the codex's seen ids and pages paid, the save's meta version. A save with no section reads as a new one's (plus the old-save grant, open question 2) | MP1 |
| `RunUnlocks` and the header | up to 64 flags | **kept** as the flags; **beside it** `RunMeta` (core/sim): the save's meta as a run takes it (entries and ranks, blueprints found, folk rescued, the hub's chosen pacts and perks), in the header of a new format; old replays read with no meta | MP3 |
| `Run.unlocks_now` | the flags rule changes name | **kept**, and `meta_now` beside it, the frames service's meta source | MP3 |
| Every card, relic and sigil in every run | all of them | **changed:** only the unlocked ones enter loot, chests, altars, staff rolls and elites' staffs; a card, relic or sigil with no blueprint rule is in the core set and always unlocked | MP4 |
| The cheat code | every card in the hub | **kept**, everything, locked or not, hub only | — |
| Starter builds | fixed | **kept**, and the Armory's ranks add a card to each build's bag | MP11 |
| `RunStats.ROWS` | 10 rows | **kept**; **new:** `coin_drop_scale`, `heal_drop`, `merge_price_scale`, `start_keys`, `altar_free_rerolls`, `revive_scale` | MP6, MP14 |
| Foes' drops | coins, cards, keys | **kept**, and a small healing potion at the `heal_drop` chance (0 by default: nothing changes until a rank is built) | MP6 |
| `unlock_gained(flag)` | the world's biome | **kept**, for every flag a deed, a build or a rescue sets | MP5 |
| `currency_changed` | defined, unused | **used** by Progression: the hub's balance after a payment or an earning | MP5 |
| The run-end screen (`hud/panels/end`) | the run's stats | **kept**, and the run's earnings and finds | MP5 |
| The hub's shape | one island | **kept** as the first island; islets are outlines of their own, laid when built | MP8 |
| The awakening's ring 3 | reaches the island | **kept**, its reach grown to the farthest islet built | MP8 |
| The Runekeeper | wakes the island, speaks | **kept**, and sells islets and its boons | MP6, MP8 |
| Chest tables (`content/rewards`) | cards, staffs, sigils, relics, potions, coins | **kept**, and a blueprint line in `boss`, `secret`, `treasure` and `challenge` | MP7 |
| `world_lower_vaults` | its own rule change | **kept** as it is: a deed in the new model's words, untouched | — |

## The model

### Who owns what

| Part | Where | Why there |
| --- | --- | --- |
| The save's meta section, its reading and writing | core/save (`SaveFile`, `SaveMeta`) | the save is core's; only the view writes it |
| What an unlock or upgrade is (data) | core/base (`MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`, `PactBase`, `PerkBase`, `FolkBase`, `CodexPage`) | read-only content shared like a card |
| Unlock and upgrade content | `content/meta/<id>/`, and a blueprint rule in the content's own `.tres` | one folder each; no list |
| The run's meta (taken at a start, in the header) | core/sim (`RunMeta`) | as `RunUnlocks` |
| Earnings, deeds, the hub's payments, folk and blueprints met in a run | gameplay/progression (`progression.gd`, new) | the M5 area; simulation, hashed |
| The pool filter | core/base (`RewardCards`, `RunContent`) and gameplay/rewards | where the pools are gathered today |
| Run stats a meta effect changes | gameplay/rewards (as now) and the areas that read the new rows | `RunStats` is theirs |
| Wizards' base stats | gameplay/player (at a seat's wizard's standing) | it stands the seats' wizards |
| The hub's islets and bridges | content/rooms/hub, core (sockets), gameplay/flow (the hub's layout), gameplay/feel (the look), tools (the bake) | as the hub is today |
| Menus at the hub's places, the codex's record, the run-end line | hud | per-player menus; the save keeper writes |

### An unlock or an upgrade is one folder

Every kind of unlock is new data in a new folder; nothing central is edited to add one ("New content = new files", AGENTS.md). Two shapes:

**1. A hub entry** (`content/meta/<id>/<id>.tres`, a `MetaEntry`, core/base, found by the registry under `meta`): one thing the save can gain, with its icon, its `assets.json` and its own test `test_<id>.gd`. Deleting the folder removes it from the hub and from every save's effect (a save that built it keeps the id, which then means nothing).

| Field | Meaning |
| --- | --- |
| `id`, `display_name`, `description`, `icon` | as a card's; the text says the effect plainly ("+5% most health a rank") |
| `place` | the hub place that offers it: `runekeeper`, `tome`, `blueprint_table`, `armory`, `pact_stone`, `perk_satchel`, `codex` (a `StringName`; a new place is a new folder of its own, below) |
| `ranks` | how many times it can be built (1 for most; 3 for a tome stat) |
| `costs` | the runedust each rank costs, in order (`costs.size() == ranks`) |
| `earned_by` | `BUY` (runedust only, at its place), `DEED` (unlocked free when its deed is done: `deed`, a `DeedRule`), `BLUEPRINT` (a blueprint found, then bought), `FOLK` (a folk rescued, then bought) |
| `needs` | entry ids built first (an islet before its place's entries); checked acyclic by the validator |
| `effects` | a list of `MetaEffect`, each applied once per rank built (below) |
| `order` | its place in its place's menu |

**A `MetaEffect`** (core/base) is one change, as data, of one of these kinds (a new kind is a row of `MetaEffect.KINDS`, its one consumer, and a test; never a change to the entries):

| Kind | What it changes | Read by | First used for |
| --- | --- | --- | --- |
| `RUN_STAT` | a `RunStats` row, set, add or times (a `StatChange`) | Rewards and the rows' readers, at the run's start (`run_stats_ruled`, as rule changes do now) | starting gold, enemy gold, the tier chance, health drops, perks |
| `RUN_RULE` | one number of the run definition (an embedded `RunRuleChange`, its flag the entry's) | Run (`RunDefinition.changed_by`) | pacts, a later biome unlock |
| `SESSION_RULE` | a `SessionRules` field (`relic_slots`, a bag's size), add | Frames, as the run takes its rules | later (a relic slot) |
| `WIZARD_STAT` | a seat wizard's base stat: `most_health`, `power`, `mana_regen`, `move_speed`, times | Player, as it stands a seat's wizard | the tome |
| `STARTER_CARD` | a card added to a starter build's bag (`build`, `card`) | Flow's Armory, as it hands a run the build's loadout | the Armory's ranks |
| `ISLET` | an islet of the hub (`islet`, a folder of `content/rooms/hub/islets/`) | Flow (the hub's layout) | hub growth |
| `UNLOCK` | a card, relic or sigil joins the pools (`item`) | the pool filter | a deed's reward |

**2. A blueprint rule in the content's own folder.** A card, relic or sigil that is not in the core set says so in its own `.tres`: `blueprint` (a `BlueprintRule` sub-resource on `SpellComponent` and `ItemContent`: its `cost`, by default its tier's price, and `found_in`: chests (the default), a deed, or both). No rule: the core set, unlocked on every save. So a new card is unlocked by default, and locking it is one line in its own file; deleting the card deletes its lock; no list of the core set exists to edit. The blueprint table lists every blueprint the save has found and not built.

**Kinds of their own, each a folder** (all found by the registry, each with its test):

- **A pact** (`content/pacts/<id>/`, a `PactBase`): its text, its `changes` (`MetaEffect`s of kind `RUN_RULE`, `RUN_STAT` or `WIZARD_STAT`: foes' health up, the party's down, coins fewer...), its `bonus` (the runedust share it adds: 0.25 is +25%), the entry or deed that unlocks it.
- **A run perk** (`content/perks/<id>/`, a `PerkBase`): its text, its `effects` (`RUN_STAT` for its seat: a free altar reroll, a cheaper merge, a key at the start, a faster revive), the entry that unlocks it.
- **A folk** (`content/folk/<id>/`, a `FolkBase`, a living staff with its look and lines, as the Runekeeper's): the place it keeps, the islet it lives on, its `order` among the folk to rescue (the first is the Wright), its lines (rescued, at its place).
- **A codex page** (`content/codex/<id>.tres`, a `CodexPage`: `reactions`, `combos`, `foes`): what it records (every reaction of `reactions.tres`, every card's `combos/`, every enemy and boss), and its **milestones** (every N entries: runedust; the full page: a named blueprint or entry).
- **An islet** (`content/rooms/hub/islets/<id>/`): its outline (shape JSON), its socket on the first island, its baked floor and rune field, the place zones its folk's props stand in. The first island offers fixed sockets round its coast (six); an islet names one, and the validator refuses two on one socket.

### Deeds

A deed (`DeedRule`, core/base, a field of the entry or the pact it unlocks) is a condition on one run, checked once at its end by Progression from the run's tally and facts: `fact` (a `RunTally` key, or one of `won`, `players`, `bosses_down`, `biomes_crossed`, `reactions_found`, `pacts_on`, `foe_downed`), `at_least`, and an optional `id` (a boss, a reaction, a foe). "Down the Old Broom" is `fact = bosses_down, id = old_broom, at_least = 1`; "win with four players" is two rules (`won` 1, `players` 4; a deed holds a list, all must hold). Done once, a deed sets its entry's flag (`unlock_gained`), forever. The open world's `world_lower_vaults` stays its own `RunRuleChange` as it is; nothing moves it.

### The currency: runedust

**Proposed name: runedust** (open question 1): the glittering dust a run shakes loose from the runes of everything it breaks, gathered by the Runekeeper's island. It fits the hub's runes, the void's motes and the game's own words, and names nothing from another work. It is the save's, not a seat's, and it is never in a run: coins stay the run's money, spent in the run; runedust is counted in the run and paid out at its end.

**Earned per run, the party's** (one sum, however many play; the numbers are a first sketch, "Balance"):

| Source | Runedust |
| --- | --- |
| a room cleared (its seal opened) | 2 |
| a biome's boss down | 10 |
| the run won | 15 |
| each pact on | × (1 + its `bonus`), summed over pacts |
| a codex milestone (outside the run, as it is recorded) | the page's milestone |

Worked out by Progression at `run_ended` from the run's tally (`RunTally`) and the pacts in the run's meta; told once (`meta_earned(dust, deeds, finds)`), shown on the run-end screen, written by the save keeper. A run quit from the pause menu pays as a loss.

### Co-op: whose save

- **Local seats share the slot.** Every seat on the machine plays the slot in play; what any seat earns, finds or rescues is the slot's. Any local seat may spend at the hub's places (rule 1 of the no-waiting rules: nobody's pick waits for or overrides another's; two seats buying the last rank at once: the first command in the tick wins, the second is refused with "Already built").
- **Online is the host's save.** As run generation's decision 3 already says: the run takes the host's meta, every machine plays by it, and only the host's machine writes it (the save keeper writes nothing while a replay plays, so a guest's machine never writes). A guest's own save gains nothing (open question 3). Whether a guest may spend the host's runedust is open question 4.

### The pool filter (decision 4)

**One filter, where the pools are gathered:** the run's content (`RunContent`) and `RewardCards.gather` take the run's meta and leave out every card, relic and sigil whose blueprint rule is set and whose blueprint the meta does not hold as built (or whose deed's entry is not set). Every source reads those pools, so nothing else changes: foes' cards, chest lines, altars, staff rolls' cards and sigils, elites' rolled staffs (they drop). Enemies' own staffs are content of their own and keep their cards. A test plays every source with a meta of the core set alone and finds no locked id (`test_meta_pool.gd`). A tier left with no card falls to the next lower, as today (`LootTier`, "a tier with no card of it falls to the next lower").

**The core set** (open question 5; proposed): every card of complexity 1 (33) and every card of a starter build; the relics Ember Ward, Rime Ward, Spark Ward and Splitting Seed; the sigils `cast_when_hurt`, `cast_when_still`, `cast_when_full` and `staff_souls` (the Warden's). Locked behind blueprints: about 50 cards of complexity 2 and up, the relics Echoing Bell, Big Bang, Hollow Mantle, Kindred Braid and Void Step, the sigils `cast_when_close`, `cast_on_kill`, `cast_after_move`, `cast_when_drained` and `cast_every_beat`. A new save sees about half the game's cards; a few deeds (below) unlock a fabled card each.

### Blueprints (decision 6)

- **Where they drop:** a blueprint line in the `boss`, `secret`, `treasure` and `challenge` chest tables (one line of about 12% of each), and the codex's full pages. A line rolls among the blueprints the run's meta has neither found nor built (purpose `blueprint_pick`, keyed by room, counted), by the drawn thing's tier weights; none left: the line is a chest's coins. A run never offers one blueprint twice (the run's own found list, state).
- **Taken, kept:** a blueprint is an item (`ItemKinds.BLUEPRINT`, its id the drawn thing's) that goes straight to the save: Progression tells `blueprint_found(id)` as it is taken, the save keeper writes it after the steps; the run's end, won or lost, changes nothing. It takes no bag slot.
- **Built at the blueprint table** (the Wright's islet): the table lists the found blueprints with their cost (by default by tier: uncommon 20, rare 35, very rare 60, fabled 100); building one is the command `meta_build_requested(id)`, and the thing is in the pools from the next run.

### Hub folk (decision 5)

- **A cage in a run:** the prop `folk_cage` (content/props, a living staff in a rune cage, struck free as a crate is broken) stands in a special room (treasure, secret, challenge; at most one a world), holding the first folk of `FolkBase.order` the meta has not rescued. **The first, the Wright** (the blueprint table), stands in the boss room of the first biome until rescued, so the first boss down brings the first islet within reach.
- **Freed, kept:** `folk_rescued(id)`, written at once as a blueprint is, run won or lost; the folk rises in a beam (Feel's departure look, its own).
- **At home:** a rescued folk makes its islet buyable at the Runekeeper (its islet entry's `earned_by = FOLK`). Raised, the islet holds the folk and its place.
- **The first five** (names original, roles proposed): the **Wright** (blueprint table), the **Scribe** (the tome), the **Binder** (the pact stone), the **Archivist** (the codex), the **Steward** (the perk satchel).

### The hub's places

| Place | Where | Kept by | Offers | Step |
| --- | --- | --- | --- | --- |
| **The Runekeeper** | the landing, first island (as now) | the Runekeeper | runedust's balance; islets; its **boons**: starting gold, enemy gold, the tier chance, health drops | MP6, MP8 |
| **The Armory** | first island (as now) | — | the builds as now; ranks that add a card to each build | MP11 |
| **The blueprint table** | the Wright's islet | the Wright | building found blueprints | MP7, MP9 |
| **The tome** | the Scribe's islet | the Scribe | base stats by rank | MP10 |
| **The pact stone** | the Binder's islet | the Binder | pacts for the next run | MP13 |
| **The perk satchel** | the Steward's islet | the Steward | each seat's perk for the next run; perks to unlock | MP14 |
| **The codex** | the Archivist's islet | the Archivist | the pages; milestones paid | MP12 |

- **A place's menu** is per-player, as the builder and the Armory are: a seat's A at the place opens it for that seat only, the game going on for everyone (no-waiting rules 1 and 2). It lists the place's entries with their rank, cost and effect, greyed when the balance is short or a need is unmet.
- **A purchase is a command** (`meta_build_requested(entry)`, appended to `InputFrame.COMMAND_NAMES`), applied at the next tick's start by Progression in the hub: it checks the hub's state (the balance and ranks taken from the hub's own meta at its start, hashed), takes the cost, raises the rank, and tells `meta_built(entry, rank)` and `currency_changed(balance)`; the save keeper writes both after the steps. Every machine in the hub sees the same purchase, and the next start (a run, or the hub again) reads the save that holds it.
- **An islet built** rises in the hub at once (its outline laid in a room layer as connected biomes lays a room, its bridge's runes lighting one glyph a frame from the coast out, Smooth), not at the next landing.
- **The places stand off the first island.** The circle, the spawns and the Armory never move; the hub awakening's rule holds ("every player spawn within 96 units of the circle's area"; "nothing new stands between a spawn and the circle"). The awakening's ring 3 reaches the farthest islet built (a reach per islet, a test pinning it to the farthest floor).

### Pacts (decision 5)

- **Chosen at the pact stone** by any seat (a per-player menu, each pact a toggle), as the lectern's start depth was: a party setting of the hub (`HubRules.pacts`, hashed), shown on the circle's line ("Pacts: Thin Veil, Lean Purse"). The run starts when everyone steps into the circle, as now: stepping in is each player's consent, the door rule (open question 6).
- **Taken by the run's start** in its meta (`RunMeta.pacts`), so the header, every machine and every replay play by the same pacts; the Run area applies their changes after the save's (`RunDefinition.changed_by`), Progression their bonus at the end.
- **The first three** (proposed; numbers on existing targets only):

| Pact | Changes | Bonus | Unlocked by |
| --- | --- | --- | --- |
| **Thin Veil** | foes' health and the room budget × 1.25 (the depth scaling's start and end, `SCALE_DEPTH_START`/`END`) | +25% | the Binder rescued |
| **Lean Purse** | `coin_drop_scale` × 0.7 | +20% | a deed: win a run |
| **Brittle Staff** | each wizard's most health × 0.75 (`WIZARD_STAT`) | +30% | a deed: down the Old Broom with no seat downed |

### Run perks (decision 5)

- **Each seat picks one perk** for the next run at the perk satchel, as it picks a build at the Armory (a seat's own pick, never waiting for another's, carried in the run's start beside the build; open question 7). Perks are unlocked with runedust at the satchel; a second perk slot is an entry.
- **The first four** (proposed): **Spare Rune** (`altar_free_rerolls` +1: an altar's first reroll free), **Merger's Thumb** (`merge_price_scale` × 0.75), **Quick Hands** (`revive_scale` × 0.7: a revive takes 70% of its time; read by gameplay/coop), **Pocket Key** (`start_keys` +1).

### The codex (decision 5)

- **What it records:** each reaction that fires for a seat's spell, each combo a seat casts (a staff whose cards hold a card's combo, `combos/`, told by Spells as it compiles the staff, `combo_cast(seat, combo)`), each foe and boss downed; the first time each is met on this save.
- **Outside the simulation:** the HUD's codex keeper (beside the save keeper) holds the slot's seen ids in memory (read once as the slot is chosen), hears `reaction_triggered`, `combo_cast` and the downed foes after the steps, and writes a new one and its toast ("New in the codex: Shatter"). Nothing of it is in a run's state; a replay writes nothing.
- **Paid by milestones:** each page's milestones (proposed: every 5 entries, 10 runedust; the full page, a named blueprint) are paid as they are written, into the save; the hub's balance shows them at the next start of the hub (each landing). The pages are read at the codex place, a per-player menu: what each entry is, where it was first met; unknown entries as their silhouette.

### Data in the run: `RunMeta`

**Every boost, pool filter and pact enters a run one way:** read once at the run's (or the hub's) start from the host's save, carried in the replay's header, read in the simulation as `sim.meta`; nothing is read from the save during a run (docs/DESIGN.md, "One game, the same everywhere"; core/sim/README.md, "A run's start").

- **`RunMeta`** (core/sim, plain data, beside `RunUnlocks`): the entries built and their ranks (sorted ids, a byte of rank each), the blueprints found but not built (for the drop pick), the folk rescued (for the cage pick), the runedust balance (for the hub's payments), the pacts and each seat's perk (from the hub's choices).
- **Its bytes** are read as strictly as a frame: plain ids, in order and each once, within limits (up to 1,024 entries and 512 blueprints, ids of 48 bytes; well over what content will hold); the header's format grows by one and an old replay reads as no meta (the game it recorded had none).
- **Its source** is `Run.meta_now` (the frames service's meta source, as `unlocks_now`): the save's meta section, filtered to ids the registry has, plus the hub's pacts and perks from the hub's state; a guest's machine never calls it.
- **Its effects** are worked out from it once at the start, never stepped: `MetaEffects.of(meta, registry)` (core/base, pure) gives the run stats' changes, the rule changes, the wizards' stats, the starter cards, the unlocked ids and the islets, each handed to its reader as rule changes are now. Snapshots and hashes take `sim.meta` as they take `sim.unlocks`.

### Older saves

- **A save from before MP1** has flags, stats and playtime and no `[meta]` section: it reads as a new save's meta (no runedust, nothing built, the core set), its flags kept (`world_lower_vaults` still adds its biome).
- **The old-save grant** (open question 2, proposed): the first time MP1's code opens such a save, it adds 10 runedust a run recorded (`runs`), at most 300, and sets the meta version, once.
- **A later meta version** only adds keys; an id the registry no longer has is kept in the file and ignored (a card deleted, an entry renamed), so a save never breaks on content changing; the validator forbids reusing a deleted entry's id for something else (`content/meta/README.md`).
- **Old replays** play as recorded: no meta in their header means the full pools of their day. To keep that true, the pool filter applies only to a run whose header has meta (an old replay's run gathers every card).

## Balance: a first sketch

Numbers are the plan's first guess, data in the entries' folders, tuned at the owner's playtest (MP16). The aim: the first purchase after one or two runs, an islet every two or three, the whole first version owned in about 100 runs, no single boost large.

**Earnings** (the table above): a run lost in the first biome about 10 to 20; a won run of today's world (two biomes, two bosses) about 60 to 75; with all three pacts, about 1.75 times.

**Costs:**

| What | Ranks | Cost each rank | Effect a rank | All |
| --- | --- | --- | --- | --- |
| Islets (five) | 1 each | 40, 80, 120, 160, 200 by how many are built | a place | 600 |
| Runekeeper: Full Purse (starting gold) | 3 | 25, 50, 90 | `start_coins` +15 | 165 |
| Runekeeper: Rich Dead (enemy gold) | 3 | 30, 60, 100 | `coin_drop_scale` +0.1 | 190 |
| Runekeeper: Lucky Find (a tier higher) | 3 | 40, 80, 140 | `loot_luck` +0.15 | 260 |
| Runekeeper: Mending Drops (health) | 3 | 25, 50, 90 | `heal_drop` +0.03 a foe (a small healing potion) | 165 |
| Tome: Vitality, Might, Focus, Stride | 3 each | 30, 60, 100 | most health +5%, power +3%, mana regen +5%, move speed +3% | 760 |
| Armory: an extra card a build | 2 | 30, 60 | one card in every build's bag (each build's own, data) | 90 |
| Blueprints (about 60) | 1 | by tier: 20, 35, 60, 100 | the thing in the pools | about 2,100 |
| Perks (four) and a second slot | 1 | 40; the slot 120 | a perk | 280 |
| Pacts | — | unlocked by folk and deeds, free | — | — |
| **All** | | | | **about 4,600** |

**The power ceiling** (decision 3, small boosts): a wizard with every tome rank has +15% most health, +9% power, +15% mana regen, +9% move speed; every Runekeeper rank gives +45 starting coins, +30% coins, `loot_luck` +0.45 and a 9% healing drop a foe. Measured against the starter balance test (`test_starter_balance.gd`, damage a second within 15% of the median holds for every build at full ranks) and by the bots' clear times with and without (printed, as today).

**Deeds** (first set, proposed, data on the entries): down the Old Broom (Big Bang's blueprint found), win a run (the pact Lean Purse), win with four players (the fabled card `penta` unlocked), find ten reactions in one run (`possess` unlocked), clear a world with every seat's build different (`portal` unlocked).

## Events (first version)

All defined in `core/events/events.gd`, sent from the simulation (Progression) and heard by the HUD after the steps, as `unlock_gained` is today:

- `unlock_gained(flag)` (kept): a deed done, a folk's islet earned.
- `currency_changed(balance)` (kept, now used): the hub's balance after a payment.
- `meta_earned(dust, deeds, finds)`: the run's pay, at its end (the run-end screen, the save keeper).
- `meta_built(entry, rank)`: a purchase at a place (the save keeper writes; Feel raises an islet).
- `meta_build_refused(seat, entry, why)`: short, a need unmet, already built.
- `blueprint_found(seat, id)`, `folk_rescued(seat, id)`: kept at once by the save keeper; the HUD's toast.
- `combo_cast(seat, combo)` (Spells): the codex's.
- The command `meta_build_requested(entry)`, and `pact_toggled(pact)`, `perk_picked(perk)` (the hub's choices), appended to `InputFrame.COMMAND_NAMES`, each byte by merge order.

## Determinism, snapshots, 1–4 players

- **One read, one header:** the meta enters at a start and nowhere else; `test_determinism.gd` and `test_content_determinism.gd` run with a full meta and an empty one; `test_snapshot_game.gd` restores a run with pacts and ranks.
- **The hub's payments are commands** applied at a tick's start, so two machines in one hub agree, and a recording of the hub plays them back. Nothing is written by the simulation; the save keeper writes, not while a replay plays.
- **Fair from 1 to 4 players:** the pay is the party's and does not grow with seats (four players do not earn four times); perks are per seat; pacts and boosts are the party's.
- **Nobody waits:** every place's menu is a seat's own, the game going on; the islet rises while everyone plays.

## Changes to DESIGN.md

Proposed in this PR, with the owner's words of 2026-12-15:

- **"Starting cards"** gains, at its end: "A new save starts with a core set of them, and of the relics and sigils; the rest are unlocked by blueprints found in runs and built at the hub (the owner, 2026-12-15: "More cards, relics and sigils can be unlocked when blueprints are found"; [docs/milestones/meta-progression.md](milestones/meta-progression.md)). The hub's cheat code still gives every card."
- **"Growing power fantasy"** gains: "Across runs, meta progression adds small permanent boosts (the owner's answer of 2026-12-15: small permanent boosts are allowed, not only variety), never enough to replace a build."
- **"Meaningful choices"**: "relics and meta progression may add choices" becomes "relics add choices, and meta progression adds pacts (harder runs for more runedust) and a perk each player picks for a run (the owner, 2026-12-15)".
- **"Discovery"** becomes: "a codex of found reactions, combos and foes whose pages pay, blueprints found in runs, folk rescued who move into the hub, and unlocks through play (the owner, 2026-12-15: "let's begin designing a meta progression system! Let's keep it pretty simple at first, but easily expandable.")."
- **"The hub is where builds are tried"** gains: "It grows with meta progression: islets joined by bridges of runes, each a place a rescued folk keeps (the owner, 2026-12-15)."

## Steps

One PR a step, one session each, each with its tests; in order unless "In parallel with" says otherwise. Every step comes after the owner approves this plan. A step that changes simulation state runs the determinism and snapshot tests.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| MP1 | **The save's meta:** `SaveMeta` (runedust, entries and ranks, blueprints found, folk rescued, codex seen and paid, meta version) in `SaveFile`'s `[meta]` section; old saves read as new; the old-save grant (if the owner wants it, open question 2) | core/save (`save_file.gd`, new `save_meta.gd`, README.md), tests/core/test_save_file.gd, new tests/core/test_save_meta.gd | — | MP2 |
| MP2 | **The data:** `MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`; the registry's `meta` folder and its validator (costs and ranks, needs acyclic, named content exists, places known); `content/meta/README.md` and one example entry (Full Purse) with its test; `blueprint` on `SpellComponent` and `ItemContent` (unset: no change) | core/base (new files, `spell_component.gd`, `item_content.gd`), core/registry, content/meta (new), tests/core | — | MP1 |
| MP3 | **`RunMeta` in the run's start:** the bytes, the header's new format (old replays: no meta), `Sim.meta`, the frames service's meta source, `Run.meta_now`, `MetaEffects.of`; run stats and rule changes of entries applied at the start | core/sim (`run_meta.gd`, `replay.gd`, `frames.gd`, `sim.gd`, `tick.gd`, README.md), core/base (`meta_effects.gd`), gameplay/run (`run.gd`, README.md), tests/core (test_replay, test_determinism, new test_run_meta.gd) | MP1, MP2 | — |
| MP4 | **The pool filter and the core set:** `RewardCards`/`RunContent` filtered by the meta; staff rolls, chests, altars and elites follow; `blueprint` set on the locked cards, relics and sigils (data); old replays unfiltered | core/base (`reward_cards.gd`, `run_content.gd`), gameplay/rewards, gameplay/run, content/spells, content/relics, content/sigils (one line each), new tests/gameplay/rewards/test_meta_pool.gd | MP3 | — |
| MP5 | **Earning:** the Progression area born (`gameplay/progression/progression.gd`, joins the tick, its README's contract), deeds checked at `run_ended`, the pay worked out and told (`meta_earned`), the save keeper writing it, the run-end screen's line | gameplay/progression (new), core/events/events.gd, core/sim/tick.gd (`Tick.STEPS`), hud/panels/save_keeper.gd, hud/panels/end/end_panel.gd, tests/gameplay/progression, tests/hud/test_save_keeper.gd | MP3 | MP4 |
| MP6 | **Spending at the Runekeeper:** the place menu (a per-player HUD menu, generic for every place), the command `meta_build_requested`, Progression's hub payments, `meta_built`, `currency_changed`; the four boons (`start_coins`, new `coin_drop_scale` and `heal_drop` rows, `loot_luck`), foes' healing drop | hud/menus (new `place/`), core/sim/input_frame.gd, gameplay/progression, core/base/run_stats.gd, gameplay/rewards (`loot.gd`, `rewards.gd`), content/meta (four entries), content/props (the Runekeeper's place zone) | MP5 | — |
| MP7 | **Blueprints:** the blueprint item and its look (Feel, by the drawn thing's tier), the chest tables' line, `blueprint_found` kept at once, the blueprint table's place (on the first island until MP9 moves it) and building | core/items (`item_kinds.gd`), gameplay/rewards, gameplay/progression, content/rewards (four tables), content/props (`blueprint_table`), gameplay/feel, hud | MP6 | MP8 |
| MP8 | **Islets and bridges:** an islet's folder (outline, socket, bake), the hub laid from the meta's islets, a bridge of runes walked across (`core/` sockets), the islet rising when built, the ring's reach per islet; the first islet entries | content/rooms/hub (islets), tools (`ground_shape.py`, `magic_field.py`), gameplay/flow (the hub's layout), core (sockets), gameplay/feel (`hub_field.gd`, the rising), content/meta, tests/gameplay/flow | MP6 | MP7 |
| MP9 | **Hub folk:** `FolkBase`, the `folk_cage` prop, the cage's pick in a run, `folk_rescued` kept at once, the folk on their islets; the Wright first, the blueprint table moved onto its islet; the five folk's looks and lines | core/base, content/folk (new), content/props (`folk_cage`), gameplay/run (the cage's room), gameplay/progression, gameplay/feel, content/story | MP7, MP8 | — |
| MP10 | **The tome:** `WIZARD_STAT` (most health, power, mana regen, move speed) applied as Player stands a seat's wizard; the four stats' entries; the starter balance at full ranks | gameplay/player, gameplay/actor (the stats it reads), content/meta (four entries), tests/content/test_starter_balance.gd | MP9 | MP11 |
| MP11 | **The Armory's ranks:** `STARTER_CARD`, each build's added cards (data in the entry), the Armory's loadout taking them | gameplay/flow (the Armory), content/meta, content/starter_builds (tests) | MP6 | MP10 |
| MP12 | **The codex:** `CodexPage` (reactions, combos, foes), `combo_cast` from Spells, the HUD's codex keeper and toast, milestones paid into the save, the codex place's pages | core/base, content/codex (new), core/spells (the combo match at compile), hud (codex keeper, codex menu), core/save | MP9 | MP13 |
| MP13 | **Pacts:** `PactBase`, the pact stone's toggles (`pact_toggled`, `HubRules.pacts`), the circle's line, the run's meta taking them, their changes and bonus; the first three | core/base, content/pacts (new), gameplay/flow (`HubRules`), gameplay/run, gameplay/progression, hud | MP9 | MP12 |
| MP14 | **Run perks:** `PerkBase`, the satchel's pick per seat (`perk_picked`), the run's start carrying it, the new rows (`altar_free_rerolls`, `merge_price_scale`, `start_keys`, `revive_scale`) and their readers; the first four and the second slot | core/base (`run_stats.gd`), content/perks (new), gameplay/flow, gameplay/rewards (altars, merger), gameplay/coop (revive), gameplay/rewards (keys), hud | MP9 | — |
| MP15 | **Deeds' first set and the bots:** the five deeds as data; the bots spend at the hub between runs in `tests/bots/playtest.gd` (a long bench of 20 runs printing dust earned, ranks bought and clear times) | content/meta, bench/bots, tests/bots | MP10 to MP14 | — |
| MP16 | **The owner's playtest:** a fresh save, five runs; the numbers tuned from it | content/meta (numbers) | MP15 | — |

## Tests (first version)

- **MP1:** a new save's meta empty; a pre-MP1 save reads with its flags and stats and an empty meta (and the grant once); unknown ids kept and ignored.
- **MP2:** every entry's `problems()` empty; the validator refuses a cost list of the wrong size, a need cycle, an unknown place or a named item that is not there.
- **MP3:** the meta's bytes round-trip and refuse bad input; an old replay reads with no meta; two machines with the same header play the same run; a guest's own save never changes the run.
- **MP4:** with the core set alone, no locked id from any source over many seeds; with all built, every id can come.
- **MP5:** a won and a lost run pay as the table says; a deed is told once; a replay writes nothing.
- **MP6 to MP14:** each place's purchase applies once, is refused when short, and survives a snapshot; each effect kind changes what it says and nothing else; the hub's layout with every islet keeps every spawn within 96 units of the circle; the ring reaches the farthest islet.

## Not in this plan

Achievements on Steam (M7); more biomes unlocked by deeds (the open world's own steps); cosmetic unlocks (hats, staff heads); a second currency; trading between saves; online guests earning on their own saves (open question 3); a "prestige" or reset of the save.

## Open questions for the owner

1. **The currency's name.** Proposed: **runedust** (recommended: the hub's runes, original, says what it is). Others: glints, void pearls.
2. **Older saves:** start them at zero with the core set, or **grant 10 runedust a recorded run, at most 300, once** (recommended: a player who has played before gets a head start, and nothing they had is taken away beyond the start pool)?
3. **Online guests:** the host's save only, **guests gain nothing on their own saves** (recommended for the first version: one writer, no merging of two saves), or guests also earn runedust on their own save from runs they join?
4. **Spending online:** may a guest spend the host's runedust at the hub's places? Recommended: **no; only the host machine's seats buy**, guests see the menus. Locally every seat buys.
5. **The core set:** as proposed (complexity 1 and the starter builds' cards, four relics, four sigils; about half the game locked), recommended; or a smaller core (about a third) for more to find?
6. **Pacts and the door rule:** any seat toggles a pact at the stone and stepping into the circle is everyone's consent (recommended: the door rule, no leader, as the lectern was), or a pact needs every seat at the stone?
7. **Perks:** **each seat picks one for the run** (recommended: a choice each run, as the Armory's build), or every perk bought is always on for everyone?
8. **Islets and folk:** a folk rescued makes its islet buyable, then **runedust raises it** (recommended: both earning ways meet: a deed of the run and the currency's hub growth), or the islet rises free on the rescue?
9. **Where blueprints drop:** chests only (boss, secret, treasure, challenge; recommended), or also a very rare drop from elites?
10. **The pace:** about 100 runs to own the first version's everything (recommended for a first sketch, tuned at MP16), or faster (about 50)?
