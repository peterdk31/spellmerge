extends RefCounted
## What a benchmark row does to the floor while it plays, on the row's own clock and through the bus alone, as spells
## do (`floor_touched`): a lake beside each wizard, or a slick of oil that burns all through.

## The lake: how far beside its wizard, how wide, and how often (seconds) it is wetted and struck by lightning (live,
## spent, wet).
const LAKE_OFFSET := Vector2(96.0, 0.0)
const LAKE_RADIUS: float = 72.0
const LAKE_WATER: float = 3.0
const LAKE_STRIKE: float = 2.0
## The slick: how wide it is each way round its middle (most of a fight room's floor), how often oil is poured on it
## (a cell burns 6 s and takes oil again as soot: content/cover/floor), how long after that it is lit, and at which places
## (shares of its radius).
const SLICK_RADIUS: float = 200.0
const OIL_EVERY: float = 1.5
const LIT_AFTER: float = 0.5
const LIT_AT: Array[Vector2] = [Vector2.ZERO, Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(-0.6, 0.4), Vector2(0.6, 0.4)]

var _wet_in: float = 0.0
var _strike_in: float = LAKE_STRIKE
var _oil_in: float = 0.0
var _light_in: float = LIT_AFTER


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


## The slick round `middle` poured and lit, `delta` seconds on.
func oil_fire(events: EventBus, middle: Vector2, delta: float) -> void:
	_oil_in -= delta
	_light_in -= delta
	if _oil_in <= 0.0:
		_oil_in = OIL_EVERY
		_touch(events, &"oil", middle, SLICK_RADIUS)
	if _light_in <= 0.0:
		_light_in = OIL_EVERY
		for at: Vector2 in LIT_AT:
			_touch(events, &"fire", middle + at * SLICK_RADIUS, 0.0)


func _touch(events: EventBus, element: StringName, at: Vector2, radius: float) -> void:
	events.floor_touched.emit(EventBus.NO_PLAYER, element, at, radius, 0)
