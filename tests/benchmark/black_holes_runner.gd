extends "res://bench/stress_runner.gd"
## What many black holes cost (the owner, 2026-12-16: "When firing many bhs at the same time using +3
## (a lot) and on hit Penta bh etc.. they slow the game down to a halt"): the stress fight
## (stress_runner.gd: the real game, the antechamber, bots casting through their seats' input, a crowd
## that never runs out) with every wizard holding two black hole staffs and no filler shots, for one
## wizard and for four, on the fixed clock (one tick a drawn frame, so a run plays the same every time).
##
## The staffs (each wizard the same):
##  - RT: three +3s on a black hole whose every hit opens a Penta of black holes (`on hit`): ten holes a
##    cast, each crushing what it touches every POOL_TICK, each crush a ring of five more;
##  - LB: three +3s on a black hole (ten holes a cast, pulling one another).
##
## Each scenario prints the stress run's `BENCH:` lines (the frame, its parts, the Tick's steps) and
## `BENCH: black holes <label>`: the holes alive (mean, peak), the wells open, the shots in flight,
## and the holes cast and burst a tick over the measured window. The run ends with `BLACK HOLES OK`.
##
## Started by `black_holes.gd` from the command line.

## Three +3s: ten holes a cast.
const BURST: Array[StringName] = [&"plus_three", &"plus_three", &"plus_three"]
const HOLE_STAFFS: Array[Array] = [
	[BURST + [&"on_hit", &"black_hole", &"penta", &"black_hole"], BURST + [&"black_hole"]],
	[BURST + [&"on_hit", &"black_hole", &"penta", &"black_hole"], BURST + [&"black_hole"]],
	[BURST + [&"on_hit", &"black_hole", &"penta", &"black_hole"], BURST + [&"black_hole"]],
	[BURST + [&"on_hit", &"black_hole", &"penta", &"black_hole"], BURST + [&"black_hole"]],
]
## The scenarios: one wizard standing, casting nothing (the frame the holes are measured against),
## one wizard and four casting the holes, and four again with the effects at the low row (no lens, a
## share of the arms' motes: what the holes' looks cost).
const HOLE_SCENARIOS: Array[Dictionary] = [
	{"label": "1p idle", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "idle": true},
	{"label": "1p holes", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0},
	{"label": "4p holes", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0},
	{"label": "4p holes low", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "quality": EffectsSetting.LOW},
	{"label": "4p holes fewest motes", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "motes": MoteCap.STOPS[0]},
	{"label": "4p holes hit particles off", "players": 4, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "particles": false},
]

const DrawCensusScript := preload("res://bench/draw_census.gd")
const GpuCensusScript := preload("res://bench/gpu_census.gd")

## `--census`: the frame's draw and GPU census once a scenario, halfway through its measured window
## (bench/draw_census.gd, bench/gpu_census.gd); `--census-calls` then hides each part of the tree in
## turn to tell its draw calls and the milliseconds it costs.
var _census: bool = false
var _census_taken: bool = false
var _census_frames: int = 0
## Feel's step by part (`Feel.profile_parts`), µs summed over the measured frames.
var _feel_parts: PackedInt64Array = PackedInt64Array()
## The worst frame's work over the measured window: the Tick's steps (all, and the spells' alone)
## between two frames, and Feel's step; and the Tick's totals as last read.
var _tick_worst: int = 0
var _tick_worst_spells: int = 0
var _feel_worst: int = 0
var _tick_seen: int = -1
## Each measured frame's Tick steps (µs), for their 99th percentile.
var _ticks: PackedInt32Array = PackedInt32Array()
var _spells_seen: int = 0
var _hole_sum: int = 0
var _hole_peak: int = 0
var _well_sum: int = 0
var _shot_count_sum: int = 0
var _samples: int = 0
var _casts_seen: int = 0
var _bursts_seen: int = 0


func _init() -> void:
	rows = HOLE_SCENARIOS
	staffs = HOLE_STAFFS
	fixed_frames = true
	scenarios = []
	for index in HOLE_SCENARIOS.size():
		scenarios.append(index)
	result_word = "BLACK HOLES"
	_census = (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--census")


## The hands of a wizard here: Play's RB (its dash) and the dev staff on RT and LB (content/wizard/staffs/dev:
## twenty slots and mana with no end, the staff the owner tries builds with), so the holes are cast as
## often as the staffs are ready.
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


## The effects at the scenario's row (its "quality", the "Effects" setting's fixed rows; high unless
## told), as the play frames set it (bench/play_frames_runner.gd).
func _start_play(scenario: Dictionary) -> void:
	if _feel != null and _feel.has_method(&"set_effects_mode"):
		_feel.call(&"set_effects_mode", int(scenario.get("quality", EffectsSetting.HIGH)))
	if _feel != null and _feel.has_method(&"set_mote_cap"):
		_feel.call(&"set_mote_cap", int(scenario.get("motes", MoteCap.DEFAULT_DESKTOP)))
	super(scenario)


func _scenario_started(_scenario: Dictionary) -> void:
	var bus: EventBus = EventBus.of(get_tree().root)
	if not bus.carrier_ended.is_connected(_on_carrier_ended):
		bus.carrier_ended.connect(_on_carrier_ended)
	if not bus.carrier_shown.is_connected(_on_carrier_shown):
		bus.carrier_shown.connect(_on_carrier_shown)


func _measuring_started() -> void:
	_hole_sum = 0
	_hole_peak = 0
	_well_sum = 0
	_shot_count_sum = 0
	_samples = 0
	_casts_seen = 0
	_bursts_seen = 0
	_feel_parts = PackedInt64Array()
	_tick_worst = 0
	_tick_worst_spells = 0
	_feel_worst = 0
	_tick_seen = -1
	_ticks.clear()
	if _feel != null and _feel.has_method(&"profile_parts"):
		_feel.call(&"profile_parts", Time.get_ticks_usec)
	_census_taken = false
	_census_frames = 0
	if _census:
		GpuCensusScript.begin()


func _process(delta: float) -> void:
	super(delta)
	if not _measuring:
		return
	var spells: SpellRuntime = get_tree().root.get_node_or_null("Spells") as SpellRuntime
	var holes: CarrierBlackHole = CarrierBlackHole.of(spells) if spells != null else null
	if holes == null:
		return
	var count: int = holes.hole_count()
	var wells: int = 0
	for i in count:
		if holes.hole_well(i) >= 0:
			wells += 1
	_hole_sum += count
	_hole_peak = maxi(_hole_peak, count)
	_well_sum += wells
	_shot_count_sum += int(_projectiles.call("get_count"))
	_samples += 1
	_note_worst_tick()
	if _feel != null:
		var parts: PackedInt64Array = _feel.get(&"step_profile")
		_feel_parts.resize(parts.size())
		var frame_feel: int = 0
		for n in parts.size():
			_feel_parts[n] += parts[n]
			frame_feel += parts[n]
		_feel_worst = maxi(_feel_worst, frame_feel)
		parts.fill(0)
		_feel.set(&"step_profile", parts)
	_census_frames += 1
	if _census and not _census_taken and _elapsed >= warm_up + measure * 0.5:
		_census_taken = true
		var label: String = String(rows[scenarios[_current]]["label"])
		DrawCensusScript.report(get_tree(), label)
		GpuCensusScript.report(get_tree(), label, _census_frames)
		if (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--census-calls"):
			var probe := DrawCensusScript.CallProbe.new()
			add_child(probe)
			probe.start(get_tree(), label)


## The Tick's steps since the last frame (its step profile's sums, read each frame; on the fixed clock a
## frame is a tick), the worst kept, with the spells' part of it.
func _note_worst_tick() -> void:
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
	if _tick_seen >= 0 and total - _tick_seen > _tick_worst:
		_tick_worst = total - _tick_seen
		_tick_worst_spells = spells - _spells_seen
	_tick_seen = total
	_spells_seen = spells


func _report_more(label: String) -> void:
	var n: float = maxf(1.0, float(_samples))
	print("BENCH: black holes %s: holes alive mean %.1f peak %d, wells open mean %.1f, shots mean %.0f, holes cast %.2f and burst %.2f a frame (over %d frames)" % [
		label, _hole_sum / n, _hole_peak, _well_sum / n, _shot_count_sum / n, _casts_seen / n, _bursts_seen / n, _samples])
	var sorted: PackedInt32Array = _ticks.duplicate()
	sorted.sort()
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))] / 1000.0 if not sorted.is_empty() else 0.0
	print("BENCH: black holes %s: a frame's ticks p99 %.3f ms, worst %.3f ms (the spells' %.3f ms), worst Feel step %.3f ms" % [label, p99, _tick_worst / 1000.0, _tick_worst_spells / 1000.0, _feel_worst / 1000.0])
	if _feel != null and not _feel_parts.is_empty():
		var names: PackedStringArray = _feel.get(&"PROFILE_PARTS")
		var by_part := PackedStringArray()
		for k in _feel_parts.size():
			by_part.append("%s %.3f" % [names[k] if k < names.size() else str(k), _feel_parts[k] / 1000.0 / n])
		print("BENCH: black holes %s: Feel by part (ms a frame): %s" % [label, ", ".join(by_part)])
		_feel.set(&"step_profile", PackedInt64Array())


func _scenario_ending() -> void:
	var bus: EventBus = EventBus.of(get_tree().root)
	if bus.carrier_ended.is_connected(_on_carrier_ended):
		bus.carrier_ended.disconnect(_on_carrier_ended)
	if bus.carrier_shown.is_connected(_on_carrier_shown):
		bus.carrier_shown.disconnect(_on_carrier_shown)


func _on_carrier_shown(_caster: int, card: StringName, _origin: Vector2, _direction: Vector2, _length: float, _tint: Color, _look: int) -> void:
	if card == &"black_hole" and _measuring:
		_casts_seen += 1


func _on_carrier_ended(_caster: int, card: StringName, _at: Vector2, _direction: Vector2, _reach: float, _tint: Color, _look: int) -> void:
	if card == &"black_hole" and _measuring:
		_bursts_seen += 1
