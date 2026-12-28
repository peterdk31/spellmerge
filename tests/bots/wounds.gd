extends RefCounted
## The health each wizard of a playtest really loses, and to whom (tests/bots/playtest.gd): what its Health
## says is gone, told once a loss. Combat's own events are not enough: a burn's ticks are quiet (nobody hears
## them unless they kill), and a hit's amount may be more than there was left to lose. A loss no hit told of
## by the end of its tick is the burn's, by who lit it last.
##
##     wounds.hear(events, actors)
##     wounds.lost.connect(...)
##     wounds.step(wizards)              # each tick: whose health it watches, and the tick's burns told

const ActorsScript := preload("res://core/actors/actors.gd")
## Less than this left untold is a float sum's crumb.
const CRUMB: float = 0.001

## `wizard` lost `amount` to `by` (null: nobody, as a fall, or one that is gone), `burnt` when a burn took it.
signal lost(wizard: Actor, amount: float, by: Actor, burnt: bool)

var _actors: ActorsScript = null
## By the instance id of a wizard watched (a freed one can be no key): its Watch.
var _watched: Dictionary[int, Watch] = {}


## One wizard's health as last seen, what of its losses no hit has told of yet, and who set it alight last.
class Watch extends RefCounted:
	var health: float = 0.0
	var most: float = 0.0
	var untold: float = 0.0
	var lit_by: Variant = null

	func _init(from: Health) -> void:
		health = from.health
		most = from.max_health
		from.changed.connect(_on_changed)

	## A loss, unless the health was only measured anew (`Health.rescale`).
	func _on_changed(now: float, now_most: float) -> void:
		if now_most == most and now < health:
			untold += health - now
		health = now
		most = now_most


func hear(events: EventBus, actors: ActorsScript) -> void:
	_actors = actors
	events.hit_landed.connect(_on_hit_landed)
	events.status_applied.connect(_on_status_applied)


## After a tick: what is left of its losses is the burns'. Then `wizards` are watched (a new run's are new).
func step(wizards: Array[Actor]) -> void:
	for id: int in _watched.keys():
		var wizard := instance_from_id(id) as Actor
		if wizard == null:
			_watched.erase(id)
			continue
		var watch: Watch = _watched[id]
		if watch.untold > CRUMB:
			lost.emit(wizard, watch.untold, watch.lit_by as Actor if is_instance_valid(watch.lit_by) else null, true)
		watch.untold = 0.0
	for wizard in wizards:
		if wizard != null and wizard.health != null and not _watched.has(wizard.get_instance_id()):
			_watched[wizard.get_instance_id()] = Watch.new(wizard.health)


func _on_hit_landed(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
	var wizard := target as Actor
	if wizard == null or kind == &"heal" or not _watched.has(wizard.get_instance_id()):
		return
	var watch: Watch = _watched[wizard.get_instance_id()]
	var taken: float = minf(amount, watch.untold)
	if taken <= CRUMB:
		return
	watch.untold -= taken
	lost.emit(wizard, taken, _actors.node_of(caster) as Actor if caster >= 0 else null, kind == &"status")


func _on_status_applied(caster: int, target: Node, status_id: StringName) -> void:
	var wizard := target as Actor
	if status_id == &"burn" and wizard != null and _watched.has(wizard.get_instance_id()):
		_watched[wizard.get_instance_id()].lit_by = _actors.node_of(caster) as Actor if caster >= 0 else null
