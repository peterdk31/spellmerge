extends "res://bench/stress_runner.gd"
## What each carrier costs when it is cast as often as a staff allows (the owner, 2026-12-17: "Anymore
## of the carriers logic than can be moved to faster c++ code?"): the stress fight (stress_runner.gd:
## the real game, bots casting through their seats' input, a crowd that never runs out) with every
## wizard holding two "nova, penta, <carrier>" staffs (the dev staff: mana with no end) and no filler
## shots, for one wizard and for four, on the fixed clock, as the wisps' benchmark
## (wisp_swarm_runner.gd) does for the wisps.
##
## Each scenario prints the stress run's `BENCH:` lines and `BENCH: carrier <label>`: the carrier's
## things alive (its count, mean and peak; -1 for a carrier with no rows of its own), a frame's ticks, the spells' step, the carrier's own
## step and the spells' other parts, and Feel's step by part. The carrier's own step is printed only
## when the Spells step is timed by part: a local, uncommitted change that fills a Dictionary
## `audit_usec` on the Spells autoload (usec by carrier id, or by `#part` for the rest of the step);
## without it the line is left out, and the spells' whole step is still printed.

const IDLE_ROW: Dictionary = {"label": "1p idle", "players": 1, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "idle": true, "carrier": &""}
## Every carrier card but the wisps (measured in wisp_swarm_runner.gd); `--carriers=` takes these ids.
const CARDS: Array[StringName] = [&"atom", &"beam", &"black_hole", &"bolt", &"chakram", &"claws", &"dash", &"field", &"flail", &"hammer", &"javelin", &"katana", &"leap", &"lob", &"pool", &"portal", &"pulse", &"rocket", &"rune", &"saw", &"scythe", &"spray", &"swap", &"teleport", &"wall", &"whip"]
## The cards whose carrier has another id (`Carrier.id()`, how `Spells._carriers` is keyed).
const CARRIER_OF: Dictionary[StringName, StringName] = {&"bolt": &"atom", &"scythe": &"swing", &"katana": &"swing"}
## Each row carrier's count of its live things; a carrier not listed keeps no rows of its own.
const COUNT_OF: Dictionary[StringName, StringName] = {
	&"beam": &"beam_count", &"black_hole": &"hole_count", &"chakram": &"throw_count", &"claws": &"rake_count", &"field": &"field_count", &"flail": &"whirl_count",
	&"javelin": &"thrust_count", &"lob": &"lob_count", &"pool": &"pool_count", &"portal": &"portal_count",
	&"pulse": &"pulse_count", &"saw": &"disc_count", &"hammer": &"slam_count", &"swing": &"swing_count",
	&"whip": &"lash_count",
}

## `--with=<card>`: each wizard's second staff casts this carrier card instead (two carriers in one
## fight: a wall and a shot carrier, the hit pass with walls down); "" for both staffs alike.
var _with: StringName = &""
## Bigger cards before the carrier in each wizard's first staff (`--bigger=`; the owner, 2026-12-18: a
## hammer four times Bigger is the impact look's worst case).
var _bigger: int = 0
var _row_sum: int = 0
var _row_peak: int = -1
var _samples: int = 0
var _ticks: PackedInt32Array = PackedInt32Array()
var _tick_seen: int = -1
var _spells_seen: int = 0
var _spells_usec: int = 0
var _feel_parts: PackedInt64Array = PackedInt64Array()


func _init() -> void:
	var cards: Array[StringName] = CARDS.duplicate()
	var counts: Array[int] = [1, 4]
	var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	for arg: String in args:
		if arg.begins_with("--carriers="):
			cards.clear()
			for id: String in arg.trim_prefix("--carriers=").split(","):
				cards.append(StringName(id))
		elif arg.begins_with("--with="):
			_with = StringName(arg.trim_prefix("--with="))
		elif arg.begins_with("--bigger="):
			_bigger = clampi(int(arg.trim_prefix("--bigger=")), 0, 8)
		elif arg.begins_with("--players="):
			counts.clear()
			for n: String in arg.trim_prefix("--players=").split(","):
				# One to four seats.
				if int(n) >= 1 and int(n) <= 4:
					counts.append(int(n))
	var table: Array[Dictionary] = [IDLE_ROW]
	for card: StringName in cards:
		for n: int in counts:
			table.append({"label": "%dp %s" % [n, card] + ("+%s" % _with if _with != &"" else "") + (" x%d bigger" % _bigger if _bigger > 0 else ""), "players": n, "enemies": 40, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "fill": 0, "carrier": card})
	rows = table
	fixed_frames = true
	warm_up = 2.0
	measure = 6.0
	scenarios = []
	for index in table.size():
		scenarios.append(index)
	result_word = "CARRIERS"


## The staffs this scenario's carrier is cast from (set here: the stress run asks for the hands just
## before it hands each wizard `staffs`).
func _stress_hands() -> Array[StaffBase]:
	var card: StringName = rows[scenarios[_current]].get("carrier", &"")
	var build: Array[StringName] = [&"nova", &"penta"]
	for n in _bigger:
		build.append(&"bigger")
	build.append(card if card != &"" else &"bolt")
	var other: Array[StringName] = build
	if _with != &"":
		other = [&"nova", &"penta", _with]
	var both: Array = [build, other]
	staffs = [both, both, both, both]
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


func _measuring_started() -> void:
	_row_sum = 0
	_row_peak = -1
	_samples = 0
	_ticks.clear()
	_tick_seen = -1
	_spells_usec = 0
	_feel_parts = PackedInt64Array()
	var spells: Node = get_tree().root.get_node_or_null("Spells")
	if spells != null and spells.get(&"audit_usec") != null:
		(spells.get(&"audit_usec") as Dictionary).clear()
	if _feel != null and _feel.has_method(&"profile_parts"):
		_feel.call(&"profile_parts", Time.get_ticks_usec)


## The scenario's carrier's live things now (its count in COUNT_OF), or -1 for none kept in rows.
func _row_count() -> int:
	var spells: Node = get_tree().root.get_node_or_null("Spells")
	if spells == null or _current < 0 or _current >= scenarios.size():
		return -1
	var card: StringName = rows[scenarios[_current]].get("carrier", &"")
	var id: StringName = CARRIER_OF.get(card, card)
	var count: StringName = COUNT_OF.get(id, &"")
	var raw: Variant = spells.get(&"_carriers")
	if count == &"" or not raw is Dictionary:
		return -1
	var carrier: Object = (raw as Dictionary).get(id) as Object
	return int(carrier.call(count)) if carrier != null and carrier.has_method(count) else -1


func _process(delta: float) -> void:
	super(delta)
	if not _measuring:
		return
	var count: int = _row_count()
	_row_sum += maxi(count, 0)
	_row_peak = maxi(_row_peak, count)
	_samples += 1
	_note_tick()
	if _feel != null:
		var parts: PackedInt64Array = _feel.get(&"step_profile")
		_feel_parts.resize(parts.size())
		for n in parts.size():
			_feel_parts[n] += parts[n]
		parts.fill(0)
		_feel.set(&"step_profile", parts)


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
	var frames: float = maxf(1.0, float(_ticks.size()))
	var sum: int = 0
	for t in _ticks:
		sum += t
	if _row_peak >= 0:
		print("BENCH: carrier %s: things mean %.1f peak %d (its count, over %d frames)" % [label, _row_sum / n, _row_peak, _samples])
	else:
		print("BENCH: carrier %s: no rows of its own (over %d frames)" % [label, _samples])
	print("BENCH: carrier %s: a frame's ticks mean %.3f ms; the spells' steps %.3f ms a frame" % [label, sum / frames / 1000.0, _spells_usec / frames / 1000.0])
	var spells: Node = get_tree().root.get_node_or_null("Spells")
	var audit: Variant = spells.get(&"audit_usec") if spells != null else null
	if audit is Dictionary and not (audit as Dictionary).is_empty():
		var parts := PackedStringArray()
		var keys: Array = (audit as Dictionary).keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(audit[a]) > int(audit[b]))
		for key: Variant in keys:
			var ms: float = int(audit[key]) / frames / 1000.0
			if ms >= 0.005:
				parts.append("%s %.3f" % [key, ms])
		print("BENCH: carrier %s: spells step by part (ms a frame): %s" % [label, ", ".join(parts)])
	if _feel != null and not _feel_parts.is_empty():
		var names: PackedStringArray = _feel.get(&"PROFILE_PARTS")
		var by_part := PackedStringArray()
		var feel_total: int = 0
		for k in _feel_parts.size():
			feel_total += _feel_parts[k]
			by_part.append("%s %.3f" % [names[k] if k < names.size() else str(k), _feel_parts[k] / 1000.0 / n])
		print("BENCH: carrier %s: Feel step %.3f ms a frame, by part: %s" % [label, feel_total / 1000.0 / n, ", ".join(by_part)])
		_feel.set(&"step_profile", PackedInt64Array())
