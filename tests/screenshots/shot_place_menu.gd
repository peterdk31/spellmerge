extends "res://tests/support/screenshot.gd"
## Screenshots of the Runekeeper's place menu (meta progression MP6, hud/menus/place): a save in play
## holding 45 Runedust (a slot of the shot's own), the party lands in the hub, seat 0's wizard walks to
## the Runekeeper and its A opens its own menu of the four boons (each with its icon, its rank pips, what
## it does and its price; the hub's Runedust at the title's right). Then A buys Full Purse's first rank
## (the one place command, applied by Progression on the tick): the title says so, its pip fills, the
## next price shows and the balance falls to 35. Then a second player joins beside the first and both
## open their own menus at once, each in its seat's room, nobody waiting (the hub's island fits one
## picture, so the equal split shows one view there).
##
## Shots: place_menu_one (one player's menu open), place_menu_one_3x (a 3x crop of it),
## place_menu_bought_3x (just after a boon was bought), place_menu_two (two players' menus at once),
## place_menu_scrolled and place_menu_scrolled_2x (a place of fourteen rows, its list scrolled down to
## the twelfth, the scroll cue at its right and LT and RT paging on its action row).

const PlaceMenuScript := preload("res://hud/menus/place/place_menu.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const PREFIX: String = "user://shot_place_slot_"
const SLOT: int = 0
const BALANCE: int = 45


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Feel", "Events", "Run"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	var feel: Node = root.get_node("Feel")
	var events: EventBus = EventBus.of(root)
	var keeper_node: Node = hud.get("_save_keeper") as Node
	if keeper_node == null:
		fail("the HUD has no save keeper")
		return
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	slots.open(SLOT).add_runedust(BALANCE)
	keeper_node.set("slots", slots)
	# The Run area reads the same slot's meta into the hub's header (`Run.meta_now`).
	root.get_node("Run").set("slots", slots)
	events.emit_signal("save_slot_chosen", SLOT)
	input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var keeper: Actor = _runekeeper(flow)
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	var feet: Vector2 = Actor.place_of(keeper)
	Actor.set_place_of(flow.call("get_wizard", 0) as Node2D, feet + Vector2(-14.0, 26.0))
	await settle(20)
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at the Runekeeper did not open the place menu")
		return
	if int(menu.call("balance")) != BALANCE:
		fail("the menu shows %d Runedust, not %d" % [int(menu.call("balance")), BALANCE])
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "place_menu_one")
	var middle: Vector2 = (menu.get_global_rect().get_center() * 2.0).round()
	save_crop(image, middle, "place_menu_one_3x", Vector2i(132, 90), 3)
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return int(menu.call("balance")) == BALANCE - 10, 60):
		fail("Full Purse was not bought")
		return
	await settle(20)
	image = await grab()
	save_crop(image, middle, "place_menu_bought_3x", Vector2i(132, 90), 3)
	# A second player joins, beside the first (the equal split's setting, though the hub fits one
	# picture: the island is narrower than the screen's widest view): both open their own menus at
	# once, each in its seat's room, nobody waiting.
	feel.call("set_split_mode", SplitScreenSetting.EQUAL)
	input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null, 120):
		fail("the second player did not join")
		return
	var second_wizard := flow.call("get_wizard", 1) as Node2D
	Actor.set_place_of(second_wizard, feet + Vector2(14.0, 26.0))
	await settle(40)
	var second: Control = hud.call("get_place", 1) as Control
	tap(1, &"take")
	if not await wait_for(func() -> bool: return bool(second.call("is_open")) and not bool(second.call("is_moving")) and not bool(menu.call("is_moving")), 60):
		fail("the second seat's menu did not open")
		return
	if not bool(menu.call("is_open")):
		fail("the first seat's menu closed")
		return
	await settle(20)
	save(await grab(), "place_menu_two")
	# A place offering more rows than fit (a menu of its own over a registry of fourteen rows, as a
	# later place may offer): moved down to the twelfth, the list scrolled.
	tap(0, &"back")
	tap(1, &"back")
	if not await wait_for(func() -> bool: return not menu.visible and not second.visible, 60):
		fail("the menus did not close")
		return
	if not await _long_list(hud, events, feet):
		return
	slots.delete(SLOT)


## A row of a place offering many (the long list's).
class LongRow extends PlaceRow:
	var at: int = 0

	func row_place() -> StringName:
		return &"long_place"

	func row_id() -> StringName:
		return StringName("blueprint_%02d" % at)

	func row_order() -> int:
		return at

	func view(meta: RunMeta) -> RowView:
		var made: RowView = RowView.make(row_id(), "Blueprint %d" % (at + 1))
		made.detail = "A test row of a long place"
		made.price = 5 * (at + 1)
		made.enabled = meta.runedust >= made.price
		made.short = not made.enabled
		return made


## A registry of `count` LongRows (anything with `get_folders` and `get_all`).
class LongRegistry extends RefCounted:
	var rows: Array = []

	func _init(count: int) -> void:
		for at in count:
			var row := LongRow.new()
			row.at = at
			rows.append(row)

	func get_folders() -> Array[StringName]:
		return [&"rows"] as Array[StringName]

	func get_all(_folder: StringName) -> Array:
		return rows


## Seat 0's own place menu over a place of fourteen rows, opened and moved down to the twelfth (the
## shots place_menu_scrolled and place_menu_scrolled_2x); false (and failed) when it did not scroll.
func _long_list(hud: Node, events: EventBus, feet: Vector2) -> bool:
	var menu := PlaceMenuScript.new()
	menu.name = "LongPlace"
	menu.index = 0
	var root_control: Node = hud.get_node("Root")
	root_control.add_child(menu)
	menu.bind(events, root.get_node("UIFocus") as UIFocusScript, LongRegistry.new(14))
	events.emit_signal("place_near_changed", 0, &"long_place", feet)
	menu.room = hud.call("reward_room", 0) as Rect2
	await settle(2)
	if not menu.open_menu():
		fail("the long place's menu did not open")
		return false
	await _step(menu, 10)
	for _at in 11:
		tap(0, &"move_down")
		await _step(menu, 4)
	await _step(menu, 120)
	if menu.is_moving():
		fail("the long list did not settle")
		return false
	if menu.focused_row() != 11 or menu.first_shown() <= 0:
		fail("the long list did not scroll to the twelfth row (focus %d, first shown %d)" % [menu.focused_row(), menu.first_shown()])
		return false
	var image: Image = await grab()
	save(image, "place_menu_scrolled")
	save_crop(image, (menu.get_global_rect().get_center() * 2.0).round(), "place_menu_scrolled_2x", Vector2i(270, 260), 2)
	menu.close_menu()
	await _step(menu, 10)
	return true


## Step `menu` a frame at a time (it is the shot's own: the panels step only theirs), at most `frames`
## frames, until its looks rest.
func _step(menu: PlaceMenuScript, frames: int) -> void:
	for _frame in frames:
		menu.step()
		await settle(1)
		if not menu.is_moving() and frames > 4:
			return


func _runekeeper(flow: Node) -> Actor:
	for node: Node in flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.place == &"runekeeper":
			return prop
	return null
