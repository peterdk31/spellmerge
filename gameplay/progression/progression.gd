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
##   from the events it hears (`run_begun`, `room_cleared`, `enemy_died`, `reaction_triggered`,
##   `player_downed`); and whether a dev command was applied in it (`dev_give_requested`,
##   `dev_spawn_requested`, heard as the commands they are, at the command's tick: the owner's answer
##   18, such a run does no deeds).
##
## **Deeds** (`DeedRule`, content/meta/deeds): at the run's end (`run_ended`, once a run), every deed
## the run's meta has not done (`RunMeta.DEEDS`) whose conditions all hold is told done
## (`deed_done(id)`, in id order), unless the run is a dev run; then the run's line is told
## (`meta_told`: the Runedust taken, the deeds done, the finds) for the run-end screen. Nothing here
## writes the save: the save keeper (hud/panels/save_keeper.gd) hears these after the steps and writes
## them as changes, never totals, and never while a replay plays.
##
## Areas never call each other: Progression knows the run by these events only, and nobody calls it.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## Not state: the services, and the deeds the content has (`deeds`, by id; read from the registry once).
const DERIVED: Array[StringName] = [&"events", &"registry", &"frames", &"actors", &"deeds"]

## The services. Only tests set these, before adding the node; otherwise the autoloads.
var events: EventsScript = null
var registry: RegistryScript = null
var frames: FramesScript = null
var actors: ActorsScript = null
## Every deed the content has, in id order (from the registry's `meta` folder as it joins; a test
## sets its own).
var deeds: Array[DeedRule] = []

## The hub's ledger.
var ledger: MetaLedger = MetaLedger.new()
## The run's facts.
var facts: RunFacts = RunFacts.new()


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
	events.enemy_died.connect(_on_enemy_died)
	events.reaction_triggered.connect(_on_reaction_triggered)
	events.player_downed.connect(_on_player_downed)
	events.listen(&"dev_give_requested", _on_dev_give_requested)
	events.listen(&"dev_spawn_requested", _on_dev_spawn_requested)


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


## A run's start (the hub's too): the ledger unchanged (the run's meta), the facts from nothing.
func begin_run() -> void:
	SimFresh.renew(self)


## The tick's step: a change of the ledger this tick held for the next run.
func step(_delta: float) -> void:
	ledger.hold_if_due(frames)


## After a snapshot is restored: the ledger held again if it was changed (the frames service keeps
## no snapshot of what it holds).
func rebuild_derived() -> void:
	ledger.hold_again(frames)


## A run of rooms begins (Flow) for `players` seats: its facts count from now.
func _on_run_begun(_run_id: StringName, players: int) -> void:
	facts.begin(players, Sim.found(self).meta.ids(RunMeta.PACTS_ON).size())


## The run is over (`run_ended`, once a run): its facts end, the deeds it did are told, then its line.
func _on_run_ended(victory: bool) -> void:
	if not facts.counting():
		return
	facts.finish(victory)
	var done: Array[StringName] = deeds_done(facts, Sim.found(self).meta, deeds)
	for id: StringName in done:
		events.deed_done.emit(id)
	events.meta_told.emit(facts.runedust, done, [] as Array[StringName])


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


## A boss downed (its enemy data says `boss`), by its enemy id.
func _on_enemy_died(_killer: int, enemy: Node, _position: Vector2, _shot: int) -> void:
	var body := enemy as Actor
	if body != null and body.data != null and body.data.boss:
		facts.boss_down(body.data.id)


## A reaction fired by a seat's spell (its own wizard's, or a body it drives).
func _on_reaction_triggered(caster: int, reaction_id: StringName, _position: Vector2, _shot: int) -> void:
	if _seat_of(caster) != ActorsScript.NONE:
		facts.reaction_found(reaction_id)


func _on_player_downed(player: int) -> void:
	facts.seat_downed(player)


func _on_dev_give_requested(_player: int, _kind: StringName, _id: StringName, _level: int) -> void:
	facts.mark_dev()


func _on_dev_spawn_requested(_player: int, _id: StringName) -> void:
	facts.mark_dev()


## The seat actor `actor` is: the seat whose own body it is, else the seat driving it; NONE for neither.
func _seat_of(actor: int) -> int:
	if actors == null or actor == ActorsScript.NONE:
		return ActorsScript.NONE
	for seat in RunFacts.SEATS:
		if actors.home_of_seat(seat) == actor:
			return seat
	return actors.seat_of(actor)
