extends "res://hud/panels/codex_toast.gd"
## Said at the picture's top once a saved run went on in a new map, since an update took rooms of its own away
## (`run_moved_on`; run saves, docs/milestones/run-saves.md, "Updates"). Under the loading screen it waits: it is
## read by who sees it. Also any other line of the saved run (`say`). It stands under the codex's, and goes with the
## main menu. Drawing only, on real time.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const WORDS: String = "The game was updated and this run got a new map. You begin again at %s."
const RUNS: StringName = &"runs"

var _registry: RegistryScript = null
## The run that goes on (`run_begun`).
var _run_id: StringName = &""
## Whether a loading screen is over the game.
var _is_covered: Callable = Callable()


func bind(events: EventsScript, registry: RegistryScript, is_covered: Callable) -> void:
	_registry = registry
	_is_covered = is_covered
	# A long line: read in peace.
	hold_seconds = 6.0
	top = TOP + 34.0
	set_process(false)
	if events != null:
		ViewLater.hear(events.run_begun, func(run_id: StringName, _players: int) -> void: _run_id = run_id)
		ViewLater.hear(events.run_restored, func(run_id: StringName, _room_id: StringName) -> void: _run_id = run_id)
		ViewLater.hear(events.run_moved_on, _on_run_moved_on)
		ViewLater.hear(events.main_menu_requested, func(_player: int) -> void: drop())


## Show `words` once nothing covers the game.
func say(words: String) -> void:
	tell(words)
	set_process(true)


func _on_run_moved_on(place: StringName) -> void:
	say(WORDS % _name_of(place))


func _process(delta: float) -> void:
	if _is_covered.is_valid() and bool(_is_covered.call()):
		visible = false
		return
	visible = showing() != ""
	step(delta)
	set_process(showing() != "")


## The name for people of the run's place of biome `place`.
func _name_of(place: StringName) -> String:
	var run := _registry.get_resource(RUNS, _run_id) as RunDefinition if _registry != null else null
	if run != null:
		for rules: MapRules in run.level_rules():
			if rules != null and rules.biome == place:
				return rules.shown_name()
	return String(place).capitalize()
