class_name JourneyView
extends RefCounted
## The journey's picture as it stands this frame: what `journey_walk.gd` moves and a style (`journey_style.gd`) draws.
## The two never know each other. Points are in the picture's pixels (`JourneyRoad`).


## One of the party.
class Staff:
	extends RefCounted
	## Its seat (its colour), and its staff (null: none known, a plain one is drawn).
	var seat: int = 0
	var base: StaffBase = null
	## Its foot on the road, how high it is off the ground (px), how it leans (radians) and how it is pressed flat
	## (0 none, 1 most; below 0 drawn out).
	var foot: Vector2 = Vector2.ZERO
	var lift: float = 0.0
	var lean: float = 0.0
	var squash: float = 0.0
	## Where it looks (-1, 0 or 1 each way), and whether its eyes are shut (0 open, 1 shut).
	var look: Vector2i = Vector2i.ZERO
	var lids: float = 0.0


var road: JourneyRoad = null
## Seconds the picture has stood.
var time: float = 0.0
## The road's stretch the party stands in or walks to (`JourneyRoad.places`).
var here: int = 0
## How far along the whole road the way is walked: behind it, it is marked as walked.
var walked: float = 0.0
## By stretch: how far it has woken, 0 (asleep) to 1. A place is beaten when the party has left it.
var awake: PackedFloat32Array = PackedFloat32Array()
var beaten: PackedByteArray = PackedByteArray()
## How far the name of the place the party comes to is written, 0 to 1.
var named: float = 0.0
var staffs: Array[Staff] = []
## What of the picture is seen: its middle, and how many times larger than whole it is.
var middle: Vector2 = JourneyRoad.SIZE * 0.5
var zoom: float = 1.0


## Where the picture's own pixels lie on the screen's, as it is looked at now.
func framing() -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, JourneyRoad.SIZE * 0.5 - middle * zoom)
