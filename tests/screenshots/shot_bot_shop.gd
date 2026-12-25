extends "res://tests/support/screenshot.gd"
## Screenshots of a bot shopping (run loop RL9b, docs/milestones/run-loop.md, "Bots keep up";
## bench/bots/bot_shop.gd), on the split test map (tests/support/biome_maps.gd) with a shop west of the
## start room and a Spellmerger east of it: a fighter bot with coins and a pair of cards walks to the
## shop and buys at an altar (bot_shop_buying, as its buy goes out, its hint over the item), then walks
## to the stone and merges its pair (bot_shop_merging, the merge look over the stone).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const WEST: int = 1
const EAST: int = 2
## Frames the bot is given for each errand (its walk there, and the answer).
const ERRAND_FRAMES: int = 1800

var input: Node
var flow: Node
var bot: BotScript


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Rewards", "Events", "Hud"]):
		return
	settle_frames = 30
	input = root.get_node("PlayerInput")
	flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"shop"
	map.room_kinds[EAST] = &"spellmerger"
	bot = BotScript.new()
	if not bot.join(0, BotScript.Mode.FIGHTER, input, flow):
		fail("the bot did not join")
		return
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	var cards: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	for stack: ItemStack in wizard.inventory.stacks_in(cards):
		wizard.inventory.take(cards, stack.id, stack.count, stack.level)
	wizard.inventory.add(ItemStack.card(&"homing", 2))
	wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 70))
	if not await wait_for(func() -> bool: return bot.shop.buys > 0, ERRAND_FRAMES):
		fail("the bot bought nothing")
		bot.leave()
		return
	await settle(6)
	await shot("bot_shop_buying")
	if not await wait_for(func() -> bool: return bot.shop.merges > 0, ERRAND_FRAMES):
		fail("the bot merged nothing")
		bot.leave()
		return
	await settle(8)
	await shot("bot_shop_merging")
	bot.leave()
	flow.call("stop_run")
	await create_timer(0.3).timeout
