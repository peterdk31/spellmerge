class_name MoveFade
extends RefCounted
## The short fade round a far move (the owner, 2026-12-13: "Short fade"): a wizard sent far at once
## (a map teleport, a secret rune, a gather door's opening, a pocket's portal, the boss's invitation,
## the last gate) has its view darkened first, is moved while it is dark, and its view lightens again,
## about a quarter of a second in all. The pieces round where it goes (often ten to twenty) are laid in
## one laying (`PieceLaying.want_near`), tens of ms; a frame that slow is drawn dark, not seen as a
## hitch. Flow's, as its teleports are (`MapTeleport`).
##
## **How a move uses it** (`dark`): each tick a move waits to go, it asks `dark` for the seats it moves
## (a bit a seat) before anything else; while that is false it does nothing more (no piece is wanted
## yet). Once every one of those seats is dark it asks for its place to be laid (`Flow._ready_to_move`:
## laid at that tick's boundary, a dark frame) and goes on a later tick, as before. A move no longer
## asked for (it went, or what it waited on is gone: the wizard walked off the gather door) lets its
## seats lighten again.
##
## **The steps** (`step`, once a tick after every move asked): a seat asked this tick darkens a step
## (STEPS to dark); one not asked stays dark HOLD more ticks once it was dark (the move made, its new
## place drawn behind the dark), then lightens a step a tick. So: STEPS ticks darkening, a tick to lay
## the place, a tick to move, HOLD ticks dark, STEPS ticks lightening.
##
## **Input is not held**: the darkening is STEPS ticks (a twelfth of a second), and a move checks
## again as it goes (a wizard that walked off its rune, or into a fight, does not go, and its view
## lightens); once moved, a wizard materializes (`MapTeleport.arrive`: it cannot act for
## ARRIVE_SECONDS), as before.
##
## **The view** is told each seat's darkness as it changes (`view_fade_told`, 0 to 1), and every seat's
## again after a restore (`forget`); Feel draws each view darkened by its own seats' (`ViewFades`), so
## in a split screen only the views of the wizards who move go dark.
##
## **A move that never goes** (its place never laid, a door its wizards keep standing at) holds its
## seats dark DARK_MOST ticks at most: then it is given up for them (`dark` says no until a tick they
## are not asked), and their views lighten.
##
## **State:** `darkness`, `held`, `dark_for` and `asked` (by seat); what was told is this machine's (DERIVED).

const SEATS: int = 4
## Ticks to darken from clear to dark (and to lighten back).
const STEPS: int = 5
## Ticks a seat stays dark once no move asks for it any more (the move made): its new place is drawn
## behind the dark (its ground drawn ahead, Feel's), then it lightens.
const HOLD: int = 3
## Ticks a seat may be held dark by a move still asking (a place that is never laid, a door its
## wizards keep standing at): past this the move is given up for that seat, its view lightens, and
## `dark` says no until a tick it is not asked (a second at 60 ticks).
const DARK_MOST: int = 60
## STEPS, HOLD and DARK_MOST are tuned at 60 ticks a second; a run at another rate counts the same
## seconds (`Tick.at_rate`; at 30: 3, 2 and 30 ticks).
const TickScript := preload("res://core/sim/tick.gd")

const DERIVED: Array[StringName] = [&"events", &"_told"]

var events: EventBus = null
## By seat: how dark its view is, 0 (clear) to STEPS (dark).
var darkness: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: ticks it stays dark before lightening (HOLD once it was dark and asked).
var held: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The seats a move asked to be dark this tick (a bit a seat; `dark`), cleared by `step`.
var asked: int = 0
## By seat: ticks it has been asked while dark (DARK_MOST past it: given up, `dark` says no).
var dark_for: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By seat: the darkness last told (-1: none told yet).
var _told: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])


## True when every seat of `seats` (a bit a seat) is dark now: a move waiting on them may have its place
## laid, and go. Asking keeps them darkening (`step`).
func dark(seats: int) -> bool:
	asked |= seats
	for seat in SEATS:
		if seats & (1 << seat) != 0 and (darkness[seat] < _steps() or dark_for[seat] > _dark_most()):
			return false
	return true


## True when a move was given up for one of `seats` (the class doc, "A move that never goes").
func gave_up(seats: int) -> bool:
	for seat in SEATS:
		if seats & (1 << seat) != 0 and dark_for[seat] > _dark_most():
			return true
	return false


## True while seat `seat`'s view is dark or darkening or lightening (not clear).
func fading(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and darkness[seat] > 0


## One tick (Flow's step, after every move asked `dark`; in any state, so a view never stays dark
## while the run does not step): each seat asked darkens a step, each one not
## asked holds dark HOLD ticks once it was dark and then lightens a step (the class doc); the view told
## what changed.
func step() -> void:
	for seat in SEATS:
		if asked & (1 << seat) != 0 and dark_for[seat] <= _dark_most():
			darkness[seat] = mini(darkness[seat] + 1, _steps())
			if darkness[seat] == _steps():
				held[seat] = _hold()
				dark_for[seat] += 1
			continue
		if asked & (1 << seat) == 0:
			dark_for[seat] = 0
		if held[seat] > 0:
			held[seat] -= 1
		elif darkness[seat] > 0:
			darkness[seat] -= 1
	asked = 0
	tell()


## Every seat clear at once (the biome left: the next world's cover is the departure's).
func clear() -> void:
	darkness.fill(0)
	held.fill(0)
	dark_for.fill(0)
	asked = 0
	tell()


## Each seat's darkness told to the view where it changed since last told (`view_fade_told`).
func tell() -> void:
	if events == null:
		return
	for seat in SEATS:
		if _told[seat] != darkness[seat]:
			_told[seat] = darkness[seat]
			events.view_fade_told.emit(seat, float(darkness[seat]) / float(_steps()))


## Every seat's darkness told again (after a restore: the view draws it as it stands).
func forget() -> void:
	_told.fill(-1)
	tell()


static func _steps() -> int:
	return TickScript.at_rate(STEPS)


static func _hold() -> int:
	return TickScript.at_rate(HOLD)


static func _dark_most() -> int:
	return TickScript.at_rate(DARK_MOST)
