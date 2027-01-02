extends RefCounted
## What one run of one save was like for the person playing it, in plain values (tests/bots/first_playthrough.gd writes a
## line of JSON a run; tools/first_playthrough.py makes the tables): how far it came and what ended it, what was new and
## when, what it cost, and what lay unused at the end. The fights and bosses are tests/bots/run_measures.gd's.
##
## It hears the game's events only and changes nothing. Times are seconds of the run's own ticks (`step`).

const MeasuresScript := preload("res://tests/bots/run_measures.gd")
const TallyScript := preload("res://gameplay/run/run_tally.gd")
const WoundsScript := preload("res://tests/bots/wounds.gd")
const BuilderScript := preload("res://bench/bots/novice_builder.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SEAT: int = 0
## The kinds of reward that are something new to play with.
const TOYS: Array[StringName] = [ItemKinds.CARD, ItemKinds.STAFF, ItemKinds.RELIC, ItemKinds.SIGIL]
## How many of those that hurt it are named, the hardest first.
const NAMED: int = 6
## Two hits within this many ticks of one another are one mistake.
const APART: int = 30

var ticks: int = 0
## Every new thing: [seconds, what, id].
var news: Array[Array] = []
## The rooms entered: [seconds, number, kind, template, health share as it came in, coins, potions].
var rooms: Array[Array] = []
## The chests rolled for it: [seconds, room, its choices as [kind, id, count]].
var offers: Array[Array] = []
## The staffs offered to it and taken: a view each.
var staffs: Array[Dictionary] = []
## A room each, as `rooms`: {"lost", "mended", "by": {who: amount}}, in health.
var toll: Array[Dictionary] = []
## Every blow it took: [seconds, who, amount, the card or kind of hit, health left, whether it stood still, how far off who
## dealt it was (-1: nobody, or gone)].
var blows: Array[Array] = []
var hurt_by: Dictionary[String, float] = {}
var lost: float = 0.0
## Times it was hurt (`APART`), and by whom last.
var hits: int = 0
var last_hurt_by: String = ""
var dust: int = 0
var heartwood: int = 0
var folk: Array[StringName] = []
var blueprints: Array[StringName] = []
var deeds: Array[StringName] = []
var beaten: Array[StringName] = []
## Its build as the run began, and as it was last seen standing.
var began_with: Dictionary = {}
var held: Dictionary = {}

var _measures: MeasuresScript = MeasuresScript.new()
var _map: BiomeMap = null
var _last_hit: int = -APART
var _wizard: Actor = null
var _health: float = 0.0
## What struck it last, as combat told it just before the damage.
var _struck: StringName = &""


func hear(events: EventBus, wounds: WoundsScript, seat_of: Callable) -> void:
	_measures.hear(events, seat_of)
	wounds.lost.connect(_on_lost)
	events.hit_landed.connect(func(_caster: int, target: Node, _amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
		if target == _wizard:
			_struck = card if card != &"" else kind)
	events.run_biome_chosen.connect(func(map: RefCounted) -> void: _map = map as BiomeMap)
	events.room_entered.connect(_on_room_entered)
	events.reward_rolled.connect(_on_rolled)
	events.reward_taken.connect(func(_seat: int, _offer: int, _choice: int, view: Dictionary) -> void: _got(view.get("kind", &""), view.get("id", &""), view))
	events.item_picked_up.connect(func(actor: int, kind: StringName, id: StringName, _at: Vector2) -> void:
		if int(seat_of.call(actor)) == SEAT:
			_got(kind, id, {}))
	events.dust_taken.connect(func(_seat: int, amount: int) -> void: dust += amount)
	events.blueprint_kept.connect(func(_seat: int, id: StringName) -> void: blueprints.append(id); _new(&"blueprint", id))
	events.folk_rescued.connect(func(_seat: int, id: StringName) -> void: folk.append(id); _new(&"folk", id))
	events.deed_done.connect(func(id: StringName) -> void: deeds.append(id))
	events.boss_beaten.connect(func(_seed: int, id: StringName, _before: int, paid: int, _at: Vector2) -> void: beaten.append(id); heartwood += paid)


## The next run's counts start from nothing.
func clear() -> void:
	ticks = 0
	news = []
	rooms = []
	staffs = []
	offers = []
	toll = []
	blows = []
	hurt_by = {}
	lost = 0.0
	hits = 0
	last_hurt_by = ""
	dust = 0
	heartwood = 0
	folk = []
	blueprints = []
	deeds = []
	beaten = []
	began_with = {}
	held = {}
	_map = null
	_last_hit = -APART
	_wizard = null


## A tick of the run passed, with `wizard` in it (null: none stands).
func step(wizard: Actor, room: int) -> void:
	ticks += 1
	_measures.step(PackedInt32Array([room]))
	if wizard == null or wizard.inventory == null or wizard.is_down():
		return
	if wizard == _wizard and wizard.health.health > _health and not toll.is_empty():
		toll[-1]["mended"] += wizard.health.health - _health
	_health = wizard.health.health
	if ticks % 60 == 1:
		held = build_of(wizard)
		if began_with.is_empty():
			began_with = held
	_wizard = wizard


## The run in plain values, for JSON; `outcome` and `tally` as the bench and the game have them.
func lines(outcome: String, tally: TallyScript) -> Dictionary:
	var out: Dictionary = _measures.record(tally, 1, "")
	var last: int = int(rooms[-1][1]) if not rooms.is_empty() else 0
	var place: int = _map.biome_of(last) if _map != null else 0
	var by: Array = hurt_by.keys()
	by.sort_custom(func(a: String, b: String) -> bool: return hurt_by[a] > hurt_by[b])
	out.merge({
		"outcome": outcome, "seconds": seconds(),
		"place": place + 1, "biome": String(_map.biome_ids[place]) if _map != null else "",
		"depth": _map.depths[last] if _map != null else 0,
		"ended_in": {"kind": rooms[-1][2], "room": rooms[-1][3]} if not rooms.is_empty() else {},
		"ended_by": last_hurt_by,
		"hurt_by": by.slice(0, NAMED).map(func(who: String) -> Array: return [who, roundi(hurt_by[who])]),
		"lost": roundi(lost), "hits": hits,
		"news": news, "rooms": rooms, "toll": toll, "blows": blows, "staffs": staffs, "offers": offers,
		"dust": dust, "heartwood": heartwood, "folk": folk, "blueprints": blueprints, "deeds": deeds, "beaten": beaten,
		"began_with": began_with, "held": held,
	}, true)
	return out


func seconds() -> float:
	return snappedf(ticks / 60.0, 0.1)


## What a wizard holds: its staffs in hand (cards, numbers, the damage a second the builder shows), those unused, the cards
## left in the bag, its coins and relics.
static func build_of(wizard: Actor) -> Dictionary:
	var inventory: Inventory = wizard.inventory
	var in_hand: Array[Dictionary] = []
	var unused: int = 0
	for number: int in inventory.numbers():
		if inventory.hand_of(number) == Inventory.NO_HAND:
			unused += 1
			continue
		var numbers: StaffNumbers = inventory.staff(number).numbers()
		var cards: Array[StringName] = inventory.cards_of(number).filter(func(id: StringName) -> bool: return id != &"")
		in_hand.append({"cards": cards, "slots": numbers.slots, "score": snappedf(BuilderScript.score(numbers), 0.1), "shows": snappedf(BuilderScript.shown_of(inventory, number), 0.1), "kept": inventory.staff(number).is_lent()})
	return {
		"staffs": in_hand, "staffs_unused": unused, "coins": coins_of(inventory),
		"cards_unused": inventory.copies(ItemKinds.bag_of(ItemKinds.CARD)),
		"sigils_unused": inventory.copies(ItemKinds.bag_of(ItemKinds.SIGIL)),
		"potions": inventory.copies(ItemKinds.bag_of(ItemKinds.POTION)),
		"relics": inventory.worn_relics().filter(func(id: StringName) -> bool: return id != &""),
		"health": roundi(wizard.health.health), "most_health": roundi(wizard.health.max_health),
	}


static func coins_of(inventory: Inventory) -> int:
	var coins: int = 0
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.COIN)):
		coins += stack.count if stack.kind == ItemKinds.COIN else 0
	return coins


func _on_room_entered(_id: StringName, room: int) -> void:
	if _map == null or room < 0 or room >= _map.rooms():
		return
	var share: float = _wizard.health.health / maxf(_wizard.health.max_health, 1.0) if is_instance_valid(_wizard) and _wizard.health != null else 1.0
	var bag: Inventory = _wizard.inventory if is_instance_valid(_wizard) else null
	rooms.append([seconds(), room, String(_map.room_kinds[room]), String(_map.room_templates[room]), snappedf(share, 0.01), coins_of(bag) if bag != null else 0, bag.copies(ItemKinds.bag_of(ItemKinds.POTION)) if bag != null else 0])
	toll.append({"lost": 0.0, "mended": 0.0, "by": {}})
	if _map.room_kinds[room] in [&"boss", &"boss_first", &"boss_second", &"chamber_mini_boss"]:
		_new(&"boss", _map.room_templates[room])


func _on_rolled(seat: int, _offer: int, choices: Array[Dictionary], _here: bool) -> void:
	if seat == SEAT:
		offers.append([seconds(), rooms.size(), choices.map(func(choice: Dictionary) -> Array: return [choice.get("kind", ""), choice.get("id", ""), choice.get("count", 1)])])


func _got(kind: StringName, id: StringName, view: Dictionary) -> void:
	if not TOYS.has(kind):
		return
	_new(kind, id)
	if kind == ItemKinds.STAFF and not view.is_empty():
		var seen: Dictionary = {"id": id, "at": seconds(), "place": _map.biome_of(int(rooms[-1][1])) + 1 if not rooms.is_empty() else 1}
		for field: StringName in StaffNumbers.FIELDS:
			seen[field] = view.get(String(field), view.get(field, 0))
		staffs.append(seen)


func _new(what: StringName, id: StringName) -> void:
	news.append([seconds(), what, id])


func _on_lost(wizard: Actor, amount: float, by: Actor, burnt: bool) -> void:
	if wizard.seat() != SEAT:
		return
	last_hurt_by = "nobody" if by == null else ("itself" if by == wizard else (String(by.data.id) if by.data != null else (String(by.prop.id) if by.prop != null else "?")))
	if burnt:
		last_hurt_by += " (burn)"
	hurt_by[last_hurt_by] = float(hurt_by.get(last_hurt_by, 0.0)) + amount
	lost += amount
	if not toll.is_empty():
		toll[-1]["lost"] += amount
		toll[-1]["by"][last_hurt_by] = float(toll[-1]["by"].get(last_hurt_by, 0.0)) + amount
	blows.append([seconds(), last_hurt_by, roundi(amount), _struck, roundi(wizard.health.health), wizard.velocity.length() < 5.0, roundi(wizard.place().distance_to(by.place())) if by != null else -1])
	if ticks - _last_hit >= APART:
		hits += 1
	_last_hit = ticks
