extends RefCounted
## Which bodies a tick holds and what its steps cost, counted once a frame (the active reach study of
## 2026-12-14: how far round the party bodies stay in play): every open body by kind (a wizard's side,
## a foe, a world prop) and by what the tick does with it (stepped; still: never stepped; asleep: its
## place sleeps), the dormant bodies (their piece not laid), and the Tick's steps by key
## (`Tick.profile_steps`). `take` after each frame; `report` the means a tick.

const ActorsScript := preload("res://core/actors/actors.gd")

## The kinds counted, in the report's order.
const KINDS: PackedStringArray = ["wizards", "foes", "props"]
const STATES: PackedStringArray = ["stepped", "still", "asleep"]

var _tick: Node = null
var _names := PackedStringArray()
var _was := PackedInt64Array()
var _ids := PackedInt32Array()
## Sums since `begin`: each kind and state's bodies, the open, the dormant, the ticks.
var counts: Dictionary[String, float] = {}
var open_sum: float = 0.0
var dormant_sum: float = 0.0
var frames: int = 0
var ticks_at_start: int = 0
var _count_was: int = 0
const FlowMeasure := preload("res://gameplay/flow/flow.gd")
var _wake_was: int = 0
var _lay_was: int = 0


func _init(root: Node) -> void:
	_tick = root.get_node("Tick")
	_ids.resize(ActorsScript.ACTORS)


## Counting starts now (the Tick's profile turned on).
func begin() -> void:
	_tick.call(&"profile_steps", Time.get_ticks_usec)
	_names = _tick.call(&"step_names")
	_was = (_tick.get(&"step_profile") as PackedInt64Array).duplicate()
	counts.clear()
	open_sum = 0.0
	dormant_sum = 0.0
	frames = 0
	_count_was = int(_tick.get(&"count"))
	_wake_was = FlowMeasure.measure_wake
	_lay_was = FlowMeasure.measure_count
	ticks_at_start = _count_was


## This frame's bodies counted.
func take() -> void:
	var table: ActorsScript = _tick.get(&"actors") as ActorsScript
	if table == null:
		return
	frames += 1
	var open: int = table.open_ids(_ids)
	open_sum += open
	dormant_sum += table.dormant_count()
	for n in open:
		var id: int = _ids[n]
		var team: int = table.team_of(id)
		var kind: String = KINDS[2] if team == ActorsScript.TEAM_WORLD else (KINDS[1] if team == ActorsScript.TEAM_ENEMIES else KINDS[0])
		var state: String = STATES[1] if table.still[id] != 0 else (STATES[2] if table.asleep[id] != 0 else STATES[0])
		var key: String = kind + " " + state
		counts[key] = counts.get(key, 0.0) + 1.0


## The means a frame of the bodies, and a tick of each step (microseconds), as one line.
func report(label: String) -> String:
	var ticks: int = maxi(int(_tick.get(&"count")) - ticks_at_start, 1)
	var f: float = maxf(frames, 1)
	var parts := PackedStringArray()
	parts.append("open %.1f" % (open_sum / f))
	parts.append("dormant %.1f" % (dormant_sum / f))
	for kind in KINDS:
		for state in STATES:
			parts.append("%s %s %.1f" % [kind, state, counts.get(kind + " " + state, 0.0) / f])
	var now: PackedInt64Array = _tick.get(&"step_profile")
	var steps := PackedStringArray()
	var total: float = 0.0
	for i in mini(now.size(), _was.size()):
		var us: float = float(now[i] - _was[i]) / ticks
		total += us
		steps.append("%s %.0f" % [_names[i] if i < _names.size() else str(i), us])
	steps.append("of Flow: wake %.0f, laying count %.0f" % [float(FlowMeasure.measure_wake - _wake_was) / ticks, float(FlowMeasure.measure_count - _lay_was) / ticks])
	return "CENSUS %s: ticks %d; bodies a frame: %s; us a tick: total %.0f, %s" % [label, ticks, ", ".join(parts), total, ", ".join(steps)]
