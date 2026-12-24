class_name StatusLook
extends Resource
## How a status looks on a body: a thing on or round it (a block of ice, flames, a ring of runes),
## told by its shape alone. One folder a status, `content/statuses/<id>/`, with this resource
## (`<id>.tres`) and its shaders; the registry finds it by its `id`, the status's, so a new status's
## look is a new folder and no list is edited. Drawn by `gameplay/feel/status_looks.gd`, which knows
## no status by name. A look changes nothing in the game.
##
## A look is up to two drawings, each a shader including `gameplay/feel/status_look.gdshaderinc`
## (which says what a shader is handed): `front` over the body, and `floor` under every body, round
## its feet (a puddle; the far half of what goes round it).

## Its status's id (`Combat.STATUSES`), also its folder's and its file's name.
@export var id: StringName = &""
## What it draws over the body and under it (null: nothing there).
@export var front: Shader = null
@export var floor: Shader = null
## The two palette materials its shaders draw in (`Palette`; their shades: the shader's `shades`).
@export var material: StringName = &"bone"
@export var second: StringName = &"bone"
## The body is seen through it (a block of ice): it may be drawn over the body's eyes. Any other `front`
## keeps them clear, its last word `eyes_clear` (the shader include).
@export var see_through: bool = false
## Where it is drawn among the others on one body, the lowest first.
@export var order: int = 0

@export_group("Reach")
## How far past the body it is drawn (px, on a body of a common staff's size; more on a bigger one):
## to the sides, over its top, under its foot; and round the feet on the floor.
@export_range(0.0, 64.0, 1.0) var aside: float = 10.0
@export_range(0.0, 64.0, 1.0) var above: float = 10.0
@export_range(0.0, 64.0, 1.0) var below: float = 6.0
@export_range(0.0, 64.0, 1.0) var around: float = 16.0

@export_group("Time")
## The seconds it takes to come and to go.
@export_range(0.05, 3.0, 0.05) var arrives: float = 0.25
@export_range(0.05, 3.0, 0.05) var leaves: float = 0.4
## The strength it is drawn full at, in the status's own units (`CombatView.status_row`), or with
## `by_stacks` the stacks; 0: always full.
@export_range(0.0, 200.0, 0.1) var full_at: float = 0.0
@export var by_stacks: bool = false
## It is seen to run out over its last seconds, this many; 0: over the whole of it.
@export_range(0.0, 10.0, 0.1) var ebbs: float = 1.0
## It stays as it was put on, however its body is drawn after (what holds a body still).
@export var still: bool = false


func kind() -> StringName:
	return &"status_look"


## What is wrong with it, one line each (empty when nothing is).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("a status look needs an id")
	if front == null and floor == null:
		found.append("%s: it draws nothing (no front, no floor)" % id)
	if front != null and not see_through and not front.code.contains("eyes_clear("):
		found.append("%s: its front hides the body's eyes (end it with `eyes_clear`, or say `see_through`)" % id)
	for name: StringName in [material, second]:
		if not Palette.has(name) or Palette.OWNED.has(name):
			found.append("%s: %s is no material a status may wear" % [id, name])
	return found


## How strong it is drawn, 0 to 1, of a status `strength` strong stacked `stacks` times.
func share_of(strength: float, stacks: float) -> float:
	if full_at <= 0.0:
		return 1.0
	return clampf((stacks if by_stacks else strength) / full_at, 0.0, 1.0)


## How much of it is still to come, 1 to 0, of a status with `left` seconds of its `whole`.
func share_left(left: float, whole: float) -> float:
	var over: float = ebbs if ebbs > 0.0 else whole
	return clampf(left / over, 0.0, 1.0) if over > 0.0 else 0.0
