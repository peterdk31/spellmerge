extends Node
## The save keeper (save slots, the owner's decisions of 2026-12-04): the view's side of this machine's
## save, the slot chosen last (`save_slot_chosen`, a `SaveFile` from `SaveSlots`, core/save). It
## counts the **playtime** and writes a run's **stats**, so no file is written in the tick's steps
## and no real time reaches the simulation:
##
## - **Playtime** is real time: counted while a slot is in play (from its choice to the main menu, in
##   the hub and in runs), never while the game is paused (this node is pausable: the pause menu and
##   the intro pause the tree) nor while the window has lost the focus; one frame adds at most
##   MAX_FRAME. It is written at a few moments (`flush`): a run's end, back to the main menu, another
##   slot chosen, the game closing, and every FLUSH_EVERY seconds of play, never every frame.
## - **A run's stats** are written from `run_summary_told`, heard after the steps (`ViewLater`): one run
##   more, won or not, the most rooms a seat cleared and the run's name (its definition's
##   `shown_name`). Not by a machine playing a replay (a joiner, whose save is none anyway; a replay
##   watched).
## - **A run's unlock** is written from `unlock_gained` (the Run area's, open-world OW12, decision 18:
##   the crypt's `world_lower_vaults` once both bosses of its world are down), heard after the steps:
##   the flag set on the slot in play, which the next run's start reads (`Run.unlocks_now`). Not by a
##   machine playing a replay, as the stats.
## - **The meta progression's changes** (meta progression MP5; docs/milestones/meta-progression.md,
##   "One writer: the save keeper"), heard after the steps from Progression: a deed done
##   (`deed_done`) added to the slot's `[meta]` deeds, a hub entry built (`meta_built`, MP6: a boon
##   bought at its place) raised to its rank, an islet raised (`islet_raised`, MP7) added to its
##   islets, a folk rescued (`folk_rescued`, MP8: kept at once, whatever the run's end) to its folk, a blueprint
##   kept (`blueprint_kept`, MP9: at once, whatever the run's end) to its blueprints, and a change of Runedust (`currency_changed`
##   of `&"runedust"`) added to its balance. Always **as a change, never a total**
##   (`SaveFile.add_meta_id`, `raise_meta_rank`, `add_runedust`), so nothing written meanwhile is overwritten. Not by a
##   machine playing a replay, as the stats: an online guest's own save gains nothing (answer 9).
## - **The Runedust balance shown** (MP5d, the hub's counter): `runedust()` reads the slot in play's
##   balance, and `runedust_told(balance)` says it again whenever a change was written or another slot
##   chosen, so the HUD shows the save's own number and never builds a save path.
##
## Only a used slot is written (a slot deleted meanwhile stays deleted). Added by the HUD (`panels.gd`).

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## The most one frame adds to the playtime, and the seconds of play written at the latest.
const MAX_FRAME: float = 0.25
const FLUSH_EVERY: float = 300.0
## The registry folder of the run definitions (content/runs).
const RUN_FOLDER: StringName = &"runs"
## The hub's currency (`currency_changed`'s id) the save keeps.
const RUNEDUST: StringName = &"runedust"

## The slot in play's Runedust balance, said after a change of it was written or a slot was chosen
## (`runedust()`'s number then).
signal runedust_told(balance: int)

## The services and the slots' catalogue (`bind`; tests give their own).
var events: EventsScript = null
var frames: FramesScript = null
var registry: RegistryScript = null
var slots: SaveSlots = null

## The slot in play (SaveSlots.NONE: none), the seconds counted and not yet written, and whether the
## window has the focus.
var slot: int = SaveSlots.NONE
var unsaved: float = 0.0
var focused: bool = true


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func bind(bus: EventsScript, frames_service: FramesScript, registry_service: RegistryScript, catalogue: SaveSlots = null) -> void:
	events = bus
	frames = frames_service
	registry = registry_service
	slots = catalogue if catalogue != null else SaveSlots.new()
	if events == null:
		return
	# Sent by the HUD itself, outside the steps: heard at once.
	ViewLater.hear(events.save_slot_chosen, _on_save_slot_chosen)
	ViewLater.hear(events.run_summary_told, _on_run_summary_told)
	ViewLater.hear(events.unlock_gained, _on_unlock_gained)
	ViewLater.hear(events.deed_done, _on_deed_done)
	ViewLater.hear(events.meta_built, _on_meta_built)
	ViewLater.hear(events.islet_raised, _on_islet_raised)
	ViewLater.hear(events.folk_rescued, _on_folk_rescued)
	ViewLater.hear(events.blueprint_kept, _on_blueprint_kept)
	ViewLater.hear(events.currency_changed, _on_currency_changed)
	ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)


func _process(delta: float) -> void:
	if slot == SaveSlots.NONE or not focused:
		return
	unsaved += minf(delta, MAX_FRAME)
	if unsaved >= FLUSH_EVERY:
		flush()


## Write the playtime counted so far to the slot in play.
func flush() -> void:
	if unsaved > 0.0 and slots != null and slots.is_used(slot):
		slots.open(slot).add_playtime(unsaved)
	unsaved = 0.0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			focused = true
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE:
			flush()


func _on_save_slot_chosen(chosen: int) -> void:
	flush()
	slot = chosen if SaveSlots.is_slot(chosen) else SaveSlots.NONE
	runedust_told.emit(runedust())


## Back to the main menu: nothing is in play until a slot is chosen again.
func _on_main_menu_requested(_player: int) -> void:
	flush()
	slot = SaveSlots.NONE


func _on_run_summary_told(rows: Array[Dictionary]) -> void:
	if slots == null or not slots.is_used(slot) or rows.is_empty() or (frames != null and frames.is_playing()):
		return
	flush()
	var rooms: int = 0
	for row: Dictionary in rows:
		rooms = maxi(rooms, int((row.get("stats", {}) as Dictionary).get("rooms", 0)))
	var run_id: StringName = StringName(rows[0].get("run", &""))
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, run_id) as RunDefinition if registry != null else null
	var place: String = definition.shown_name() if definition != null else String(run_id).capitalize()
	slots.open(slot).record_run(place, rooms, bool(rows[0].get("victory", false)))


## A run earned save flag `flag` (`unlock_gained`): set on the slot in play, once (a flag set already
## stays as it is).
func _on_unlock_gained(flag: StringName) -> void:
	if not _writes():
		return
	var save: SaveFile = slots.open(slot)
	if not save.has_flag(flag):
		save.set_flag(flag)


## A run did the deed `deed` (`deed_done`): added to the slot's `[meta]` deeds (one done already stays).
func _on_deed_done(deed: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.DEEDS, deed)


## A hub entry `entry` was built to `rank` (`meta_built`): the slot's rank raised to it (never lowered).
func _on_meta_built(entry: StringName, rank: int) -> void:
	if _writes():
		slots.open(slot).raise_meta_rank(entry, rank)


## The islet `islet` was raised (`islet_raised`, MP7): added to the slot's `[meta]` islets (once).
func _on_islet_raised(islet: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.ISLETS, islet)


## The folk `folk` was rescued (`folk_rescued`, MP8): added to the slot's `[meta]` folk (once).
func _on_folk_rescued(_seat: int, folk: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.FOLK, folk)


## The blueprint of `item` was kept (`blueprint_kept`, MP9): added to the slot's `[meta]` blueprints
## (once), so the blueprint table lists it.
func _on_blueprint_kept(_seat: int, item: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.BLUEPRINTS, item)


## The hub's currency `currency` changed by `amount` (`currency_changed`): Runedust's change added to
## the slot's balance; another currency is none the save keeps.
func _on_currency_changed(currency: StringName, amount: int) -> void:
	if currency == RUNEDUST and amount != 0 and _writes():
		slots.open(slot).add_runedust(amount)
		runedust_told.emit(runedust())


## The slot in play's Runedust balance (0 with no used slot in play).
func runedust() -> int:
	if slots == null or not slots.is_used(slot):
		return 0
	return slots.open(slot).meta().runedust


## Whether a used slot is in play (the hub's counter shows only then).
func has_slot() -> bool:
	return slots != null and slots.is_used(slot)


## Whether this machine writes what the game tells now: a used slot in play, and no replay playing.
func _writes() -> bool:
	return slots != null and slots.is_used(slot) and not (frames != null and frames.is_playing())
