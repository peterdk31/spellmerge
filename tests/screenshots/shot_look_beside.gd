extends "res://tests/screenshots/shot_flyers.gd"
## How the Last Mourner, the Rake, the Shears and a garden and a beach room look in play (`SHOTS_BOSS=mourner`, `rakes`, `shearses`, `garden`, `beach`): the first is the bar for the others.

func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var what: String = OS.get_environment("SHOTS_BOSS")
	var set_of: Dictionary = {
		"mourner": ["res://content/rooms/graveyard/grave_open/grave_open.tres", "res://content/bosses/last_mourner/last_mourner.tres"],
		"rakes": ["res://content/rooms/gardens/rake_lawn/rake_lawn.tres", "res://content/bosses/rake/rake.tres"],
		"shearses": ["res://content/rooms/gardens/gardens_fountain/gardens_fountain.tres", "res://content/bosses/shears/shears.tres"],
		"beach": ["res://content/rooms/shore/shore_trial/shore_trial.tres", ""],
		"garden": ["res://content/rooms/gardens/gardens_knot/gardens_knot.tres", ""],
	}
	if not await _start(ResourceLoader.load(set_of[what][0])):
		return
	if set_of[what][1] != "":
		var body: Actor = _foe(ResourceLoader.load(set_of[what][1]), _wizard.global_position + Vector2(70, -10))
		body.mover.speed = 0.0
		await settle(260)
	await shot("look_beside_" + what)
	if what == "beach":
		_wizard.set_place(_wizard.global_position + Vector2(-330.0, 60.0))
		await settle(150)
		await shot("look_beside_beach_2")
