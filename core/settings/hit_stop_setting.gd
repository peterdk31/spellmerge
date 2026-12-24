class_name HitStopSetting
extends RefCounted
## The "Pause on big hits" setting (the owner, 2026-12-14): whether hits hold their bodies and shots still
## for a moment and a downed wizard or a boss's death stops the whole game (`HitStop`, Combat's).
## Unlike the view's settings it changes the game, so it is one of the run's rules
## (`SessionRules.hit_stop`): the pause menu (hud) saves it and sends it (`hit_stop_changed`), the
## frames service (core/sim) keeps it for the runs to come (and reads the saved choice as the game
## starts, `SessionRules.take_saved`), and the run playing takes it at the next tick by the command
## `hit_stop_requested` (online, the host's alone). Feel's flash, shake and sound play either way. Its
## numbers live in core, so the menu that sets it and the rule that carries it read the same ones.

## On by default.
const DEFAULT: bool = true
## The saved setting's key.
const KEY: StringName = &"hit_stop"


## The rule's value for the choice `on` (`SessionRules.hit_stop`: 1 on, 0 off).
static func rule_of(on: bool) -> int:
	return 1 if on else 0
