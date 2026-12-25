class_name SimRateSetting
extends RefCounted
## The "30 ticks a second (experimental)" setting (the owner's trial of 2026-12-14): whether this
## machine's next runs play the simulation at 30 ticks a second in place of 60 (`SessionRules.sim_rate`,
## `Tick.take_rate`): about half the simulation's work a second, the picture still drawn between ticks
## (`DrawnPlaces`, the shots' lerp), input and hit timing a tick coarser. Off by default, so the game
## is the 60 it was; it is for feeling the difference before deciding.
##
## It changes the game, so it is one of the run's rules: never changed in a run, taken at the next
## run's start. Two ways to choose it: the command-line argument (ARGUMENT, `--sim-rate=30` or
## `--sim-rate=60`; it wins over the save, and is the only way under a test script, so a benchmark
## measures what it asks for) and the pause menu's switch on the Gameplay tab, which saves it (KEY)
## and tells the frames service (`sim_rate_changed`). Online the host's rule applies to everyone.

## The saved setting's key (a bool: on is 30 ticks a second).
const KEY: StringName = &"sim_rate_30"
## The command-line argument: `--sim-rate=30` or `--sim-rate=60`.
const ARGUMENT: String = "--sim-rate"
## Off by default: 60 ticks a second.
const DEFAULT: bool = false
## The rate the switch turns on.
const TRIAL_RATE: int = 30


## The rule's value for the switch `on_30` (`SessionRules.sim_rate`).
static func rate_of(on_30: bool) -> int:
	return TRIAL_RATE if on_30 else SessionRules.SIM_RATES[0]


## The rate the arguments `args` and the saved rate `saved_rate` choose together: the last
## `ARGUMENT=N` among `args` whose N is one of `SessionRules.SIM_RATES` wins, else `saved_rate`.
static func chosen(args: PackedStringArray, saved_rate: int) -> int:
	var rate: int = saved_rate
	for arg in args:
		if arg.begins_with(ARGUMENT + "="):
			var asked: int = arg.substr(ARGUMENT.length() + 1).to_int()
			if SessionRules.SIM_RATES.has(asked):
				rate = asked
	return rate


## The switch as kept in `settings` (DEFAULT when none).
static func saved(settings: SettingsFile) -> bool:
	return bool(settings.get_setting(KEY, DEFAULT)) if settings != null else DEFAULT
