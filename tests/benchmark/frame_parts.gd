extends RefCounted
## What ran in a frame, for a benchmark that names its slow frames (walk_frames_runner.gd): the
## Tick's steps and closes by its profile (`Tick.profile_steps`: the layings, `close.layings`, apart),
## the sim thread's settle waiting (`Tick.wait_usec`), Feel's parts (`Feel.profile_parts`), the
## laying's stages begun (`PieceLaying`'s piece and stage at each tick's start) and pieces laid whole,
## the engine's counts (nodes, texture and buffer memory, the renderer's pipeline compiles), and the
## ground's floor bakes shown and let go and grounds drawn (Feel's `Ground`). `take` says the parts
## since the last `take`; `totals` the whole run's.

const MIN_MS: float = 1.0
const STAGE_NAMES: PackedStringArray = ["none", "built", "placed", "going", "told"]
const PIPELINES: Array[int] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

var _tick: Node = null
var _feel: Node = null
var _flow: Node = null
var _ground: Node = null
var _step_names := PackedStringArray()
var _tick_was := PackedInt64Array()
var _feel_was := PackedInt64Array()
var _feel_names := PackedStringArray()
var _wait_was: int = 0
var _open_was: int = 0
var _stages := PackedStringArray()
var _staged_was: int = -1
var _stage_was: int = 0
var _whole_was: int = 0
var _counts_was := PackedFloat64Array()
## The run's totals: stages begun, pieces laid whole, pipelines compiled, bakes shown and let go.
var _stages_total: int = 0
var _whole_total: int = 0
var _pipelines_total: int = 0
var _bakes_total: int = 0
var _released_total: int = 0
## The Tick's profile and settle wait at the start, and the ticks counted since (`count_tick`).
var _tick_start := PackedInt64Array()
var _wait_start: int = 0
var _ticks: int = 0
## The bakes that took a kept viewport, at the start (FloorBake's `reused`).
var _reused_start: int = 0


func _init(root: Node) -> void:
	_tick = root.get_node("Tick")
	_feel = root.get_node("Feel")
	_flow = root.get_node("Flow")
	_ground = _feel.get_node_or_null("Ground")
	_tick.call(&"profile_steps", Time.get_ticks_usec)
	_feel.call(&"profile_parts", Time.get_ticks_usec)
	_step_names = _tick.call(&"step_names")
	_feel_names = _feel.get(&"PROFILE_PARTS")
	_tick_was = (_tick.get(&"step_profile") as PackedInt64Array).duplicate()
	_feel_was = (_feel.get(&"step_profile") as PackedInt64Array).duplicate()
	_wait_was = int(_tick.get(&"wait_usec"))
	_open_was = int(_tick.get(&"open_usec"))
	_whole_was = _laying().laid_whole
	_counts_was = _counts()
	_tick_start = _tick_was.duplicate()
	_reused_start = _bakes_reused()
	_wait_start = _wait_was


func _laying() -> PieceLaying:
	return _flow.get(&"laying") as PieceLaying


## At a tick's start (the tick before it closed): the laying's stage begun since, if any.
func before_tick() -> void:
	_ticks += 1
	var laying: PieceLaying = _laying()
	if laying.staged != _staged_was or laying.stage != _stage_was:
		if laying.staged != PieceLaying.NONE:
			_stages.append("piece %d %s" % [laying.staged, STAGE_NAMES[laying.stage] if laying.stage < STAGE_NAMES.size() else str(laying.stage)])
			_stages_total += 1
		elif _staged_was != PieceLaying.NONE:
			_stages.append("piece %d done" % _staged_was)
		_staged_was = laying.staged
		_stage_was = laying.stage


## The engine's counts and the ground's, in order: nodes, texture memory, buffer memory, pipelines
## compiled, bakes shown, bakes let go, grounds drawn, drawings drawn ahead.
func _counts() -> PackedFloat64Array:
	var pipelines: float = 0.0
	for monitor in PIPELINES:
		pipelines += Performance.get_monitor(monitor)
	var out := PackedFloat64Array([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED), pipelines, 0.0, 0.0, 0.0, 0.0])
	if _ground != null:
		var bake: Object = _ground.get(&"bake")
		out[4] = float(bake.get(&"shown"))
		out[5] = float(bake.get(&"released"))
		out[6] = float(_ground.get(&"drawn"))
		out[7] = float((_ground.get(&"drawings") as Object).get(&"drawn_ahead"))
	return out


## The parts since the last call, as one line.
func take() -> String:
	var parts := PackedStringArray()
	var tick_now: PackedInt64Array = _tick.get(&"step_profile")
	var steps_ms: float = 0.0
	if tick_now.size() == _tick_was.size():
		for step in tick_now.size():
			var ms: float = float(tick_now[step] - _tick_was[step]) / 1000.0
			var name: String = _step_names[step] if step < _step_names.size() else str(step)
			if name.begins_with("close."):
				if ms >= 0.05:
					parts.append("%s %.1f" % [name, ms])
			else:
				steps_ms += ms
				if ms >= MIN_MS:
					parts.append("step %s %.1f" % [name, ms])
	parts.insert(0, "steps %.1f" % steps_ms)
	_tick_was = tick_now.duplicate()
	var wait_now: int = int(_tick.get(&"wait_usec"))
	var open_now: int = int(_tick.get(&"open_usec"))
	parts.insert(0, "settle wait %.1f, opens %.1f" % [float(wait_now - _wait_was) / 1000.0, float(open_now - _open_was) / 1000.0])
	_wait_was = wait_now
	_open_was = open_now
	var feel_now: PackedInt64Array = _feel.get(&"step_profile")
	if feel_now.size() == _feel_was.size():
		var feel_ms: float = 0.0
		for part in feel_now.size():
			var ms: float = float(feel_now[part] - _feel_was[part]) / 1000.0
			feel_ms += ms
			if ms >= MIN_MS:
				parts.append("feel %s %.1f" % [_feel_names[part], ms])
		parts.append("feel %.1f" % feel_ms)
	_feel_was = feel_now.duplicate()
	if not _stages.is_empty():
		parts.append("laying [%s]" % ", ".join(_stages))
		_stages.clear()
	var whole: int = _laying().laid_whole
	if whole != _whole_was:
		parts.append("laid whole %d" % (whole - _whole_was))
		_whole_total += whole - _whole_was
		_whole_was = whole
	var counts: PackedFloat64Array = _counts()
	var d := PackedFloat64Array()
	for i in counts.size():
		d.append(counts[i] - _counts_was[i])
	_counts_was = counts
	if d[0] != 0.0:
		parts.append("nodes %+d" % int(d[0]))
	if d[1] != 0.0:
		parts.append("textures %+.1f MB" % (d[1] / 1048576.0))
	if d[2] != 0.0:
		parts.append("buffers %+.1f MB" % (d[2] / 1048576.0))
	if d[3] != 0.0:
		parts.append("pipelines %+d" % int(d[3]))
		_pipelines_total += int(d[3])
	if d[4] != 0.0:
		parts.append("bakes shown %d" % int(d[4]))
		_bakes_total += int(d[4])
	if d[5] != 0.0:
		parts.append("bakes let go %d" % int(d[5]))
		_released_total += int(d[5])
	if d[6] != 0.0:
		parts.append("grounds drawn %d" % int(d[6]))
	if d[7] != 0.0:
		parts.append("drawn ahead %d" % int(d[7]))
	return ", ".join(parts)


## The whole run's counts, as one line.
func totals() -> String:
	return "stages begun %d, pieces laid whole %d, pipelines compiled %d, bakes shown %d (in a kept viewport %d), bakes let go %d" % [_stages_total, _whole_total, _pipelines_total, _bakes_total, _bakes_reused() - _reused_start, _released_total]


## The bakes that took a kept viewport so far (0 without the ground part).
func _bakes_reused() -> int:
	if _ground == null:
		return 0
	var bake: Object = _ground.get(&"bake")
	return int(bake.get(&"reused")) if bake != null and &"reused" in bake else 0


## The whole run's Tick by step, ms a tick (each over 0.05), and the settle's wait a tick, as one line:
## where a tick's time goes with the sim on its own thread and without (`--sim-thread=off`).
func tick_totals() -> String:
	var now: PackedInt64Array = _tick.get(&"step_profile")
	var ticks: float = float(maxi(_ticks, 1))
	var parts := PackedStringArray(["%d ticks" % _ticks, "settle wait %.2f" % (float(int(_tick.get(&"wait_usec")) - _wait_start) / 1000.0 / ticks)])
	if now.size() == _tick_start.size():
		for step in now.size():
			var ms: float = float(now[step] - _tick_start[step]) / 1000.0 / ticks
			if ms >= 0.05:
				parts.append("%s %.2f" % [_step_names[step] if step < _step_names.size() else str(step), ms])
	return ", ".join(parts)
