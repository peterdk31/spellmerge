extends RefCounted
## The world the build-steering bench plays in (tests/bots/build_odds.gd): the game's own Rewards area (chests, shops,
## the Spellmerger, rerolls, purses) on real wizards, with no rooms and no foes round it (the wizard tests' fixture).
## It says to Rewards what Flow says in a run and answers with a player's commands; every roll and every rule is the
## area's own. What is chosen is no business of this file (build_player.gd).

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://tests/bots/build_rewards.gd")
const Targets := preload("res://tests/bots/build_targets.gd")
const RunScript := preload("res://gameplay/run/run.gd")

## Where a shop's items lie: STEP apart, farther than an altar reaches; its sign and the merger's stone.
const SHOP_STEP: float = 64.0
const SIGN_AT: Vector2 = Vector2(0.0, 512.0)
const STONE_AT: Vector2 = Vector2(0.0, 1024.0)
const NAMED_PURPOSE: StringName = &"bench_named"
const NAMED_CARD_PURPOSE: StringName = &"bench_named_card"

var registry: Node = null
var rewards: RewardsScript = null
var wizards: Array[Actor] = []
## What-if `simple` (build_variants.gd): the loot counts no fight.
var fresh_loot: bool = false
## What-if `works`: how strongly cards lean toward those that work with the party's (build_rewards.gd).
var works_lean: float = 0.0
var _builder: StaffBuilder = null
var _bench: ItemStack = null
var _fixture: Fixture = null
var _pool: ContentPool = null
## What each seat holds, counted once until something changes hands (null: count it again).
var _held: Array[Targets.Held] = []
var _pairs: Array[Variant] = []


func _init(root: Node, players: int) -> void:
	_fixture = Fixture.new(root)
	registry = _fixture.registry
	rewards = RewardsScript.new()
	rewards.events = _fixture.bus
	rewards.actors = _fixture.table
	rewards.projectiles = _fixture.projectiles
	rewards.spells = _fixture.spells
	rewards.registry = _fixture.registry
	_builder = RunScript.elite_builder(registry, ContentPool.whole(registry).cards())
	_bench = ItemStack.of_staff((registry.call(&"get_resource", StarterBuild.FOLDER, Targets.all()[0].starter) as StarterBuild).staffs.back().staff)
	root.add_child(rewards)
	for seat in players:
		wizards.append(_fixture.wizard(seat))
	_changed()


func free_all() -> void:
	rewards.free()
	_fixture.free_all()


## A run begins: every seat holds its starter of `starters` (rank 0, nothing bought in the hub) and an empty purse,
## under the run's stat changes `stats`.
func begin(sim: Sim, starters: Array[StarterBuild], stats: Array[StatChange]) -> void:
	_pool = sim.pool_of(registry)
	rewards.sim = sim
	rewards.begin_run()
	# After it: a run's start makes every member it does not know anew.
	rewards.works_lean = works_lean
	rewards.builder = _builder
	rewards.bench = _bench
	for seat in wizards.size():
		wizards[seat].inventory.wear_loadout(starters[seat].loadout(registry), registry)
	_fixture.bus.run_stats_ruled.emit(stats)
	_step()


## The party enters `room` (template `template`), in the run's `place`th place.
func enter(room: int, template: StringName, place: int) -> void:
	_fixture.bus.room_entered.emit(template, room)
	_fixture.bus.run_place_told.emit(room, place)


## A fight of `foes` begins in `room`. Its foes drop no card (most of a chamber run's rows: `ChamberRules.card_rows`).
func fight(room: int, foes: Array[StringName]) -> void:
	_fixture.bus.run_room_filled.emit(room, foes, 1.0, 0, 0, 0.0, [] as Array[StringName], [], 0.0)
	_fixture.bus.room_fight_begun.emit(room, PackedInt32Array(range(wizards.size())))
	if fresh_loot:
		rewards.loot._fights = 0


## `room` is won: its chest is due from `table`, and a boss's pick of staffs with `staffs`.
func win(room: int, table: StringName, staffs: bool) -> void:
	_fixture.bus.room_rewards_due.emit(room, table, PackedVector2Array())
	if staffs:
		_fixture.bus.room_staffs_due.emit(room, _nowhere())
	_step()


## The Magician's trick is over, won by everybody (its chest `table`).
func win_trick(room: int, table: StringName) -> void:
	_fixture.bus.trick_rewards_due.emit(room, table, RewardsScript.ALL_SEATS, PackedInt32Array([0, 0, 0, 0]), PackedVector2Array())
	_step()


## The offers of `seat` not picked yet, as its reward menu shows them (`Rewards.waiting_of`).
func offers(seat: int) -> Array[Dictionary]:
	return rewards.waiting_of(seat)


func pick(seat: int, offer: int, choice: int) -> void:
	_fixture.bus.reward_pick_requested.emit(seat, offer, choice)
	_step()


func reroll(seat: int, offer: int) -> void:
	_fixture.bus.reward_reroll_requested.emit(seat, offer)
	_step()


## `room` opens as the special room `fill` (a shop of `table`, a Spellmerger).
func open(room: int, fill: StringName, table: StringName) -> void:
	var spots := PackedVector2Array()
	if fill == RoomKind.FILL_SHOP:
		var count: int = 0
		for altar: ShelfAltar in _pool.table(registry.call(&"get_resource", &"rewards", table) as RewardTable).altars:
			count += altar.spots
		for at in count:
			spots.append(Vector2(SHOP_STEP * float(at), 0.0))
	_fixture.bus.special_room_opened.emit(room, fill, table, Rect2(), spots, SIGN_AT if fill == RoomKind.FILL_SHOP else STONE_AT)


## The items lying in the shop of `room` (`Rewards.shelf`).
func shelf(room: int) -> Array[Dictionary]:
	return rewards.shelf().filter(func(item: Dictionary) -> bool: return int(item["room"]) == room)


## The shop sign of `room`: its number, and what a reroll of the whole shop costs now.
func shop_sign(room: int) -> Dictionary:
	for board: Dictionary in rewards.signs():
		if int(board["room"]) == room:
			return board
	return {}


## `seat` walks to `item` (a shelf item's view, or a sign's) and buys it.
func buy(seat: int, item: Dictionary) -> void:
	wizards[seat].set_local_place(item["at"])
	_fixture.bus.shelf_buy_requested.emit(seat, int(item["number"]))
	_step()


func merge(seat: int, card: StringName, level: int) -> void:
	wizards[seat].set_local_place(STONE_AT)
	_fixture.bus.card_merge_requested.emit(seat, card, level)
	_step()


## `stack` lands in `seat`'s bags, as something picked up from the floor does.
func give(seat: int, stack: ItemStack) -> void:
	if stack != null:
		wizards[seat].inventory.add(stack.copy())
		_changed()


## The party leaves `room` for the next.
func leave(room: int) -> void:
	_fixture.bus.chamber_left.emit(room)


func coins_of(seat: int) -> int:
	return rewards.coins_of(seat)


func rerolls_of(seat: int) -> int:
	return wizards[seat].inventory.count_of(ItemKinds.bag_of(ItemKinds.REROLL), RerollBase.REWARD)


## What `seat` holds, on its staffs and in its bag.
func held(seat: int) -> Targets.Held:
	if _held[seat] == null:
		_held[seat] = _count_held(seat)
	return _held[seat]


func _count_held(seat: int) -> Targets.Held:
	var out := Targets.Held.new()
	var inventory: Inventory = wizards[seat].inventory
	for number: int in inventory.numbers():
		var cards: Array[StringName] = inventory.cards_of(number)
		var levels: PackedInt32Array = inventory.levels_of(number)
		for slot in cards.size():
			if cards[slot] != &"":
				out.add(cards[slot], 1, CardLevels.level_at(levels, slot))
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		out.add(stack.id, stack.count, stack.level)
	return out


## The cards and levels `seat` holds two copies of: [card, level] pairs.
func pairs(seat: int) -> Array[Array]:
	if _pairs[seat] == null:
		_pairs[seat] = _find_pairs(seat)
	return _pairs[seat]


func _find_pairs(seat: int) -> Array[Array]:
	var flat: Array = Merger.pairs_of(wizards[seat].inventory)
	var out: Array[Array] = []
	for at in range(0, flat.size(), 2):
		out.append([flat[at], flat[at + 1]])
	return out


## Every card the party holds, a copy each.
func party_cards() -> Array[StringName]:
	var out: Array[StringName] = []
	for seat in wizards.size():
		var hand: Targets.Held = held(seat)
		for card: StringName in hand.copies:
			for _copy in hand.copies[card]:
				out.append(card)
	return out


## What-if `named`: the card the door of `room`, whose chest is `table`'s, would show; empty for a chest that may
## hold something else than cards. Drawn as the chest would draw it now, with dice of its own.
func shown_card(room: int, table: RewardTable) -> StringName:
	if not is_of_cards(table):
		return &""
	var offer := RewardOffer.new()
	var cards: RewardCards = _pool.cards()
	var at: int = shown_choice(table)
	RewardRoll.fill(offer, table, at + 1, rewards.sim, room, 0, cards, NAMED_PURPOSE, NAMED_CARD_PURPOSE, [], rewards._chest_odds(cards, NAMED_PURPOSE))
	return offer.ids[at] if offer.size() > at else &""


## Whether a chest of `table` holds cards and nothing else.
static func is_of_cards(table: RewardTable) -> bool:
	return table != null and table.entries.all(func(line: RewardEntry) -> bool: return line.kind == ItemKinds.CARD)


## The choice of a chest its door shows: the first that its door does not promise already.
func shown_choice(table: RewardTable) -> int:
	return 1 if table.has_openers() else 0


## What-ifs `named` and `wish`: the newest offer of `seat` holds `card` as choice `choice`.
func hold_shown(seat: int, choice: int, card: StringName) -> void:
	var offer: RewardOffer = null
	for each: RewardOffer in rewards._offers:
		offer = each if each.seat == seat else offer
	if offer != null and choice < offer.size() and not offer.holds(ItemKinds.CARD, card):
		offer.replace(choice, ItemStack.card(card))


func _step() -> void:
	_fixture.frames.tick(Fixture.STEP)
	rewards.step(Fixture.STEP)
	_changed()


func _changed() -> void:
	_held.clear()
	_pairs.clear()
	_held.resize(wizards.size())
	_pairs.resize(wizards.size())


static func _nowhere() -> PackedVector2Array:
	return PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
