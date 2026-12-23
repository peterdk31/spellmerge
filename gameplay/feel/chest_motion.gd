extends RefCounted
## One reward chest as it moves (gameplay/feel/reward_items.gd draws it): it falls in and lands with
## its weight, rattles now and then, lifts its lid a crack as its owner comes near, crouches and flings
## it open for the reward menu, gives what was picked and stands empty, its light out, before it goes.
##
## Its lid, its squash and its lights each run after what is wanted of them now (`step`), from wherever
## they are: the lid and the squash on springs, the rest eased. So whatever comes in whatever order (a
## menu shut as it opens, a pick in the middle of a rattle, a restore) nothing jumps (docs/STYLE.md,
## "Smooth"). View only, on real time; it allocates nothing as it steps.

## Its fall (world pixels, seconds), and how soon it is whole as it comes into sight.
const DROP: float = 44.0
const FALL_SECONDS: float = 0.24
## The one small hop its landing gives back.
const HOP: float = 5.0
const HOP_SECONDS: float = 0.17
const SHOW_SECONDS: float = 0.1
## How long the dust of its landing hangs.
const DUST_SECONDS: float = 0.6
## The longest step the springs take at once (a slow frame is several).
const LONGEST: float = 1.0 / 60.0
## The lid's spring (its rate, its damping): open in about an eighth of a second, a little past, back.
const LID_RATE: float = 15.0
const LID_DAMPING: float = 0.55
const SQUASH_RATE: float = 26.0
const SQUASH_DAMPING: float = 0.34
## How hard it is squashed as it lands, crouches to open, gives and rattles.
const LANDS: float = 7.2
const HOP_LANDS: float = 3.0
const CROUCHES: float = 4.6
const GIVES: float = 3.6
const RATTLES: float = 1.0
const LID_CLATTERS: float = 2.6
## How far open its lid stands with its owner near, and in reach.
const NEAR_LID: float = 0.075
const REACH_LID: float = 0.18
## It crouches this long before the lid goes up, and stays open this long after its menu is shut (a
## pick takes a moment to come back).
const CROUCH_SECONDS: float = 0.07
const HOLD_SECONDS: float = 0.3
## Between two rattles.
const RATTLE_SECONDS: float = 3.4
## From its pick: when it bursts (as it always did, nine frames), when what was picked leaves for its
## owner and has got there, when its light is let go and when it goes; and how long that takes.
const BURST_AT: float = 0.15
const PRIZE_LEAVES: float = 0.45
const PRIZE_THERE: float = 0.8
const SPENT_AT: float = 0.7
const GOES_AT: float = 1.6
const GO_SECONDS: float = 0.5
const BURST_SECONDS: float = 0.7
## How quickly its light, its shaft of light and its offers come and go (a second).
const LIGHT_RATE: float = 6.0
const SHAFT_RATE: float = 3.0
const OFFERS_RATE: float = 7.0
## How long a reroll's other tier takes to come over the one before, and a pick a restore takes back.
const TIER_SECONDS: float = 0.25
const BACK_SECONDS: float = 0.15
const LIGHT_NEAR: float = 0.3
const LIGHT_REACH: float = 0.5

## What was told: where it stands, whose it is, what it holds.
var at: Vector2 = Vector2.ZERO
var player: int = 0
var tier: int = 0
var kind: int = 0
var lying: bool = true
## Forgotten by a restore: gone unless it is said again.
var forgotten: bool = false
var near: bool = false
var in_reach: bool = false
var menu: bool = false
## Seconds since it was picked (-1: not), and which of its offers was.
var picked_for: float = -1.0
var choice: int = -1
## What a restore takes back of a pick: how long it had been picked, and how much of it is still seen.
var back_from: float = -1.0
var back: float = 0.0

## As drawn.
var age: float = 0.0
var lid: float = 0.0
var squash: float = 0.0
var light: float = 0.0
var shaft: float = 0.0
## How much of it is here: 1 whole, down to 0 as it goes.
var here: float = 1.0
var outline: float = 0.0
## How far it has sunk as it goes, spent (0 to 1).
var sunk: float = 0.0
## Its tier as drawn: `tier_drawn` coming over `tier_from`, `tier_turn` (0 to 1) of the way.
var tier_drawn: int = -1
var tier_from: int = 0
var tier_turn: float = 1.0
## How far its offers have risen out of it (0 to 1), those drawn, and those it holds now.
var offered: float = 0.0
var icons: Array[Texture2D] = []
var icons_told: Array[Texture2D] = []

var _lid_speed: float = 0.0
## How far its offers had risen as it was picked.
var _picked_at: float = 0.0
var _squash_speed: float = 0.0
var _crouch: float = 0.0
var _held: float = 0.0
var _rattle: float = 0.0


## `number` staggers its rattles, so chests side by side never move as one.
func _init(number: int = 0) -> void:
	_rattle = RATTLE_SECONDS * (0.5 + fposmod(float(number) * 0.37, 1.0))


func landed() -> bool:
	return age >= FALL_SECONDS


## How high over its place it is (world pixels): falling, then its hop.
func lift() -> float:
	if landed():
		var hop: float = clampf((age - FALL_SECONDS) / HOP_SECONDS, 0.0, 1.0)
		return HOP * 4.0 * hop * (1.0 - hop)
	var share: float = clampf(age / FALL_SECONDS, 0.0, 1.0)
	return DROP * (1.0 - share * share)


## How much of it is seen: coming in, whole, going.
func alpha() -> float:
	return minf(age / SHOW_SECONDS, 1.0) * here


## Whether it is wanted open: its menu is, or was a moment ago, or it was picked.
func opened() -> bool:
	return menu or _held > 0.0 or picked_for >= 0.0


## Said lying (again).
func lie() -> void:
	lying = true
	forgotten = false
	if picked_for >= 0.0:
		back_from = picked_for
		back = 1.0
	picked_for = -1.0


## Picked: it gives.
func pick() -> void:
	if picked_for < 0.0:
		picked_for = 0.0
		_picked_at = offered
		choice = -1
		back = 0.0
	lying = false


## How long since its pick for what was picked: a pick a restore took back stays where it was as it fades.
func prize_age() -> float:
	return picked_for if picked_for >= 0.0 else back_from


## How far what was picked has risen (0 to 1): on from where the pick found it, never back.
func prize() -> float:
	return lerpf(smoothstep(0.0, 1.0, _picked_at), 1.0, clampf(prize_age() / BURST_AT, 0.0, 1.0))


## How much of what was picked is seen, but for its way to its owner.
func prize_seen() -> float:
	return 1.0 if picked_for >= 0.0 else back


## `delta` seconds on. True as it bursts, once.
func step(delta: float) -> bool:
	var bursts: bool = false
	var left: float = minf(maxf(delta, 0.0), 0.25)
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		bursts = _step(by) or bursts
		left -= by
	return bursts


func gone() -> bool:
	return here <= 0.0


func _step(by: float) -> bool:
	var fell: bool = not landed()
	var hopped: bool = age < FALL_SECONDS + HOP_SECONDS
	age += by
	if fell and landed():
		_squash_speed += LANDS
		_lid_speed += LID_CLATTERS
	if hopped and age >= FALL_SECONDS + HOP_SECONDS:
		_squash_speed += HOP_LANDS
	var was_picked: float = picked_for
	if picked_for >= 0.0:
		picked_for += by
	var bursts: bool = was_picked >= 0.0 and was_picked < BURST_AT and picked_for >= BURST_AT
	if bursts:
		_squash_speed -= GIVES
	if back > 0.0:
		back = move_toward(back, 0.0, by / BACK_SECONDS)
		if back <= 0.0:
			choice = -1
	if tier_drawn < 0:
		tier_drawn = tier
	tier_turn = move_toward(tier_turn, 1.0, by / TIER_SECONDS)
	if tier_turn >= 1.0 and tier != tier_drawn:
		tier_from = tier_drawn
		tier_drawn = tier
		tier_turn = 0.0
	var wants: bool = opened()
	if menu:
		_held = HOLD_SECONDS
	else:
		_held = maxf(_held - by, 0.0)
	_step_lid(by, wants)
	_squash_speed += (-SQUASH_RATE * SQUASH_RATE * squash - 2.0 * SQUASH_DAMPING * SQUASH_RATE * _squash_speed) * by
	squash = clampf(squash + _squash_speed * by, -0.2, 0.25)
	var spent: bool = picked_for >= SPENT_AT
	var bright: float = 0.0 if spent or not lying and picked_for < 0.0 else (1.0 if wants else (LIGHT_REACH if in_reach else (LIGHT_NEAR if near else 0.0)))
	light = move_toward(light, bright, LIGHT_RATE * by * (0.4 if spent else 1.0))
	shaft = move_toward(shaft, 1.0 if lying and landed() else 0.0, SHAFT_RATE * by)
	# Its offers come up out of it once its lid is out of their way; other ones (a reroll) as these are in.
	var same: bool = icons == icons_told
	if not same and offered <= 0.0:
		icons.assign(icons_told)
		same = true
	offered = move_toward(offered, 1.0 if same and picked_for < 0.0 and back <= 0.0 and wants and lid > 0.55 else 0.0, OFFERS_RATE * by)
	var stays: bool = lying or picked_for >= 0.0 and picked_for < GOES_AT
	here = move_toward(here, 1.0 if stays else 0.0, by / GO_SECONDS)
	sunk = move_toward(sunk, 0.0 if stays or picked_for < 0.0 else 1.0, by / GO_SECONDS)
	return bursts


func _step_lid(by: float, wants: bool) -> void:
	if not wants:
		_crouch = 0.0
		_rattle -= by
		if _rattle <= 0.0:
			_rattle += RATTLE_SECONDS
			if landed() and lying:
				_lid_speed += LID_CLATTERS
				_squash_speed += RATTLES
	elif lid < 0.5 and _crouch <= 0.0:
		_squash_speed += CROUCHES
		_crouch = by
	elif _crouch > 0.0:
		_crouch += by
	var to: float = REACH_LID if in_reach and lying else (NEAR_LID if near and lying else 0.0)
	if wants and (_crouch <= 0.0 or _crouch >= CROUCH_SECONDS):
		to = 1.0
	_lid_speed += (LID_RATE * LID_RATE * (to - lid) - 2.0 * LID_DAMPING * LID_RATE * _lid_speed) * by
	lid += _lid_speed * by
	if lid < 0.0:
		# It claps shut and hops once.
		lid = 0.0
		_lid_speed = absf(_lid_speed) * 0.25
