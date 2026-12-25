extends "res://tests/support/suite.gd"
## The developer menu's commands (the owner, 2026-12-09; hud/menus/dev/), on the real autoloads in the
## hub: `dev_give_requested` puts the item in the seat's wizard's bag (a card at its level, a rolled
## staff of a tier, a premade staff with its cards, coins in a heap), or at its feet when the bag is
## full, and only for that seat; `dev_spawn_requested` stands the enemy in front of the seat's wizard,
## spawning in and fighting, a boss with its bar and its intro; a recorded session using both plays
## back the same.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const CARDS: StringName = &"cards"
const STAFFS: StringName = &"staffs"

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var frames: Node
var registry: Node
## Each `item_drop_requested`, `boss_shown` and `boss_intro_opened` heard: [kind, actor].
var heard: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	heard.clear()
	events.connect("item_drop_requested", _on_drop)
	events.connect("boss_shown", _on_boss_shown)
	events.connect("boss_intro_opened", _on_intro)
	SessionRules.machine().boss_intros = 1


func after_each() -> void:
	events.disconnect("item_drop_requested", _on_drop)
	events.disconnect("boss_shown", _on_boss_shown)
	events.disconnect("boss_intro_opened", _on_intro)
	if frames.call(&"is_playing"):
		frames.call(&"stop_playing")
	frames.call(&"stop_recording")
	flow.stop_run()
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()
	tick.begin_run()


func _on_drop(actor: int, _stack: ItemStack) -> void:
	heard.append([&"drop", actor])


func _on_boss_shown(actor: int, _name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	heard.append([&"boss", actor])


func _on_intro(actor: int, _name: String, _lore: String, _intro: BossIntro, _page: int, _fresh: bool) -> void:
	heard.append([&"intro", actor])


func _of(kind: StringName) -> Array[Array]:
	var out: Array[Array] = []
	for entry: Array in heard:
		if entry[0] == kind:
			out.append(entry)
	return out


func _start(seats: Array) -> void:
	for seat: int in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", seats[0])
	_tick()


func _tick() -> void:
	flow.step(DT)


func _give(seat: int, kind: StringName, id: StringName, level: int = 1) -> void:
	events.call("apply_command", &"dev_give_requested", [seat, kind, id, level])


func _spawn(seat: int, id: StringName) -> void:
	events.call("apply_command", &"dev_spawn_requested", [seat, id])


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func test_a_card_is_given_at_its_level_into_the_seats_bag_only() -> void:
	_start([0, 1])
	var one: Actor = _wizard(0)
	var two: Actor = _wizard(1)
	var had: int = one.inventory.count_of(CARDS, &"bolt", 2)
	var other_had: int = two.inventory.count_of(CARDS, &"bolt", 2)
	_give(0, ItemKinds.CARD, &"bolt", 2)
	check_equal(one.inventory.count_of(CARDS, &"bolt", 2), had + 1, "one bolt at level 2 in seat 0's bag")
	check_equal(two.inventory.count_of(CARDS, &"bolt", 2), other_had, "seat 1's bag untouched")
	var top: int = one.inventory.count_of(CARDS, &"bolt", CardLevels.TOP)
	_give(0, ItemKinds.CARD, &"bolt", 9)
	check_equal(one.inventory.count_of(CARDS, &"bolt", CardLevels.TOP), top + 1, "a level past the top is the top")
	_give(0, ItemKinds.CARD, &"no_such_card", 1)
	_give(7, ItemKinds.CARD, &"bolt", 1)
	check(heard.is_empty(), "no content or no seat gives nothing and drops nothing")


func test_every_kind_of_item_reaches_its_bag() -> void:
	_start([0])
	var one: Actor = _wizard(0)
	var coins: int = one.inventory.count_of(&"currency", CoinBase.ID)
	_give(0, ItemKinds.COIN, CoinBase.ID)
	check_equal(one.inventory.count_of(&"currency", CoinBase.ID), coins + DevGifts.COIN_GIFT, "coins come in a heap")
	var keys: int = one.inventory.count_of(&"currency", KeyBase.ID)
	_give(0, ItemKinds.KEY, KeyBase.ID)
	check_equal(one.inventory.count_of(&"currency", KeyBase.ID), keys + 1, "a key")
	for kind: StringName in [ItemKinds.RELIC, ItemKinds.POTION, ItemKinds.SIGIL, ItemKinds.REROLL]:
		var folder: StringName = ItemKinds.content_of(kind)[0]
		var id: StringName = (registry.call(&"get_ids", folder) as Array[StringName])[0]
		var bag: StringName = ItemKinds.bag_of(kind)
		var before: int = one.inventory.count_of(bag, id)
		_give(0, kind, id)
		check_equal(one.inventory.count_of(bag, id), before + 1, "one %s %s in the %s bag" % [kind, id, bag])


func test_a_staff_is_given_premade_with_its_cards_or_rolled_by_its_tier() -> void:
	_start([0])
	var one: Actor = _wizard(0)
	var staffs: int = one.inventory.stacks_in(STAFFS).size()
	_give(0, ItemKinds.STAFF, &"twin_bolt")
	var bag: Array[ItemStack] = one.inventory.stacks_in(STAFFS)
	check_equal(bag.size(), staffs + 1, "a premade staff in the staff bag")
	if bag.size() > staffs:
		check(not bag.back().cards.is_empty(), "with its cards")
	_give(0, DevGifts.ROLLED, &"fabled")
	bag = one.inventory.stacks_in(STAFFS)
	check_equal(bag.size(), staffs + 2, "a rolled staff in the bag")
	if bag.size() > staffs + 1:
		check(bag.back().rolled != null, "rolled")
	check_equal((root.get_node("Rewards").get(&"dev_gifts") as DevGifts).rolls[0], 1, "its roll counted for the seat")
	_give(0, DevGifts.ROLLED, &"no_such_tier")
	check_equal(one.inventory.stacks_in(STAFFS).size(), staffs + 2, "no tier, no staff")


func test_a_full_bag_lays_the_gift_at_the_feet() -> void:
	_start([0])
	var one: Actor = _wizard(0)
	one.inventory.set_capacity(STAFFS, one.inventory.copies(STAFFS))
	_give(0, ItemKinds.STAFF, &"twin_bolt")
	check_equal(_of(&"drop"), [[&"drop", one.id]] as Array[Array], "laid at the wizard's feet")


func test_an_enemy_stands_in_front_of_the_wizard_and_fights() -> void:
	_start([0])
	var one: Actor = _wizard(0)
	one.aim = Vector2.RIGHT
	_tick()
	var before: int = flow._enemies.size()
	_spawn(0, &"training_dummy")
	_spawn(0, &"no_such_enemy")
	check_equal(flow._enemies.size(), before + 1, "one enemy stood, none for an id with none")
	var body := flow._enemies.back() as Actor
	check(body != null and body.data.id == &"training_dummy", "the asked enemy")
	if body == null:
		return
	var at: Vector2 = body.local_place() - one.local_place()
	check(at.x > 20.0 and absf(at.y) < at.x, "in front of the wizard along its aim: %s" % at)
	check(body.is_spawning(), "spawning in as a fight's spawn does")


func test_a_boss_shows_its_bar_and_opens_its_intro() -> void:
	_start([0])
	_spawn(0, &"old_broom")
	for i in 3:
		_tick()
	var body := flow._enemies.back() as Actor
	check(body != null and body.data.id == &"old_broom", "the boss stood")
	# Stood in front of a wizard, it wakes at once and heaves itself up first (`EnemyBase.entrance`).
	check(body.is_spawning() and _of(&"boss").is_empty(), "no bar while it comes in")
	for i in roundi(body.data.entrance.seconds / DT) + 5:
		tick.run(DT)
	check_equal(_of(&"boss").size(), 1, "its bar shown (boss_shown)")
	check_equal(_of(&"intro").size(), 1, "its intro opened")
	check(flow.boss_intro.opened, "the game stopped for it")


func test_a_session_using_the_menu_plays_back_the_same() -> void:
	input.add_virtual_device(0)
	await physics_frame
	var recorded := Desync.new()
	frames.call("record", &"hub_requested", 0, 7)
	for i in 50:
		await physics_frame
		recorded.capture(tick.state_areas())
		if i == 5:
			events.emit_signal("dev_give_requested", 0, DevGifts.ROLLED, &"rare", 1)
			events.emit_signal("dev_give_requested", 0, ItemKinds.CARD, &"bolt", 3)
		if i == 10:
			events.emit_signal("dev_spawn_requested", 0, &"ember_imp")
	var replay: Replay = frames.call("stop_recording") as Replay
	flow.stop_run()
	var played := Desync.new()
	check(bool(frames.call("play", replay)), "it plays")
	for i in replay.tick_count():
		await physics_frame
		played.capture(tick.state_areas())
	var parting: int = Desync.first_parting(recorded, played)
	check(parting < 0, "the same state at every tick: %s" % (Desync.compare(recorded, played) if parting >= 0 else ""))
