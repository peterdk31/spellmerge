extends "res://tests/support/screenshot.gd"
## Every wind-up's gathering on the staff tip (gameplay/feel/wind_gathers.gd; the owner, 2026-12-07:
## "Can we make the enemies staff wind_up animation more visual and easier to read?"), in the hub,
## player 1's wizard the strays' target:
##
## - `wind_gathers_imp`: an Ember Imp's wind-up, a cell every 4 frames from its start to past its
##   release: the motes gathering in, the tip's glow brightening, the flash just before it lets go.
## - `wind_gathers_charge`: the wizard's charged Bolt (a Charge before it: 2 s more), a cell every 12
##   frames from the press to past the release.
## - `wind_gathers_crowd`: 20 Ember Imps round the wizard winding up at once (the whole picture).

const IMP := preload("res://content/enemies/ember_imp/ember_imp.tres")
const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const WindGathersScript := preload("res://gameplay/feel/wind_gathers.gd")
const EAST_STEP: Vector2 = Vector2(96.0, 0.0)
const SLOT: int = 3
const MANA: float = 1000.0
const CROWD: int = 20


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel", "Spells"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, wizard.global_position + EAST_STEP)
	await settle(10)
	await _imp(wizard)
	await _charge(wizard)
	await _crowd(wizard)


func _gathers() -> WindGathersScript:
	return root.get_node("Feel").call("wind_gathers") as WindGathersScript


## An imp winds up: a cell every 4 frames from its start to 8 frames past its release.
func _imp(wizard: Actor) -> void:
	var body: Actor = _stray(IMP, wizard.global_position - Vector2(80.0, 0.0))
	if not await wait_for(func() -> bool: return body.caster.is_winding(0), 400):
		fail("the imp did not wind up")
		return
	var frames: Array[Image] = []
	var tips: Array[Vector2] = []
	var after: int = 0
	while after < 3 and frames.size() < 40:
		frames.append(await grab())
		tips.append(_tip_of(body))
		if not body.caster.is_winding(0):
			after += 1
		await settle(4)
	save(_strip(frames, tips, Vector2i(28, 28), 3), "wind_gathers_imp")
	if is_instance_valid(body):
		body.queue_free()
	await settle(60)


## The wizard's charged Bolt: a cell every 12 frames from the press to past its release.
func _charge(wizard: Actor) -> void:
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", wizard.id, SLOT, spells.call("compile_staff", [&"charge", &"bolt"] as Array[StringName], STAFF))
	await settle(20)
	var tip: Vector2 = _tip_of(wizard)
	spells.call("cast_staff", wizard.id, SLOT, tip, Vector2.LEFT, MANA)
	var frames: Array[Image] = []
	var tips: Array[Vector2] = []
	var after: int = 0
	while after < 2 and frames.size() < 30:
		frames.append(await grab())
		tips.append(_tip_of(wizard))
		if not bool(spells.call("is_winding", wizard.id, SLOT)):
			after += 1
		await settle(12)
	save(_strip(frames, tips, Vector2i(28, 28), 3), "wind_gathers_charge")
	await settle(60)


## A crowd of imps round the wizard winding up: the picture with the most winding at once.
func _crowd(wizard: Actor) -> void:
	var bodies: Array[Actor] = []
	for n in CROWD:
		var angle: float = TAU * float(n) / float(CROWD)
		var reach: float = 90.0 + 30.0 * float(n % 3)
		bodies.append(_stray(IMP, wizard.global_position + Vector2(cos(angle) * reach * 1.4, sin(angle) * reach * 0.8)))
	var best: Image = null
	var most: int = -1
	for i in 60:
		await settle(3)
		var winding: int = _gathers().winding()
		if winding > most:
			most = winding
			best = await grab()
	if best != null:
		save(best, "wind_gathers_crowd")
	print("wind gathers crowd: %d winding at once" % most)
	for body in bodies:
		if is_instance_valid(body):
			body.queue_free()
	await settle(20)


## Where `body` holds its staff tip now (its middle for none).
func _tip_of(body: Actor) -> Vector2:
	var tip: Vector2 = root.get_node("Spells").call("aim_origin_of", body.id)
	return tip if tip.is_finite() else body.global_position


## `frames` cut round `tips` (`half` each way) in a row, `zoom` times.
func _strip(frames: Array[Image], tips: Array[Vector2], half: Vector2i, zoom: int) -> Image:
	var first: Image = crop_round(frames[0], on_screen(tips[0]), half)
	var strip: Image = Image.create_empty(first.get_width() * frames.size(), first.get_height(), false, first.get_format())
	for i in frames.size():
		var cell: Image = crop_round(frames[i], on_screen(tips[i]), half)
		strip.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), Vector2i(first.get_width() * i, 0))
	strip.resize(strip.get_width() * zoom, strip.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	return strip


## The enemy `data` at `at` in the hub, playing by its own profile.
func _stray(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	var mind: AIController = body.get_node_or_null(^"AIController") as AIController
	if mind != null:
		mind.profile = data.profile
	root.add_child(body)
	body.set_place(at)
	return body
