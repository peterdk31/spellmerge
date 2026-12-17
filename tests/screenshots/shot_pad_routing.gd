extends "res://tests/support/screenshot.gd"
## Screenshots of the pad routing pass (hud/panels/panels.gd `take_owner`; the owner, 2026-12-16: "make
## them easier to navigate using a controller") and of A's notes over the wizard (the owner,
## 2026-12-17: "Over the wizard"; hud/panels/boss_join_prompts.gd `set_note`):
##
## - `pad_routing_reward` (and `_crop`, 3x): one player on a pad in the hub with an offer rolled while
##   away: "A Open reward" over its wizard, where nothing in the world says what A does;
## - `pad_routing_altar` (and `_crop`, 3x): the same player on the online altar: "A Play online" over it;
## - `pad_routing_split`: two players on pads parted on the split test map, the screen in equal halves,
##   each with an offer rolled while away: each one's note over its own wizard, in its own view;
## - `pad_routing_pad_line`: the pad line while P2's pad is unplugged, how to go on in glyphs (the pad's
##   join and the keyboard's), and "P1 has the menu" under it (another seat pressed Start).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## How far past each room's door the parted wizards stand (as `shot_split_equal.gd`: far enough
## apart that one picture cannot hold them).
const FAR: float = 300.0

var _altar: Vector2 = Vector2.INF
var _at_altar: int = 0


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Feel", "Events", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	var events: EventBus = EventBus.of(root)
	events.connect("altar_placed", func(stands: bool, at: Vector2) -> void: _altar = at if stands else Vector2.INF)
	events.connect("altar_changed", func(seats: int) -> void: _at_altar = seats)
	input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var wizard := flow.call("get_wizard", 0) as Node2D
	# One player with an offer rolled while away: A opens it, said over the wizard.
	_away_offer(events, 0)
	await settle(30)
	var image: Image = await grab()
	save(image, "pad_routing_reward")
	save_crop(image, on_screen(Actor.place_of(wizard)) * _scale(image) + Vector2(0.0, -30.0), "pad_routing_reward_crop", Vector2i(90, 60), 3)
	events.emit_signal("rewards_waiting_changed", 0, [] as Array[Dictionary])
	await settle(20)
	# On the online altar: A plays online.
	if _altar == Vector2.INF:
		fail("the hub has no altar")
		return
	Actor.set_place_of(wizard, _altar + Vector2(0.0, 14.0))
	if not await wait_for(func() -> bool: return _at_altar & 1 != 0, 90):
		fail("the wizard is not on the altar")
		return
	await settle(30)
	image = await grab()
	save(image, "pad_routing_altar")
	save_crop(image, on_screen(Actor.place_of(wizard)) * _scale(image) + Vector2(0.0, -30.0), "pad_routing_altar_crop", Vector2i(90, 60), 3)
	await _pad_line()
	await _split(input, flow, feel, events)


## Two players on pads parted on the split test map, each with an offer rolled while away.
func _split(input: Node, flow: Node, feel: Node, events: EventBus) -> void:
	var registry: Node = root.get_node("Registry")
	feel.call("set_split_mode", SplitScreenSetting.EQUAL)
	var map: BiomeMap = BiomeMaps.split(registry)
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	var east: Vector2 = BiomeMaps.socket_point(registry, map, 2, RoomSocket.Facing.WEST)
	input.call("add_virtual_device", 1)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle(30)
	var apart: Array[Vector2] = [west - Vector2(FAR, 0.0), east + Vector2(FAR, 0.0)]
	for seat in 2:
		var wizard := flow.call("get_wizard", seat) as Node2D
		if wizard == null:
			fail("no wizard for seat %d" % seat)
			return
		Actor.set_place_of(wizard, apart[seat])
	await settle(150)
	var split: Object = feel.get("split_screen")
	var views: int = int((split.get("camera") as Object).get("views").get("count")) if split != null else 0
	if views != 2:
		fail("two players parted: %d views" % views)
		return
	for seat in 2:
		_away_offer(events, seat)
	await settle(40)
	await shot("pad_routing_split")


## The pad line while P2's pad is unplugged, and "P1 has the menu" under it.
func _pad_line() -> void:
	var hud: Node = root.get_node("Hud")
	var line: Control = hud.call("get_pad_line") as Control
	line.call("show_seats", 0b10)
	line.call("tell_menu_owner", 0)
	await settle(20)
	var image: Image = await grab()
	save_crop(image, Vector2(640.0, 96.0), "pad_routing_pad_line", Vector2i(240, 90), 2)
	line.call("show_seats", 0)
	await settle(20)


## An offer of seat `seat`'s rolled while it was away: it lies nowhere.
func _away_offer(events: EventBus, seat: int) -> void:
	var choices: Array[Dictionary] = [{"kind": &"coin", "id": &"coin", "count": 5, "name": "5 coins", "icon": null}]
	events.emit_signal("rewards_waiting_changed", seat, [{"offer": 90 + seat, "here": false, "lying": false, "choices": choices}] as Array[Dictionary])


## The grabbed image's pixels per screen pixel.
func _scale(image: Image) -> float:
	return float(image.get_width()) / root.get_visible_rect().size.x
