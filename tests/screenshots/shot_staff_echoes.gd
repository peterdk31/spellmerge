extends "res://tests/support/screenshot.gd"
## Echoes of a staff's strikes (gameplay/feel/stand_ins.gd; the owner, 2026-12-17, "Draw each extra
## weapon"): a real wizard in a run casts a spear with Triple, a whip with Plus Two, a foe's flail with
## Double and a chakram with Plus Two, a Double of a spear and a whip and one of a flail and a hammer, and each strike its staff
## does not play itself is drawn as a see-through echo of the staff in its own carrier's form, at
## that strike's place. Shot as they strike and as they go:
## `staff_echoes_<cards>_<moment>`, a 3x crop round the wizard.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## Each: the cards, then the frames after the one before each moment is shot at, from the first
## frame its echoes show (after its cast's wind-up): as they strike, hold and go; and true for a foe's build.
const CASTS: Array = [
	[[&"triple", &"javelin", &"javelin", &"javelin"], [1, 3, 6]],
	[[&"plus_two", &"whip"], [1, 3, 6]],
	# (A foe's whirl: a wizard's smash needs no echo, each of its balls being drawn on its own chain.)
	[[&"double", &"flail", &"flail"], [6, 20, 40], true],
	[[&"plus_two", &"chakram"], [6, 20, 40]],
	# Two carriers: each echo its own carrier's weapon (the owner, 2026-12-17).
	[[&"double", &"javelin", &"whip"], [1, 3, 6]],
	[[&"double", &"flail", &"hammer"], [6, 20, 40]],
]
const MOMENTS: Array[String] = ["strike", "hold", "go"]


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: SpellRuntime = root.get_node("Spells") as SpellRuntime
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard")
		return
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(20)
	for row: Array in CASTS:
		var ids: Array[StringName] = []
		ids.assign(row[0])
		spells.install_staff(wizard.id, 3, spells.compile_staff(ids, STAFF, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], row.size() > 2))
		spells.cast_staff(wizard.id, 3, wizard.global_position, wizard.aim, 100.0)
		var echoes := StandInView.new()
		var shown: bool = await wait_for(func() -> bool:
			spells.read_stand_ins(echoes)
			return echoes.count > 0, 180)
		if not shown:
			fail("%s shows no echo" % [ids])
			return
		for m in MOMENTS.size():
			await settle(int(row[1][m]))
			await snap(wizard.global_position + Vector2(30.0, -12.0), "staff_echoes_%s_%s" % ["_".join(PackedStringArray(ids)), MOMENTS[m]], Vector2i(90, 60), 4)
		await settle(90)
