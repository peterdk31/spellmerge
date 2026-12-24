extends "res://tests/support/screenshot.gd"
## Screenshots of the reward chests (gameplay/feel/reward_items.gd), told to the view as the Rewards
## area and the reward menu tell them:
##
## - `chests_<place>`: four players' chests side by side where a cleared room lays them, in a crypt
##   room, a graveyard room and a chamber run's room with its doors lit;
## - `chests_kinds`, `chests_kinds_open`: a chest of every kind, shut and open;
## - `chests_tiers`: a chest of every tier;
## - `chest_opening`: one chest's whole life as a strip of frames: it falls, lands, lies, is opened,
##   shows its offers, gives the one picked, and is spent.
##
## `-- --only=<name>` takes one of `crypt`, `graveyard`, `chamber`, `kinds`, `opening` only.

const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const GRAVEYARD_ROOM: RoomBase = preload("res://content/rooms/graveyard/grave_open/grave_open.tres")
const TABLES: Array[StringName] = [&"treasure", &"chamber_cards", &"chamber_staff", &"challenge"]
const LAY_FRAMES: int = 70
## The strip: each frame's half size in layout pixels, and
## the frames taken after the chest is told, after its menu opens and after the pick.
const STRIP_HALF: Vector2i = Vector2i(28, 40)
const FALL_AT: PackedInt32Array = [4, 9, 13, 16, 20, 60]
const OPEN_AT: PackedInt32Array = [3, 6, 9, 12, 16, 30]
const PICK_AT: PackedInt32Array = [4, 10, 16, 26, 40, 100]

var _bus: EventBus = null
var _flow: Node = null


func _init() -> void:
	# Rooms of its own, with no foes in them (`_start`).
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Events"]):
		return
	_bus = EventBus.of(root)
	_flow = root.get_node("Flow")
	var only: String = ""
	for word: String in OS.get_cmdline_user_args():
		only = word.trim_prefix("--only=") if word.begins_with("--only=") else only
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	root.get_node("Feel").call("set_spell_light", true)
	if only in ["", "crypt", "kinds", "opening"]:
		if not await _start(PINNED_ROOM):
			return
		if only in ["", "crypt"]:
			await _side_by_side("crypt")
		if only in ["", "kinds"]:
			await _kinds()
		if only in ["", "opening"]:
			await _opening()
	if only in ["", "graveyard"]:
		if not await _start(GRAVEYARD_ROOM):
			return
		await _side_by_side("graveyard")
	if only in ["", "chamber"]:
		if not await _start_chamber():
			return
		await _side_by_side("chamber")


## A run of `room` alone with no foes in it.
func _start(room: RoomBase) -> bool:
	_flow.call("stop_run")
	await settle(4)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	_flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the run did not start")
		return false
	await settle(120)
	return true


## A chamber run's fight, cleared, its doors lit.
func _start_chamber() -> bool:
	_flow.call("stop_run")
	await settle(4)
	var map: ChamberMap = ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"crypt_shop", &"arena_05"] as Array[StringName],
		[&"start", &"fight", &"shop", &"fight"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(1, 2), Vector2i(1, 3)] as Array[Vector2i])
	if not _flow.call("start_biome", 0, map, ChamberMaps.fights(map, [&"ember_imp"] as Array[StringName])):
		fail("the chamber run did not start")
		return false
	await settle()
	var doors: ChamberDoors = _flow.get("chamber_doors") as ChamberDoors
	for seat in 4:
		_wizard(seat).set_place(doors.zone_of(0).get_center() + Vector2(4.0 * float(seat), 0.0))
	await settle(200)
	if doors.room != 1:
		fail("the party did not move on")
		return false
	_flow.call("stand_all_now")
	for enemy: Node in (_flow.get("_enemies") as Array).duplicate():
		(enemy as Actor).die(-1)
	await settle(150)
	return true


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


func _say(seat: int, offer: int, at: Vector2, lying: bool, tier: int, table: StringName) -> void:
	_bus.reward_item_changed.emit(seat, offer, at, lying, tier, table)


## Four players' chests at a room's reward spots, the wizards standing round them.
func _side_by_side(place: String) -> void:
	var spots: PackedVector2Array = _flow.call("_reward_spots", _wizard(0).room)
	for seat in 4:
		var at: Vector2 = spots[seat]
		_say(seat, 100 + seat, at, true, seat, TABLES[seat])
		_wizard(seat).set_place(at + Vector2(0.0, 40.0 if seat != 1 else 14.0))
	_bus.reward_near_changed.emit(1, 101, spots[1])
	await settle(LAY_FRAMES)
	await shot("chests_" + place)
	_clear(100, 4)
	await settle(40)


## The middle of the room the wizards are in.
func _middle() -> Vector2:
	var biome: Object = _flow.get("biome")
	return (biome.call("room_rect", _wizard(0).room) as Rect2).get_center().floor()


func _clear(first: int, count: int) -> void:
	_bus.reward_near_changed.emit(1, -1, Vector2.ZERO)
	for offer in count:
		_say(-1, first + offer, Vector2.ZERO, false, EventBus.GONE_QUIETLY, &"")


## A chest of every kind in two rows, shut and then open, and one of every tier.
func _kinds() -> void:
	var middle: Vector2 = _middle() + Vector2(0.0, 60.0)
	_away(middle)
	var tables: Array[StringName] = [&"treasure", &"chamber_cards", &"chamber_staff", &"chamber_coins", &"chamber_relic", &"chamber_fire", &"chamber_melee", &"chamber_triggers", &"chamber_elements", &"challenge", &"secret", &"pocket"]
	for at in tables.size():
		_say(at % 4, 200 + at, middle + Vector2(-105.0 + 42.0 * float(at % 6), -10.0 + 64.0 * floorf(at / 6.0)), true, LootTier.COMMON, tables[at])
	await settle(LAY_FRAMES)
	save(crop_round(await grab(), on_screen(middle + Vector2(0.0, 6.0)), Vector2i(140, 74)), "chests_kinds")
	for at in tables.size():
		_bus.reward_menu_shown.emit(at % 4, 200 + at, true)
	await settle(40)
	save(crop_round(await grab(), on_screen(middle + Vector2(0.0, 6.0)), Vector2i(140, 74)), "chests_kinds_open")
	_clear(200, tables.size())
	await settle(40)
	for tier in 5:
		_say(tier % 4, 230 + tier, middle + Vector2(-88.0 + 44.0 * float(tier), 0.0), true, tier, &"treasure")
	await settle(LAY_FRAMES)
	save(crop_round(await grab(), on_screen(middle + Vector2(0.0, -20.0)), Vector2i(110, 62)), "chests_tiers")
	_clear(230, 5)
	await settle(40)


func _away(middle: Vector2) -> void:
	for seat in 4:
		_wizard(seat).set_place(middle + Vector2(-60.0 + 40.0 * float(seat), 110.0))


## One chest's life as a strip, a row a stage.
func _opening() -> void:
	# Off the pillar in the room's middle.
	var middle: Vector2 = _middle() + Vector2(-85.0, 44.0)
	_away(middle)
	_wizard(0).set_place(middle + Vector2(0.0, 24.0))
	await settle(60)
	var cards: Array = root.get_node("Registry").call("get_ids", &"spells")
	var choices: Array[Dictionary] = []
	for card in 3:
		choices.append({"kind": ItemKinds.CARD, "id": cards[card * 5], "count": 1, "icon": root.get_node("Spells").call("component_icon", cards[card * 5])})
	var rows: Array[Array] = []
	_say(0, 300, middle, true, LootTier.VERY_RARE, &"chamber_relic")
	_bus.rewards_waiting_changed.emit(0, [{"offer": 300, "here": true, "lying": true, "choices": choices}] as Array[Dictionary])
	rows.append(await _frames(middle, FALL_AT))
	_bus.reward_menu_shown.emit(0, 300, true)
	rows.append(await _frames(middle, OPEN_AT))
	_bus.reward_menu_shown.emit(0, 300, false)
	_say(0, 300, middle, false, LootTier.VERY_RARE, &"chamber_relic")
	_bus.reward_taken.emit(0, 300, 1, choices[1])
	rows.append(await _frames(middle, PICK_AT))
	var side: Vector2i = STRIP_HALF * 2 * sheet_scale()
	var strip: Image = Image.create(side.x * FALL_AT.size(), side.y * rows.size(), false, Image.FORMAT_RGBA8)
	for row in rows.size():
		for at in rows[row].size():
			strip.blit_rect(rows[row][at] as Image, Rect2i(Vector2i.ZERO, side), Vector2i(side.x * at, side.y * row))
	save(strip, "chest_opening")
	await settle(60)


## The picture round `at` after each count of frames of `after`.
func _frames(at: Vector2, after: PackedInt32Array) -> Array:
	var out: Array = []
	var gone: int = 0
	for frame: int in after:
		await settle(maxi(frame - gone - 1, 1))
		gone = frame
		var image: Image = crop_round(await grab(), on_screen(at + Vector2(0.0, -26.0)), STRIP_HALF)
		image.convert(Image.FORMAT_RGBA8)
		out.append(image)
	return out
