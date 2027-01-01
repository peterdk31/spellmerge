extends "res://tests/support/screenshot.gd"
## The sigil Left Behind in play (content/sigils/left_behind/): P1 dashes off to the left with the staff on
## RB, and the staff on RT, which carries the sigil, casts once from where they stood. `left_behind_4x`: a row
## for each of CASTS, FRAMES pictures EVERY ticks apart. Staged in the hub.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_left_behind.gd

const SIGIL: StringName = &"left_behind"
const CASTS: Array = [[&"fire", &"bolt"], [&"beam"], [&"katana"], [&"hammer"]]
const FRAMES: int = 4
const EVERY: int = 7
const HALF: Vector2i = Vector2i(110, 46)

var _flow: Node = null
var _wizard: Actor = null
var _home: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat"]):
		return
	_flow = root.get_node("Flow")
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
	_still(_wizard)
	var hands: Array[StaffBase] = [preload("res://content/wizard/staffs/moon/moon.tres"), preload("res://content/wizard/staffs/crystal/crystal.tres")]
	_wizard.caster.replace_staffs(hands, [[&"dash"], []])
	var sigils: Array[SigilBase] = [load("res://content/sigils/left_behind/left_behind.tres") as SigilBase]
	_wizard.caster.set_sigils(1, sigils)
	_home = _wizard.local_place() + Vector2(40.0, 30.0)
	var rows: Array[Image] = []
	for cards: Array in CASTS:
		rows.append(await _strip(await _dash(cards)))
	save(_stacked(rows, false), "left_behind_4x")
	_flow.call("stop_run")
	await create_timer(0.3).timeout


## P1, aiming right, dashes off to the left with `cards` on the staff that stays: the world point it began at.
func _dash(cards: Array) -> Vector2:
	var row: Array[StringName] = []
	row.assign(cards)
	_wizard.caster.set_staff(1, row)
	Actor.set_local_place_of(_wizard, _home)
	_wizard.intent.aim = Vector2.RIGHT
	await settle(90)
	var middle: Vector2 = _wizard.global_position + Vector2(0.0, -6.0)
	_wizard.intent.move = Vector2.LEFT
	_wizard.intent.pressed_bits = 1
	_wizard.intent.held_bits = 1
	if not await wait_for(func() -> bool: return _wizard.mover.is_moving(), 30):
		fail("no dash (mana %s)" % _wizard.caster.mana_of(0))
	_wizard.intent.pressed_bits = 0
	_wizard.intent.held_bits = 0
	_wizard.intent.move = Vector2.ZERO
	await settle(2)
	return middle


## FRAMES pictures round the world point `at`, EVERY ticks apart, side by side.
func _strip(at: Vector2) -> Image:
	var shots: Array[Image] = []
	for i in FRAMES:
		shots.append(crop_round(await grab(), on_screen(at), HALF))
		for step in EVERY:
			await physics_frame
	return _stacked(shots, true)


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
