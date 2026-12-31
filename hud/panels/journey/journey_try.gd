class_name JourneyTry
extends Node
## The journey for the developer menu (its Tools tab, "Journey"; the menu finds it by GROUP): which style shows, how many
## staffs walk, and every way of the run shown at once, over whatever is being played.

const GROUP: StringName = &"journey_try"
const STYLE: StringName = &"style"
const STAFFS: StringName = &"staffs"
const SAVED: StringName = &"saved"
const MOST_STAFFS: int = 4
const TAGS: Dictionary[StringName, String] = {&"": "TAKE TURNS"}

var screen: JourneyScreen = null
var staffs: int = MOST_STAFFS


func _init() -> void:
	add_to_group(GROUP)


## Its rows: `id`, `name`, and `tag` (what a choice stands at; "" for one that shows the journey).
func rows() -> Array[Dictionary]:
	var pin: StringName = JourneyStyles.pinned(screen.settings)
	var out: Array[Dictionary] = [
		{"id": STYLE, "name": "Style", "tag": TAGS[&""] if pin == &"" else JourneyStyles.name_of(pin).to_upper()},
		{"id": STAFFS, "name": "Staffs", "tag": str(staffs)},
	]
	var places: Array[JourneyRoad.Place] = JourneyRoad.shared().places
	for at in range(1, places.size()):
		out.append({"id": StringName(str(at)), "name": "A run's start" if at == 1 else "After %s" % places[at - 1].name, "tag": ""})
	out.append({"id": SAVED, "name": "A saved run", "tag": ""})
	return out


## Row `id` picked. True when the journey shows now.
func pick(id: StringName) -> bool:
	if id == STYLE:
		JourneyStyles.pin_next(screen.settings)
		screen.prepare()
		return false
	if id == STAFFS:
		staffs = staffs % MOST_STAFFS + 1
		return false
	var to: int = JourneyRoad.shared().places.size() - 2 if id == SAVED else int(String(id))
	screen.preview(to if id == SAVED else to - 1, to, staffs)
	return true
