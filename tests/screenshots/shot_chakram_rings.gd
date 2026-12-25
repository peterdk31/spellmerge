extends "res://tests/support/screenshot.gd"
## Several chakram rings in the air at once, each drawn until it is caught (the owner, 2026-12-18:
## "the caster can still cast multiple chakrams if the cool downs allow it"). In the hub, player 1's
## first staff (the dev staff, no cooldown) is `chain, chain, chain, chakram`; six bone husks stand
## round the wizard, each a jump from the next, so each ring chains on a while. The staff is cast
## again each time it is ready, three times, and a crop round the wizard and the husks taken every
## FRAME_STEP frames into a strip (`chakram_rings`), left to right then the next row: a newer throw
## takes the staff while the ring before still flies, which is drawn on its own until it comes back
## to the hand and is caught.

const DevHub := preload("res://tests/support/dev_hub.gd")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")

const CARDS: Array = [[&"chain", &"chain", &"chain", &"chakram"]]
## Where the husks stand from the wizard (pixels): a ring round it, each a jump from the next.
const HUSKS: Array[Vector2] = [Vector2(44.0, 0.0), Vector2(44.0, 80.0), Vector2(124.0, 80.0), Vector2(124.0, 0.0), Vector2(124.0, -80.0), Vector2(44.0, -80.0)]
## Throws, the frames between two of the strip's (60 a second) and how many it has.
const THROWS: int = 3
const FRAME_STEP: int = 5
const FRAMES: int = 24
const ROW: int = 8
## World units round the wizard and the husks that the crop takes in; a body is drawn above its place.
const MARGIN: Vector2 = Vector2(24.0, 24.0)
const LIFT: float = 10.0


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Spells", "Feel"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	if not DevHub.start(flow, root.get_node("Registry"), CARDS):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub has no wizard")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Downed.of(wizard).protect(600.0)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(40)
	var at: Vector2 = Actor.place_of(wizard)
	for place: Vector2 in HUSKS:
		var husk := DUMMY.scene.instantiate() as Actor
		husk.data = DUMMY
		var mind: Node = husk.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(husk)
		husk.set_place(at + place)
	Actor.set_place_of(wizard, at)
	await settle(20)
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	for place: Vector2 in HUSKS:
		box = box.expand(place)
	box = box.grow_individual(MARGIN.x, MARGIN.y + LIFT, MARGIN.x, MARGIN.y)
	var strip: Image = null
	var half := Vector2i.ZERO
	var thrown: int = 0
	for frame in FRAME_STEP * FRAMES:
		if thrown < THROWS and float(spells.call("cooldown_left", wizard.id, 0)) <= 0.0:
			spells.call("cast_staff", wizard.id, 0, at, Vector2.RIGHT, 100.0)
			thrown += 1
		var image: Image = await grab()
		if frame % FRAME_STEP != 0:
			continue
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		if strip == null:
			half = Vector2i(on_screen(at + box.end) * scale_to_image - on_screen(at + box.position) * scale_to_image) / 2
			strip = Image.create(half.x * 2 * ROW, half.y * 2 * (FRAMES / ROW), false, Image.FORMAT_RGBA8)
		var middle := Vector2i(on_screen(at + box.get_center()) * scale_to_image)
		var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
		var n: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(half.x * 2 * (n % ROW), half.y * 2 * (n / ROW)))
	save(strip, "chakram_rings")
	flow.call("stop_run")
	await create_timer(0.3).timeout
