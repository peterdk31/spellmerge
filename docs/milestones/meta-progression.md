# Meta progression: runedust, blueprints, a hub that grows

**Status (2026-12-15): approved by the owner on 2026-12-15 ("Approve, merge, start"); this document is the plan.** Planned with the owner on 2026-12-15: the request and six answers ("Owner decisions"), then the plan's open questions answered the same day, in five rounds, and one for development ("The owner's answers"). Building starts with MP1. Phase MP. It is M5 of [docs/PLAN.md](../PLAN.md) ("Meta-progression: hub, unlocks, saving; runs give lasting progression"), the area `gameplay/progression` ([gameplay/progression/README.md](../../gameplay/progression/README.md): "Hub, unlocks, currency and the codex"), built on the hooks the earlier plans left for it: run generation's RG6 (`RunRuleChange`, `RunUnlocks`), the save slots (`core/save`), the open world's first unlock (OW12, decision 18: `world_lower_vaults`), the run loop's run stats (`RunStats`) and the hub awakening's "Start small, grow later" (islets joined by bridges of runes). The DESIGN.md lines it changes are proposed in the same PR ("Changes to DESIGN.md").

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

30. **The "Unlocked save" entry is in every build** (the owner, 2026-12-15: "Every build").


The fifth round, the same day:

31. **The Rune Hollow** as recommended: a detour, a sealed elite trial, each seat's pick of Runedust or power; the name stands.
32. **Farming is a real path**, in the owner's words: "It should be easier to obtain runedust if a player wants to farm it". A party that sets out for Runedust gets it efficiently; a party that ignores it plays as before.
33. **Elites drop a small pile of Runedust, rarely.**
34. **Architecture**, in the owner's words: "These changes and additions to the game need to be architecturally well designed and have low coupling, so it is easy to change them in the future" ("Architecture", below).


With the approval, the same day:

35. **Elites' drops as proposed:** a pile of 5 at a chance of 0.1, a blueprint at 0.05.
36. **Farming's numbers as proposed:** about two Hollows a biome, the +25% streak to × 2, the Dowsing Rod.
37. **Farming does not speed the blueprints:** they come from bosses and mini bosses only.
38. **The piles' sizes as proposed.**

The next day:

39. **Lock in MP9** (the owner, 2026-12-16, the question selector, "Lock in MP9"): MP4 sets no `blueprint` on the 79 locked cards, 7 relics and 7 sigils; the content's lock lines move to MP9, when blueprints can be found and built, so the web preview keeps all content until then. MP4 proves the pool and every roll site with rules a test gives the items.
40. **A Runedust counter in the hub** (the owner, 2026-12-16, the question selector): "In the hub, there should be a Runedust hud number (and icon)". The save's balance, the pile's icon and a number, shown in the hub only, right on landing (a quit run's Runedust too). MP5d.
41. **Late piles are lost** (the owner, 2026-12-16, the question selector, "No, they're lost", over gathering them): a pile still on the floor as the run reaches its outcome can no longer be taken and is gone. MP5d.
42. **The pile reads better** (the owner, 2026-12-16, the question selector, "Bigger + glow"): about 1.5 times the size, a soft glow and motes rising, easy to spot on the dark crypt floor. MP5d.
43. **The shrine's pile in a random slot** (the owner, 2026-12-16, about the Rune Hollow shrine's three choices, the pile always last until then): "I think this should inheritly just be random. Rewards a drawn from a pool of weighted rewards, right?" The pile is still always offered (answer 26), in a slot among the three rolled with the run's chance for each seat. MP5d.
44. **A bigger pickup box** (the owner, 2026-12-16, directly): "Make it easier to pickup gold and Runedust piles (and any other pickups in the future). I think they should simply have a bigger box". One shared default for every walk-over pickup, `PickupReach.WALK_OVER` (core/base), 18 px from the feet, up from 10 (coins, keys) and 12 (a pile); a kind may still set its own. MP5d.
45. **Mending Drops' potion goes into the bag** (the owner, 2026-12-16, the question selector, "Into the bag", over healing a hurt wizard who walks over it, as MP6 built it): a foe's healing drop is a potion item (the Small Healing Potion, `MetaRules.heal_drop_potion`), walked over into the bag of any wizard with room for it, hurt or whole, and drunk when needed from the bag or a quick slot, like the game's other potions. MP6b.
46. **The Brawler's first rank card helps its melee** (the owner, 2026-12-16, the question selector, "Swap Heavy", on MP11's PR: Heavy's shove pushed foes away from the maul and slowed its fights, 11.7 s to 16.7 s alone): chosen with the balance test, the dummy's damage balanced and its fights no slower than at rank 0. Pull failed it (4.2 damage a second, against a median of 5.6), Siphon passed. Its rank cards are now Siphon (mana back on each hit) and Faster Casting: rank 1 is 5.4 damage a second, clearing in 11.7 s alone and 8.5 s at four, as at rank 0; rank 2 is 6.2 damage a second, clearing in 11.4 s and 8.4 s. (2026-12-30: Reach in Siphon's place: every card on the Maul staff is free, so mana back did nothing there.)
47. **The Armory's menu opens at your build's stand** (the owner, 2026-12-16, the question selector, "At your build's stand", over a prop of its own beside the stands): the stands keep the `armory` place, and A at the stand of the seat's own pick opens the menu, as MP11 built it.
48. **Bigger tome steps** (the owner, 2026-12-16, the question selector, "Bigger steps": "+10% a rank, so each purchase is felt more"): each of the tome's four stats (Vitality, Might, Focus, Stride) gives +10% a rank, where it gave +5% (most health, staff regen) or +3% (power, move speed); still three ranks at 15, 30 and 45 Runedust, so a wizard with every rank has +30% of each. MP10b.
49. **Pacts stay on** (the owner, 2026-12-16, the question selector, "Stay on", over each landing starting with none, as MP13 built it): the save remembers which pacts are on (`SaveMeta.PACTS_ON`, written by the save keeper as a change, `pact_turned`), and each landing has them on again; the circle's line always shows them. The hub's wizards stand as the run will start them (a pact turned on or off there changes them at once, as a tome rank does). MP13b.
50. **Brittle Staff's deed is "No damage vs boss"** (the owner, 2026-12-16, the question selector, over "no seat downed in the run", as MP13 built it): down the Old Broom without any wizard taking a hit during its fight. A run fact of its own, `bosses_unhurt` by the boss's id (a boss downed in a fight in which no seat's wizard took a hit, from its room's fight begun to its clear); the deed `old_broom_flawless` names it. MP13b.
51. **Buying a pact turns it on** (the owner, 2026-12-16, the question selector, "Buying turns it on"): a pact bought at the pact stone is on at once; a second press turns it off. MP13b.
52. **One rule for a wizard's shares** (the orchestrator, 2026-12-16, on MP13's PR): a pact's share below 0 adds with the tome's (Vitality's +30% and Brittle Staff's -25% leave +5%), never multiplied apart; the tome stays at +10% a rank (the owner).
53. **A perk's price grows within its group** (the orchestrator, 2026-12-17, on MP14a's PR, for consistency with the owner's pact answers): +5 Runedust for each perk of its group already unlocked, bought or by its deed (10, 15, 20, 25), kept as data (`PerkSatchel.price_step`). MP14a.
54. **Buying a perk sets it** (the orchestrator, 2026-12-17, as answer 51 for pacts): a perk bought at the perk satchel is set at once, taking its group's other perk off. MP14a.
55. **Perks stay set** (the orchestrator, 2026-12-17, as answer 49 for pacts): the save keeps the perks set (`SaveMeta.PERKS_ON`, written by the save keeper as a change, `perk_turned`), and each landing has them set again. MP14b.
56. **Cartographer's rooms** (the orchestrator, 2026-12-17): shop, fountain, treasure, challenge, puzzle, rest and Spellmerger rooms show on the map from the start; the lair, secret and boss rooms stay hidden. MP14a.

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
| A run from the circle | takes the hub's header | **kept**, and takes the meta the hub holds now (Progression's ledger and choices since the recording began, held on the frames service), so what was bought a moment ago is in the run | MP3a |
| `Run.unlocks_now` | the flags rule changes name | **kept**, and `meta_now` beside it, the frames service's meta source | MP3a |
| Every card, relic and sigil in every run | all of them | **changed:** only the unlocked ones enter any roll site (foes' cards, chest and altar lines, staff rolls, relic and sigil gathers, elites' staffs, bots), through one shared predicate; a new save has the starter builds' cards, 2 relics and 2 sigils | MP4 |
| The cheat code | every card in the hub | **kept**, everything, locked or not, hub only; it unlocks nothing (answer 29: the unlocked save does) | — |
| The main menu (`hud/menus/main_menu`) and the save picker | Play, Host, Join; three slots | **kept**, and an entry **Unlocked save**: a slot chosen, a fully unlocked save written to it, the game started from it (answer 29) | MP4b |
| Starter builds | fixed | **kept**, and each lists its own rank cards, which the Armory's ranks add to its bag | MP11 |
| `RunStats.ROWS` | 10 rows | **kept**; **new:** `coin_drop_scale`, `heal_drop` (MP6); `merge_price_scale`, `sell_scale`, `revive_scale`, `biome_heals`, `start_barrier`, `start_keys`, `special_reveal`, `first_treasure_bonus`, `hollow_reveal` (MP14) | MP6, MP14 |
| Foes' drops | coins, cards, keys | **kept**, and a small healing potion at the `heal_drop` chance (0 by default: nothing changes until a rank is built) | MP6 |
| `unlock_gained(unlock_id)` | the world's biome (a save flag) | **kept** for flags; a deed done is told as `deed_done(id)` and recorded in `[meta]`, carried by `RunMeta` (a bare flag would never reach a run: `unlocks_now` carries only flags a rule change names) | MP5 |
| `currency_changed(currency_id, amount)` | defined, unused | **used** by Progression with `&"runedust"` and the change (a payment's minus, a pile taken's plus); the save keeper adds it | MP5b, MP6 |
| The run-end screen (`hud/panels/end`) | the run's stats | **kept**, and the Runedust taken and the finds | MP5 |
| Room kinds (`content/room_kinds/`) | fights, boss, shop, fountain, treasure, secret, lair, challenge, Spellmerger, puzzle | **kept**, and a new kind, the **Rune Hollow** (`rune_hollow`): a sealed elite trial off the way, its shrine each seat's pick of Runedust or a power reward; a line in each biome's kind table (`content/runs/crypt.tres`, as every kind joins a run) and crypt templates that host it | MP5b |
| The hub's shape | one island | **kept** as the first island; islets are outlines of their own, laid when raised | MP7 |
| The awakening's ring 3 | reaches the island | **kept**, its reach grown to the farthest islet raised; its "touches nothing else that matters" test covers the folk and their places | MP7 |
| The Runekeeper | wakes the island, speaks | **kept**, and sells its boons | MP6 |
| Bosses, mini bosses and elites (`content/bosses`: the Old Broom; the Bound Three in the lair; any enemy standing as an elite) | their drops and the boss's chest | **kept**, and blueprints and Runedust piles dropped by data of their own (`content/meta/drops/<id>.tres`, `MetaDrops`, keyed by the enemy's id or a biome's elites); `EnemyBase` and `MapRules` are not changed | MP5b, MP9 |
| Chest tables (`content/rewards`) | cards, staffs, sigils, relics, potions, coins | **kept** as they are: no Runedust (answer 26) and no blueprints (answer 19); a new `rune_hollow` table for the shrine's power picks | MP5b |
| `world_lower_vaults` | its own rule change | **kept** as it is | — |

## The model

### Who owns what

In short here; the full map, the events and the rules of change are in "Architecture" below.

| Part | Where | Why there |
| --- | --- | --- |
| The save's meta section, its reading and writing | core/save (`SaveFile`, `SaveMeta`) | the save is core's; only the view writes it |
| What an unlock or upgrade is (data) | core/base (`MetaEntry`, the `MetaEffect` classes and their `RulingSection`s, `MetaRuling`, `BlueprintRule`, `DeedRule`, `MetaDrops`, `MetaRules`, `PactBase`, `PerkBase`, `FolkBase`, `CodexPage`, `PlaceRow`, `ContentPool`) | read-only content shared like a card |
| Unlock and upgrade content | `content/meta/<id>/`, `content/perks/<id>/`, `content/pacts/<id>/`, and a blueprint rule in the content's own `.tres` | one folder each; no list |
| The run's meta (taken at a start, in the header) | core/sim (`RunMeta`) | as `RunUnlocks` |
| Deeds and their facts, the Runedust taken in a run, the hub's payments and choices, islets raised, folk and blueprints met in a run | gameplay/progression (`progression.gd`, new) | the M5 area; simulation, hashed |
| Runedust's offers in a run (the Rune Hollow's shrine, bosses' and mini bosses' piles) | gameplay/rewards (as chests and drops are now), telling Progression what was taken | it owns rewards, drops and offers |
| Whether an item may enter a run | core/base (`ContentPool`: the run's cards, relics and sigils, built once at the start from the registry and the meta); every roll site reads its pools from it, never the registry | one seam, no site sees the meta |
| Run stats a meta effect changes | gameplay/rewards (as now) and the areas that read the new rows | `RunStats` is theirs |
| Wizards' base stats | gameplay/player (at a seat's wizard's standing) | it stands the seats' wizards |
| The hub's islets and bridges | content/rooms/hub, core (sockets), gameplay/flow (the hub's layout), gameplay/feel (the look), tools (the bake) | as the hub is today |
| Menus at the hub's places, the codex's record, the run-end line | hud | per-player menus; the save keeper writes |

### An unlock or an upgrade is one folder

Every kind of unlock is new data in a new folder; nothing central is edited to add one ("New content = new files", AGENTS.md). Two shapes:

**1. A hub entry** (`content/meta/<id>/<id>.tres`, a `MetaEntry`, core/base, found by the registry under `meta`): one upgrade the save can gain, with its icon, its `assets.json` and its own test `test_<id>.gd`. Deleting the folder removes it from the hub and from every save's effect (a save that built it keeps the id, which then means nothing; the README forbids reusing a deleted entry's id).

| Field | Meaning |
| --- | --- |
| `id`, `display_name`, `description`, `icon` | as a card's; the text says the effect plainly ("+10% most health a rank") |
| `place` | the hub place that offers it: `runekeeper`, `armory`, or a folk's place (`FolkBase.place`: `blueprint_table`, `tome`, `pact_stone`, `perk_satchel`, `codex`). The known places are those two and every folk's; a new place comes with its folk's folder |
| `ranks` | how many times it can be built (1 for most; 3 for a tome stat) |
| `costs` | the Runedust each rank costs, in order (`costs.size() == ranks`; empty: free, for a deed's entry) |
| `deed` | optional: a deed's id (`content/meta/deeds/<id>.tres`, a `DeedRule`); done, the entry is built free (no enum of ways: costs, a deed and needs are plain fields any entry may have) |
| `needs` | ids the meta must hold first (an entry, a deed, a folk: one namespace of meta ids, unique across kinds, checked by the validator); checked acyclic |
| `effects` | a list of `MetaEffect`, each applied once per rank built (below) |
| `order` | its place in its place's menu |

**A `MetaEffect`** (core/base) is one change, as data: **an abstract resource with one small interface**, `apply(into: RulingSection, rank: int)`, `new_section() -> RulingSection` and `problems() -> PackedStringArray`, each kind **its own subclass in its own file**, its section its own small class beside it. An entry, a pact and a perk each hold a list of them; nothing anywhere switches on a kind. `MetaRuling` (core/base) is a container of sections keyed by the section's id: `MetaEffects.of(meta, pool)` walks every held effect and calls `effect.apply(ruling.section_for(effect), rank)` (the section made by the effect the first time), so **a new kind of effect never edits `MetaRuling`**. Each reader takes only its own section (`ruling.section(&"stats") as StatsSection`):

| Effect class | Its section | Read by | First used for |
| --- | --- | --- | --- |
| `StatEffect` | `stats`: `StatChange`s of `RunStats` rows | Rewards and the rows' readers | boons, perks |
| `RuleEffect` | `rules`: embedded `RunRuleChange`s | Run (`RunDefinition.changed_by`) | pacts |
| `WizardEffect` | `wizard`: seat wizards' stats, times (`most_health`, `power`, `move_speed`, `staff_regen`: a staff sets its pool and regen, docs/DESIGN.md) | Player; a staff's pool for `staff_regen` | the tome, a pact |
| `StarterCardEffect` | `starter`: how many of each build's own rank cards (`StarterBuild.rank_cards`) | Flow's Armory | the Armory's ranks |
| `DustEffect` | `dust`: shares added to the run's dust scale (basis points) | Rewards (every pile) | pacts |
| `WanderEffect` | `wanderers`: by enemy, the `WanderRule` it comes by | Flow (`Wanderers`) | a pact |

**A new kind of effect** is two files (its effect and its section) and its one reader. Session rules (a relic slot, a bag's size) are left out of the first version: their place is where the meta's source is built (`meta_now`, written into the header's rules once), never Frames, so they are not applied twice; a later effect class adds them.

**2. A blueprint rule in the content's own folder.** A card, relic or sigil that is not in the core set says so in its own `.tres`: `blueprint` (a `BlueprintRule`, a small leaf on `SpellComponent` and `ItemContent`: `cost`, 0 for its tier's price, and `deed`, an optional deed id). With no deed its blueprint drops from bosses, mini bosses and elites and is built at the blueprint table; with a deed it is unlocked free once the deed is done. The leaf names no other meta type; the tier's price is worked out where the pool is built (`ContentPool`, from `MetaRules`). No rule: the core set, unlocked on every save (the registry's derived `core_set()` lists it for tools and the validator). So a new card is unlocked by default, and locking it is one line in its own file; deleting the card deletes its lock; no list of the core set exists to edit.

**Kinds of their own, each a folder with its test** (all found by the registry):

- **A pact** (`content/pacts/<id>/`, a `PactBase`): its text, its `effects` (`MetaEffect`s: `RuleEffect`, `StatEffect`, `WizardEffect`, and a `DustEffect` for the share it adds to every Runedust pile of the run: 0.25 is +25%), what unlocks it (`cost` at the pact stone, or a `deed`).
- **A perk** (`content/perks/<id>/`, a `PerkBase`): its text, its `group` (a plain id: `greed`, `grit`, `pathfinder`; a new group is a perk naming a new one, no list), its `effects` (`StatEffect`s, every seat's), what unlocks it (`cost` at the perk satchel, or a `deed`). A group's shown name is its id's, capitalised.
- **A folk** (`content/folk/<id>/`, a `FolkBase`, a living staff with its look and lines, as the Runekeeper's): the place it keeps, the islet it lives on, its `order` among the folk to rescue (the first is the Wright), its lines (rescued, waiting at the coast, at its place).
- **An islet** (`content/islets/<id>/`; planned under `content/rooms/hub/islets/`, moved in MP7: everything under `rooms` is a room): its folk, its outline (shape JSON), its socket on the first island, its baked floor and rune field, the place zones its folk's props stand in. The first island offers fixed sockets round its coast (six); an islet names one, and the validator refuses two on one socket.
- **A codex page** (`content/codex/<id>/<id>.tres`, a `CodexPage`): what it records (`reactions`: every reaction of `content/spells/reactions.tres`; `foes`: every enemy and boss; `combos`, from MP12b) and its **milestones** (every N entries and the full page: a little Runedust, answer 28).

### Deeds

A deed (`DeedRule`, core/base; one file each, `content/meta/deeds/<id>.tres`, named by id from the entry, pact, perk or blueprint rule it unlocks) is a list of conditions on one run, all of which must hold, checked once at its end. Each condition is a `fact`, an `at_least` or an `at_most`, and an optional `id`. **The facts are counted by Progression's run tally** (`gameplay/progression/run_facts.gd`, its own script, apart from the hub's ledger; hashed, snapshotted) from events it hears: `won`, `players` (seats that took part), `rooms` (the party's rooms cleared, each room once), `bosses_down` (by id), `reactions_found` (distinct reactions fired by seats' spells), `seats_downed`, `distinct_builds`, `pacts_on`. A deed over existing facts is a file; **a new fact is a counter in `run_facts.gd`** (a trade-off named in "Architecture").

- "Down the Old Broom" is `bosses_down, id = old_broom, at_least 1`; "win with four players" is `won ≥ 1` and `players ≥ 4`; "down the Old Broom with no wizard hit in its fight" is `bosses_unhurt, id = old_broom, at_least 1` (answer 50).
- **Done once, kept:** Progression tells `deed_done(id)` at the run's end; the save keeper records it in `[meta]`; `RunMeta` carries the deeds done, so a deed's unlock enters every later run by the same one way.
- The open world's `world_lower_vaults` stays its own `RunRuleChange`, as it is.

### The currency: Runedust, a choice (answers 7, 25)

Glittering dust of old runes, a collectible found in a run and gathered by the Runekeeper's island. It is the save's, not a seat's, and it is never spent in a run: coins stay the run's money. **There is no payout for a room or a win** (answer 25): it is picked up in a run, from the Rune Hollow's shrine and the piles bosses and mini bosses drop (answer 26), and taking it costs something of that run: "Does he want to be stronger in the current run or use it to enhance future runs".

**Where it comes from** (answer 26):

**1. The Rune Hollow** (proposed name; kind `rune_hollow`, `content/room_kinds/rune_hollow.tres`): a room whose reward is Runedust, and where taking it costs this run three ways at once (recommended; alternatives in open question 1):

- **A detour:** it is a **dead end off the way** (`dead_end`, `off_way`), so going there is time and risk spent away from the way to the boss and from the treasure, shop and Spellmerger rooms; a party that skips it loses nothing but the dust.
- **A trial:** its door is a **gather door** (every standing wizard at it, as the challenge room's), the room **seals**, and it is filled with **elites** (`fill = elites`, as the challenge room; its budget the room's, scaled by depth): health, potions and the chance of going down are spent on it.
- **A choice at the end:** cleared, a **rune shrine** (a prop of the room) offers **each seat its own pick** (rule 3: nobody waits for or picks for anyone): **a pile of Runedust, or one of two power rewards** rolled from the `rune_hollow` table (a level 2 card, a relic, a rolled staff, a sigil). The pick not taken is gone. An unpicked shrine carries over as the unspent icon (rule 4).
- **How often** (the crypt's kind table, one line; answer 32): `least = 1`, `chance = 0.5`, `max_per_run = 3` (per biome: one always, about two on average, three at most, all off the way, so a party has to go looking for the rest), `first_row = 2` (not in a biome's first rooms), `dead_end = true`, `off_way = true`, `weight = 1`, `required = true` once MP5b has tagged its templates (as the challenge room's line, otherwise). Its templates: crypt rooms whose `kinds` list `rune_hollow` (two existing fight templates tagged, and one made for it later).
- **The pile:** the kind's own number, `RoomKind.dust` 20, grown by `MetaRules.dust_per_biome` (0.5) for each biome deeper in the world (the biome's world depth, open world decision 16): **20 in the first biome, 30 in the second**, each seat's own (then × the run's dust scale and the seat's streak, below). Its rewards table is the kind's `rewards = &"rune_hollow"`, as the challenge room's is `challenge`.
- **Beside the challenge room:** the Hollow is the challenge room's sibling (the same elite fill and gather door, the door rule: shared decisions are made by walking), told apart by its reward: the challenge room's chest of rarer things, the Hollow's shrine of dust or power. A biome may hold both; each is its own line of the kind table and its own off-way dead end. (Making the challenge room the Hollow instead is open question 1 (d).)

**2. Bosses, mini bosses and, rarely, elites** (answers 26, 33): each drops **a pile of Runedust** where it falls, beside its blueprints, said in data of its own: `MetaDrops` (core/base), one file each in `content/meta/drops/` (`for` an enemy's id, or `elites_of` a biome's id; `dust`, `blueprints`, `chance`; `when`: `death`, or `room_clear` for a mini boss of several bodies, which pays once as its lair is cleared): **a boss 15, a mini boss 8** at first; since 2027-01-02 (the owner: "The mini boss always drops some") every one of them, place by place, **a mini boss 15, 18, 21, 24, 27, its boss 20, 24, 28, 32 and the castle's three 30, 34, 40** (content/meta/README.md), **an elite 5 at a chance of 0.1** (`crypt_elites.tres`). `EnemyBase` and `MapRules` know nothing of it: Rewards indexes the drops by id once, in the run's `ContentPool`, and looks an enemy up by the id of the body its death event already carries. It lies in the world, shared, first come (rule 3), the party's whoever takes it. Its cost is the fight itself; the mini boss's lair is a detour of its own.

**3. The codex's milestones** (answer 28): every 5 entries of a page, 10 Runedust; a full page, 30 (numbers in each page's data); paid as they are reached, outside runs.

**Farming** (answer 32): a party that sets out for Runedust has a real, efficient path; one that ignores it loses nothing:

- **More Hollows than a party meets by chance:** about two a biome, off the way (above), and more in a bigger biome (its own kind line's `max_per_run`; the open world's 20 to 28 room biomes set 4 or 5): seeking them all is the farm.
- **A streak:** each Hollow pile a seat takes raises its next pile in the run by `MetaRules.dust_streak` (+25%), up to `MetaRules.dust_streak_cap` (× 2): a seat that keeps choosing dust gets richer piles; one that takes power keeps its streak where it was. Rewards' state, counted, snapshotted.
- **Pacts make every pile richer** (`DustEffect`s, added: all three × 1.75), and a harder run is the price.
- **Dowsing Rod**, a new perk of the Pathfinder group (the groups are data, a perk naming its group): every Rune Hollow of the biome shown on the Y map from the start (`hollow_reveal`, a `RunStats` row read by the map's reveal), so a farming party plans its way.


- **No waiting:** the shrine's pick is each seat's own, as a chest's is; a pile on the floor is first come, as every drop.
- **The party's pool:** whoever takes it adds it to the party's Runedust, the slot's (local seats share it; online it is the host's, answer 9). Rewards tells Progression what a seat took (`dust_taken(seat, amount)`: a shrine's pile picked, a dropped pile taken); Progression tells the save keeper (`currency_changed(&"runedust", amount)`), which writes it after the steps.
- **Kept, whatever the run does** (answer 27): taken, it is the save's at once, as a blueprint is, so a lost run keeps it and **a quit keeps it all** (answer 17 holds by itself; nothing is paid at a quit). This does not break the choice: its price, the power not taken, was paid in the run, and a run lost because of it is part of that price.
- **One scale for every pile:** every pile (a shrine's, a dropped one) is worked out in whole numbers, as written in `MetaRules`: `floor(base × scale_bp / 10000)`, where `scale_bp` is 10000 + the `DustEffect` shares (basis points, added; answer 22, below), then, for a shrine's pile (each seat's own), × the party's factor (`MetaRules.dust_party_bp`: 1 player 20000, 2 players 10000, 3 players 6667, 4 players 5000: two piles' worth shared among the seats) and the seat's streak (`MetaRules.dust_streak_bp` +2500 a pile taken, to `dust_streak_cap_bp` 20000), each a floor in that order; no float touches it. A boss's or an elite's pile is the party's and is not scaled by seats. Worked out once at the start from the ruling's `dust` section, except the streak, which is Rewards' state.
- **Dev tools:** in a run in which a dev command was applied (`dev_give_requested`, `dev_spawn_requested` and the like, seen by Progression as the commands they are) no Runedust, blueprint or folk is offered (the shrine offers only its power rewards, and no pile drops) and no deed is done (answer 18). The hub's cheat code reaches no run already (RL8), and the codex records only in runs.
- **The run-end screen** shows the Runedust taken, the blueprints found, the folk freed and the deeds done (`meta_told(dust, deeds, finds)`, Progression's at `run_ended`); deeds are checked at a run's end, so a quit run does none.

### One writer: the save keeper

Everything that changes the save's meta reaches it as an event heard after the steps, and the save keeper alone writes it, **as a change, never a total**: `currency_changed(&"runedust", amount)` adds `amount` (a payment's minus, a pile taken's plus), `meta_built` raises a rank, `deed_done`, `blueprint_kept`, `folk_rescued` and `islet_raised` add an id. The codex keeper (below) hands its milestone payments to the save keeper the same way. So a codex payment made while the hub stands is never overwritten by the hub's balance, and nothing is written while a replay plays.

### Co-op: whose save

- **Local seats share the slot.** Every seat on the machine plays the slot in play; what any seat takes, finds or rescues is the slot's.
- **Online is the host's save** (answer 9). As run generation's decision 3 already says: the hub takes the host's meta, every machine plays by it, and only the host's machine writes it. A guest's own save gains nothing, its codex included.
- **Anyone buys** (answer 10): every seat in the hub, a guest's online too, may spend the host's runedust and change the party's pacts and perks (no-waiting rule 1: nobody's pick waits for another's). Two seats buying the last rank in one tick: the commands are applied in seat order, the lowest seat first; the second is refused ("Already built").

### The pool filter (decisions 4, answer 11)

- **One seam, every site:** `ContentPool` (core/base, pure) is built once at the run's start from the registry and the run's meta (`ContentPool.of(registry, meta, rules)`) and held as derived state of the sim (rebuilt after a snapshot's restore): its `cards()`, `relics()`, `sigils()` are the unlocked ones (an item with no blueprint rule, a built blueprint, or a done deed), and it carries the drops index (`MetaDrops`) and the blueprints not yet found. Every roll site (foes' cards, chest and altar lines, staff rolls, the relic and sigil gathers, elites' staffs, the bots' shopping) reads its pool from it and never sees the meta or a blueprint rule; a chest or altar line naming a locked item is skipped as a tier with nothing in it. **A lint test** (`test_content_pool_rules.gd`, as `test_sim_rules.gd`) fails any direct `get_all` of cards, relics or sigils in gameplay/ or bench/ outside the pool, so a new roll site cannot leak locked items.
- **A tier left with no item** falls to the next lower, as today (`LootTier`); with nothing unlocked at any tier a line gives its chest's coins.
- **Tests and bots** run with a meta of everything built (`RunMeta.everything()`, the default of a test's host and of `tests/bots/playtest.gd`), so the existing reward, loot and combo tests are unchanged; `test_meta_pool.gd` plays every site with the core set alone and finds no locked id over many seeds. Until MP9 no content carries a rule (answer 39), so the test gives the items their rules itself.

**The core set** (answer 11): the starter builds' cards (`dash`, `shield`, `swing`, `slam`, `fire`, `bolt`, `zap`, `rune`: 8 of 87), **2 relics** (answer 20: Ember Ward and Splitting Seed) and **2 sigils** (`staff_souls`, which the Warden starts with, and `cast_when_hurt`). Since 2 January 2027 a handful of plain modifiers too (`bigger`, `plus_two`, `faster_casting`, `homing`, `echo`; the owner's ask, [first-playthrough.md](first-playthrough.md), "What there is to find"). Everything else started locked as MP9 was built: 79 cards, 7 relics, 7 sigils (93 items: 89 by blueprints, 4 by deeds). The Armory's rank cards (MP11) are given in a build's bag by the rank itself; whether they also drop follows their own blueprint rule, as any card's.

**What a small core means for the first runs:** a new save finds only those cards (8 as MP9 was built, 13 with the handful since 2 January 2027), so the early runs are about merging them (level 2, level 3), deepening a spell with the handful, and finding blueprints. The first boss down is the turn: it drops the first blueprints and frees the Wright, who brings the blueprint table. Until then the Runedust taken buys the Runekeeper's boons. The pace is set by bosses, mini bosses and elites (below, and "Balance"); more of them later raise the rate by themselves (answers 19, 24).

### Blueprints (decision 6, answers 19, 23, 24)

- **Bosses and mini bosses** (answer 19). **A boss** is a biome's boss (`content/bosses/`, its room the `boss` kind: today the Old Broom). **A mini boss** is an enemy of the `mini_boss` kind (its stagger kind `mini_boss`, filling a room of the `lair` kind: today the Bound Three, in the crypt's lair, which replaces a secret room at a chance of 0.33, at most one a biome). **Elites, rarely** (answer 23): any enemy standing as an elite (a fight's, about one fight in four from depth 3, or the challenge room's).
- **How many, in data** (answers 23, 24; `MetaDrops`, above): **a boss 2, a mini boss 1** (its drops file); **an elite one at a chance of 0.05** (the biome's elites' drops file).
- **Taken, kept:** a blueprint is an item (`ItemKinds.BLUEPRINT`, its id the drawn thing's) lying in the world, shared, first come (no-waiting rule 3); whoever takes it, it goes straight to the save: Progression tells `blueprint_found(seat, id)` as it is taken, the save keeper writes it after the steps; the run's end, won, lost or quit, changes nothing. It takes no bag slot. One left lying is lost with the run, as any drop.
- **Built at the blueprint table** (the Wright's islet): the table lists the found blueprints with their cost (by tier: common 6, uncommon 8, rare 12, very rare 20, fabled 30); building one is a row's `apply` (the one place command), and the thing is in the pools from the next run.

### Hub folk and islets (decision 5, answer 14)

- **A cage in a run** (a world run's; a chamber run's: [rescue-room.md](rescue-room.md)): the folk's own cage (content/props/folk_cage, the folk in it) stands in a special room (treasure, secret, challenge; at most one a world), holding the first folk of `FolkBase.order` the meta has not rescued. **Only a seat's spell breaks it** (a foe's shot or a boss's sweep never does), so a fight never frees it by chance. **The first, the Wright** (the blueprint table), stands in the first biome's boss room until rescued, so the first boss down brings the first islet.
- **Freed, kept:** `folk_rescued(seat, id)`, written at once as a blueprint is, run won, lost or quit; the folk rises in a beam (Feel's departure look, its own).
- **Waiting at the coast:** at the next landing the folk stands at its islet's socket on the first island's coast beside a dark rune (its islet ready, not raised). Nothing else in the hub waits on it.
- **Raised by a player** (answer 14): the first seat's A there is the place command on the islet's rescue row, applied by Progression on the tick: the islet is raised (`islet_raised(id)`, kept by the save keeper) and **the raising plays** on the tick, the same on every machine: the islet climbs out of the void under the socket (laid in its room layer from the start, its body rising by whole art pixels over about 2 seconds, Smooth), its bridge's runes light one glyph a frame from the coast outward, a held chord (`islet_rise`), motes off its underside, and the folk walks the bridge to its place, which works once the bridge is lit. No runedust. Every landing after shows it raised; the island's ring 3 reaches it.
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

- **A place's menu** is per-player, as the builder and the Armory are, and one generic menu for every place: it renders the `RowView`s of the rows naming that place (`PlaceRow.view(meta, ledger) -> RowView`: text, price, enabled, why not), and knows no kind of row: a seat's A at the place opens it for that seat only, the game going on for everyone (no-waiting rules 1 and 2). It lists the place's entries with their rank, cost and effect, greyed when the balance is short or a need is unmet.
- **One command for every place:** `place_act_requested(place, row, arg)`, appended to `InputFrame.COMMAND_NAMES` once (MP3a), applied at the next tick's start by Progression, which finds the row and calls its own `apply` (a purchase, a toggle, a perk set, an islet raised are each a row's `apply`; a new verb is a new `PlaceRow` class, never a new command). A purchase: it checks the hub's meta state (the header's meta and everything bought since, hashed), takes the cost, raises the rank, and tells `meta_built(entry, rank)` and `currency_changed(&"runedust", -cost)`; the save keeper writes both after the steps. Every machine in the hub sees the same purchase.
- **A run from the circle takes the meta the hub holds now:** Progression is the one owner of the hub's meta (the ledger, the pacts on, the perk of each group); after every change it hands the frames service the `RunMeta` it now makes (`Frames.hold_meta(meta)`, a core hook), and a run begun inside the hub's recording takes that held value (`Frames.next_run_meta`), as it takes the header's unlocks today. Flow asks only "start" and knows nothing of meta; a replay replays the same commands, so Progression holds the same meta at the same tick. The next landing's recording reads the save, which holds the same.
- **The places stand off the first island.** The circle, the spawns and the Armory never move; the hub awakening's rule holds ("every player spawn within 96 units of the circle's area"; "nothing new stands between a spawn and the circle"; a folk waiting at the coast stands at a socket, out of the way). The awakening's ring 3 reaches the farthest islet raised (a reach per islet, a test pinning it to the farthest floor).

### Pacts (decision 5, answer 12)

- **Chosen at the pact stone** by any seat (a per-player menu, each unlocked pact a toggle, a pact bought on at once, answer 51; the pacts on kept in the save, so they stay on from landing to landing, answer 49; they stack, their `DustEffect`s added, answer 22; through the one place command, below; the last change wins, two seats in one tick in seat order): Progression's state, shown on the circle's line ("Pacts: Thin Veil, Lean Purse") from Progression's `pacts_changed` event. The run starts when everyone steps into the circle, as now: stepping in is each player's consent, the door rule.
- **Into the run** with the hub's meta state (above); the Run area applies their changes after the save's (`RunDefinition.changed_by`). **Their reward is richer piles, not a payout** (answer 25): each pact's `DustEffect` raises every Runedust pile of the run (a shrine's, a boss's, a mini boss's), the bonuses of the pacts on added (answer 22).
- **The first three** (proposed; numbers on existing targets only):

| Pact | Changes | Dust bonus | Unlocked by |
| --- | --- | --- | --- |
| **Thin Veil** | foes' health and the room budget × 1.25 (the depth scaling's start and end, `SCALE_DEPTH_START`/`END`) | +25% | 25 Runedust at the pact stone |
| **Lean Purse** | `coin_drop_scale` × 0.7 | +20% | a deed: beat the Favourite (first: win a run; the owner, 2026-12-26) |
| **Brittle Staff** | each wizard's most health × 0.75 (`WizardEffect`) | +30% | a deed: down the Old Broom with no wizard taking a hit in its fight (answer 50) |

### Perks: unlocks in groups (decision 5, answer 13)

- **Perks are unlocks:** each is bought at the perk satchel (or earned by a deed) once, for good.
- **One active perk a group, for the party** (answer 21): at the satchel any seat sets the party's perk in a group (through the one place command, or none; the last change wins, as pacts), Progression's state, shown on the circle's line under the pacts (`perks_changed`). It applies to every seat in the run, in the run's meta.
- **The first ten** (the owner's example groups, kept, and Dowsing Rod for farming, answer 32; proposed numbers; new rows of `RunStats` read where their thing is):

| Group | Perk | What | How |
| --- | --- | --- | --- |
| **Greed** | Spare Rune | an altar's first reroll is free | `start_reward_rerolls` +1 (a reroll can refresh an altar's items, run loop answer N) |
| | Merger's Thumb | Spellmerger merges cost less | `merge_price_scale` × 0.75 (Rewards' merger) |
| | Fence's Eye | items sell for more | `sell_scale` × 1.5 (Rewards' altars) |
| **Grit** | Quick Revive (id `quick_hands`; renamed from Quick Hands by the owner, 2026-12-21) | a downed teammate is revived faster | `revive_scale` × 0.7 (gameplay/coop) |
| | Second Wind | an extra health pickup each biome | `biome_heals` +1: a small healing potion by the party as each world of a run begins (Rewards; MP14b reads "each biome" as each world) |
| | Warded Start | a small shield at the start | `start_barrier` +2: two barrier charges as each world of a run begins (Combat's barrier) |
| **Pathfinder** | Pocket Key | a key at the start | `start_keys` +1 (Rewards' keys) |
| | Cartographer | special rooms seen on the map | `special_reveal` 1: special rooms' kinds on the Y map from the start (the map's reveal, as `map_reveal` is) |
| | Lucky Start | a bonus chest in the first treasure room | `first_treasure_bonus` +1: one more chest, each player's, in the run's first treasure room (Rewards) |
| | Dowsing Rod | Rune Hollows seen on the map | `hollow_reveal` 1: every Rune Hollow of the biome on the Y map from the start (answer 32) |

### The codex (decision 5)

- **What it records:** each reaction that fires for a seat's spell and each foe and boss a seat downs, the first time on this save, **in runs only** (the hub's cheat code and training dummies never fill it). Combos since MP12b: a card's `combos/<id>.json` (its test scenario) is read by the registry as a `ComboRecipe`, found when its runs of cards are contiguous runs on a seat's staffs, told by Spells as a staff is built (`combo_cast(caster, combo)`; the caster's seat read by the keeper).
- **Outside the simulation:** the HUD's codex keeper (beside the save keeper) holds the slot's seen ids in memory (read once as the slot is chosen), hears `reaction_triggered` and the downed foes after the steps, and shows its toast ("New in the codex: Shatter"). Nothing of it is in a run's state. It writes nothing itself: new ids and milestone payments go to the save keeper. A guest's machine plays a replay and writes nothing (answer 9).
- **Milestones pay a little Runedust** (answer 28; never a blueprint, answer 19): every 5 entries of a page, 10; a full page, 30; paid as they are reached, handed to the save keeper; the hub shows them from its next start (each landing). The pages are read at the codex place, a per-player menu: what each entry is, where it was first met; unknown entries as their silhouette.

### Data in the run: `RunMeta`

**Every boost, pool filter, pact and perk enters a run one way:** from the host's save as the hub's recording starts, plus the hub's choices since, in the run's start; nothing is read from the save during a run (docs/DESIGN.md, "One game, the same everywhere"; core/sim/README.md, "A run's start").

- **`RunMeta`** (core/sim, plain data, beside `RunUnlocks`): the entries built and their ranks, the deeds done, the blueprints found and built, the folk rescued and the islets raised, the perks and pacts unlocked, the Runedust balance (for the hub's payments), the host's seats, and, for a run, the pacts on and the perk of each group.
- **Its bytes** are read as strictly as a frame: every id is written as its index in the sorted list of meta ids the registry holds (a varint), each list sorted and each index once, a rank a byte; the header already carries the content's hash, so both ends index the same list, and **a new content folder never bumps the format**. `meta_now` drops ids the registry no longer has (a deleted entry kept in an old save) before they reach the header, so decoding never meets one. Limits: two-byte counts, 4 KB in all, far past the content (about 150 ids today); a header past them is refused with its reason, never cut. The format grows by one, once, in MP3a.
- **Two ways in, one shape:** a recording's start (the hub, at each landing; a replay's play) takes it from the header, which the host fills from `Run.meta_now` (the frames service's meta source: the save's `[meta]`); a run from the circle takes the meta Progression holds on the frames service (above). A guest's machine never calls `meta_now`.
- **Its effects** are worked out from it once at the start, never stepped: `Tick.begin_run` makes `Sim.meta_ruling` (`MetaEffects.of`) and `Sim.content_pool` from `Sim.meta`, **derived state** (`DERIVED`, rebuilt in `rebuild_derived` after a restore, never hashed apart from `Sim.meta` itself), and each reader takes its section in its own `begin_run`: no event, no order between areas. Snapshots and hashes take `sim.meta` as they take `sim.unlocks`.

### A fully unlocked save (answer 29)

- **A main menu entry, "Unlocked save"**, beside Play: it opens the save picker (a used slot asks before it is overwritten, as a New game does), writes a **fully unlocked save** to the chosen slot and starts the game from it, as Play does with that slot. Nothing else differs: it is an ordinary save, so the run's meta, the header and every rule work as for any save, and what is tested on it is what players get.
- **Fully unlocked:** every card, relic and sigil's blueprint built and every deed done (so the pools are everything), every hub entry at its top rank (the boons, the tome, the Armory's rank cards), every folk rescued and every islet raised, every perk and pact unlocked, the intro marked seen, and **999 Runedust** to test anything bought later. Worked out from the registry, never from a list: every meta content type implements `MetaContent` (core/base: `meta_id()`, `top_rank()`), and `SaveMeta.everything(registry)` (core/save) takes every registry resource that is one, so a new kind of unlock is in it by being a `MetaContent`, and nobody edits `everything()`. The slot's card says so ("Unlocked").
- **Dev runs:** the save itself is no dev command, so its runs play and pay as any run's (a tester sees the real rewards); the dev menu's commands still mark a run as a dev run (answer 18).
- **Built early, grown by each step:** MP4b, right after the pool filter, so every later step is tested on a full save; each later kind of unlock is in it by implementing `MetaContent`, and `test_save_meta.gd` checks that a fully unlocked save leaves nothing of the registry locked.
- **In every build** (answer 30): as the cheat code is (docs/PLAN.md: no demo flag; every build shows every card).

### Older saves (answer 8)

- **A save from before MP1** has flags, stats and playtime and no `[meta]` section: it reads as a new save's meta (no runedust, nothing built, the core set), its flags kept (`world_lower_vaults` still adds its biome). No grant.
- **A later meta version** only adds keys; an id the registry no longer has is kept in the file and ignored (a card deleted, an entry removed), so a save never breaks on content changing.

## Balance: a first sketch (answers 24, 25)

Numbers are the plan's first guess, data in the folders, tuned at the owner's playtest (MP16). **It now takes about 30 runs for an average party to own everything today** (answer 24: slower, rising as bosses are added). Blueprints set that pace; the Runedust costs are sized to it, so a party that trades a fair share of its power for Runedust has the dust to build each blueprint as it is found. Assumed, as before: about two players; a third of runs lost in the first biome, a third in the second, a third won.

**Blueprints found** (answers 23, 24): an average run downs about one boss (none in a run lost in the first biome, one in the second, two in a won run), finds the lair in about one biome in three (about 0.55 a run), and meets about 6 to 7 elites (assumed: about one fight in four from depth 3 has an elite, and a challenge room, all elites, in about half the biomes): about 1 × 2 + 0.55 × 1 + 6.5 × 0.05, **about 2.9 blueprints a run**, so the 89 found-kind blueprints in **about 30 runs**; the other 4 locked items by deeds. Each new boss adds 2 a run where it is reached, each new lair about 0.3: a third biome with its boss and lair, reached in about one run in three, would bring it to about 24 runs.

**Runedust taken** (answers 26 to 28, 32, 33; a party of two; an average run passes through about 1.7 biomes, so about 3.4 Hollows stand in it):

| Party | Hollows taken on | Piles taken | Runedust a run | Runs to buy everything Runedust buys (about 1,725) |
| --- | --- | --- | --- | --- |
| **Ignores dust** (always the power pick) | the ones on its way | none | bosses' and mini bosses' about 19, elites' about 3, the codex about 8: **about 30** | about 58 |
| **Casual** (takes the pile about half the time) | about 1.5, the ones it meets | about 1.5 for two, about 25 each | about 38 + 30: **about 68** | **about 25** |
| **Farming** (seeks every Hollow, always the pile, Dowsing Rod) | about 3.4 | about 7 for two, the streak averaging × 1.4 | about 240 + 30: **about 270**; with all three pacts about 450 | **about 6** (about 4 with the pacts) |

A solo player meets the same Hollows and its shrine's piles are × 2, so the same as two. **Farming buys every boon, tome rank, Armory rank, perk and pact within about 6 runs and builds each blueprint the run it drops**; it cannot make blueprints drop faster (they come from bosses, answer 19), and a party that trades its power for dust risks more lost runs, so fewer bosses.

**Revised on 2027-01-02** (the owner: "The mini boss always drops some"; the table above is from two places, a boss 15 and the one mini boss 8, and no other boss ever paid). In a chamber run the mini boss stands halfway through each place and can't be walked around, so what a party takes from bosses alone, before any Rune Hollow, elite or codex milestone, goes by how far it gets:

| It falls in | The mini bosses and bosses it downed paid |
| --- | --- |
| The Vaults, past the mini boss | 15 (a first rank of the tome) |
| The Graveyard, past its mini boss | 53 |
| The Lost Shore, past its mini boss | 98 |
| The castle gardens, past their mini boss | 150 |
| nowhere: the Favourite down | 313 |

So everything Runedust buys (about 1,725) is about 6 won runs' piles, or about 30 that end in the Graveyard; blueprints, now 1 from every mini boss and 2 from every boss as planned, come 3 to a run that falls early in the Graveyard and 4 past its mini boss (elites' few besides), so the "about 30 runs" of this section's other paragraphs, from two places, is now the slow end. Not yet judged in play.

**The pace, plainly, as first sketched for two places: about 30 runs** to own everything, for a casual and a farming party alike, set by the blueprints (89 at about 2.9 a run); **the Runedust side takes a casual party about 25 runs and a farming party about 6**, and a party that never takes dust about 58. Each new boss adds 2 blueprints and a pile where it is reached, each new lair 1 and a smaller pile; a third biome with its boss, lair and Hollows, reached in about one run in three, would bring it to about 24 runs.

**Costs** (about **1,725** in all; every number below is data in its folder, "Architecture"):

| What | Ranks | Cost each rank | Effect a rank | All |
| --- | --- | --- | --- | --- |
| Islets (five) | — | free: a rescue makes one ready, a player raises it (answer 14) | a place | 0 |
| Runekeeper: Full Purse (starting gold) | 3 | 10, 20, 30 | `start_coins` +15 | 60 |
| Runekeeper: Rich Dead (enemy gold) | 3 | 10, 20, 30 | `coin_drop_scale` +0.1 | 60 |
| Runekeeper: Lucky Find (a tier higher) | 3 | 10, 20, 30 | `loot_luck` +0.15 | 60 |
| Runekeeper: Mending Drops (health) | 3 | 10, 20, 30 | `heal_drop` +0.03 a foe (a small healing potion) | 60 |
| Tome: Vitality, Might, Focus, Stride | 3 each | 15, 30, 45 | most health, power, staff regen and move speed +10% a rank each (answer 48) | 360 |
| Armory: a rank card a build | 2 | 20, 40 | each build's next rank card in its bag | 60 |
| Blueprints (89 found-kind) | 1 | by tier (`MetaRules.blueprint_prices`): common 6, uncommon 8, rare 12, very rare 20, fabled 30 (about 10 on average) | the thing in the pools | about 900 |
| Perks (ten) | 1 | 10 (the second of a group 15, the third 20, the fourth 25) | a perk to set | 160 |
| Pacts (three) | 1 | Thin Veil 25; the others by deeds | a pact to toggle | 25 |
| **All** | | | | **about 1,725** |

The first boons can be bought after the first run that takes a shrine's pile or downs a boss; the first blueprints come with the first boss down (with the Wright and the table).

**The power ceiling** (decision 3, small boosts): a wizard with every tome rank has +30% most health, +30% power, +30% staff regen, +30% move speed (answer 48); every Runekeeper rank gives +45 starting coins, +30% coins, `loot_luck` +0.45 and a 9% healing drop a foe. The bots' clear times with and without are printed (MP15); the starter balance test, which compares builds with each other, holds with every build's rank cards in (MP11).

**Measured (MP15, 2026-12-17; `tests/bots/playtest.gd --runs`, tests/bots/README.md, "The long bench")**: two players, seed 11, the Armory's builds, the spending strategy of `bench/bots/bot_spend.tres`. A full run takes about 25 minutes of wall time on the bench machine, so 30 runs did not fit in the 25 minutes given; the pace is extrapolated from what did. **The bots as they play** (11 runs in 25 minutes): every run lost in the first biome, 3 to 9 of about 45 fights cleared, no boss, no Hollow, no blueprint; about 2.3 Runedust a run gained (piles of elites and the codex's milestones): the bots, not the numbers, set this pace, and no number change would move it. **A party that never falls** (`--sturdy --farm`, one run of 2,400 game seconds, 31 of 41 fights, the Old Broom down, the Wright rescued): 334 Runedust taken from 16 piles (5 Hollow shrines and the bosses' and elites' piles) and 20 from the codex, about 354 a run, so **everything Runedust buys (1,735) in about 5 runs**, against the farming target of about 6; **2 blueprints a run** (the one boss downed), so every blueprint (96) in about 48 runs at one boss a run, against the plan's 2.9 a run with two. Proposals are MP16's (the owner's playtest), with the PR's open questions.

**Deeds** (first set, proposed, data in their folders): down the Old Broom (the relic Big Bang unlocked), beat the Favourite (the pact Lean Purse), beat it with four players (the fabled card `penta`), find ten reactions in one run (`possess`), clear a world with every seat on a different starter build (`portal`, `distinct_builds`). *Read as* (the orchestrator, 2026-12-16, MP9b): win a run with 2 or more players, each on a different starter build; since the owner's answer of 2026-12-26 ("Beating the Favourite") these three ask for it beaten, not for the run won.

## Events (first version)

Listed with their senders and listeners in "Architecture", "Events".

## Determinism, snapshots, 1–4 players

- **One shape, two ways in:** the meta enters at a recording's start (the header) or a circle run's start (the hub's state, handed with the party) and nowhere else; `test_determinism.gd` and `test_content_determinism.gd` run with a full meta and the core set; `test_snapshot_game.gd` restores a run with pacts, ranks and perks; a test buys in the hub and starts from the circle while recording, and the run has the rank, the pact and the perk.
- **The hub's payments, raisings and choices are one command** (`place_act_requested`) applied at a tick's start in seat order (two seats buying the last rank, raising one islet or toggling one pact in one tick: the lower seat's first, the second refused or toggling back), so two machines in one hub agree, and a recording of the hub plays them back; an islet's raising is the tick's, its look Feel's from it. Nothing is written by the simulation; the save keeper writes changes, not while a replay plays.
- **Fair from 1 to 4 players:** Runedust comes from each seat's own choices, so more players can take more, but each pays for it in its own power; blueprints are the party's drops, so their number does not grow with seats; pacts, perks and boosts are the party's.
- **Nobody waits:** every place's menu is a seat's own, the game going on; an islet rises while everyone plays.

## Architecture (answer 34)

The owner: "These changes and additions to the game need to be architecturally well designed and have low coupling, so it is easy to change them in the future". Five rules carry it: **data, not code** (every kind of unlock is a folder, every number is data); **one way in** (the meta reaches a run once, at its start, as one value); **one owner** (Progression alone owns the hub's meta); **seams, not call sites** (the pool, the ruling and the place rows are each one seam its users read); **areas never call each other** (events only, core/ the only shared code). Reviewed for coupling and extensibility by a fresh reviewer (PR #1344); its findings are folded in, the trade-offs it accepted are named at the end.

### Areas and what each owns

| Area | Owns | Knows | Never knows |
| --- | --- | --- | --- |
| **core/base** | the data types and pure functions: `MetaEntry`, `MetaEffect` and its classes with their `RulingSection`s, `MetaRuling`, `MetaEffects.of`, `ContentPool`, `MetaContent`, `PlaceRow` and `RowView`, `BlueprintRule` (a leaf), `DeedRule`, `MetaDrops`, `MetaRules`, `PactBase`, `PerkBase`, `FolkBase`, `CodexPage` | core only | any area, the save, the commands |
| **core/sim** | `RunMeta` (its bytes, strict), its place in the header, `Sim.meta` (state) and `Sim.meta_ruling`, `Sim.content_pool` (derived), the frames service's meta source and held meta | core only | the save's file, gameplay |
| **core/save** | `SaveMeta` (`[meta]` read, written as changes), `SaveMeta.everything(registry)` | core (registry) | the simulation, gameplay |
| **gameplay/progression** (new) | the hub's ledger (balance, ranks, islets raised, perks and pacts unlocked and on: hashed state), applying place rows, holding the `RunMeta` it makes on the frames service; the run's facts and deeds (`run_facts.gd`), the Runedust and finds a run took, dev runs | core | Rewards, Run, Flow, the HUD, the save |
| **gameplay/run** | the map, made with the ruling's `rules` section; `meta_now` (reads the save once, at a recording's start, as `unlocks_now`) | core | Progression, Rewards |
| **gameplay/rewards** | rolls from the `ContentPool`; the Hollow's shrine; dropped piles and blueprints; the dust scale and the seats' streaks; the `stats` section's rows | core | Progression, the save, the meta itself |
| **gameplay/flow** | the hub's layout (islets raised, from `islet_raised` and the start's meta); the Armory's rank cards (the `starter` section) | core | Progression, the save; pacts and perks |
| **gameplay/player, coop, combat, items** | each its own section or row (wizard stats; revive; the start barrier) and the events it already sends | core | meta progression as such |
| **gameplay/feel** | the looks: piles, shrines, islets rising, blueprints by tier | core events | the save, rules |
| **hud** | the one generic place menu (renders `RowView`s), the save keeper (the one writer), the codex keeper, the run-end line, the main menu's Unlocked save | core (events, save, `RowView`) | gameplay's scripts |
| **content** | every folder: entries, deeds, drops, pacts, perks, folk, islets, codex pages, room kinds, `meta_rules.tres` | core/base types | code |

**Dependencies run one way:** content → core/base types; gameplay → core; hud → core; nothing → hud or gameplay. The item and enemy types do not point at meta types: a blueprint rule is a leaf naming a deed by id, and drops are their own files keyed by an enemy's id. Inside gameplay no area names another; Progression is the one owner of the hub's meta and never reaches into Rewards, Run or Flow.

### Events

Every exchange between areas is an event in `core/events/events.gd`, a command through `InputFrame` (the HUD into the simulation), or a read of the start's derived state on the sim. No area calls another.

| Event, command or read | From | To | Carries |
| --- | --- | --- | --- |
| `Sim.meta_ruling`, `Sim.content_pool` (a read, derived at `Tick.begin_run`) | core/sim | Run, Rewards, Player, Flow, Combat, Coop, each its section, in its own `begin_run` | no event, no order between areas |
| `Frames.hold_meta(meta)` (a core hook) | Progression, after each ledger change | the next circle run's `Sim.meta` | the hub's `RunMeta` now |
| command `place_act_requested(place, row, arg)` | the HUD's place menu | Progression (the row's `apply`) | one shape for every verb |
| `dust_taken(seat, amount)` | Rewards | Progression | a pile taken |
| `item_picked_up` (existing) | Items | Progression (kind `blueprint`) | a blueprint taken |
| `enemy_died`, `player_downed`, `reaction_triggered`, `run_ended` (existing) | Combat, Coop, Run | Progression's run facts; the codex keeper (view) | as today |
| `combo_cast(caster, combo)` | Spells (MP12b), as a staff is built | the codex keeper (a seat's caster) | a combo the caster's staffs make |
| `currency_changed(&"runedust", amount)` (existing) | Progression | the save keeper, the HUD's balance | a change, never a total |
| `meta_built`, `deed_done`, `blueprint_kept`, `folk_rescued`, `islet_raised` | Progression | the save keeper; Feel and Flow (an islet); the HUD's toasts | ids |
| `pacts_changed`, `perks_changed` | Progression | the HUD (the circle's line) | the hub's choices |
| `meta_build_refused(seat, id, why)` | Progression | the HUD | why |
| `meta_told(dust, deeds, finds)` | Progression, at `run_ended` or a quit | the run-end screen | the run's line |
| `unlock_gained(id)` (existing) | Run | the save keeper | the world's flags, as today |

### Adding something is a folder or a class, never a list or a switch

| To add | Do | Edit nothing else because |
| --- | --- | --- |
| a boon, a tome stat, an Armory rank | a `content/meta/<id>/` folder (`MetaEntry`) | the place menu lists every row naming its place |
| a perk (or a group) | a `content/perks/<id>/` folder naming its group | groups are the perks' own ids |
| a pact | a `content/pacts/<id>/` folder | the pact stone lists every pact row |
| a deed over existing facts | a `content/meta/deeds/<id>.tres` file | entries, pacts, perks and blueprints name deeds by id |
| a locked card, relic or sigil | its own `blueprint` line | the pool seam reads the item's own rule |
| a folk, its islet and its place | `content/folk/<id>/` and `content/islets/<id>/` | places are the folk's `place` ids; the cage picks by `order` |
| a codex page | `content/codex/<id>/` | the codex lists every page |
| a dust or blueprint source | a `content/meta/drops/<id>.tres` file, or a room kind with a shrine and `dust` | Rewards indexes every drops file and reads `RoomKind.dust` |
| a new kind of effect | a `MetaEffect` subclass and its `RulingSection`, and its one reader | the ruling makes sections from the effects; no `KINDS` table, no switch, no edit to `MetaRuling` |
| a new verb at a place | a class implementing `PlaceRow` (`view`, `apply`) | one command for every verb; the menu renders `RowView`s |
| a new kind of unlock | a `MetaContent` type and its folders | the unlocked save and the validator walk every `MetaContent` |

### One value in, at the start

`RunMeta` is the one value: in the recording's header (from the save, by `meta_now`, when the hub's recording starts), or held on the frames service by Progression for a circle run. `Sim.meta` holds it, hashed and snapshotted; `Sim.meta_ruling` and `Sim.content_pool` are derived from it at `Tick.begin_run` and after a restore, never stored twice. Nothing reads the save in a run; nothing but the save keeper writes it, outside the steps, as changes (a restore re-sends nothing that was sent before, and a test holds it).

### Numbers are data

Every balance number lives in a content file; code holds only defaults that leave the game as it is, and the formulas (whole numbers, floors in a written order) are in `MetaRules`' own documentation and tests:

| Numbers | Where |
| --- | --- |
| entry costs and effects (boons, tome, Armory) | `content/meta/<id>/<id>.tres` |
| perk and pact costs, effects, dust shares | `content/perks/`, `content/pacts/` |
| blueprint prices by tier, the dust per biome, the streak and its cap, the party factors | `content/meta/meta_rules.tres` (`MetaRules`) |
| a blueprint's own price, if not its tier's | the item's `BlueprintRule.cost` |
| the Hollow's pile, its frequency | `content/room_kinds/rune_hollow.tres` (`dust`), its line in each run's kind table |
| bosses', mini bosses' and elites' piles and blueprints | `content/meta/drops/` |
| deeds' conditions | `content/meta/deeds/` |
| the codex's milestones | each page's data |

So a balance pass (MP16) touches content only.

### What each step may touch

- Each step changes only the files its row names, and the README of each area it changes (its contract).
- A step adds content through folders; it never edits another area's scripts to make room for it. The kind table of a run (`content/runs/*.tres`) is the one shared content file a new room kind joins, as every room kind does today.
- The frame format and the header format each change once (MP3a); later steps add rows and folders, not commands or header fields.
- A step that changes simulation state runs the determinism and snapshot tests.
- Balance changes are content-only PRs.

### Trade-offs kept

- **A new fact for deeds is code** (a counter in `run_facts.gd`): facts are reductions over events, and a data language for them would cost more than it saves; deeds over existing facts stay data.
- **The kind table** of a run is one shared content file every room kind joins, as today.
- **Entries, pacts and perks** are three folder types sharing the `MetaEffect` list and the `PlaceRow` interface: a little repetition, no coupling.
- **Progression holds two scripts** behind one entry (the hub's ledger, the run's facts): one area, two lifetimes, kept apart inside it.
- **The header grows by a format number once**, as earlier formats did.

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
| MP1 | **The save's meta:** `SaveMeta` (runedust, entries and ranks, deeds, blueprints found, folk rescued, islets raised, codex seen and milestones reached, meta version) in `SaveFile`'s `[meta]` section, written as changes; old saves read as new. **Done 2026-12-16.** | core/save (`save_file.gd`, new `save_meta.gd`, README.md), tests/core/test_save_file.gd, new tests/core/test_save_meta.gd | — | MP2 |
| MP2 | **The data** (done 2026-12-16)**:** `MetaEntry`, `MetaEffect`, `BlueprintRule`, `DeedRule`; the registry's `meta` folder and its validator (costs and ranks, needs acyclic, known places, named content exists); `content/meta/README.md` and one example entry (Full Purse) with its test; `blueprint` on `SpellComponent` and `ItemContent` (unset: no change) | core/base (new files, `spell_component.gd`, `item_content.gd`), core/registry, content/meta (new), tests/core | — | MP1 |
| MP3a | **`RunMeta` in the header and the circle run:** the bytes (ids as registry indices), the header's new format (once), `Sim.meta`, the frames service's meta source and `hold_meta`/`next_run_meta`, `Run.meta_now`, the one place command `place_act_requested` (the frame format bumped once); `RunMeta.everything()` as tests' and bots' default; a test that an empty meta plays as today. **Done 2026-12-16.** | core/sim (`run_meta.gd`, `replay.gd`, `frames.gd`, `sim.gd`, `tick.gd`, `input_frame.gd`, README.md), gameplay/run (`run.gd`), tests/core (test_replay, test_determinism, new test_run_meta.gd), tests/support | MP1, MP2 | — |
| MP3b | **The effects:** `MetaEffect`, `RulingSection`, `MetaRuling`, the first classes (`StatEffect`, `RuleEffect`), `MetaEffects.of`, `Sim.meta_ruling` as derived state made in `Tick.begin_run`, Run and Rewards reading their sections. **Done 2026-12-16.** | core/base (`meta_effect.gd`, `ruling_section.gd`, `meta_ruling.gd`, `stat_effect.gd`, `rule_effect.gd`, `meta_effects.gd`), core/sim (`sim.gd`, `tick.gd`), gameplay/run, gameplay/rewards, tests/core/test_meta_effects.gd | MP3a | — |
| MP4 | **The pool seam:** `ContentPool` (built at the start, derived state), every roll site reading its pools from it (one-line changes), the lint test, the registry's `core_set()`, `MetaEffects.of` looking its entries up in the pool; no content lines: the core-set-only behaviour tested with rules the test gives the items (answer 39: the lock lines move to MP9). **Done 2026-12-16.** | core/base (`content_pool.gd`, `blueprint_rule.gd`, `meta_effects.gd`), core/registry, core/sim (`sim.gd`), gameplay/rewards, gameplay/actor (`inventory.gd`), gameplay/run, core/items (`staff_roll.gd`), bench/bots/bot_shop.gd, new tests/core/test_content_pool_rules.gd, tests/gameplay/rewards/test_meta_pool.gd | MP3b | — |
| MP4b | **The unlocked save** (answer 29): `MetaContent`, `SaveMeta.everything(registry)` over every `MetaContent`, the main menu's "Unlocked save" entry through the save picker (overwrite asked), the game started from it, the slot card's tag. **Done 2026-12-16** (also `SaveFile.add_meta`, `SaveSlotSummary.unlocked`; `MetaContent` is three methods, adding `meta_sets()`, the save's sets an owned one is held in) | core/base (`meta_content.gd`), core/save (`save_meta.gd`, `save_slots.gd`), hud/menus/main_menu, hud/menus/save_picker, tests/core/test_save_meta.gd, tests/hud/test_save_picker.gd | MP4 | MP5 |
| MP5 | **Progression and deeds:** the Progression area born (`gameplay/progression/progression.gd`, its entry; `meta_ledger.gd`, the hub's ledger and `hold_meta`; `run_facts.gd`, the run's tally; joins the tick under a key of `Tick.STEPS`, its README's contract), `DeedRule` files (`content/meta/deeds/`), deeds checked at `run_ended`, a run with a dev command marked (state, set at the command's tick), the save keeper writing changes, the run-end screen's line (its Runedust part hidden until MP5b). **Done 2026-12-16** (also `project.godot`'s `Progression` autoload, `hud/panels/panels.gd` handing each end panel the line; the facts but `distinct_builds`, which waits for an event that carries a run's builds; the first deed `old_broom_downed`) | gameplay/progression (new), content/meta/deeds (new), core/events/events.gd, core/sim/tick.gd, hud/panels/save_keeper.gd, hud/panels/end/end_panel.gd, tests/gameplay/progression, tests/hud/test_save_keeper.gd | MP3b | MP4 |
| MP5b | **Runedust's data and drops:** `MetaRules` (`content/meta/meta_rules.tres`), `MetaDrops` (`content/meta/drops/`: the Old Broom 15, the Bound Three 8 at its lair's clear, the crypt's elites 5 at 0.1) indexed in the `ContentPool`, the pile on the floor and its look, `dust_taken`, the whole-number dust scale. **Done 2026-12-16** (also `DustSection`, the ruling's `dust` section, the pacts' empty hook until MP13; `dust_taken`, `dev_run_marked` and `dust_pile_changed` in core/events; the dev mark since the hub's landing, the hub's cheat code included (the Y map's teleport too until 2026-12-30: it is every player's, so it marks no run), kept by Progression alone and told to Rewards; a quit run's line, `meta_told` at the next start; the run-end screen's Runedust part shown; the pile's art, `art/meta/dust_pile@2x.svg`) | core/base (`meta_rules.gd`, `meta_drops.gd`, `content_pool.gd`), content/meta (`meta_rules.tres`, `drops/`), gameplay/rewards, gameplay/progression, gameplay/feel (the pile), tests/gameplay/rewards | MP5 | — |
| MP5c | **The Rune Hollow:** `content/room_kinds/rune_hollow.tres` (`dust` 20), its line in the crypt's kind table, two crypt templates tagged, its rune shrine (a prop; each seat's pick of a pile or one of two power rewards from a new `rune_hollow` table), the seats' streaks. **Done 2026-12-16** (also `RoomKind.dust`, `RewardTable.choices` (the shrine's two), `MetaRules.PILE_KIND`; Flow's `room_dust_due` (the kind's pile and its biome's world depth, `WorldScaling.depth_of`) before its `room_rewards_due`; Rewards' `RuneShrines` (`rune_shrines.gd`: the pile due, the shrine where the reward spots meet, the seats' streaks applied as a pile is shown and taken, so a waiting one grows too), each seat's offer a `RewardOffer.shrine` with its pile as its last choice (a reroll keeps it, a dev run strips it, its world going leaves it waiting); `rune_shrine_changed` and Feel's `rune_shrines.gd` (it rises, burns while a pick waits, dims spent); the shrine's art in `content/props/rune_shrine/`, drawn by Feel, no `PropBase` (Rewards stands it); the HUD's Runedust icon, `hud/widgets/runedust_look.gd`; the Hollow templates `arena_10` and `arena_15`) | content/room_kinds, content/runs/crypt.tres, content/rooms/crypt (two templates' `kinds`), content/props (`rune_shrine`), content/rewards (`rune_hollow.tres`), gameplay/rewards, hud (the shrine's pick in the reward menu), gameplay/feel (the shrine), tests/gameplay/rewards, tests/gameplay/run | MP5b | — |
| MP5d | **Runedust, a follow-up** (answers 40 to 44): the hub's Runedust counter, late piles lost, the pile redrawn to read better, the shrine's pile in a random slot, a bigger pickup box. **Done 2026-12-16** (the counter `hud/widgets/runedust_count.gd` at the hub's bottom middle, the pile's icon at 2x detail and the balance, fading in and out and rolling to a new number; told by the save keeper, `runedust()` and `runedust_told`, from `currency_changed` and the slot chosen; Flow's new `run_outcome_decided` (sent as the run's departure for the hub begins, Departure.TICKS before `run_outcome_reached`; the orchestrator's decision of 2026-12-16 to close that window) and Rewards hearing it, offering no Runedust from then, its floor piles said gone and a shrine's pile not yet picked taken from its offer; `art/meta/dust_pile@2x.svg` redrawn 60 × 48, 30 × 24 pixels in the world, and its icon; Feel's pile with a stronger floor glow, a halo and `MOTES` rising, for at most `MOST_MOTE_PILES` piles; answer 43: a shrine's pile in a slot rolled for each seat, `RuneShrines.pile_slot`, purpose `shrine_pile_slot` counted by `slot_rolls`, kept in its slot by a reroll; answer 44: `PickupReach.WALK_OVER` in core/base, 18 px, the reach of coins on the floor and the ground, piles and keys) | hud (`widgets/runedust_count.gd`, `panels/panels.gd`, `panels/save_keeper.gd`), gameplay/rewards, gameplay/flow (`run_outcome_decided`, the keys' reach), gameplay/items (`PickupRule.WALK_REACH`), core/events/events.gd, core/base (`pickup_reach.gd`), gameplay/feel (the pile), art/meta, tests | MP5c | — |
| MP6 | **Spending at the Runekeeper:** `PlaceRow` (`view`, `apply`) and `RowView`, the one generic place menu (a per-player HUD menu rendering `RowView`s), `MetaEntry` as a row, Progression's ledger applying rows in seat order, `meta_built`, `currency_changed`; the four boons (`start_coins`, new `coin_drop_scale` and `heal_drop` rows, `loot_luck`), foes' healing drop. **Done 2026-12-16** (`PlaceRow.rows_at(registry, place)`: every registry resource that is a row naming the place; Progression applies a row to a copy of the hub's meta and tells what changed from the meta before and after (`meta_built`, `currency_changed`), the seat `place_act_done(seat, place, row, why)`, the view `hub_meta_told`; the save keeper raises the rank; the Runekeeper keeps its place by data (`PropBase.place`, `place_reach` 40 px), Flow's `HubRules` telling each seat at it (`place_near_changed`), the HUD's "Visit Runekeeper" hint and its menu (hud/menus/place); Full Purse, Rich Dead, Lucky Find and Mending Drops at 10, 20, 30, each with its icon; `Loot.coins` (the whole part, one more by the fraction's chance) and `Loot.heals`, a roll only off the defaults; the healing drop a walk-over pickup at `PickupReach.WALK_OVER`, taken by a hurt wizard, `MetaRules.heal_drop_health` 15, drawn by Feel's `heal_drops.gd`; made a potion into the bag by MP6b) | core/base (`place_row.gd`, `row_view.gd`, `meta_entry.gd`), hud/menus (new `place/`), gameplay/progression, core/base/run_stats.gd, gameplay/rewards (`loot.gd`, `rewards.gd`), content/meta (four entries), content/props/runekeeper (its place zone) | MP5c | — |
| MP6b | **Mending Drops into the bag** (answer 45): the foe's healing drop a potion item, walked over into the bag, drunk from the bag or a quick slot; the floor heal removed. **Done 2026-12-16** (Rewards sends `walk_over_drop_requested` with one `MetaRules.heal_drop_potion`, `small_healing`, in place of `heal_drop_health`; the Items area lays it as a foe's loot, its row marked `GroundItem.walk_over`, and `PickupRule.walks_over` takes it as a coin is taken: the first standing seat in order whose feet come within `PickupReach.WALK_OVER` and with room in the bag; Ground items draws it with the potion's own icon; `HealDrops`, `heal_drop_changed` and Feel's `heal_drops.gd` gone; the roll as MP6 made it) | core/events, core/base/meta_rules.gd, content/meta, gameplay/rewards, gameplay/items, gameplay/feel | MP6 | MP7 |
| MP7 | **Islets and bridges:** an islet's folder (folk, outline, socket, bake), the hub laid from the meta's islets raised, a bridge of runes walked across (`core/` sockets), the islet's rescue as a `PlaceRow` (its `apply` raises it) and the raising played on the tick, the ring's reach per islet and its "touches nothing" test widened. **Done 2026-12-16** (`IsletBase`, a `PlaceRow` at its own place and `MetaContent`, and `CoastSocket` in core/base, six coast sockets in the hub's scene read by `RoomPlaces`; five islets, each one folder `content/islets/<name>/` (not under `content/rooms`: the registry holds everything under `rooms` a room, and the rooms' checks with it), their grounds drawn by the ground tool as it is (no tool change was needed); Progression's `islet_raised`, written by the save keeper; Flow's `HubIslets`: READY islets offered at their coast sockets through `HubRules`' spots and the one place menu, the raising `IsletBase.RISE_TICKS` of climb then a glyph a tick, the floor and the bridge cut out of the void at its end, `islet_shown` to the view; Feel's `islet_rise.gd` (the dark rune, the climb, the motes, the bridge's glyphs and its slab) and the islets' fields and ring 3's reach per islet in `hub_field.gd`; the `islet_rise` chord is left for MP8 with the folk's sounds) | content/rooms/hub (islets), tools (`ground_shape.py`, `magic_field.py`), gameplay/flow (the hub's layout), gameplay/progression, core (sockets), core/sim/input_frame.gd, gameplay/feel (`hub_field.gd`, the raising), tests/gameplay/flow | MP6 | — |
| MP8 | **Hub folk:** `FolkBase`, the `folk_cage` prop (broken only by a seat's spell), the cage's pick in a run, `folk_rescued` kept at once, the folk waiting at the coast and walking to its place; the five folk's looks and lines. **Done 2026-12-16** (`FolkBase` in core/base, `MetaContent` in the FOLK set; five folk, each one folder `content/folk/<id>/` with its look and its lines in its `.tres` (so a new folk is one folder; the Runekeeper's lines stay in content/story); the cage `content/props/folk_cage` (invincible, no triggers), its room picked by Run (`FolkCages`: the first folk not rescued, the Wright in the first biome's boss room, a later one in a treasure, secret or challenge room under its own purpose; none with a meta of everything) and stood by Flow as its room is entered (`run_prop_placed`, `RunProps`: a generic run prop, no folk named); a seat's hit (`hit_landed`, mapped to its seat) opens it and frees the folk (`folk_freed`, Run's), kept at once by Progression (`folk_rescued`, never in a dev run) and the save keeper; Feel's `hub_folk.gd` (waiting at the coast with its waiting line, walking the lit bridge to its place) and `folk_beams.gd` (the beam); the `islet_rise` chord and `folk_freed` chime (audio/sfx); the place menu's "Free"; the Runekeeper's ring 3 reaching every islet (its sixth Faster); art by `tools/folk_art.py`) | core/base, content/folk (new), content/props (`folk_cage`), gameplay/run (the cage's room), gameplay/progression, gameplay/feel, content/story | MP7 | — |
| MP9 | **Blueprints and the core set's lock:** `MetaDrops.blueprints` (the Old Broom 2, the Bound Three 1; the crypt's elites 0.05), the blueprint item dropped where a boss, mini boss or elite falls and its look (Feel, by the drawn thing's tier), `blueprint_kept` kept at once, the blueprint table on the Wright's islet and building; `blueprint` set on the 79 locked cards, 7 relics and 7 sigils (93 items, one line each: answer 39), so a new save's pools are the core set from the step blueprints can be found and built. **Done 2026-12-16** (`MetaDrops.blueprints` and `blueprint_chance`; `ItemKinds.BLUEPRINT` names no row: a blueprint is never held, it lies as Rewards' `BlueprintDrops` beside the piles, rolled by `Loot.blueprints` from `ContentPool.blueprints_unfound` (each id once a run), taken by walking over it at `PickupReach.WALK_OVER` (`blueprint_taken`), kept at once by Progression (`blueprint_kept`) and the save keeper, counted on the run-end line; Feel's `blueprints.gd` in the drawn thing's tier (`art/meta/blueprint_<tier>@2x.svg`); the table's rows made from the items' own rules by `BlueprintTable` (`content/meta/blueprint_table.tres`, a `PlaceRows`: a source of made rows that `PlaceRow.rows_at` asks), each a `BlueprintRow` priced by `MetaRules.blueprint_prices`, listed once found until built (`PlaceRow.shown`); Flow's `HubIslets` offering an up islet's place that has rows (as MP12 also built it for the codex), Feel's `place_looks.gd` drawing the table (`content/props/blueprint_table`); the hub's bag from the run's pool; the four deeds' items locked by deed: Big Bang `old_broom_downed`, `penta` `four_wizards_won`, `possess` `ten_reactions`, `portal` `every_build_won` (read as a run won with 2 or more players, each on a different starter build: the orchestrator's note of 2026-12-16), with the fact `distinct_builds` counted from the hub's `starter_picked`) | core/items (`item_kinds.gd`), gameplay/rewards (`loot.gd`), gameplay/progression, content/meta/drops (three numbers), content/props (`blueprint_table`), content/spells, content/relics, content/sigils (one line each), gameplay/feel, hud | MP8 | — |
| MP9b | **MP9's follow-ups** (the orchestrator's task of 2026-12-16): the hub's bag holds the unlocked cards, lent for trying builds (the owner, 2026-12-16: "the hub's bag holds only the cards this save has unlocked, so unlocking a card also lets you try it in the hub"); a card built at the blueprint table is in every hub bag at once; the place menu scrolls; `test_hub_dark` and `test_hub_sound` green again. **Done 2026-12-16** (Flow's `HubBag`: each wizard in the hub lent `Inventory.DEV_COPIES` of every card of the run's pool beside its build, as it is made there and each time it wears a build (`Inventory.lend_cards`); a lent copy is played and built with as any, but `Inventory.loadout` never carries it (off the bag first, then off a staff's slots), so the run from the circle, a parked seat and a recording carry only what each owns, and a lent copy dropped goes back to the hub, laid nowhere; never in a run; a card's blueprint built (`meta_built`, Progression's, at the place command's tick) lent to every wizard in the hub at once and kept (`HubBag.built`, state) for a wizard made there later; the cheat code still gives, and so carries, every card. The place menu's scrolling is #1374's (the shared list window and stepper, still open when this was done), so nothing here changes the menu. The two feel tests broke with MP8's sixth Faster on ring 3 (it crosses the island's six places in a fifth of a second): the rune chimes' wait is now a voice's length (`RuneChimes.WAIT_MOST` = `RING_SECONDS`, 1.2 s), so the sixth place is heard; the reveal's test reads ring 3's first step from the ring itself, not a number fitted to its old speed) | gameplay/flow (`hub_bag.gd`, `flow.gd`), gameplay/actor (`inventory.gd`: lent cards), gameplay/feel (`rune_chimes.gd`), tests | MP9 | — |
| MP10 | **The tome:** `WizardEffect` (most health, power, move speed, staff regen) applied as Player stands a seat's wizard and a staff's pool is made; the four stats' entries. **Done 2026-12-16** (`WizardEffect` and its `WizardSection` in core/base, shares by stat in basis points, nothing central edited; Player's `WizardBoosts` multiplies each stat where the body keeps it as the controller first drives its wizard, from `Sim.meta_ruling`, and in the hub raises it at once by a rank's own share on `meta_built`; a staff's pool through the Caster's `regen_scale`, so a staff built or taken later has it too; four entries, `content/meta/vitality`, `might`, `focus`, `stride`, 3 ranks at 15, 30 and 45; the tome's look on the Scribe's islet a plain `PlaceRows`, `content/meta/tome.tres`; the starter balance test measures every build once more with every tome rank) | gameplay/player, gameplay/actor (the stats and the pool), content/meta (four entries) | MP8 | MP11 |
| MP10b | **Bigger tome steps** (answer 48): each tome stat +10% a rank (`share_bp` 1000), the menu's words and the entries' tests. **Done 2026-12-16** | content/meta | MP10 | |
| MP11 | **The Armory's ranks:** `StarterBuild.rank_cards` in each build's folder, `StarterCardEffect`, the Armory's loadout taking them; the starter balance test with every rank card in. **Done 2026-12-16** (`StarterCardEffect` and its `StarterSection` in core/base, nothing central edited; `StarterBuild.rank_cards` and `rank_staff`, `loadout(registry, ranks)`; one entry, the Armory Kit `content/meta/armory_kit`, 2 ranks at 20 and 40; each build two rank cards (Brawler siphon, faster casting, answer 46; Marksman bounce, bigger; Stormcaller growth, bigger; Warden bounce, bigger: the first a turn of its play, the second its damage, measured; the menu at the stand of the seat's own pick, answer 47); Flow's Armory counts `ranks` from `Sim.meta_ruling` as a run or the hub begins and, hearing `meta_built` in the hub, raises it by the entry's own share and hands each wizard its build's new rank cards at once, so the circle run carries them; the Armory stands keep the `armory` place (`place_reach` 32), and at the stand of a seat's own pick A visits it (the HUD's hint, one condition); the balance test holds the dummy's damage at every count of rank cards, the rank cards in front of the build's rank staff, and plays the fights with none and with every one) | core/base/starter_build.gd, gameplay/flow (the Armory), content/meta, content/starter_builds, tests/content/test_starter_balance.gd | MP6 | MP10 |
| MP12 | **The codex, reactions and foes:** `CodexPage`, the HUD's codex keeper and toast (runs only), milestones' Runedust handed to the save keeper, the codex place's pages. **Done 2026-12-16** (`CodexPage`, a `PlaceRow` of the codex place, and its `CodexSource` classes `CodexReactions` and `CodexFoes` in core/base: a new kind of entry is a class, a new page a folder; seen ids `<kind>:<id>`, milestone ids `codex_<page>_<count>` and `codex_<page>_full`; the codex keeper made by the save keeper; a page read through the one place command, its reader opened on `place_act_done`; an islet up tells its folk's place, `HubIslets.spots`; where an entry was first met is not kept yet) | core/base, content/codex (new), hud (codex keeper, codex menu), hud/panels/save_keeper.gd | MP8 | MP13 |
| MP12b | **The codex's combos:** the combo match (a combo's cards as a contiguous run on a staff), the combos' cards loaded through `core/registry`, `combo_cast` from Spells at compile, the combos page. **Done 2026-12-17** (`ComboRecipe` and `ComboIndex` in core/base: a combo is the distinct card lists of its file's casts, its runs, made when each is a contiguous run on one of a caster's staffs, empty slots skipped; `Registry.combos()` reads every `combos/<id>.json` as one; `Spells.install_staff` tells `combo_cast(caster, combo)` for each combo the actor's staffs make with the staff just built, changing no state; `CodexCombos`, kind `combo`, in `content/codex/combos/`, its entries named with their cards and drawn as their icons, `CodexEntry.looks`; the codex keeper hears a seat's `combo_cast`. Where an entry was first met is still not kept: it needs a map in the save's `[meta]` (core/save) and the keeper hearing the room's biome, a step of its own) | core/registry, core/spells, content/codex, hud | MP12 | — |
| MP12c | **The reactions' icons** (the owner, 2026-12-16, the question selector, "New icons"): an icon a reaction (`content/spells/reactions/<id>@2x.svg`, drawn by `tools/icon_art.py`), named in the reaction table's `icons`, shown in the codex's Reactions tile (a reaction with none keeps the empty tile; a test names it). **Done 2026-12-16** | content/spells, core/base, tools | MP12 | |
| MP13 | **Pacts:** `PactBase` (a `PlaceRow`), the pact stone's toggles (Progression's state, `pacts_changed`), the circle's line, the run taking them with the hub's meta state, their effects and their `DustEffect`; the first three, with their two deeds as data. **Done 2026-12-16** (`PactBase`, a `PlaceRow` of the pact stone and `MetaContent`, in content/pacts: bought for its `cost` (kept built at rank 1, as a blueprint built) or unlocked by its `deed`, then turned on and off by the one place command; the pacts on are the hub's meta's `RunMeta.PACTS_ON`, which the save does not keep, so each landing starts with none; `ContentPool.pacts_on` (on and unlocked) and `MetaEffects.of` applying them after the entries; `DustEffect`, the `dust` section's writer; `WizardEffect` below 0, `WizardSection.LEAST_BP` and `WizardBoosts` lowering most health by `Health.rescale`; `pacts_changed` and the HUD's circle's line, `hud/panels/pact_line.gd`; the deeds `run_won` and `old_broom_flawless`) | core/base, content/pacts (new), gameplay/progression, gameplay/run, hud (the circle's line) | MP8 | MP12 |
| MP13b | **The owner's answers on pacts** (answers 49 to 51): the pacts on kept in the save (`SaveMeta.PACTS_ON`, `remove_id`; the save keeper hears `pact_turned`), each landing having them on and its wizards standing with them (Player and Flow give or take a pact's wizard shares at `pact_turned`, as a tome rank's); `bosses_unhurt` (`room_fight_begun`, a seat's wizard's `actor_hurt`) and the deed `old_broom_flawless` reworked to it; a pact bought turned on; a place row's own word for A (`RowView.act_word`, a pact's "Turn on" or "Turn off", the orchestrator, 2026-12-16). **Done 2026-12-16** | core/save, core/base, gameplay/progression, gameplay/player, gameplay/flow, hud (the save keeper), content/meta/deeds | MP13 | — |
| MP14 | **Perks:** `PerkBase` with its group, perks bought and set at the satchel (rows), the party's perk a group (Progression's state, `perks_changed`), the circle's line, the nine new rows and their readers; the first ten (Dowsing Rod with the Pathfinders) **MP14a done 2026-12-17** (the base, the satchel and the Pathfinders: `PerkBase`, `PerkRow` and `PerkSatchel` in core/base, the satchel a `PlaceRows` with its look and its price step, 10, 15, 20, 25 a group; a perk bought is set at once, one a group, the last change wins; `perks_changed` and the circle's second line; `ContentPool.perks_on` and the ruling's perks, before the pacts; Pocket Key (`start_keys`, Rewards), Cartographer (`special_reveal`) and Dowsing Rod (`hollow_reveal`), read by Flow through each room kind's `RoomKind.shown_by`). **MP14b done 2026-12-17** (Lucky Start and the Greed and Grit groups, the first ten complete: the six rows `merge_price_scale`, `sell_scale`, `revive_scale`, `biome_heals`, `start_barrier`, `first_treasure_bonus`, each read where its thing is: Rewards' merger and altars, Coop's revive hold, a potion by the party and Combat's barrier as each world of a run begins, a reward table's `first_bonus` for the first treasure clear's extra offers; Spare Rune is `start_reward_rerolls`; the perks set kept in the save, `SaveMeta.PERKS_ON` and `perk_turned`, answer 55; `test_flow_content_choice` green again: it counted the hub's lent cards, MP9b's, as owned) | core/base (`perk_base.gd`, `run_stats.gd`), content/perks (new), gameplay/progression, gameplay/rewards (altars, merger, keys, chests, the start room's potion), gameplay/coop (revive), gameplay/combat (the start barrier), hud (the Y map's reveal, the satchel) | MP8 | — |
| MP15 | **Deeds' first set and the bots:** the five deeds as data; the bots spend at the hub between runs in `tests/bots/playtest.gd` (a long bench of 30 runs from a new save printing Runedust taken, blueprints found, ranks bought and clear times, under the shared bench lock): the 30-run pace measured **Done 2026-12-17** (the five deeds were already data from MP9 and MP13, each named by its unlock and holding on run facts alone, now tested together, `tests/gameplay/progression/test_first_deeds.gd`; `playtest.gd --runs=N`, `--minutes`, `--farm`: a new save of its own, the bots spending between runs by `bench/bots/bot_spend.gd` and its data `bot_spend.tres` through the one place command, the `BENCH` lines by `tests/bots/meta_bench.gd`; the bots walk over piles and blueprints, `bot_shop.gd` Gather, which they had walked past; the pace measured is under "Balance: a first sketch", **Measured (MP15)**) | content/meta, content/spells and content/relics (deed rules), bench/bots, tests/bots | MP10 to MP14 | — |
| MP16 | **The owner's playtest:** a fresh save, five runs; the numbers tuned from it and MP15's bench | content/meta, content/perks, content/pacts, content/rewards (numbers) | MP15 | — |

**Left for MP14** (MP3b, the orchestrator's word of 2026-12-16; **done in MP14a**, 2026-12-17: Flow reads `map_reveal` and the room kinds shown from the meta's and the run's changes; `secret_sense` and `fountain_pool` are Rewards' `run_stats_told`, which has the meta's already): Flow and the party map read their run-stat rows (`map_reveal`, `secret_sense`, `fountain_pool`, and the Pathfinder rows) from `run_stats_ruled` alone; MP14 makes them also read the meta's, `StatsSection.changes_of(sim.meta_ruling)`, as a run of rooms begins (never the hub), as Rewards does. The meta never travels in `run_stats_ruled`.

## Tests (first version)

- **MP1:** a new save's meta empty; a pre-MP1 save reads with its flags and stats and an empty meta, no grant; unknown ids kept and ignored; changes add, never overwrite.
- **MP2:** every entry's `problems()` empty; the validator refuses a cost list of the wrong size, a need cycle, an unknown place or a named item that is not there.
- **MP3a/b:** the meta's bytes round-trip and refuse bad input; two machines with the same header play the same run; a guest's own save never changes the run; a purchase in the hub reaches a circle run started while recording.
- **MP4b:** a fully unlocked save leaves no card, relic, sigil, entry rank, perk, pact, folk or islet of the registry locked; the entry asks before overwriting a used slot; the game starts on the slot.
- **MP4:** with the core set alone, no locked id from any site over many seeds; with everything, every id can come.
- **MP5, MP5b:** no Runedust from a room, a win or a fight but the Hollow's shrine and a boss's or mini boss's pile; a pile taken is the save's at once, kept through a loss and a quit; the Hollow appears at least once a biome, off the way, a dead end; a pact raises the piles; a deed is told once; a dev run offers no Runedust and does no deeds; a replay writes nothing.
- **MP5b:** one seat's pick at the shrine leaves every other seat's untouched; the same Runedust for one and two players taking the same share.
- **MP9:** a boss drops 2 and a mini boss 1 different blueprints; an elite at its chance over many seeds; none left, none drop; never one twice a run; kept after a loss and a quit.
- **MP3a/b, MP4:** the ruling and the pool are derived (rebuilt after a restore, equal to the ones before); whole-number dust gives the same piles on every platform; the lint test fails a direct `get_all` of cards, relics or sigils outside the pool.
- **MP6 to MP14:** each place's purchase applies once, is refused when short, and survives a snapshot; each effect kind changes what it says and nothing else; an islet raised by a seat rises the same on two machines and survives a snapshot mid-rise; one perk a group at most; with every islet, every spawn is within 96 units of the circle and the ring reaches the farthest islet without changing any folk or place.

## Not in this plan

Achievements on Steam (M7); more biomes unlocked by deeds (the open world's own steps); session rules raised by meta (relic slots, bags: a later kind); cosmetic unlocks (hats, staff heads); a second currency; trading between saves; online guests progressing on their own saves (answer 9); a "prestige" or reset of the save.

## Open questions for the owner

None: every question was answered by the owner on 2026-12-15 ("The owner's answers", 7 to 38), and the plan approved the same day.
