extends RefCounted
## The fences' hums (the Fence card): each half of a fence hums as what it is drawn in (`FenceLooks.codes`, its
## outermost element), all of one kind sharing one loop (`crowd_loops.gd`). How they sound as they strike:
## `FenceLooks.cue_of`. View only; nothing is allocated.

const CrowdLoopsScript := preload("res://gameplay/feel/crowd_loops.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const FenceLooksScript := preload("res://gameplay/feel/fence_looks.gd")

const VIEW_ONLY: bool = true

## Whom the loops are held for: nobody's id, and not the statuses' (`ElementSounds.HOLDER`).
const HOLDER: int = -101
## The loop of each of `FenceLooks.ELEMENTS`: the elements' own, a taut string for the thread, a slow drip for oil.
const HUMS: Array[StringName] = [&"fence_hum", &"fire_hum", &"frost_hum", &"lightning_hum", &"void_hum", &"water_hum", &"storm_hum", &"fence_drip", &"mend_hum"]

var held: HeldSoundsScript = null:
	set(value):
		held = value
		_loops.held = value
var _loops: CrowdLoopsScript = CrowdLoopsScript.new(HOLDER)


## The hums of the fences `looks` draws now, `delta` real seconds after the last frame, `middle` the world point in
## the picture's middle. Returns how many loops are heard.
func step(looks: FenceLooksScript, delta: float, middle: Vector2) -> int:
	_loops.begin()
	for n in looks.shown():
		if _loops.full():
			break
		var codes: Vector2i = looks.codes(n)
		var from: Vector2 = looks.end_of(n, false)
		var to: Vector2 = looks.end_of(n, true)
		_loops.add(HUMS[codes.x % 10 - 1], from.lerp(to, 0.25))
		if codes.y % 10 != codes.x % 10:
			_loops.add(HUMS[codes.y % 10 - 1], from.lerp(to, 0.75))
	return _loops.end(delta, middle)
