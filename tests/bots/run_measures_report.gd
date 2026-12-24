extends SceneTree
## The table of the measured runs (tests/bots/playtest.gd `--measure`; docs/milestones/chamber-runs.md,
## "What the trial decides"): a column for each run definition, way of playing and number of bots, a row
## for each measure, as Markdown. It reads every record in user://run_measures, so clear that folder
## before a new set.
##
##   godot --headless --path . --script res://tests/bots/run_measures_report.gd
##
## A figure is the median of the runs that came to it, with the least and the most of them, and `n of m`
## where not every run did. A level's fights are counted only where its boss fell, and the fights before a
## boss only where that boss was met (a run lost before says nothing of them).

const MEASURES_DIR: String = "user://run_measures"
## A pocket world's depth in a record (run_measures.gd, POCKET).
const POCKET: int = -2


func _initialize() -> void:
	var records: Array[Dictionary] = []
	var names: PackedStringArray = DirAccess.get_files_at(MEASURES_DIR)
	names.sort()
	for name: String in names:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MEASURES_DIR.path_join(name)))
		if parsed is Dictionary:
			records.append(parsed as Dictionary)
	for line: String in table(records):
		print(line)
	quit(0 if not records.is_empty() else 1)


## The table's lines for `records` (run_measures.gd, `record`), columns in the order first met.
static func table(records: Array[Dictionary]) -> PackedStringArray:
	var columns: Dictionary[String, Array] = {}
	for record: Dictionary in records:
		var column: String = "%s, %s, %d bot%s" % [record["run"], record["bots"], int(record["players"]), "" if int(record["players"]) == 1 else "s"]
		if not columns.has(column):
			columns[column] = []
		columns[column].append(record)
	var levels: int = 0
	for record: Dictionary in records:
		levels = maxi(levels, (record["levels"] as Array).size())
	var rows: Array[PackedStringArray] = [PackedStringArray(["Measure"])]
	var measures: Array[Array] = [
		["Runs: won, lost, out of time", _outcomes],
		["Seconds to the first new card or staff", _median_of.bind(func(r: Dictionary) -> float: return float(r["first_new"]), 1.0, 0)],
		["Build changes a minute, a wizard", _median_of.bind(_changes_a_minute, 1.0, 2)],
		["Share of time in a fight, %", _median_of.bind(_fight_share, 100.0, 0)],
	]
	var last: int = levels - 1
	for level in levels:
		measures.append(["Fights cleared in level %d" % (level + 1), _median_of.bind(_level_fights.bind(level, "fights", "boss_down"), 1.0, 0)])
		measures.append(["Fights cleared before level %d's boss" % (level + 1), _median_of.bind(_level_fights.bind(level, "fights_before_boss", "boss_begun"), 1.0, 0)])
		measures.append(["Fight rooms on level %d's map" % (level + 1), _median_of.bind(_level_figure.bind(level, "held"), 1.0, 0)])
		if records.any(func(r: Dictionary) -> bool: return _mini_figure(r, level, "begun") >= 0.0):
			measures.append(["Minutes to level %d's mini boss" % (level + 1), _median_of.bind(_mini_figure.bind(level, "begun"), 1.0 / 60.0, 1)])
			measures.append(["Seconds level %d's mini boss took" % (level + 1), _median_of.bind(_mini_seconds.bind(level), 1.0, 0)])
			measures.append(["Level %d's mini boss's health" % (level + 1), _median_of.bind(_mini_figure.bind(level, "health"), 1.0, 0)])
			measures.append(["Downs at level %d's mini boss" % (level + 1), _median_of.bind(_mini_figure.bind(level, "downs"), 1.0, 0)])
		measures.append(["Minutes to level %d's boss" % (level + 1), _median_of.bind(_level_figure.bind(level, "boss_begun"), 1.0 / 60.0, 1)])
	measures.append(["Cards a wizard got before the last boss", _median_of.bind(_cards_at.bind(last), 1.0, 0)])
	measures.append(["Coins a wizard had left at the last boss", _median_of.bind(_at_boss.bind(last, "coins"), 1.0, 0)])
	measures.append(["A wizard's health at the last boss, %", _median_of.bind(_at_boss.bind(last, "health"), 100.0, 0)])
	measures.append(["The last boss's health", _median_of.bind(_boss_health.bind(last), 1.0, 0)])
	measures.append(["Minutes the last boss took, where it fell", _median_of.bind(_boss_seconds.bind(last), 1.0 / 60.0, 1)])
	measures.append(["Minutes, a run won", _median_of.bind(_won_seconds, 1.0 / 60.0, 1)])
	measures.append(["Downs a run", _median_of.bind(func(r: Dictionary) -> float: return float((r["down_depths"] as Array).size()), 1.0, 0)])
	measures.append(["Downs by depth (depth: downs)", _downs_by_depth])
	measures.append(["Runs lost, by the depth of the last down", _lost_by_depth])
	for measure: Array in measures:
		rows.append(PackedStringArray([measure[0]]))
	for column: String in columns:
		rows[0].append(column)
		for at in measures.size():
			rows[at + 1].append((measures[at][1] as Callable).call(columns[column]))
	var lines := PackedStringArray()
	for at in rows.size():
		lines.append("| " + " | ".join(rows[at]) + " |")
		if at == 0:
			lines.append("| " + " | ".join(range(rows[0].size()).map(func(_i: int) -> String: return "---")) + " |")
	return lines


## The median of `figure` (a run's number, below 0: it never came to it) over `runs`, times `scale`, to
## `digits` decimals, with the least and the most.
static func _median_of(runs: Array, figure: Callable, scale: float, digits: int) -> String:
	var figures: Array[float] = []
	for run: Dictionary in runs:
		var value: float = figure.call(run)
		if value >= 0.0:
			figures.append(value * scale)
	if figures.is_empty():
		return "none"
	figures.sort()
	var half: int = figures.size() / 2
	var median: float = figures[half] if figures.size() % 2 == 1 else (figures[half - 1] + figures[half]) / 2.0
	var text: String = "%.*f (%.*f to %.*f)" % [digits, median, digits, figures[0], digits, figures[-1]]
	return text if figures.size() == runs.size() else "%s, %d of %d" % [text, figures.size(), runs.size()]


static func _changes_a_minute(run: Dictionary) -> float:
	var changes: float = 0.0
	for kind: String in run["changes"]:
		changes += float(run["changes"][kind])
	return changes / maxf(float(run["seat_seconds"]) / 60.0, 0.001)


static func _fight_share(run: Dictionary) -> float:
	return float(run["fight_seconds"]) / maxf(float(run["seat_seconds"]), 0.001)


static func _won_seconds(run: Dictionary) -> float:
	return float(run["seconds"]) if run["outcome"] == "won" else -1.0


## A level's count under `key`, where the run came to its `moment` (`boss_begun`, `boss_down`).
static func _level_fights(run: Dictionary, level: int, key: String, moment: String) -> float:
	return _level_figure(run, level, key) if _level_figure(run, level, moment) >= 0.0 else -1.0


static func _level_figure(run: Dictionary, level: int, key: String) -> float:
	var levels: Array = run["levels"]
	return float(levels[level][key]) if level < levels.size() else -1.0


## Of level `level`'s mini boss (`mini_boss`: `begun`, `down`, `health`, `downs`); -1 where none was met.
static func _mini_figure(run: Dictionary, level: int, key: String) -> float:
	var levels: Array = run["levels"]
	return float((levels[level].get("mini_boss", {}) as Dictionary).get(key, -1.0)) if level < levels.size() else -1.0


static func _mini_seconds(run: Dictionary, level: int) -> float:
	var down: float = _mini_figure(run, level, "down")
	return down - _mini_figure(run, level, "begun") if down >= 0.0 else -1.0


## What the party had as level `level`'s boss's fight began; -1 where it was never met, or the record
## has no such measure.
static func _at_boss(run: Dictionary, level: int, key: String) -> float:
	if _level_figure(run, level, "boss_begun") < 0.0:
		return -1.0
	return float((run["levels"][level].get("at_boss", {}) as Dictionary).get(key, -1.0))


static func _cards_at(run: Dictionary, level: int) -> float:
	if _level_figure(run, level, "boss_begun") < 0.0:
		return -1.0
	var had: Dictionary = run["levels"][level].get("at_boss", {})
	return float((had["changes"] as Dictionary).get("card", 0)) / float(run["players"]) if had.has("changes") else -1.0


static func _boss_health(run: Dictionary, level: int) -> float:
	var health: float = float(run["levels"][level].get("boss_health", 0.0)) if level < (run["levels"] as Array).size() else 0.0
	return health if health > 0.0 else -1.0


static func _boss_seconds(run: Dictionary, level: int) -> float:
	var down: float = _level_figure(run, level, "boss_down")
	return down - _level_figure(run, level, "boss_begun") if down >= 0.0 else -1.0


static func _outcomes(runs: Array) -> String:
	var counts: Dictionary[String, int] = {"won": 0, "lost": 0, "timeout": 0}
	for run: Dictionary in runs:
		counts[run["outcome"]] += 1
	return "%d, %d, %d" % [counts["won"], counts["lost"], counts["timeout"]]


static func _downs_by_depth(runs: Array) -> String:
	var counts: Dictionary[int, int] = {}
	for run: Dictionary in runs:
		for depth: float in run["down_depths"]:
			counts[int(depth)] = counts.get(int(depth), 0) + 1
	return _by_depth(counts)


static func _lost_by_depth(runs: Array) -> String:
	var counts: Dictionary[int, int] = {}
	for run: Dictionary in runs:
		var depths: Array = run["down_depths"]
		if run["outcome"] == "lost" and not depths.is_empty():
			counts[int(depths[-1])] = counts.get(int(depths[-1]), 0) + 1
	return _by_depth(counts)


static func _by_depth(counts: Dictionary[int, int]) -> String:
	if counts.is_empty():
		return "none"
	var depths: Array[int] = counts.keys()
	depths.sort()
	var parts := PackedStringArray()
	for depth: int in depths:
		parts.append("%s: %d" % ["a pocket" if depth == POCKET else ("not joined" if depth < 0 else str(depth)), counts[depth]])
	return ", ".join(parts)
