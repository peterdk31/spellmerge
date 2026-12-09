# Flow

## Purpose

Room sequence, the hub, a biome's rooms, doors, transitions and the run's start and end. Players in the spell builder never block the others: the rest keep playing.

## Contract

- **Public entry script:** `gameplay/flow/flow.gd`, the autoload `Flow`. Other code uses only it and its events. Its helpers (`BiomeWorld`, `RoomLife`, `RoomSpawning`, `RoomAdds`, `RoomContents`, `GatherDoors`, `LockDoors`, `SecretRunes`, `PartyMap`, `MapTeleport`, `JoinGate`, `LeftPlayers`, `HubRules`, `Armory`, `Departure`, `BossIntroHold`, `SpecialPlaces`, `intro.gd`) are Flow's own; their members are state unless listed otherwise.
- **Flow never makes the map and holds no spell.** On `run_begun(run_id, players)` the run area answers with `run_room_filled` (each `RoomFight`) and `run_biome_chosen` (the map); those events are all Flow knows of the run. Rooms hold layout only; what fights in a room is the map's.
- **Starting:** `play_requested` (`run_id_to_play`) or `hub_requested` (`HUB_ROOM_ID`); a run the registry cannot make (`Registry.run_problems`) starts nothing; `stop_run()`; `start_biome(requester, map, fights)` for a test's map.
- **Modes:** `Flow.mode` is `MODE_RUN` (also when idle) or `MODE_HUB`; `staffs_for_mode()`, `bag_for_mode()`, `restart_delay()`. Each mode's staff files are used as they are, never copied or changed. Every player gets staffs and card copies and builds itself.
- **Every run ends back in the hub**, lost (everyone down, `RESTART_DELAY`) or won (portal home, `RUN_WON_DELAY`), through a `Departure` (`Departure.TICKS`) and `Frames.restart` (or Flow itself with no frames service). Nothing a run gathered comes back.
- **The world's camera is always the current one** (`_make_current`, `_make_current_later`; `tests/gameplay/flow/test_camera_current.gd`).
- **A room's fight:** each enemy is told to difficulty before it enters the tree (`enemy_standing`) and counted for the wizards in play (`Actor.players`, `count_players`). A boss stands at once; the rest spawn in (`Actor.spawn`, `spawn_style_for`) in groups by cost (`RoomSpawning`: `group`, `refill_at`, `stagger`; no timers), never over a hole or near a wizard. An id that cannot stand is dropped, so a room is never stuck uncleared. `stand_all_now()` for tests.
- **A phase's adds:** `adds_requested` → stood by Flow as the room's own (`RoomAdds.ring`); they crumble through Combat (`crumble_requested`) when their caller dies, but for an entry that stays (`EnemyAdds.stays`, a burst's pieces, `EnemyPhase.bursts`): those are forgotten as adds and fight on as the room's own (`RoomAdds.orphan`).
- **A burst:** `burst_requested` (a phase that bursts, `EnemyPhase.bursts`) → Flow stands the phase's adds; if any stood, the body is marked `Actor.bursting` and crumbles (`crumble_requested`), else it lives on (the owner, 2026-12-09). The pieces that stay are its line (`BurstLines`, `bursts`); as the last falls Flow tells `burst_paid` (the body's id and data, the killer, the place), and the payoff its death held back is paid (rewards: its coins; combat: its stop; feel: its death cue and sound).
- **A boss's intro** (`BossIntroHold`): opens as the boss room's fight starts if `SessionRules.boss_intros`; stops the game (`Sim.stop`); the command `boss_intro_next_requested(player, page)` turns a page once however many seats press; closing drops carried presses (`Frames.drop_presses`). Never in the hub, for adds, or twice a room. Intros are off for automation (`CommandLine.automated()`, `intro_enabled`) and under a replay.
- **The intro** (`intro.gd`): on a save without `INTRO_SEEN`; any player's button skips it for all. The save is the chosen slot's (save slots, the owner's request of 2026-12-04; core/save/README.md): `save_slot_chosen(slot)` opens it (`slots.open`), so the intro plays on a slot made by "New game" and on no other; with no slot (`SaveSlots.NONE`, a joiner; or none chosen yet: the tests, the bots) Flow has no save and shows no intro.
- **Joins and leaves:** a leaving seat's whole inventory and its staffs' mana and recharges are kept once (`LeftPlayers`, `Inventory.loadout`, `take_loadout`, `set_staff_mana`, `set_recharges`). In a biome past the start room a joiner is held (`JoinGate`, `join_held`) until the next world. Joiners spawn at `RoomBase.joiner_spawns`.
- **Map teleport:** command `map_teleport_requested(player, room)` to a cleared room, only for a standing, driven wizard in no fight (`MapTeleport.calm`, `MapTeleport.arrive`); nobody else moves or waits.
- **The hub:** free joins and leaves; a downed wizard stands up by itself (`RoomBase.stand_up_after`). The command `run_requested` on the lit stone (the HUD sends it on a seat's `take`; `HubRules`, `start_stone_changed`, and where the stone is for the HUD's prompt over it, `start_stone_placed`; the hub's run starter is the great rune circle, `content/props/rune_circle`, and "the stone" stays the rules' name) departs for a run, taking each seat's Armory build (below; `PartyLoadout`, `Frames.set_party_source`). A run starter that starts `asleep` (`HubRules.ASLEEP`, hub awakening HA3: the circle, woken by void) is asked only for `lit`, when every wizard is in, so the first tick never wakes it and it still starts a run asleep; once lit and left it is asked for `unlit`. A departure for a run rises first (`Departure.RISE_TICKS`, 60, about 1 s, `party_rising`: each wizard drawn turning into a beam of light and shooting up off the view, Feel's `DepartureRise`, while the HUD darkens the screen to black late in it, the hub on screen and stepping; the owner's decision of 2026-12-04, which took the circle's column of light away), then the cover (the screen black, the loading screen over it while the next world is built) holds for `Departure.TICKS` (`run_departure_changed`); all in ticks, so the run starts on the same tick everywhere. The command `all_cards_requested` (the cheat code) fills only the sender's wizard's bags, only in a running hub: every card, every relic and every premade staff (`content/items/staffs`, hub awakening HA-C), a relic or staff already held not given again; it reaches a run with the rest of what the wizard holds (the Armory, below). The hub shows no premade staff and no prop yard.
- **The Armory** (`Armory`, run loop RL8): the hub's props of role `armory_stand` hold the starter builds (`StarterBuild.all_of`, content/starter_builds) left to right (`armory_shown`); a seat's wizard at a stand is told (`armory_near_changed`), and the command `starter_pick_requested(player, build)` there keeps the pick (`starter_picked`; state, hashed and snapshotted). In the hub every wizard wears a build (the owner, 2026-12-04): from its start, its seat's pick or else the default (the set's first; `Armory.worn`), and on a pick that build at once, on that tick, its staffs, hands and bag in place of all it held (`Inventory.wear_loadout`; the look poofs as on any swap; a pick of the same build wears it fresh). The run from the stone (`Armory.party`) takes each seat's wizard as it stands at the departure, the build it wears with all it changed and gathered in the hub, the cheat code's too (the owner, 2026-12-04: "Carry everything"), never an id alone; each pool starts full; nothing is rolled. The pick rides in each seat's hub loadout (`PlayerLoadout.starter`): `_party_of` writes it, a hub begun anew reads it back (`Armory.begin`), and a run's end gives each picked seat a fresh copy of its build back in the hub (`Armory.kept`), nothing of the run; a seat that took the default has no pick. A seat leaving the hub is parked (`Flow._parked`): it keeps its pick and what it left with, edits included, through every restart of the hub and every run between (they ride in each start's party and are kept again in `LeftPlayers` as it starts), and comes back holding them. A seat joining a run from the Armory (`Armory.from_armory`) starts with the default build.
- **A biome laid out** (`BiomeWorld`): every room and bridge at its place, the grid over the whole biome; nodes and grid layers are laid again from the map, never saved (`rebuild_derived`). A room is entered only through its mouth.
- **Room life** (`RoomLife`): a fight starts as a wizard's own body first stands in the room, which seals (`room_fight_begun(room, seats)`: the seats whose wizards are in it then, for the drops' budget; each foe it stands keeps the room as its `Actor.home_room`); cleared when no enemy no seat drives is left. Empty places sleep (`RoomGrid.find_places`, native twin `RoomLife.gd_find_places`).
- **Doors** (`GatherDoors`, `LockDoors`, `SecretRunes`): gather doors, the boss's gate, the portal home, key doors (keys are a seat's own items), secret rocks (`floor_touched`), runes; laid again from state after a restore; chance only through the run's purposes (`KEY_PURPOSE`, ...).
- **Special rooms:** a cleared room's reward table goes out as `room_rewards_due`; a shop or fountain sends `special_room_opened`; the Rewards area does the rest. Elites stand with their card (`Actor.elite_card`) and their rolled staffs (RL5b: `run_room_filled`'s `StaffRow`s, kept in the `RoomFight` and its `RoomSpawning` queue, made into `Actor.elite_staffs` as the elite stands).
- **The party's map** (`PartyMap`): rooms unseen, shown or entered; `rooms_seen` to the view.
- **View-only messages** (`*_shown`, `rooms_seen`, `join_held`) are sent as they change and again after a restore.
- **Room size:** `room_size(room, layout)` (static), at least 640×360.
- **Dependency direction:** `core` ← `gameplay` ← `content`. Areas never call each other directly; they talk through events ([gameplay/README.md](../README.md)).
- **Events** (defined in `core/events/events.gd`):
  - Sends: `boss_intro_opened`, `boss_intro_paged`, `boss_intro_closed`, `crumble_requested`, `room_built`, `run_begun`, `enemy_standing`, `room_left`, `gather_door_shown`, `key_door_shown`, `secret_rock_shown`, `key_shown`, `secret_rune_shown`, `rooms_opened`, `room_entered`, `room_fight_begun`, `room_cleared`, `room_rewards_due`, `special_room_opened`, `cue_shown` (`room_start`, `stone_lit`), `start_stone_changed`, `run_departure_changed`, `party_rising`, `door_voted`, `teleport_rooms_shown`, `teleport_reason_shown`, `wizard_teleported`, `join_held`, `rooms_seen`, `key_needed_shown`, `prop_state_requested`, `starter_picked`, `armory_shown`, `armory_near_changed`, `guide_placed`, `guide_near_changed`, `awakening_pulsed`, `awakening_level` (hub awakening HA-N: `HubRules` reads the prop of the role `guide`, where it stands and its lines, the seats' wizards in its reach, and its pulses as it enters each, or the level reached when no pulse was just told: 0 as the hub starts, a restore; all for the view), `hub_dark_shown` (hub awakening HA5: the hub's dark shown until the guide's third pulse, told after that pulse's `awakening_pulsed` so Feel's reveal rides its ring; false out of the hub and with no guide; for the view), `run_outcome_reached` (run loop RL9: the run won through the portal home or lost with the last wizard down, told as the departure for the hub comes due, under the cover and before the hub's restart; `Departure.won`).
  - Listens to: `run_room_filled`, `run_biome_chosen`, `run_stats_ruled`, `adds_requested`, `floor_touched`, `enemy_died`, `run_started`, `player_downed`, `player_joined`, `player_left`, `main_menu_requested` (not a command: `stop_run`), `save_slot_chosen` (not a command: this machine's save), `door_vote_requested`; the commands `play_requested`, `hub_requested`, `run_requested`, `boss_intro_next_requested`, `map_teleport_requested`, `all_cards_requested`, `starter_pick_requested`.

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. 1 MB per file. Typed GDScript only; no banned APIs.

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md).

## Example to copy

`gameplay/flow/flow.gd` and `tests/gameplay/flow/test_flow.gd` (the real autoloads, time through `Flow.step(delta)`, 1, 2 and 4 players).

## Tests

`tests/gameplay/flow/`: `test_flow.gd`, `test_camera_current.gd`, `test_boss_intro_hold.gd`, `test_rejoin.gd`, `test_map_teleport.gd`, `test_biome_world.gd`, `test_room_life.gd`, `test_gather_doors.gd`, `test_special_rooms.gd`, `test_secret_ways.gd`, `test_party_map.gd`, `test_armory.gd`; `tests/content/test_starter_balance.gd`; `tests/support/spawning.gd`; `tests/core/test_content_determinism.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
```

## Review questions

- Does a player idling in the builder block anyone? Does it work for 1–4 players?
- Does it keep to the dependency direction, without calling another area directly?

History and reasons: [docs/history/gameplay-flow-README.md](../../docs/history/gameplay-flow-README.md).
