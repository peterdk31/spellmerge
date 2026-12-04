class_name SoulWisps
extends Node2D
## The souls' wisps (`Entities`, gameplay/ai/README.md, "Souls"): where a soul fell or went, its staff's
## head fades out, rising and growing a little, over WISP_TIME. A fixed set of WISPS sprites, made once
## as Entities is made; the oldest is taken again past that.
##
## The drawing only, as a look: a step asks for a wisp (`ask`, which touches no node), and the asks are
## drawn at the tick's end on the main thread (`draw`, Entities' `hands_views`), or at once after a step
## by hand. It reads Entities' clock, handed in, and keeps nothing the game plays by.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## Seconds a wisp fades over, how far it rises and grows meanwhile, and how many can show at once.
const WISP_TIME: float = 0.45
const WISP_RISE: float = 10.0
const WISP_GROW: float = 0.35
const WISPS: int = 8

## The sprites, the clock each began at (-1 for none) and where, and the next to take round.
var _sprites: Array[Sprite2D] = []
var _born: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector2Array = PackedVector2Array()
var _next: int = 0
## The wisps asked for since the last `draw`: WISPS of [where, head, frame (its column the aim's, its
## row the ramp's)], `_asked` how many.
var _asks: Array[Array] = []
var _asked: int = 0


func _init() -> void:
	name = "Wisps"
	for i in WISPS:
		var wisp := Sprite2D.new()
		wisp.name = "Wisp%d" % i
		wisp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wisp.visible = false
		add_child(wisp)
		_sprites.append(wisp)
		_asks.append([Vector2.ZERO, null, Vector2i.ZERO])
	_born.resize(WISPS)
	_from.resize(WISPS)
	_born.fill(-1.0)


## A wisp of the staff head `head` (its frame `frame` of the head's sheet) to begin at `at` at the next
## `draw`. Past WISPS asks before it, the last is written over. Touches no node.
func ask(at: Vector2, head: Texture2D, frame: Vector2i) -> void:
	if head == null:
		return
	var row: Array = _asks[mini(_asked, WISPS - 1)]
	row[0] = at
	row[1] = head
	row[2] = frame
	_asked = mini(_asked + 1, WISPS)


## How many wisps show (tests).
func showing() -> int:
	var found: int = 0
	for i in WISPS:
		if _born[i] >= 0.0:
			found += 1
	return found


## Draw at the clock `clock` (seconds): the asks taken as new wisps, then each fading, rising and
## growing over WISP_TIME, hidden once done.
func draw(clock: float) -> void:
	for i in _asked:
		var row: Array = _asks[i]
		var at: int = _next
		_next = (_next + 1) % WISPS
		var wisp: Sprite2D = _sprites[at]
		_born[at] = clock
		_from[at] = row[0] as Vector2
		wisp.texture = row[1] as Texture2D
		wisp.hframes = StaffLook.DIRECTIONS
		wisp.vframes = StaffLook.RAMPS
		wisp.frame_coords = row[2] as Vector2i
		wisp.offset = (Vector2(StaffLook.FRAME_SIZE, StaffLook.FRAME_SIZE) * 0.5 - StaffLook.GRIP) * float(ArtDetail.of(wisp.texture))
		wisp.visible = true
	_asked = 0
	for i in WISPS:
		if _born[i] < 0.0:
			continue
		var wisp: Sprite2D = _sprites[i]
		var age: float = (clock - _born[i]) / WISP_TIME
		if age >= 1.0 or age < 0.0:
			_born[i] = -1.0
			wisp.visible = false
			continue
		var eased: float = smoothstep(0.0, 1.0, age)
		wisp.position = _from[i] + Vector2(0.0, -WISP_RISE * eased)
		wisp.modulate = Color(SoulLook.PALE, SoulLook.ALPHA * (1.0 - eased))
		ArtDetail.fit(wisp, Vector2.ONE * (1.0 + WISP_GROW * eased))
