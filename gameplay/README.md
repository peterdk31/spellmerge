# Gameplay

## Purpose

The rules of the game, in 14 sub-areas: `actor` (the shared body kit), `player`, `combat`, `feel`, `coop`, `ai`, `items`, `cover`, `tide`, `run`, `flow`, `rewards`, `difficulty` and `progression`. Each has its own README (docs/PLAN.md, "Gameplay sub-areas"). This file holds the text they share.

## Contract shared by every sub-area

- **Entry script:** `gameplay/<area>/<area>.gd`. Other code uses only that script and the area's events.
- **Dependency direction:** `core` ← `gameplay` ← `content`. A sub-area may use `core/` and the registry. Areas never call each other directly; they talk through events. The one exception: every area may use the public scripts of `gameplay/actor`.
- **Events:** `core/events` owns the definitions. A sub-area README lists only the events its area sends and listens to; each event has exactly one sender. The lists must match `core/events/events.gd` and the table below.
- **Actors and seats:** what acts is keyed by its actor id (`core/actors`); a seat (0–3) is a human, and only HUD, input and co-op rules take seats. Caster-keyed events name the actor id (`caster`, `NO_PLAYER` for none), seat-keyed ones the seat (`player`). Nothing assumes a single player; nobody waits for another player.
- **Simulation:** every script under `gameplay/` but `feel/` is simulation (AGENTS.md; core/sim/README.md): no clock, dice or `_process` of its own; join the tick.
- **Performance:** no per-frame allocations; use the pools and the projectile manager from `core/`; respect the particle limits.

## Events at a glance

One table for all sub-areas, so "each event has exactly one sender" is checked in one place. Names and senders match `core/events/events.gd`; the listener column is kept by hand. The per-area lists must match it. A HUD row is a player-intent request (a command where marked); the area checks it and announces the result as a state event.

| Event | Sender | Listeners |
| --- | --- | --- |
| `device_joined`, `device_left` | `core/input` | the frames service (`core/sim`) |
| `seat_joined`, `seat_left` | the frames service (`core/sim`) | `coop` |
| `spell_cast` | `player` | `feel` |
| `actor_cast` | `actor` (the Caster) | nobody yet |
| `staff_shown` | `actor` (the Caster) | `feel` |
| `projectile_hit` | `core/projectiles` | `combat` |
| `projectile_impact` | `core/projectiles` | `feel` |
| `walls_struck` | `core/projectiles` | `feel` |
| `carrier_shown` | `core/spells` | `feel` |
| `body_pressed` | `core/spells` | `actor` |
| `aim_locked` | `ai` | `feel` |
| `projectile_expired` | `core/projectiles` | `core/spells`, `feel` |
| `build_refused` | `player` | `hud` |
| `bag_changed` | `player` | `hud` |
| `staff_cards_requested` | `hud` | `player` |
| `staff_hand_requested`, `staff_equip_moving_requested`, `bag_drop_requested` | `hud` (commands) | `player` |
| `bag_use_requested` | `hud` (a command) | `player` |
| `quick_bind_requested` | `hud` (a command) | `player` |
| `quick_use_requested` | `hud` (a command) | `player` |
| `quick_bound` | `player` | `hud` |
| `item_recharging` | `player` | `hud` |
| `inventory_refused` | `player` | `hud` |
| `inventory_announced` | `player` | `hud` |
| `staff_changed` | `player` | `hud` |
| `staff_cast` | `player` | nobody now |
| `caster_move_requested` | `core/spells` | `actor` (the Mover) |
| `mana_reserved` | `core/spells` | none |
| `mana_refund_requested` | `core/spells` | `actor` (the Caster) |
| `target_move_requested`, `entity_spawn_requested`, `entity_end_requested` | `core/spells` | `ai`; `target_move_requested` also `actor` (the Mover) |
| `caster_move_finished` | `actor` (the Mover) | `core/spells` |
| `entity_ended` | `ai` (Entities) | `core/spells` |
| `shot_blocked` | `core/projectiles` | `core/spells` |
| `barrier_changed` | `combat` | `feel` |
| `actor_dazed` | `combat` | `feel` |
| `staffs_shut` | `player` | `hud` |
| `stagger_changed` | `combat` | `hud` |
| `boss_drawn` | `feel` | `hud` |
| `shield_blocked`, `kill_landed`, `reaction_landed` | `combat` | `core/spells` |
| `actor_hurt` | `combat` | `core/spells`, `actor` (a prop's `hit` triggers) |
| `hit_landed` | `combat` | `feel` |
| `heal_dealt` | `combat` | `feel` |
| `wizard_shield_requested`, `pull_requested` | `core/spells` | `combat` |
| `possess_requested` | `core/spells` | `actor` (`Possession.begin`) |
| `carry_ended` | `core/spells` (Plow) | `combat`, `actor` (the Mover) |
| `possess_started`, `possess_ended` | `actor` (the Possession) | `feel` |
| `reaction_triggered` | `combat` | `feel`, `progression` |
| `discharge_arc` | `combat` | `feel` |
| `damage_dealt` | `combat` | `feel`, `ai` (`DummyLook` only) |
| `status_applied` | `combat` | `feel` |
| `cast_left` | `core/spells` | `actor` (`PropStateTriggers`, `Ambush`), `feel` |
| `cast_interrupted` | `core/spells` | `actor` (`Ambush`), `feel` |
| `prop_state_changed` | `actor` (`PropStateTriggers`) | none yet |
| `enemy_died` | `combat` | `feel`, `flow`, `rewards`, `progression`, `tide` |
| `player_downed` | `player` (Downed) | `combat`, `feel`, `flow`, `run`, `progression` |
| `player_revived` | `player` (Downed) | `combat`, `flow` |
| `revive_progress` | `coop` | `player` (Downed) |
| `player_stats_changed` | `player` | `hud` |
| `player_joined`, `player_left` | `coop` | `difficulty`, `flow`, `hud` |
| `run_started`, `run_ended` | `run` | `run_started`: `difficulty`, `flow`; `run_ended`: `progression`, `ai` (Entities clear), `hud` |
| `run_outcome_reached` | `flow` | `run` |
| `run_summary_told` | `run` | `hud` |
| `run_runedust_taken` | `progression` | `hud` (the save keeper) |
| `coins_spent` | `rewards` | `run` |
| `run_begun` | `flow` | `run`, `progression` |
| `run_room_filled` | `run` | `flow`, `rewards` |
| `run_biome_chosen` | `run` | `flow` |
| `run_room_scaled` | `flow` | `difficulty` |
| `run_room_leveled` | `flow` | `difficulty` |
| `run_place_harmed` | `flow` | `difficulty` |
| `enemy_standing` | `flow` | `difficulty` |
| `adds_requested` | `actor` (`Phases`) | `flow` |
| `tides_called` | `actor` (`Phases`: a phase that calls its room's waves) | `tide` |
| `props_set_requested` | `actor` (`Phases`: a phase that sets props) | `flow` |
| `crumble_requested` | `flow` | `combat` |
| `burst_requested` | `actor` (`Phases`: a phase that bursts) | `flow` |
| `burst_paid` | `flow` | `rewards`, `combat`, `feel`, `progression` |
| `gather_door_shown` | `flow` | `feel` |
| `chamber_door_shown`, `chamber_vote_shown` (view only) | `flow` | `feel` |
| `room_left` | `flow` | `core/spells` |
| `room_entered` | `flow` | `ai`, `coop`, `difficulty`, `hud`, `rewards`, `feel`, `tide` |
| `room_built` | `flow` | `feel`, `cover`, `tide` |
| `floor_touched` | `core/spells` | `cover`, `flow`, `feel` |
| `floors_touched` | `core/spells` | `feel` |
| `floor_passed` | `core/spells`, `tide` | `cover` |
| `cover_changed` | `cover` | `feel` |
| `floor_lends_told` | `cover` | `core/spells`, `ai` |
| `element_lent` | `core/spells` (a flying shot took an element from a flower bed) | `feel` (its chime) |
| `tide_told`, `tide_moved` | `tide` | `feel` |
| `body_washed` | `tide` | `combat` |
| `dev_run_requested` | HUD (a command) | `flow`, `progression` |
| `status_requested` | `core/spells`, `cover` | `combat` |
| `floor_strike_requested` | `cover` | `combat`, `core/spells` |
| `room_cleared` | `flow` | `run`, `progression` |
| `room_rewards_due` | `flow` | `rewards` |
| `room_staffs_due` | `flow` | `rewards` (a boss's staffs to pick from) |
| `run_place_told` | `flow` | `rewards` (the staffs found there grow with it) |
| `chamber_left` | `flow` | `rewards` |
| `room_dust_due` | `flow` | `rewards` (a rune shrine's pile, MP5c) |
| `room_foes_changed` | `flow` | `rewards` |
| `room_fight_begun` | `flow` | `rewards` |
| `special_room_opened` | `flow` | `rewards` |
| `key_door_shown`, `secret_rock_shown`, `key_shown` | `flow` | `feel` |
| `secret_rune_shown` | `flow` | `feel` |
| `shelf_changed`, `fountain_changed` | `rewards` | `feel` |
| `rooms_seen` | `flow` | `feel` |
| `rooms_cleared`, `rooms_opened` | `flow` | `feel` |
| `gates_shown`, `gate_passed` | `flow` | `feel` |
| `rooms_rewards_left` | `rewards` | `feel` |
| `door_voted` | `flow` | none yet |
| `difficulty_changed` | `difficulty` | none yet |
| `reward_rolled`, `rewards_waiting_changed` | `rewards` | `hud` |
| `reward_taken` | `rewards` | none yet (tests) |
| `reward_refused` | `rewards` | `hud` |
| `reward_rerolled` | `rewards` | `hud` |
| `reward_reroll_refused` | `rewards` | `hud` |
| `coin_changed` | `rewards` | `feel` |
| `item_picked_up` | `rewards`, `items`, `flow` | `feel` |
| `run_stats_ruled` | `run` | `rewards` |
| `health_gift_requested` | `rewards`, `player` | `combat` |
| `unlock_gained` | `run` | HUD (the save keeper) |
| `currency_changed`, `deed_done`, `meta_built` | `progression` | HUD (the save keeper) |
| `islet_raised` | `progression` | `flow` (the hub's layout), HUD (the save keeper) |
| `run_prop_placed` | `run` | `flow` (stands it as its room is entered: the folk's cage, MP8) |
| `folk_freed` | `run` | `progression` (keeps it), `feel` (the folk's beam, `folk_beams.gd`) |
| `folk_rescued` | `progression` | HUD (the save keeper) |
| `islet_shown` | `flow` (view only) | `feel` (the islets' rise, `islet_rise.gd`; the field, `hub_field.gd`) |
| `place_act_requested` | HUD (a command: the place menu) | `progression` |
| `place_act_done`, `hub_meta_told` | `progression` (view only) | HUD (the place menu) |
| `waking_told_requested` | HUD (a command: the save keeper, a guest whose own save has woken a run's last foe) | `progression` |
| `last_foe_called` | `flow` | `run` (its tally: the end panel says who the run was lost to) |
| `pacts_changed` | `progression` (view only) | HUD (the circle's line, `pact_line.gd`) |
| `perks_changed` | `progression` (view only) | HUD (the circle's line's perks, `pact_line.gd`) |
| `pact_turned` | `progression` | HUD (the save keeper), `player` and `flow` (the hub's wizards' shares) |
| `perk_turned` | `progression` | HUD (the save keeper) |
| `place_near_changed` | `flow` (view only) | HUD (the item hints, the place menu) |
| `meta_told` | `progression` | HUD (the end panels' meta line) |
| `dust_taken` | `rewards` | `progression` |
| `dev_run_marked` | `progression` | `rewards` |
| `dust_pile_changed` | `rewards` | `feel` |
| `blueprint_changed` | `rewards` | `feel` |
| `blueprint_taken` | `rewards` | `progression`, `feel` |
| `blueprint_kept` | `progression` | `hud` (the save keeper) |
| `find_laid` | `rewards` | `progression` |
| `find_kept` | `progression` | `hud` (the save keeper) |
| `boss_beaten` | `progression` | `hud` (the save keeper, the codex's toast), `feel` (the Heartwood it leaves) |
| `rune_shrine_changed` | `rewards` | `feel` |
| `play_requested` | HUD | `flow`, `progression` (a run's start ends a dev mark) |
| `hub_requested` | HUD | `flow`, `core/input`, `progression` (the hub's landing ends a dev mark) |
| `run_continue_requested` | HUD (run saves; nothing sends it yet) | `flow`, `core/input`, `progression` |
| `run_checkpoint_chosen` | HUD (before `run_continue_requested`) | the frames service, `flow` |
| `run_checkpoint_asked`, `run_checkpoint_tried`, `run_checkpoint_given` | `flow` (a new room entered; before a saved run starts; it goes on) | `run`, `rewards`, `items`, `combat`, `progression` |
| `run_refill_requested` | `flow` (a room about to be entered) | `run` |
| `run_moved_on` | `flow` (a saved run went on in a new map) | `hud` (a line on the screen) |
| `saved_run_asked` | `hud` | `flow` (fills in what it shows) |
| `run_checkpoint_told` | `flow` | `hud` (the run keeper) |
| `run_requested` | HUD (a command) | `flow` |
| `start_stone_changed` | `flow` | `hud`, `feel` |
| `run_switch_changed` | `flow` | `hud` |
| `run_chosen` | `flow` | HUD (the save keeper) |
| `prop_guise_changed` | `flow` | the prop's look (`gameplay/actor/prop_look.gd`) |
| `party_rising` | `flow` (view only) | `feel`, `hud` |
| `hub_dark_shown`, `awakening_pulsed`, `awakening_level`, `guide_placed` | `flow` (view only) | `feel` (`hub_dark.gd`: the dark, the rings and the reveal; hub awakening HA5), `hud` (the speech box: all but the first) |
| `staff_change_requested` | HUD | `player` |
| `reward_pick_requested` | HUD | `rewards` |
| `reward_reroll_requested` | HUD (a command) | `rewards` |
| `map_teleport_requested` | HUD (a command) | `flow` |
| `map_pick_changed`, `map_full_shown` | HUD (view only) | `feel` |
| `map_frame_shown`, `map_pick_shown` | `feel` (view only) | `hud` |
| `teleport_rooms_shown`, `teleport_reason_shown` | `flow` (view only) | `hud` |
| `wizard_teleported` | `flow` | `feel` |
| `boss_join_requested` | HUD (a command; open-world OW12) | `flow` |
| `boss_join_offered` | `flow` (view only) | `hud` |
| `pocket_open_requested` | `player` (a rift shard's use; open-world OW13) | `flow` |
| `pocket_opened` | `flow` | (the bots' playtest) |
| `pocket_closed` | `flow` | `items`, `rewards` |
| `pocket_portals_shown` | `flow` (view only) | `feel` |
| `wizard_choice_told` | `flow` (view only) | `hud` |
| `wizard_pick_requested` | HUD (a command) | `flow` |
| `run_give_up_requested` | HUD (a command) | `flow` |
| `seat_move_requested` | `flow` | `core/sim` (the frames service) |
| `door_vote_requested` | HUD | `flow` |
| `pause_requested` | HUD | `run` |
| `pad_wait_requested` | `core/input` (a command) | `coop` |
| `pad_wait_changed` | `coop` | `hud` |
| `item_take_requested` | HUD (a command) | `items` |
| `shelf_buy_requested` | HUD (a command) | `rewards` |
| `shelf_near_changed`, `shelf_refused` | `rewards` | HUD |
| `reward_item_changed` | `rewards` | `feel` |
| `reward_near_changed` | `rewards` | HUD |
| `run_stats_told` | `rewards` | `feel` |
| `room_items_placed` | `flow` | `items` |
| `item_drop_requested` | `actor` (an Inventory) | `items` |
| `loot_drop_requested` | `rewards` | `items` |
| `walk_over_drop_requested` | `rewards` | `items` |
| `card_sell_requested`, `altar_reroll_requested` | HUD (a command) | `rewards` |
| `card_sell_refused`, `altar_reroll_refused` | `rewards` | HUD |
| `card_sold`, `altar_rerolled` | `rewards` | nobody yet (the run's tally, RL9; Feel) |
| `card_merge_requested` | HUD (a command) | `rewards` |
| `card_merged` | `rewards` | `feel` (the merge look), HUD (the merge menu) |
| `card_merge_refused`, `merger_near_changed` | `rewards` | HUD |
| `card_hat_told` | `flow` | `rewards` |
| `card_give_requested` | HUD (a command) | `rewards` |
| `card_given` | `rewards` | `flow` (the player's turn is had), `feel` (what comes out of the hat), HUD (the menu closes) |
| `card_give_refused`, `card_hat_near_changed` | `rewards` | HUD |
| `merger_shown` | `rewards` | `feel` |
| `relics_changed` | `actor` (an Inventory: its relics' summary, `RelicEffects`) | `combat` (wards, passes), `hud` (the corner panel's icons) |
| `relics_asked` | `combat` | `actor` (each Inventory) |
| `cover_danger_looked` | `ai` | `cover`, `tide` |
| `tide_looked` | `ai` | `tide` |
| `ground_looked`, `actor_take_requested` | `ai` | `items` |
| `ground_item_changed` | `items` | `feel` |
| `item_near_changed`, `item_refused` | `items` | `hud` |
| `play_load_requested` | net | `flow` |

What each event carries and means: `core/events/events.gd`, and the full notes per row in the history file.

## Allowed files

`.gd`, `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. `gameplay/` is script-only: no scenes. The scenes gameplay scripts drive live with their content in `content/` and in `hud/`; gameplay gets scenes through `core/registry`. Typed GDScript only; no banned APIs (AGENTS.md, hard rules).

## Steps

1. Read the area's README and make one focused change.
2. Add or update tests in `tests/gameplay/<area>/` (layout: `tests/README.md`).
3. Run the checks below, then open a PR using the template. For gameplay changes, add a short GIF or video.

## Validate

```sh
tools/check.sh                   # hard rules, on your changes
ci/build/build.sh --quick        # import and smoke test in Godot
```

History and reasons: [docs/history/gameplay-README.md](../docs/history/gameplay-README.md).
