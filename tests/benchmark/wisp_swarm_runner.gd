extends "res://bench/stress_runner.gd"
## What many wisps cost (the owner, 2026-12-17: "The wisp swarm have very very bad performance. A
## "nova, Penta, wisp swarm" will slow the game down a lot!"): the stress fight (stress_runner.gd: the
## real game, the antechamber, bots casting through their seats' input, a crowd that never runs out)
## with every wizard holding two "nova, penta, wisp swarm" staffs (the dev staff: mana with no end) and
## no filler shots, for one wizard and for four, with Homing and with +3, on the fixed clock (one tick a drawn frame, so a run
## plays the same every time).
##
## Each scenario prints the stress run's `BENCH:` lines (the frame, its parts, the Tick's steps) and
## `BENCH: wisps <label>`: the wisps alive and fading (mean, peak), a frame's ticks (mean, p99,
## worst, and the spells' steps, where the wisps step) and Feel's step by part (the wisps' look is in
## "carriers"). The run ends with `WISPS OK`.
##
## Started by `wisp_swarm.gd` from the command line.

const SWARM: Array[StringName] = [&"nova", &"penta", &"wisps"]
const SWARM_STAFFS: Array[Array] = [
	[SWARM, SWARM], [SWARM, SWARM], [SWARM, SWARM], [SWARM, SWARM],
]
## With Homing (its wisps seek), and with +3 (four whole swarms a launch: the owner, 2026-12-17).
const HOMING: Array[StringName] = [&"homing", &"nova", &"penta", &"wisps"]
const PLUS: Array[StringName] = [&"plus_three", &"nova", &"penta", &"wisps"]
const HOMING_STAFFS: Array[Array] = [[HOMING, HOMING], [HOMING, HOMING], [HOMING, HOMING], [HOMING, HOMING]]
const PLUS_STAFFS: Array[Array] = [[PLUS, PLUS], [PLUS, PLUS], [PLUS, PLUS], [PLUS, PLUS]]
## One wizard standing (the frame the wisps are measured against), one wizard and four casting, and
## one with Homing and one with +3 on both staffs (a row's "staffs", else SWARM_STAFFS).
const SWARM_SCENARIOS: Array[Dictionary] = [
	{"label": "1p idle", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "idle": true},
	{"label": "1p wisps", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0},
	{"label": "4p wisps", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0},
	{"label": "4p homing wisps", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "staffs": HOMING_STAFFS},
	{"label": "1p +3 wisps", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "staffs": PLUS_STAFFS},
]

## Over the measured window: the wisps (live and fading) summed and their peak, the frames sampled,
## each frame's Tick steps (µs) and the spells' share of them, and Feel's step by part.
var _wisp_sum: int = 0
var _wisp_peak: int = 0
var _samples: int = 0
var _ticks: PackedInt32Array = PackedInt32Array()
var _tick_seen: int = -1
var _spells_seen: int = 0
var _spells_usec: int = 0
var _feel_parts: PackedInt64Array = PackedInt64Array()


func _init() -> void:
	rows = SWARM_SCENARIOS
	staffs = SWARM_STAFFS
	fixed_frames = true
	scenarios = []
	for index in SWARM_SCENARIOS.size():
		scenarios.append(index)
	result_word = "WISPS"


## RB's dash and the dev staff on RT and LB (twenty slots and mana with no end), so the swarms are
## cast as often as the staffs are ready.
func _stress_hands() -> Array[StaffBase]:
	var out: Array[StaffBase] = []
	var registry: Node = get_tree().root.get_node_or_null("Registry")
	if registry == null:
		return out
	for id: StringName in [&"curl", &"dev", &"dev"]:
		var held: StaffBase = registry.call("get_resource", &"wizard", id) as StaffBase
		if held == null:
			out.clear()
			return out
		out.append(held)
	return out


## The scenario's staffs (its row's "staffs", else SWARM_STAFFS), then as the stress runner starts it.
func _start_measuring(scenario: Dictionary) -> void:
	staffs = scenario.get("staffs", SWARM_STAFFS)
	super(scenario)


func _measuring_started() -> void:
	_wisp_sum = 0
	_wisp_peak = 0
	_samples = 0
	_ticks.clear()
	_tick_seen = -1
	_spells_usec = 0
	_feel_parts = PackedInt64Array()
	if _feel != null and _feel.has_method(&"profile_parts"):
		_feel.call(&"profile_parts", Time.get_ticks_usec)


func _process(delta: float) -> void:
	super(delta)
	if not _measuring:
		return
	var spells: SpellRuntime = get_tree().root.get_node_or_null("Spells") as SpellRuntime
	var wisps: CarrierWisps = CarrierWisps.of(spells) if spells != null else null
	if wisps == null:
		return
	var count: int = wisps.wisp_count() + wisps.fading_count()
	_wisp_sum += count
	_wisp_peak = maxi(_wisp_peak, count)
	_samples += 1
	_note_tick()
	if _feel != null:
		var parts: PackedInt64Array = _feel.get(&"step_profile")
		_feel_parts.resize(parts.size())
		for n in parts.size():
			_feel_parts[n] += parts[n]
		parts.fill(0)
		_feel.set(&"step_profile", parts)


## The Tick's steps since the last frame (its step profile's sums; on the fixed clock a frame is a
## tick), and the spells' steps' share (the wisps step there).
func _note_tick() -> void:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick == null or tick.step_profile.is_empty():
		return
	var names: PackedStringArray = tick.step_names()
	var total: int = 0
	var spells: int = 0
	for n in mini(names.size(), tick.step_profile.size()):
		total += tick.step_profile[n]
		if names[n].begins_with("Spells"):
			spells += tick.step_profile[n]
	if _tick_seen >= 0:
		_ticks.append(total - _tick_seen)
		_spells_usec += spells - _spells_seen
	_tick_seen = total
	_spells_seen = spells


func _report_more(label: String) -> void:
	var n: float = maxf(1.0, float(_samples))
	var sorted: PackedInt32Array = _ticks.duplicate()
	sorted.sort()
	var sum: int = 0
	for t in sorted:
		sum += t
	var mean: float = sum / maxf(1.0, float(sorted.size())) / 1000.0
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))] / 1000.0 if not sorted.is_empty() else 0.0
	var worst: float = sorted[sorted.size() - 1] / 1000.0 if not sorted.is_empty() else 0.0
	print("BENCH: wisps %s: wisps mean %.1f peak %d (live and fading, over %d frames)" % [label, _wisp_sum / n, _wisp_peak, _samples])
	print("BENCH: wisps %s: a frame's ticks mean %.3f ms p99 %.3f ms worst %.3f ms; the spells' steps %.3f ms a frame" % [label, mean, p99, worst, _spells_usec / maxf(1.0, float(sorted.size())) / 1000.0])
	if _feel != null and not _feel_parts.is_empty():
		var names: PackedStringArray = _feel.get(&"PROFILE_PARTS")
		var by_part := PackedStringArray()
		var feel_total: int = 0
		for k in _feel_parts.size():
			feel_total += _feel_parts[k]
			by_part.append("%s %.3f" % [names[k] if k < names.size() else str(k), _feel_parts[k] / 1000.0 / n])
		print("BENCH: wisps %s: Feel step %.3f ms a frame, by part: %s" % [label, feel_total / 1000.0 / n, ", ".join(by_part)])
		_feel.set(&"step_profile", PackedInt64Array())
