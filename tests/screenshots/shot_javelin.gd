extends "res://tests/support/screenshot.gd"
## A javelin's stab as frames (the owner, 2026-12-31: "Today's. But more like a stab, that stabs
## everything from the player to the top point"): player 1 faces three bone husks in a row, the first
## touching them, the last at the spear's point, and one beside the row that is not on it. The crop
## round them is taken from the draw back on, one frame after another, top to bottom, two columns:
## the spear drawn back, the lunge through the row, each husk flashing as the point passes it, near
## to far, the beat held, and the last one driven back. `javelin_lunge` is that strip;
## `javelin_spear_6x` the spear whole, drawn out to the end of its reach from a wizard who stays where they
## are (the owner, 2026-12-31: "Yes, full length"); `javelin_spear_long` one with Reach and Bigger, as
## long as its longer lane.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
## The frames the strip shows from FIRST_FRAME after the cast (60 a second; a 0.22 s wind-up, then
## the lunge), and how many a column holds.
const FIRST_FRAME: int = 8
const FRAMES: int = 24
const ROWS: int = 12
## The frame after the cast the spear is whole and out, for the close shot.
const LUNGE_FRAME: int = 17
## How far short of that wall the wizard stands for the longer spear.
const LONG_BACK: float = 230.0
## How many times further apart the row stands for it.
const LONG_SPREAD: float = 1.8
## Where the wizard stands short of the wall to their right, and the husks from the wizard's hand,
## in pixels: touching, halfway, at the point, and one beside the row.
const WIZARD_BACK: float = 130.0
const HUSKS: Array[Vector2] = [Vector2(15.0, 0.0), Vector2(40.0, 0.0), Vector2(68.0, 0.0), Vector2(34.0, -30.0)]
## The crop round the wizard, half its size each way in the picture's pixels (two a world unit), and
## where it is from the wizard.
const HALF: Vector2i = Vector2i(150, 60)
const OFFSET: Vector2 = Vector2(50.0, -6.0)

var _husks: Array[Actor] = []


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Events"]):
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
	var at: Vector2 = wall - Vector2(WIZARD_BACK, 0.0)
	Actor.set_place_of(wizard, at)
	for i in HUSKS.size():
		var husk := DUMMY.scene.instantiate() as Actor
		husk.data = DUMMY
		var mind: Node = husk.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(husk)
		_husks.append(husk)
	_stand(wizard, at)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var cards: Array[StringName] = [&"javelin"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	var hits: Array = []
	(root.get_node("Events").get("bus") as Object).connect(&"damage_dealt", func(_caster: int, target: Node, _amount: float, _where: Vector2) -> void: hits.append(target))
	var strip := Image.create(HALF.x * 2 * ceili(float(FRAMES) / ROWS), HALF.y * 2 * ROWS, false, Image.FORMAT_RGBA8)
	_stand(wizard, at)
	spells.call("cast_staff", wizard.id, 3, wizard.aim_pivot(), Vector2.RIGHT, 100.0)
	for n in FIRST_FRAME:
		await physics_frame
	for frame in FRAMES:
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (frame / ROWS), HALF.y * 2 * (frame % ROWS)))
	save(strip, "javelin_lunge")
	for i in 3:
		if not hits.has(_husks[i]):
			fail("husk %d of the row was not struck" % i)
			return
	if hits.has(_husks[3]):
		fail("the husk beside the row was struck")
		return
	# Again, the spear whole as it lunges.
	await settle(60)
	_stand(wizard, at)
	spells.call("cast_staff", wizard.id, 3, wizard.aim_pivot(), Vector2.RIGHT, 100.0)
	for frame in LUNGE_FRAME:
		await physics_frame
	await snap(at + Vector2(36.0, -10.0), "javelin_spear_6x", Vector2i(60, 24), 6)
	# And one its cards made longer and bigger, the row spread along it.
	await settle(60)
	var long_at: Vector2 = wall - Vector2(LONG_BACK, 0.0)
	var long_cards: Array[StringName] = [&"reach", &"bigger", &"javelin"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", long_cards, STAFF))
	_stand(wizard, long_at, LONG_SPREAD)
	await settle(40)
	_stand(wizard, long_at, LONG_SPREAD)
	spells.call("cast_staff", wizard.id, 3, wizard.aim_pivot(), Vector2.RIGHT, 100.0)
	for frame in LUNGE_FRAME:
		await physics_frame
	await snap(long_at + Vector2(72.0, -10.0), "javelin_spear_long", Vector2i(110, 30), 4)


## The wizard at `at` and each husk at its place, `spread` times as far, from the wizard's hand (its hit
## shape's middle there).
func _stand(wizard: Actor, at: Vector2, spread: float = 1.0) -> void:
	Actor.set_place_of(wizard, at)
	for i in HUSKS.size():
		_husks[i].set_place(wizard.aim_pivot() + HUSKS[i] * spread - _husks[i].body_offset)
