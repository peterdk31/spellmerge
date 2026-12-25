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
## - **It ends** when any seat with a wizard says its machine has drawn it (`shown`, the command
##   `world_shown_requested`, which the HUD's loading screen sends once Feel's view has settled; the
##   owner, 2026-12-16: any seat's machine moves it on, as a boss's intro, so a slow guest never holds
##   the others), when no seat it began with has a wizard any more (`watch`, a step of Flow's run
##   through its stop), or with the run (`clear`): the stop is let go and `world_waiting_changed(false)`
##   goes out. A slower machine's screen stays down over the running game until its own view has
##   settled (hud/panels/loading/). Never on this machine's own loading:
##   only commands and the game's own state move it, so peers stay in step.
## - **It can never hang** (the owner, 2026-12-15): seats whose machines never say (a bot's seat in a
##   run a person plays, a guest whose line dropped before its wizard left) would hold the world, so when
##   no seat has said so for QUIET_MOST ticks (counted in `watch`, the game's own state, so every
##   machine lets go on the same tick) it lets go and logs it (`gave_up`).
## - **A snapshot** saves and restores its members; `rebuild_derived` tells the HUD again.

const EventsScript := preload("res://core/events/events.gd")
const TickScript := preload("res://core/sim/tick.gd")

## Ticks (at 60 a second; `Tick.at_rate`) with no seat telling before it lets go: a minute, past any
## machine's settling that still makes progress (the web's software drawing took 23 s).
const QUIET_MOST: int = 3600

## Not state: the bus (set by Flow).
const DERIVED: Array[StringName] = [&"events"]

var events: EventsScript = null

## True while the world waits (the game stands stopped for `Sim.WORLD_SHOWN`).
var waiting: bool = false
## The seats with a wizard as it began, a bit each.
var seats: int = 0
## Ticks since it began, and whether it last let go by QUIET_MOST.
var quiet: int = 0
var gave_up: bool = false


## The run's world was made for the seats `wizards` (a bit each), on `game` (the run's sim: its
## rules and its stops). True when it waits.
func begin(wizards: int, game: Sim) -> bool:
	if game == null or game.rules.screen_waits == 0 or wizards == 0:
		return false
	seats = wizards
	waiting = true
	quiet = 0
	gave_up = false
	game.stop(Sim.WORLD_SHOWN)
	_tell()
	return true


## Seat `seat`'s machine has drawn the world (`world_shown_requested`); the seats with a wizard now are
## `wizards`. Any seat with a wizard ends it. True when it ended.
func shown(seat: int, wizards: int, game: Sim) -> bool:
	if not waiting or seat < 0 or seat >= 31 or wizards & (1 << seat) == 0:
		return false
	return clear(game)


## Ends it when no seat it began with has a wizard (`wizards`, a bit each), or none has said so for
## QUIET_MOST ticks (Flow's step through its stop, once a tick, counts them). True when it ended.
func watch(wizards: int, game: Sim) -> bool:
	if not waiting:
		return false
	if seats & wizards != 0:
		quiet += 1
		if quiet < TickScript.at_rate(QUIET_MOST):
			return false
		push_warning("ScreenWait: no machine said its screen was drawn for %d ticks (seats waited for: %d); the world goes (gameplay/flow/screen_wait.gd)" % [quiet, seats & wizards])
		gave_up = true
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
