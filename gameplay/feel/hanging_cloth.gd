extends "res://gameplay/feel/room_creature.gd"
## The foot of the cloth round the castle's supper table (docs/milestones/wizards-castle.md, CS4b): it hangs still but for a
## breath of draught, and swings when something heavy lands near it, then comes to rest. All its lengths go as one, so
## that no seam opens between them. Its art is the room's (content/rooms/castle/decals/hanging_cloth.tscn). View only.

## The group its scene's root is in.
const GROUP: StringName = &"hanging_cloth"
## The draught: seconds a sway takes, and how far (radians).
const DRAUGHT: float = 6.5
const DRIFTS: float = 0.008
## A swing: how far at the loudest (radians), its seconds, how fast it dies down, and how much shorter the cloth looks
## as it swings out (a share).
const SWINGS: float = 0.09
const SWING: float = 1.5
const DIES: float = 1.3
const LIFTS: float = 0.05
## From how far off its middle it hears (px): it is as long as its room.
const HEARS: float = 800.0
## How loud it has to get (0 to 1).
const LOUD: float = 0.06

var _cloth: Node2D = null
var _clock: float = 0.0
## How hard it swings now (0 to 1), how hard it is about to, and the swing's phase (radians).
var _swing: float = 0.0
var _pushed: float = 0.0
var _phase: float = 0.0


func take(node: Node2D) -> bool:
	_cloth = node
	hears = HEARS
	return true


func step(delta: float, loud: float) -> void:
	delta = clampf(delta, 0.0, LONGEST)
	_clock += delta
	_pushed = maxf(_pushed * exp(-DIES * delta), loud if loud > LOUD else 0.0)
	# It takes the push up over a few frames: a blow is no jump of the cloth.
	_swing = lerpf(_swing, _pushed, 1.0 - exp(-9.0 * delta))
	_phase = wrapf(_phase + delta * TAU / SWING, 0.0, TAU) if _swing > 0.002 else 0.0
	var out: float = sin(_phase) * _swing
	_cloth.skew = out * SWINGS + sin(_clock * TAU / DRAUGHT) * DRIFTS
	_cloth.scale.y = 1.0 - absf(out) * LIFTS
