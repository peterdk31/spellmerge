# Bots

The bots that play headless runs for the smoke tests, the seed sweep and the playtest reports. The whole folder is described in [tests/README.md](../README.md) (`bots/`); this page is the bots' hub errand, their builds, their shopping and their mend staff.

## Files

- `bot.gd`: one bot, one seat (a `FrameSource`: it fills its seat's input frames as a gamepad would). A fighter plays by the enemies' own AI (`AIBrain`) with `bot_profile.tres`; an idler stands still and opens its builder.
- `bot_builds.gd`: the bots' starting builds (below).
- `bot_hub.gd`: a bot's errand in the hub before a run (below).
- `bot_shop.gd`: a bot's shopping out of a fight: take, buy, merge, sell (below).
- `bot_route.gd`: the walk over the wall grid between rooms (and in the hub).
- `staff_fuzzer.gd`: seeded random staffs (`build_random`, the spell fuzz test).
- `playtest.gd`: a whole crypt world played by 1-4 fighters, with a report; won once every biome's boss is down (open-world OW11b). `--direct` plays the direct way: the bots' goals are the bosses still standing alone (`bot.direct`), the fights on the way fought as walked into; without it they clear every fight they can reach. A join between biomes still sealed or hidden is no way for a bot (`WorldJoins.passable`). `--pocket` (open-world OW13) has P1 use a rift shard in the first calm, cleared room past the start: the bots take an open pocket world's portals as ways (its entrance from its host room, each way out back to it), clear it and come out, and its opening and close are logged with the game time; a pocket not open is neither a goal nor a fight left.
- Tests: `test_bot.gd`, `test_bot_builds.gd`, `test_bot_hub.gd`, `test_bot_shop.gd` (the shopping's decisions), `test_bot_shop_run.gd` (the shopping played in a game: a buy, a merge, a take, never racing a nearer wizard, a sale, the same run twice), `test_bot_travel.gd`, `test_bot_reward.gd` (a bot beats a chest room's foe and takes its chest, as a player would: the walk and the pick end to end, since no fight room offers one now), `test_room_balance.gd`, `test_spell_fuzz.gd`.

## Rules

- A bot plays through its seat's input frames only. It reads no spell field and changes no simulation state of its own.
- No game rule is the bots' own: everything they do is a player's way.
- A bot never uses the d-pad (quick-use items), the map's teleport or a chest's reroll. At a shop it rerolls an altar (its reward reroll, `altar_reroll_requested`) at most once an altar a visit, only when nothing there fits its build (the owner, on #1143).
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

- **Take** (`pick_drop`): a card lying in its room whose fit for its build (`fits_of`: `LootLean.weigh`'s fit over its own cards, no depth floor) is above `TAKE_FIT`, or any card while its bag has room to spare. Never a race: while another wizard stands nearer the drop it leaves it, and takes it only if it still lies there after `BOT_TAKE_WAIT` (5 s) of its waiting.
- **Buy** (`pick_buy`): in a shop, the altar item of best fit per coin it can pay for keeping `BOT_RESERVE` (a merge's price), one buy a visit at each altar; a relic is worth `RELIC_FIT`, a staff, a sigil, a potion or a reroll nothing; no card with its card bag full.
- **Reroll** (`pick_reroll`; the owner, on #1143): in a shop, an altar none of whose wares it would buy (fit above 0, payable keeping its reserve), with a reward reroll to spend (an altar's reroll costs one, no coins), at most once an altar a visit; restocked, the altar is weighed for a buy again.
- **Merge** (`pick_merge`): at a Spellmerger's stone, every pair it can pay for (`merger_near_changed`), a card on its staffs first.
- **Sell** (`pick_sale`): at an altar, while its card bag is full, a card of fit 0 with its own copy counted out.
- **Ties** go to the lowest number or id; no dice. Every action is its seat's command, as the HUD sends it (`item_take_requested`, `shelf_buy_requested`, `card_merge_requested`, `card_sell_requested`), which the frames service puts in its seat's frame. A thing pressed `TRIES` times, or walked to for `GIVE_UP` seconds, is given up.
- **Visiting** (`wants_visit`, `bot.gd`'s travel): while no fight is under way, a shop it has not visited (with `SHOP_COINS`) and a Spellmerger where it could merge something (`merge_key`) come before the fights still to come; with none it can reach, the fights. A room is done once it stood there `SETTLE` ticks with nothing to do; a Spellmerger is wanted again once what it could merge changed.
- **Its memory** (the drops waited on, the altars bought at, the rooms visited, what it gave up) is the bot's, not the simulation's, forgotten with a new wizard.
- The playtest says what it did and how each build grew (`PLAYTEST builds at the boss` and `at the end`: takes, buys, merges, sales; card levels above the first, relics, coins). `--pick=a,b,...` names each bot's Armory build.

## Starting builds

- **The table** (`bot_builds.gd`) is the bots' own, never player content: a build is its premade staff (`premade`) and the cards of each hand's staff (RB, RT, then LB). `FIGHTERS` put a strong attack on RT and a dash on RB. `MENDER` heals on RB, dashes on RT and holds the Firebolt on LB. `FIGHTER_STAFFS` gives each seat a different premade staff (P4 none).
- **Picking the staff:** the brain plays every hand by what each staff casts next (`CastSense`), never by its button.
- **The draw:** `Sim.chance_int`, purpose `bot_build`, the seat the key, counter 0, from the hub's dice. In a team of two or more fighting bots, P2 (`MEND_SEAT`) carries `MENDER`.
- **Building:** `bot.draw(team)` picks the build, `send_build()` sends each hand's staff as one `staff_cards_requested`; `build_drawn(team)` is both. A bot run starts with `bot_builds.bag()` as Play's bag (`stock` returns the old bag to put back). `holds_build(wizard)` checks it.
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
