extends "res://tests/support/screenshot.gd"
## Screenshots of the Spellmerger (docs/milestones/run-loop.md, RL6b), on the split test map (the nave
## the start room, the antechamber west, the ossuary court east; tests/support/biome_maps.gd), the court
## a Spellmerger: its room with the stone at its middle (spellmerger_room) and the stone close
## (spellmerger_stone_crop); P1 at the stone with two pairs to merge, its hint "Merge cards"
## (spellmerger_hint), its merge menu open (spellmerger_menu); a frame of the merge look, the two
## copies drawn in over the stone (spellmerger_merge_crop) and the merged card held with its pips
## (spellmerger_merged_crop); the Y map held open, the court's Spellmerger symbol on it
## (spellmerger_map), and the sign on the nave's mouth into it (spellmerger_sign_crop). Then twelve
## pairs held, the menu scrolled down to the tenth (spellmerger_menu_scrolled, and a 2x crop of it:
## the list's window, its scroll cue and its action row with LT and RT paging).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const MouthSymbolsScript := preload("res://gameplay/feel/mouth_symbols.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const LooksScript := preload("res://gameplay/feel/special_room_looks.gd")
const WEST: int = 1
const EAST: int = 2

var input: Node
var flow: Node
var feel: Node
var registry: Node
var map: BiomeMap
var wizard: Actor


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Rewards", "Events", "Hud"]):
		return
	settle_frames = 30
	input = root.get_node("PlayerInput")
	flow = root.get_node("Flow")
	feel = root.get_node("Feel")
	registry = root.get_node("Registry")
	input.call("add_virtual_device", 0)
	map = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = &"spellmerger"
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	wizard = flow.call("get_wizard", 0) as Actor
	# The sign on the nave's mouth into the court.
	var facing: int = RoomSocket.Facing.EAST
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, 0, facing) + RoomSocket.way(facing) * 40.0)
	await settle(30)
	var symbols := feel.call(&"mouth_symbols") as MouthSymbolsScript
	var mouth: int = _mouth_into(EAST)
	if mouth >= 0:
		var at: Vector2 = symbols.corner_of(mouth) + Vector2.ONE * (RoomKind.SYMBOL_SIDE * MouthSymbolsScript.SCALE * 0.5)
		save_crop(await grab(), on_screen(at), "spellmerger_sign_crop", Vector2i(24, 24))
	# Into the court: its stone stands at its middle.
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, EAST, RoomSocket.Facing.WEST) - RoomSocket.way(RoomSocket.Facing.WEST) * 24.0)
	await settle(10)
	var merger: Merger = root.get_node("Rewards").get(&"merger") as Merger
	if merger == null or merger.stone_at.is_empty():
		fail("the court's stone was not set")
		return
	var stone: Vector2 = merger.stone_at[0]
	Actor.set_place_of(wizard, stone + Vector2(-40, 28))
	await settle(40)
	await shot("spellmerger_room")
	await snap(stone + Vector2(0, -8), "spellmerger_stone_crop", Vector2i(24, 18))
	# Two pairs to merge, and the coins for them.
	var cards: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	for stack: ItemStack in wizard.inventory.stacks_in(cards):
		wizard.inventory.take(cards, stack.id, stack.count, stack.level)
	wizard.inventory.add(ItemStack.card(&"bolt", 2))
	wizard.inventory.add(ItemStack.card(&"fire", 2, 2))
	wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 60))
	Actor.set_place_of(wizard, stone + Vector2(0, 8))
	await settle(20)
	await shot("spellmerger_hint")
	await _tap(&"take")
	var menu: Control = root.get_node("Hud").call("get_merge", 0)
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("the merge menu did not open")
		return
	await shot("spellmerger_menu")
	# A merge: the first pair, the two bolts. The look is stopped on its frames by hand.
	await _tap(&"accept")
	var looks := feel.call(&"special_rooms") as LooksScript
	if not await wait_for(func() -> bool: return looks.merges() > 0, 30):
		fail("no merge played")
		return
	looks.set_process(false)
	looks.play_merges(-float(looks.merge_stage(0)) * LooksScript.MERGE_FRAMES + LooksScript.MERGE_FRAMES * 2.0)
	await settle(2)
	await snap(stone + Vector2(0, -24), "spellmerger_merge_crop", Vector2i(32, 24))
	looks.play_merges(LooksScript.MERGE_FRAMES * float(LooksScript.MERGE_OFFSETS.size() + LooksScript.BURST_RINGS.size() - 2))
	await settle(2)
	await snap(stone + Vector2(0, -24), "spellmerger_merged_crop", Vector2i(32, 24))
	looks.set_process(true)
	await settle(40)
	await _tap(&"back")
	await settle(20)
	# A long list: twelve pairs, more than the menu shows at once; down to the tenth, the list scrolled.
	if not await _long_list(menu):
		return
	# The Y map held open (M, on the keyboard: only a seat played on a device of this machine holds
	# it): the court's symbol.
	flow.call("stop_run")
	await settle(4)
	input.call("leave", 0)
	input.call("join_as", int(input.get("KEYBOARD")), 0)
	if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]):
		fail("the second biome did not start")
		return
	await settle()
	wizard = flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, BiomeMaps.socket_point(registry, map, EAST, RoomSocket.Facing.WEST) - RoomSocket.way(RoomSocket.Facing.WEST) * 24.0)
	await settle(10)
	Actor.set_place_of(wizard, flow.get(&"biome").call(&"room_rect", 0).get_center())
	await settle(20)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = true
	input.call("handle_event", press)
	await settle(30)
	await shot("spellmerger_map")
	var release := InputEventKey.new()
	release.physical_keycode = KEY_M
	release.pressed = false
	input.call("handle_event", release)
	await settle(10)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## Twelve pairs in the bag, the menu opened and moved down to the tenth pair; false (and failed) if
## it did not scroll there.
func _long_list(menu: Control) -> bool:
	var cards: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var ids: Array[StringName] = []
	for id: StringName in registry.call("get_ids", &"spells"):
		if ids.size() < 12:
			ids.append(id)
	for id: StringName in ids:
		wizard.inventory.add(ItemStack.card(id, 2))
	await settle(10)
	await _tap(&"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("the merge menu did not open again")
		return false
	var pairs: int = int(menu.call("list_window").call("rows"))
	if pairs < 10:
		fail("only %d pairs to merge" % pairs)
		return false
	# It opens on the pair it last closed on (the menus remember focus): down until the tenth.
	var presses: int = 0
	while int(menu.call("focused_row")) != 9 and presses < pairs:
		await _tap(&"move_down")
		presses += 1
	if not await wait_for(func() -> bool: return not bool(menu.call("is_moving")), 120):
		fail("the list did not settle")
		return false
	if int(menu.call("focused_row")) != 9 or int(menu.call("first_shown")) <= 0:
		fail("the list did not scroll to the tenth pair (focus %d, first shown %d)" % [int(menu.call("focused_row")), int(menu.call("first_shown"))])
		return false
	var image: Image = await grab()
	save(image, "spellmerger_menu_scrolled")
	save_crop(image, (menu.get_global_rect().get_center() * 2.0).round(), "spellmerger_menu_scrolled_2x", Vector2i(190, 200), 2)
	await _tap(&"back")
	await settle(20)
	return true


func _mouth_into(room: int) -> int:
	var mouths := feel.call(&"mouth_looks") as MouthLooksScript
	for mouth in mouths.mouths():
		if mouths.room_of(mouth) == room:
			return mouth
	return -1


func _tap(action: StringName) -> void:
	input.call("send_virtual", 0, action, 1.0)
	await settle(2)
	input.call("send_virtual", 0, action, 0.0)
	await settle(4)
