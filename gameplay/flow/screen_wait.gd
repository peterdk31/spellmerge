class_name ScreenWait
extends RefCounted
## A run's new world waits for its screens (the owner, 2026-12-15: "the run's simulation must not step
## while the loading screen is held; the run starts when the screen goes"). Flow's state, as its
## `BossIntroHold`: the game's, so every machine and a replay stop and go on the same ticks.
##
## - **It begins** (`begin`) as a run's world is made (Flow's `start_run`), when the run's rules say so
##   (`SessionRules.screen_waits`; off for automation): the game stops (`Sim.stop(Sim.WORLD_SHOWN)`,
##   whose picture runs on: the screens draw the world's first looks behind it), the seats it waits
##   for are the seats with a wizard, and `world_waiting_changed(true)` goes out.
## - **A seat says its machine has drawn it** (`shown`, the command `world_shown_requested`, which the
##   HUD's loading screen sends once Feel's view has settled): its seat is no longer waited for.
## - **It ends** once no seat with a wizard is waited for (`shown`, or `watch`, a step of Flow's run
##   through its stop: a seat whose wizard left is not waited for), or with the run (`clear`): the
##   stop is let go and `world_waiting_changed(false)` goes out. Never on this machine's own loading:
##   only commands and the game's own state move it, so peers stay in step.
## - **A snapshot** saves and restores its members; `rebuild_derived` tells the HUD again.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus (set by Flow).
const DERIVED: Array[StringName] = [&"events"]

var events: EventsScript = null

## True while the world waits (the game stands stopped for `Sim.WORLD_SHOWN`).
var waiting: bool = false
## The seats still waited for, a bit each.
var seats: int = 0


## The run's world was made for the seats `wizards` (a bit each), on `game` (the run's sim: its
## rules and its stops). True when it waits.
func begin(wizards: int, game: Sim) -> bool:
	if game == null or game.rules.screen_waits == 0 or wizards == 0:
		return false
	seats = wizards
	waiting = true
	game.stop(Sim.WORLD_SHOWN)
	_tell()
	return true


## Seat `seat`'s machine has drawn the world (`world_shown_requested`); the seats with a wizard now are
## `wizards`. True when it ended.
func shown(seat: int, wizards: int, game: Sim) -> bool:
	if not waiting or seat < 0 or seat >= 31:
		return false
	seats &= ~(1 << seat)
	return watch(wizards, game)


## Ends it when no seat with a wizard (`wizards`, a bit each) is waited for. True when it ended.
func watch(wizards: int, game: Sim) -> bool:
	if not waiting or seats & wizards != 0:
		return false
	return clear(game)


## Let go (the run ended, or nobody is waited for). True when it was waiting.
func clear(game: Sim) -> bool:
	if not waiting:
		return false
	waiting = false
	seats = 0
	if game != null:
		game.go(Sim.WORLD_SHOWN)
	_tell()
	return true


## After a snapshot was restored: told as it stands.
func rebuild_derived() -> void:
	_tell()


func _tell() -> void:
	if events != null:
		events.world_waiting_changed.emit(waiting)
