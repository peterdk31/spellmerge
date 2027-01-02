class_name RunSwitch
extends RefCounted
## The hub's run switch (chamber runs CH1c, docs/milestones/chamber-runs.md, the owner's answer 4): a
## small gong beside the rune circle that any wizard hits to choose the kind of run the circle
## starts: the chamber run, or the world run (the owner, 2027-01-02).
##
## - **It stands** beside the first `run_start` stone (SPOT from its feet) while the registry offers
##   two runs or more to choose from (`choices`), found by its role as every prop the rules read.
## - **What it chooses is Flow's** (`Flow.run_id_to_play`): a hit enters STRUCK by the prop's own
##   triggers (told as `prop_state_changed`), Flow takes the next run of `choices` (`after`, round
##   again at the end; none while the party departs). Hits that follow only hold it in STRUCK until
##   TURN_TICKS pass without one, so a spell that goes on hitting turns it once. A touch of no damage
##   (the Runekeeper's rings, `Combat._powerless_touch`) never strikes it (the rows' `at_least`). Then it is asked into the state of the kind chosen: WORLD for the
##   world run, OTHER for any other (`prop_state_requested`, as the circle is lit).
## - **It is remembered** per save: Flow tells each run chosen by a hit (`run_chosen`), the HUD's save keeper keeps it, and
##   Flow takes it up again as the save is chosen (`kept`).
## - **The circle shows it too**: while it starts the world run it is in the guise WORLD (`prop_guise_changed`), its portal the
##   colour of the gong's rune.
## - **For the view** (`run_switch_changed`): whether it stands, where, the run chosen and the one the
##   next hit gives, sent as they change.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const TickScript := preload("res://core/sim/tick.gd")

const ROLE: StringName = &"run_switch"
## The states its prop has.
const WORLD: StringName = &"world"
const OTHER: StringName = &"other"
const STRUCK: StringName = &"struck"
## Where it stands from the circle's feet: south west, off the lines from the circle to the dummies.
const SPOT: Vector2 = Vector2(-92.0, 72.0)
## How long without a hit before it can be turned again (half a second, tuned at 60 ticks).
const TURN_TICKS: int = 30
const NOBODY: int = -1

## Not state: what was last told, told again after a restore.
const DERIVED: Array[StringName] = [&"_stands_sent", &"_at_sent", &"_run_sent", &"_guised", &"_guise_sent"]

## Ticks left before it shows the kind chosen and can be turned again (each hit starts them anew).
var turn_left: int = 0
var _stands_sent: bool = false
var _at_sent: Vector2 = Vector2.ZERO
var _run_sent: StringName = &""
## The circle last told its guise (an actor id; NOBODY: none), and that guise.
var _guised: int = NOBODY
var _guise_sent: StringName = &""


## The runs to choose from, sorted by id: those with a name for people (`display_name`; one with none is
## a tool's or a test's, never offered) and that is on no trial (`RunDefinition.trial`).
static func choices(registry: RegistryScript) -> Array[StringName]:
	var found: Array[StringName] = []
	if registry == null:
		return found
	for resource: Resource in registry.get_all(RunKinds.FOLDER):
		var run: RunDefinition = resource as RunDefinition
		if run != null and run.display_name != "" and not run.trial:
			found.append(run.id)
	return found


## The run a hit turns `chosen` to: the next of `choices`, round again (itself with none other).
static func after(chosen: StringName, registry: RegistryScript) -> StringName:
	var found: Array[StringName] = choices(registry)
	return found[(found.find(chosen) + 1) % found.size()] if not found.is_empty() else chosen


## The run the circle starts on the save `save` (null: none): the one chosen last on it, or the default one where none was,
## or one no longer offered.
static func kept(save: SaveFile, registry: RegistryScript) -> StringName:
	var chosen: StringName = save.chosen_run() if save != null else &""
	return chosen if chosen != &"" and choices(registry).has(chosen) else RunKinds.DEFAULT


## A run or the hub starts: nothing turning.
func begin() -> void:
	turn_left = 0


## Stand it in `world` beside the circle of `contents`, when there is a choice to make.
func stand(world: Node2D, contents: RoomContents, places: RoomPlaces, registry: RegistryScript) -> void:
	var data: PropBase = RoomContents.first_of_role(registry, ROLE)
	var stones: Array[Node2D] = contents.with_role(HubRules.ROLE_RUN_START)
	if data == null or stones.is_empty() or choices(registry).size() < 2:
		return
	contents.stand_prop(world, data, Actor.local_place_of(stones[0]) + SPOT, places)


## The prop `prop` entered the state `to`: true when it is the switch and it turns now
## (false for a hit while it is still turning, which only makes that last).
func heard(prop: Actor, to: StringName) -> bool:
	if prop.prop.role != ROLE or to != STRUCK:
		return false
	var turns: bool = turn_left <= 0
	turn_left = TickScript.at_rate(TURN_TICKS)
	return turns


## A tick of the hub (`in_hub`; false: it was left): the turn counts down, the stone is asked into the
## state of the run `chosen`, and what changed is told.
func step(in_hub: bool, contents: RoomContents, registry: RegistryScript, chosen: StringName, events: EventsScript) -> void:
	if turn_left > 0:
		turn_left -= 1
	if events == null:
		return
	var stone: Actor = _stone(in_hub, contents)
	if stone != null and stone.state_triggers != null and turn_left <= 0:
		var want: StringName = WORLD if chosen == RunKinds.WORLD else OTHER
		if stone.state_triggers.state_id() != want:
			events.prop_state_requested.emit(stone.id, want)
	tell(in_hub, contents, registry, chosen, events)


## Tell the view what changed since it was last told (nothing of the game changes: a restore too).
func tell(in_hub: bool, contents: RoomContents, registry: RegistryScript, chosen: StringName, events: EventsScript) -> void:
	if events == null:
		return
	_tell_guise(in_hub, contents, chosen, events)
	var stone: Actor = _stone(in_hub, contents)
	var stands: bool = stone != null
	var at: Vector2 = Actor.local_place_of(stone) + Vector2(0.0, stone.prop.body_rect().position.y) if stands else Vector2.ZERO
	var run: StringName = chosen if stands else &""
	if stands == _stands_sent and at == _at_sent and run == _run_sent:
		return
	_stands_sent = stands
	_at_sent = at
	_run_sent = run
	events.run_switch_changed.emit(stands, at, run, after(chosen, registry) if stands else &"")


## The circle's guise is told again at the next step (a restore: its look was made anew).
func forget_guise() -> void:
	_guised = NOBODY


func _tell_guise(in_hub: bool, contents: RoomContents, chosen: StringName, events: EventsScript) -> void:
	var circles: Array[Node2D] = []
	if in_hub:
		circles = contents.with_role(HubRules.ROLE_RUN_START)
	var circle: int = (circles[0] as Actor).id if not circles.is_empty() else NOBODY
	var guise: StringName = WORLD if chosen == RunKinds.WORLD else &""
	if circle == _guised and guise == _guise_sent:
		return
	_guised = circle
	_guise_sent = guise
	if circle != NOBODY:
		events.prop_guise_changed.emit(circle, guise)


## The switch standing in the hub; null for none.
static func _stone(in_hub: bool, contents: RoomContents) -> Actor:
	var found: Array[Node2D] = []
	if in_hub:
		found = contents.with_role(ROLE)
	return found[0] as Actor if not found.is_empty() else null
