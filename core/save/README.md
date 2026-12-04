# core/save

## Purpose

What this machine remembers between plays, under `user://` only: the player's progress in three
save slots, and the machine's settings, shared by every slot (save slots, the owner's request of
2026-12-04).

## Contract

- **`SaveFile`** (`save_file.gd`): one save's progress, one ConfigFile. Flags (`has_flag`,
  `set_flag`, `flags_among`: the intro seen, `Flow.INTRO_SEEN`; the unlocks a run's rule changes
  name, run generation RG6) and the stats a slot's card shows (`record_run(place, rooms, victory)`,
  `runs`, `wins`, `best_rooms`, `best_place`, `made_at`, `played_at`, `playtime`/`add_playtime`;
  `touch` marks it played). "Best" is the most rooms cleared in one run, with the run's name (the
  owner, 2026-12-04: it becomes the deepest biome reached once there are more biomes).
  Each write reloads the file first, so two `SaveFile`s on one path (Flow's and Run's) keep each
  other's writes. No settings.
- **`SaveSlots`** (`save_slots.gd`): the catalogue of `COUNT` (3) slots: `is_used`, `open`,
  `create` (a new game, written at once), `delete`, `summary` (a `SaveSlotSummary`) and `list`. The
  one place a save's path is made (`path_of`: `user://save_slot_<n>.cfg`); a test gives its own
  prefix.
- **`SettingsFile`** (`settings_file.gd`): the machine's settings (`get_setting`, `set_setting`) in
  `user://settings.cfg`: the pause menu's choices and `SimThreadSetting`. The first time it is opened
  with no file yet, the settings of the old single save (`user://save.cfg`) are taken in and the old
  file removed; its progress is not carried over ("start fresh").
- **The active save** is told by the event `save_slot_chosen(slot)` (core/events), sent by the HUD's
  save picker after Play or Host (and with `SaveSlots.NONE` by Join: a joiner plays in the host's
  game on no save). Flow (the intro) and Run (the unlocks) each open that slot's save; no area names
  the HUD, and the HUD never builds a path. The intro plays on a slot until it is seen: a New game
  left in the middle of the intro plays it again when continued, and a new slot used to host online
  skips it (a recorded game never plays it) until it is played alone (the owner, 2026-12-04).
- **Outside the simulation.** A run's unlocks are read from the save once, at its start
  (`Run.unlocks_now`), and travel in the replay's header. Everything else is written by the view:
  the HUD's save keeper (hud/panels/save_keeper.gd) writes a run's stats from `run_summary_told`,
  heard after the tick's steps (never a file in a step; not while a replay plays), and counts the
  **playtime** in real time while a slot is in play (not while paused or unfocused), written at a
  run's end, back at the main menu, another slot chosen, the game closing and every five minutes of
  play (the owner, 2026-12-04). Nothing is read in a run, hashed or snapshotted.
- **Paths:** every file under `user://` (AGENTS.md, hard rules); a path elsewhere is refused.

## Tests

`tests/core/test_save_file.gd`, `tests/core/test_save_slots.gd` (slots, settings shared and taken
in from the old save); `tests/gameplay/flow/test_intro.gd` (the intro on a new slot only);
`tests/gameplay/run/test_run_tally.gd` (Run writes nothing at a run's end); `tests/hud/test_save_keeper.gd`
(the stats after the steps, the playtime); `tests/hud/test_save_picker.gd`.
