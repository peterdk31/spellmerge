extends "res://tests/support/screenshot.gd"
## The Grave Lantern (content/enemies/grave_lantern/), in a graveyard room with nobody else in it:
##
## - `grave_lantern_sheet`: its body with each frame of its flame, enlarged.
## - `grave_lantern_fight`: two of them behind a hurt Tomb Cudgel and two Bone Husks, as a player sees it.
## - `grave_lantern_mending`: one mend, five moments side by side: its flame whole, its wind-up, the
##   heal on its way, landed with the flame low, and the flame coming back.

const BIOME: StringName = &"graveyard"
const LANTERN: EnemyBase = preload("res://content/enemies/grave_lantern/grave_lantern.tres")
const CUDGEL: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const HUSK: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const POST: AIProfile = preload("res://content/enemies/profiles/post.tres")
const FRAMES: int = 8
const ZOOM: int = 5
## Its body in the square of `PartsPicture`.
const FRAME: Rect2i = Rect2i(64, 32, 64, 96)
const MOMENT: Vector2i = Vector2i(84, 64)

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	_sheet()
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	if not await _start():
		return
	var wizard := _flow.call("get_wizard", 0) as Actor
	wizard.health.protect(1000.0)
	await _fight(wizard)
	await _mending(wizard)


func _sheet() -> void:
	var foe: Node = LANTERN.scene.instantiate()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(foe.get_node(^"Sprite"), parts)
	for part in parts:
		part.take_rest()
	# Its parts at rest, laid over each other, and where the flame's frame goes on them.
	var body: Image = PartsPicture.of(foe.get_node(^"Sprite") as Sprite2D).get_image().get_region(FRAME)
	var glass := foe.get_node(^"Sprite/Crook/Lantern/Flame") as Sprite2D
	var lantern := glass.get_parent() as BodyPart
	var flame: Image = glass.texture.get_image()
	var lick := Vector2i(flame.get_width() / FRAMES, flame.get_height())
	var at := Vector2i((lantern.get_parent() as BodyPart).position * 2.0 + lantern.position + lantern.offset + glass.offset) + Vector2i.ONE * PartsPicture.SIDE / 2 - FRAME.position - lick / 2
	foe.free()
	var size: Vector2i = body.get_size()
	var sheet: Image = Image.create_empty(size.x * (FRAMES + 1), size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("26303a"))
	body.convert(Image.FORMAT_RGBA8)
	flame.convert(Image.FORMAT_RGBA8)
	for i in FRAMES + 1:
		sheet.blend_rect(body, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
		if i > 0:
			sheet.blend_rect(flame, Rect2i(Vector2i(lick.x * (i - 1), 0), lick), Vector2i(size.x * i, 0) + at)
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	save(sheet, "grave_lantern_sheet")


func _start() -> bool:
	for item: Resource in root.get_node("Registry").call("get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != BIOME or not room.hosts(&"fight"):
			continue
		_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
		if not _flow.call("start_run", 0):
			break
		await settle(90)
		return true
	fail("no graveyard room to stand in")
	return false


func _fight(wizard: Actor) -> void:
	var at: Vector2 = wizard.global_position
	var foes: Array[Actor] = [_foe(CUDGEL, at + Vector2(70.0, -50.0)), _foe(HUSK, at + Vector2(-60.0, -70.0)), _foe(HUSK, at + Vector2(10.0, -90.0)),
		_foe(LANTERN, at + Vector2(110.0, -90.0)), _foe(LANTERN, at + Vector2(-90.0, -110.0))]
	foes[0].health.take(foes[0].health.max_health * 0.6)
	foes[1].health.take(foes[1].health.max_health * 0.5)
	await settle(75)
	save(await grab(), "grave_lantern_fight")
	for foe in foes:
		foe.queue_free()
	await settle(60)


func _mending(wizard: Actor) -> void:
	var at: Vector2 = wizard.global_position + Vector2(-20.0, -70.0)
	# The hurt one stands still and casts nothing, so the mend is all there is to see.
	var hurt: Actor = _foe(HUSK, at + Vector2(80.0, 0.0), POST)
	var lantern: Actor = _foe(LANTERN, at)
	var middle: Vector2 = at + Vector2(40.0, -18.0)
	await settle(40)
	var moments: Array[Image] = [crop_round(await grab(), on_screen(middle), MOMENT)]
	hurt.health.take(hurt.health.max_health * 0.8)
	var low: float = hurt.health.health
	if not await wait_for(func() -> bool: return lantern.caster.is_winding(0), 240):
		fail("it did not wind up a mend")
		return
	await settle(24)
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	if not await wait_for(func() -> bool: return not lantern.caster.is_winding(0), 120):
		fail("it did not cast")
		return
	await settle(9)
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	if not await wait_for(func() -> bool: return hurt.health.health > low, 120):
		fail("nobody was mended")
		return
	await settle(6)
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	await settle(80)
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	var strip: Image = Image.create_empty(moments[0].get_width() * moments.size(), moments[0].get_height(), false, moments[0].get_format())
	for i in moments.size():
		strip.blit_rect(moments[i], Rect2i(Vector2i.ZERO, moments[i].get_size()), Vector2i(moments[0].get_width() * i, 0))
	strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(strip, "grave_lantern_mending")


## The enemy `data` at `at`, playing by `profile` (null: its own).
func _foe(data: EnemyBase, at: Vector2, profile: AIProfile = null) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	if profile != null:
		(body.get_node(^"AIController") as AIController).profile = profile
	root.add_child(body)
	body.set_place(at)
	return body
