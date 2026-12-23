class_name FlamePart
extends StaffPart
## A flame on a living staff (docs/milestones/enemy-looks.md, "Loose parts"): a `StaffPart` that burns.
## It licks up and down all the time, swells with the wind-up, sinks while its body is dazed, and goes out
## where it burnt as its body dies (`FlameLeaving`) instead of flying off.

@export_group("Burning")
## How much taller and lower it licks (a share of its height), so often a second (its `phase` apart).
@export_range(0.0, 0.5, 0.01) var lick: float = 0.0
@export var lick_rate: float = 2.5
## How much larger it burns at the end of a wind-up (a share of its size).
@export var swells: float = 0.0
@export_group("")

## How much smaller it burns while its body is dazed (a share of its size).
const SINKS: float = 0.35
## A lick is narrower as it is taller, by this share of it.
const THINS: float = 0.5
## Its body's wind-up brightens it past what a colour holds, which would turn its orange a sickly yellow:
## it takes this much less of the green and the blue of it.
const KEEPS_RED: float = 0.45


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var motion: StaffMotion = body.motion
	if motion == null or not visible:
		return
	# Two rates that never meet, so it does not beat like a clock.
	var turn: float = (motion.time * lick_rate - phase) * TAU
	var up: float = lick * (0.65 * sin(turn) + 0.35 * sin(turn * 2.37))
	var burns: float = grown(motion.charge) * (1.0 + swells * motion.charge) * (1.0 - SINKS * motion.daze)
	var cool: float = 1.0 - KEEPS_RED * motion.charge
	if self_modulate.g != cool:
		self_modulate = Color(1.0, cool, cool)
	scale = rest_scale * burns * Vector2(1.0 - THINS * up, 1.0 + up)


func depart() -> PartLeaving:
	return FlameLeaving.of(self)
