class_name SaveSlots
extends RefCounted
## The save slots (the owner's request of 2026-12-04): COUNT saves, each a `SaveFile` of its own under
## `user://` (`path_of`), picked after Play (hud/menus/save_picker). The catalogue: which slots are
## used (`is_used`), what each holds (`summary`, `list`), and making (`create`), opening (`open`) and
## deleting (`delete`) one. The one place a save's path is made (AGENTS.md: files under `user://`
## only, their paths built here).
##
## **The active save** is told by the event `save_slot_chosen(slot)` (core/events; NONE: none, a
## player joining another's game): Flow and Run each open that slot's save (`open`) as theirs, and
## never name the HUD.
##
## **A fully unlocked save** (`create_unlocked`, docs/milestones/meta-progression.md, answer 29): a
## new save with everything of the registry owned (`SaveMeta.everything`), the intro seen, and the
## flag UNLOCKED, so its card says so (`SaveSlotSummary.unlocked`). An ordinary save otherwise.

## How many slots there are.
const COUNT: int = 3
## No slot (`save_slot_chosen`'s "no save").
const NONE: int = -1
## The game's slots' files: PREFIX + the slot's number from 1 + SUFFIX.
const PREFIX: String = "user://save_slot_"
const SUFFIX: String = ".cfg"
## A slot's saved run beside it (`run_of`).
const RUN_SUFFIX: String = ".run"
## The flag of a save made fully unlocked (`create_unlocked`), for its card.
const UNLOCKED: StringName = &"unlocked_save"
## The flag of the intro seen: the same key as Flow's `INTRO_SEEN` (gameplay/flow, which core does not
## name; tests/core/test_save_meta.gd holds them equal), so a fully unlocked save skips the intro.
const INTRO_SEEN: StringName = &"intro_seen"

## The start of this catalogue's paths (a test's own; the game's is PREFIX). Under `user://` only:
## another is refused (empty: no slot has a file, none is made or deleted).
var prefix: String = PREFIX


func _init(at: String = PREFIX) -> void:
	if at.begins_with("user://"):
		prefix = at
	else:
		push_warning("SaveSlots: '%s' is not under user://; no slot is kept." % at)
		prefix = ""


## True for a slot number there is (0 to COUNT - 1).
static func is_slot(slot: int) -> bool:
	return slot >= 0 and slot < COUNT


## The file of slot `slot` ("" for no slot).
func path_of(slot: int) -> String:
	return "%s%d%s" % [prefix, slot + 1, SUFFIX] if is_slot(slot) and prefix != "" else ""


## True when slot `slot` holds a save.
func is_used(slot: int) -> bool:
	return path_of(slot) != "" and FileAccess.file_exists(path_of(slot))


## Slot `slot`'s save (made when used: what `create` wrote), or null for no slot. Opening writes
## nothing.
func open(slot: int) -> SaveFile:
	return SaveFile.new(path_of(slot)) if is_slot(slot) else null


## The file of slot `slot`'s saved run (run saves, docs/milestones/run-saves.md), there or not; null for no
## slot. It goes with the slot: a slot made anew or deleted has none.
func run_of(slot: int) -> RunFile:
	return RunFile.new("%s%d%s" % [prefix, slot + 1, RUN_SUFFIX]) if path_of(slot) != "" else null


## A new save in slot `slot`, written at once (an empty slot's "New game"; a used one is started
## again). Null for no slot or when it could not be written.
func create(slot: int) -> SaveFile:
	if path_of(slot) == "":
		return null
	run_of(slot).delete()
	DirAccess.remove_absolute(path_of(slot))
	var made: SaveFile = SaveFile.new(path_of(slot))
	return made if made.touch() else null


## A new fully unlocked save in slot `slot` (a used one is overwritten), written at once: the meta of
## everything `registry` holds (`SaveMeta.everything`), the intro seen and UNLOCKED. Null for no slot,
## no registry (a save of nothing would not be one), or when it could not be written: then the slot is
## left empty, never a half-made save.
func create_unlocked(slot: int, registry: Object) -> SaveFile:
	if registry == null:
		return null
	var made: SaveFile = create(slot)
	if made == null:
		return null
	var written: bool = made.add_meta(SaveMeta.everything(registry))
	written = made.set_flag(INTRO_SEEN) and written
	written = made.set_flag(UNLOCKED) and written
	if not written:
		delete(slot)
		return null
	return made


## Delete slot `slot`'s save. Returns true if the slot is empty now.
func delete(slot: int) -> bool:
	if not is_slot(slot):
		return false
	if path_of(slot) != "":
		run_of(slot).delete()
	if is_used(slot):
		DirAccess.remove_absolute(path_of(slot))
	return not is_used(slot)


## What slot `slot` holds, for its card.
func summary(slot: int) -> SaveSlotSummary:
	var out: SaveSlotSummary = SaveSlotSummary.new()
	out.slot = slot
	out.used = is_used(slot)
	if out.used:
		var save: SaveFile = open(slot)
		out.runs = save.runs()
		out.wins = save.wins()
		out.best_rooms = save.best_rooms()
		out.best_place = save.best_place()
		out.played_at = save.played_at()
		out.playtime = save.playtime()
		out.unlocked = save.has_flag(UNLOCKED)
	return out


## Every slot's summary, in order.
func list() -> Array[SaveSlotSummary]:
	var out: Array[SaveSlotSummary] = []
	for slot in COUNT:
		out.append(summary(slot))
	return out
