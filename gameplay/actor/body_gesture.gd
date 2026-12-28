class_name BodyGesture
extends Resource
## What a layered body does as it winds one kind of cast up, besides what it does for every one
## (`BodyPose`): a boss's flick, stroke and charge each told apart by how it moves. It is picked by the
## wind-up cue of the staff that winds up (`StaffBase.wind_cue`; `CreatureLook.gestures`), shown by the
## parts that say so (`BodyPart.gestures`), and follows through as the cast leaves.
##
## Drawn only: the warning is the cast's own, and nothing in the game reads this.

## The staff's wind-up cue it goes with (empty: any staff with none).
@export var cue: StringName = &""
## What strikes lands on one spot so far from its hand (px; 0: it does not), or short of a wall in its way (a hammer's:
## `Carrier.stops_at`): how far short is told to its parts (`BodyPose.lands_short`).
@export var stops_at_walls: float = 0.0
## How far it tips back from the way it aims by the wind-up's end, and how far over it is thrown as the
## cast leaves (degrees).
@export var back: float = 0.0
@export var strike: float = 0.0
## How high it rises meanwhile (px; below 0: it crouches).
@export var lift: float = 0.0
## How far it rocks from side to side, and how often in a wind-up (degrees; times).
@export var rock: float = 0.0
@export var rocks: float = 2.0
## How hard it quivers by the end (px).
@export var quiver: float = 0.0
## True: its head is turned to point along its aim by the wind-up's end, and held there as the cast leaves (a
## lance levelled, whichever way that is).
@export var points: bool = false
## The point of its body it turns round as it points (px from its feet; zero: its feet): its hand, so its head lies in the
## lane its warning shows.
@export var points_round: Vector2 = Vector2.ZERO
## Its head comes down on the floor along its aim, whichever way that is, straight and faster and faster, in this last
## share of the wind-up, so it lies there as the cast leaves and for the follow-through (0: it does not). `back` and
## `bends` are then taken away from the side it comes down on.
@export_range(0.0, 0.5, 0.01) var lands: float = 0.0
## How late in that share it falls (a power: 1 evenly).
@export_range(1.0, 5.0, 0.1) var lands_late: float = 1.3
## The gust its strike sends through the room (`Gusts`), dying out so far off (px; 0: none).
@export var gusts: float = 0.0
## It strikes in this last share of the wind-up, faster and faster from how it is wound: over to `strike`, out to
## `thrust`, pressed to `slams`, so it is there as the cast leaves; it goes a little too far, is held for the
## follow-through and comes back heavily (0: it is thrown over once the cast has left, for what flies on without it).
@export_range(0.0, 0.5, 0.01) var blow: float = 0.0
## Its foot is what strikes (a kick): its `blow` turns it over so its foot points along its aim, whichever way that is,
## in place of `strike`.
@export var foot_first: bool = false
## Its body is the weapon its cast swings: it goes round its point `points_round` as the staff animation turns the staff
## (`BodySwing`), out along itself by `thrust`. Wound `back` against the swing, it sets off in the `blow` share of its
## wind-up (a whirl); with no `back` it is wound up on the staff itself (a slash). With no staff animation to follow it
## strikes as any does.
@export var swings: bool = false
## How hard the blow jars it (px, dying away).
@export var jolt: float = 0.0
## How far its staff bends back like a spring by the wind-up's end (degrees, over all its `BodyPart.bend_share`); it
## straightens as the cast leaves, and quivers.
@export var bends: float = 0.0
## How far the whole body is drawn back from its aim meanwhile, and thrown after it as the cast leaves (px).
@export var draw: float = 0.0
@export var thrust: float = 0.0
## How deep it is driven into the floor by the wind-up's end (px): what is under the floor is not drawn, of a
## part that can be buried (`BodyPart.buried`).
@export var digs: float = 0.0
## What it throws up as it does it (cues at its feet; `LookCues`): so often in a wind-up (0: never), from this
## share of it on, along its aim; and once as it strikes, the way it is done.
@export var works_cue: StringName = &""
@export var works: int = 0
@export_range(0.0, 1.0, 0.05) var works_from: float = 0.2
## How far over its feet it works (px).
@export var works_over: float = 0.0
@export var strike_cue: StringName = &""
## What happens to it on the way: `beat_cues[n]` as it is `beats[n]` through (shares, rising), `beats_up` px over its feet.
@export var beats: PackedFloat32Array = PackedFloat32Array()
@export var beat_cues: Array[StringName] = []
@export var beats_up: float = 0.0
## How far along its aim from its feet its strike lands (px): where `strike_cue` and `free_cue` play.
@export var strikes_at: float = 0.0
## How far over its feet that is (px), and how big (px; 0: its `thrust`).
@export var strikes_up: float = 0.0
@export var strikes_size: float = 0.0
## It is stuck where it struck: it tugs so many times through its follow-through, and comes free with a cue.
@export_range(0, 6) var tugs: int = 0
@export var free_cue: StringName = &""
## Its eyes are shut meanwhile (it is pleased with itself).
@export var shuts_eyes: bool = false
## The way its eyes look meanwhile (zero: where it aims): rolled up, or aside to see who watches.
@export var looks: Vector2 = Vector2.ZERO
## Where they end, rolled there from `looks` the short way round by its end (zero: they stay). From the one side to
## the other a little over level, they roll up and over.
@export var looks_to: Vector2 = Vector2.ZERO
## It is done the way its own staff casts where that stands planted apart from the body (`AttackPlan.plants`), each of an
## attack's its own way, not the way the body aims.
@export var goes_its_way: bool = false
## Seconds the cast's follow-through lasts.
@export var follows: float = 0.22

@export_group("Moment")
## Degrees it reaches out the way it is done, over the first `reaches_for` of the wind-up, and comes back from
## (a hand held out for something thrown to it).
@export var reaches: float = 0.0
@export_range(0.05, 1.0, 0.01) var reaches_for: float = 0.5
## Its eyes look at each other meanwhile (`EyesPart.meets`).
@export var eyes_meet: bool = false
## The last share of the wind-up it holds dead still for, before it strikes.
@export_range(0.0, 0.9, 0.01) var holds: float = 0.0
## It draws a long breath through a change of phase: what is light in its room (a flame) leans toward it, so far round it
## (`Gusts.draw_in`; px; 0: it does not).
@export var breath: float = 0.0
## The share of a change of phase (`PhaseLook.change`) it is over at: what is left of the change is stood through.
@export_range(0.05, 1.0, 0.01) var over_by: float = 1.0

@export_group("Twirl")
## Whole turns it is spun by meanwhile, round a point `twirl_at` px over its foot (below 0: the other way), and
## the shares of the wind-up it spins between. It turns the way it aims, and always comes to rest upright.
@export var twirls: float = 0.0
@export var twirl_at: float = 0.0
@export var twirl_in: Vector2 = Vector2(0.0, 1.0)

@export_group("Weight")
## How much lower and wider it is pressed by the wind-up's end, and as the cast leaves (shares of its height;
## below 0: drawn out tall). It is let go of on a spring, so it overshoots.
@export var gathers: float = 0.0
@export var slams: float = 0.0

@export_group("Act")
## For what it does of its own accord (`BodyActs`), with no cast to wind up for: how long its wind-up takes, and
## how often the whole of it is done.
@export var seconds: float = 0.5
@export var times: int = 1
## It is already wound up as it begins (a body found leaning).
@export var begins_wound: bool = false


## Where its eyes look `share` (0 to 1) of the way through it (zero: where it aims).
func look_at(share: float) -> Vector2:
	if looks == Vector2.ZERO or looks_to == Vector2.ZERO:
		return looks
	return DMath.from_angle(DMath.lerp_angle(DMath.angle(looks), DMath.angle(looks_to), clampf(share, 0.0, 1.0)))
