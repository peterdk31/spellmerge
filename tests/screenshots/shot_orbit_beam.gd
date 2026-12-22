extends "res://tests/support/screenshot.gd"
## Orbit on a beam (the owner, 2026-12-22: "it should automatically rotate around the caster"): a
## wizard walks left while aiming down as the beam they cast to the right goes round them on its own.
## Three rows of stills, STILLS a row, EVERY frames apart, each round where the wizard is then:
## `orbit_beam_plain_<n>`, `orbit_beam_mirror_<n>` (two, opposite each other) and `orbit_beam_slow_<n>`.

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const ROWS: Dictionary = {
	"plain": [&"fire", &"orbit", &"beam"],
	"mirror": [&"mirror", &"frost", &"orbit", &"beam"],
	"slow": [&"lightning", &"slow", &"orbit", &"beam"],
}
const STILLS: int = 6
const EVERY: int = 24
## Where the wizard starts: the hub's open floor below the stone.
const START := Vector2(880.0, 640.0)

var _input: Node = null


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.set(&"mode", &"hub")
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard")
		return
	for row: String in ROWS:
		await _film(row, wizard)


func _film(row: String, wizard: Actor) -> void:
	var spells: Node = root.get_node("Spells")
	var cards: Array[StringName] = []
	cards.assign(ROWS[row])
	Actor.set_place_of(wizard, START)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(20)
	spells.call("cast_staff", wizard.id, 3, wizard.global_position, Vector2.RIGHT, 100.0)
	if CarrierBeam.of(spells as SpellRuntime).beam_count() == 0:
		fail("%s casts no beam" % row)
		return
	for still in STILLS:
		await snap(wizard.global_position, "orbit_beam_%s_%d" % [row, still], Vector2i(150, 150), 1)
		_input.call("send_virtual_aim", 0, Vector2.DOWN)
		_input.call("send_virtual", 0, &"move_left", 1.0)
		for frame in EVERY:
			await physics_frame
	_input.call("send_virtual", 0, &"move_left", 0.0)
	await settle(240)
