extends "res://tests/support/suite.gd"
## Tests for the beginner (bench/bots/novice.gd, its builder, its hub errand and its spending; tests/bots/README.md, "The
## beginner"): a card it finds goes where the builder finds nothing wrong, and through the HUD's own commands; a card that
## hurts nobody stays off its attack; a clearly better staff takes the attack's cards; which door, which reward, which staff
## it spares; its hands are late and unsure only as a beginner's; and what it buys with Runedust and Heartwood.

const NoviceScript := preload("res://bench/bots/novice.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const BuilderScript := preload("res://bench/bots/novice_builder.gd")
const ReaderBuilderScript := preload("res://bench/bots/reader_builder.gd")
const SearchBuilderScript := preload("res://bench/bots/search_builder.gd")
const NoviceHubScript := preload("res://bench/bots/novice_hub.gd")
const NoviceShopScript := preload("res://bench/bots/novice_shop.gd")
const SpendScript := preload("res://bench/bots/novice_spend.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const SPEND: Resource = preload("res://bench/bots/novice_spend.tres")
const BOSS_STAFFS: StaffRollRules = preload("res://content/staff_rolls/boss.tres")
const CURL: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")
const DT: float = 1.0 / 60.0

var _flow: FlowScript
var _bot: NoviceScript = null
var _wizard: Actor = null


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript


func after_each() -> void:
	if _bot != null:
		_bot.leave()
		_bot = null
	_wizard = null
	_flow.stop_run()
	root.get_node("PlayerInput").call("leave", 0)


## The beginner in a run's first room, a dash on one staff, a bolt on the other, and no card in its bag.
func _in_a_run() -> bool:
	_bot = NoviceScript.new()
	_bot.dice = 7
	check(_bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow), "the beginner takes seat 0")
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(_flow.start_biome(0, BiomeMaps.split(root.get_node("Registry")), fights), "the biome starts")
	_wizard = _flow.get_wizard(0) as Actor
	check(_wizard != null and _wizard.inventory != null, "its wizard stands")
	if _wizard == null or _wizard.inventory == null:
		return false
	for stack: ItemStack in _wizard.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		_wizard.inventory.take(ItemKinds.bag_of(ItemKinds.CARD), stack.id, stack.count)
	return true


## A staff of the boss's rolls, with every die at `die`.
static func _rolled(die: float) -> ItemStack:
	var dice := PackedFloat64Array()
	dice.resize(StaffRoll.DICE)
	dice.fill(die)
	return StaffRoll.roll(BOSS_STAFFS, dice, null, 3)


func test_a_found_card_goes_on_its_attack_by_the_huds_command() -> void:
	if not _in_a_run():
		return
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var attack: int = BuilderScript.attacker(_wizard.inventory)
	check(attack != Inventory.NO_STAFF, "it knows which staff attacks")
	var before: Array[StringName] = _wizard.inventory.cards_of(attack).duplicate()
	_wizard.inventory.add(ItemStack.of(ItemKinds.CARD, &"fire"))
	_bot.mode = BotScript.Mode.FIGHTER
	var tick: Node = root.get_node("Tick")
	for ticks in 30:
		tick.call("run", DT)
	check_equal(_wizard.inventory.count_of(bag, &"fire"), 0, "the card left the bag")
	check(_wizard.inventory.cards_of(attack).has(&"fire"), "and lies on the staff that attacks: %s, before %s" % [_wizard.inventory.cards_of(attack), before])
	check(BuilderScript.shown_of(_wizard.inventory, attack) > 0.0, "where nothing is wrong with it")
	check_equal(_bot.changes, {&"cards": 1} as Dictionary[StringName, int], "one change")


func test_its_builder_keeps_off_what_hurts_nobody_and_knows_when_it_is_done() -> void:
	if not _in_a_run():
		return
	var builder := BuilderScript.new()
	check(builder.next(_wizard.inventory).is_empty(), "a bag with no card asks for nothing")
	_wizard.inventory.add(ItemStack.of(ItemKinds.CARD, &"dash"))
	check(builder.next(_wizard.inventory).is_empty(), "a dash is no attack, and stays in the bag")


func test_a_search_lays_what_shows_more_and_leaves_what_does_not() -> void:
	if not _in_a_run():
		return
	var attack: int = BuilderScript.attacker(_wizard.inventory)
	var before: float = BuilderScript.shown_of(_wizard.inventory, attack)
	_wizard.inventory.add(ItemStack.card(&"hammer"))
	_wizard.inventory.add(ItemStack.card(&"dash"))
	var change: Dictionary = SearchBuilderScript.new().next(_wizard.inventory)
	check_equal(change.get("do", &""), &"cards", "it lays a card")
	var cards: Array[StringName] = change.get("cards", [] as Array[StringName])
	check(cards.has(&"hammer") and not cards.has(&"dash"), "the hammer, which hurts, and not the dash (%s)" % [cards])
	check(BuilderScript.judge(BuilderScript.view_of(_wizard.inventory, attack, cards, change["levels"]), _wizard.inventory.staff(attack).numbers()) > before, "its staff shows more than before")


func test_a_search_takes_the_card_that_raises_its_damage_and_a_beginner_the_rarer() -> void:
	if not _in_a_run():
		return
	var choices: Array[Dictionary] = [{"kind": ItemKinds.CARD, "id": &"dash", "count": 2, "level": 1, "tier": 2}, {"kind": ItemKinds.CARD, "id": &"plus_two", "count": 1, "level": 1, "tier": 0}]
	check_equal(_bot.order_of(choices)[0], 0, "a beginner goes by how rare it is")
	_bot.builder = ReaderBuilderScript.new()
	check_equal(_bot.order_of(choices)[0], 1, "one who reads the numbers by what it adds to its staff")
	check_equal(_bot.order_of([choices[0], {"kind": ItemKinds.CARD, "id": &"portal", "count": 1, "level": 1, "tier": 0}] as Array[Dictionary])[0], 0, "and by how rare it is where no number is better")
	_bot.builder = SearchBuilderScript.new()
	check_equal(_bot.order_of(choices)[0], 1, "one who builds well by what it does for its staff")


func test_a_clearly_better_staff_takes_the_attacks_cards() -> void:
	if not _in_a_run():
		return
	var attack: int = BuilderScript.attacker(_wizard.inventory)
	var better: ItemStack = _rolled(0.95)
	check(BuilderScript.score(better.numbers()) > BuilderScript.score(_wizard.inventory.staff(attack).numbers()) * BuilderScript.CLEARLY_BETTER, "a boss's staff is better than the starter's")
	_wizard.inventory.give_staffs([better] as Array[ItemStack])
	var change: Dictionary = BuilderScript.new().next(_wizard.inventory)
	check_equal(change.get("do", &""), &"equip", "it equips it")
	check_equal(change.get("hand", -1), _wizard.inventory.hand_of(attack), "on the attack's hand")


func test_a_view_with_something_wrong_is_judged_so() -> void:
	var numbers: StaffNumbers = ItemStack.of_staff(CURL).numbers()
	var cast: Dictionary = {"damage": 30.0, "mana": 10.0, "wind_up": 0.0, "delay": 1.0}
	var good: Dictionary = {"empty": false, "wasted": {}, "casts": [cast]}
	check(BuilderScript.judge(good, numbers) > 0.0, "a staff that casts shows its damage")
	check_equal(BuilderScript.judge({"empty": false, "wasted": {1: "no spell after it"}, "casts": [cast]}, numbers), -1.0, "a greyed card is wrong")
	check_equal(BuilderScript.judge({"empty": true, "wasted": {}, "casts": []}, numbers), -1.0, "an empty staff is no attack")
	var dear: Dictionary = cast.duplicate()
	dear["mana"] = numbers.max_mana + 1.0
	check_equal(BuilderScript.judge({"empty": false, "wasted": {}, "casts": [dear]}, numbers), -1.0, "nor is a round its pool cannot pay")


func test_a_card_put_in_and_one_put_in_anothers_place() -> void:
	var cards: Array[StringName] = [&"fire", &"", &"bolt"]
	var card: ItemStack = ItemStack.of(ItemKinds.CARD, &"zap")
	check_equal(BuilderScript.inserted(cards, PackedInt32Array([2, 1, 3]), 1, card), {"cards": [&"fire", &"zap", &"bolt"] as Array[StringName], "levels": PackedInt32Array([2, card.level, 3])}, "between the two, the gap closed")
	check_equal((BuilderScript.swapped(cards, PackedInt32Array([2, 1, 3]), 2, card)["cards"] as Array), [&"fire", &"", &"zap"] as Array[StringName], "in the bolt's place")


func test_which_door_it_takes() -> void:
	var signs: Array[StringName] = [&"chamber_cards", &"rest", &"challenge"]
	var gone: Dictionary[StringName, int] = {&"chamber_cards": 2, &"rest": 1}
	check_equal(NoviceScript.pick_door(signs, gone, false, false, 0.0), 2, "the sign it saw least")
	check_equal(NoviceScript.pick_door(signs, gone, true, false, 0.0), 1, "the mending one when hurt")
	check_equal(NoviceScript.pick_door([&"chamber_cards", &"shop", &"rest"] as Array[StringName], {&"rest": 5} as Dictionary[StringName, int], true, false, 0.0), 2, "the fountain before the shop then")
	check_equal(NoviceScript.pick_door([&"chamber_cards", &"shop"] as Array[StringName], {&"shop": 5} as Dictionary[StringName, int], true, false, 0.0), 1, "the shop where there is no fountain")
	check_equal(NoviceScript.pick_door([&"challenge", &"chamber_relic"] as Array[StringName], {} as Dictionary[StringName, int], true, false, 0.0), 1, "never the dangerous one then, if there is another")
	check_equal(NoviceScript.pick_door([&"send_home", &"challenge"] as Array[StringName], {} as Dictionary[StringName, int], false, false, 0.0), 1, "no Sendoff with nothing to send")
	check_equal(NoviceScript.pick_door([&"challenge", &"send_home"] as Array[StringName], {} as Dictionary[StringName, int], false, true, 0.0), 1, "the Sendoff with a staff to spare")
	check_equal(NoviceScript.pick_door([&"shop", &"shop"] as Array[StringName], {} as Dictionary[StringName, int], false, false, 0.99), 1, "one of two alike, by the roll")


func test_what_a_reward_looks_worth() -> void:
	var card: Dictionary = {"kind": ItemKinds.CARD, "tier": 1}
	var rare: Dictionary = {"kind": ItemKinds.CARD, "tier": 3}
	var potion: Dictionary = {"kind": ItemKinds.POTION}
	check(NoviceScript.worth_of(rare, 100.0, false) > NoviceScript.worth_of(card, 100.0, false), "the rarer card")
	check(NoviceScript.worth_of(potion, 100.0, true) > NoviceScript.worth_of(rare, 100.0, true), "a potion when hurt")
	check(NoviceScript.worth_of(potion, 100.0, false) < NoviceScript.worth_of(card, 100.0, false), "and not else")


func test_hurt_it_buys_the_potion_that_mends_most() -> void:
	if not _in_a_run():
		return
	var shop := _bot.shop as NoviceShopScript
	check(shop != null, "its own shopping")
	var items: Array[Dictionary] = []
	for ware: Array in [[ItemKinds.CARD, &"bolt", 8], [ItemKinds.POTION, &"small_healing", 3], [ItemKinds.POTION, &"healing", 6], [ItemKinds.POTION, &"large_healing", 11], [ItemKinds.POTION, &"vigor", 2]]:
		items.append({"number": items.size(), "altar": items.size(), "price": ware[2], "kind": ware[0], "id": ware[1]})
	var fits: Dictionary = {&"bolt": 1.0}
	check_equal(shop.ware_wanted(_wizard, items, 10, fits, true), 0, "whole, the card, and it saves no coins for later")
	_wizard.health.health = _wizard.health.max_health * 0.3
	check_equal(shop.ware_wanted(_wizard, items, 10, fits, true), 2, "hurt, the potion that mends most of those it can pay for")
	check_equal(shop.ware_wanted(_wizard, items, 20, fits, true), 3, "the large one with the coins for it")
	check_equal(shop.ware_wanted(_wizard, items, 1, fits, true), -1, "nothing it cannot pay for")


func test_it_breaks_a_caged_folks_cage() -> void:
	if _in_a_run():
		check(_strikes_a_cage(), "it walks to the cage and strikes it")


func test_an_offer_it_cannot_take_does_not_hold_it() -> void:
	if _in_a_run():
		_bot._waiting = [{"offer": 5, "choices": []}]
		check(_strikes_a_cage(), "it goes on with an offer left behind that nothing of fits")


## Whether it strikes a folk's cage that stands in its room, in fifteen seconds.
func _strikes_a_cage() -> bool:
	var rect: Rect2 = (_flow.biome as BiomeWorld).room_rect(_wizard.room)
	_flow.call("_stand_by_id", _flow.world, _wizard.room, FolkBase.cage_of(&"scribe"), RunProps.spot_in(rect), _flow.call("_actor_services"))
	var struck: Array[bool] = [false]
	var on_hit := func(caster: int, target: Node, _amount: float, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
		var prop := target as Actor
		if caster == _wizard.id and prop != null and prop.prop != null and FolkBase.is_cage(prop.prop.id):
			struck[0] = true
	var events: EventBus = EventBus.of(root)
	events.hit_landed.connect(on_hit)
	_bot.mode = BotScript.Mode.FIGHTER
	var tick: Node = root.get_node("Tick")
	for ticks in 900:
		if struck[0]:
			break
		tick.call("run", DT)
	events.hit_landed.disconnect(on_hit)
	return struck[0]


func test_the_staff_it_can_spare() -> void:
	if not _in_a_run():
		return
	_wizard.inventory.give_up(_wizard.inventory.hands()[0])
	check_equal(NoviceScript.spare_of(_wizard.inventory), Inventory.NO_STAFF, "its one staff is not for sending")
	_wizard.inventory.give_staffs([_rolled(0.9)] as Array[ItemStack])
	var spare: int = NoviceScript.spare_of(_wizard.inventory)
	check(spare != Inventory.NO_STAFF and spare != BuilderScript.attacker(_wizard.inventory), "a good one it does not attack with is")


func test_its_hands_are_late_and_steady_hands_are_not() -> void:
	var novice := NoviceScript.new()
	check(novice.clumsy and novice.profile.reaction > BotScript.PROFILE.reaction, "a beginner sees later than the good bot")
	check(novice.profile.dodge < BotScript.PROFILE.dodge, "and dodges less")
	novice.dice = 3
	var other := NoviceScript.new()
	other.dice = 3
	for tick in 200:
		novice._clock = tick
		other._clock = tick
		check(absf(novice._tremor()) <= NoviceScript.TREMOR, "its aim is off by no more than its tremor")
		check_equal(novice._tremor(), other._tremor(), "the same dice, the same hands")
	novice.steady()
	check(not novice.clumsy and novice.profile == BotScript.PROFILE, "the good bot's hands")


# --- The hub ------------------------------------------------------------------------------------


func test_it_buys_the_cheapest_of_every_place() -> void:
	var registry: Node = root.get_node("Registry")
	var spend := SPEND as SpendScript
	var meta := RunMeta.new()
	check(spend.pick(meta, registry).is_empty(), "nothing with no Runedust")
	meta.set_runedust(500)
	var bought: int = 0
	var last: int = 0
	while bought < 3:
		var next: Dictionary = spend.pick(meta, registry)
		check(not next.is_empty() and int(next["price"]) <= meta.runedust, "it can pay for what it picks")
		if next.is_empty():
			return
		for place: StringName in spend.order:
			if not SpendScript.stands(place, meta, registry):
				continue
			var there: Dictionary = spend.cheapest_at(place, meta, registry)
			check(there.is_empty() or int(there["price"]) >= int(next["price"]), "nothing at %s is cheaper" % place)
		check_equal(PlaceRow.find(registry, next["place"], next["row"]).apply(meta, 0), "", "and its row takes it")
		last = int(next["price"])
		bought += 1
	check(last > 0, "paid")


func test_it_buys_nothing_on_an_islet_that_is_not_raised() -> void:
	var registry: Node = root.get_node("Registry")
	var meta := RunMeta.new()
	check(SpendScript.stands(&"runekeeper", meta, registry), "the Runekeeper always stands")
	check(not SpendScript.stands(&"tome", meta, registry), "the tome waits for its Scribe")
	var only := SpendScript.new()
	only.order = [&"tome"] as Array[StringName]
	meta.set_runedust(100)
	check(only.pick(meta, registry).is_empty(), "so nothing is bought there")
	meta.add(RunMeta.ISLETS, &"scribe_islet")
	check_equal(only.pick(meta, registry).get("place", &""), &"tome", "until its islet is raised")


func test_heartwood_goes_on_the_best_staff_while_it_lasts() -> void:
	var registry: Node = root.get_node("Registry")
	var meta := RunMeta.new()
	check(SpendScript.next_growth(meta, registry).is_empty(), "nothing with no staff")
	meta.hang(KeptStaff.of(ItemStack.of_staff(CURL), 1))
	meta.hang(KeptStaff.of(_rolled(0.6), 2))
	check_equal(NoviceHubScript.best_of(meta.rack), 1, "the boss's staff looks better than the starter's")
	check(SpendScript.next_growth(meta, registry).is_empty(), "nothing with no Heartwood")
	meta.set_heartwood(60)
	var before: float = BuilderScript.score(meta.rack[1].numbers)
	for act in 50:
		var next: Dictionary = SpendScript.next_growth(meta, registry)
		if next.is_empty():
			break
		check_equal(int(next["arg"]), 1, "on the better one")
		check_equal(PlaceRow.find(registry, next["place"], next["row"]).apply(meta, int(next["arg"])), "", "the row takes the act")
	check(meta.heartwood < 20, "spent till nothing is cheap enough (%d left)" % meta.heartwood)
	check(BuilderScript.score(meta.rack[1].numbers) > before, "and it grew")
