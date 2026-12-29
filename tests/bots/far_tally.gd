extends RefCounted
## What a boss's fight asks of players who keep far away (far_fights.gd), counted by the boss's phase, and the tables of
## many such fights. It only counts what it is told; the runner looks at the game.
##
## - **Quiet:** the share of a player's time in which nothing threatens them (tests/support/threat_reader.gd), the
##   longest such stretch of one of them, and how much of the time the boss was open (dazed, or resting for them to hit).
## - **An attack** begins as the boss (any body of it) starts one and ends as it lets go of it. The gap is from the end of
##   the last to the first wind-up of the next, with none of its bodies in an attack; it reaches the far player when
##   anything of it threatens one.
## - **Lost:** the health the players lost a minute, each.
## - **Shots:** where the players' shots ended: on the boss, on it while it cannot be hurt, stopped by the front it
##   carries, on others (adds, props), on a wall, nowhere. One that pierces is told at every body it strikes and again
##   at its end.

const FATES: Array[StringName] = [&"hit", &"shut", &"front", &"others", &"wall", &"missed"]

var record: Dictionary = {}
## By seat, the seconds nothing threatens them now.
var _quiet_for := PackedFloat32Array()
## The phase of the tick before: a quiet stretch is told within one.
var _quiet_in: int = 0
var _attacks: Array[Dictionary] = []


func begin(boss: StringName, players: int, build: StringName, dice: int, health: float) -> void:
	record = {"boss": String(boss), "players": players, "build": String(build), "seed": dice, "health": health, "damage": 0.0, "seconds": 0.0, "fell": false, "pushed": 0, "hits": 0, "unseen": 0, "took": [], "by": {}, "phases": [], "attacks": {}}
	_attacks.clear()
	_quiet_in = 0
	_quiet_for.resize(players)
	_quiet_for.fill(0.0)


func phase(at: int) -> Dictionary:
	var phases: Array = record["phases"]
	while phases.size() <= at:
		var shots: Dictionary = {}
		for fate in FATES:
			shots[String(fate)] = 0
		phases.append({"seconds": 0.0, "seats": 0.0, "quiet": 0.0, "longest": 0.0, "open": 0.0, "lost": 0.0, "attacks": 0, "gaps": [], "winds": [], "shots": shots})
	return phases[at]


## A tick of the fight.
func tick(at: int, delta: float, open: bool) -> void:
	if at != _quiet_in:
		_quiet_for.fill(0.0)
		_quiet_in = at
	record["seconds"] += delta
	phase(at)["seconds"] += delta
	phase(at)["open"] += delta if open else 0.0


## The same tick for the player at `seat`: the attacks that threaten them (`ThreatReader.threats`), and what they lost.
func seat_tick(at: int, delta: float, seat: int, by: PackedInt32Array, lost: float) -> void:
	var now: Dictionary = phase(at)
	now["seats"] += delta
	now["lost"] += lost
	if by.is_empty():
		_quiet_for[seat] += delta
		now["quiet"] += delta
		now["longest"] = maxf(now["longest"], _quiet_for[seat])
	else:
		_quiet_for[seat] = 0.0
	for number in by:
		if number >= 0 and number < _attacks.size() and not _attacks[number]["reached"]:
			_attacks[number]["reached"] = true
			record["attacks"][_attacks[number]["name"]]["reached"] += 1


## An attack begins: its number.
func attack(at: int, name: String) -> int:
	phase(at)["attacks"] += 1
	_row_of(name)["made"] += 1
	_attacks.append({"name": name, "reached": false})
	return _attacks.size() - 1


func _row_of(name: String) -> Dictionary:
	var all: Dictionary = record["attacks"]
	if not all.has(name):
		all[name] = {"made": 0, "reached": 0, "winds": []}
	return all[name]


func gap(at: int, seconds: float) -> void:
	phase(at)["gaps"].append(snappedf(seconds, 0.01))


func wound(at: int, name: String, seconds: float) -> void:
	phase(at)["winds"].append(snappedf(seconds, 0.01))
	# (Told before the attack itself is counted, the first time.)
	if name != "":
		_row_of(name)["winds"].append(snappedf(seconds, 0.01))


func shot(at: int, fate: StringName, count: int = 1) -> void:
	phase(at)["shots"][String(fate)] += count


## What attack `number` (`attack`) is called; "" for none of them.
func name_of(number: int) -> String:
	return _attacks[number]["name"] if number >= 0 and number < _attacks.size() else ""


## A hit on a player: whether anything had threatened them just before, what it took, and what struck.
func struck(seen: bool, amount: float, by: String) -> void:
	var of: Dictionary = record["by"]
	if not of.has(by):
		of[by] = []
	of[by].append(snappedf(amount, 0.1))
	record["took"].append(snappedf(amount, 0.1))
	record["hits"] += 1
	record["unseen"] += 0 if seen else 1


## Every figure of `parts` (phases) as one.
static func summed(parts: Array) -> Dictionary:
	var out: Dictionary = {}
	for part: Dictionary in parts:
		for key: String in part:
			if key == "longest":
				out[key] = maxf(out.get(key, 0.0), part[key])
			elif part[key] is Array:
				out[key] = (out.get(key, []) as Array) + (part[key] as Array)
			elif part[key] is Dictionary:
				var shots: Dictionary = (out.get(key, {}) as Dictionary).duplicate()
				for fate: String in part[key]:
					shots[fate] = shots.get(fate, 0) + part[key][fate]
				out[key] = shots
			else:
				out[key] = out.get(key, 0) + part[key]
	return out


static func median(of: Array) -> float:
	if of.is_empty():
		return 0.0
	var sorted: Array = of.duplicate()
	sorted.sort()
	@warning_ignore("integer_division")
	return sorted[sorted.size() / 2]


## A wizard's most health with nothing bought: a full bar.
const BAR: float = 100.0
const HEAD: String = "| Boss | Players | Phase | Seconds | Quiet % | Longest quiet s | Open % | Gap s | Wind-up s | Attacks a min | Lost a min | Lost a fight, bars | Hit % | Shut % | Front % | Others % | Wall % | Missed % |"


## The tables of `records`: a row for each boss and number of players, the quietest first, then its phases; and every
## attack with how often it reaches a far player, and every one that struck with what a hit took.
static func tables(records: Array[Dictionary], by_phase: bool = true) -> PackedStringArray:
	var groups: Dictionary[String, Array] = {}
	for one in records:
		var key: String = "%s | %d" % [one["boss"], int(one["players"])]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(one)
	var rows: Array[Dictionary] = []
	for key: String in groups:
		var phases: Array = []
		for one: Dictionary in groups[key]:
			phases.append_array(one["phases"])
		rows.append({"key": key, "all": summed(phases)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _share(a["all"], "quiet", "seats") > _share(b["all"], "quiet", "seats"))
	var out := PackedStringArray([HEAD, "|" + "---|".repeat(HEAD.count("|") - 1)])
	for row in rows:
		var fights: Array = groups[row["key"]]
		out.append(_line(row["key"], "all (%d of %d fell, %d phases pushed on)" % [fights.filter(func(one: Dictionary) -> bool: return one["fell"]).size(), fights.size(), fights.reduce(func(sum: int, one: Dictionary) -> int: return sum + int(one["pushed"]), 0)], row["all"], fights.size()))
		var most: int = fights.map(func(one: Dictionary) -> int: return (one["phases"] as Array).size()).max()
		for at in (most if by_phase else 0):
			var parts: Array = []
			for one: Dictionary in fights:
				if at < (one["phases"] as Array).size() and one["phases"][at]["seconds"] > 0.0:
					parts.append(one["phases"][at])
			if not parts.is_empty():
				out.append(_line(row["key"], str(at + 1), summed(parts), parts.size()))
	out.append_array(["", "| Boss | Players | Attack | Made | Reaches the far player % | Wind-up s |", "|---|---|---|---|---|---|"])
	for row in rows:
		var all: Dictionary = {}
		for one: Dictionary in groups[row["key"]]:
			for name: String in one["attacks"]:
				all[name] = summed([all.get(name, {}), one["attacks"][name]])
		for name: String in all:
			out.append("| %s | %s | %d | %.0f | %.2f |" % [row["key"], name, int(all[name]["made"]), 100.0 * _share(all[name], "reached", "made"), median(all[name]["winds"])])
	out.append_array(["", "| Boss | Players | Struck by | Hits | Each | The hardest |", "|---|---|---|---|---|---|"])
	for row in rows:
		var of: Dictionary = {}
		for one: Dictionary in groups[row["key"]]:
			for by: String in one.get("by", {}):
				of[by] = (of.get(by, []) as Array) + (one["by"][by] as Array)
		var names: Array = of.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return (of[a] as Array).max() > (of[b] as Array).max())
		for by: String in names:
			out.append("| %s | %s | %d | %.0f | %.0f |" % [row["key"], by, (of[by] as Array).size(), median(of[by]), (of[by] as Array).max()])
	out.append("")
	for row in rows:
		var fights: Array = groups[row["key"]]
		var sum: Dictionary = {"hits": 0.0, "unseen": 0.0, "damage": 0.0, "health": 0.0, "seconds": 0.0}
		for one: Dictionary in fights:
			for what: String in sum:
				sum[what] += one[what]
		var took: Array = []
		for one: Dictionary in fights:
			took.append_array(one["took"])
		out.append("%s: health %.0f, %.0f damage a second of all players, %d hits taken of %.0f each (the hardest %.0f), %.0f%% of them by something not read as a threat" % [row["key"].replace(" |", ","), sum["health"] / fights.size(), sum["damage"] / maxf(sum["seconds"], 1.0), sum["hits"], median(took), took.max() if not took.is_empty() else 0.0, 100.0 * sum["unseen"] / maxf(sum["hits"], 1.0)])
	return out


static func _line(key: String, what: String, of: Dictionary, fights: int) -> String:
	var shots: Dictionary = of["shots"]
	var ended: float = 0.0
	for fate: String in shots:
		ended += shots[fate]
	var ends := PackedStringArray()
	for fate in FATES:
		ends.append("%.0f" % (100.0 * shots[String(fate)] / maxf(ended, 1.0)))
	return "| %s | %s | %.0f | %.0f | %.1f | %.0f | %.2f | %.2f | %.0f | %.0f | %.1f | %s |" % [key, what, of["seconds"] / fights, 100.0 * _share(of, "quiet", "seats"), of["longest"], 100.0 * _share(of, "open", "seconds"), median(of["gaps"]), median(of["winds"]), 60.0 * _share(of, "attacks", "seconds"), 60.0 * _share(of, "lost", "seats"), _share(of, "lost", "seats") * of["seconds"] / fights / BAR, " | ".join(ends)]


static func _share(of: Dictionary, part: String, whole: String) -> float:
	return of[part] / maxf(of[whole], 0.001)
