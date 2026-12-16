class_name CoastSocket
extends Node2D
## A socket on the hub's coast (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk
## and islets"): where an islet's bridge of runes meets the first island. Add one to the hub's scene at
## its top level (so `tools/ground_shape.py`, which keeps cracks clear of every node under a group,
## draws its ground as before), on the floor a few pixels inside the coast, and pick the way it faces:
## out of the island, the way the bridge leaves it. Its `number` is what an islet names (`IsletBase.
## socket`); two islets on one socket, or one on a socket the hub has not, are problems
## (`IsletBase.problems`, `IsletBase.socket_problems`; tests/gameplay/flow/test_hub_islets.gd fails on any).
##
## The game reads it (`RoomPlaces.coast_at`, `coast_facing`, by number) and never shows it: it is taken
## out before play as placements are (`RoomPlaces.strip`). A plain node, no editor script.
##
## **The bridge** (`bridge_rect`): a walkway WIDTH wide from INSET inside the coast at
## the socket, out along the way it faces for its length, and INSET on into the islet's floor, so the
## coast's bays and points never leave a gap between the floors and the bridge. Its glyphs are lit one
## at a time from the coast outward (`glyphs`, GLYPH apart). **The islet** stands with its landing
## (`IsletBase.landing`, a point of its own coast in its ground's pixels) the bridge's length out from
## the socket (`islet_origin`). Plain arithmetic on whole numbers: the same on every machine.

## The bridge's width across the way it leaves, in pixels (room for four wizards abreast).
const WIDTH: float = 48.0
## How far the bridge reaches into the floor at each end, in pixels.
const INSET: float = 24.0
## The distance between two glyphs along the bridge, in pixels.
const GLYPH: float = 8.0

## Its number among the coast's sockets (what an islet names).
@export var number: int = 0
## The way it faces, out of the island (`RoomSocket.Facing`).
@export var facing: RoomSocket.Facing = RoomSocket.Facing.NORTH


## The bridge of a socket at `at` facing `way_facing`, `length` pixels over the void (from the socket to
## the islet's landing), in room pixels: WIDTH wide across that way, INSET into the floor at each end.
static func bridge_rect(at: Vector2, way_facing: int, length: float) -> Rect2:
	var way: Vector2 = RoomSocket.way(way_facing)
	var from: Vector2 = at - way * INSET
	var to: Vector2 = at + way * (length + INSET)
	var half := Vector2(absf(way.y), absf(way.x)) * WIDTH * 0.5
	var low: Vector2 = from.min(to) - half
	var high: Vector2 = from.max(to) + half
	return Rect2(low, high - low)


## Where an islet's ground stands (its top left, room pixels): its `landing` (its ground's pixels) put
## `length` pixels out from a socket at `at` facing `way_facing`.
static func islet_origin(at: Vector2, way_facing: int, length: float, landing: Vector2) -> Vector2:
	return at + RoomSocket.way(way_facing) * length - landing


## How many glyphs a bridge of `length` pixels over the void has, from the coast to the islet.
static func glyphs(length: float) -> int:
	return maxi(1, floori(length / GLYPH))


## The middle of glyph `i` (0: at the coast) of the bridge of a socket at `at` facing `way_facing`.
static func glyph_at(at: Vector2, way_facing: int, i: int) -> Vector2:
	return at + RoomSocket.way(way_facing) * (GLYPH * (float(i) + 0.5))
