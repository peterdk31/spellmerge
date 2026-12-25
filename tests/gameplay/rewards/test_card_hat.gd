extends "res://tests/support/suite.gd"
## The Magician's hat in his card trick (docs/milestones/magician.md, "A card in the hat"; gameplay/rewards/card_hat.gd):
## the board of a card is true for it and says the same as is given, each of its six as likely; a card is given
## from the bag, once a seat, at the hat; what may be given is said, and again after a restore.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const CARDS: StringName = &"cards"
const ROOM: int = 5
## The zone's middle, so that the wizards at the world's start stand at its hat; a place away from it.
const MIDDLE: Vector2 = Vector2(-52.0, -36.0)
const FAR: Vector2 = Vector2(-400, 0)
const Way := TrickLook.Way

var _world: Fixture
var _rewards: RewardsScript
var _given: Array = []
var _refused: Array = []
var _near: Dictionary = {}


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(3)
	root.add_child(_rewards)
	_given.clear()
	_refused.clear()
	_near.clear()
	_world.bus.card_given.connect(func(player: int, room: int, card: StringName, level: int, way: int, got: StringName, got_level: int, count: int, _at: Vector2) -> void: _given.append([player, room, card, level, way, got, got_level, count]))
	_world.bus.card_give_refused.connect(func(player: int, reason: StringName) -> void: _refused.append([player, reason]))
	_world.bus.card_hat_near_changed.connect(func(player: int, near: bool, _at: Vector2, cards: Array[Dictionary]) -> void: _near[player] = [near, cards])


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


func _open_hat(seats: int = 15) -> void:
	_world.bus.card_hat_told.emit(ROOM, MIDDLE, seats)


## `seat`'s wizard at the hat with nothing in its card bag but `cards`.
func _holder(seat: int, cards: Array[ItemStack]) -> Actor:
	var body: Actor = _world.wizard(seat, MIDDLE + TrickLook.HAT_AREA.get_center())
	for stack: ItemStack in body.inventory.stacks_in(CARDS):
		body.inventory.take(CARDS, stack.id, stack.count, stack.level)
	for card in cards:
		body.inventory.add(card)
	return body


func _give(seat: int, card: StringName, level: int = 1) -> void:
	_world.bus.card_give_requested.emit(seat, card, level)
	_tick()


func _board(card: StringName, level: int, seat: int = 0) -> Array[ItemStack]:
	return _rewards._board_of(seat, card, level)


func _tier(card: StringName) -> int:
	return LootTier.of_item(ItemKinds.CARD, card, _world.registry, _world.spells)


func test_the_board_is_true_for_every_card() -> void:
	_open_hat()
	for id: StringName in _rewards._cards().ids:
		for level in range(CardLevels.FIRST, CardLevels.TOP + 1):
			var board: Array[ItemStack] = _board(id, level)
			check_equal(board.size(), TrickLook.WAYS, "six pictures")
			check(board[Way.RABBIT] == null, "the rabbit gives nothing")
			for way: int in [Way.OTHER, Way.OTHER_TOO]:
				check_equal(_tier(board[way].id), _tier(id), "%s: the same rarity" % id)
				check_equal(board[way].level, level, "and level")
			check(board[Way.OTHER].id != board[Way.OTHER_TOO].id or board[Way.OTHER].id == id, "%s: two different ones" % id)
			var rarer: ItemStack = board[Way.RARER]
			check(rarer.id == id or _tier(rarer.id) == mini(_tier(id) + 1, LootTier.FABLED), "%s: one rarer, or another fabled" % id)
			check_equal(rarer.level, level, "at its level")
			check_equal([board[Way.TWICE].id, board[Way.TWICE].level, board[Way.TWICE].count], [id, level, 2], "and a copy")
			var up: Array = [id, level + 1, 1] if level < CardLevels.TOP else [id, level, 2]
			check_equal([board[Way.LEVEL_UP].id, board[Way.LEVEL_UP].level, board[Way.LEVEL_UP].count], up, "a level up, or twice at the top")


func test_with_nothing_else_unlocked_the_card_comes_back() -> void:
	_open_hat()
	var all: RewardCards = _rewards._cards()
	var only: RewardCards = RewardCards.gather([all.cards[all.ids.find(&"bolt")]] as Array[Resource])
	var board: Array[ItemStack] = _rewards.card_hat.board_of(0, &"bolt", _tier(&"bolt"), 1, only, Sim.seeded(1))
	for way: int in [Way.OTHER, Way.OTHER_TOO, Way.RARER]:
		check_equal([board[way].id, board[way].level, board[way].count], [&"bolt", 1, 1], "its own card")


func test_each_of_the_six_is_as_likely() -> void:
	var sim: Sim = Sim.seeded(11)
	var hat := CardHat.new()
	hat.open(ROOM, MIDDLE, 15)
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for at in 6000:
		hat.given = at
		counts[hat.roll(at % 4, sim)] += 1
	for way in TrickLook.WAYS:
		check(absi(counts[way] - 1000) < 130, "picture %d: %d of 6000" % [way, counts[way]])


func test_a_card_given_is_gone_and_its_boards_thing_comes() -> void:
	var body: Actor = _holder(0, [ItemStack.card(&"bolt", 2, 2)] as Array[ItemStack])
	var ways: Dictionary = {}
	for turn in 40:
		_open_hat()
		_rewards.card_hat.given = turn
		for stack: ItemStack in body.inventory.stacks_in(CARDS):
			body.inventory.take(CARDS, stack.id, stack.count, stack.level)
		body.inventory.add(ItemStack.card(&"bolt", 2, 2))
		_tick()
		var shown: Array = _near[0][1][0]["board"]
		_given.clear()
		_give(0, &"bolt", 2)
		check_equal(_given.size(), 1, "given")
		var way: int = _given[0][4]
		ways[way] = true
		var out: Dictionary = shown[way]
		check_equal([_given[0][5], _given[0][6], _given[0][7]], [out.get("id", &""), out.get("level", 0), out.get("count", 0)], "what the board said")
		var left: int = 0
		for stack: ItemStack in body.inventory.stacks_in(CARDS):
			left += stack.count
		check_equal(left, 1 + int(out.get("count", 0)), "one of the two gone, and that came")
	check_equal(ways.size(), TrickLook.WAYS, "every picture came in 40")


func test_a_give_is_refused_and_changes_nothing() -> void:
	var body: Actor = _holder(0, [ItemStack.card(&"bolt")] as Array[ItemStack])
	_give(0, &"bolt")
	check_equal(_refused, [[0, CardHat.REFUSED_REACH]], "no hat")
	_open_hat(2)
	_give(0, &"bolt")
	check_equal(_refused.size(), 2, "its turn had")
	_open_hat()
	_give(0, &"bolt", 2)
	_give(0, &"leap")
	_give(0, &"", 1)
	check_equal(_refused.slice(2), [[0, CardHat.REFUSED_NO_CARD], [0, CardHat.REFUSED_NO_CARD], [0, CardHat.REFUSED_NO_CARD]], "no such card in the bag")
	body.set_place(FAR)
	_tick()
	_give(0, &"bolt")
	check_equal(_refused[-1], [0, CardHat.REFUSED_REACH], "away from the hat")
	check_equal(body.inventory.count_of(CARDS, &"bolt", 1), 1, "it still has it")
	check_equal(_given.size(), 0, "nothing given")


## Only what is in the bag: never a card on a staff.
func test_a_card_on_a_staff_is_never_taken() -> void:
	var body: Actor = _holder(0, [] as Array[ItemStack])
	var number: int = body.inventory.numbers()[0]
	body.inventory.set_cards(number, [&"bolt"] as Array[StringName])
	_open_hat()
	_give(0, &"bolt")
	check_equal(_refused, [[0, CardHat.REFUSED_NO_CARD]], "refused")


func test_what_may_be_given_is_said_and_again_after_a_restore() -> void:
	var body: Actor = _holder(0, [ItemStack.card(&"bolt"), ItemStack.card(&"leap", 1, 2)] as Array[ItemStack])
	_open_hat()
	_tick()
	check(_near[0][0], "at the hat")
	check_equal(_near[0][1].size(), 2, "both cards")
	check_equal(_near[0][1][0]["board"].size(), TrickLook.WAYS, "each with its board")
	check_equal(_near[0][1][0]["board"][Way.RABBIT], {}, "the rabbit: nothing")
	_near.clear()
	_tick()
	check(not _near.has(0), "said once")
	_rewards.rebuild_derived()
	_tick()
	check(_near.has(0) and _near[0][0], "said again")
	_give(0, &"bolt")
	check(not _near[0][0], "its turn had: no longer")
	_open_hat()
	_tick()
	check(_near[0][0], "another turn")
	body.set_place(FAR)
	_tick()
	check(not _near[0][0], "walked away")
