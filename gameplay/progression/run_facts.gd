class_name RunFacts
extends RefCounted
## The run's facts (docs/milestones/meta-progression.md, "Deeds"; meta progression MP5): what one run
## did that a deed may ask of it, counted by Progression from the events it hears and read once, at the
## run's end, by each deed's conditions (`DeedRule`, `DeedCondition`). Progression's state (hashed,
## saved in snapshots with no code of its own), renewed at every run's start. Apart from the hub's
## ledger (`MetaLedger`): one area, two lifetimes.
##
## **The facts** (`FACTS`, the names a deed's condition may use; `BY_ID` the ones a condition may
## narrow by `id`):
##
## | Fact | Counts |
## | --- | --- |
## | `won` | 1 if the run was won, else 0 |
## | `players` | the seats the run began with |
## | `rooms` | the rooms the party cleared, each room once |
## | `bosses_down` | bosses downed (by the boss's enemy id) |
## | `reactions_found` | distinct reactions the seats' spells fired (by the reaction's id) |
## | `seats_downed` | distinct seats downed at least once |
## | `pacts_on` | the pacts the run took on at its start |
## | `distinct_builds` | 1 if two or more seats began the run and each on a starter build no other seat began on (MP9), else 0 |
##
## A new fact is a counter here, its name in FACTS (and in BY_ID if it counts by id), and the event it
## is counted from heard by Progression (a trade-off the plan names: "Architecture", "Trade-offs
## kept"); a deed over the facts there are is a file (content/meta/deeds). `problems_of` names a
## deed's condition on a fact that is not one, which `tests/gameplay/progression` checks for every
## deed the content has.
##
## **A dev run** (`dev`, the owner's answer 18): a run in which a dev command was applied does no
## deeds and counts no Runedust (MP5b). Set at the command's tick (or as the run begins, for a
## command since the hub's landing), kept to the run's end.

const WON: StringName = &"won"
const PLAYERS: StringName = &"players"
const ROOMS: StringName = &"rooms"
const BOSSES_DOWN: StringName = &"bosses_down"
const REACTIONS_FOUND: StringName = &"reactions_found"
const SEATS_DOWNED: StringName = &"seats_downed"
const PACTS_ON: StringName = &"pacts_on"
const DISTINCT_BUILDS: StringName = &"distinct_builds"
## Every fact a deed's condition may name.
const FACTS: Array[StringName] = [WON, PLAYERS, ROOMS, BOSSES_DOWN, REACTIONS_FOUND, SEATS_DOWNED, PACTS_ON, DISTINCT_BUILDS]
## The facts counted by id: a condition's `id` narrows them to one (a boss, a reaction).
const BY_ID: Array[StringName] = [BOSSES_DOWN, REACTIONS_FOUND]
## The seats there are.
const SEATS: int = 4

## Whether a run is counted: begun (`begin`) and not yet ended (`finish`).
var begun: bool = false
var ended: bool = false
## Whether a dev command was applied in it (`mark_dev`).
var dev: bool = false
## The facts with one number.
var won: int = 0
var players: int = 0
var pacts_on: int = 0
## The seats downed, a bit each.
var downed_seats: int = 0
## The rooms cleared (their numbers in the run's map), each once.
var rooms_cleared: PackedInt32Array = PackedInt32Array()
## The bosses downed: their ids, and how many of each (`boss_counts`, the same places).
var boss_ids: Array[StringName] = []
var boss_counts: PackedInt32Array = PackedInt32Array()
## The reactions the seats' spells fired, each once.
var reactions: Array[StringName] = []
## The Runedust the run took (the piles taken, MP5b).
var runedust: int = 0
## The blueprints the run kept (taken, MP9), in the order taken: the run's line's finds.
var blueprints: Array[StringName] = []
## Whether the seats' starter builds were counted (`builds_began`), and whether each was its own.
var builds_counted: bool = false
var distinct_builds: int = 0


## Whether `fact` is one a deed may name.
static func knows(fact: StringName) -> bool:
	return FACTS.has(fact)


## What is wrong with `deed`'s conditions as these facts read them, one line each: a fact that is not
## one (`FACTS`), or an `id` on a fact that does not count by id. Its own problems are the deed's
## (`DeedRule.problems`).
static func problems_of(deed: DeedRule) -> PackedStringArray:
	var found := PackedStringArray()
	if deed == null:
		return found
	for condition: DeedCondition in deed.conditions:
		if condition == null:
			continue
		if not knows(condition.fact):
			found.append("The deed '%s' asks of the fact '%s', which the run's facts do not count (gameplay/progression/run_facts.gd, FACTS: %s)." % [deed.id, condition.fact, ", ".join(FACTS)])
		elif condition.id != &"" and not BY_ID.has(condition.fact):
			found.append("The deed '%s' narrows the fact '%s' by the id '%s', but it is not counted by id (only %s are)." % [deed.id, condition.fact, condition.id, ", ".join(BY_ID)])
	return found


## A run began with `seat_count` seats and `pacts` pacts on: counted from nothing.
func begin(seat_count: int, pacts: int) -> void:
	begun = true
	ended = false
	players = maxi(seat_count, 0)
	pacts_on = maxi(pacts, 0)


## True while it counts: a run begun and not ended.
func counting() -> bool:
	return begun and not ended


## The run ended, won or not (`victory`): nothing more is counted.
func finish(victory: bool) -> void:
	if not counting():
		return
	won = 1 if victory else 0
	ended = true


## A dev command was applied: the run does no deeds. Kept until the next run's start.
func mark_dev() -> void:
	dev = true


## Room `room` cleared (counted once).
func room_cleared(room: int) -> void:
	if counting() and not rooms_cleared.has(room):
		rooms_cleared.append(room)


## A boss of the enemy id `id` downed.
func boss_down(id: StringName) -> void:
	if not counting() or id == &"":
		return
	var at: int = boss_ids.find(id)
	if at < 0:
		boss_ids.append(id)
		boss_counts.append(1)
	else:
		boss_counts[at] += 1


## A seat's spell fired the reaction `id` (counted once).
func reaction_found(id: StringName) -> void:
	if counting() and id != &"" and not reactions.has(id):
		reactions.append(id)


## Seat `seat` was downed.
func seat_downed(seat: int) -> void:
	if counting() and seat >= 0 and seat < SEATS:
		downed_seats |= 1 << seat


## The run's seats began on the starter builds `builds` (one a seat with a wizard; MP9): each its own
## when two or more did and no two share one. Counted once a run.
func builds_began(builds: Array[StringName]) -> void:
	if not counting() or builds_counted:
		return
	builds_counted = true
	distinct_builds = 0
	if builds.size() < 2:
		return
	for at in builds.size():
		if builds[at] == &"" or builds.find(builds[at]) != at:
			return
	distinct_builds = 1


## The blueprint of `id` kept in the run (MP9), once.
func keep_blueprint(id: StringName) -> void:
	if counting() and id != &"" and not blueprints.has(id):
		blueprints.append(id)


## `amount` of Runedust taken in the run (MP5b's piles).
func take_dust(amount: int) -> void:
	if counting() and amount > 0:
		runedust += amount


## The fact `fact` now, narrowed to `id` for a fact counted by id (empty: all of it); 0 for a fact
## that is not one.
func value(fact: StringName, id: StringName = &"") -> int:
	match fact:
		WON:
			return won
		PLAYERS:
			return players
		ROOMS:
			return rooms_cleared.size()
		BOSSES_DOWN:
			if id != &"":
				var at: int = boss_ids.find(id)
				return boss_counts[at] if at >= 0 else 0
			var all: int = 0
			for count in boss_counts:
				all += count
			return all
		REACTIONS_FOUND:
			if id != &"":
				return 1 if reactions.has(id) else 0
			return reactions.size()
		SEATS_DOWNED:
			var seats: int = 0
			for seat in SEATS:
				if downed_seats & (1 << seat):
					seats += 1
			return seats
		PACTS_ON:
			return pacts_on
		DISTINCT_BUILDS:
			return distinct_builds
	return 0


## Whether `condition` holds now (a fact that is not one never does).
func holds(condition: DeedCondition) -> bool:
	if condition == null or not knows(condition.fact):
		return false
	var now: int = value(condition.fact, condition.id)
	if condition.at_least != DeedCondition.UNSET and now < condition.at_least:
		return false
	if condition.at_most != DeedCondition.UNSET and now > condition.at_most:
		return false
	return true


## Whether every one of `deed`'s conditions holds now (a deed with none never does).
func meets(deed: DeedRule) -> bool:
	if deed == null or deed.conditions.is_empty():
		return false
	for condition: DeedCondition in deed.conditions:
		if not holds(condition):
			return false
	return true
