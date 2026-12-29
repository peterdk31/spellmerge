extends RefCounted
## What a run gives, by where it comes from and by place (tests/bots/playtest.gd `--measure`): the staffs,
## the cards and the coins, so a change of a drop or a table can be read as what a player finds over a whole
## run. It hears the game's events and changes nothing.
##
## - **A place** is counted as the party enters them (the first is 1), a pocket world as the place it opened from.
## - **What lies there for the party** (first come): `staff_foes` and `cards_foe_staffs`, the rolled staffs dying
##   foes left and the cards on them; `card_foes`, a card on its own a dying foe left (a fight's drops, and an
##   elite's); `elites`, how many fell.
## - **What each seat took itself**: `staff_<room kind>`, `card_<room kind>` out of a chest (its room's kind:
##   `chamber_staff`, `boss`, ...), `staff_bought`, `card_bought`; `staff_offered`, its chests with a staff to pick.
## - **Coins** each seat's stack gained: `coins_chests`, `coins_sold`, and `coins_foes`, all the rest.
## Every count is the party's; a table divides by the players.

const SEATS: int = 4

## By place (from 0): each count by its name.
var places: Array[Dictionary] = []

var _map: BiomeMap = null
var _seat_of: Callable
## By seat: its last room (never a bridge), its coins at the last step, and what of a gain since is told already.
var _room: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _coins: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _told: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The biomes in the order entered.
var _entered: Array[int] = []


## Hear `events`; `seats` maps an actor to its seat, below 0 for a foe.
func hear(events: EventBus, seats: Callable) -> void:
	_seat_of = seats
	events.run_biome_chosen.connect(_on_map)
	events.enemy_died.connect(_on_enemy_died)
	events.item_drop_requested.connect(_on_item_drop)
	events.loot_drop_requested.connect(func(_stack: ItemStack, _at: Vector2, _of: int) -> void: _add(&"card_foes"))
	events.reward_rolled.connect(_on_rolled)
	events.reward_taken.connect(_on_taken)
	events.item_picked_up.connect(_on_picked_up)
	events.card_sold.connect(_on_sold)
	events.coins_spent.connect(func(seat: int, coins: int) -> void: _tell(seat, -coins))


## A tick passed: `rooms` as `run_measures.gd`'s step has it, `coins` each seat's stack.
func step(rooms: PackedInt32Array, coins: PackedInt32Array) -> void:
	if _map == null:
		return
	for seat in mini(rooms.size(), SEATS):
		var room: int = rooms[seat]
		if room >= 0 and room < _map.rooms():
			_room[seat] = room
			var biome: int = _map.biome_of(room)
			if biome < _map.world_biomes() and not _entered.has(biome):
				_entered.append(biome)
				places.append({})
		if seat < coins.size():
			if _coins[seat] >= 0 and coins[seat] - _coins[seat] - _told[seat] > 0:
				_add(&"coins_foes", coins[seat] - _coins[seat] - _told[seat])
			_coins[seat] = coins[seat]
			_told[seat] = 0


func _on_map(map: RefCounted) -> void:
	_map = map as BiomeMap
	places.clear()
	_entered.clear()
	_room.fill(-1)
	_coins.fill(-1)
	_told.fill(0)


func _add(what: StringName, count: int = 1) -> void:
	if not places.is_empty():
		var at: Dictionary = places.back()
		at[what] = int(at.get(what, 0)) + count


## `coins` of seat `seat`'s next gain are told of already (below 0: spent, so a gain in the same tick shows).
func _tell(seat: int, coins: int) -> void:
	if seat >= 0 and seat < SEATS:
		_told[seat] += coins


func _kind_at(seat: int) -> StringName:
	var room: int = _room[seat] if seat >= 0 and seat < SEATS else -1
	return _map.room_kinds[room] if _map != null and room >= 0 and room < _map.room_kinds.size() else &"none"


func _on_enemy_died(_killer: int, enemy: Node, _at: Vector2, _shot: int) -> void:
	var body := enemy as Actor
	if body != null and body.is_elite():
		_add(&"elites")


func _on_item_drop(actor: int, stack: ItemStack) -> void:
	if int(_seat_of.call(actor)) >= 0 or stack == null:
		return
	if stack.staff != null:
		_add(&"staff_foes")
		_add(&"cards_foe_staffs", stack.cards.size() - stack.cards.count(&""))


func _on_rolled(_seat: int, _offer: int, choices: Array[Dictionary], _here: bool) -> void:
	for choice: Dictionary in choices:
		if StringName(choice["kind"]) == ItemKinds.STAFF:
			_add(&"staff_offered")
			return


func _on_taken(seat: int, _offer: int, _choice: int, reward: Dictionary) -> void:
	var kind := StringName(reward["kind"])
	var count: int = int(reward.get("count", 1))
	if kind == ItemKinds.STAFF:
		_add(StringName("staff_%s" % _kind_at(seat)))
	elif kind == ItemKinds.CARD:
		_add(StringName("card_%s" % _kind_at(seat)), count)
	elif kind == ItemKinds.COIN:
		_add(&"coins_chests", count)
		_tell(seat, count)


func _on_picked_up(actor: int, kind: StringName, _id: StringName, _at: Vector2) -> void:
	var seat: int = int(_seat_of.call(actor))
	if seat < 0 or _kind_at(seat) != RoomKind.FILL_SHOP:
		return
	if kind == ItemKinds.STAFF:
		_add(&"staff_bought")
	elif kind == ItemKinds.CARD:
		_add(&"card_bought")


func _on_sold(seat: int, _card: StringName, coins: int) -> void:
	_add(&"coins_sold", coins)
	_tell(seat, coins)
