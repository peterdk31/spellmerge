extends RefCounted
## The playtest's long bench's meta tally (meta progression MP15, docs/milestones/meta-progression.md,
## "Balance: a first sketch"; tests/bots/playtest.gd, `--runs`): what each run did for the save, what
## the bots bought at the hub before it, and at the end how much of everything is owned and the pace
## measured. It hears the game's events only (as the HUD's save keeper and run-end line do) and reads
## the hub's meta as Progression tells it (`hub_meta_told`); it changes nothing. Its lines start
## `BENCH`.
##
## - **A run** (`run_line`): the Runedust taken, the blueprints found (kept), the folk rescued, the
##   deeds done (the run's line, `meta_told`), its outcome and length, and what the hub's spending
##   before it bought (`place_act_done`, by place).
## - **Owned** (`owned_lines`): by place, the purchases made of all the place offers (`plan`: every
##   rank, blueprint and perk Runedust buys, counted by buying everything in a copy of the meta with
##   every blueprint found and no limit of Runedust, through the rows' own interface, so a new row is
##   counted by being one), the Runedust that buys the rest, the blueprints found, the deeds done.
## - **The pace** (`pace_lines`): the runs to find every blueprint and to gain the Runedust for
##   everything, at the bench's mean a run (the Runedust gained: the runs' piles and the codex's
##   milestones, which the HUD pays between them, so the save's growth: spent and still held).

const SpendScript := preload("res://bench/bots/bot_spend.gd")

## Runedust a copy of the meta is given to count what everything costs (more than all of it).
const RICH: int = 1 << 24
## Purchases a count makes at most (a guard: everything is a few hundred).
const MOST_ACTS: int = 4096

## The hub's meta as Progression last told it (a copy; null before the first hub).
var meta: RunMeta = null
## The run's line as Progression told it at its end (`meta_told`): Runedust, deeds, finds.
var run_dust: int = 0
var run_deeds: Array[StringName] = []
var run_finds: Array[StringName] = []
var run_folk: Array[StringName] = []
var run_told: bool = false
## What the hub's spending bought before this run: by place, each act done, and the Runedust spent.
var bought: Dictionary[StringName, int] = {}
var spent: int = 0
## Acts refused (a bench whose policy asked for what the game refused: said, never retried).
var refused: Array[String] = []
## The bench's totals over its runs.
var runs: int = 0
var won: int = 0
var dust_total: int = 0
var finds_total: int = 0
var spent_total: int = 0
var bought_total: Dictionary[StringName, int] = {}
var deeds_total: Array[StringName] = []


## Hear `events` (the `Events` autoload).
func hear(events: EventBus) -> void:
	events.hub_meta_told.connect(func(told: RunMeta) -> void: meta = told)
	events.meta_told.connect(_on_meta_told)
	events.folk_rescued.connect(func(_seat: int, id: StringName) -> void: run_folk.append(id))


## A new hub's spending begins (what it buys is said with the run after it).
func begin_hub() -> void:
	bought.clear()
	spent = 0


## A new run begins: its line's counts start again.
func begin_run() -> void:
	run_dust = 0
	run_deeds.clear()
	run_finds.clear()
	run_folk.clear()
	run_told = false


## An act the hub's spending asked for came back (`place_act_done`): counted when done (`price` what it
## cost), noted when refused.
func act_done(place: StringName, row: StringName, why: String, price: int) -> void:
	if why != "":
		refused.append("%s %s: %s" % [place, row, why])
		return
	bought[place] = int(bought.get(place, 0)) + 1
	bought_total[place] = int(bought_total.get(place, 0)) + 1
	spent += price
	spent_total += price


## The run's line (`BENCH run <n>: ...`) for run `index` (from 1), its outcome `outcome` ("WON", "LOST",
## "TIMEOUT"), its game seconds, the fights cleared of `fights`, and the times its bosses fell.
func run_line(index: int, outcome: String, seconds: float, cleared: int, fights: int, bosses: Array[String]) -> String:
	runs += 1
	if outcome == "WON":
		won += 1
	dust_total += run_dust
	finds_total += run_finds.size()
	for deed: StringName in run_deeds:
		if not deeds_total.has(deed):
			deeds_total.append(deed)
	var balance: int = meta.runedust if meta != null else 0
	return "BENCH run %d: %s in %.0f game s, %d of %d fights cleared, bosses down at %s; Runedust taken %d; blueprints found %d%s; folk rescued %s; deeds done %s; hub before it bought %s (%d Runedust)%s" % [
		index, outcome, seconds, cleared, fights, ", ".join(bosses) if not bosses.is_empty() else "none",
		run_dust, run_finds.size(), (" (%s)" % ", ".join(run_finds)) if not run_finds.is_empty() else "",
		", ".join(run_folk) if not run_folk.is_empty() else "none",
		", ".join(run_deeds) if not run_deeds.is_empty() else "none",
		_counts(bought), spent, "" if run_told else ", no run line told"] + ("; Runedust in the save after it %d" % balance)


## The end's lines (`BENCH owned ...`): with the hub's meta now and `registry`, by place what is bought
## of all it offers, what buys the rest, the blueprints found, the islets raised, the deeds done.
func owned_lines(registry: Object) -> PackedStringArray:
	var out := PackedStringArray()
	var now: RunMeta = meta if meta != null else RunMeta.new()
	var all: Dictionary = plan(RunMeta.new(), registry)
	var left: Dictionary = plan(now, registry)
	var all_acts: Dictionary = all["acts"]
	var left_acts: Dictionary = left["acts"]
	for place: StringName in all_acts:
		var total: int = int(all_acts[place])
		out.append("BENCH owned at %s: %d of %d bought" % [place, total - int(left_acts.get(place, 0)), total])
	var blueprints: int = int(all_acts.get(&"blueprint_table", 0))
	out.append("BENCH owned blueprints: %d found of %d, %d built" % [now.ids(RunMeta.BLUEPRINTS).size(), blueprints, blueprints - int(left_acts.get(&"blueprint_table", 0))])
	var islets: int = 0
	for place: StringName in SpendScript.places_of(registry):
		for row: PlaceRow in PlaceRow.rows_at(registry, place):
			if row is IsletBase:
				islets += 1
	out.append("BENCH owned islets: %d raised of %d; folk rescued %d" % [now.ids(RunMeta.ISLETS).size(), islets, now.ids(RunMeta.FOLK).size()])
	out.append("BENCH owned deeds: %d done of %d (%s)" % [now.ids(RunMeta.DEEDS).size(), deeds_of(registry).size(), ", ".join(now.ids(RunMeta.DEEDS))])
	out.append("BENCH owned Runedust: %d taken in %d runs, %d spent, %d in the save; everything Runedust buys costs %d, the rest %d (every blueprint found)" % [dust_total, runs, spent_total, now.runedust, int(all["cost"]), int(left["cost"])])
	return out


## The pace measured (`BENCH pace ...`) over `wall_seconds` of play: the mean a run of Runedust gained
## and blueprints found, and at that mean the runs a new save takes to find every blueprint and to gain
## the Runedust for everything it buys.
func pace_lines(registry: Object, wall_seconds: float) -> PackedStringArray:
	var out := PackedStringArray()
	if runs == 0:
		out.append("BENCH pace: no run played")
		return out
	var all: Dictionary = plan(RunMeta.new(), registry)
	var blueprints: int = int((all["acts"] as Dictionary).get(&"blueprint_table", 0))
	var gained: int = spent_total + (meta.runedust if meta != null else 0)
	var dust_mean: float = float(gained) / float(runs)
	var finds_mean: float = float(finds_total) / float(runs)
	var dust_runs: float = float(int(all["cost"])) / dust_mean if dust_mean > 0.0 else INF
	var find_runs: float = float(blueprints) / finds_mean if finds_mean > 0.0 else INF
	out.append("BENCH pace over %d runs (%d won, %.0f wall s a run): %.1f Runedust gained (%.1f of it taken in runs, the rest the codex's) and %.2f blueprints found a run" % [runs, won, wall_seconds / float(runs), dust_mean, float(dust_total) / float(runs), finds_mean])
	out.append("BENCH pace: every blueprint found in about %s runs; the Runedust for everything (%d) in about %s runs; everything owned in about %s runs (deeds aside)" % [
		_runs_text(find_runs), int(all["cost"]), _runs_text(dust_runs), _runs_text(maxf(find_runs, dust_runs))])
	for line: String in refused:
		out.append("BENCH refused: " + line)
	return out


## What buying everything Runedust buys from `from` costs (`cost`) and how many acts it is by place
## (`acts`): a copy of it given every blueprint found and Runedust without end buys, through the rows'
## own interface, every row with a price at every place until none is left.
static func plan(from: RunMeta, registry: Object) -> Dictionary:
	var copy: RunMeta = from.copy()
	copy.set_runedust(RICH)
	var places: Array[StringName] = SpendScript.places_of(registry)
	for row: PlaceRow in PlaceRow.rows_at(registry, &"blueprint_table"):
		if row is BlueprintRow:
			copy.add(RunMeta.BLUEPRINTS, row.row_id())
	var cost: int = 0
	var acts: Dictionary[StringName, int] = {}
	var made: int = 0
	var bought_one: bool = true
	while bought_one and made < MOST_ACTS:
		bought_one = false
		for place: StringName in places:
			for row: PlaceRow in PlaceRow.rows_at(registry, place):
				var price: int = SpendScript.buy_price(row, copy)
				if price > 0 and row.apply(copy, 0) == "":
					cost += price
					acts[place] = int(acts.get(place, 0)) + 1
					made += 1
					bought_one = true
	return {"cost": cost, "acts": acts}


## The deeds of `registry` (every `DeedRule` under `meta`).
static func deeds_of(registry: Object) -> Array[DeedRule]:
	var found: Array[DeedRule] = []
	for resource: Resource in registry.call(&"get_all", &"meta"):
		if resource is DeedRule:
			found.append(resource)
	return found


func _on_meta_told(dust: int, deeds: Array[StringName], finds: Array[StringName], _heartwood: int) -> void:
	# Told at the run's end, and for a run left before it; the last told is the run's.
	run_told = true
	run_dust = dust
	run_deeds.assign(deeds)
	run_finds.assign(finds)


static func _counts(by: Dictionary[StringName, int]) -> String:
	if by.is_empty():
		return "nothing"
	var parts: Array[String] = []
	for place: StringName in by:
		parts.append("%d at %s" % [by[place], place])
	return ", ".join(parts)


static func _runs_text(value: float) -> String:
	return "never" if value == INF else "%.0f" % ceilf(value)
