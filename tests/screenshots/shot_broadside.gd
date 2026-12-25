extends "res://tests/support/screenshot.gd"
## The Broadside card: the shots +2 and +3 add fly side by side instead of in a fan. In an arena, the
## wizard casts a bolt, a beam, a lob and a wisp swarm, each once to the right, and then the same cast
## without the card; a crop of each a few times as it flies, one below another, the card's cast in the
## first column and the plain fan in the second: `broadside_bolt`, `broadside_beam`, `broadside_lob`,
## `broadside_wisps`.

const STAFF: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")
const STAFF_SLOT: int = 3
const CASTS: Array = [
	[&"broadside", &"plus_two", &"plus_three", &"bolt"],
	[&"broadside", &"plus_two", &"beam"],
	[&"broadside", &"plus_two", &"fire", &"lob"],
	[&"broadside", &"plus_two", &"wisps"],
]
const NAMES: Array[String] = ["bolt", "beam", "lob", "wisps"]
## The frames after its cast each picture is taken, by cast.
const AT: Array = [[2, 6, 16, 34], [2, 6, 12, 24], [12, 24, 40, 56], [6, 24, 50, 90]]
## How far left of the room's right wall the wizard stands (and up a little), and the crop round it, in world units.
const FROM_WALL: float = 260.0
const BOX := Rect2(-30.0, -90.0, 250.0, 180.0)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("there is no wizard for player 1")
		return
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var from: Vector2 = Actor.place_of(wizard)
	var wall: Vector2 = (root.get_node("Projectiles").call("grid") as RoomGrid).clip_to_walls(from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(FROM_WALL, 60.0)
	for n in CASTS.size():
		var strip: Image = null
		var cards: Array = CASTS[n]
		for column in 2:
			strip = await _cast(wizard, at, cards.slice(column), AT[n], column, strip)
		save(strip, "broadside_%s" % NAMES[n])


## `cards` cast once from `at`, a picture at each of `frames` laid below one another in `column` of
## `strip` (null: a new one), which is returned.
func _cast(wizard: Actor, at: Vector2, cards: Array, frames: Array, column: int, strip: Image) -> Image:
	var spells: Node = root.get_node("Spells")
	var row: Array[StringName] = []
	row.assign(cards)
	spells.call("install_staff", wizard.id, STAFF_SLOT, spells.call("compile_staff", row, STAFF))
	for enemy: Node in (root.get_node("Flow").get("_enemies") as Array).duplicate():
		(enemy as Actor).set_place(at + Vector2(-400.0, 0.0))
	Actor.set_place_of(wizard, at)
	# The last cast is over and the camera has come round.
	await settle(100)
	Actor.set_place_of(wizard, at)
	spells.call("cast_staff", wizard.id, STAFF_SLOT, at + Vector2(14.0, 0.0), Vector2.RIGHT, 100.0)
	var waited: int = 0
	for n in frames.size():
		await settle(int(frames[n]) - waited)
		waited = int(frames[n])
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var picture: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var corner := Vector2i(on_screen(at + BOX.position) * picture)
		var size := Vector2i(BOX.size * 2.0)
		if strip == null:
			strip = Image.create(size.x * 2, size.y * frames.size(), false, Image.FORMAT_RGBA8)
		strip.blit_rect(image, Rect2i(corner.clamp(Vector2i.ZERO, image.get_size() - size), size), Vector2i(size.x * column, size.y * n))
	return strip
