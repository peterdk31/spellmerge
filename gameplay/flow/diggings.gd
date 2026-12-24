class_name Diggings
extends RefCounted
## Where an attack may dig (`AttackPlan.digs`, `PropDig`): only where what it digs can be walked round. Pure rules; Flow
## stands the prop.
##
## **Why none ever closes a way:** the whole square round what of it blocks is free floor out to `PropDig.ring`, more than any
## wizard is wide, and no other prop of it stands in that square. So a way that led through the square leads
## round what blocks instead, and what could be reached before (an exit, a chest, a player) still can.


## The places tried are so far apart (px).
const STEP: float = 24.0


## Whether the prop `data`, its feet at `at`, has the free ground `dig` asks for round what of it blocks, and round its
## middle.
static func fits(at: Vector2, data: PropBase, dig: PropDig, grid: RoomGrid) -> bool:
	if dig.mouth > 0.0 and not grid.square_clear(at, dig.mouth, true):
		return false
	var ground: Rect2 = data.ground_rect()
	return grid.square_clear(at + ground.get_center(), half(data, dig), true)


## Half the side of the free square round what blocks (px).
static func half(data: PropBase, dig: PropDig) -> float:
	var size: Vector2 = data.ground_rect().size
	return maxf(size.x, size.y) * 0.5 + dig.ring


## The ground one of them takes, from its feet: what of it blocks, and round its middle what is kept open.
static func claim(data: PropBase, dig: PropDig) -> Rect2:
	return data.ground_rect().merge(Rect2(Vector2.ZERO, Vector2.ZERO).grow(dig.mouth))


## Whether `ground` (a `claim`, where it would stand) keeps off every one of `others`: what is laid out in the room, and
## what was dug before, whoever dug it (each its claim, grown by the ring).
static func keeps_off(ground: Rect2, others: Array[Rect2]) -> bool:
	for other in others:
		if ground.intersects(other, true):
			return false
	return true
