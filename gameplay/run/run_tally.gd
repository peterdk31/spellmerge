class_name RunTally
extends RefCounted
## The run's tally (docs/milestones/run-loop.md, RL9, "The run's end"): for each seat its foes downed,
## damage dealt and taken, coins gathered and spent, cards picked up, merges, rooms cleared and times
## downed, and for the run its seed, definition, biome style, time in ticks and outcome. The Run
## area's state (hashed, saved in snapshots with no code of its own), renewed at every run's start.
##
## The counters are one fixed-size array (SEATS rows of STATS), added to in place, never allocated per
## hit. A seat takes part (`played`, a bit each) once anything is counted for it or it stands at the
## end. "The best of the party's" is worked out once, at the end (`rows`), never while counting.
## It knows nothing of actors: the Run area maps an actor to its seat through the actor table and hands
## this the seat.

const SEATS: int = 4

## The stats, by their place in a seat's row.
enum Stat { FOES, DEALT, TAKEN, COINS_GATHERED, COINS_SPENT, CARDS, MERGES, ROOMS, DOWNED }
const STATS: int = 9
## Each stat's key in a summary row's `stats` (`rows`), in Stat's order.
const KEYS: Array[StringName] = [&"foes", &"dealt", &"taken", &"coins_gathered", &"coins_spent", &"cards", &"merges", &"rooms", &"downed"]
## The stats where less is the party's best (damage taken, times downed); more is, for the rest.
const LESS_IS_BEST: Array[int] = [Stat.TAKEN, Stat.DOWNED]

## The run's outcome: none yet, lost, won.
const OUTCOME_NONE: int = -1
const OUTCOME_DEFEAT: int = 0
const OUTCOME_VICTORY: int = 1

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"counts", &"played", &"run_seed", &"run_id", &"biome", &"began_at", &"outcome", &"ended_at", &"last_foe"]

## The counters, seat * STATS + stat. Damage is a float; every other stat a whole count kept in it.
var counts: PackedFloat64Array = _zeros()
## The seats that took part, a bit each.
var played: int = 0
## The run: its seed, its definition, its biome's style, and the tick it began on.
var run_seed: int = 0
var run_id: StringName = &""
var biome: StringName = &""
var began_at: int = 0
## How it ended (OUTCOME_*), and the tick it did.
var outcome: int = OUTCOME_NONE
var ended_at: int = 0
## Who met the party after its last boss (`last_foe_called`; empty: nobody): the run is won only when that one falls.
var last_foe: StringName = &""


static func _zeros() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(SEATS * STATS)
	out.fill(0.0)
	return out


## A run began: `the_seed`, its definition `id`, its biome's style `style`, on tick `tick`. The counters
## start from nothing.
func begin(the_seed: int, id: StringName, style: StringName, tick: int) -> void:
	counts.fill(0.0)
	played = 0
	run_seed = the_seed
	run_id = id
	biome = style
	began_at = tick
	outcome = OUTCOME_NONE
	ended_at = 0
	last_foe = &""


## A saved run goes on: its clock counts from nothing again, at `sim`'s rate, so the ticks it was saved
## with are behind its beginning.
func go_on(start: RunStart, sim: Sim) -> void:
	if start != null:
		began_at = sim.tick - roundi(float(start.ticks - began_at) * float(sim.rules.sim_rate) / float(start.rate))


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "" if counts.size() == SEATS * STATS else "counts not one for each player and number"


## True while it counts: a run begun and not ended.
func counting() -> bool:
	return run_id != &"" and outcome == OUTCOME_NONE


## Add `amount` to seat `seat`'s stat `stat` (nothing for a seat outside 0-3, or once the run ended).
func add(seat: int, stat: int, amount: float = 1.0) -> void:
	if seat < 0 or seat >= SEATS or stat < 0 or stat >= STATS or not counting():
		return
	counts[seat * STATS + stat] += amount
	played |= 1 << seat


## Seat `seat` takes part (it stands, so it has a row even with nothing counted).
func mark(seat: int) -> void:
	if seat >= 0 and seat < SEATS:
		played |= 1 << seat


func has_played(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and played & (1 << seat) != 0


## The seats that took part by their stat `stat`, the most first, in whole numbers as the summary shows them (equal:
## the lower seat first).
func best_at(stat: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for seat in SEATS:
		if not has_played(seat):
			continue
		var at: int = 0
		while at < out.size() and _whole(out[at], stat) >= _whole(seat, stat):
			at += 1
		out.insert(at, seat)
	return out


## Seat `seat`'s stat `stat` now.
func value(seat: int, stat: int) -> float:
	if seat < 0 or seat >= SEATS or stat < 0 or stat >= STATS:
		return 0.0
	return counts[seat * STATS + stat]


## The run ended on tick `tick`: won (`victory`) or lost. Counting stops; once only.
func finish(victory: bool, tick: int) -> void:
	if outcome != OUTCOME_NONE:
		return
	outcome = OUTCOME_VICTORY if victory else OUTCOME_DEFEAT
	ended_at = tick


## The run's time in ticks (to its end, or to `tick` while it runs).
func ticks(tick: int = -1) -> int:
	return maxi((ended_at if outcome != OUTCOME_NONE else tick) - began_at, 0)


## The summary, plain values only: a row for each seat that took part, in seat order. Each holds
## `seat`, the run's `victory`, `ticks`, `seed`, `run`, `biome`, `last_foe` and `players` (the seats in the
## summary), its `stats` (KEYS to whole numbers, damage rounded), and the party's best of each
## (`best`: KEYS to the best value, `best_seat`: KEYS to the first seat holding it; `leads`: the keys
## this seat holds the best of, ties included, none while alone).
func rows() -> Array[Dictionary]:
	var seats: Array[int] = []
	for seat in SEATS:
		if has_played(seat):
			seats.append(seat)
	var best: Dictionary = {}
	var best_seat: Dictionary = {}
	for stat in STATS:
		var top: int = 0
		var holder: int = -1
		for seat: int in seats:
			var own: int = _whole(seat, stat)
			if holder < 0 or (own < top if LESS_IS_BEST.has(stat) else own > top):
				top = own
				holder = seat
		best[KEYS[stat]] = top
		best_seat[KEYS[stat]] = holder
	var out: Array[Dictionary] = []
	for seat: int in seats:
		var stats: Dictionary = {}
		var leads: Array[StringName] = []
		for stat in STATS:
			var own: int = _whole(seat, stat)
			stats[KEYS[stat]] = own
			if seats.size() > 1 and own == int(best[KEYS[stat]]):
				leads.append(KEYS[stat])
		out.append({
			"seat": seat,
			"victory": outcome == OUTCOME_VICTORY,
			"ticks": ticks(),
			"seed": run_seed,
			"run": run_id,
			"biome": biome,
			"last_foe": last_foe,
			"players": seats.size(),
			"stats": stats,
			"best": best.duplicate(),
			"best_seat": best_seat.duplicate(),
			"leads": leads,
		})
	return out


func _whole(seat: int, stat: int) -> int:
	return roundi(value(seat, stat))
