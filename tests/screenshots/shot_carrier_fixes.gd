extends "res://tests/support/screenshot.gd"
## The new carriers with the cards an audit found wrong on them (the owner, 2026-12-17: "go over the
## new carriers and check that they work as one would expect with different modifier cards"), each as
## a strip of frames from the cast, left to right, round player 1:
## - `fix_whip_heavy`: a Heavy whip cracks at an ember imp far to its right and drags it in to stop in
##   front of the wizard (it used to fling it far past them).
## - `fix_lob_skyfall`: a Skyfall lob falls from its hole above the wizard and bursts on the spot,
##   on an imp beside them (it used to fly its whole throw on down the screen from the hole).
## - `fix_scythe_on_near`: a Scythe with `on near` and a bolt spins among imps round the wizard; its
##   bolts leave outward from the blade (they used to aim at the foe across the wizard).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/ember_imp/ember_imp.tres")
## Frames between two pictures of a strip (60 a second), and how many pictures.
const FRAME_STEP: int = 4
const FRAMES: int = 10
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(110, 80)


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var projectiles: Node = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	var from: Vector2 = wizard.global_position
	var wall: Vector2 = (projectiles.call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(180.0, 0.0)
	_still_the_room(wizard)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _strip(wizard, spells, at, [&"heavy", &"whip"], [Vector2(90.0, 0.0)], Vector2(40.0, -10.0), "fix_whip_heavy", 3)
	await _strip(wizard, spells, at, [&"skyfall", &"lob"], [Vector2(18.0, 6.0)], Vector2(0.0, -30.0), "fix_lob_skyfall", 6)
	await _strip(wizard, spells, at, [&"on_near", &"scythe", &"bolt"], [Vector2(-40.0, 0.0), Vector2(0.0, 44.0), Vector2(46.0, -20.0)], Vector2(0.0, -6.0), "fix_scythe_on_near", 4)


## Casts `cards` once from `at` along +x with an imp at each of `imps` (from the wizard) and saves the
## strip of FRAMES pictures, `step` frames apart, round `at + look` as `shot_name`.
func _strip(wizard: Actor, spells: Node, at: Vector2, cards: Array[StringName], imps: Array[Vector2], look: Vector2, shot_name: String, step: int) -> void:
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	var made: Array[Actor] = []
	for off: Vector2 in imps:
		var imp := DUMMY.scene.instantiate() as Actor
		imp.data = DUMMY
		var mind: Node = imp.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(imp)
		made.append(imp)
	Actor.set_place_of(wizard, at)
	for n in made.size():
		made[n].set_place(at + imps[n])
	# The camera follows the group: let it come round.
	await settle(40)
	Actor.set_place_of(wizard, at)
	for n in made.size():
		made[n].set_place(at + imps[n])
	var strip := Image.create(HALF.x * 2 * FRAMES, HALF.y * 2, false, Image.FORMAT_RGBA8)
	spells.call("cast_staff", wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in step * FRAMES:
		var image: Image = await grab()
		if frame % step != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + look) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (frame / step), 0))
	save(strip, shot_name)
	for imp in made:
		imp.queue_free()
	await settle(30)


## The room's own enemies stood still (their minds gone) and moved off, so a strip shows its own imps.
func _still_the_room(wizard: Actor) -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other == wizard:
			continue
		var mind: Node = other.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		other.set_place(other.place() + Vector2(0.0, 2000.0))
