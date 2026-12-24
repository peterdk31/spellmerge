extends "res://tests/support/suite.gd"
## The native module's marks and pits (`GroundKernel.draw_marks`, `draw_pits`) given a shape or a style
## that lacks something: an error is logged and nothing is drawn from it, never a crash. What each needs
## is in content/grounds/README.md ("marks") and content/edges/README.md ("shaft").
# Each thing refused is an engine error in the log.
# unit-test-logs-engine-errors

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const NativeScript := preload("res://core/native/native.gd")


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


## arena_07's ground as `change` leaves its spec, drawn on: whether that changed nothing.
func _left_alone(kernel: Object, pass_name: StringName, change: Callable) -> bool:
	var room := _registry().get_resource(&"rooms", &"arena_07") as RoomBase
	var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _registry()).duplicate(true)
	var art: Dictionary = kernel.call(&"draw", spec)
	var was: Array[int] = [hash(art["floor"]), hash(art["fine_floor"]), hash(art["fine_under"])]
	change.call(spec)
	var drawn: Dictionary = kernel.call(pass_name, art, spec)
	return [hash(drawn["floor"]), hash(drawn["fine_floor"]), hash(drawn["fine_under"])] == was


func test_what_lacks_something_is_not_drawn() -> void:
	if not NativeScript.loaded():
		print("GROUND PASSES: skipped, no native module on this machine")
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "the native module is there (SPELLMERGE_NATIVE=required)")
		return
	var kernel: Object = NativeScript.ground_kernel()
	check(not _left_alone(kernel, &"draw_marks", func(_spec: Dictionary) -> void: pass), "sound marks are drawn")
	check(not _left_alone(kernel, &"draw_pits", func(_spec: Dictionary) -> void: pass), "sound pits are drawn")
	check(_left_alone(kernel, &"draw_marks", func(spec: Dictionary) -> void: spec["shape"]["marks"] = []), "no marks")
	check(_left_alone(kernel, &"draw_pits", func(spec: Dictionary) -> void: spec["shape"]["pits"] = []), "no pits")
	check(_left_alone(kernel, &"draw_marks", func(spec: Dictionary) -> void: spec["grounds"][0].erase("marks")), "a ground with no marks' colours")
	check(_left_alone(kernel, &"draw_marks", func(spec: Dictionary) -> void: spec["grounds"][0]["marks"]["earth"] = ["#101010"]), "one earth")
	for mark: Dictionary in [
		{}, {"kind": "stain", "at": [], "radii": [9, 9], "of": "moss"}, {"kind": "stain", "at": [[99, 99]], "radii": [0, 9], "of": "moss"},
		{"kind": "stain", "at": [[99, 99]], "radii": [9, 9], "of": "nothing"}, {"kind": "roots", "at": [[99, 99]]}, {"kind": "inlay", "at": []},
	]:
		check(_left_alone(kernel, &"draw_marks", func(spec: Dictionary) -> void: spec["shape"]["marks"] = [mark]), "the mark %s" % mark)
	for name: String in ["lip", "wall", "below", "things", "cut"]:
		check(_left_alone(kernel, &"draw_pits", func(spec: Dictionary) -> void: spec["styles"][1]["shaft"].erase(name)), "a shaft with no %s" % name)
	check(_left_alone(kernel, &"draw_pits", func(spec: Dictionary) -> void: spec["styles"][1]["shaft"]["wall"]["block"] = [16, 9]), "blocks upside down")
	check(_left_alone(kernel, &"draw_pits", func(spec: Dictionary) -> void: spec["styles"][1]["shaft"]["wall"]["fade"] = [120, 120, 120, 120, 120, 120]), "a fade past all")
	# A thing that stands outside its pit, or a pit whose things have no place: the pits are drawn without.
	for pit: Dictionary in [{"centre": [300, 200], "radii": [30, 24], "shaft": [{"kind": "beam", "at": 150}]}, {"points": [[290, 180], [330, 180], [330, 220], [290, 220]], "shaft": [{"kind": "beam", "at": 40}]}]:
		check(not _left_alone(kernel, &"draw_pits", func(spec: Dictionary) -> void: spec["shape"]["pits"] = [pit]), "the pit %s is drawn" % pit)
