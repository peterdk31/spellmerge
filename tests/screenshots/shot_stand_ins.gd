extends "res://tests/support/screenshot.gd"
## The stand-ins of swings and slams no staff holds (gameplay/feel/stand_ins.gd; the owner,
## 2026-11-30): a real wizard in a run casts `penta · slam` and `penta · swing`, and each copy on the
## ring is played by a copy of the wizard's staff, fallen apart in its colour as a decoy is, and
## a decoy's thrust (`timer · decoy · javelin`) by a stand-in for the decoy. Shot as
## they come and wind up, as they strike and as they go: `stand_ins_<cards>_<moment>`, a 3x crop
## round the wizard.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## Each: the cards, then the frames after the one before each moment is shot at (the wizard's own
## wind-up first, then the stand-ins': come, wind, strike, go).
const CASTS: Array = [
	[[&"penta", &"slam"], [18, 9, 5, 8]],
	[[&"penta", &"swing"], [10, 4, 4, 6]],
	# A thrust a decoy holds, played by a stand-in for the decoy.
	[[&"timer", &"decoy", &"javelin"], [30, 8, 6, 8]],
]
const MOMENTS: Array[String] = ["come", "wind", "strike", "go"]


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
		spells.install_staff(wizard.id, 3, spells.compile_staff(ids, STAFF))
		spells.cast_staff(wizard.id, 3, wizard.global_position, wizard.aim, 100.0)
		for m in MOMENTS.size():
			await settle(int(row[1][m]))
			await snap(wizard.global_position + Vector2(0.0, -12.0), "stand_ins_%s_%s" % ["_".join(PackedStringArray(ids)), MOMENTS[m]], Vector2i(110, 100), 3)
		await settle(90)
