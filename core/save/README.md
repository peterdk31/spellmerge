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
  And the run chosen last for the hub's circle (`chosen_run`, `choose_run`; empty: none, every save from before
  2027-01-02).
  Each write reloads the file first, so two `SaveFile`s on one path (Flow's and Run's) keep each
  other's writes. No settings.
- **`SaveMeta`** (`save_meta.gd`): the format of a save's `[meta]` section, the meta progression
  (docs/milestones/meta-progression.md, MP1): the party's `runedust`, hub entries' ranks (`rank_of`,
  `ranks`) and id sets (`SETS`: `DEEDS`, `BLUEPRINTS`, `FOLK`, `ISLETS`, `CODEX_SEEN`, `MILESTONES`,
  `PACTS_ON`, MP13b; `PERKS_ON`, MP14b; `BOSS_SIGNS`, the signs found on the bosses' bars, `boss_sign`; `has`, `ids`), and its `version`. `SaveMeta.read(config)` makes a read-only copy; `SaveFile.meta()`
  reads it from the file again. It is **written as changes, never a total**, each one through
  `SaveFile` (`add_runedust(amount)`, never below 0; `raise_meta_rank(id, rank)`, never lowered;
  `add_meta_id(kind, id)`, once; `remove_meta_id(kind, id)`, a pact turned off, MP13b), so two writers never overwrite each other. A save with no section
  (one from before MP1) reads as a new one's, its flags and stats kept (answer 8: no grant); a later
  version only adds keys, and its version is never lowered; an id the registry no longer has is kept
  as written, for its readers to ignore, but for one renamed (`RENAMED`: the Decoy's `decoy`, read as
  the Totem's `totem`, and the removed Shard's `shard` and Scattershot's `scattershot`, read as the
  Bolt's `bolt` and the Spray's `spray`, the owner's 2026-12-17; the Slam's `slam`, read as the
  Hammer's `hammer`, the owner's 2026-12-18); a value of the wrong type reads as nothing. A new kind of id
  set is one more name in `SETS`.
  **Kept staffs** (KS1, docs/milestones/kept-staffs.md): the `heartwood`, how often each boss was `beaten`
  (`beaten_of`) and the `rack` of `KeptStaff`s (core/items), written by `SaveFile.beat_boss(run_seed, id,
  heartwood, before)` (counted and paid once a run) and `SaveFile.hang_staff(staff, instead)` (a staff that hangs there
  already, `KeptStaff.is_from`, is not hung twice; one taken down gives back what was spent on it). A record this
  version cannot read is left in the file. The save holds any number: `RunMeta.MOST_SENT` is asked where a staff is sent.
  **`SaveMeta.everything(registry)`** (MP4b, answer 29) is the meta of a fully unlocked save: every
  registry resource that is `MetaContent` (core/base) built to its top rank and held in its sets, and
  `UNLOCKED_RUNEDUST` (999); worked out from the registry, so a new kind of unlock is in it by being
  `MetaContent`. `add_to(config)` (and `SaveFile.add_meta`, one write) adds a value as changes.
- **`SaveSlots`** (`save_slots.gd`): the catalogue of `COUNT` (3) slots: `is_used`, `open`,
  `create` (a new game, written at once), `create_unlocked(slot, registry)` (a fully unlocked save:
  `SaveMeta.everything`, the intro seen, the flag `UNLOCKED` its card shows as "Unlocked"; the main
  menu's Unlocked save), `delete`, `summary` (a `SaveSlotSummary`) and `list`. The
  one place a save's path is made (`path_of`: `user://save_slot_<n>.cfg`); a test gives its own
  prefix.
- **`RunFile`** (`run_file.gd`, run saves RS1): a slot's saved run beside its `.cfg` (`SaveSlots.run_of(slot)`,
  `user://save_slot_<n>.run`), gone with the slot (`create`, `delete`). It holds bytes and knows nothing
  of them (they are a `RunCheckpoint`'s, core/sim). `write` puts them in a second file that then takes the
  first one's name, so a stop at any moment leaves the old run or the new one; `read` checks the length
  and the SHA-256 and gives nothing, with the reason in `problem`, for a file that is not whole. The HUD's run keeper writes it as the party enters
  a new room (hud/panels/run_keeper.gd; docs/milestones/run-saves.md). The slot's `[run]` section remembers
  what the run in it was paid in Runedust (`pay_run`) and that its end was counted (`is_run_counted`), so
  neither is done twice.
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

`tests/core/test_save_file.gd`, `tests/core/test_save_meta.gd` (the meta: new and old saves,
changes that add, unknown ids kept; the fully unlocked save leaving nothing of the registry locked), `tests/core/test_save_slots.gd` (slots, settings shared and taken
in from the old save); `tests/core/test_run_file.gd` (a saved run whole or the old one, refused when
damaged, gone with its slot); `tests/gameplay/flow/test_intro.gd` (the intro on a new slot only);
`tests/gameplay/run/test_run_tally.gd` (Run writes nothing at a run's end); `tests/hud/test_save_keeper.gd`
(the stats after the steps, the playtime); `tests/hud/test_save_picker.gd`.
