extends "res://tests/support/screenshot.gd"
## Chain flies the thing that hit on to the next foe itself (the owner, 2026-12-18: "Chain should
## always chain the current projectile"). In the hub, player 1's four staffs are `chain, chakram`,
## `chain, bolt`, `chain, lob` and `chain, swing`; three bone husks stand ahead of the wizard, the
## second and third each within a jump of the one before. Each staff is cast once to the right and
## a crop round the wizard and the husks taken every few frames (`FRAME_STEPS`) into a strip of its own, left to right then
## the next row: the chakram's ring cuts the first husk, flies on to the second and third and comes
## back to the hand (`chain_chakram`); the bolt turns from husk to husk (`chain_bolt`); the lob bursts
## on the first and is thrown on (`chain_lob`); the swing hits what it sweeps and nothing goes on
## (`chain_swing`). Then the wizard's corner panel, 3x (`chain_swing_wasted`): on the fourth staff the
## Chain card is struck through, wasted on a swing.

const DevHub := preload("res://tests/support/dev_hub.gd")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")

const CARDS: Array = [
	[&"chain", &"chakram"],
	[&"chain", &"bolt"],
	[&"chain", &"lob"],
	[&"chain", &"katana"],
]
const NAMES: Array[String] = ["chain_chakram", "chain_bolt", "chain_lob", "chain_swing"]
## Where the husks stand from the wizard for each staff (pixels): the first in its reach, the next two
## each a jump on from the one before.
const HUSKS: Array = [
	[Vector2(44.0, 0.0), Vector2(70.0, 60.0), Vector2(20.0, 100.0)],
	[Vector2(90.0, 0.0), Vector2(110.0, 70.0), Vector2(60.0, 130.0)],
	[Vector2(112.0, 0.0), Vector2(112.0, 80.0), Vector2(180.0, 120.0)],
	[Vector2(26.0, 0.0), Vector2(40.0, 60.0), Vector2(0.0, 100.0)],
]
## The frames between two of a strip's (60 a second), for each staff: a lob is slow, a bolt quick.
const FRAME_STEPS: Array[int] = [3, 2, 7, 3]
const FRAMES: int = 24
const ROW: int = 8
## World units round the wizard and the husks that each crop takes in; a body is drawn above its place.
const MARGIN: Vector2 = Vector2(24.0, 24.0)
const LIFT: float = 10.0
## The wizard's corner panel's centre on the 640x360 screen, and half the crop round it.
const CORNER: Vector2 = Vector2(64, 52)
const CORNER_HALF := Vector2i(64, 52)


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
	for staff in CARDS.size():
		var husks: Array[Actor] = []
		for place: Vector2 in HUSKS[staff]:
			var husk := DUMMY.scene.instantiate() as Actor
			husk.data = DUMMY
			var mind: Node = husk.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
			root.add_child(husk)
			husk.set_place(at + place)
			husks.append(husk)
		Actor.set_place_of(wizard, at)
		await settle(20)
		# The crop: the wizard and its husks, with a margin.
		var box := Rect2(Vector2.ZERO, Vector2.ZERO)
		for place: Vector2 in HUSKS[staff]:
			box = box.expand(place)
		box = box.grow_individual(MARGIN.x, MARGIN.y + LIFT, MARGIN.x, MARGIN.y)
		var step: int = FRAME_STEPS[staff]
		var strip: Image = null
		var half := Vector2i.ZERO
		spells.call("cast_staff", wizard.id, staff, at, Vector2.RIGHT, 100.0)
		for frame in step * FRAMES:
			var image: Image = await grab()
			if frame % step != 0:
				continue
			image.convert(Image.FORMAT_RGBA8)
			var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
			if strip == null:
				half = Vector2i(on_screen(at + box.end) * scale_to_image - on_screen(at + box.position) * scale_to_image) / 2
				strip = Image.create(half.x * 2 * ROW, half.y * 2 * (FRAMES / ROW), false, Image.FORMAT_RGBA8)
			var middle := Vector2i(on_screen(at + box.get_center()) * scale_to_image)
			var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
			var n: int = frame / step
			strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(half.x * 2 * (n % ROW), half.y * 2 * (n / ROW)))
		save(strip, NAMES[staff])
		for husk in husks:
			if is_instance_valid(husk):
				husk.queue_free()
		await settle(30)
	var panel: Image = await grab()
	save_crop(panel, CORNER, "chain_swing_wasted", CORNER_HALF, 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout
