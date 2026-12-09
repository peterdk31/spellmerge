class_name DevSpawns
extends RefCounted
## Where the developer menu's spawn stands (the owner, 2026-12-09: "spawn enemies bosses"; the command
## `dev_spawn_requested`, Flow's `_on_dev_spawn_requested`): in front of the asking seat's wizard,
## along its aim, far enough that the body's own footprint and the wizard's never touch; Flow then
## moves it to the nearest clear ground. Static only; pure.

## Room pixels between the wizard's edge and the body's.
const GAP: float = 40.0
## The wizard's reach assumed for its own footprint.
const WIZARD_REACH: float = 12.0


## The spot `radius` (the body's footprint) stands at, in front of a wizard at `place` aiming along
## `aim` (DOWN for no aim).
static func spot(place: Vector2, aim: Vector2, radius: float) -> Vector2:
	var way: Vector2 = aim.normalized() if aim.length_squared() > 0.0001 else Vector2.DOWN
	return place + way * (WIZARD_REACH + GAP + maxf(radius, 0.0))
