class_name SaveFile
extends RefCounted
## One save (living staffs H6; save slots, the owner's request of 2026-12-04): what one save slot
## remembers of a player's progress between plays, in one ConfigFile under `user://` (`path`; a slot's
## is made by `SaveSlots`, core/save/save_slots.gd). Progress only: flags (`has_flag`, `set_flag`:
## the intro seen, the unlocks a run's rule changes name, run generation RG6 `flags_among`) and the
## stats a slot's card shows (`record_run`, `runs`, `wins`, `best_rooms`, `best_place`, `played_at`,
## `playtime`: `add_playtime`), each written at once; and the meta progression's `[meta]` section
## (`meta`, `add_runedust`, `raise_meta_rank`, `add_meta_id`), whose format is `SaveMeta`'s
## (core/save/save_meta.gd), written as changes, never a total. The settings are the machine's, shared by every save (`SettingsFile`).
## And the run its player chose last for the hub's circle (`chosen_run`, `choose_run`).
## A missing or unreadable file is a new save.
##
## Out of the simulation: the stats and the playtime are written by the view (the HUD's save keeper,
## hud/panels/save_keeper.gd: at a run's end, after the tick's steps, and at a few moments) and never
## read in a run; a run's unlocks are read once, at its start (`Run.unlocks_now`), and travel
## in the replay's header.

const SECTION: String = "flags"
const STATS_SECTION: String = "stats"
## What is counted once of a run that may be saved and gone on with (run saves RS5): the seed of the run paid
## last and the Runedust it was paid in all, the seed of the run whose end was counted last, and the seed of the run that
## beat a boss last with the bosses it beat.
const RUN_SECTION: String = "run"
const PAID_RUN: String = "paid_run"
const PAID: String = "paid"
const COUNTED_RUN: String = "counted_run"
const FOUGHT_RUN: String = "fought_run"
const FOUGHT: String = "fought"
## What its player chose last.
const CHOICES_SECTION: String = "choices"
const CHOSEN_RUN: String = "run"
## The stats' keys.
const RUNS: String = "runs"
const WINS: String = "wins"
const BEST_ROOMS: String = "best_rooms"
const BEST_PLACE: String = "best_place"
const MADE_AT: String = "made_at"
const PLAYED_AT: String = "played_at"
const PLAYTIME: String = "playtime"

## Where the save lives; under `user://` only (AGENTS.md, hard rules). Empty: a save kept in memory
## only (a path elsewhere was refused), whose writes fail.
var path: String = ""

var _config: ConfigFile = null


func _init(at: String) -> void:
	if at.begins_with("user://"):
		path = at
	else:
		push_warning("SaveFile: '%s' is not under user://; the save is kept in memory only." % at)
	_config = ConfigFile.new()
	_reload()


## True once `key` was set on this save.
func has_flag(key: StringName) -> bool:
	return bool(_config.get_value(SECTION, String(key), false))


## The flags of `keys` set on this save, in their order, read from the file again (another
## `SaveFile` may have set one since; run generation RG6: the flags a run's rule changes name,
## `RunDefinition.flags`).
func flags_among(keys: Array[StringName]) -> Array[StringName]:
	_reload()
	var found: Array[StringName] = []
	for key: StringName in keys:
		if has_flag(key) and not found.has(key):
			found.append(key)
	return found


## Set `key` on this save and write it. Returns false if it could not be written (it is still
## set for this session).
func set_flag(key: StringName) -> bool:
	_reload()
	_config.set_value(SECTION, String(key), true)
	return _write()


## The run chosen last for the hub's circle to start (a run definition's id), or empty: none was ever chosen.
func chosen_run() -> StringName:
	var kept: Variant = _config.get_value(CHOICES_SECTION, CHOSEN_RUN, "")
	return StringName(kept) if kept is String or kept is StringName else &""


## The hub's circle starts the run `id` from now on, written at once. Returns false if it could not be written.
func choose_run(id: StringName) -> bool:
	_reload()
	_config.set_value(CHOICES_SECTION, CHOSEN_RUN, String(id))
	return _write()


## True when nothing was ever set: no flag, no run and no meta.
func is_new() -> bool:
	return not _config.has_section(SECTION) and runs() == 0 and SaveMeta.read(_config).is_empty()


## The meta progression kept on this save, read from the file again (a copy; a save with no `[meta]`
## section, one from before MP1, reads as a new one's: answer 8, no grant).
func meta() -> SaveMeta:
	_reload()
	return SaveMeta.read(_config)


## Add `amount` Runedust (a payment's minus, a pile taken's plus; never below 0), written at once.
## Returns false if it could not be written.
func add_runedust(amount: int) -> bool:
	_reload()
	SaveMeta.add_runedust(_config, amount)
	return _write()


## The run of seed `run_seed` took `total` Runedust so far: what it was not paid yet is added, in one write with
## the note of it, so a room played again from a saved run pays nothing twice. Returns false when nothing was to
## pay, or it could not be written.
func pay_run(run_seed: int, total: int) -> bool:
	_reload()
	var paid: int = int(_config.get_value(RUN_SECTION, PAID, 0)) if _is_run(PAID_RUN, run_seed) else 0
	if total <= paid:
		return false
	SaveMeta.add_runedust(_config, total - paid)
	_config.set_value(RUN_SECTION, PAID_RUN, run_seed)
	_config.set_value(RUN_SECTION, PAID, total)
	return _write()


## The run of seed `run_seed` beat the boss `id`, which left `heartwood`: counted and paid in one write, once a run (a
## fight played again from a saved run pays nothing twice). `before`: how often the run knew it beaten as it began
## (`RunMeta.beaten_of`, which a deed of an old save tells too). Returns false when it was counted before, or it could not be
## written.
func beat_boss(run_seed: int, id: StringName, heartwood: int, before: int = 0) -> bool:
	_reload()
	var fought := PackedStringArray()
	if _is_run(FOUGHT_RUN, run_seed):
		fought = PackedStringArray(_config.get_value(RUN_SECTION, FOUGHT, PackedStringArray()))
	if fought.has(String(id)) or not SaveMeta.add_beaten(_config, id, before):
		return false
	SaveMeta.add_heartwood(_config, maxi(heartwood, 0))
	fought.append(String(id))
	_config.set_value(RUN_SECTION, FOUGHT_RUN, run_seed)
	_config.set_value(RUN_SECTION, FOUGHT, fought)
	return _write()


## `staff` hung on the rack, in the place of `instead` when one is given (`SaveMeta.hang`), written at once. Returns false
## when it hangs there already, or it could not be written.
func hang_staff(staff: KeptStaff, instead: KeptStaff = null) -> bool:
	_reload()
	return SaveMeta.hang(_config, staff, instead) and _write()


## The staff `staff` of the rack as it is from now on, and the Heartwood it cost or gave back (`SaveMeta.rehang`), written
## at once. Returns false when nothing was written.
func rehang_staff(staff: KeptStaff) -> bool:
	_reload()
	return SaveMeta.rehang(_config, staff) and _write()


## Whether the end of the run of seed `run_seed` was counted (`record_run`): a saved run of it is over.
func is_run_counted(run_seed: int) -> bool:
	_reload()
	return _is_run(COUNTED_RUN, run_seed)


func _is_run(key: String, run_seed: int) -> bool:
	return run_seed != 0 and _config.has_section_key(RUN_SECTION, key) and int(_config.get_value(RUN_SECTION, key)) == run_seed


## The hub entry `id` built to `rank` (never lowered), written at once. Returns false if it could not
## be written or the rank was not one (`SaveMeta.raise_rank`).
func raise_meta_rank(id: StringName, rank: int) -> bool:
	_reload()
	return SaveMeta.raise_rank(_config, id, rank) and _write()


## `id` added to the meta's set `kind` (one of `SaveMeta.SETS`: a deed done, a blueprint found, a
## folk rescued, an islet raised, a codex entry seen, a milestone reached), once, written at once.
## Returns false if it could not be written or the kind was not one.
func add_meta_id(kind: StringName, id: StringName) -> bool:
	_reload()
	return SaveMeta.add_id(_config, kind, id) and _write()


## `id` taken out of the set `kind` of `[meta]` (`SaveMeta.remove_id`: a pact turned off, MP13b) and
## written at once. False when it was not there, or could not be written.
func remove_meta_id(kind: StringName, id: StringName) -> bool:
	_reload()
	return SaveMeta.remove_id(_config, kind, id) and _write()


## Every part of `meta` added to this save's, as changes (`SaveMeta.add_to`: the Runedust added, ranks
## never lowered, ids once), written at once in one write: a fully unlocked save's (`SaveSlots.
## create_unlocked`). Returns false if it could not be written.
func add_meta(meta: SaveMeta) -> bool:
	_reload()
	meta.add_to(_config)
	return _write()


## How many runs ended on this save, and how many of them were won.
func runs() -> int:
	return int(_config.get_value(STATS_SECTION, RUNS, 0))


func wins() -> int:
	return int(_config.get_value(STATS_SECTION, WINS, 0))


## The most rooms cleared in one run, and where (the run's name for people, as `RunDefinition.
## shown_name`); 0 and "" before any.
func best_rooms() -> int:
	return int(_config.get_value(STATS_SECTION, BEST_ROOMS, 0))


func best_place() -> String:
	return String(_config.get_value(STATS_SECTION, BEST_PLACE, ""))


## When the save was made and last played, in seconds of the Unix time (0: never).
func made_at() -> int:
	return int(_config.get_value(STATS_SECTION, MADE_AT, 0))


func played_at() -> int:
	return int(_config.get_value(STATS_SECTION, PLAYED_AT, 0))


## The seconds this save was played in all (real time, counted by the HUD's save keeper).
func playtime() -> float:
	return float(_config.get_value(STATS_SECTION, PLAYTIME, 0.0))


## `seconds` more played on this save, written at once. Returns false if it could not be written.
func add_playtime(seconds: float) -> bool:
	_reload()
	_config.set_value(STATS_SECTION, PLAYTIME, playtime() + maxf(seconds, 0.0))
	return _write()


## A run on this save ended (the HUD's save keeper, on `run_summary_told`): `place` its name for people, `rooms`
## the rooms it cleared, `victory` whether it was won, `run_seed` its seed (0: not known). Counts it, keeps the best and marks
## the save played now; a run counted already (its saved run gone on with after a stop at its end) is not
## counted again. Returns false if it was not counted, or could not be written.
func record_run(place: String, rooms: int, victory: bool, run_seed: int = 0) -> bool:
	_reload()
	if _is_run(COUNTED_RUN, run_seed):
		return false
	_config.set_value(RUN_SECTION, COUNTED_RUN, run_seed)
	_config.set_value(STATS_SECTION, RUNS, runs() + 1)
	if victory:
		_config.set_value(STATS_SECTION, WINS, wins() + 1)
	if rooms > best_rooms() or (rooms == best_rooms() and best_place() == ""):
		_config.set_value(STATS_SECTION, BEST_ROOMS, maxi(rooms, 0))
		_config.set_value(STATS_SECTION, BEST_PLACE, place)
	_stamp(PLAYED_AT)
	return _write()


## Mark the save played now (it was chosen to play), and made now if it was never made. Returns
## false if it could not be written.
func touch() -> bool:
	_reload()
	if made_at() == 0:
		_stamp(MADE_AT)
	_stamp(PLAYED_AT)
	return _write()


func _stamp(key: String) -> void:
	_config.set_value(STATS_SECTION, key, int(Time.get_unix_time_from_system()))


func _write() -> bool:
	return path != "" and _config.save(path) == OK


## Read the file again, so a write keeps what another `SaveFile` on the same path saved since. A
## missing file is an empty save (a slot deleted under a held `SaveFile` never comes back with its old
## stats); a broken one changes nothing.
func _reload() -> void:
	var fresh: ConfigFile = ConfigFile.new()
	if path == "":
		if _config == null:
			_config = fresh
	elif not FileAccess.file_exists(path) or fresh.load(path) == OK or _config == null:
		_config = fresh
