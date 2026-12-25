class_name FlightPart
extends StaffPart
## A loose part of a staff that flies lying down (`StaffFlight`): a `StaffPart` that also
##
## - **trails** as the flight turns: `trails` degrees behind for each 100 degrees a second;
## - **beats**, for a wing: `beats` degrees up and down, `beats_rate` times a second. Upright it is spread to
##   its `side` (-1 left, 1 right). As the body lies down the wing under it folds up past it, edge on halfway,
##   so level both beat above, swept back by `sweeps` degrees, seen from the side: they go up and come down
##   by their length.
## - **bursts** open as a cast leaves (a parasol's gore): `bursts` degrees, there within BURST_IN seconds, held
##   for `stays_open` and shut again over BURST_OUT.
##
## Drawn only, as every part.

@export_group("Flying")
@export var trails: float = 0.0
@export_range(-1.0, 1.0, 1.0) var side: float = 0.0
@export var beats: float = 0.0
@export var beats_rate: float = 2.0
@export var sweeps: float = 0.0
@export var bursts: float = 0.0
@export var stays_open: float = 0.5
@export_group("")

## How long a wing is drawn at the least and the most as it beats level (a share), and the far one of the two.
const DOWN: float = 0.62
const UP: float = 1.05
const FAR: float = 0.88
const BURST_IN: float = 0.05
const BURST_OUT: float = 0.3
## The most it trails (degrees).
const MOST_TRAIL: float = 40.0


func swings() -> bool:
	return true


func swing_in(springs: StaffSprings) -> void:
	super.swing_in(springs)
	# (Its own spring may wait a step while its flight turns it.)
	springs.rows[_at + StaffSprings.Part.ALWAYS] = 1.0


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	super.move_by(motion)
	if motion.flight == null or _springs == null:
		return
	var turned: float = clampf(-motion.flight.speed * trails * 0.01, -MOST_TRAIL, MOST_TRAIL)
	if side != 0.0:
		# (A wing beats too fast to be stepped every other frame, `StaffMotion.slow`.)
		motion.slow = false
		var over: float = motion.flight.over()
		var level: float = absf(over)
		var beat: float = sin((motion.time * beats_rate - phase) * TAU)
		turned += lerpf(-side * beats * beat, -signf(over) * (sweeps + 0.4 * beats * beat), level)
		var folded: float = maxf(over * side, 0.0)
		var long: float = lerpf(1.0, lerpf(DOWN, UP, 0.5 + 0.5 * beat), level) * lerpf(1.0, FAR, folded) * (1.0 - 2.0 * folded)
		scale = rest_scale * Vector2(long, 1.0)
	if bursts != 0.0:
		var since: float = motion.since_cast()
		if motion.charge > 0.0:
			# It is seen at once that the cast has left.
			motion.slow = false
		if since < stays_open + BURST_OUT:
			motion.slow = false
			turned += bursts * minf(minf((since + StaffMotion.SLOW_STEP) / BURST_IN, 1.0), 1.0 - smoothstep(stays_open, stays_open + BURST_OUT, since))
	_springs.rows[_at + StaffSprings.Part.EXTRA] = turned
