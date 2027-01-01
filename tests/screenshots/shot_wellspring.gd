extends "res://tests/support/screenshot.gd"
## The Wellspring staff (content/wizard/staffs/wellspring, content/staff_rolls/wellspring.tres) in the hub. One player:
## pointed all round, full (wellspring_round); its glass from full to empty and the mana streaming back
## (wellspring_mana); a long row of cards fired (wellspring_fires, a strip of frames, and wellspring_firing, the whole
## picture) and the corner panel meanwhile (wellspring_bar); the Equipment panel and the radial builder on its
## twenty-four filled slots (wellspring_equipment, wellspring_builder); a boss's pick of three with one among them
## (wellspring_pick). `--kind=last_word` shows another unique staff so, on a short row, and its pictures are named by it;
## `--part=fight` casts it into a file of weak foes (wellspring_fight). Then four players: in hand, one of each level (wellspring_four), and the two panels for all
## (wellspring_equipment_four, wellspring_builder_four). `-- --part=look`, `fire`, `menus` or `four` takes one part alone;
## `--sigils=last_word` puts those sigils on it (without: what its boss leaves it with); a staff of `--kind=` that is not
## unique has no pick. `--slots=40` holds as many filled slots (an upgraded staff's), the pictures' names then ending in the number.
const EquipmentSave := preload("res://tests/support/equipment_save.gd")
const PLACE: int = 3
const ROW: Array[StringName] = [
	&"faster_casting", &"faster_casting", &"faster_casting", &"plus_three", &"plus_three", &"plus_three", &"plus_three",
	&"plus_two", &"plus_two", &"plus_two", &"plus_two", &"overcharge", &"overcharge", &"homing", &"bolt",
	&"faster_casting", &"plus_three", &"plus_three", &"fire", &"bolt", &"on_hit", &"bolt", &"frost", &"bolt",
]
## A short one, for a unique staff of few slots.
const SHORT_ROW: Array[StringName] = [&"fire", &"bolt", &"on_hit", &"bolt", &"frost", &"spray"]

var _input: Node = null
var _hud: Node = null
var _flow: Node = null
var _registry: Node = null
var _start: Vector2 = Vector2.ZERO
## The row every staff holds (ROW, gone on with to `--slots=`), and the end of its pictures' names.
var _row: Array[StringName] = ROW.duplicate()
var _ending: String = ""
## The unique staff shown.
var _kind: String = "wellspring"


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Rewards"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--kind="):
			_kind = arg.trim_prefix("--kind=")
			_row = SHORT_ROW.duplicate()
		if arg.begins_with("--slots="):
			_row.clear()
			for at in arg.trim_prefix("--slots=").to_int():
				_row.append(ROW[at % ROW.size()])
			_ending = "_%d" % _row.size()
	_input.call("add_virtual_device", 0)
	_flow.set(&"mode", &"hub")
	if not bool(_flow.call("start_run", 0, EquipmentSave.party())):
		fail("the hub did not start")
		return
	if not await _come(0):
		return
	_start = _body(0).global_position
	if _asked("look"):
		await _round()
		if (_registry.call("get_resource", &"wizard", _kind) as StaffBase).store != null:
			await _mana()
	if _asked("fight"):
		await _fight()
	if _asked("fire"):
		await _fires()
	if _asked("menus") and (not await _menus([0], "") or ((_registry.call("get_resource", &"wizard", _kind) as StaffBase).unique and not await _pick())):
		return
	if not _asked("four"):
		return
	for seat in range(1, 4):
		_input.call("add_virtual_device", seat)
	for seat in range(1, 4):
		if not await _come(seat):
			return
	await _in_hand()
	await _menus([0, 1, 2, 3], "_four")
	_flow.call("stop_run")
	await create_timer(0.3).timeout


## Whether the pictures of `part` are asked for: all are without `--part=`.
static func _asked(part: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args.has("--part=" + part) or not " ".join(args).contains("--part=")


func _body(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


## Seat `seat`'s wizard stands, a Wellspring of `_row`'s filled slots on its RB and in its hand.
func _come(seat: int) -> bool:
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", seat) != null, 240):
		fail("seat %d's wizard did not come" % (seat + 1))
		return false
	var inventory: Inventory = _body(seat).inventory
	EquipmentSave.fill(inventory, _registry)
	var head := _registry.call("get_resource", &"wizard", _kind) as StaffBase
	var numbers := StaffNumbers.of_base(head)
	numbers.slots = _row.size()
	var stack := ItemStack.of_rolled(head, numbers, _row)
	stack.sigils = _sigils()
	if inventory.set_hand(inventory.hands()[0], Inventory.NO_HAND) != Inventory.Refusal.NONE or not inventory.put_on_hand(stack, 0):
		fail("the staff did not go on RB")
		return false
	_body(seat).caster.current = 0
	await settle(40)
	return true


## The sigils on it: `--sigils=a,b`'s, else those its boss leaves it with.
func _sigils() -> Array[StringName]:
	var out: Array[StringName] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--sigils="):
			for id: String in arg.trim_prefix("--sigils=").split(",", false):
				out.append(StringName(id))
			return out
	var rules := _registry.call("get_resource", StaffRoll.FOLDER, _kind) as StaffRollRules
	if rules != null:
		out.assign(rules.sigils)
	return out


func _round() -> void:
	var images: Array[Image] = []
	for step in 8:
		_input.call("send_virtual_aim", 0, Vector2.from_angle(step * TAU / 8.0))
		await settle(20)
		images.append(await _crop(Vector2i(64, 64)))
	_strip(images, _kind + "_round")


func _mana() -> void:
	_input.call("send_virtual_aim", 0, Vector2.from_angle(-1.2))
	await settle(20)
	var caster: Caster = _body(0).caster
	var images: Array[Image] = []
	for share: float in [1.0, 0.75, 0.5, 0.25, 0.08]:
		for _hold in 20:
			caster.set_mana(0, share * caster.max_mana_of(0))
			await settle(1)
		images.append(await _crop(Vector2i(64, 64)))
	for _later in 5:
		await settle(18)
		images.append(await _crop(Vector2i(64, 64)))
	_strip(images, _kind + "_mana")


func _fires() -> void:
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(60)
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	var images: Array[Image] = []
	var bars: Array[Image] = []
	await settle(45)
	for _frame in 8:
		await settle(4)
		images.append(await _crop(Vector2i(130, 80)))
		bars.append(crop_round(await grab(), Vector2(70.0, 50.0), Vector2i(66, 46)))
	save(await grab(), _kind + "_firing")
	_input.call("send_virtual", 0, &"staff_1", 0.0)
	_strip(images.slice(0, 4), _kind + "_fires", 1)
	_strip(bars, _kind + "_bar" + _ending, 1)
	await settle(60)


## A file of foes it casts a few bolts into: a strip of the moments after.
func _fight() -> void:
	_body(0).inventory.replace_hands([_registry.call("get_resource", &"wizard", _kind) as StaffBase] as Array[StaffBase], [[&"heavy", &"fire", &"bolt"] as Array[StringName]])
	for at in 6:
		var foe := _flow.call("_stand_enemy", _flow.get("world"), _registry.call("get_resource", &"enemies", &"crypt_mite"), _body(0).local_place() + Vector2(60.0 + 26.0 * at, 0.0 if at % 2 == 0 else 10.0)) as Actor
		if foe != null:
			foe.health.health = 1.0
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(10)
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	await settle(3)
	_input.call("send_virtual", 0, &"staff_1", 0.0)
	var images: Array[Image] = []
	for _frame in 8:
		await settle(6)
		images.append(await _crop(Vector2i(230, 50)))
	var one: Vector2i = images[0].get_size()
	var out := Image.create_empty(one.x, one.y * images.size(), false, images[0].get_format())
	for at in images.size():
		out.blit_rect(images[at], Rect2i(Vector2i.ZERO, one), Vector2i(0, one.y * at))
	save(out, _kind + "_fight")
	await settle(60)


func _in_hand() -> void:
	for seat in 4:
		Actor.set_place_of(_body(seat), _start + Vector2((seat - 1.5) * 46.0, 0.0))
		_input.call("send_virtual_aim", seat, Vector2.from_angle([-0.4, -1.2, -2.0, -2.8][seat]))
	for _hold in 50:
		for seat in 4:
			var caster: Caster = _body(seat).caster
			caster.set_mana(0, [1.0, 0.65, 0.35, 0.05][seat] * caster.max_mana_of(0))
		await settle(1)
	await snap(_start + Vector2(0.0, -14.0), _kind + "_four", Vector2i(100, 44), 6)


func _crop(half: Vector2i) -> Image:
	await frame_drawn()
	return crop_round(await grab(), on_screen(_body(0).global_position + Vector2(0.0, -12.0)), half)


## `images`, all as large, side by side.
func _strip(images: Array[Image], shot_name: String, grow: int = 2) -> void:
	var one: Vector2i = images[0].get_size()
	var out := Image.create_empty(one.x * images.size(), one.y, false, images[0].get_format())
	for at in images.size():
		out.blit_rect(images[at], Rect2i(Vector2i.ZERO, one), Vector2i(one.x * at, 0))
	out.resize(out.get_width() * grow, out.get_height() * grow, Image.INTERPOLATE_NEAREST)
	save(out, shot_name)


func _menus(seats: Array, tail: String) -> bool:
	for seat in seats.size():
		_input.call("send_virtual_aim", seat, Vector2.ZERO)
	if not await _open(seats, &"inventory", "get_equipment"):
		return false
	for seat: int in seats:
		_hud.call("get_equipment", seat).call("focus_key", "hand0")
	await settle(12)
	await shot(_kind + "_equipment" + tail + _ending)
	for seat: int in seats:
		tap(seat, &"inventory")
	await settle(12)
	if not await _open(seats, &"back", "get_radial"):
		return false
	for seat: int in seats:
		var radial: Node = _hud.call("get_radial", seat)
		radial.call("_show_staff", _body(seat).inventory.hands()[0])
		await settle(4)
		radial.call("mark_slot", _row.size() - 1)
	await settle(12)
	await shot(_kind + "_builder" + tail + _ending)
	for seat: int in seats:
		tap(seat, &"back")
	await settle(12)
	return true


func _open(seats: Array, action: StringName, menu: String) -> bool:
	for seat: int in seats:
		tap(seat, action)
	if not await wait_for(func() -> bool: return seats.all(func(seat: int) -> bool: return _hud.call(menu, seat).call("is_open"))):
		fail("%s did not open for %s" % [menu, seats])
		return false
	await settle(6)
	return true


## A boss's staffs fall due at the wizard's feet, one of them a Wellspring: rerolled until one is.
func _pick() -> bool:
	var events: EventBus = EventBus.of(root)
	var rewards: Node = root.get_node("Rewards")
	var spots := PackedVector2Array([_body(0).local_place() + Vector2(0, 10), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var place: int = maxi(PLACE, (_registry.call("get_resource", StaffRoll.FOLDER, _kind) as StaffRollRules).boss_from)
	var room: int = 0
	while room < 200:
		var offer := RewardOffer.new()
		BossStaffs.roll_into(offer, rewards.call("_sim") as Sim, 0, room, place, _registry)
		if offer.ids.has(_kind):
			break
		room += 1
	if room == 200:
		fail("no pick holds a %s" % _kind)
		return false
	events.run_place_told.emit(room, place)
	events.room_staffs_due.emit(room, spots)
	await settle(60)
	if not await _open([0], &"take", "get_reward"):
		return false
	await wait_for(func() -> bool: return not _hud.call("get_reward", 0).call("is_moving"), 60)
	await settle(4)
	await shot(_kind + "_pick")
	tap(0, &"accept")
	await settle(30)
	return true
