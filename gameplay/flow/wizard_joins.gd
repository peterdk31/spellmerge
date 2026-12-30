class_name WizardJoins
extends RefCounted
## Who joins a run that is going, and as which wizard (the owner, 2026-12-30: "after pressing to join, a small
## selector shows in the correct corner which allows for picking the correct wizard", "Right away, in both".
## This replaced the rule of 2026-11-19, by which nobody joined once the party had left the start room). Flow's,
## as its doors are; docs/milestones/run-saves.md, "Joining a run that is going".
##
## - **Choosing** (a bit a seat): the seat joined while wizards of the run waited for a player (`LeftPlayers`:
##   those whose player left, those of a saved run nobody took). It has no wizard until its player picks one
##   (`wizard_pick_requested`, a command). With none waiting it gets a new one at once, and never chooses.
## - **Coming** (by wizard): picked by a seat other than its own. A wizard keeps its seat (its colour, its
##   corner, all that is kept by seat), so the player's device moves there: the input layer does it between
##   two ticks (`seat_move_requested`), and the wizard stands as its seat joins. A device that cannot move
##   (another machine's) lets it go again after COMING_TICKS.
## - **Kept** (by wizard, the ticks left): its player's machine was lost in an online run (`wizard_keep_requested`),
##   and for a while it is shown as theirs and nobody can pick it (docs/milestones/online-runs.md, "Coming back").
## - **Where** they appear is `spot_by`'s: beside a wizard that stands.

const TickScript := preload("res://core/sim/tick.gd")
const SEATS: int = 4
const NONE: int = -1
## Ticks a picked wizard waits for its player's device; it moves at the next one.
const COMING_TICKS: int = 30
## How far from the wizard it comes to a joiner stands, and the ways tried in turn.
const BESIDE: float = 40.0
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP, Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

var choosing: int = 0
## By wizard: the seat whose player picked it (NONE: nobody did), and the ticks it still waits.
var picked_by: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var waits: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var kept: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Where the last wizard to leave stood (INF: none left alone): with nobody in play a joiner comes back there.
var left_at: Vector2 = Vector2.INF


func is_choosing(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and choosing & (1 << seat) != 0


func choose(seat: int) -> void:
	choosing |= 1 << seat


## Seat `seat` chooses no more: it has its wizard, or its player left.
func done(seat: int) -> void:
	choosing &= ~(1 << seat)


## True while wizard `wizard` is picked and its player's device on the way.
func is_coming(wizard: int) -> bool:
	return picked_by[wizard] != NONE


## Seat `seat` picked `wizard`, another seat's.
func expect(wizard: int, seat: int) -> void:
	done(seat)
	picked_by[wizard] = seat
	waits[wizard] = TickScript.at_rate(COMING_TICKS)


## Wizard `wizard`'s player is there. True when it was coming.
func arrived(wizard: int) -> bool:
	var came: bool = is_coming(wizard)
	picked_by[wizard] = NONE
	waits[wizard] = 0
	return came


## A tick: the seat whose device never moved to the wizard it picked (NONE: none this tick); the wizard is free.
func step() -> int:
	for wizard in SEATS:
		if is_coming(wizard):
			waits[wizard] -= 1
			if waits[wizard] <= 0:
				var seat: int = picked_by[wizard]
				arrived(wizard)
				return seat
	return NONE


## Wizard `wizard` is its lost player's for `ticks` more (0: anybody's).
func keep(wizard: int, ticks: int) -> void:
	kept[wizard] = TickScript.at_rate(ticks)


func is_kept(wizard: int) -> bool:
	return kept[wizard] > 0


## A tick of the wizards kept: true when one is anybody's from now on.
func step_kept() -> bool:
	var freed: bool = false
	for wizard in SEATS:
		if kept[wizard] > 0:
			kept[wizard] -= 1
			freed = freed or kept[wizard] == 0
	return freed


func clear() -> void:
	choosing = 0
	kept.fill(0)
	picked_by.fill(NONE)
	waits.fill(0)
	left_at = Vector2.INF


## Free floor beside `at`, a place on the grid `grid` where a wizard stands, for a body of `radius`: reached
## from there over clear ground, so never in a wall, over a pit or past a shut door. `at` itself where it is
## too narrow for two. Not where one of `taken` (the wizards in play) stands while another place is free.
static func spot_by(at: Vector2, radius: float, grid: RoomGrid, taken: PackedVector2Array = PackedVector2Array()) -> Vector2:
	var from: Vector2 = grid.nearest_ground(at, radius)
	var clear: Vector2 = from
	for way: Vector2 in WAYS:
		var spot: Vector2 = from + way * BESIDE
		if grid.circle_blocked(spot, radius, true) or not grid.walk_clear(from, spot):
			continue
		if not _is_taken(spot, taken):
			return spot
		if clear == from:
			clear = spot
	return clear


static func _is_taken(spot: Vector2, taken: PackedVector2Array) -> bool:
	for other: Vector2 in taken:
		if spot.distance_squared_to(other) < BESIDE * BESIDE * 0.25:
			return true
	return false
