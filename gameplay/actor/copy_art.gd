class_name CopyArt
extends Sprite2D
## What stands on the post of a body's totem (`TotemLook`), for a body that says so itself in place of a picture of all
## it is made of (`PartsPicture`): a hidden child of its `Sprite`, named as NAMED, its `position` from the totem's feet
## (never from its parent, which leans with the body's casts). One that plants a copy beside itself is told from it so, where a like one would not be (the Hoar Stave).
##
## Its frames may show how near the copy is to breaking: frame 0 is whole, and every hit it took plays `steps_a_hit`
## frames on, a frame each `step_seconds`, so it goes from one look to the next and never jumps. A breaking hit needs
## none. Drawn only.

const NAMED: NodePath = ^"CopyArt"
## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

@export_range(0, 16) var steps_a_hit: int = 0
@export_range(0.01, 1.0, 0.01) var step_seconds: float = 0.05


## The copy art of the body whose sprite is `body_sprite` (null: it has none of its own).
static func of(body_sprite: Sprite2D) -> CopyArt:
	return body_sprite.get_node_or_null(NAMED) as CopyArt if body_sprite != null else null

