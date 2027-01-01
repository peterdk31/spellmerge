extends RefCounted
## One chamber run of the build-steering bench, its choices alone (tests/bots/build_odds.gd): the rooms of a made map
## (build_maps.gd) walked from door to door in the game's own Rewards area (build_world.gd) by players who want builds
## (build_player.gd). `play` gives what came of it as a plain record.
##
## **Two players:** both take the best card, buy, reroll and merge for their build; one **steers** (through the door
## worth most to it), the other goes through any door. With more seats each has a build of its own and the door with the most
## votes is taken (a tie by whose turn it is); the record is seat 0's.

const Targets := preload("res://tests/bots/build_targets.gd")
const Player := preload("res://tests/bots/build_player.gd")
const World := preload("res://tests/bots/build_world.gd")
const Maps := preload("res://tests/bots/build_maps.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const DoorLean := preload("res://tests/bots/build_door_lean.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")

const DOOR_PURPOSE: StringName = &"bench_door"
const WISH_PURPOSE: StringName = &"bench_wish"
## Where a card came from, besides a room's kind (its chest's).
const SHOP: StringName = &"shop"
const ELITE: StringName = &"elite"
const NEVER: int = -1

var world: World = null
var maps: Maps = null


## What came of one run. Rooms are counted from 1, the first room past the start; a place from 1.
class Record:
	extends RefCounted
	var target: StringName = &""
	var steers: bool = false
	var seed_value: int = 0
	## By `Targets.Stage`: the room it was reached in (NEVER: not at all).
	var reached: PackedInt32Array = PackedInt32Array([0, NEVER, NEVER, NEVER])
	## By place: chests opened while the build was not great yet, and those with something for it.
	var chests: PackedInt32Array = PackedInt32Array()
	var useful: PackedInt32Array = PackedInt32Array()
	## Door choices between two rooms or more while the build was not great yet, and those with one clearly better.
	var choices: int = 0
	var clear: int = 0
	## By where it came from: the cards for the build taken there, and by kind of chest [opened, useful] (as `chests`).
	var sources: Dictionary[StringName, int] = {}
	var chest_kinds: Dictionary[StringName, PackedInt32Array] = {}
	## By card: the place it was first offered in (a chest, a shop, an elite's).
	var offered: Dictionary[StringName, int] = {}
	## What the build wanted and its starter had not, by kind of card; and the groups of its core it lacked, by the kind
	## of their first card.
	var wants: Dictionary[StringName, Array] = {}
	var lacks: Dictionary[StringName, Array] = {}
	## By place: the build's cards held at its end.
	var holds: Array[Array] = []
	## By place: the room it ended in.
	var ends: PackedInt32Array = PackedInt32Array()
	## By place: each kind of room its doors showed.
	var doors: Array[Dictionary] = []
	var merges: int = 0
	var coins_left: int = 0


func _init(of_world: World, of_maps: Maps) -> void:
	world = of_world
	maps = of_maps


## Plays seed `seed_value` with `targets`, one a seat (null: no map).
func play(seed_value: int, targets: Array[Targets.Target], steers: bool) -> Record:
	var plan: Maps.Plan = maps.plan_of(seed_value)
	if plan == null:
		return null
	var variant: Variants.Variant = maps.variant
	var map := (plan.map.copy() as ChamberMap) if variant.door_lean > 0.0 else plan.map
	var out := Record.new()
	out.target = targets[0].id
	out.steers = steers
	out.seed_value = seed_value
	var starters: Array[StarterBuild] = []
	for target: Targets.Target in targets:
		starters.append(maps.registry.call(&"get_resource", StarterBuild.FOLDER, target.starter) as StarterBuild)
	# A run's own dice; what the map's rolls and the elites' take is keyed apart, so both read the same seed.
	var sim: Sim = maps.sim_of(seed_value)
	world.begin(sim, starters, maps.definition.stat_changes_by(sim.unlocks) + variant.stats)
	_note_wants(targets[0], out)
	var room: int = 0
	var step: int = 0
	var place: int = 0
	var named: Dictionary[int, StringName] = {}
	var shown: Dictionary[StringName, int] = {}
	while true:
		if map.biome_of(room) + 1 > place:
			place = map.biome_of(room) + 1
			out.chests.append(0)
			out.useful.append(0)
			out.holds.append([])
			out.ends.append(step)
			out.doors.append({})
			shown.clear()
		_play_room(plan, map, room, place, targets, named.get(room, &""), out)
		out.ends[place - 1] = step
		var hand: Targets.Held = world.held(0)
		var stage: Targets.Stage = Targets.stage_of(targets[0], hand)
		for reached in range(Targets.Stage.ON_ITS_WAY, stage + 1):
			if out.reached[reached] == NEVER:
				out.reached[reached] = step
		out.holds[place - 1] = Array(hand.copies.keys()).filter(func(card: StringName) -> bool: return targets[0].supports.has(card) or targets[0].core.any(func(group: Array) -> bool: return group.has(card)))
		var ahead: PackedInt32Array = map.leads_to(room)
		if ahead.is_empty():
			break
		var level: ChamberRules = plan.levels[map.biome_of(ahead[0])]
		if variant.door_lean > 0.0 and map.biome_of(ahead[0]) == map.biome_of(room):
			DoorLean.draw(map, room, level, maps.content, maps.content.cards, world.party_cards(), variant.door_lean, shown, sim)
		named.clear()
		if variant.named:
			for to: int in ahead:
				named[to] = world.shown_card(to, _table(map.room_kinds[to]))
		for to: int in ahead:
			var at: Dictionary = out.doors[place - 1]
			at[map.room_kinds[to]] = int(at.get(map.room_kinds[to], 0)) + 1
		world.leave(room)
		room = _door(map, room, ahead, targets, steers, named, out, sim)
		step += 1
	out.coins_left = world.coins_of(0)
	return out


func _play_room(plan: Maps.Plan, map: ChamberMap, room: int, place: int, targets: Array[Targets.Target], named: StringName, out: Record) -> void:
	var kind: RoomKind = maps.content.kind(map.room_kinds[room])
	world.enter(room, map.room_templates[room], place)
	for fill: StringName in kind.special_fills():
		# A fountain and a slingshot bring a build nothing.
		if fill != RoomKind.FILL_SHOP and fill != RoomKind.FILL_MERGER:
			continue
		world.open(room, fill, _shelf_of(kind))
		for turn in targets.size():
			# Who comes first to the shared shelf goes round the seats.
			var seat: int = (room + turn) % targets.size()
			if fill == RoomKind.FILL_SHOP:
				_shop(room, place, seat, targets[seat], out)
			else:
				_merge(seat, targets[seat], out)
	var foes: Array[StringName] = map.enemies_of(room)
	if not foes.is_empty():
		world.fight(room, foes)
		var coins: int = maps.coins_of(plan, room)
		for seat in targets.size():
			if coins > 0:
				world.give(seat, ItemStack.of(ItemKinds.COIN, CoinBase.ID, coins))
		for stack: ItemStack in maps.spoils_of(plan, room):
			_take_spoils(stack, place, targets, out)
	# What the run's last boss leaves is not counted: there is no room left to build for.
	if map.is_end(room):
		return
	if kind.fill == RoomKind.FILL_TRICK:
		world.win_trick(room, _trick_table(kind))
	elif kind.rewards != &"":
		world.win(room, kind.rewards, kind.staff_pick)
	for seat in targets.size():
		_open_chests(kind, place, seat, targets[seat], _sure_card(room, kind, seat, targets[seat], named), out)


## The card the chest of `room` holds for `seat` whatever it rolled, by a what-if: the one its door showed (`named`),
## or the one the seat wishes for (empty: none).
func _sure_card(room: int, kind: RoomKind, seat: int, target: Targets.Target, named: StringName) -> StringName:
	if named != &"" or maps.variant.wish <= 0.0 or not World.is_of_cards(_table(kind.id)):
		return named
	if world.rewards.sim.chance(WISH_PURPOSE, room, seat) >= maps.variant.wish:
		return &""
	return Player.wished(target, world.held(seat), maps.content.cards)


## `seat` opens every offer of its own. `sure`: a card its chest holds whatever it rolled (`_sure_card`).
func _open_chests(kind: RoomKind, place: int, seat: int, target: Targets.Target, sure: StringName, out: Record) -> void:
	var table: RewardTable = _table(kind.id)
	if sure != &"":
		world.hold_shown(seat, world.shown_choice(table), sure)
	var waiting: Array[Dictionary] = world.offers(seat)
	for at in waiting.size():
		# The first is the room's chest, the second (a boss's) its staffs.
		var offer: Dictionary = waiting[at]
		var held: Targets.Held = world.held(seat)
		var best: Vector2 = Player.best_choice(target, held, offer["choices"], world.rerolls_of(seat))
		if seat == 0:
			_note_offered(offer["choices"], place, out)
			if at == 0 and out.reached[Targets.Stage.GREAT] == NEVER:
				_note_chest(kind.id, place, best.y > 0.0, out)
		while at == 0 and best.y <= 0.0 and world.rerolls_of(seat) > 0 and _rerolls_for(target, held, table, (offer["choices"] as Array).size()):
			var left: int = world.rerolls_of(seat)
			world.reroll(seat, int(offer["offer"]))
			if world.rerolls_of(seat) == left:
				push_error("build_run: a reroll was refused")
				break
			offer = world.offers(seat)[0]
			best = Player.best_choice(target, held, offer["choices"], world.rerolls_of(seat))
			if seat == 0:
				_note_offered(offer["choices"], place, out)
		world.pick(seat, int(offer["offer"]), int(best.x))
		if seat == 0 and best.y > 0.0:
			_note_source(kind.id, out)


func _rerolls_for(target: Targets.Target, held: Targets.Held, table: RewardTable, picks: int) -> bool:
	return Player.outlook(table, picks, maps.content.cards, Player.worths(target, held, maps.content.cards)).useful >= Player.REROLL_FROM


## What an elite left goes to the seat it is worth most to.
func _take_spoils(stack: ItemStack, place: int, targets: Array[Targets.Target], out: Record) -> void:
	if stack == null:
		return
	var cards: Array[StringName] = stack.cards if stack.kind == ItemKinds.STAFF else ([stack.id] as Array[StringName])
	var taker: int = 0
	var most: float = 0.0
	for seat in targets.size():
		var held: Targets.Held = world.held(seat)
		var value: float = 0.0
		for card: StringName in cards:
			value += Targets.worth(targets[seat], held, card) if card != &"" else 0.0
		if value > most:
			most = value
			taker = seat
	for card: StringName in cards:
		if card != &"" and not out.offered.has(card):
			out.offered[card] = place
	world.give(taker, stack)
	if taker == 0 and most > 0.0:
		_note_source(ELITE, out)


func _shop(room: int, place: int, seat: int, target: Targets.Target, out: Record) -> void:
	for reroll in Player.SHOP_REROLLS + 1:
		var shelf: Array[Dictionary] = world.shelf(room)
		# The shelf is everybody's: seat 0 sees what another's reroll brought.
		if seat == 0 or reroll > 0:
			_note_offered(shelf.map(func(item: Dictionary) -> Dictionary: return item["choice"]), place, out)
		while true:
			var spare: int = Player.MERGE_COINS * _pairs_wanted(seat, target).size()
			var item: Dictionary = Player.best_buy(target, world.held(seat), shelf, world.coins_of(seat), spare)
			if item.is_empty():
				break
			var before: int = world.coins_of(seat)
			world.buy(seat, item)
			if world.coins_of(seat) == before:
				push_error("build_run: a buy was refused")
				break
			shelf.erase(item)
			if seat == 0:
				_note_source(SHOP, out)
		var board: Dictionary = world.shop_sign(room)
		if reroll >= Player.SHOP_REROLLS or world.coins_of(seat) < int(board["price"]) + Player.SHOP_COINS + Player.MERGE_COINS * _pairs_wanted(seat, target).size():
			break
		world.buy(seat, board)


func _merge(seat: int, target: Targets.Target, out: Record) -> void:
	while true:
		var wanted: Array[Array] = _pairs_wanted(seat, target)
		if wanted.is_empty() or world.coins_of(seat) < Player.MERGE_COINS:
			return
		var before: int = world.coins_of(seat)
		world.merge(seat, wanted[0][0], wanted[0][1])
		if world.coins_of(seat) == before:
			push_error("build_run: a merge was refused")
			return
		if seat == 0:
			out.merges += 1


## The pairs `seat` would merge: two of a key not merged up yet.
func _pairs_wanted(seat: int, target: Targets.Target) -> Array[Array]:
	return world.pairs(seat).filter(func(pair: Array) -> bool: return target.keys.has(pair[0]) and int(pair[1]) < Targets.MERGED)


## The door the party goes through from `room`.
func _door(map: ChamberMap, room: int, ahead: PackedInt32Array, targets: Array[Targets.Target], steers: bool, named: Dictionary[int, StringName], out: Record, sim: Sim) -> int:
	if ahead.size() == 1:
		return ahead[0]
	var votes := PackedInt32Array()
	votes.resize(ahead.size())
	var first: int = 0
	var turn: int = room % targets.size()
	for step in targets.size():
		var seat: int = (turn + step) % targets.size()
		var doors: PackedFloat64Array = _worths_of(map, ahead, seat, targets[seat], named)
		if seat == 0 and out.reached[Targets.Stage.GREAT] == NEVER:
			out.choices += 1
			out.clear += 1 if Player.is_clear(doors) else 0
		var roll: float = sim.chance(DOOR_PURPOSE, room, seat)
		var pick: int = Player.best_door(doors, roll) if steers else mini(floori(roll * float(ahead.size())), ahead.size() - 1)
		votes[pick] += 1
		if step == 0:
			first = pick
	var won: int = first
	for at in votes.size():
		if votes[at] > votes[won]:
			won = at
	return ahead[won]


func _worths_of(map: ChamberMap, ahead: PackedInt32Array, seat: int, target: Targets.Target, named: Dictionary[int, StringName]) -> PackedFloat64Array:
	var held: Targets.Held = world.held(seat)
	var cards: RewardCards = maps.content.cards
	var worth: PackedFloat64Array = Player.worths(target, held, cards)
	var out := PackedFloat64Array()
	for to: int in ahead:
		var kind: RoomKind = maps.content.kind(map.room_kinds[to])
		var shop: bool = kind.fill == RoomKind.FILL_SHOP
		var table: RewardTable = maps.pool.table(maps.content.reward_table(_shelf_of(kind))) if shop else _table(kind.id)
		var picks: int = table.choices if table != null and table.choices > 0 else roundi(world.rewards.stat_of(seat, &"reward_choices"))
		if shop:
			picks = Player.shop_cards(table)
		var card: StringName = named.get(to, &"")
		out.append(Player.door_worth(kind, table, picks, cards, worth, world.coins_of(seat), _pairs_wanted(seat, target).size(), RewardsScript.SPOILS.most_a_room, Targets.worth(target, held, card) if card != &"" else -1.0))
	return out


## The table of the chest a room of `kind_id` leaves, as the pool has it (null: none).
func _table(kind_id: StringName) -> RewardTable:
	var kind: RoomKind = maps.content.kind(kind_id)
	var id: StringName = _trick_table(kind) if kind.fill == RoomKind.FILL_TRICK else kind.rewards
	return maps.pool.table(maps.content.reward_table(id)) if id != &"" else null


## The table a shop of `kind` sells from.
func _shelf_of(kind: RoomKind) -> StringName:
	return maps.variant.shelf if maps.variant.shelf != &"" else kind.shelf


## The chest of the Magician's tricks: all of them have the same.
func _trick_table(kind: RoomKind) -> StringName:
	return (maps.registry.call(&"get_resource", TrickBase.FOLDER, kind.tricks[0]) as TrickBase).rewards


func _note_wants(target: Targets.Target, out: Record) -> void:
	var held: Targets.Held = world.held(0)
	for card: StringName in target.cards():
		if not held.has(card):
			var kind: StringName = maps.content.cards.kind_of(card)
			out.wants[kind] = out.wants.get(kind, []) + [card]
	for group: Array in Targets.missing_core(target, held):
		var kind: StringName = maps.content.cards.kind_of(group[0])
		out.lacks[kind] = out.lacks.get(kind, []) + [group]


func _note_offered(views: Array, place: int, out: Record) -> void:
	for view: Dictionary in views:
		var cards: Array = [view["id"]] if StringName(view["kind"]) == ItemKinds.CARD else view.get("cards", [])
		for card: StringName in cards:
			if card != &"" and not out.offered.has(card):
				out.offered[card] = place


func _note_chest(kind: StringName, place: int, useful: bool, out: Record) -> void:
	out.chests[place - 1] += 1
	var row: PackedInt32Array = out.chest_kinds.get(kind, PackedInt32Array([0, 0]))
	row[0] += 1
	if useful:
		out.useful[place - 1] += 1
		row[1] += 1
	out.chest_kinds[kind] = row


func _note_source(source: StringName, out: Record) -> void:
	out.sources[source] = int(out.sources.get(source, 0)) + 1
