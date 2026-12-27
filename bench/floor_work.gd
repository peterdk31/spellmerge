extends RefCounted
## What a benchmark row does to the floor while it plays, on the row's own clock and through the bus alone, as spells
## do (`floor_touched`): a lake beside each wizard, or two slicks of oil, one of which always burns.

## The lake: how far beside its wizard, how wide, and how often (seconds) it is wetted and struck by lightning (live,
## spent, wet).
const LAKE_OFFSET := Vector2(96.0, 0.0)
const LAKE_RADIUS: float = 72.0
const LAKE_WATER: float = 3.0
const LAKE_STRIKE: float = 2.0
## The oil: two slicks side by side, how far each lies from the middle of the two and how wide it is, how often oil is
## poured on it (a cell burns 6 s and takes oil again as soot: content/cover/floor), how long after that it is lit, and at
## which places (shares of its radius). A slick lit at once burns out at once: the second begins half a fire later than
## the first, so that one of them always burns.
const SLICKS: Array[Vector2] = [Vector2(-130.0, 0.0), Vector2(130.0, 0.0)]
const SLICK_RADIUS: float = 140.0
const APART: float = 3.5
const OIL_EVERY: float = 1.5
const LIT_AFTER: float = 0.5
const LIT_AT: Array[Vector2] = [Vector2.ZERO, Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(-0.6, 0.4), Vector2(0.6, 0.4)]

var _wet_in: float = 0.0
var _strike_in: float = LAKE_STRIKE
## Each slick's seconds until it is poured and lit.
var _oil_in: PackedFloat64Array = [0.0, APART]
var _light_in: PackedFloat64Array = [LIT_AFTER, APART + LIT_AFTER]


## Each of `wizards`' lake wetted and struck, `delta` seconds on.
func lake(events: EventBus, wizards: Array, delta: float) -> void:
	_wet_in -= delta
	_strike_in -= delta
	for each: Variant in wizards:
		if not is_instance_valid(each):
			continue
		var middle: Vector2 = (each as Node2D).global_position + LAKE_OFFSET
		if _wet_in <= 0.0:
			_touch(events, &"water", middle, LAKE_RADIUS)
		if _strike_in <= 0.0:
			_touch(events, &"lightning", middle, 0.0)
	if _wet_in <= 0.0:
		_wet_in = LAKE_WATER
	if _strike_in <= 0.0:
		_strike_in = LAKE_STRIKE


## The slicks round `middle` poured and lit, `delta` seconds on.
func oil_fire(events: EventBus, middle: Vector2, delta: float) -> void:
	for slick in SLICKS.size():
		var at: Vector2 = middle + SLICKS[slick]
		_oil_in[slick] -= delta
		_light_in[slick] -= delta
		if _oil_in[slick] <= 0.0:
			_oil_in[slick] = OIL_EVERY
			_touch(events, &"oil", at, SLICK_RADIUS)
		if _light_in[slick] <= 0.0:
			_light_in[slick] = OIL_EVERY
			for place: Vector2 in LIT_AT:
				_touch(events, &"fire", at + place * SLICK_RADIUS, 0.0)


func _touch(events: EventBus, element: StringName, at: Vector2, radius: float) -> void:
	events.floor_touched.emit(EventBus.NO_PLAYER, element, at, radius, 0)
