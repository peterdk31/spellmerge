class_name Diggings
extends RefCounted
## Where an attack may dig (`AttackPlan.digs`, `PropDig`): only where what it digs can be walked round. Pure rules; Flow
## stands the prop.
##
## **Why none ever closes a way:** the whole square round what of it blocks is free floor out to `PropDig.ring`, more than any
## wizard is wide, and no other prop of it stands in that square. So a way that led through the square leads
## round what blocks instead, and what could be reached before (an exit, a chest, a player) still can.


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


## How far apart two of them stand at least along one of the axes, middle to middle (px).
static func reach(data: PropBase, dig: PropDig) -> float:
	return maxf(half(data, dig) + maxf(data.ground_rect().size.x, data.ground_rect().size.y) * 0.5, 2.0 * dig.mouth)
