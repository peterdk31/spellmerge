class_name Departure
extends RefCounted
## The party's departure (the owner, 2026-11-19: a cover as a run starts and as the party returns;
## 2026-12-04: the screen darkened to black, the loading screen over it while the next world is
## built): the next world is made TICKS ticks after the cover is wanted (a run's departure rises
## RISE_TICKS first, the party's beams of light), so the HUD's cover is black, the loading screen
## down over it, before the tick that makes it, which freezes the game (a run's biome a second or
## more, the hub a fifth of one). Two ways: to a run (A on the hub's lit stone) and to the hub (the
## run's end, lost or won). Flow's state (it holds one): counted in ticks, never real time, so the
## next world is made on the same tick on every machine and in a replay. Once begun it is the
## party's: nothing but `cancel` (the game left for the main menu, the world gone) ends it before it
## is due.

## Where the party goes.
enum To { RUN, HUB }

## Ticks of the cover before the next world (a fifth of a second): longer than it takes the HUD's
## darkening to close to black from wherever it is (hud/panels/loading/departure_dark.gd, STEPS of
## STEP_SECONDS: 0.1 s, at any frame rate) and the loading screen to come down over it (0.05 s).
const TICKS: int = 12
## Ticks a departure to a run rises first, before the cover (the owner, 2026-12-04: "about 1 s of
## beams flying up", the black closing in over the last part of it): each wizard is drawn turning
## into a beam of light and shooting up off the view (Feel's `DepartureRise`) while the HUD darkens
## the screen to black in whole-pixel steps (hud/panels/loading/departure_dark.gd), the hub still on
## screen and stepping. Counted in ticks as the rest, so the run starts on the same tick everywhere.
const RISE_TICKS: int = 60
## TICKS and RISE_TICKS are tuned at 60 ticks a second; a run at another rate counts the same seconds
## (`Tick.at_rate`).
const TickScript := preload("res://core/sim/tick.gd")

## The seat it is for (-1: none under way), where to, and the ticks left.
var seat: int = -1
var to: To = To.RUN
var left: int = 0
## For a departure to the hub at a run's end: whether the run was won (run loop RL9: Flow tells the
## outcome as the departure comes due, `run_outcome_reached`).
var won: bool = false


## True while a departure is under way.
func is_under_way() -> bool:
	return seat >= 0


## Depart for `where`, for seat `for_seat`, TICKS from now (`victory`: a run's end won). False, and
## nothing changes, while one is already under way.
func begin(for_seat: int, where: To, victory: bool = false) -> bool:
	if is_under_way() or for_seat < 0:
		return false
	seat = for_seat
	to = where
	won = victory
	left = ticks_to(where)
	return true


## Ticks from the decision to the next world for a departure to `where`: a run's rises first.
static func ticks_to(where: To) -> int:
	return TickScript.at_rate(TICKS) + (TickScript.at_rate(RISE_TICKS) if where == To.RUN else 0)


## True while a departure is under way and the party still rises (a run's first RISE_TICKS).
func is_rising() -> bool:
	return is_under_way() and left > TickScript.at_rate(TICKS)


## True while a departure is under way and past its rise: the HUD's cover is over the game.
func covers() -> bool:
	return is_under_way() and left <= TickScript.at_rate(TICKS)


## One tick of it: true on the tick it is due. The caller then reads `to` and ends it with `take`.
func due() -> bool:
	if not is_under_way():
		return false
	left -= 1
	return left <= 0


## The seat of a departure that is due, ending it (-1 when none was under way).
func take() -> int:
	var was: int = seat
	cancel()
	return was


## Ends it before it is due.
func cancel() -> void:
	seat = -1
	left = 0
	won = false
