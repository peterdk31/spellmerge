extends "res://tests/support/screenshot.gd"
## Screenshots of the radial builder, the default builder (owner, 2026-10-26).
##
## Card sheets first: every real card the registry found (so a new card adds itself), pointed at
## in turn, its ring and hub cropped into sheets of eight (radial_cards_1, radial_cards_2, ...).
## Then shots, in the hub (the dev staffs on every hand, tests/support/dev_hub.gd) with the radial builder picked: one player pointing at an atom (the hub
## shows its numbers, the marked slot its ghost, the card info panel the marked card), then after
## two cards were put in (P1's strip holds a staff in the bag after its four hands), a card being
## moved with X and the d-pad (radial_moving), a card stepped to with the d-pad (radial_stepped), the
## one-kind ring on the modifiers, LT held half way to a clear, and all
## four players with their radials open at once, every quarter laid out alike (the corner panels
## hidden, the HP and MP bars on top of each column), and the same at the Large text size
## (radial_large_text).

const DevHub := preload("res://tests/support/dev_hub.gd")

## A card sheet: crops of SHEET_CROP px round the ring's middle, SHEET_COLUMNS by SHEET_ROWS.
const SHEET_CROP := 150
const SHEET_COLUMNS := 4
const SHEET_ROWS := 2
const SHEET_FRAMES := 8

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	for index in 4:
		_input.call("add_virtual_device", index)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the hub did not start with four wizards")
		return
	_hud.call("_on_builder_options_changed", 0, true)
	# A staff in P1's bag (items I3), so the strip shows a bag staff's tab after the hands'.
	var curl: StaffBase = root.get_node("Registry").call("get_resource", &"wizard", &"curl") as StaffBase
	(flow.call("get_wizard", 0) as Actor).inventory.add(ItemStack.of_staff(curl))
	if not await _open([0]):
		return
	var radial: Node = _hud.call("get_radial", 0)
	await _card_sheets(radial)
	await _point(0, &"atom", true)
	await shot("radial_pointing")
	tap(0, &"staff_2")
	await _point(0, &"plus_two", true)
	tap(0, &"staff_2")
	await _point(0, &"homing", true)
	await shot("radial_built")
	# A move in progress with the pad alone (the owner, 2026-12-16): X picks the first card up, the
	# d-pad carries it two slots on (the slots show the swap), A would drop it; B puts it back.
	_input.call("send_virtual_aim", 0, Vector2.ZERO)
	await settle(SHEET_FRAMES)
	radial.call("mark_slot", 0)
	tap(0, &"alternate")
	await settle(2)
	tap(0, &"quick_right")
	await settle(2)
	tap(0, &"quick_right")
	await shot("radial_moving")
	tap(0, &"back")
	await settle(2)
	# A card stepped to with the d-pad's down (the hints then say B lets it go).
	tap(0, &"quick_down")
	await settle(2)
	tap(0, &"quick_down")
	await shot("radial_stepped")
	tap(0, &"back")
	await settle(2)
	_hud.call("_on_builder_options_changed", 1, true)
	# On a pad the one-kind ring shows the next kind as the d-pad's down steps past a kind's end.
	for _step in 200:
		if radial.call("shown_kind") == &"modifier":
			break
		tap(0, &"quick_down")
		await settle(2)
	await _point(0, &"pierce", true)
	await shot("radial_one_kind")
	_input.call("send_virtual", 0, &"staff_4", 1.0)
	await create_timer(0.3).timeout
	await shot("radial_clearing")
	_input.call("send_virtual", 0, &"staff_4", 0.0)
	_hud.call("_on_builder_options_changed", 0, true)
	if not await _open([1, 2, 3]):
		return
	var cards: Array[StringName] = [&"bolt", &"frost", &"orbit", &"chain"]
	for index in 4:
		_input.call("send_virtual_aim", index, _hud.call("get_radial", index).call("direction_to", cards[index]))
	await shot("radial_four_players")
	# The same at the Large text size: every word a face up, laid out again (HUD redesign H5b).
	events.text_size_changed.emit(TextSize.LARGE)
	await shot("radial_large_text")
	events.text_size_changed.emit(TextSize.NORMAL)
	for index in 4:
		tap(index, &"back")
	await settle(SHEET_FRAMES)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## B for each of `players`, as a person opens the radial; fails unless every one opened.
func _open(players: Array[int]) -> bool:
	for player in players:
		tap(player, &"back")
	var opened: bool = await wait_for(func() -> bool: return players.all(func(player: int) -> bool: return _hud.call("get_radial", player).call("is_open")))
	if not opened:
		fail("the radial builders of players %s did not all open" % str(players.map(func(player: int) -> int: return player + 1)))
	return opened


## Point `player`'s right stick at `id`, held (the card stays picked) or let go again (nothing picked).
func _point(player: int, id: StringName, hold: bool) -> void:
	var direction: Vector2 = _hud.call("get_radial", player).call("direction_to", id)
	_input.call("send_virtual_aim", player, direction)
	await settle(SHEET_FRAMES)
	if not hold:
		_input.call("send_virtual_aim", player, Vector2.ZERO)
		await settle(SHEET_FRAMES)


## Point at every card on the ring in turn and crop the ring with its hub into sheets.
func _card_sheets(radial: Node) -> void:
	var entries: Array = radial.call("ring_entries")
	var per_page: int = SHEET_COLUMNS * SHEET_ROWS
	var sheet: Image = null
	var page: int = 0
	await settle()
	for at in entries.size():
		var spot: int = at % per_page
		if spot == 0:
			sheet = Image.create(SHEET_CROP * SHEET_COLUMNS, SHEET_CROP * SHEET_ROWS, false, Image.FORMAT_RGBA8)
			sheet.fill(Color.BLACK)
		_input.call("send_virtual_aim", 0, radial.call("direction_to", entries[at]["id"]))
		await settle(SHEET_FRAMES)
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var center := Vector2i(radial.call("ring_center"))
		var half: int = floori(SHEET_CROP * 0.5)
		var crop := Rect2i(center - Vector2i(half, half), Vector2i(SHEET_CROP, SHEET_CROP))
		var row: int = floori(float(spot) / float(SHEET_COLUMNS))
		sheet.blit_rect(image, crop, Vector2i((spot % SHEET_COLUMNS) * SHEET_CROP, row * SHEET_CROP))
		if spot == per_page - 1 or at == entries.size() - 1:
			page += 1
			if not save(sheet, "radial_cards_%d" % page):
				return
	_input.call("send_virtual_aim", 0, Vector2.ZERO)
	await settle()
