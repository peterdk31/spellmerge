extends Node2D
## The awakening's rings as Feel draws them (hub awakening HA5, docs/milestones/hub-awakening.md,
## "The wow, beat by beat"): each of the guide's pulse rings (the Runekeeper's, `PulseView.caster` the
## guide's actor id) is drawn as a full circle at its live radius each frame, so the drawn ring is the
## real one to the pixel (the shots' motes along it are `pulse_rings.gd`'s, as any pulse's). How it
## looks is by the awakening's level its pulse began (`awakening_pulsed`): ring 1 a thin pale line,
## ring 2 twice as thick, ring 3 a thick band of void with a white-hot edge that shimmers between two
## frames, throwing a burst of motes in the coast's colours off its front (`BURST_PER_SECOND`, within
## the pool's cap with every other source of the hub). Rings 3 and 4 go out together; one is drawn.
## With no cooldown between the hits (the owner, 2026-12-04) the rings may overlap: each is drawn in its
## own pulse's look (`guide_rings.gd` says which ring is which), ring 1's thin line still going out
## under ring 3's band.
##
## Smooth: the radius is drawn by whole art pixels; the edge's shimmer is two looks a frame apart, by
## whole pixels. View only: it reads the shots' view of the rings (`SpellsView.pulses`) and nothing
## else of the game. Hub awakening HA5's `hub_dark.gd` makes and steps it.

const MotesScript := preload("res://gameplay/feel/mote.gd")
const GuideRingsScript := preload("res://gameplay/feel/guide_rings.gd")

## One art pixel at 2x detail, in world units: a radius and a width are whole ones.
const ART_PIXEL: float = 0.5
## Each ring's width by its level (world units; index 0 unused), and its colour (docs/STYLE.md's
## ramps): rings 1 and 2 Ice's light, ring 3 Void's base with an edge of Bone's and Spark's light.
const WIDTHS: PackedFloat32Array = [0.0, 1.0, 2.0, 4.0]
const PALE := Color("c4f6f2")
const VOID := Color("a0309a")
const EDGE_A := Color("f4f1ea")
const EDGE_B := Color("fff3a6")
## The white-hot edge's width, and how many frames each of its two looks holds.
const EDGE_WIDTH: float = 1.0
const SHIMMER_FRAMES: int = 2
## Points round a drawn circle.
const POINTS: int = 128
## Ring 3's burst: motes a second off its front, each thrown outward this far, in the coast's
## colours (the rim's: Fire, Spark, Arc, Ice and Void at their light shade), of this kind.
const BURST_PER_SECOND: float = 600.0
const BURST_REACH: float = 26.0
const BURST_SPREAD: float = 40.0
const BURST_KIND: StringName = &"rim_ember"
const BURST_COLOURS: PackedColorArray = [Color("ffa23c"), Color("fff3a6"), Color("eeffa6"), Color("c4f6f2"), Color("e08ad8")]

## The guide's actor id (-1: none), and the level of its last pulse (0: none yet).
var guide: int = -1:
	set(value):
		guide = value
		_which.guide = value
		_which.reset(0)
var level: int = 0
## The strongest ring drawn this frame (the highest level, the widest of it): its centre and radius
## (whole art pixels, 0 for none) and its level. Read only.
var drawn_centre: Vector2 = Vector2.ZERO
var drawn_radius: float = 0.0
var drawn_level: int = 0
## Every ring drawn this frame, one a level (index 1 to 3; radius 0: none): centre and radius. Read only.
var centres: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var radii: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Motes the burst threw, all told, the most in one frame, and those the pool turned away (its rows a
## frame spent: `MotesScript.FRAME_ROWS`, the particle limit) (for tests).
var thrown: int = 0
var most_a_frame: int = 0
var turned_away: int = 0

var _frame: int = 0
var _owed: float = 0.0
## Its own dice (Feel's, never the game's).
var _rng: RandomNumberGenerator = FeelDice.made(0xA3A7)
## Which live ring is which pulse's.
var _which: GuideRingsScript = GuideRingsScript.new()


func _ready() -> void:
	top_level = true


## The guide's pulse `pulse_level` began (`awakening_pulsed`): its ring is drawn in that level's look.
func pulsed(pulse_level: int) -> void:
	level = pulse_level


## The island told at `told_level` with no pulse (`awakening_level`: a restore, a landing): a ring live
## now is drawn in that level's look.
func level_told(told_level: int) -> void:
	level = told_level
	_which.reset(told_level)


## This frame's rings from `rings` (the live pulses; null: none), `delta` seconds of Feel's clock;
## ring 3's burst into `pool` (null: the motes are off).
func step(rings: PulseView, delta: float, pool: MotesScript) -> void:
	_frame += 1
	var was: float = drawn_radius
	_which.read(rings if guide >= 0 else null)
	for at in range(1, radii.size()):
		var r: int = _which.widest_of(rings, at) if rings != null and guide >= 0 else -1
		radii[at] = snappedf(rings.radius[r], ART_PIXEL) if r >= 0 else 0.0
		if r >= 0:
			centres[at] = rings.centre[r].snapped(Vector2.ONE * ART_PIXEL)
	drawn_level = 0
	drawn_radius = 0.0
	for at in range(radii.size() - 1, 0, -1):
		if radii[at] > 0.0:
			drawn_level = at
			drawn_radius = radii[at]
			drawn_centre = centres[at]
			break
	if radii[3] > 0.0:
		_burst(delta, pool)
	else:
		_owed = 0.0
	if drawn_radius != was or drawn_radius > 0.0:
		queue_redraw()


## Ring 3's motes this frame, thrown outward off its front.
func _burst(delta: float, pool: MotesScript) -> void:
	if pool == null:
		return
	var k: int = pool.kind_index(BURST_KIND)
	if k < 0:
		return
	_owed += BURST_PER_SECOND * clampf(delta, 0.0, 0.1)
	var source: int = MotesScript.spell_source(0, MotesScript.LOOK_EXACT)
	var cut_was: int = pool.cut
	var now: int = 0
	while _owed >= 1.0:
		_owed -= 1.0
		var angle: float = _rng.randf() * TAU
		var out := Vector2(cos(angle), sin(angle))
		var colour: Color = BURST_COLOURS[_rng.randi() % BURST_COLOURS.size()]
		pool.throw_part(k, centres[3] + out * radii[3], out, source, colour, 1, BURST_REACH, BURST_SPREAD, 1.0, false, true)
		thrown += 1
		now += 1
	most_a_frame = maxi(most_a_frame, now)
	turned_away += pool.cut - cut_was


func _draw() -> void:
	for at in range(1, 3):
		if radii[at] > 0.0:
			draw_arc(centres[at], radii[at], 0.0, TAU, POINTS, PALE, WIDTHS[at], false)
	if radii[3] <= 0.0:
		return
	# Ring 3: the void band behind its front, the white-hot edge on it, two looks in turn.
	var width: float = WIDTHS[3]
	draw_arc(centres[3], maxf(radii[3] - width * 0.5, ART_PIXEL), 0.0, TAU, POINTS, VOID, width, false)
	var edge: Color = EDGE_A if (_frame / SHIMMER_FRAMES) % 2 == 0 else EDGE_B
	draw_arc(centres[3], radii[3], 0.0, TAU, POINTS, edge, EDGE_WIDTH, false)
