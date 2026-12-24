class_name LyingPart
extends BodyPart
## What of a body shows only as it lies in wait (`LyingPose`): the turf its head sinks into, which closes over it as it
## comes down flat and is thrown off as it leaves the floor, standing upright however its body lies; or its lids, which
## come down as it lies still and fly open once it is sprung.
##
## Drawn only, as every part.

enum Shows { FLAT, SHUT }

@export var shows: Shows = Shows.FLAT
## The size it grows from (a share).
@export_range(0.0, 1.0) var from_size: float = 0.35


func show_pose(body: BodyPose) -> void:
	var laid: LyingPose = body.lying
	var share: float = 0.0
	if laid != null:
		share = laid.flat if shows == Shows.FLAT else laid.shut
	if visible != (share > 0.01):
		visible = share > 0.01
	if not visible:
		return
	super.show_pose(body)
	if shows == Shows.SHUT:
		scale.y *= share
		return
	scale *= lerpf(from_size, 1.0, share)
	self_modulate.a = share
	global_rotation = 0.0
