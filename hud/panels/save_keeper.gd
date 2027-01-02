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
##   `shown_name`), once a run (its seed: `SaveFile.record_run`). Not by a machine playing a replay (a joiner, whose save is none anyway; a replay
##   watched).
## - **A run's unlock** is written from `unlock_gained` (the Run area's, open-world OW12:
##   `WorldRules.bosses_unlock`, once every boss of its world is down; no run has one today), heard after the steps:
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
##   machine playing a replay, as the stats: an online guest's own save gains nothing (answer 9). Runedust taken
##   in a run comes as the run's total (`run_runedust_taken`), and the slot is paid what it was not paid of it.
## - **The run in play** (run saves RS5): its keeper (`run_keeper.gd`, made here, beside it) writes it at each
##   new room and takes it away at its end.
## - **The codex** (MP12, docs/milestones/meta-progression.md, "The codex"): its keeper (`codex_keeper.gd`,
##   made here, beside it) is handed the slot's seen ids and milestones as a slot is chosen, and hands
##   back each entry first seen (`entry_seen`: added to the slot's `[meta]` codex set) and each
##   milestone reached (`milestone_reached`: added to its milestones, its Runedust to the balance, as a
##   change). Written by the same rule as the rest: not while a replay plays.
## - **The Runedust balance shown** (MP5d, the hub's counter): `runedust()` reads the slot in play's
##   balance, and `runedust_told(balance)` says it again whenever a change was written or another slot
##   chosen, so the HUD shows the save's own number and never builds a save path.
##
## - **The run's ending seen** (`ENDING_SEEN`, `FAREWELL_SEEN`): asked for and set by the ending's words (`ending/ending_words.gd`).
##
## - **The signs found on the bosses' bars** (docs/milestones/resistances.md): the first hit in a fight that shows what a
##   boss resists or is weak to (`boss_element_struck`) is kept in the slot's `[meta]` boss signs, by the codex's rule (in
##   a run, no dev run, no replay); `boss_signs_known` hands the boss's bar those known already.
##
## Only a used slot is written (a slot deleted meanwhile stays deleted). Added by the HUD (`panels.gd`).

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const CodexKeeperScript := preload("res://hud/panels/codex_keeper.gd")
const RunKeeperScript := preload("res://hud/panels/run_keeper.gd")
const SentHomeScript := preload("res://hud/panels/sent_home.gd")
const PaidBackScript := preload("res://hud/panels/paid_back.gd")
const BossGiftsScript := preload("res://hud/panels/boss_gifts.gd")

## The most one frame adds to the playtime, and the seconds of play written at the latest.
const MAX_FRAME: float = 0.25
const FLUSH_EVERY: float = 300.0
## The registry folder of the run definitions (content/runs).
const RUN_FOLDER: StringName = &"runs"
## The hub's currency (`currency_changed`'s id) the save keeps.
const RUNEDUST: StringName = &"runedust"

## The flag of the run's ending seen: it can be skipped from then on.
const ENDING_SEEN: StringName = &"ending_seen"
## The farewell's, after the wizard's own fall (docs/milestones/wizard-boss.md).
const FAREWELL_SEEN: StringName = &"farewell_seen"

## The slot in play's Runedust balance, said after a change of it was written or a slot was chosen
## (`runedust()`'s number then).
signal runedust_told(balance: int)
## The slot chosen got `amount` Runedust back for what it built and every save has now (`PaidBack`).
signal paid_back(amount: int)

## The services and the slots' catalogue (`bind`; tests give their own).
var events: EventsScript = null
var frames: FramesScript = null
var registry: RegistryScript = null
## The hub's meta as last told.
var _hub_meta: RunMeta = null
var slots: SaveSlots = null
## The codex's keeper (made in `bind`, its child).
var codex: CodexKeeperScript = null
## The keeper of the run in play (made in `bind`, its child).
var run: RunKeeperScript = null

## The slot in play (SaveSlots.NONE: none), the seconds counted and not yet written, and whether the
## window has the focus.
var slot: int = SaveSlots.NONE
var unsaved: float = 0.0
var focused: bool = true
var _sent_home: SentHomeScript = SentHomeScript.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func bind(bus: EventsScript, frames_service: FramesScript, registry_service: RegistryScript, catalogue: SaveSlots = null) -> void:
	events = bus
	frames = frames_service
	registry = registry_service
	slots = catalogue if catalogue != null else SaveSlots.new()
	_bind_codex()
	if run == null:
		run = RunKeeperScript.new()
		run.name = "RunKeeper"
		add_child(run)
		run.taken.connect(_sent_home.mark)
		run.kept.connect(_hang_sent)
	run.bind(events, frames, slots, registry)
	if events == null:
		return
	# Sent by the HUD itself, outside the steps: heard at once.
	ViewLater.hear(events.save_slot_chosen, _on_save_slot_chosen)
	ViewLater.hear(events.run_summary_told, _on_run_summary_told)
	ViewLater.hear(events.unlock_gained, _on_unlock_gained)
	ViewLater.hear(events.deed_done, _on_deed_done)
	ViewLater.hear(events.meta_built, _on_meta_built)
	ViewLater.hear(events.islet_raised, _on_islet_raised)
	ViewLater.hear(events.pact_turned, _on_pact_turned)
	ViewLater.hear(events.perk_turned, _on_perk_turned)
	ViewLater.hear(events.folk_rescued, _on_folk_rescued)
	ViewLater.hear(events.blueprint_kept, _on_blueprint_kept)
	ViewLater.hear(events.staff_sent_home, _on_staff_sent_home)
	ViewLater.hear(events.staff_grown, _on_staff_grown)
	ViewLater.hear(events.find_kept, _on_find_kept)
	ViewLater.hear(events.boss_beaten, _on_boss_beaten)
	ViewLater.hear(events.currency_changed, _on_currency_changed)
	ViewLater.hear(events.run_runedust_taken, _on_run_runedust_taken)
	ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)
	ViewLater.hear(events.hub_meta_told, _on_hub_meta_told)
	ViewLater.hear(events.seat_joined, _on_seat_joined)
	ViewLater.hear(events.boss_element_struck, _on_boss_element_struck)


## The hub's meta was told: where this machine's own save has woken the run's last foe and the party's has not (a guest's:
## the host's save is the one played by), each seat played here says so (`waking_told_requested`).
func _on_hub_meta_told(meta: RunMeta) -> void:
	_hub_meta = meta
	_tell_waking()


## A guest's seat comes after its machine heard the hub's meta.
func _on_seat_joined(_player: int) -> void:
	_tell_waking()


func _tell_waking() -> void:
	if _hub_meta == null or frames == null or registry == null or slots == null:
		return
	var deeds: Array[Resource] = registry.get_all(RegistryScript.META_FOLDER)
	if DeedRule.is_woken(_hub_meta, deeds):
		return
	var own := RunMeta.new()
	for kept: SaveMeta in _own_metas():
		for deed: StringName in kept.ids(SaveMeta.DEEDS):
			own.add(RunMeta.DEEDS, deed)
	if not DeedRule.is_woken(own, deeds):
		return
	var here: int = frames.screen_seats()
	for seat in FramesScript.SEATS:
		if here & (1 << seat) != 0:
			events.waking_told_requested.emit(seat)


## What this machine's own player has kept: the slot in play's meta; with none in play every used slot's (a guest plays
## by no slot, it joins with `SaveSlots.NONE`, and nothing is written to one: any save on its machine will do).
func _own_metas() -> Array[SaveMeta]:
	var metas: Array[SaveMeta] = []
	if slots == null:
		return metas
	for at in SaveSlots.COUNT:
		if (at == slot or not has_slot()) and slots.is_used(at):
			metas.append(slots.open(at).meta())
	return metas


## Make the codex's keeper (once) and hand it the services: the HUD's own where it stands in the game.
func _bind_codex() -> void:
	if codex == null:
		codex = CodexKeeperScript.new()
		codex.name = "CodexKeeper"
		add_child(codex)
		codex.entry_seen.connect(_on_codex_seen)
		codex.milestone_reached.connect(_on_milestone_reached)
	var tree_root: Node = get_tree().root if is_inside_tree() else null
	var actors: CodexKeeperScript.ActorsScript = tree_root.get_node_or_null(^"Actors") as CodexKeeperScript.ActorsScript if tree_root != null else null
	var focus: CodexKeeperScript.UIFocusScript = tree_root.get_node_or_null(^"UIFocus") as CodexKeeperScript.UIFocusScript if tree_root != null else null
	var input: CodexKeeperScript.InputManagerScript = tree_root.get_node_or_null(^"PlayerInput") as CodexKeeperScript.InputManagerScript if tree_root != null else null
	codex.bind(events, frames, registry, actors, focus, input)
	_hand_codex()


## The codex's keeper is handed the slot in play's seen ids and milestones (none with no slot).
func _hand_codex() -> void:
	if codex == null:
		return
	if not has_slot():
		codex.take([] as Array[StringName], [] as Array[StringName], false)
		return
	var kept: SaveMeta = slots.open(slot).meta()
	codex.take(kept.ids(SaveMeta.CODEX_SEEN), kept.ids(SaveMeta.MILESTONES))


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
			_leave_run()


func _on_save_slot_chosen(chosen: int) -> void:
	flush()
	_leave_run()
	slot = chosen if SaveSlots.is_slot(chosen) else SaveSlots.NONE
	run.play_in(slot)
	_hand_codex()
	_give_staffs()
	_pay_back()
	runedust_told.emit(runedust())


## Back to the main menu: nothing is in play until a slot is chosen again.
func _on_main_menu_requested(_player: int) -> void:
	flush()
	_leave_run()
	slot = SaveSlots.NONE
	run.play_in(slot)
	_hand_codex()


func _on_run_summary_told(rows: Array[Dictionary]) -> void:
	if slots == null or not slots.is_used(slot) or rows.is_empty() or (frames != null and frames.is_playing()):
		return
	flush()
	_hang_sent(true)
	var rooms: int = 0
	for row: Dictionary in rows:
		rooms = maxi(rooms, int((row.get("stats", {}) as Dictionary).get("rooms", 0)))
	var run_id: StringName = StringName(rows[0].get("run", &""))
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, run_id) as RunDefinition if registry != null else null
	var place: String = definition.shown_name() if definition != null else String(run_id).capitalize()
	var run_seed: int = int(rows[0].get("seed", 0))
	slots.open(slot).record_run(place, rooms, bool(rows[0].get("victory", false)), run_seed)
	# After it is counted: a stop between the two leaves a saved run that is known to be over.
	run.forget(run_seed)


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


## The pact `pact` was turned on or off (`pact_turned`, MP13b, the owner's "Stay on"): added to or taken
## out of the slot's `[meta]` pacts on, so every later landing has it as it is now.
func _on_pact_turned(pact: StringName, on: bool) -> void:
	if not _writes():
		return
	if on:
		slots.open(slot).add_meta_id(SaveMeta.PACTS_ON, pact)
	else:
		slots.open(slot).remove_meta_id(SaveMeta.PACTS_ON, pact)


## The perk `perk` was set or taken off (`perk_turned`, MP14b, as the pacts): added to or taken out of
## the slot's `[meta]` perks set, so every later landing has it as it is now.
func _on_perk_turned(perk: StringName, on: bool) -> void:
	if not _writes():
		return
	if on:
		slots.open(slot).add_meta_id(SaveMeta.PERKS_ON, perk)
	else:
		slots.open(slot).remove_meta_id(SaveMeta.PERKS_ON, perk)


## The folk `folk` was rescued (`folk_rescued`, MP8): added to the slot's `[meta]` folk (once).
func _on_folk_rescued(_seat: int, folk: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.FOLK, folk)


## The blueprint of `item` was kept (`blueprint_kept`, MP9): added to the slot's `[meta]` blueprints
## (once), so the blueprint table lists it.
func _on_blueprint_kept(_seat: int, item: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.BLUEPRINTS, item)


## A staff was sent home (`staff_sent_home`, kept staffs KS3): it hangs on the slot's rack, in the place of `instead`, once
## the run's file holds the run without it or the run is over, however it ends (`SentHome`). A dev run keeps none, as the
## codex: the developer menu gives any staff.
func _on_staff_sent_home(_seat: int, staff: KeptStaff, instead: KeptStaff, _at: Vector2) -> void:
	if codex != null and codex.records() and _writes():
		_sent_home.add(staff, instead)


## A staff on the rack was grown in the hub, or made as it was found (`staff_grown`, kept staffs KS6).
func _on_staff_grown(_peg: int, staff: KeptStaff) -> void:
	if _writes() and slots.open(slot).rehang_staff(staff):
		runedust_told.emit(runedust())


func _hang_sent(all: bool = false) -> void:
	if not _sent_home.is_empty() and slots != null and slots.is_used(slot):
		_sent_home.hang_on(slots.open(slot), all)


## The run in play is left. With a file it goes on from its last new room, where what was sent home since is in hand again;
## one with none never does, so its staffs hang now.
func _leave_run() -> void:
	if run != null:
		run.flush()
		if not run.is_kept():
			_hang_sent(true)
	_sent_home.clear()


## A boss fell (`boss_beaten`, kept staffs KS5): counted on the slot with the Heartwood it left, once a run.
func _on_boss_beaten(run_seed: int, boss: StringName, before: int, heartwood: int, _at: Vector2) -> void:
	if _writes():
		slots.open(slot).beat_boss(run_seed, boss, heartwood, before)
		_give_staffs()


## The staffs the bosses beaten on the slot give hang on its rack (`BossGifts`); each new one is told (`staff_given`). As a
## slot is chosen too: a save that beat them before they gave any gets them so.
func _give_staffs() -> void:
	if not _writes():
		return
	for staff: KeptStaff in BossGiftsScript.hang_on(slots.open(slot), registry):
		events.staff_given.emit(staff)


## What the slot chosen built at the blueprint table and every save has now is paid back.
func _pay_back() -> void:
	if not _writes():
		return
	var back: int = PaidBackScript.settle(slots.open(slot), registry)
	if back > 0:
		paid_back.emit(back)


## The staff `staff`, behind a deed, lay in a chest (`find_kept`): added to the slot's `[meta]` finds (once).
func _on_find_kept(staff: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.FINDS, staff)


## The hub's currency `currency` changed by `amount` (`currency_changed`): Runedust's change added to
## the slot's balance; another currency is none the save keeps.
func _on_currency_changed(currency: StringName, amount: int) -> void:
	if currency == RUNEDUST and amount != 0 and _writes():
		slots.open(slot).add_runedust(amount)
		runedust_told.emit(runedust())


## The run of seed `run_seed` took `total` Runedust so far (`run_runedust_taken`).
func _on_run_runedust_taken(run_seed: int, total: int) -> void:
	if _writes() and slots.open(slot).pay_run(run_seed, total):
		runedust_told.emit(runedust())


## The codex's keeper saw entry `id` first (`codex_seen`): added to the slot's `[meta]` codex set (once).
func _on_codex_seen(id: StringName) -> void:
	if _writes():
		slots.open(slot).add_meta_id(SaveMeta.CODEX_SEEN, id)


## A hit showed what the enemy `foe` resists or is weak to (`boss_element_struck`): its sign kept, once.
func _on_boss_element_struck(_actor: int, foe: StringName, element: StringName) -> void:
	var id: StringName = SaveMeta.boss_sign(foe, element)
	if codex != null and codex.records() and _writes() and not slots.open(slot).meta().has(SaveMeta.BOSS_SIGNS, id):
		slots.open(slot).add_meta_id(SaveMeta.BOSS_SIGNS, id)


## Which of the enemy `foe`'s signs this machine's player has found out before (a bit an element, by
## `ActorStats.ELEMENTS`' place), for the boss's bar.
func boss_signs_known(foe: StringName) -> int:
	var bits: int = 0
	for kept: SaveMeta in _own_metas():
		for at in ActorStats.ELEMENTS.size():
			if kept.has(SaveMeta.BOSS_SIGNS, SaveMeta.boss_sign(foe, ActorStats.ELEMENTS[at])):
				bits |= 1 << at
	return bits


## The codex's keeper reached milestone `id`, paying `amount` Runedust: the milestone kept (once) and
## the Runedust added to the slot's balance, as a change; a milestone kept already pays nothing again.
func _on_milestone_reached(id: StringName, amount: int) -> void:
	if not _writes():
		return
	var save: SaveFile = slots.open(slot)
	if save.meta().has(SaveMeta.MILESTONES, id):
		return
	save.add_meta_id(SaveMeta.MILESTONES, id)
	if amount != 0:
		save.add_runedust(amount)
		runedust_told.emit(runedust())


## What the slot in play keeps across runs, as it is now (null with no used slot in play).
func meta() -> SaveMeta:
	return slots.open(slot).meta() if has_slot() else null


## The slot in play's Runedust balance (0 with no used slot in play).
func runedust() -> int:
	if slots == null or not slots.is_used(slot):
		return 0
	return slots.open(slot).meta().runedust


## Whether the slot in play has seen the run's ending (or its `farewell`), and that it has now (`ending/ending_words.gd`).
func was_ending_seen(farewell: bool) -> bool:
	return has_slot() and slots.open(slot).has_flag(FAREWELL_SEEN if farewell else ENDING_SEEN)


func keep_ending_seen(farewell: bool) -> void:
	_on_unlock_gained(FAREWELL_SEEN if farewell else ENDING_SEEN)


## Whether a used slot is in play (the hub's counter shows only then).
func has_slot() -> bool:
	return slots != null and slots.is_used(slot)


## Whether this machine writes what the game tells now: a used slot in play, and no replay playing.
func _writes() -> bool:
	return slots != null and slots.is_used(slot) and not (frames != null and frames.is_playing())
