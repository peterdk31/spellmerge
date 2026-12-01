extends "res://tests/support/screenshot.gd"
## The Tomb Cudgel (content/enemies/tomb_cudgel/): a fat stray whose one staff is a slow, far Leap
## with a Nova of Point Blank bolts where it lands.
##
## - `tomb_cudgel_scale_6x`: it stands between a Cinder Rod and a Bone Husk, a Bone Scepter beyond,
##   for its width against the other strays (all four held still: the `post` profile). `_1x` is the
##   same moment as a player sees it.
## - `tomb_cudgel_leap`: one leap at player 1's wizard in the hub, six moments side by side: its
##   wind-up (the ring on the floor where it will land), leaving the floor, at the top of its jump,
##   coming down, the landing (its strike and the nova's bolts) and a few frames after. The wizard
##   is stepped out of the ring once the Cudgel is in the air, as a player would, so the bolts show
##   flying rather than as hits.

const CUDGEL := preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const ROD := preload("res://content/enemies/ember_imp/ember_imp.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const SCEPTER := preload("res://content/enemies/bone_scepter/bone_scepter.tres")
const POST := preload("res://content/enemies/profiles/post.tres")
const LEAP: CarrierCard = preload("res://content/spells/carriers/leap/leap.tres")
const REACH: ModifierBase = preload("res://content/spells/modifiers/reach/reach.tres")
const SLOW: ModifierBase = preload("res://content/spells/modifiers/slow/slow.tres")
## How far apart the strays of the scale shot stand, and how far from the wizard.
const APART: float = 30.0
const ASIDE: Vector2 = Vector2(40.0, -70.0)
## How far the wizard steps out of the landing ring, and the half size of a moment of the strip
## (layout pixels).
const STEP_OUT: Vector2 = Vector2(0.0, 64.0)
const MOMENT: Vector2i = Vector2i(120, 80)
## Ticks after it leaves the floor, and before it lands, that it is shown rising and falling: it is
## above the picture for the rest of its jump.
const RISING: int = 3


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Tick"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Events").emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	await settle(10)
	await _scale(wizard)
	await _leap(wizard)


## The four strays in a row, standing.
func _scale(wizard: Actor) -> void:
	var row: Array[EnemyBase] = [ROD, CUDGEL, HUSK, SCEPTER]
	var bodies: Array[Actor] = []
	var first: Vector2 = wizard.global_position + ASIDE
	for i in row.size():
		bodies.append(_stray(row[i], first + Vector2(APART * i, 0.0), POST))
	await settle(12)
	var middle: Vector2 = first + Vector2(APART * (row.size() - 1) * 0.5, -14.0)
	var image: Image = await grab()
	save_crop(image, on_screen(middle), "tomb_cudgel_scale_6x", Vector2i(64, 26), 6)
	save_crop(image, on_screen(middle), "tomb_cudgel_scale_1x", Vector2i(160, 90), 1)
	for body in bodies:
		body.queue_free()
	await settle(4)


## One leap at the wizard, six moments in a strip.
func _leap(wizard: Actor) -> void:
	var jump: float = LEAP.ray_length * REACH.reach_mult
	var stood: Vector2 = wizard.global_position
	var body: Actor = _stray(CUDGEL, stood - Vector2(jump, 0.0), CUDGEL.profile)
	var mind: AIController = body.get_node(^"AIController") as AIController
	var middle: Vector2 = stood - Vector2(jump * 0.5, 30.0)
	var moments: Array[Image] = []
	if not await wait_for(func() -> bool: return mind.is_telegraphing(), 240):
		fail("the Tomb Cudgel did not wind up")
		return
	await settle(40)
	if not mind.is_telegraphing():
		fail("its wind-up was over before the shot")
		return
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	if not await wait_for(func() -> bool: return body.is_airborne(), 240):
		fail("it did not leave the floor")
		return
	Actor.set_place_of(wizard, stood + STEP_OUT)
	# Its time in the air in ticks (Slow: the same way at a slower speed), counted on the game's clock.
	var tick: Node = root.get_node("Tick")
	var left_at: int = int(tick.get("count"))
	var air: int = int(jump / (LEAP.speed * SLOW.speed_mult) / _SHOT_TICK.DT)
	for at: int in [RISING, air >> 1, air - RISING]:
		if not await wait_for(func() -> bool: return int(tick.get("count")) >= left_at + at, 400):
			fail("the game stopped while it was in the air")
			return
		if not body.is_airborne():
			fail("it landed before tick %d of its jump was shot" % at)
			return
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	if not await wait_for(func() -> bool: return not body.is_airborne(), 120):
		fail("it did not land")
		return
	var landed: Image = await grab()
	moments.append(crop_round(landed, on_screen(middle), MOMENT))
	save_crop(landed, on_screen(body.global_position + Vector2(0.0, -10.0)), "tomb_cudgel_nova_6x", Vector2i(48, 40), 6)
	await settle(5)
	moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	var strip: Image = Image.create_empty(moments[0].get_width() * moments.size(), moments[0].get_height(), false, moments[0].get_format())
	for i in moments.size():
		strip.blit_rect(moments[i], Rect2i(Vector2i.ZERO, moments[i].get_size()), Vector2i(moments[0].get_width() * i, 0))
	save(strip, "tomb_cudgel_leap")


## The enemy `data` at `at` in the hub, playing by `profile`.
func _stray(data: EnemyBase, at: Vector2, profile: AIProfile) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	(body.get_node(^"AIController") as AIController).profile = profile
	root.add_child(body)
	body.set_place(at)
	return body
