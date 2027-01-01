extends RefCounted
## The staffs a boss's fall hangs straight on the save's rack (`StaffBase.home_from`; docs/milestones/kept-staffs.md, "How
## you get one"): each there once its boss was ever beaten on that save, and one that is not there comes back as its
## boss falls again. Static only, the save keeper's.

const RegistryScript := preload("res://core/registry/registry.gd")

const FOLDER: StringName = &"wizard"


## Hang on `save`'s rack what the bosses it has beaten give and it does not hold, of the staffs in `registry`. Returns
## what was hung.
static func hang_on(save: SaveFile, registry: RegistryScript) -> Array[KeptStaff]:
	var hung: Array[KeptStaff] = []
	if save == null or registry == null:
		return hung
	var kept: SaveMeta = save.meta()
	var beaten: Array[StringName] = DeedRule.beaten_by(kept.ids(SaveMeta.DEEDS), registry.get_all(RegistryScript.META_FOLDER))
	for resource: Resource in registry.get_all(FOLDER):
		var staff := resource as StaffBase
		if staff == null or staff.home_from == &"" or (kept.beaten_of(staff.home_from) <= 0 and not beaten.has(staff.home_from)):
			continue
		if kept.rack.any(func(other: KeptStaff) -> bool: return other.id == staff.id):
			continue
		var given: KeptStaff = KeptStaff.given(staff)
		if save.hang_staff(given):
			hung.append(given)
	return hung
