class_name AttackPlan
extends Resource
## One attack of a body that makes its attacks one after another (`AIProfile.attack_plans`; graveyard
## GY10): the staffs it holds down, for how long, the pause after, and when it is drawn. One staff alone is
## one pattern, two together a mixed one. The staffs' own wind-ups warn of it (`StaffBase.wind_up`,
## `StaffBase.pours`).

## The staffs it casts, by their places in the body's list (`EnemyBase.staffs`, a phase's), which may be
## longer than its hands: those not on a hand are taken onto one as it starts.
@export var staffs: PackedInt32Array = PackedInt32Array()
## Seconds each staff after the first starts behind the one before it (0: together).
@export_range(0.0, 10.0) var gap: float = 0.0
## Seconds it holds them, from the first wind-up on; what has left them flies on.
@export_range(0.1, 60.0) var seconds: float = 5.0
## Seconds after it before the next attack starts (shorter as its health falls:
## `AIProfile.attack_pause_least`).
@export_range(0.0, 60.0) var pause: float = 1.0
## Made at its profile's resting place (`AIProfile.rest_at`), wherever its target is: a pattern for the
## whole room. It is there in time and stays till the attack is over.
@export var at_rest: bool = false
## Its aim goes with its target all through; else it holds the line it began with.
@export var follows: bool = false
## How many broken props of its room rise again as it starts (`RoomBase.regrowth`), dealt round the
## standing players, the nearest to each first: cover from what is coming. They stand before it hits if
## its wind-up is longer than their rise.
@export_range(0, 16) var raises: int = 0

@export_group("When it is drawn")
## The first attack of its profile, always; after that it is drawn like the others. One plan at most.
@export var opens: bool = false
## How likely it is drawn, beside the others.
@export_range(0.01, 100.0) var weight: float = 1.0
## How it leans by where the wizards stand: 1 is drawn more while they keep far, -1 while they stand
## close, 0 either way. A lean, no rule: every attack still comes round.
@export_range(-1.0, 1.0) var far_lean: float = 0.0


## What is wrong with it, one line each, for a body with `held` staffs in its list (`has_rest`: and a
## resting place).
func problems(held: int, has_rest: bool) -> PackedStringArray:
	var found := PackedStringArray()
	if staffs.is_empty() or staffs.size() > EnemyBase.MAX_STAFFS:
		found.append("it names %d staffs; 1 to %d." % [staffs.size(), EnemyBase.MAX_STAFFS])
	for at in staffs.size():
		if staffs[at] < 0 or staffs[at] >= held:
			found.append("it names staff %d; the body has %d." % [staffs[at], held])
		if staffs.find(staffs[at]) != at:
			found.append("it names staff %d twice." % staffs[at])
	if not (seconds > 0.0) or not is_finite(seconds) or pause < 0.0 or not is_finite(pause) or gap < 0.0:
		found.append("seconds %s (above 0), pause %s, gap %s (0 or more)." % [seconds, pause, gap])
	elif gap * (staffs.size() - 1) >= seconds:
		found.append("its last staff would start after it is over (gap %s, seconds %s)." % [gap, seconds])
	if raises < 0:
		found.append("raises %d; 0 or more." % raises)
	if at_rest and not has_rest:
		found.append("it is made at its resting place, but it has none (rest_at).")
	if not (weight > 0.0) or not is_finite(weight) or not (absf(far_lean) <= 1.0):
		found.append("weight %s (above 0), far_lean %s (-1 to 1)." % [weight, far_lean])
	return found
