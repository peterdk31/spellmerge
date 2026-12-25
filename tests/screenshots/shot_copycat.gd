extends "res://tests/support/screenshot.gd"
## The Copycat sigil in play (content/sigils/copycat/): P1's first staff carries it. `copycat_enemy_4x`: a
## strip, the enemy's own cast above and P1's copy of it below, FRAMES pictures EVERY ticks apart;
## `copycat_boss_4x`: the same with a boss's spell. `copycat_hud`: the corner panel's stages one under
## another: the staff before it holds a spell, the enemy's spell fading in, and it held. `copycat_play`:
## the whole screen with the enemy's spell held. Staged in the hub: each foe is
## spawned as the developer menu does, stands still and casts when told, and so does P1.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_copycat.gd

const SIGIL: StringName = &"copycat"
const ENEMY: StringName = &"storm_fork"
const BOSS: StringName = &"last_mourner"
## The boss's staff that casts (a ring of slow bolts).
const BOSS_STAFF: int = 0
const FRAMES: int = 6
const EVERY: int = 9
const HALF: Vector2i = Vector2i(130, 64)

var _flow: Node = null
var _hud: Node = null
var _wizard: Actor = null



func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat"]):
		return
	_flow = root.get_node("Flow")
	_hud = root.get_node("Hud")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow.set("mode", &"hub")
	_flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	await settle(30)
	Downed.of(_wizard).protect(3600.0)
	var number: int = _wizard.inventory.hands()[0]
	_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, SIGIL, 1))
	_wizard.inventory.put_sigil(number, SIGIL)
	_still(_wizard)
	await settle(30)
	var stages: Array[Image] = [await _corner()]
	await _film(ENEMY, 0, "copycat_enemy_4x", stages)
	await shot("copycat_play")
	stages.append(await _corner())
	save(_stacked(stages, false), "copycat_hud")
	for enemy: Variant in (_flow.get("_enemies") as Array).duplicate():
		if is_instance_valid(enemy):
			root.get_node("Combat").call("hit", -1, enemy as Node, 100000.0)
	await settle(90)
	await _film(BOSS, BOSS_STAFF, "copycat_boss_4x", [] as Array[Image])
	_flow.call("stop_run")
	await create_timer(0.3).timeout


## `id` stood right of P1 casts its staff `staff`, then P1 its copy: a strip of each. The corner panel's
## pictures as the spell fades in go to `stages`.
func _film(id: StringName, staff: int, strip: String, stages: Array[Image]) -> void:
	EventBus.of(root).dev_spawn_requested.emit(0, id)
	await settle(5)
	var foe: Actor = _find(id)
	if foe == null:
		fail("'%s' did not stand" % id)
		return
	_still(foe)
	if not await wait_for(func() -> bool: return not foe.is_spawning(), 700):
		fail("'%s' is not in" % id)
		return
	await settle(30)
	Actor.set_local_place_of(foe, _wizard.local_place() + Vector2(150.0, 0.0))
	await settle(20)
	var middle: Vector2 = _wizard.global_position + Vector2(75.0, -6.0)
	var rows: Array[Image] = []
	var count: int = int(_spells().call("casts_told"))
	_press(foe, staff, Vector2.LEFT)
	if not await wait_for(func() -> bool: return int(_spells().call("casts_told")) > count, 240):
		fail("'%s' cast nothing (staffs %d, busy %s, mana %s)" % [id, foe.caster.staff_count, _spells().call("cooldown_left", foe.id, staff), foe.caster.mana_of(staff)])
		return
	_press(foe, -1, Vector2.LEFT)
	rows.append(await _strip(middle, stages))
	await settle(60)
	_press(_wizard, 0, Vector2.RIGHT)
	await settle(2)
	_press(_wizard, -1, Vector2.RIGHT)
	rows.append(await _strip(middle, [] as Array[Image]))
	save(_stacked(rows, false), strip)


## FRAMES pictures round the world point `at`, EVERY ticks apart, side by side in two lines.
func _strip(at: Vector2, stages: Array[Image]) -> Image:
	var shots: Array[Image] = []
	for i in FRAMES:
		shots.append(crop_round(await grab(), on_screen(at), HALF))
		for step in EVERY:
			await physics_frame
			if stages.size() in [1, 2, 3, 4] and _hud_fades():
				stages.append(await _corner())
	var lines: Array[Image] = [_stacked(shots.slice(0, FRAMES / 2), true), _stacked(shots.slice(FRAMES / 2), true)]
	return _stacked(lines, false)


## True while a spell fades in on P1's first tile.
func _hud_fades() -> bool:
	var row: Node = _hud.call("get_panel", 0).call("staff_row", 0)
	return bool(row.call("has_cards")) and float(row.call("look_share")) < 1.0


## P1's corner panel, three times bigger.
func _corner() -> Image:
	var panel := _hud.call("get_panel", 0) as Control
	var image: Image = await grab()
	var scale: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var rect: Rect2 = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
	var crop: Image = image.get_region(Rect2i(Rect2(rect.position * scale, rect.size * scale)).intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	return crop


## `images` one beside another (`across`) or one under another, a dark line between two.
func _stacked(images: Array[Image], across: bool) -> Image:
	var size := Vector2i.ZERO
	for image in images:
		size = Vector2i(size.x + image.get_width() + 4, maxi(size.y, image.get_height())) if across \
			else Vector2i(maxi(size.x, image.get_width()), size.y + image.get_height() + 4)
	var out: Image = Image.create_empty(size.x, size.y, false, images[0].get_format())
	out.fill(Color.BLACK)
	var at := Vector2i.ZERO
	for image in images:
		out.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), at)
		at += Vector2i(image.get_width() + 4, 0) if across else Vector2i(0, image.get_height() + 4)
	return out


## `body` stands still from now on, casting only what `_press` tells it.
func _still(body: Actor) -> void:
	var still := ActorController.new()
	still.team = body.team()
	root.add_child(still)
	body.drive(still)


## `body` presses its staff `at` towards `aim` (-1: none).
func _press(body: Actor, at: int, aim: Vector2) -> void:
	body.intent.aim = aim
	body.intent.pressed_bits = 0 if at < 0 else 1 << at
	body.intent.held_bits = body.intent.pressed_bits


func _find(id: StringName) -> Actor:
	for enemy: Variant in _flow.get("_enemies") as Array:
		var body := enemy as Actor if is_instance_valid(enemy) else null
		if body != null and body.data != null and body.data.id == id and not body.is_leaving():
			return body
	return null


func _spells() -> Node:
	return root.get_node("Spells")
