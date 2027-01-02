extends "res://bench/bots/bot.gd"
## The beginner (docs/milestones/first-playthrough.md; tests/bots/README.md, "The beginner"): a bot as an ordinary person in
## their first hours plays, where bench/bots/bot.gd is a good player who never touches their staffs. Bot code, never the
## game's: it fills its seat's frame and sends the HUD's commands, as that one does, and does nothing else.
##
## **Its hands** (`clumsy`): the same brain with slower, less certain numbers (`novice_profile.tres`: what it says is late, a
## dodge sometimes missed, a rest after a cast), and then hands between it and the stick (`send`): what it wants arrives
## LAG ticks late in a fight, the aim wanders (TREMOR), and every few seconds it stands still and only casts (STILL_SHARE).
## **Its head** (`builds`): what it finds goes on its staffs (`novice_builder.gd`), a good while spent at each change; it
## drinks when hurt, buys a potion then (`novice_shop.gd`), goes through the door whose sign it saw least, or a mending one
## when hurt, and takes the rarer card.
## At a Sendoff it sends home a staff it can spare, and it breaks a caged folk's cage. In the hub it takes its best staff off the rack (`novice_hub.gd`); what it
## buys there is the bench's to send (`novice_spend.gd`), as for the other bot.
##
## What is random is drawn from its own `dice` by what it is about, so a run repeats and the game's dice are untouched.

const BuilderScript := preload("res://bench/bots/novice_builder.gd")
const NoviceHubScript := preload("res://bench/bots/novice_hub.gd")
const NoviceShopScript := preload("res://bench/bots/novice_shop.gd")
const NOVICE: AIProfile = preload("res://bench/bots/novice_profile.tres")

## Ticks its hands are behind its head in a fight. With the brain's own `reaction` what it sees takes 0.3 to 0.4 seconds to
## show on the stick, as most people's does who do not yet know what is coming.
const LAG: int = 4
## How far its aim wanders off, in radians, and how many ticks it takes from one error to the next.
const TREMOR: float = 0.1
const TREMOR_TICKS: int = 24
## A fight is cut in spells of STILL_TICKS, and in this share of them it stands still.
const STILL_TICKS: int = 40
const STILL_SHARE: float = 0.08
## How far ahead of its feet it sees a hole's edge (pixels).
const EDGE: float = 14.0
## Ticks it stands over one change to a staff, and over a chest's choices before it takes one.
const BUILD_TICKS: int = 240
const READ_TICKS: int = 120
## It drinks below this share of its health in a fight, and below the other out of one; looked at every DRINK_TICKS.
const DRINK_IN_FIGHT: float = 0.35
const DRINK_BETWEEN: float = NoviceShopScript.HURT
const DRINK_TICKS: int = 30
## Below this share of its health it goes through a mending door when there is one.
const HURT: float = 0.5
const MENDING: Array[StringName] = [&"rest", &"fountain"]
## Where it may buy a potion: the next best when hurt.
const SHOP: StringName = &"shop"
## The worst a door can be to one that is hurt.
const DANGER: Array[StringName] = [&"challenge", &"rune_hollow"]
const SENDOFF: StringName = &"send_home"
## How near a slingshot it goes, inside its reach.
const SLING_REACH: float = 46.0
## How near a caged folk it goes to strike the cage, and how long it tries at the most.
const CAGE_REACH: float = 44.0
const CAGE_TICKS: int = 900
## Changes of staffs it makes in one room at the most, should one ever undo another.
const CHANGES_A_ROOM: int = 24
## What the plainest card of a chest is worth beside its other things (`worth_of`).
const CARD_WORTH: float = 4.0

## Whether its hands are a beginner's, and whether it puts what it finds on its staffs: with one of them off it is half the
## good bot, to tell which of the two a result is from.
var clumsy: bool = true
var builds: bool = true
## Its own dice.
var dice: int = 0:
	set(value):
		dice = value
		brain_seed = value
		builder.dice = value
var builder: BuilderScript = BuilderScript.new()
## What it did, for the bench: changes to its staffs by kind, potions drunk, staffs sent home, seconds spent at its staffs.
var changes: Dictionary[StringName, int] = {}
var drinks: int = 0
var sent_home: int = 0
## The doors it chose between, a list of signs each, and the one it took last.
var doors_seen: Array[Array] = []
## The pegs taken along are its hub's; whether it takes one at all.
var takes_kept: bool = true

var _clock: int = 0
## What its head wanted in the last LAG ticks: the walks and the aims, a ring.
var _moves: PackedVector2Array = PackedVector2Array()
var _aims: PackedVector2Array = PackedVector2Array()
## The signs it went through, by kind, and the door it is on its way to (by room).
var _gone_through: Dictionary[StringName, int] = {}
var _door: int = -1
var _door_room: int = -1
## Ticks left at its staffs, and what it held when it last found nothing to change.
var _busy: int = 0
var _settled_with: int = 0
var _build_room: int = -1
var _built_here: int = 0
## Ticks the offer it reads has been open.
var _reading: int = 0
var _slung: Dictionary[int, bool] = {}
## The caged folk of the room it looked in last, and the ticks it has spent on it.
var _cage: Actor = null
var _cage_room: int = -1
var _cage_ticks: int = 0
## The rack as last told (`rack_told`'s arguments), for an errand planned since; empty: not told yet. Values, never a lambda
## kept: one that names this bot would hold it for ever.
var _rack_told: Array = []


func _init() -> void:
	profile = NOVICE
	shop = NoviceShopScript.new()
	_moves.resize(LAG)
	_aims.resize(LAG)


## Its hands a good player's: the other bot's numbers, nothing late.
func steady() -> void:
	clumsy = false
	profile = PROFILE


func plan_hub(team: int, starter: bool, pick: StringName = &"") -> void:
	super.plan_hub(team, starter, pick)
	_forget_run()


func new_errand() -> HubScript:
	var errand := NoviceHubScript.new()
	errand.takes_kept = takes_kept
	_show_rack(errand)
	return errand


func use_events(events: EventBus) -> void:
	super.use_events(events)
	if events != null and not events.is_connected(&"rack_told", _on_rack_told):
		events.connect(&"rack_told", _on_rack_told)
		events.connect(&"folk_freed", _on_folk_freed)


func fill_frame(frame: InputFrame, delta: float) -> void:
	_clock += 1
	super.fill_frame(frame, delta)
	if mode == Mode.FIGHTER and _clock % DRINK_TICKS == 0:
		_drink()


# --- Its hands ------------------------------------------------------------------------------------

func send(wanted: ActorIntent) -> void:
	if not clumsy or brain.target == null:
		# Out of a fight it walks as well as anyone; what it wanted in the last one is forgotten.
		_moves.fill(wanted.move)
		_aims.fill(wanted.aim)
		super.send(wanted)
		return
	var at: int = _clock % LAG
	var move: Vector2 = _moves[at]
	var aim: Vector2 = _aims[at]
	_moves[at] = wanted.move
	_aims[at] = wanted.aim
	if _steps_off(move):
		# A hole's edge is seen all the time, not as it comes: late hands do not walk it off one.
		move = Vector2.ZERO if _steps_off(wanted.move) else wanted.move
	wanted.move = Vector2.ZERO if _stands_still() else move
	wanted.aim = aim.rotated(_tremor()) if aim != Vector2.ZERO else aim
	super.send(wanted)


## Whether walking `way` takes it over a hole's edge next.
func _steps_off(way: Vector2) -> bool:
	return way != Vector2.ZERO and brain.actor.would_fall_at(brain.actor.place() + way.normalized() * EDGE)


func _stands_still() -> bool:
	@warning_ignore("integer_division")
	return _roll(&"still", _clock / STILL_TICKS) < STILL_SHARE


## How far off its aim is now: from one error to the next, smoothly.
func _tremor() -> float:
	@warning_ignore("integer_division")
	var at: int = _clock / TREMOR_TICKS
	var along: float = float(_clock % TREMOR_TICKS) / TREMOR_TICKS
	return lerpf(_roll(&"aim", at), _roll(&"aim", at + 1), along) * 2.0 * TREMOR - TREMOR


## 0 to 1 from its own dice, always the same for `what` and `count`.
func _roll(what: StringName, count: int) -> float:
	return float(posmod(hash([dice, player, what, count]), 10007)) / 10007.0


# --- Its head: what it takes ----------------------------------------------------------------------

func pick_reward() -> void:
	if _waiting.is_empty():
		_reading = 0
		return
	_reading += 1
	if _reading < READ_TICKS:
		return
	super.pick_reward()
	if _reading >= READ_TICKS + MENU_RETRY:
		_reading = 0


## The choices by what a beginner sees of them (`worth_of`), the first of two alike first.
func order_of(choices: Array) -> PackedInt32Array:
	var worth := PackedFloat32Array()
	var hurt: bool = _health() < HURT
	var wizard: Actor = _wizard_of(player)
	var held: float = 0.0
	if wizard != null and wizard.inventory != null:
		for number: int in wizard.inventory.numbers():
			held = maxf(held, BuilderScript.score(wizard.inventory.staff(number).numbers()))
	for at in choices.size():
		var view: Dictionary = choices[at]
		if view.get("kind", &"") == ItemKinds.CARD and wizard != null and wizard.inventory != null:
			worth.append(CARD_WORTH + builder.card_looks(wizard.inventory, view))
		else:
			worth.append(worth_of(view, held, hurt))
	var order: Array = range(choices.size())
	order.sort_custom(func(a: int, b: int) -> bool: return worth[a] > worth[b] if worth[a] != worth[b] else a < b)
	return PackedInt32Array(order)


## What a choice's `view` looks worth to one whose best staff scores `held`: the rarer the better, a mending potion when
## `hurt`, Runedust where it is offered, a staff only when it is better than its own.
static func worth_of(view: Dictionary, held: float, hurt: bool) -> float:
	var tier: float = float(view.get("tier", 0))
	match StringName(view.get("kind", &"")):
		MetaRules.PILE_KIND:
			return 9.0
		ItemKinds.STAFF:
			var looks: float = BuilderScript.score_of(float(view.get("slots", 1)), float(view.get("max_mana", 1.0)), float(view.get("mana_regen", 1.0)), float(view.get("cooldown", 1.0)), float(view.get("damage_mult", 1.0)))
			return 1.0 + 3.0 * looks / maxf(held, 1.0)
		ItemKinds.RELIC:
			return 5.0 + tier
		ItemKinds.CARD:
			return CARD_WORTH + tier
		ItemKinds.POTION:
			return 8.0 if hurt else 3.0
		ItemKinds.SIGIL:
			return 3.5 + tier
	return 2.5


## Drinks a mending potion when hurt, and any other at once.
func _drink() -> void:
	var wizard: Actor = _wizard_of(player)
	if _events == null or wizard == null or wizard.is_down() or wizard.inventory == null or _flow.get(&"mode") != _flow.get(&"MODE_RUN"):
		return
	var bag: StringName = ItemKinds.bag_of(ItemKinds.POTION)
	var below: float = DRINK_IN_FIGHT if brain.target != null else DRINK_BETWEEN
	for stack: ItemStack in wizard.inventory.stacks_in(bag):
		var use: ItemUse = wizard.inventory.use_of(bag, stack.id)
		if use != null and (use.more_most > 0.0 or use.effect != null or (use.heal > 0.0 and _health() < below)):
			drinks += 1
			_events.bag_use_requested.emit(player, bag, stack.id, wizard.key())
			return


func _health() -> float:
	var wizard: Actor = _wizard_of(player)
	return wizard.health.health / maxf(wizard.health.max_health, 1.0) if wizard != null and wizard.health != null else 1.0


# --- Its head: where it goes ----------------------------------------------------------------------

func _door_wanted(votes: ChamberDoors) -> int:
	if votes.room == _door_room:
		return _door
	var biome: BiomeWorld = _flow.get(&"biome") as BiomeWorld
	var map := biome.map as ChamberMap
	var doors: PackedInt32Array = votes.doors_here()
	var signs: Array[StringName] = []
	for door: int in doors:
		signs.append(map.room_kinds[map.door_to(door)])
	_door_room = votes.room
	var at: int = pick_door(signs, _gone_through, _health() < HURT, _has_spare(), _roll(&"door", votes.room))
	_door = doors[at]
	doors_seen.append([signs[at]] + signs)
	_gone_through[signs[at]] = int(_gone_through.get(signs[at], 0)) + 1
	return _door


## Which of the doors `signs` shows a beginner takes: a mending one when `hurt`, else a shop, and never a dangerous one then while there
## is another, the Sendoff with a staff to `spare`, else a sign it `gone` through least, one of the equal ones by `roll`.
static func pick_door(signs: Array[StringName], gone: Dictionary[StringName, int], hurt: bool, spare: bool, roll: float) -> int:
	var among := PackedInt32Array()
	var least: int = 1 << 20
	for at in signs.size():
		var seen: int = int(gone.get(signs[at], 0))
		if hurt:
			seen += 0 if MENDING.has(signs[at]) else (100 if signs[at] == SHOP else (300 if DANGER.has(signs[at]) else 200))
		if signs[at] == SENDOFF:
			seen = -1 if spare else 400
		if seen < least:
			least = seen
			among.clear()
		if seen == least:
			among.append(at)
	return among[mini(floori(roll * among.size()), among.size() - 1)]


## Out of a fight: its staffs first, then a Sendoff's slingshot, then the shopping.
func shop_way(wizard: Actor) -> Vector2:
	var life: RoomLife = _flow.get(&"life") as RoomLife
	var here: int = wizard.room
	if here < 0 or life == null or here >= life.rooms() or (life.has(here, RoomLife.STARTED) and not life.has(here, RoomLife.CLEARED)):
		return super.shop_way(wizard)
	if _busy > 0:
		_busy -= 1
		return Vector2.ZERO
	if _waiting.any(func(offer: Dictionary) -> bool: return not _given_up.has(int(offer["offer"]))):
		# It reads what it is offered before it goes anywhere, but leaves what it cannot take.
		return Vector2.ZERO
	if builds and _change_a_staff(wizard, here):
		return Vector2.ZERO
	var way: Vector2 = _to_sling(wizard, here)
	if way == Vector2.INF:
		way = _to_cage(wizard, here)
	return way if way != Vector2.INF else super.shop_way(wizard)


# --- Its head: its staffs -------------------------------------------------------------------------

## Makes one change to its staffs, if it sees one; false when it is content with what it holds.
func _change_a_staff(wizard: Actor, here: int) -> bool:
	if here != _build_room:
		_build_room = here
		_built_here = 0
	var holds: int = holding_of(wizard.inventory)
	if holds == _settled_with or _built_here >= CHANGES_A_ROOM:
		return false
	var change: Dictionary = builder.next(wizard.inventory)
	if change.is_empty():
		_settled_with = holds
		return false
	_built_here += 1
	_busy = BUILD_TICKS
	changes[change["do"]] = int(changes.get(change["do"], 0)) + 1
	match change["do"]:
		&"equip":
			_events.staff_equip_moving_requested.emit(player, change["staff"], change["hand"], wizard.key())
		&"hand":
			_events.staff_hand_requested.emit(player, change["staff"], change["hand"], wizard.key())
		&"cards":
			_events.staff_cards_requested.emit(player, change["staff"], change["cards"], wizard.key(), change["levels"])
		&"sigil":
			_events.sigil_put_requested.emit(player, change["staff"], change["id"], wizard.key())
	return true


## One number for all that `inventory` holds that a staff is built from.
static func holding_of(inventory: Inventory) -> int:
	var all: Array = []
	for kind: StringName in [ItemKinds.CARD, ItemKinds.SIGIL]:
		for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(kind)):
			all.append([stack.id, stack.level, stack.count])
	for number: int in inventory.numbers():
		all.append([number, inventory.hand_of(number), inventory.cards_of(number), inventory.levels_of(number), inventory.sigils_of(number)])
	return hash(all)


## The staff it can spare and would like to keep: the one that looks best of those that are not its attack, not lent, and
## look no worse than that one by half (Inventory.NO_STAFF: none).
static func spare_of(inventory: Inventory) -> int:
	var attack: int = BuilderScript.attacker(inventory)
	if attack == Inventory.NO_STAFF:
		return Inventory.NO_STAFF
	var best: int = Inventory.NO_STAFF
	var most: float = BuilderScript.score(inventory.staff(attack).numbers()) * 0.5
	for number: int in inventory.numbers():
		var looks: float = BuilderScript.score(inventory.staff(number).numbers())
		if number != attack and not inventory.staff(number).is_lent() and looks > most:
			most = looks
			best = number
	return best


func _has_spare() -> bool:
	var wizard: Actor = _wizard_of(player)
	return wizard != null and wizard.inventory != null and spare_of(wizard.inventory) != Inventory.NO_STAFF


## The way to the slingshot of a Sendoff it has sent nothing from, where it sends its spare staff; INF with none.
func _to_sling(wizard: Actor, here: int) -> Vector2:
	var rewards: Node = _node(&"Rewards")
	if rewards == null or _slung.has(here):
		return Vector2.INF
	var slings: Sendoffs = rewards.get(&"sendoffs") as Sendoffs
	var at: int = slings.sling_rooms.find(here) if slings != null else -1
	var spare: int = spare_of(wizard.inventory) if at >= 0 else Inventory.NO_STAFF
	if spare == Inventory.NO_STAFF:
		return Vector2.INF
	var sling: Vector2 = wizard.global_position + slings.sling_at[at] - wizard.local_place()
	if wizard.global_position.distance_to(sling) <= SLING_REACH:
		_slung[here] = true
		_busy = BUILD_TICKS
		sent_home += 1
		_events.staff_send_requested.emit(player, spare, _peg_to_give_up(slings.rack(Sim.found(wizard).meta)))
		return Vector2.ZERO
	return _walk_to(wizard, (_flow.get(&"biome") as BiomeWorld).room_rect(here), here, sling, SLING_REACH - DOOR_INSIDE, _route_key(ROUTE_IN_ROOM, here, ROUTE_ERRAND_TO - roundi(sling.x) * 4096 - roundi(sling.y)), sling)


## The way to the cage in its room, which it strikes once it stands by it: somebody calls out of it. INF with none, or after
## CAGE_TICKS of trying.
func _to_cage(wizard: Actor, here: int) -> Vector2:
	if here != _cage_room:
		_cage_room = here
		_cage_ticks = 0
		_cage = _cage_in(here)
	if _cage == null or not is_instance_valid(_cage) or _cage_ticks >= CAGE_TICKS:
		return Vector2.INF
	_cage_ticks += 1
	var at: Vector2 = _cage.global_position
	if wizard.global_position.distance_to(at) > CAGE_REACH:
		return _walk_to(wizard, (_flow.get(&"biome") as BiomeWorld).room_rect(here), here, at, CAGE_REACH - DOOR_INSIDE, _route_key(ROUTE_IN_ROOM, here, ROUTE_ERRAND_TO - roundi(at.x) * 4096 - roundi(at.y)), at)
	var hand: int = _hand_to_strike(wizard)
	if hand >= 0:
		intent.aim = (at + _cage.body_offset - wizard.global_position - wizard.body_offset).normalized()
		intent.press(hand)
		intent.hold(hand, true)
	return Vector2.ZERO


## The hand it casts with itself: its attacker's, or another where only souls cast that one (-1: none).
static func _hand_to_strike(wizard: Actor) -> int:
	var attacker_hand: int = wizard.inventory.hand_of(BuilderScript.attacker(wizard.inventory))
	if attacker_hand >= 0 and wizard.caster.may_cast(attacker_hand):
		return attacker_hand
	for hand in wizard.caster.staff_count:
		if wizard.caster.holds(hand) and wizard.caster.may_cast(hand):
			return hand
	return -1


func _cage_in(here: int) -> Actor:
	var area: Rect2 = (_flow.get(&"biome") as BiomeWorld).room_rect(here)
	for body: Node in _flow.call(&"room_props"):
		var prop := body as Actor
		if prop != null and FolkBase.is_cage(prop.prop.id) and area.has_point(prop.global_position):
			return prop
	return null


func _on_folk_freed(_seat: int, _folk: StringName, _at: Vector2) -> void:
	_cage = null


## The peg of the worst staff on a full rack (-1: there is room).
static func _peg_to_give_up(hung: Dictionary[int, KeptStaff]) -> int:
	if not Sendoffs.is_full(hung):
		return -1
	var worst: int = -1
	for peg: int in hung:
		if not hung[peg].is_given() and (worst < 0 or BuilderScript.score(hung[peg].numbers) < BuilderScript.score(hung[worst].numbers)):
			worst = peg
	return worst


func _on_rack_told(stands: bool, at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	_rack_told = [stands, at, staffs, takes[player]]
	_show_rack(hub as NoviceHubScript)


func _show_rack(errand: NoviceHubScript) -> void:
	if errand != null and not _rack_told.is_empty():
		errand.rack_told.callv(_rack_told)


func _forget_run() -> void:
	_gone_through.clear()
	_door_room = -1
	_cage = null
	_cage_room = -1
	_settled_with = 0
	_slung.clear()
	_build_room = -1
	_built_here = 0
	_reading = 0
	_busy = 0
	changes.clear()
	drinks = 0
	sent_home = 0
	doors_seen.clear()
