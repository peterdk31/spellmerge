extends "res://tests/support/screenshot.gd"
## The Favourite as a staff (content/wizard/staffs/favourite_staff, docs/milestones/wizard-boss.md, "What you get"), in
## the hub: four players carry it, each cloak in its player's colour (favourite_in_hand); pointed all round
## (favourite_round); nodding off after its last card, asleep and starting up (favourite_nap); in the builder with 20
## cards (favourite_builder), and four builders at once (favourite_builder_four). `-- --chain` instead: its largest
## chains in a fight, cast by all four at once (favourite_chain).
const STAFF := preload("res://content/wizard/staffs/favourite_staff/favourite_staff.tres")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ROW: Array[StringName] = [&"bolt", &"fire", &"homing", &"bolt", &"spray", &"frost", &"bolt", &"chain", &"bolt", &"orbit", &"bolt", &"pierce", &"fire", &"bolt", &"plus_two", &"bolt", &"bolt", &"bolt", &"bigger", &"bolt"]
const FIGHT_ROOM: StringName = &"gardens_trial"
const FOES: Array[StringName] = [&"dibber", &"hoe", &"watering_can", &"topiary", &"grave_lantern"]
const CHAIN: Array[StringName] = [&"on_expire", &"nova", &"plus_two", &"bolt", &"on_expire", &"nova", &"plus_two", &"bolt", &"plus_two", &"plus_two", &"fire", &"homing", &"bolt"]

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
	var keyboard: bool = OS.get_cmdline_user_args().has("--keyboard")
	for seat in 4:
		if seat == 0 and keyboard:
			_input.call("join", int(_input.get("KEYBOARD")))
		else:
			_input.call("add_virtual_device", seat)
		party.put(seat, _loadout(CHAIN if chain or OS.get_cmdline_user_args().has("--fight") else ROW))
	var fight: bool = OS.get_cmdline_user_args().has("--fight")
	if fight:
		var registry: Node = root.get_node("Registry")
		_flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", FIGHT_ROOM) as RoomBase, &"", RoomKind.FILL_NONE)
	else:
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
	if fight:
		await _fight()
		return
	if keyboard:
		await _keyboard()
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
	var tiles: Array[Image] = [await _tile()]
	for wait: int in [26, 12, 60, 78, 8, 12, 24]:
		await settle(wait)
		images.append(await _crop(Vector2i(64, 64)))
		tiles.append(await _tile())
	_strip(images, "favourite_nap")
	_strip(tiles, "favourite_nap_hud")


func _crop(half: Vector2i) -> Image:
	await frame_drawn()
	return crop_round(await grab(), on_screen(_flow.get_wizard(0).global_position + Vector2(0.0, -12.0)), half)


## The first player's staffs on its corner panel.
func _tile() -> Image:
	return crop_round(await grab(), Vector2(70.0, 60.0), Vector2i(66, 26))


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


func _keyboard() -> void:
	var radial: Node = root.get_node("Hud").call("get_radial", 0)
	await _key(KEY_E)
	await settle(30)
	if not bool(radial.call("is_open")):
		fail("the keyboard did not open the builder")
		return
	var seen := PackedInt32Array()
	for step in 24:
		if not seen.has(int(radial.call("marked_slot"))):
			seen.append(int(radial.call("marked_slot")))
		await _key(KEY_D)
	if seen.size() < 20:
		fail("D reached slots %s, not all 20" % seen)
	for step in 6:
		await _key(KEY_A)
	await shot("favourite_keyboard")


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await settle(3)


func _chain() -> void:
	tap(0, &"back")
	await settle(40)
	await shot("favourite_chain_builder")
	root.get_node("Hud").call("get_radial", 0).call("toggle_tree")
	await settle(20)
	await shot("favourite_chain_tree")
	tap(0, &"back")
	await settle(20)
	var foe: Vector2 = (_flow.dummies()[0] as Node2D).global_position
	for seat in 4:
		var from: Vector2 = Vector2.from_angle(PI * 0.75 + seat * PI / 6.0) * 110.0
		Actor.set_place_of(_flow.get_wizard(seat), foe + from)
		_input.call("send_virtual_aim", seat, -from.normalized())
	await settle(60)
	for seat in 4:
		_input.call("send_virtual", seat, &"staff_1", 1.0)
	for at in 10:
		await settle(14)
		await shot("favourite_chain_%d" % at)


func _fight() -> void:
	var foes: Array[Actor] = []
	for i in 24:
		var data := root.get_node("Registry").call("get_resource", &"enemies", FOES[i % FOES.size()]) as EnemyBase
		var foe := RoomContents.make_body(data, false) as Actor
		root.add_child(foe)
		foe.set_place(_start + Vector2(150.0 + 42.0 * (i % 8), -70.0 + 60.0 * floorf(i / 8.0)))
		foes.append(foe)
	for seat in 4:
		Actor.set_place_of(_flow.get_wizard(seat), _start + Vector2(-20.0 * (seat % 2), -60.0 + 40.0 * seat))
		_input.call("send_virtual_aim", seat, Vector2.RIGHT)
	await settle(40)
	for seat in 4:
		_input.call("send_virtual", seat, &"staff_1", 1.0)
	for at in 12:
		await settle(12)
		await shot("favourite_fight_%d" % at)
		var left: int = foes.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and (foe as Actor).health.health > 0.0).size()
		print("SHOT: %.1f s, %d of 24 foes stand, %d shots" % [(at + 1) * 0.2, left, int(root.get_node("Projectiles").call("get_count"))])
