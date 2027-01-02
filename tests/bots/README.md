# Bots

The bots that play headless runs for the smoke tests, the seed sweep and the playtest reports. The whole folder is described in [tests/README.md](../README.md) (`bots/`); this page is the bots' hub errand, their builds, their shopping and their mend staff.

## Files

- `bot.gd`: one bot, one seat (a `FrameSource`: it fills its seat's input frames as a gamepad would). A fighter plays by the enemies' own AI (`AIBrain`) with `bot_profile.tres`; an idler stands still and opens its builder.
- `bot_builds.gd`: the bots' starting builds (below); `grown_builds.gd`: what each has grown to by each boss of a run (four steps, one for each place's boss before the wizard's castle; its bosses are met with the fourth), for measuring a boss (`shot_boss_fight.gd --grown=N`) and for whether a run can be finished (`playtest.gd --grown`); `test_grown_builds.gd`.
- `bot_hub.gd`: a bot's errand in the hub before a run (below).
- `bot_shop.gd`: a bot's shopping out of a fight: take, buy, merge, sell (below).
- `bot_route.gd`: the walk over the wall grid between rooms (and in the hub).
- `staff_fuzzer.gd`: seeded random staffs (`build_random`, the spell fuzz test).
- `bot_spend.gd` and its strategy `bot_spend.tres` (bench/bots): how the long bench spends the save's Runedust at the hub between runs (below); `meta_bench.gd` (here): the long bench's tally and its `BENCH` lines.
- `novice.gd` with `novice_profile.tres`, `novice_builder.gd`, `reader_builder.gd`, `search_builder.gd`, `novice_shop.gd`, `novice_hub.gd`, `novice_spend.gd` and `novice_spend.tres` (bench/bots): the beginner (below). `first_playthrough.gd` plays one save with it, `play_record.gd` writes down what each run was like, `bench_save.gd` is the save of a bench of many runs (the long bench's too).
- `playtest.gd`: a whole crypt world played by 1-4 fighters, with a report; won once every biome's boss is down (open-world OW11b). `--direct` plays the direct way: the bots' goals are the bosses still standing alone (`bot.direct`), the fights on the way fought as walked into; without it they clear every fight they can reach. `--biomes=N` holds N of the run's listed biomes (`WorldRules.biomes_held`). A join between biomes still sealed or hidden is no way for a bot (`WorldJoins.passable`). `--pocket` (open-world OW13) has P1 use a rift shard in the first calm, cleared room past the start: the bots take an open pocket world's portals as ways (its entrance from its host room, each way out back to it), clear it and come out, and its opening and close are logged with the game time; a pocket not open is neither a goal nor a fight left. `--run=<id>` plays that run definition (`--run=chambers`: to the last boss's portal home, with each level's seconds and how many were fights). A bot out of a fight that stands still is told as `stuck`, and again each minute it stays (`still stuck`), and `STANDSTILL` tells, each minute no bot got anywhere, where each is and what it wants (`standstill.gd`), so a run standing still does not read as one that hung. Each boss's fight is told in numbers (`boss_tally.gd`: its health, the damage a second) beside what each wizard was given before it.
- `run_finds.gd`: what one run's party found, by the place of the run and by source (staffs, the cards on them, single cards, coins, bought cards): `playtest.gd --measure` prints it as `PLAYTEST finds:` after each cleared room.
- `run_measures.gd` and `run_measures_report.gd`: one run's measures (`playtest.gd --measure`) and the table of many (below).
- The wizard's fight (docs/milestones/wizard-boss.md), from his trial run: `wizard_perfect.gd` searches for a walk through a phase in which nobody is hit (it plays ahead, plans with `tests/support/way_planner.gd`, goes back to a snapshot) and plays it again; `wizard_bots.gd` plays all of it with fighters; `wizard_fight.gd` prints attacks, casts and hits with their time; `wizard_patterns.gd` tries one pattern alone. `--film=every,from,to --into=<folder>` saves pictures of the fight (with `--rendering-method gl_compatibility`, much the fastest here). With `--king`, `wizard_perfect.gd` and `wizard_fight.gd` play the Favourite in his own trial instead (`--phase=1` the copying, `2` undone; the walkers of `wizard_perfect.gd` cast nothing, so there it has a spell to copy only with `--casts`). `broom_perfect.gd` is the same search in the Old Broom's hall (`--phase=0` to `2`).
- `far_fights.gd`: every boss against players who keep far away with a strong staff (below), with `far_bot.gd` (the player), `strong_builds.gd` (what it holds), `far_tally.gd` (the counts and the tables) and `tests/support/threat_reader.gd` (what threatens it, a `pattern_reader.gd` that keeps far); `test_far_fights.gd`.
- `build_table.gd`, `build_fights.gd`: the starter builds and builds of a run in the same fights (below).
- `hit_sizes.gd`: how hard one hit of every boss's attack is, next to the elites and the common foes of the same place (below).
- `build_odds.gd`: how easy it is to steer a chamber run into a build (below), with `build_targets.gd` (the builds), `build_player.gd` (how a player chooses), `build_run.gd` (one run), `build_maps.gd` (its map, and what its foes leave), `build_world.gd` (the game's Rewards area round it), `build_variants.gd` and `build_door_lean.gd` (the what-ifs), `build_bench.gd` (many runs) and `build_tally.gd` (the figures); test `test_build_odds.gd`.
- `cleared_air_film.gd`: a room won, or a boss fallen, with the air full of what the foes shot (`ClearedAir`, gameplay/flow/README.md), for films; its head says the arguments.
- Tests: `test_novice.gd` (the beginner's choices, its builder, its hands and its spending), `test_run_measures.gd` (the measures and their table on a made-up run), `test_bot.gd` (its seat, its brain, a teammate downed rooms away, a boss's invitation taken), `test_bot_chambers.gd` (a party votes and plays a chamber run to the portal home), `test_bot_chamber_run.gd` (heavy tier: the whole two-level run of content/runs/chambers.tres, with the cage, the unlock and the summary; the wizards' health held, the foes weakened), `test_bot_builds.gd`, `test_bot_spend.gd` (the long bench's spending, its count of everything Runedust buys, a farmer's pick), `test_bot_hub.gd`, `test_bot_shop.gd` (the shopping's decisions), `test_bot_shop_run.gd` (the shopping played in a game: a buy, a merge, a take, never racing a nearer wizard, a sale, the same run twice), `test_bot_travel.gd` (every kind of walkway, shut doors, a shut door left to help a teammate in a fight, a wall's corner passed on a slant), `test_bot_sleeper.gd`, `test_standstill.gd` (when a standstill is told), `test_wounds.gd`, `test_room_toll.gd` and `test_boss_tally.gd` (what the wizards lose, by who took it, a room and a boss's phase), `test_bot_reward.gd` (a bot beats a chest room's foe and takes its chest, as a player would: the walk and the pick end to end, since no fight room offers one now), `test_room_balance.gd`, `test_spell_fuzz.gd`.

## Rules

- A bot plays through its seat's input frames only. It reads no spell field and changes no simulation state of its own.
- No game rule is the bots' own: everything they do is a player's way.
- A bot never uses the d-pad (quick-use items), the map's teleport or a chest's reroll. At a shop it rerolls an altar (its reward reroll, `altar_reroll_requested`) at most once an altar a visit, only when nothing there fits its build (the owner, on #1143).
- **A boss asleep** (`BossEntrance`): once in its room a fighter walks up to it, to `SLEEPER_SHARE` of the way that wakes it, as a player does (`_to_sleeper`; `test_bot_sleeper.gd`). `tests/screenshots/shot_boss_fight.gd` plays one boss's whole fight with 1 to 4 bots and says what happened when.
- **A boss's intro:** where intros are on (a run with no automation, as the menu's Benchmark), a bot reads each page `INTRO_PAGE_TICKS` ticks and asks for the next with the intro's own command (`boss_intro_next_requested`, the page named), only for a seat its machine speaks for (`Frames.screen_seats`: no device plays here), so in a person's run the person reads it.
- A bot never holds a dev staff or the Wild star; only the normal premade staffs.
- **Never through a teammate:** a shot that hurts is held while a standing teammate's body stands within `MATE_CLEAR` of its line of fire, nearer than its target (`mate_in_line`, `mate_blocking`); a cast that moves it still goes. Standing to cast with its shot held, it steps square to the line, away from that teammate (`step_aside`; straight on the line, by which of the two stands first along it; never while it revives), as a person does: before 2026-12-15 four bots bunched round a last foe each held fire for another and stood there for the whole run.
- Play's bag is a test-settable member of Flow, not a run rule: a recording made by a runner that stocked it plays back only with the same bag.
- **The pinned seed:** the 4-bot smoke test must win `REPLAY_SEED` (tests/smoke/four_bot_runner.gd). A change to the bots' builds that loses it moves the pin to a seed they win and says why.

## The hub

The bots' runs start in the hub, where each bot sets up its build as a player would. The hub shows no premade staff (hub awakening HA-C), so a bot whose build names one asks for it with the cheat code, until the Armory (run loop RL8) gives builds.

- **The runners start the hub:** the smoke runner, the sweep and the playtest record `hub_requested` (`Frames.record`), not `play_requested`. The replay seed deals the hub's seed then the run's (`ReplayTape.next_run_seed`); the run seed a runner prints is the run's.
- **The errand** (`bot_hub.gd`, `bot.plan_hub(team, starter, pick)`): pick the starter build `pick` at the Armory (run loop RL9b: walk to its stand, as `armory_shown` shows it, and press A there once `armory_near_changed` says it is that build's: the command `starter_pick_requested`, until `starter_picked` tells it back; none named, the run takes the default); draw a build from the hub's dice; with a premade staff in it (`premade`), send the cheat code (`all_cards_requested`), put that staff from its staff bag on its free hand (`staff_hand_requested`), one request every `RETRY` ticks (`HubScript.Ask`, sent by `bot.gd`); set the build (`send_build`), walk to its own corner of the teleporter stone (`spot_on`); the starter (P1) presses A (`take`, the pickup key: the lit stone starts on it, never on `accept`) once the stone is lit. The walk is `bot_route.gd`'s field. The brain plays nothing in the hub.
- **The run takes the whole player along:** the runners check each bot carried its build in.
- **Once:** after the party departs the errand is done; a later hub is a room with no fight.

## Shopping

Run loop RL9b (the owner's answer O: bots keep up with the players' builds). Out of a fight a fighter shops (`bot_shop.gd`, `bot.shop`), each decision a pure function of what its seat sees (the static `pick_*`), one errand at a time, in this order:

- **Heal** (`wants_pool`): hurt below `HEAL_BELOW` in a room whose pool has healing left (a fountain's, the rest room's campfire, as `fountain_changed` shows them), it stands in the pool until it is whole or the pool is dry. No detour: both rooms lie on a biome's way. Before 2026-12-23 the bots walked past every pool.

- **Gather** (`pick_pickup`; meta progression MP15): a pile of Runedust or a blueprint lying in its room (as `dust_pile_changed` and `blueprint_changed` show them), the nearest first: it walks over it, as a player does (the first wizard whose feet reach one takes it for the party, so there is no race). Before MP15 the bots walked past the Old Broom's pile and blueprints.

- **Take** (`pick_drop`): a card lying in its room whose fit for its build (`fits_of`: `LootLean.weigh`'s fit over its own cards, no depth floor) is above `TAKE_FIT`, or any card while its bag has room to spare. Never a race: while another wizard stands nearer the drop it leaves it, and takes it only if it still lies there after `BOT_TAKE_WAIT` (5 s) of its waiting.
- **Buy** (`pick_buy`): in a shop, the altar item of best fit per coin it can pay for keeping `BOT_RESERVE` (a merge's price), one buy a visit at each altar; a relic is worth `RELIC_FIT`, a staff, a sigil, a potion or a reroll nothing; no card with its card bag full.
- **Reroll** (`pick_reroll`; the owner, on #1143): in a shop, an altar none of whose wares it would buy (fit above 0, payable keeping its reserve), with a reward reroll to spend (an altar's reroll costs one, no coins), at most once an altar a visit; restocked, the altar is weighed for a buy again.
- **Merge** (`pick_merge`): at a Spellmerger's stone, every pair it can pay for (`merger_near_changed`), a card on its staffs first.
- **Sell** (`pick_sale`): at an altar, while its card bag is full, a card of fit 0 with its own copy counted out.
- **Ties** go to the lowest number or id; no dice. Every action is its seat's command, as the HUD sends it (`item_take_requested`, `shelf_buy_requested`, `card_merge_requested`, `card_sell_requested`), which the frames service puts in its seat's frame. A thing pressed `TRIES` times, or walked to for `GIVE_UP` seconds, is given up.
- **Visiting** (`wants_visit`, `bot.gd`'s travel): while no fight is under way, a shop it has not visited (with `SHOP_COINS`) and a Spellmerger where it could merge something (`merge_key`) come before the fights still to come; with none it can reach, the fights. A room is done once it stood there `SETTLE` ticks with nothing to do; a Spellmerger is wanted again once what it could merge changed.
- **Its memory** (the drops waited on, the altars bought at, the rooms visited, what it gave up) is the bot's, not the simulation's, forgotten with a new wizard.
- The playtest says what it did and how each build grew (`PLAYTEST builds at the boss` and `at the end`: takes, buys, merges, sales, gathers; card levels above the first, relics, coins). `--pick=a,b,...` names each bot's Armory build.

## The long bench

Meta progression MP15 (docs/milestones/meta-progression.md, "Balance: a first sketch"): `playtest.gd --runs=N` plays N runs one after another from a new save, so the pace of the meta progression can be measured against the plan's.

- **A new save of its own:** the slot `user://bench_meta_slot_1.cfg`, made anew at the start and deleted at the end, chosen for the save keeper and Run as the save picker chooses one; never a player's save. The game goes back to the hub after each run as it does for players (a run out of `--limit` time, or a world won with no last gate walked into, is left as a quit is: the hub asked again after `RETURN_LIMIT`).
- **Builds:** the Armory's (no drawn build, no play bag, never the cheat code, which would make every run a dev run that pays nothing): what a player can take, with the Armory's rank cards once bought.
- **Spending** (`bot_spend.gd`): in each hub, before the errands, P1 sends the place command (`place_act_requested`, as the place menu sends it; any seat may buy, answer 10) for what the strategy picks with the hub's meta now (`hub_meta_told`), one act at a time, until it picks nothing: an islet ready is raised; then the first place of `order` (`bot_spend.tres`: the blueprint table, the tome, the Armory, the Runekeeper, the perk satchel) with a row it can pay for gets the purchase, its cheapest row; `keep` Runedust is never spent. A place not in `order` is never bought at (the pact stone: a pact bought is on at once and makes every run harder), and an unlocked perk or pact is never toggled. The strategy is data: another is another `.tres`. It reads rows through `PlaceRow` and `RowView` only, so a new row or place is bought by naming its place.
- **`--farm`:** each bot asks a Rune Hollow shrine's pile of Runedust first (`bot.dust_first`, `choice_order`), a farming party (answer 32); without it a bot takes an offer's first choice, wherever the shrine rolled the pile (answer 43).
- **The lines** (`meta_bench.gd`): `BENCH run <n>`: its outcome and game seconds, the fights cleared, when its bosses fell, the Runedust taken, the blueprints found, the folk rescued, the deeds done (the run's line, `meta_told`) and what the hub bought before it (by place, and its Runedust). At the end `BENCH owned`: by place, what is bought of all it offers (counted by buying everything in a copy of the meta with every blueprint found, through the rows' own interface), the blueprints found and built, the islets, the deeds, and the Runedust taken, spent and left with what buys the rest; `BENCH pace`: the mean a run of Runedust and blueprints, and at that mean the runs a new save takes to find every blueprint, to take the Runedust for everything it buys, and the larger of the two.
- **Time:** a run takes minutes of wall time. `--minutes=M` (25 unless told) starts no run after M minutes; the `BENCH stopped` line says how many were played, and the pace is extrapolated from them. Run it under the shared bench lock, as every benchmark:

```sh
flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 1700 godot --headless --fixed-fps 60 --path . --script res://tests/bots/playtest.gd -- --players=2 --seed=11 --runs=30
```

## The beginner

An ordinary person in their first hours, alone, from a new save (docs/milestones/first-playthrough.md): `bench/bots/novice.gd`, a `bot.gd` with worse hands and a head of its own. The good bot says whether the game can be played; this one says what it gives somebody new. It has no rule of its own: the seat's frames and the HUD's commands, as every bot.

- **Its hands** (`novice_profile.tres` and `send`): the good bot's brain sees later (`reaction`), dodges about half of what it could, and rests after casts; then what it wants reaches the stick `LAG` ticks late, its aim wanders by up to `TREMOR`, and now and then it stands still and only casts. Only in a fight, and never late off a hole's edge, which a person sees all along.
- **Its staffs** (`novice_builder.gd`): a found card goes into any place where the builder's own view finds nothing wrong: no card greyed out, a round paid from the pool, the damage shown not clearly lower. A dash or a shield is no attack and stays off the staff that attacks. A clearly better staff by its numbers takes the attack's cards. Each change takes it four seconds. With `--player=reader` it picks by `reader_builder.gd`: the card that raises its staff's shown damage, else the rarer, laid as the beginner lays it. With `--player=planner` the same hands have `search_builder.gd` for a head: it takes the card and lays the row that show the most damage a second, to tell what the finds are worth from what a beginner makes of them.
- **Its way:** the door whose sign it went through least, a fountain when hurt (else a shop), a Sendoff with a staff to spare. It breaks the cage of a folk it finds (`CAGE_REACH`). It reads two seconds at a chest and takes the rarer thing, and drinks when hurt. In a shop (`novice_shop.gd`) the potion that mends most comes first when hurt, and it saves no coins for later; else it buys as the good bot does, cards and relics and never a staff or a sigil.
- **The hub** (`novice_hub.gd`, `novice_spend.gd`): ready islets, then whatever is cheapest of all it can pay for, until nothing is; Heartwood on its best staff the same way; that staff taken along.
- **Where it is dumber than a person:** it learns nothing from one run to the next (a person knows a boss the third time), sees no pattern in a boss's attacks, and reads no card's text, so a card that is good only with another is luck to it. **Where it is better:** it always knows where every foe is, never panics, never forgets a card in its bag, and never stops to look around.
- **Two halves:** `steady()` gives it the good bot's hands, `builds = false` leaves what it finds in the bag, to tell which of the two a result is from.

**The bench** plays one save, each run's record a line of JSON; `tools/first_playthrough.py` plays many saves side by side in arms (a starter build, never spending, one place alone, a kept staff, or a `--trial`: a proposal tried on the loaded content of the bench's own process, never the game's) and goes on where it was stopped, and `tools/first_playthrough_tables.py` makes the tables. Run `n` of save `s` has the same seed in every arm, so arms are compared save by save. Under the bench lock:

```sh
flock -w 1200 /tmp/spellmerge-bench.lock tools/first_playthrough.py play --out ~/first --saves 1-8 --runs 6 novice never
tools/first_playthrough_tables.py ~/first
```

**Before and after a change to the game** (new enemies, a rule, a room): one command plays the beginner's first run on saves 1 to N and prints the rooms cleared with their spread, and where it kept the runs. Play it on the game before, then on the game after with `--against` that folder, and it prints the difference save by save too. 32 saves take about ten minutes on four cores; a difference whose range holds 0 is none that can be told. A new folder each time: one that already has runs is gone on with, not played again.

```sh
flock -w 1200 /tmp/spellmerge-bench.lock tools/first_playthrough.py first 32 --out ~/before
flock -w 1200 /tmp/spellmerge-bench.lock tools/first_playthrough.py first 32 --out ~/after --against ~/before
```

## The measures of a run

Chamber runs CH0 and CH5 ([docs/milestones/chamber-runs.md](../../docs/milestones/chamber-runs.md), "What the trial decides"): `playtest.gd --run=<id> --measure` plays one run of that definition (content/runs) to its own end and measures it: the first new card or staff, build changes, the share of time in a fight, fights a level, the way to each boss, downs and losses by depth, and at the last boss the cards a wizard got, the coins it had left, its health and the boss's.

- **The mini boss of a level** (docs/milestones/chamber-runs.md, "The mini boss halfway"): how long its fight took, its health and the downs in it, in the table where some run met one.
- **The same for every kind of run:** `run_measures.gd` hears events and reads the map only as every `BiomeMap` has it (kind, `biome_of`, depth, foes); the outcome is the run's tally's. What each measure counts is written at its top. A line `PLAYTEST measures differ from the run's tally` is a fault in one of the two.
- **Game time only,** so runs may be played side by side: a busy machine measures the same.
- **Two sets:** the bots as they are say how hard a run is; with `--sturdy` (healed every half second) they reach the end, which says how long it is. With `--sturdy=1000 --sturdy-until=castle` they are healed only up to a place (its biome's id) and have their own health from there: how hard a late place is, which the bots as they are seldom reach.
- **One place alone:** `--run=chambers --place=4 --grown` plays only the fourth place, as hard as it is in the whole run, with the builds grown for it: the bots as they are seldom live to see it. Its first two rows lack the foes with a `min_depth`, and its elites' staffs are rolled as at the run's start.
- **What a room cost:** `PLAYTEST ... toll of room` at the end of every run (`room_toll.gd`): the health each wizard really lost in it (`wounds.gd`: read from its Health, burns too, whose ticks Combat tells nobody of), who went down, and the foes that took the most. A wizard's own spells, a teammate's, a prop's and nobody's (a pit) are told apart.
- **What a boss cost, by phase:** `PLAYTEST ... boss phase N` after each boss's fight (`boss_tally.gd`): its seconds, the health the wizards lost to the boss and to the rest (its helpers, its room), and each a minute, all wizards together. The Shears' two halves are one boss; of the hall's pair the Crutch is the boss and the Cane the rest. The wizard himself is not told apart (he has no boss's stagger): his blows count as the rest's; his own bench is `wizard_fight.gd`.
- **Teammates' spells out of the way:** with `--braided` each wizard wears a Kindred Braid from the start, so their spells pass through each other and what a run costs is the foes' doing. A mender's heals pass through too, so a braided group mends nobody. Without it four bots in a narrow room mostly fell to each other.
- Each run saves its record in `user://run_measures`; clear that folder before a new set. The report prints the table from it. Four runs at a time:

```sh
printf '%s\n' {1,2}" "{11..15} | flock -w 1200 /tmp/spellmerge-bench.lock xargs -P 4 -L 1 sh -c 'timeout -k 10 3300 godot --headless --fixed-fps 60 --path . --script res://tests/bots/playtest.gd -- --run=crypt --measure --players=$0 --seed=$1 --limit=3600'
godot --headless --path . --script res://tests/bots/run_measures_report.gd
```

## A boss from far away

The owner, 2026-12-29: some late bosses were far too easy for a player who keeps away and shoots. `far_fights.gd` measures how much of a fight asks nothing of one. It changes no boss and nothing of the simulation.

- **The player** (`far_bot.gd`) keeps about 235 px from the boss, beside it rather than under it so that it stays in the picture, strafes one way then the other, keeps 120 px from the other players, walks out of what it sees (`threat_reader.gd`) and never stops shooting. It dashes only from something about to strike, and only to a place nothing threatens (a fighter's own dash looked nowhere, and took most of its hits); `--no-dash` holds the dash back, for a boss that seems hard because of the bot's feet. It cannot fall: what it loses is counted and given back.
- **The boss** stands in its own room with the health, aim and adds of its row in a chamber run, for the number of players, and hits as hard as the foes of its place do (`RunScaling.per_place`).
- **The builds** (`strong_builds.gd`): two ranged ones, as they are at each of the five places.
- **Quiet** is time in which nothing the boss does would hurt the player where it stands within the next second: no shot on its way that would pass within two body widths before its life ends, and no mark, blow, beam, wave or lane as near. A shot that passes farther off is quiet. What adds and the room send counts as a threat, but as no attack of the boss.
- **By phase:** the quiet share and its longest stretch, the gap from the end of one attack to the next wind-up, the wind-ups' lengths, attacks a minute and the share of them that reached the player, health lost a minute and over a whole fight (in full bars of 100, a player), and where the player's shots ended: in the boss (`hit`), in a boss that takes nothing (`shut`), in a front (`front`: a parasol), in others, in a wall, or nowhere. They are events: a shot that pierces (`lance` from the fourth place on) is told at every body it strikes and again at its end.
- **What struck:** a third table names each attack that hit a player, with the hit's kind and card, how often, and what a hit took. A shot is told by the attack it left in; a hit of no shot by its caster's attack under way, or its last, so one that lingers may be told under the next attack.
- **Its limits:** the bot sees a threat at once and never tires, so health lost is less than a person's; compare bosses with each other (the wizard is the yardstick for very hard). A line `not read: ...` names a hit nobody saw coming: `threat_reader.gd` lacks that attack's kind; a hit from something unread while something else was near is not told, so a fight without such a line does not prove that everything is read. Reactions of the elements and falls into a pit are told so too. A phase longer than `--phase` seconds is ended, so a fight's length is only the player's own doing where the table says no phase was pushed on.
- **It says nothing of a player who stands close:** a ring whose shots all start in the boss's body asks little from afar and may strike somebody beside it with many shots at once.
- **Kept fights are lost to a test run beside them:** `tests/support/run.gd` clears `user://` after each file, so give the fights (or the tests) a data folder of their own, `XDG_DATA_HOME=<an absolute folder>`.
- One boss (8 fights) takes a few minutes in four parts at a time; the table is made of what was kept:

```sh
seq 4 | flock -w 1200 /tmp/spellmerge-bench.lock xargs -P 4 -I{} timeout -k 10 1700 godot --headless --fixed-fps 60 --path . --script res://tests/bots/far_fights.gd -- --boss=castaway --part={}/4
godot --headless --path . --script res://tests/bots/far_fights.gd -- --boss=castaway --table
```

### The figures to compare with

Played 2026-12-29 with #1912 as it was at 1ed0037d and #1914 at aa97e443 joined, both builds; "bars" are full bars of 100 health each player lost in a whole fight, with the standard error of the mean. **Four players' figures from before that day do not compare with these** (they stood in a heap then, and one blow struck all four); one player's do.

| Boss | Players | Fights | Quiet | Longest quiet | Pause | Fight | Bars lost each |
|---|---|---|---|---|---|---|---|
| bound_three | 1 | 16 | 81 % | 9.1 s | 1.2 s | 23 s | 0.0 |
| bound_three | 4 | 16 | 92 % | 17.8 s | 1.2 s | 25 s | 0.0 |
| old_broom | 1 | 8 | 56 % | 10.0 s | 1.1 s | 113 s | 0.6 ± 0.2 |
| old_broom | 4 | 8 | 66 % | 17.1 s | 1.0 s | 125 s | 0.2 ± 0.03 |
| castaway | 1 | 8 | 31 % | 6.6 s | 0.35 s | 108 s | 0.9 ± 0.2 |
| castaway | 4 | 8 | 30 % | 5.1 s | 0.38 s | 96 s | 1.4 ± 0.2 |
| shears | 1 | 16 | 34 % | 4.2 s | 0.18 s | 64 s | 2.1 ± 0.3 |
| shears | 4 | 16 | 47 % | 7.3 s | 0.17 s | 55 s | 0.9 ± 0.1 |
| crutch | 1 | 16 | 37 % | 4.6 s | 0.18 s | 76 s | 2.0 ± 0.4 |
| crutch | 4 | 16 | 45 % | 20.3 s | 0.22 s | 77 s | 0.6 ± 0.1 |

The Bound Three had 200 health for one player then, 140 since (the same for four), and the Shears' branch was not in main yet: play a boss again where its data has changed.

## How hard a hit is

The owner, 2026-12-29: bosses should hit harder. `hit_sizes.gd` reads from the content, with no fight played, what share of a wizard's health (100, with nothing bought or drunk) one hit of each attack takes, by kind (small shot, big shot, beam, melee, burst, touch), and beside it the staffs that elites of the same place are rolled and the common foes' own.

- A hit is the spell's damage times its caster's `ActorStats.power` in that phase; the room's depth changes a foe's health and aim, never what it deals (gameplay/difficulty).
- It is one hit. A fan whose shots strike together, a beam stood in, a burn and a slam into a wall take more.
- A boss's partner is counted with it; its adds are not, nor the bodies it bursts into.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/bots/hit_sizes.gd -- --boss=castaway,shears
```

## Builds against each other

The owner, 2026-12-30: "Melee is too weak. A 'on hit, bolt, nova, bolt' is just way stronger". `build_fights.gd` plays the starter builds and builds of a run (`build_table.gd`: as many cards and the same staff's numbers at each of three stages) against one strong foe, a crowd and the first boss, and `--table` prints time to clear, damage a second, health lost, share of the time near a foe and with no mana. Not run in the build; under the shared bench lock.

- `--pilot=fighter` is the bot in the midst of the foes with every build; `--pilot=player` is slower to react and keeps a build that shoots far away. Read a melee build by both: no bot misjudges its reach, hesitates to go in or loses sight of itself in a crowd, so melee is harder for a person than the table says.
- A wizard cannot fall there: read the health lost beside the time.
- `katana_burst` (the owner's combo with a Katana in the first Bolt's place) loses most of its health to its own Nova: the ring of bolts starts at the body struck, in reach, and hits its caster too. Bolt's opens far away.
- Fights are kept in `user://build_fights` and not played again: clear it after a card is changed.

```sh
flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_fights.gd -- --pilot=player --builds=katana,bolt_burst --seeds=1-4
godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_fights.gd -- --table
```

## Steering a run into a build

The owner, 2026-12-30: "I think we need a way to 'measure' how easy/difficult it is to get a good run going." `build_odds.gd` plays only the choices of chamber runs (doors, chests, shops, rerolls, merges), no fights, for a player who wants one of nine builds: once steering by the doors, once through any door. It prints how many runs get their build and by when, how many chests hold something for it, how often a given card is offered, and where the build's cards came from. The figures, what it takes for granted and the what-ifs: [docs/milestones/build-steering.md](../../docs/milestones/build-steering.md).

- **The game's own rolls:** the map is `ChamberGenerator`'s, the chests, shops, rerolls and merges the real Rewards area's, asked by a player's commands. No odds are copied.
- **A build** (`build_targets.gd`) is a core (one card of each group), supports and keys to merge up. **On its way** holds the core, **good** three supports too, **great** two keys at level 2 as well. The test compiles each.
- **The player** (`build_player.gd`) sees what a player sees: the next doors' signs, its chest, the shop, its bag.
- **A what-if** (`build_variants.gd`) changes the run in memory only; add one there and in its `TITLES`.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_odds.gd -- --runs=40                          # the game as it is, about 5 minutes
godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_odds.gd -- --runs=40 --short --variants=today,lean,doors+modifiers
```

`--runs=N` seeds, `--seed=N` the first, `--players=N`, `--builds=a,b`, `--pool=new` (a new save's content), `--coins=N` (the percent of the coins picked up). The same arguments give the same figures.

## Starting builds

- **The table** (`bot_builds.gd`) is the bots' own, never player content: a build is its premade staff (`premade`) and the cards of each hand's staff (RB, RT, then LB). `FIGHTERS` put a strong attack on RT and a dash on RB. `MENDER` heals on RB, dashes on RT and holds the Firebolt on LB. `FIGHTER_STAFFS` gives each seat a different premade staff (P4 none).
- **Picking the staff:** the brain plays every hand by what each staff casts next (`CastSense`), never by its button.
- **The draw:** `Sim.chance_int`, purpose `bot_build`, the seat the key, counter 0, from the hub's dice. In a team of two or more fighting bots, P2 (`MEND_SEAT`) carries `MENDER`.
- **Building:** `bot.draw(team)` picks the build, `send_build()` sends each hand's staff as one `staff_cards_requested`; `build_drawn(team)` is both. A fight that starts without the hub, whose errand hands out the build's ready-made staff, puts the whole build on its hands with `grown_builds.gd`'s `grow(wizard, bot.build, 0)` instead (`shot_boss_fight.gd`, `mini_boss_fights.gd`, `elite_fights.gd`): with `build_drawn` alone P2 mends there and has no attack. A run whose bots build with `send_build` starts with `bot_builds.bag()` as Play's bag (`stock` returns the old bag to put back). `holds_build(wizard)` checks it.
- **Valid:** `test_bot_builds.gd` compiles every build on the staffs it goes on (no card wasted, one cast a staff, the attack hurts, the dash moves, the mend heals and hurts nobody) and holds every premade staff of a build to a starter's mana and a cooldown.

## The mend staff

- A mend heals whatever it hits, friend or foe (content/spells/elements/mend); the bot aims a plain bolt at a teammate.
- Cast through the AI's `heal ally` behaviour (gameplay/ai/behaviours/heal_ally.gd): the most hurt teammate under `TeamBoard.HURT`, in reach along a clear line, read from a team board of the bot's own (`_report_mates`), never the AI area's.
- **Never a foe:** the heal is held (`held_heal`) while a foe (a prop counts) stands within `FOE_CLEAR` of the line of fire to the heal's reach, or within `FOE_CLOSE` of the bot. The playtest counts what heals gave (`PLAYTEST heals: ...`).

## Validate

```sh
godot --headless --path . --script res://tests/support/run.gd -- res://tests/bots/test_bot_builds.gd res://tests/bots/test_bot_hub.gd res://tests/bots/test_bot.gd
godot --headless --fixed-fps 60 --path . --script res://tests/smoke/four_bot_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/smoke/four_bot_sweep.gd -- --seeds=1-60
godot --headless --fixed-fps 60 --path . --script res://tests/bots/playtest.gd -- --players=2 --seed=11
```

History and reasons: [docs/history/tests-bots-README.md](../../docs/history/tests-bots-README.md).
