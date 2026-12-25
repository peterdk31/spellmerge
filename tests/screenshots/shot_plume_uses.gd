extends "res://tests/support/empty_stage.gd"
## The smoke plume's uses past the Rocket's (gameplay/feel/plumes.gd, content/plumes; the owner,
## 2026-12-17: "Lob: fuse and burst", "Exploding barrel + Rocket back-blast", "Pale dust: Hammer,
## crumbles", "Burning ground"), each a strip of frames side by side, left to right, every `step`
## frames from its moment, cropped round where it smokes: a slam, a portal and a barrel on the empty
## stage (no HUD, no enemies); a rocket, a lob, a wall and burning ground in the crypt's first arena
## (they need a floor), the HUD hidden:
## - `plume_lob`: a Lob thrown at a bone husk, its fuse's thin smoke up its arc (`lob_fuse`) and its
##   burst's smoke (`lob_burst`, `burst_smoke`);
## - `plume_rocket_back`: a Rocket fired, its back-blast out behind the wizard (`cast_rocket`,
##   `back_blast`);
## - `plume_barrel`: an exploding barrel lit, its fuse, its burst and its wreck smouldering
##   (`wreck_smoke`);
## - `plume_hammer`: a Hammer's crater raising pale dust (`hammer`, `pale_dust`);
## - `plume_wall`: a Wall's last moments, crumbling into pale dust as its life runs out
##   (`wall_crumble`, the card's `expire_cue`);
## - `plume_portal`: a portal closing in a puff of pale dust (`portal_close`);
## - `plume_burning_ground`: a slick of oil on fire, the smoke over it (`ground_smoke`, a few cells a
##   room).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")
const BARREL := preload("res://content/props/exploding_barrel/exploding_barrel.tres")
const FRAMES: int = 10
const DUMMY_AHEAD: float = 140.0
## A crop's half size, in the picture's pixels (two a world unit).
const HALF: Vector2i = Vector2i(120, 90)
const WIDE: Vector2i = Vector2i(200, 110)
## The Wall card's life (s), and how long before its end its strip starts (frames).
const WALL_LIFE: float = 5.0
const WALL_LEAD: int = 20
## The oil slick lit (as the oil fire benchmark's, smaller), and its frames to catch.
const SLICK_SIZE := Vector2(200.0, 120.0)
const TOUCH_EVERY: float = 20.0
const SPREAD_FRAMES: int = 90

## Where the wizard stands on the empty stage (its screen is 640×360 at 1×).
const STAGE_AT := Vector2(220.0, 190.0)

var _wizard: Actor = null
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	if not await open_stage():
		return
	if not need(["Spells", "Feel", "Flow", "PlayerInput", "Projectiles"]):
		return
	root.get_node("Feel").set("drive_engine", false)
	_wizard = wizard
	_wizard.visible = true
	Downed.of(_wizard).protect(600.0)
	_at = STAGE_AT
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	await _cast_at_dummy([&"hammer"] as Array[StringName], _at + Vector2(32.0, 24.0), HALF, 6, "plume_hammer")
	await settle(120)
	await _portal()
	await settle(120)
	await _barrel()
	await close_stage()
	# The flying ones need a floor (a lob lands, a rocket flies): the crypt's first arena.
	if not await _arena():
		return
	await _cast_at_dummy([&"rocket"] as Array[StringName], _at + Vector2(-20.0, 0.0), HALF, 4, "plume_rocket_back")
	await settle(60)
	await _cast_at_dummy([&"lob"] as Array[StringName], _at + Vector2(70.0, -20.0), WIDE, 9, "plume_lob")
	await settle(60)
	await _wall()
	await settle(60)
	await _burning_ground()


## A run in the crypt's first arena, the HUD out of the picture, the wizard at the picture's middle
## height left of the far wall (`_at`). False (failed) when it could not.
func _arena() -> bool:
	var flow: Node = root.get_node("Flow")
	if not flow.call("start_run", 0):
		fail("the run did not start")
		return false
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return false
	Downed.of(_wizard).protect(600.0)
	var hud: Node = root.get_node_or_null("Hud")
	if hud != null:
		hud.set("visible", false)
	var from: Vector2 = _wizard.global_position
	var wall: Vector2 = (root.get_node("Projectiles").call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	_at = Vector2(wall.x - DUMMY_AHEAD - 60.0, (root.get_canvas_transform().affine_inverse() * (root.get_visible_rect().size * 0.5)).y)
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	return true


## Casts a staff of `cards` from `_at` at a fresh dummy ahead; the strip round `middle`.
func _cast_at_dummy(cards: Array[StringName], middle: Vector2, half: Vector2i, step: int, shot_name: String) -> void:
	var spells: Node = root.get_node("Spells")
	var dummy: Actor = _dummy(_at + Vector2(DUMMY_AHEAD, 0.0))
	Actor.set_place_of(_wizard, _at)
	spells.call("install_staff", _wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(40)
	Actor.set_place_of(_wizard, _at)
	spells.call("cast_staff", _wizard.id, 3, _at, Vector2.RIGHT, 100.0)
	await _record(middle, half, step, shot_name)
	if is_instance_valid(dummy):
		dummy.queue_free()


## A Wall's last moments: cast, its life run nearly out, then the strip as it crumbles.
func _wall() -> void:
	var spells: Node = root.get_node("Spells")
	Actor.set_place_of(_wizard, _at)
	spells.call("install_staff", _wizard.id, 3, spells.call("compile_staff", [&"wall"] as Array[StringName], STAFF))
	await settle(40)
	Actor.set_place_of(_wizard, _at)
	spells.call("cast_staff", _wizard.id, 3, _at, Vector2.RIGHT, 100.0)
	await settle(int(WALL_LIFE * 60.0) - WALL_LEAD)
	await _record(_at + Vector2(28.0, -8.0), HALF, 6, "plume_wall")


## A portal closing: its cue played ahead of the wizard.
func _portal() -> void:
	var where: Vector2 = _at + Vector2(80.0, 0.0)
	EventBus.of(root).emit_signal(&"cue_shown", 0, &"portal_close", where, Vector2.RIGHT, 14.0, Color.WHITE, 0)
	await _record(where + Vector2(0.0, 14.0), HALF, 5, "plume_portal")


## An exploding barrel lit: its fuse, its burst, its wreck smouldering.
func _barrel() -> void:
	var barrel: Actor = PropBody.make(BARREL)
	if barrel == null:
		fail("the exploding barrel was not made")
		return
	Actor.set_place_of(_wizard, _at - Vector2(40.0, 0.0))
	stand(barrel, _at + Vector2(90.0, 0.0))
	await settle(20)
	if barrel.state_triggers == null:
		fail("the exploding barrel has no states")
		return
	barrel.state_triggers.enter(&"fusing")
	await _record(_at + Vector2(90.0, -20.0), HALF, 22, "plume_barrel")


## A slick of oil lit ahead of the wizard, once its fire has spread.
func _burning_ground() -> void:
	var events: EventBus = EventBus.of(root)
	var middle: Vector2 = _at + Vector2(40.0, 0.0)
	Actor.set_place_of(_wizard, _at - Vector2(140.0, 0.0))
	var y: float = -SLICK_SIZE.y * 0.5
	while y <= SLICK_SIZE.y * 0.5:
		var x: float = -SLICK_SIZE.x * 0.5
		while x <= SLICK_SIZE.x * 0.5:
			events.emit_signal("floor_touched", -1, &"oil", middle + Vector2(x, y), TOUCH_EVERY * 0.8, 0)
			x += TOUCH_EVERY
		y += TOUCH_EVERY
	await settle(30)
	for at: Vector2 in [Vector2.ZERO, Vector2(-70, -40), Vector2(70, 40)]:
		events.emit_signal("floor_touched", -1, &"fire", middle + at, 0.0, 0)
	await settle(SPREAD_FRAMES)
	await _record(middle + Vector2(0.0, -20.0), Vector2i(220, 150), 20, "plume_burning_ground", 4)


## A bone husk standing still at `at` (its mind taken out).
func _dummy(at: Vector2) -> Actor:
	var dummy := DUMMY.scene.instantiate() as Actor
	dummy.data = DUMMY
	var mind: Node = dummy.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	if world != null and is_instance_valid(world) and world.is_inside_tree():
		stand(dummy, at)
	else:
		root.add_child(dummy)
		dummy.set_place(at)
	return dummy


## `frames` frames every `step` frames from now, each cropped round `middle` (`half` each way),
## side by side, saved as `shot_name`.
func _record(middle: Vector2, half: Vector2i, step: int, shot_name: String, frames: int = FRAMES) -> void:
	var strip := Image.create(half.x * 2 * frames, half.y * 2, false, Image.FORMAT_RGBA8)
	for frame in step * frames:
		var image: Image = await grab()
		if frame % step == 0:
			_frame_into(strip, image, middle, half, frame / step)
	save(strip, shot_name)


## The crop of `image` round `middle`, as frame `n` of `strip`.
func _frame_into(strip: Image, image: Image, middle: Vector2, half: Vector2i, n: int) -> void:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var centre := Vector2i(on_screen(middle) * scale_to_image)
	var corner: Vector2i = (centre - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	strip.blit_rect(image, Rect2i(corner, half * 2), Vector2i(half.x * 2 * n, 0))
