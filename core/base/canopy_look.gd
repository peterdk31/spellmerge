class_name CanopyLook
extends Resource
## How a canopy on ribs (`CanopyBody`, gameplay/actor/canopy_body.gd: a parasol) is while its body does
## nothing: how open, how torn, how far the jungle has it. A body's own (`CanopyBody.look`), and another from
## a phase on (`PhaseLook.canopy`), eased from the one to the other. Drawn only.

## Its ribs, each from its first number at the pole's top to its second at its end (radians off the pole's
## own way down): (0.42, -0.1) is shut, (1.5, 0.55) open, (1.5, 1.3) flat, (1.75, 2.5) blown inside out.
@export var ribs: Vector2 = Vector2(1.5, 0.55)
## How far it is grown over with leaves and creepers (0 none, 1.3 all of it), how torn it is and how soaked
## (0 to 1).
@export_range(0.0, 1.5, 0.01) var grown: float = 0.0
@export_range(0.0, 1.0, 0.01) var torn: float = 0.0
@export_range(0.0, 1.0, 0.01) var soaked: float = 0.0
## It is a sail: held out behind the way its body's own moves carry it.
@export var sails: bool = false
