extends "res://tests/support/screenshot.gd"
## The Tomb Cudgel (content/enemies/tomb_cudgel/): a fat stray that does not walk. It hops about
## with a small staff (two plain Leaps, then a rest) and fights with a big one: a slow, far, homing
## Leap with a Nova of Slow bolts where it lands.
##
## - `tomb_cudgel_scale_6x`: it stands between a Cinder Rod and a Bone Husk, a Bone Scepter beyond,
##   for its width against the other strays (all four held still: the `post` profile). `_1x` is the
##   same moment as a player sees it.
## - `tomb_cudgel_hop`: its two small hops in a row toward player 1's wizard in the hub, from
##   beyond its big leap's reach, six moments side by side: for each hop its wind-up (the ring on
##   the floor where it will land), the top of the hop and the landing.
## - `tomb_cudgel_leap`: one big leap at the wizard, who stands nearer than the leap is long, eleven
##   moments: its wind-up early and late (the ring round its feet, closing: Homing picks its landing
##   only as it leaves, so none is marked; the owner, 2026-12-02), four frames of the change-over as
##   it leaves the floor (the ring running to where it will land, on the wizard), the top of its
##   jump, coming down, the landing (its strike and the nova's bolts), and the bolts crawling out
##   half a second and a second and a half after. (`tomb_cudgel_hop` is the plain leap's ring, which
##   marks its landing from the wind-up on, as ever.)
## - `tomb_cudgel_hop_ring_end`, `tomb_cudgel_leap_ring_end`: the end of the landing ring (the owner,
##   2026-12-02, "Smooth": it never goes in one frame), frames in a row round the landing of its
##   first hop (a plain leap's ring) and of its big leap: the last `END_BEFORE` frames in the air,
##   the ring whole, the frame it lands in, and the `END_AFTER` frames after, the ring closing onto
##   its middle by whole pixels, then gone.
## - `tomb_cudgel_nova_6x`: the nova half a second after the landing, enlarged.

const CUDGEL := preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const ROD := preload("res://content/enemies/ember_imp/ember_imp.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const SCEPTER := preload("res://content/enemies/bone_scepter/bone_scepter.tres")
const POST := preload("res://content/enemies/profiles/post.tres")
## How far apart the strays of the scale shot stand, and how far from the wizard.
const APART: float = 30.0
const ASIDE: Vector2 = Vector2(40.0, -70.0)
## Its staffs: the big leap, and the small one it hops with.
const BIG: int = 0
const HOP: int = 1
## How far from the wizard it starts its hop (beyond its big leap's reach) and its big leap (in its
## homing reach, nearer than the leap is long).
const HOP_FROM: float = 300.0
const LEAP_FROM: float = 110.0
## How far east of where it lands in the hub the wizard is set (the island's ground reaches about
## 256 px west of the landing on its row).
const EAST_STEP: Vector2 = Vector2(96.0, 0.0)
## The half size of a moment of a strip (layout pixels).
const MOMENT: Vector2i = Vector2i(120, 80)
## The frames of its wind-up it is shown at, early and late.
const WIND_FRAMES: Array[int] = [8, 32]
## The frames in a row shown as it leaves the floor: its ring's change-over.
const CHANGE_MOMENTS: int = 4
## The shares of its big jump it is shown at in the air after that: at the top, coming down. It is
## above the picture for nearly all of it.
const SHARES: Array[float] = [0.5, 0.98]
## The frames in a row shown of a ring's end: before the frame its caster lands in, and after it.
const END_BEFORE: int = 2
const END_AFTER: int = 10
## The half size of a frame of a ring's end (layout pixels), round the landing.
const END_MOMENT: Vector2i = Vector2i(56, 44)
## The frames after its landing the nova is shown at.
const NOVA_FRAMES: Array[int] = [30, 60]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	# The hub is a small island (hub awakening HA4): the wizard steps east, so the hop's start,
	# HOP_FROM to its west, stands on its ground and not over the void.
	Actor.set_place_of(wizard, wizard.global_position + EAST_STEP)
	await settle(10)
	await _scale(wizard)
	await _hop(wizard)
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


## Its two hops in a row toward the wizard, six moments in a strip.
func _hop(wizard: Actor) -> void:
	var stood: Vector2 = wizard.global_position
	var body: Actor = _stray(CUDGEL, stood - Vector2(HOP_FROM, 0.0), CUDGEL.profile)
	var sense: CastSense = body.caster.next_cast_sense(HOP) if body.caster != null else null
	if sense == null or not sense.moves_caster:
		fail("its small staff's cast does not move it")
		return
	var middle: Vector2 = stood - Vector2(HOP_FROM - sense.move_reach, 30.0)
	var moments: Array[Image] = []
	for hop in 2:
		if not await wait_for(func() -> bool: return body.caster.is_winding(HOP), 90 if hop > 0 else 240):
			fail("the Tomb Cudgel did not wind up hop %d%s" % [hop + 1, " right after the first" if hop > 0 else ""])
			return
		await settle(20)
		if not body.caster.is_winding(HOP):
			fail("its hop's wind-up was over before the shot")
			return
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
		if not await wait_for(func() -> bool: return body.is_airborne(), 240):
			fail("it did not leave the floor")
			return
		if not await wait_for(func() -> bool: return not body.is_airborne() or body.mover.air_share() >= 0.5, 200):
			fail("the game stopped while it hopped")
			return
		if not body.is_airborne():
			fail("it landed before the top of its hop was shot")
			return
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
		var landed: Image = await _landing(body, "tomb_cudgel_hop_ring_end" if hop == 0 else "")
		if landed == null:
			fail("it did not land its hop")
			return
		moments.append(crop_round(landed, on_screen(middle), MOMENT))
	save(_strip(moments), "tomb_cudgel_hop")
	body.queue_free()
	await settle(30)


## One big leap at the wizard, eleven moments in a strip.
func _leap(wizard: Actor) -> void:
	var stood: Vector2 = wizard.global_position
	var body: Actor = _stray(CUDGEL, stood - Vector2(LEAP_FROM, 0.0), CUDGEL.profile)
	var sense: CastSense = body.caster.next_cast_sense(BIG) if body.caster != null else null
	if sense == null or not sense.moves_caster or sense.home_reach < LEAP_FROM:
		fail("its big staff's cast does not home on a target %d px off" % int(LEAP_FROM))
		return
	var middle: Vector2 = stood - Vector2(LEAP_FROM * 0.5 - 20.0, 30.0)
	var moments: Array[Image] = []
	if not await wait_for(func() -> bool: return body.caster.is_winding(BIG), 240):
		fail("the Tomb Cudgel did not wind up its big leap")
		return
	for frames: int in WIND_FRAMES:
		await settle(frames)
		if not body.caster.is_winding(BIG):
			fail("its wind-up was over before the shot")
			return
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	if not await wait_for(func() -> bool: return body.is_airborne(), 240):
		fail("it did not leave the floor")
		return
	for moment in CHANGE_MOMENTS:
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	for share: float in SHARES:
		if not await wait_for(func() -> bool: return not body.is_airborne() or body.mover.air_share() >= share, 400):
			fail("the game stopped while it was in the air")
			return
		if not body.is_airborne():
			fail("it landed before %.2f of its jump was shot" % share)
			return
		moments.append(crop_round(await grab(), on_screen(middle), MOMENT))
	var landed: Image = await _landing(body, "tomb_cudgel_leap_ring_end")
	if landed == null:
		fail("it did not land")
		return
	moments.append(crop_round(landed, on_screen(middle), MOMENT))
	var waited: int = 0
	for frames: int in NOVA_FRAMES:
		# The frames of the ring's end, shot since it landed, count.
		await settle(frames - (END_AFTER if waited == 0 else 0))
		waited += frames
		var image: Image = await grab()
		moments.append(crop_round(image, on_screen(middle), MOMENT))
		if waited == NOVA_FRAMES[0]:
			save_crop(image, on_screen(body.global_position + Vector2(0.0, -10.0)), "tomb_cudgel_nova_6x", Vector2i(64, 50), 6)
	save(_strip(moments), "tomb_cudgel_leap")


## Waits until `body`, in the air, lands, and returns the screen of the frame it lands in (null
## when it does not). With a `shot_name`, every frame from END_BEFORE before that one to END_AFTER
## after it is saved side by side, cropped round where it landed: its ring's end.
func _landing(body: Actor, shot_name: String) -> Image:
	var frames: Array[Image] = []
	var landed: int = -1
	for frame in 400:
		frames.append(await grab())
		if landed < 0 and not body.is_airborne():
			landed = frames.size() - 1
		if landed < 0 and frames.size() > END_BEFORE:
			frames.pop_front()
		if landed >= 0 and (shot_name.is_empty() or frames.size() > landed + END_AFTER):
			break
	if landed < 0:
		return null
	if not shot_name.is_empty():
		var at: Vector2 = on_screen(body.global_position)
		var moments: Array[Image] = []
		for image: Image in frames:
			moments.append(crop_round(image, at, END_MOMENT))
		save(_strip(moments), shot_name)
	return frames[landed]


## `moments` side by side, in their order.
func _strip(moments: Array[Image]) -> Image:
	var strip: Image = Image.create_empty(moments[0].get_width() * moments.size(), moments[0].get_height(), false, moments[0].get_format())
	for i in moments.size():
		strip.blit_rect(moments[i], Rect2i(Vector2i.ZERO, moments[i].get_size()), Vector2i(moments[0].get_width() * i, 0))
	return strip


## The enemy `data` at `at` in the hub, playing by `profile`.
func _stray(data: EnemyBase, at: Vector2, profile: AIProfile) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	(body.get_node(^"AIController") as AIController).profile = profile
	root.add_child(body)
	body.set_place(at)
	return body
