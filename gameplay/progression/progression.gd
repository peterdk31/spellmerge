extends Node
## Progression (autoload `Progression`; docs/milestones/meta-progression.md, phase MP, from MP5): the
## owner of the hub's meta progression and of what a run does for it. Two parts, one lifetime each,
## both its state (hashed, saved in snapshots with no code of their own), renewed at every run's start:
##
## - **The hub's ledger** (`ledger`, `MetaLedger`, meta_ledger.gd): the meta the hub plays by, the run's
##   start's (`Sim.meta`) until a change copies it, and held on the frames service for the next circle
##   run after a tick that changed it (its step, `Tick.STEPS` "Progression"). From MP6, the hub's
##   places change it.
## - **The run's facts** (`facts`, `RunFacts`, run_facts.gd): what the run did that a deed asks, counted
##   from the events it hears (`run_begun`, `room_cleared`, `room_fight_begun`, `enemy_died`, `burst_paid`,
##   `reaction_triggered`, `player_downed`, `actor_hurt`), and the Runedust it took (`dust_taken`, MP5b).
##
## **A dev run** (the owner's answer 18; the orchestrator's decision of 2026-12-16): any dev command
## since the hub's landing (`DEV_COMMANDS`: the developer menu's gifts and spawns, the hub's cheat code;
## never a teleport from the Y map, which is every player's; heard as the commands they are, at their tick) marks the next run of rooms
## a dev run, and one in a run marks that run. `dev_landing` keeps the mark through the run's start
## from the circle (`RUN_KEEPS`) and a run's start (`hub_requested`, `play_requested`: a new
## recording, the hub's landing) ends it, so a replay starts as its recording did. Progression alone
## owns it: as the run begins, or at the command in a run, it tells the run (`dev_run_marked`), which
## Rewards hears and offers no Runedust; a dev run does no deeds and counts no Runedust.
##
## **Runedust** (MP5b): a pile a seat took in a run (`dust_taken`, Rewards') is the save's at once: told
## to the save keeper as the run's total (`run_runedust_taken(run_seed, total)`), so a run lost or quit keeps
## it (the owner's answers 17, 27); counted for the run's line. Never in a dev run.
##
## **A blueprint kept** (MP9, "Blueprints"): a blueprint a seat took off the floor in a run of rooms
## (`blueprint_taken`, Rewards') is the save's at once, run won, lost or quit: told as
## `blueprint_kept(seat, id)` for the save keeper (the blueprint table lists it from the next landing),
## and counted for the run's line (its finds). Never in a dev run (Rewards lays none there either).
##
## **The seats' builds** (MP9, the deed fact `distinct_builds`): each seat's starter pick heard in the
## hub (`starter_picked`, Flow's; `picks`, kept through the run's start from the circle), and at a run's
## first step the build each seat with a wizard began on (its pick, else the Armory's first, the build a
## seat with no pick wears) counted once (`RunFacts.builds_began`).
##
## **A folk rescued** (MP8, "Hub folk and islets"): a folk freed from its cage in a run of rooms
## (`folk_freed`, Run's: a seat's spell broke it) is the save's at once, run won, lost or quit: told
## as `folk_rescued(seat, id)` for the save keeper, so the next landing has its islet ready. Never in a
## dev run (the cage still opens; nothing is kept).
##
## **Deeds** (`DeedRule`, content/meta/deeds): at the run's end (`run_ended`, once a run), every deed
## the run's meta has not done (`RunMeta.DEEDS`) whose conditions all hold is told done
## (`deed_done(id)`, in id order), unless the run is a dev run; then the run's line is told
## (`meta_told`: the Runedust taken, the deeds done, the finds) for the run-end screen. A run left before
## its end (a quit to the main menu: the next run's start renews it unended) tells its line too, its
## Runedust and no deeds (deeds are checked at a run's end only). Nothing here
## writes the save: the save keeper (hud/panels/save_keeper.gd) hears these after the steps and writes
## them as changes, never totals, and never while a replay plays.
##
## **The hub's places** (MP6; docs/milestones/meta-progression.md, "The hub's places"): the one place
## command (`place_act_requested(seat, place, row, arg)`, any seat's, a guest's online too: answer 10)
## is applied as it is heard, at its tick's start in seat order: the row is found among the registry's
## (`PlaceRow.find`), its `apply` acts on a copy of the hub's meta now, and a done act's copy becomes the
## ledger's (`MetaLedger.take`), held for the next circle run at the step. What it changed is told from
## the meta before and after, so a row knows no event: each entry built higher `meta_built(id, rank)`,
## the Runedust spent `currency_changed(&"runedust", -cost)` and each islet raised `islet_raised(id)`
## (MP7: an `IsletBase` row at its coast socket), for the save keeper; the seat is told
## `place_act_done` (why not, if refused: the lower seat's first, so a second buying the last rank in
## the same tick is refused). Never in a run of rooms (its facts counting). The hub's meta is told to
## the view (`hub_meta_told`, a copy) at a run's first step, after each change and after a restore.
##
## **Pacts** (MP13; "Pacts"): a pact is a row of the pact stone (`PactBase`, content/pacts), so buying
## one and turning it on or off are the one place command like any other act (a pact bought is built at
## rank 1, told `meta_built`; the pacts on are the hub's meta's `RunMeta.PACTS_ON`, the last change
## winning, two seats in one tick in seat order). The pacts on are told to the view (`pacts_changed`,
## their ids) at a run's first step, whenever they change and after a restore, for the circle's line.
## The run from the circle takes them with the hub's meta (`Frames.hold_meta`): stepping in is each
## player's consent. Each pact turned on or off is told `pact_turned(id, on)` for the save keeper, which
## keeps the pacts on in the save (MP13b, the owner's "Stay on"), so a landing's meta (the save's) has
## them on again and the circle's line says so. The hub's wizards stand as the run will start them: a
## pact on at the landing is in the hub's ruling, and one turned on or off there is applied at once by
## Player (`pact_turned`), as a tome rank is.
##
## **Perks** (MP14; "Perks: unlocks in groups"): a perk is a row of the perk satchel (`PerkRow`, made by
## `PerkSatchel` from content/perks), so buying one and setting it or taking it off are the one place
## command like any other act (a perk bought is built at rank 1, told `meta_built`, and set; the perks
## set are the hub's meta's `RunMeta.PERKS_ON`, one a group, the last change winning, two seats in one
## tick in seat order). The perks set are told to the view (`perks_changed`, their ids) as the pacts are.
## Each perk set or taken off is told `perk_turned(id, on)` for the save keeper, which keeps the perks
## set in the save (MP14b, as the pacts), so a landing's meta (the save's) has them set again.
##
## Areas never call each other: Progression knows the run by these events only, and nobody calls it.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## Not state: the services, and the deeds the content has (`deeds`, by id; read from the registry once).
## `_meta_told`: whether the hub's meta was told to the view since the run's start or a restore;
## `_pacts_told`: the pacts on told with it last (`pacts_changed`); `_perks_told`: the perks set told
## with it last (`perks_changed`).
const DERIVED: Array[StringName] = [&"events", &"registry", &"frames", &"actors", &"deeds", &"_meta_told", &"_pacts_told", &"_perks_told"]
## Kept through a run's start (core/sim/sim_fresh.gd): the dev mark since the hub's landing, which the
## run from the circle takes; a run's start event (`STARTS`) ends it.
const RUN_KEEPS: Array[StringName] = [&"dev_landing", &"picks"]
## The commands that make a run a dev run (the owner's answer 18; the orchestrator's decision of
## 2026-12-16: the hub's cheats too). Not `map_teleport_requested`: the map's teleport is every player's (the owner,
## 2026-11-19), and a run in which somebody teleports pays and does its deeds as any other.
const DEV_COMMANDS: Array[StringName] = [&"dev_give_requested", &"dev_spawn_requested", &"dev_run_requested", &"all_cards_requested"]
## The events that start a run (a new recording: the hub's landing; `Replay.STARTS`).
const STARTS: Array[StringName] = [&"hub_requested", &"play_requested", &"run_continue_requested"]
## The hub's currency a pile of Runedust adds to (`currency_changed`).
const RUNEDUST: StringName = &"runedust"

## The services. Only tests set these, before adding the node; otherwise the autoloads.
var events: EventsScript = null
var registry: RegistryScript = null
var frames: FramesScript = null
var actors: ActorsScript = null
## Every deed the content has, in id order (from the registry's `meta` folder as it joins; a test
## sets its own).
var deeds: Array[DeedRule] = []

## A saved run keeps (`RunKeep`, the record `RECORD`) its facts and the builds picked. The hub's own is no
## run's.
const RECORD: StringName = &"progression"
const SAVED: Array[StringName] = [&"facts", &"picks"]
const ANEW: Array[StringName] = [&"ledger", &"dev_landing"]

## The hub's ledger.
var ledger: MetaLedger = MetaLedger.new()
## The run's facts.
var facts: RunFacts = RunFacts.new()
## Whether a dev command was applied since the hub's landing (kept through a run's start).
var dev_landing: bool = false
## By seat: its starter pick as the hub last told it (`&""`: none, the default build; kept through a
## run's start).
var picks: Array[StringName] = [&"", &"", &"", &""]
## Whether the hub's meta was told to the view (`hub_meta_told`) since the run's start or a restore.
var _meta_told: bool = false
## The pacts on as last told to the view (`pacts_changed`).
var _pacts_told: Array[StringName] = []
## The perks set as last told to the view (`perks_changed`).
var _perks_told: Array[StringName] = []


func _ready() -> void:
	SimArea.join(self, &"Progression").steps(&"Progression", step).renewed_by(begin_run)
	if events == null:
		events = EventBus.of(self)
	if registry == null:
		registry = get_node_or_null(^"/root/Registry") as RegistryScript
	if frames == null:
		frames = get_node_or_null(^"/root/Frames") as FramesScript
	if actors == null:
		actors = get_node_or_null(^"/root/Actors") as ActorsScript
	if deeds.is_empty():
		deeds = deeds_of(registry)
	if events == null:
		push_warning("Progression: the Events autoload is missing, so no deed is ever done.")
		return
	events.run_begun.connect(_on_run_begun)
	events.run_ended.connect(_on_run_ended)
	events.room_cleared.connect(_on_room_cleared)
	events.room_fight_begun.connect(_on_room_fight_begun)
	events.actor_hurt.connect(_on_actor_hurt)
	events.enemy_died.connect(_on_enemy_died)
	events.burst_paid.connect(_on_burst_paid)
	events.reaction_triggered.connect(_on_reaction_triggered)
	events.player_downed.connect(_on_player_downed)
	events.dust_taken.connect(_on_dust_taken)
	events.folk_freed.connect(_on_folk_freed)
	events.blueprint_taken.connect(_on_blueprint_taken)
	events.find_laid.connect(_on_find_laid)
	events.starter_picked.connect(_on_starter_picked)
	events.run_checkpoint_asked.connect(_on_run_checkpoint_asked)
	events.run_checkpoint_given.connect(_on_run_checkpoint_given)
	events.run_checkpoint_tried.connect(_on_run_checkpoint_tried)
	for start: StringName in STARTS:
		events.connect(start, _on_run_start)
	for command: StringName in DEV_COMMANDS:
		events.listen(command, _on_dev_command)
	events.listen(&"place_act_requested", _on_place_act_requested)
	events.listen(&"waking_told_requested", _on_waking_told_requested)
	events.seat_left.connect(_on_seat_left)


## Seat `player`'s own save has woken a run's last foe (in the hub alone: a run keeps what it began with).
func _on_waking_told_requested(player: int) -> void:
	if not facts.counting():
		_wake(player, true)


## Whoever leaves takes that along, out of a run too: the next one is another party's.
func _on_seat_left(player: int) -> void:
	_wake(player, false)


func _wake(player: int, woken: bool) -> void:
	if player < 0 or player >= picks.size():
		return
	var sim: Sim = Sim.found(self)
	var was: int = hub_meta().waking
	var now: int = was | 1 << player if woken else was & ~(1 << player)
	if now != was:
		ledger.changing(sim.meta if sim != null else null).waking = now


## The deeds `from` holds (its `meta` folder's `DeedRule`s), in id order, each checked against the
## run's facts (a condition on a fact that is not one is warned of, and never holds).
static func deeds_of(from: RegistryScript) -> Array[DeedRule]:
	var found: Array[DeedRule] = []
	if from == null:
		return found
	for resource: Resource in from.get_all(RegistryScript.META_FOLDER):
		var deed := resource as DeedRule
		if deed == null:
			continue
		for problem: String in RunFacts.problems_of(deed):
			push_warning("Progression: %s" % problem)
		found.append(deed)
	found.sort_custom(func(a: DeedRule, b: DeedRule) -> bool: return String(a.id) < String(b.id))
	return found


## A run's start (the hub's too): the ledger unchanged (the run's meta), the facts from nothing (the
## dev mark since the hub's landing kept). A run of rooms left unended (a quit) that took Runedust
## tells its line first.
func begin_run() -> void:
	if facts.counting() and (_dust_counted() > 0 or _heartwood_counted() > 0 or not _finds().is_empty()) and events != null:
		events.meta_told.emit(_dust_counted(), [] as Array[StringName], _finds(), _heartwood_counted())
	SimFresh.renew(self)
	_meta_told = false


## The tick's step: a change of the ledger this tick held for the next run, and the hub's meta told to
## the view when it changed or was not told yet.
func step(_delta: float) -> void:
	if facts.counting() and not facts.builds_counted:
		facts.builds_began(_builds_now())
	var changed: bool = ledger.due
	ledger.hold_if_due(frames)
	if changed or not _meta_told:
		_tell_meta()


## After a snapshot is restored: the ledger held again if it was changed (the frames service keeps
## no snapshot of what it holds), and the hub's meta told again at the next step.
func rebuild_derived() -> void:
	ledger.hold_again(frames)
	_meta_told = false


## The hub's meta now (the run's start's until a change): never null.
func hub_meta() -> RunMeta:
	var sim: Sim = Sim.found(self)
	var now: RunMeta = ledger.now(sim.meta if sim != null else null)
	return now if now != null else RunMeta.new()


## The hub's meta told to the view (`hub_meta_told`), and its pacts on (`pacts_changed`) and perks set
## (`perks_changed`) each when they changed or were not told since the run's start or a restore.
func _tell_meta() -> void:
	var told: bool = _meta_told
	_meta_told = true
	if events == null:
		return
	var meta: RunMeta = hub_meta()
	events.hub_meta_told.emit(meta.copy())
	var on: Array[StringName] = meta.ids(RunMeta.PACTS_ON)
	if not told or on != _pacts_told:
		_pacts_told = on
		events.pacts_changed.emit(on.duplicate())
	# Only the perks in force (the registry's, set and unlocked), as the run's pool plays them.
	var perks: Array[StringName] = []
	for id: StringName in meta.ids(RunMeta.PERKS_ON):
		var perk := registry.get_resource(PerkBase.FOLDER, id) as PerkBase if registry != null else null
		if perk != null and perk.is_set(meta):
			perks.append(id)
	if not told or perks != _perks_told:
		_perks_told = perks
		events.perks_changed.emit(perks.duplicate())


## Seat `player` acts on row `row` of the hub place `place` with `arg` (the one place command): applied
## now (`act`), the seat told how it went.
func _on_place_act_requested(player: int, place: StringName, row: StringName, arg: int) -> void:
	var why: String = act(place, row, arg)
	if events != null:
		events.place_act_done.emit(player, place, row, why)


## Act on row `row_id` of `place` with `arg`: "" when done (the ledger changed and what changed told),
## else why not, nothing changed.
func act(place: StringName, row_id: StringName, arg: int) -> String:
	if facts.counting():
		return "Only in the hub"
	var row: PlaceRow = PlaceRow.find(registry, place, row_id)
	if row == null:
		return "Nothing to do here"
	var before: RunMeta = hub_meta()
	var after: RunMeta = before.copy()
	var why: String = row.apply(after, arg)
	if why != "":
		return why
	ledger.take(after)
	_tell_changes(before, after)
	return ""


## Tell what an act changed from `before` to `after`: each entry built higher (`meta_built`, in id
## order), the Runedust's change (`currency_changed`), for the save keeper, and each islet raised
## (`islet_raised`, in id order; MP7), for the save keeper and the hub's layout.
func _tell_changes(before: RunMeta, after: RunMeta) -> void:
	if events == null:
		return
	var was: Dictionary[StringName, int] = before.built()
	var now: Dictionary[StringName, int] = after.built()
	for id: StringName in now:
		if now[id] > int(was.get(id, 0)):
			events.meta_built.emit(id, now[id])
	if after.runedust != before.runedust:
		events.currency_changed.emit(RUNEDUST, after.runedust - before.runedust)
	# Each staff on the rack grown, or as found again (kept staffs KS6): the Heartwood goes with it, in one write.
	for peg in mini(before.rack.size(), after.rack.size()):
		if not after.rack[peg].equals(before.rack[peg]):
			events.staff_grown.emit(peg, after.rack[peg])
	for id: StringName in after.ids(RunMeta.ISLETS):
		if not before.has(RunMeta.ISLETS, id):
			events.islet_raised.emit(id)
	# Each pact turned on or off (MP13b), in id order, for the save keeper: the save remembers them.
	for id: StringName in after.ids(RunMeta.PACTS_ON):
		if not before.has(RunMeta.PACTS_ON, id):
			events.pact_turned.emit(id, true)
	for id: StringName in before.ids(RunMeta.PACTS_ON):
		if not after.has(RunMeta.PACTS_ON, id):
			events.pact_turned.emit(id, false)
	# Each perk set or taken off (MP14b), in id order, for the save keeper: the save remembers them.
	for id: StringName in after.ids(RunMeta.PERKS_ON):
		if not before.has(RunMeta.PERKS_ON, id):
			events.perk_turned.emit(id, true)
	for id: StringName in before.ids(RunMeta.PERKS_ON):
		if not after.has(RunMeta.PERKS_ON, id):
			events.perk_turned.emit(id, false)


## A run of rooms begins (Flow) for `players` seats: its facts count from now.
func _on_run_begun(_run_id: StringName, players: int) -> void:
	facts.begin(players, Sim.found(self).meta.ids(RunMeta.PACTS_ON).size())
	if dev_landing:
		_mark_dev()


## A new room is entered: the run's facts, for a save.
func _on_run_checkpoint_asked(checkpoint: RunCheckpoint) -> void:
	checkpoint.take(RECORD, self)


## Whether a saved run's record can be read, before it is started.
func _on_run_checkpoint_tried(checkpoint: RunCheckpoint) -> void:
	checkpoint.try_on(RECORD, self)


## A saved run goes on with the facts it had (a dev run stays one).
func _on_run_checkpoint_given(checkpoint: RunCheckpoint) -> void:
	checkpoint.give_back(RECORD, self)
	if checkpoint.moved:
		facts.leave_map()
	if facts.dev:
		events.dev_run_marked.emit()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "" if picks.size() == 4 else "not a pick for each player"


## The run is over (`run_ended`, once a run): its facts end, the deeds it did are told, then its line.
func _on_run_ended(victory: bool) -> void:
	if not facts.counting():
		return
	facts.finish(victory)
	var done: Array[StringName] = deeds_done(facts, Sim.found(self).meta, deeds)
	for id: StringName in done:
		events.deed_done.emit(id)
	events.meta_told.emit(_dust_counted(), done, _finds(), _heartwood_counted())


## The deeds of `all` that `facts` did and `meta` has not done, in their order; none for a dev run.
static func deeds_done(run: RunFacts, meta: RunMeta, all: Array[DeedRule]) -> Array[StringName]:
	var done: Array[StringName] = []
	if run == null or run.dev:
		return done
	for deed: DeedRule in all:
		if deed == null or done.has(deed.id) or (meta != null and meta.has(RunMeta.DEEDS, deed.id)):
			continue
		if run.meets(deed):
			done.append(deed.id)
	return done


func _on_room_cleared(_room_id: StringName, room: int) -> void:
	facts.room_cleared(room)


## A boss downed (its enemy data says `boss`), by its enemy id, in its home room's fight; one whose pieces
## or partners fight on (`Actor.bursting`), as the last of them falls (`burst_paid`).
func _on_enemy_died(_killer: int, enemy: Node, position: Vector2, _shot: int) -> void:
	var body := enemy as Actor
	if body == null or body.data == null or not body.data.boss:
		return
	if body.bursting:
		facts.boss_fell(body.id, body.home_room)
	else:
		facts.boss_down(body.data.id, body.home_room)
		_tell_beaten(body.data, position)


func _on_burst_paid(actor: int, data: EnemyBase, _killer: int, position: Vector2) -> void:
	if data == null or not data.boss or not facts.lines_on.has(actor):
		return
	facts.line_down(actor, data.id)
	_tell_beaten(data, position)


## The boss `data` was downed at `at`: told the first time in the run (`boss_beaten`), with the Heartwood it leaves a save
## that had beaten it before, at the pacts' share as Runedust is. Never in a dev run.
func _tell_beaten(data: EnemyBase, at: Vector2) -> void:
	if not facts.counting() or facts.dev or facts.value(RunFacts.BOSSES_DOWN, data.id) != 1:
		return
	var sim: Sim = Sim.found(self)
	var before: int = sim.meta.beaten_of(data.id) if sim.meta != null else 0
	var left: int = MetaRules.dropped_pile(data.heartwood, DustSection.shares_of(sim.meta_ruling)) if before > 0 else 0
	facts.heartwood += left
	events.boss_beaten.emit(sim.run_seed, data.id, before, left, at)


## A room's fight began (Flow's): a hit a seat's wizard takes until it is cleared marks it (MP13b).
func _on_room_fight_begun(room: int, _seats: PackedInt32Array) -> void:
	facts.fight_begun(room)


## An actor took a hit (Combat's): a seat's own wizard's marks every fight going on (MP13b, the owner's
## "No damage vs boss"; a body a seat drives is not its wizard).
func _on_actor_hurt(actor: int, amount: float, _position: Vector2, _tag: int, _kind: StringName) -> void:
	if amount <= 0.0 or actors == null or actor == ActorsScript.NONE:
		return
	for seat in RunFacts.SEATS:
		if actors.home_of_seat(seat) == actor:
			facts.seat_hurt()
			return


## A reaction fired by a seat's spell (its own wizard's, or a body it drives).
func _on_reaction_triggered(caster: int, reaction_id: StringName, _position: Vector2, _shot: int) -> void:
	if _seat_of(caster) != ActorsScript.NONE:
		facts.reaction_found(reaction_id)


func _on_player_downed(player: int) -> void:
	facts.seat_downed(player)


## A dev command (any of `DEV_COMMANDS`, whatever its arguments): the next run, or this one, a dev run.
func _on_dev_command(..._args: Array) -> void:
	dev_landing = true
	if facts.counting():
		_mark_dev()


## The run counting is a dev run from now on: told once (`dev_run_marked`), so no Runedust is offered.
func _mark_dev() -> void:
	if facts.dev:
		return
	facts.mark_dev()
	if events != null:
		events.dev_run_marked.emit()


## A run starts anew (a new recording: the hub's landing, or Play): no dev command since.
func _on_run_start(_player: int) -> void:
	dev_landing = false


## Seat `seat` took a pile of `amount` Runedust in the run: the save's at once (the run's total for the
## save keeper), counted for the run's line; nothing out of a run of rooms or in a dev run.
func _on_dust_taken(_seat: int, amount: int) -> void:
	if amount <= 0 or not facts.begun or facts.dev:
		return
	facts.take_dust(amount)
	events.run_runedust_taken.emit(Sim.found(self).run_seed, facts.runedust)


## A folk freed from its cage in a run (`folk_freed`, MP8): kept at once (`folk_rescued`), never in a
## dev run nor out of a run of rooms.
func _on_folk_freed(seat: int, folk: StringName, _at: Vector2) -> void:
	if folk == &"" or not facts.counting() or facts.dev:
		return
	events.folk_rescued.emit(seat, folk)


## Seat `seat` took the blueprint of `id` in the run (`blueprint_taken`, MP9): kept at once
## (`blueprint_kept`), counted for the run's line; never in a dev run nor out of a run of rooms.
func _on_blueprint_taken(seat: int, id: StringName) -> void:
	if id == &"" or not facts.counting() or facts.dev:
		return
	facts.keep_blueprint(id)
	events.blueprint_kept.emit(seat, id)


## The staff `id`, behind a deed, lay in a chest (`find_laid`, Rewards'): kept at once (`find_kept`), never in a dev run
## nor out of a run of rooms.
func _on_find_laid(id: StringName) -> void:
	if id == &"" or not facts.counting() or facts.dev:
		return
	events.find_kept.emit(id)


## Seat `seat` picked the starter build `build` in the hub (`&""`: none, the default).
func _on_starter_picked(seat: int, build: StringName) -> void:
	if seat >= 0 and seat < picks.size():
		picks[seat] = build


## The build each seat with a wizard is on now (its pick, else the Armory's first: the default), in
## seat order.
func _builds_now() -> Array[StringName]:
	var out: Array[StringName] = []
	if actors == null:
		return out
	var first: StringName = &""
	var all: Array[StarterBuild] = StarterBuild.all_of(registry) if registry != null else ([] as Array[StarterBuild])
	if not all.is_empty():
		first = all[0].id
	for seat in RunFacts.SEATS:
		if actors.home_of_seat(seat) != ActorsScript.NONE:
			out.append(picks[seat] if picks[seat] != &"" else first)
	return out


## The run's finds for its line: the blueprints it kept (none for a dev run).
func _finds() -> Array[StringName]:
	return [] as Array[StringName] if facts.dev else facts.blueprints.duplicate()


## The Runedust the run counted (none for a dev run).
func _dust_counted() -> int:
	return 0 if facts.dev else facts.runedust


## The Heartwood its bosses left (none for a dev run).
func _heartwood_counted() -> int:
	return 0 if facts.dev else facts.heartwood


## The seat actor `actor` is: the seat whose own body it is, else the seat driving it; NONE for neither.
func _seat_of(actor: int) -> int:
	if actors == null or actor == ActorsScript.NONE:
		return ActorsScript.NONE
	for seat in RunFacts.SEATS:
		if actors.home_of_seat(seat) == actor:
			return seat
	return actors.seat_of(actor)
