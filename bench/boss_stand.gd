extends RefCounted
## The boss of a row that measures one of its phases (`play_frames_runner.gd`, "boss_phase"): stood up in it, kept in
## it, and watched while the row is measured, so the row costs what its name says (the owner, 2026-12-28).
##
## - **It stays:** its health lasts LASTS times as long, held in the phase's own share, so nothing the four do ends
##   the phase (nor fills its stagger meter, which goes by its health).
## - **At its full pace:** nothing chills or freezes it. Four bots' ice held the bosses at a tenth to two thirds of
##   their pace, and a row measured one or two of their attacks, played slowly. Here alone: the game's bosses are as
##   they were. What its own attacks cost it stays: a rake whose leap missed lies there dazed, and that is its fight
##   (its meter cannot fill, so no other daze comes).
## - **Whole:** a half that comes off it (`Actor.half_of`) is a body of its own that stands later; it is held and watched
##   as its whole is (`hold_halves`).
## - **In its fight:** the change into a phase (`EnemyPhase.transition`), through which it stands and does nothing, is
##   over before anything is measured (`changes_for`: the row warms up that much longer).
## - **Told:** `report` says what was seen, and what was not as it should be is an error, so that the row counts as not
##   measured (tools/web_budget.py) in place of telling less than its name.

const CombatScript := preload("res://gameplay/combat/combat.gd")

## How many times over a boss's health lasts.
const LASTS: float = 1000.0

## The seconds the change into the phase takes.
var changes_for: float = 0.0

var _label: String = ""
var _phase: int = -1
var _bosses: Array[Actor] = []
var _halves: Array[Actor] = []
## Of the frames watched (a half's too): how many, the bosses' pace summed, and how many saw one in its change or in another phase.
var _seen: int = 0
var _pace: float = 0.0
var _changing: int = 0
var _elsewhere: int = 0
## How many saw one dazed by an attack of its own.
var _spent: int = 0


## Every boss among `bodies` (each that has phases, however it was stood: an entrance, its room, a trial) stands at once
## in the phase `phase` of its data, for the row `label`. How many (one with no such phase is left as it was).
func stand(bodies: Array[Node], label: String, phase: int) -> int:
	_label = label
	_phase = phase
	for body: Node in bodies:
		var boss := body as Actor
		if boss == null or boss.phases == null or phase < 0 or phase >= boss.data.phases.size():
			continue
		boss.spawn_waits = false
		boss.spawn_left = minf(boss.spawn_left, 0.01)
		boss.phases.begin(phase)
		# (After the phase began: it may bring stats of its own.)
		_steady(boss)
		boss.health.health = boss.health.max_health * boss.data.phases[phase].health_below
		changes_for = maxf(changes_for, boss.data.phases[phase].transition)
		_bosses.append(boss)
		print("BENCH: play frames %s: %s stands, phase %d, %.1f s in changing" % [label, boss.data.id, boss.phases.current, changes_for])
	return _bosses.size()


## Each half that came off since is held as its whole is. Every frame from the row's start, before `watch`.
func hold_halves() -> void:
	for boss: Actor in _bosses:
		if not is_instance_valid(boss):
			continue
		for body: Actor in boss.partners:
			if is_instance_valid(body) and body.half_of == boss and not _halves.has(body):
				_steady(body)
				body.health.health = body.health.max_health
				_halves.append(body)
				print("BENCH: play frames %s: its half %s stands" % [_label, body.data.id])


## A measured frame: how each does.
func watch() -> void:
	for boss: Actor in _bosses:
		_seen += 1
		if not is_instance_valid(boss) or boss.phases.current != _phase:
			_elsewhere += 1
			continue
		_watch_pace(boss)
		if boss.controller != null and boss.controller.is_transitioning():
			_changing += 1
	for half: Actor in _halves:
		if is_instance_valid(half):
			_seen += 1
			_watch_pace(half)


func _watch_pace(body: Actor) -> void:
	if body.combat.own_dazed(body, body.id):
		_spent += 1
	else:
		_pace += body.combat.own_pace(body, body.id)


## No ice slows `body` from now on, and its health, and with it its stagger meter, lasts LASTS times as long.
func _steady(body: Actor) -> void:
	body.health.max_health *= LASTS
	body.stats.resist[CombatScript.ST_CHILL] = 1.0


## What was seen of it in the measured time, as a line; what is wrong with it as an error.
func report() -> void:
	print("BENCH: play frames %s: the boss's pace %.2f over %d frames, %d more dazed by its own attacks" % [_label, pace(), _free(), _spent])
	for wrong: String in problems():
		push_error("play frames %s: %s" % [_label, wrong])


## Its mean pace while it was watched and not dazed by itself (1: nothing slowed it).
func pace() -> float:
	return _pace / float(maxi(_free(), 1))


## The frames it was free to act in, as far as its own attacks go.
func _free() -> int:
	return _seen - _elsewhere - _spent


## Why the row does not measure what its name says (none: it does).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if _seen == 0 or _elsewhere > 0:
		found.append("the boss was not in phase %d for %d of %d frames" % [_phase, _elsewhere, _seen])
	if _changing > 0:
		found.append("the boss stood in its change of phase for %d of %d frames" % [_changing, _seen])
	if _spent > 0 and _free() == 0:
		found.append("the boss was dazed all through")
	elif _free() > 0 and pace() < 1.0 - 0.0001:
		found.append("the boss was slowed: its pace %.2f" % pace())
	return found
