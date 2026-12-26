extends "res://tests/support/screenshot.gd"
## The Favourite as a staff (content/wizard/staffs/favourite_staff, docs/milestones/wizard-boss.md, "What you get"), in
## the hub: four players carry it, each cloak in its player's colour (favourite_in_hand); pointed all round
## (favourite_round); nodding off after its last card, asleep and starting up (favourite_nap); in the builder with 20
## cards (favourite_builder), and four builders at once (favourite_builder_four). `-- --chain` instead: its largest
## chains in a fight, cast by all four at once (favourite_chain).
const STAFF := preload("res://content/wizard/staffs/favourite_staff/favourite_staff.tres")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ROW: Array[StringName] = [&"bolt", &"fire", &"homing", &"bolt", &"spray", &"frost", &"bolt", &"chain", &"bolt", &"orbit", &"bolt", &"pierce", &"fire", &"bolt", &"plus_two", &"bolt", &"bolt", &"bolt", &"bigger", &"bolt"]
const CHAIN: Array[StringName] = [&"plus_two", &"plus_two", &"homing", &"bolt", &"on_hit", &"plus_two", &"plus_two", &"homing", &"bolt", &"on_hit", &"plus_two", &"plus_two", &"homing", &"bolt"]

var _input: Node = null
var _flow: FlowScript = null
var _start: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Feel"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var chain: bool = OS.get_cmdline_user_args().has("--chain")
	var party := PartyLoadout.new()
	for seat in 4:
		_input.call("add_virtual_device", seat)
		party.put(seat, _loadout(CHAIN if chain else ROW))
	_flow.mode = FlowScript.MODE_HUB
	_flow.start_run(0, party)
	if not await wait_for(func() -> bool: return _flow.get_wizard(3) != null):
		fail("four wizards did not come")
		return
	await settle(60)
	_start = _flow.get_wizard(0).global_position
	if chain:
		await _chain()
		return
	await _in_hand()
	await _round()
	await _nap()
	await _builder()


func _loadout(cards: Array[StringName]) -> PlayerLoadout:
	var item := StaffItem.new()
	item.id = STAFF.id
	item.staff = STAFF
	item.cards = cards
	var build := StarterBuild.new()
	build.id = &"favourite"
	build.staffs = [item] as Array[StaffItem]
	return build.loadout(root.get_node("Registry"))


func _line_up(apart: float) -> void:
	for seat in 4:
		Actor.set_place_of(_flow.get_wizard(seat), _start + Vector2((seat - 1.5) * apart, 0.0))


func _in_hand() -> void:
	_line_up(46.0)
	for seat in 4:
		_input.call("send_virtual_aim", seat, Vector2.from_angle([-0.4, -1.2, -2.0, -2.8][seat]))
	await settle(60)
	await snap(_start + Vector2(0.0, -14.0), "favourite_in_hand", Vector2i(100, 44), 6)


func _round() -> void:
	var images: Array[Image] = []
	for step in 8:
		_input.call("send_virtual_aim", 0, Vector2.from_angle(step * TAU / 8.0))
		await settle(24)
		images.append(await _crop(Vector2i(64, 64)))
	_strip(images, "favourite_round")


func _nap() -> void:
	_input.call("send_virtual_aim", 0, Vector2.from_angle(-0.7))
	root.get_node("Spells").call("install_staff", _flow.get_wizard(0).id, 0, root.get_node("Spells").call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	await settle(30)
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	await settle(14)
	_input.call("send_virtual", 0, &"staff_1", 0.0)
	var images: Array[Image] = [await _crop(Vector2i(64, 64))]
	for wait: int in [26, 12, 60, 78, 8, 12, 24]:
		await settle(wait)
		images.append(await _crop(Vector2i(64, 64)))
	_strip(images, "favourite_nap")


func _crop(half: Vector2i) -> Image:
	await frame_drawn()
	return crop_round(await grab(), on_screen(_flow.get_wizard(0).global_position + Vector2(0.0, -12.0)), half)


## `images`, all as large, side by side.
func _strip(images: Array[Image], shot_name: String) -> void:
	var one: Vector2i = images[0].get_size()
	var out := Image.create_empty(one.x * images.size(), one.y, false, images[0].get_format())
	for at in images.size():
		out.blit_rect(images[at], Rect2i(Vector2i.ZERO, one), Vector2i(one.x * at, 0))
	out.resize(out.get_width() * 2, out.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(out, shot_name)


func _builder() -> void:
	for seat in 4:
		_input.call("send_virtual_aim", seat, Vector2.ZERO)
	tap(0, &"back")
	await settle(40)
	await shot("favourite_builder")
	for seat: int in [1, 2, 3]:
		tap(seat, &"back")
	await settle(40)
	await shot("favourite_builder_four")


func _chain() -> void:
	var foe: Vector2 = (_flow.dummies()[0] as Node2D).global_position
	for seat in 4:
		var from: Vector2 = Vector2.from_angle(PI * 0.75 + seat * PI / 6.0) * 110.0
		Actor.set_place_of(_flow.get_wizard(seat), foe + from)
		_input.call("send_virtual_aim", seat, -from.normalized())
	await settle(60)
	for seat in 4:
		_input.call("send_virtual", seat, &"staff_1", 1.0)
	for at in 8:
		await settle(10)
		await shot("favourite_chain_%d" % at)
