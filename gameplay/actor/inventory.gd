class_name Inventory
extends ActorComponent
## The inventory (items I3, docs/milestones/items.md, "The model"): the things an actor holds, in
## bags, and which of its staffs is on which hand. A component of the actor kit, stepped by its body only
## while an item it holds recharges (`step`, `recharge_left`: an active relic's cooldown, kept in
## the item's own stack, `ItemStack.recharge_left`); the
## wizard has one in its scene (`content/wizard/base/wizard.tscn`), and every other actor is given
## one by its actor (items I8: an enemy's or a prop's staffs on its hands, its bags empty). Hands are
## its Caster's: a body with no Caster has none (`free_hand`), so whatever it takes goes in a bag.
## An untouched one rests with its body (`at_rest`, props W2). What a kind is and which bag holds it is
## `ItemKinds`' (core/items); nothing here names a kind to decide something.
##
## - **Bags:** one per `ItemKinds.BAGS` entry, each a list of `ItemStack`s and a capacity in copies
##   (`capacity_of`; UNLIMITED for none; `set_capacity`), taken at its start from the run's rules
##   (`SessionRules.bag_capacity`, items I4; with no run, UNLIMITED). A kind that stacks keeps one
##   stack per id with its count (`count_of`); every other item is a stack of its own. `add` puts a
##   stack in its kind's bag, refused when that bag has no room (`has_room`); `take` takes copies
##   out. `copies(bag)` is how full it is. **A card's stack is by (id, level)** (run loop RL6a,
##   `ItemStack.joins`): a level 2 bolt and a level 1 bolt are two stacks; `count_of`, `take` and
##   `drop` name a level, or ANY_LEVEL for every level of the id (its stacks in bag order).
## - **Staffs and hands:** every staff it owns has a number, stable while it owns it (`numbers`, in
##   the builder's order: the hands' by button, then the staff bag's). A hand (one per button, 0 RB,
##   1 RT, 2 LB, 3 LT) holds one staff or none (`hands`, `hand_of`); a staff on a hand is out of the
##   staff bag. **The caster knows only the staffs on hands:** the inventory owns them and hands the
##   caster each hand's cards (`Caster.set_staff`); a staff in the bag is compiled only for the
##   builder's view (`plan_of`), never installed. While a staff is on a hand its pool is the
##   Caster's; off a hand it keeps its mana in its stack (owner, 2026-11-13: it regains none).
## - **The start:** at `setup` it takes the staffs the body was made with as its own (the Caster's
##   hands, as `PlayerController.seat_wizard` or the scene set them: `Caster.holds`, `staff_of`,
##   `start_cards`), each numbered by the button it starts on, so the first staffs' numbers are
##   their buttons; later ones count on from HANDS. The card bag is what `give_cards` gave before
##   then (`cards_given`; the player fills one from the registry otherwise).
## - **The player loadout** (items I4, core/sim/player_loadout.gd): `loadout()` is everything it
##   holds as a run's start takes it along (its counted bags, every staff with its number and cards,
##   its hands), and `take_loadout(loadout, registry)`, before the actor is ready, makes it hold
##   exactly that in place of the start above (then `hand_staffs` and `hand_cards` are what its
##   Caster is made with). A staff's mana is not in a loadout: every pool starts full. What a
##   rejoining wizard left with is set again after it is made (`staff_mana`, `set_staff_mana`: the
##   owner, 2026-11-19, Flow's `LeftPlayers`).
## - **Lent cards** (meta progression MP9b: the hub's bag for trying builds, Flow's `HubBag`):
##   `lend_cards(counts)` puts copies in the card bag that are the hub's, not its own (`lent_of`). They
##   are played and built with as any copy, but `loadout()` never carries them: as many copies of each
##   id as were lent are left out, off the bag first, then off its staffs' slots (the last slot first),
##   so a run's start, a seat parked and a recording take only what it owns. A card dropped while any
##   of its id is lent is a lent copy given back, laid nowhere, so nothing lent passes to another
##   holder. `give_cards` and `take_loadout` hold exactly what they are given: nothing lent.
## - **Counted cards** (owner, 2026-11-13): `set_cards(number, cards)` (and `set_card`, one slot)
##   is the builder's change to a staff's cards, with their levels by slot (`levels`; none: every card at
##   the first level, run loop RL6a). A card put in takes one copy of its level from the card bag, a
##   card taken out gives it back; the change is refused, and nothing changes, when a card has no
##   copy left (NO_CARD), the staff is not owned (NO_STAFF) or the slot does not exist (NO_SLOT).
##   The answer is a `Refusal`; the words are the caller's. A card given back that the card bag has
##   no room for is dropped at the body's feet instead (items I6: `item_drop_requested`, which the
##   Items area lays on the ground), so a staff can always be emptied.
## - **Taking things** (items I6): `free_hand()` is the first hand that can take a staff, and
##   `put_on_hand(stack, hand)` puts a staff there (its Caster's hand filled with its cards and the
##   mana it kept); `add` puts anything in its bag. Which of them a pickup does is the pickup rule's
##   (gameplay/items/pickup_rule.gd), not the inventory's.
## - **A boss's phase** (items I8): `replace_hands` puts the phase's staffs on its hands in place of
##   those there, which are gone; its Caster's staffs follow (`Caster.replace_staffs`).
## - **Hands and drops** (items I7, the inventory menu's requests): `set_hand(number, hand)` puts a
##   staff it owns on a hand (from the bag: the staff that was there goes into the bag; from another
##   hand: the two change places) or, with NO_HAND, takes it off into the staff bag (refused,
##   NO_ROOM, when that bag is full). A staff keeps its number and its cards wherever it goes, and
##   off a hand the mana it had (`Caster.empty_hand`). `drop_staff(number)` lays a staff it owns on
##   the ground (off its hand first), `drop(bag, id)` one copy of anything else; both say
##   `item_drop_requested`, as a card given back to a full bag does. Refused, and nothing changes,
##   for a staff it does not own (NO_STAFF), a hand it has not (NO_HAND) or an item it holds none
##   of (NO_ITEM).
##
## - **Quick-use slots** (the owner, 2026-11-20): one per d-pad arm (QUICK_SLOTS: 0 up, 1 right, 2
##   down, 3 left), each bound to a usable item by its bag and id or to nothing (`quick_bag`,
##   `quick_id`, `quick_slot_of`). **Only an item with a use binds** (`ItemContent.use_of`,
##   `ItemKinds.usable`; the owner, 2026-11-20): `bind_quick(slot, bag, id)` binds one it holds a copy
##   of (refused NO_USE, NO_ITEM): bound on another slot already, it moves (with none left too);
##   bound on this slot already, it is let go (as a hand's button takes its staff off). A binding
##   names the item, not a copy: with none left it stays (the HUD greys it, on the panel and on the
##   inventory's ring) and is full again as one is taken.
## - **Recharging** (the owner, 2026-11-20): an item whose use is kept (an active relic) recharges
##   for its use's cooldown after a use (`start_recharge`), counted down by `step`. **The recharge is
##   the item's**, in its own stack (`ItemStack.recharge_left`), never the holder's: a relic dropped
##   mid-recharge lies recharging (the ground steps it, gameplay/items) and is taken mid-recharge,
##   told at once (`recharge_changed`) so the new holder's HUD shows it. Of several copies of one id
##   the readiest is the one used and shown (`recharge_left`). A loadout carries none (a run's start
##   begins ready); a rejoin gives it back (`recharges`, `set_recharges`: Flow's `LeftPlayers`).
##   It is in the player loadout, so a run's start and a rejoin keep it. **No slot is bound at first,
##   and an item with a use taken (`add`) that no slot is bound to fills the first slot bound to nothing**
##   (up, right, down, left; the owner, 2026-11-20); a loadout taken keeps its own bindings. **A relic held
##   and not worn is on no arm** (the owner's bug of 2026-12-29: three arms of relics that could do
##   nothing): put on, it takes the arm of the relic it takes the place of, else a free one; taken off, it
##   leaves its arm (`_free_arms`); bound unworn, it is
##   refused (NOT_WORN).
## - **Relic slots** (the owner, 2026-12-07: "2 relic slots for now", up to 10 by meta progression;
##   "Only equipped"): it wears relics in its relic slots (`relic_slots`, the run's rule
##   `SessionRules.relic_slots`, taken at its start; `set_relic_slots`), and **only a worn relic does
##   anything**: what its relics do (`relics`, `relic_effects`: grafts, card changes, wards, passes, run
##   stats) is worked out from the worn ones alone, each copy counted, and an active relic is used, and
##   is on a d-pad arm, only while worn (`in_use`). The relics bag holds every relic it has,
##   worn or not; a slot names the id it wears (`worn_relics`), one copy of it. A relic taken (`add`)
##   goes into a free slot if there is one, else stays in the bag unworn (so nothing changes for a
##   player who never opens a menu until the slots are full). `wear_relic(slot, id)` wears a copy not
##   worn yet (slot -1: the first free one; what the slot wore goes back to the bag), `take_off_relic`
##   takes one off; a relic dropped or taken out takes a worn copy off as no unworn one is left. One rule
##   for a seat's wizard; **a body no seat plays (an enemy, an elite, a boss, a soul: `Actor.is_seat_body`
##   false) has no slot limit** (the owner, 2026-12-07: "Foes wear all"): it grows a slot for every
##   relic it carries, so all act, and the run's count is only its least. It goes by the body's own
##   seat, never by who drives it, so a possessed foe still wears all and a possessed wizard keeps its
##   slots. A loadout carries
##   the slots (`PlayerLoadout.set_worn`); one that says nothing of them wears its relics in the bag's
##   order. Told by `worn_changed`, with what they do (`relics_changed`).
##
## Signals (local, for the actor's controller, which turns them into the seat's events):
## `bag_changed(bag)`, `staff_changed(number)` (its cards, or it came or went), `hands_changed`,
## `quick_changed(slot)`, `worn_changed` and `relic_carried(id)` (one taken with every relic slot full).

## Why a change was refused (NONE: it was made).
enum Refusal { NONE, NO_STAFF, NO_SLOT, NO_CARD, NO_HAND, NO_ROOM, NO_ITEM, NO_DROP, NO_USE, SIGILS_FULL, SIGIL_TWICE, SLOTS_FULL, NOT_WORN }

const RegistryScript := preload("res://core/registry/registry.gd")

## Not state: the content registry it reads an item's use from (a service), and a step's scratch.
const DERIVED: Array[StringName] = [&"_signals", &"registry", &"_recharged"]

## A bag with no limit.
const UNLIMITED: int = -1
## Every level of a card (`count_of`, `take`, `drop`): a stack's level is never this.
const ANY_LEVEL: int = 0
## No staff (a hand that holds none, a number nobody has).
const NO_STAFF: int = ItemStack.NO_NUMBER
## No hand: `set_hand`'s "into the staff bag".
const NO_HAND: int = -1
## How many hands: one per staff button.
const HANDS: int = Caster.MAX_STAFFS
## How many of each card the dev bag holds (the hub's; owner, 2026-11-13).
const DEV_COPIES: int = 20
## The quick-use slots, one per d-pad arm (0 up, 1 right, 2 down, 3 left).
const QUICK_SLOTS: int = 4
## No quick-use slot (`quick_slot_of`).
const NO_QUICK: int = -1
## No relic slot: `wear_relic`'s "the first free one", `relic_slot_of`'s none.
const NO_RELIC_SLOT: int = -1

## Its own signals. They are an object's that is no Node, so a step may send and connect them on the
## tick's thread, which the engine refuses of a Node in the tree (gameplay/actor/README.md, "A body's
## own signals"). Each is read through the property of its name below (`bag_changed.emit(...)`,
## `bag_changed.connect(...)`), never by name on the node; the script's own sends go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter).
class Signals extends RefCounted:
	## The contents of bag `bag` changed (`stacks_in`, `count_of`, `copies`).
	signal bag_changed(bag: StringName)
	## The staff `number` changed: its cards, or it came or went (`staff` is null once it went).
	signal staff_changed(number: int)
	## Which staff is on which hand changed (`hands`).
	signal hands_changed()
	## What quick-use slot `slot` is bound to changed (`quick_bag`, `quick_id`).
	signal quick_changed(slot: int)
	## An item it holds began to recharge, or is ready again (`recharge_left`).
	signal recharge_changed(bag: StringName, id: StringName)
	## What its relic slots wear changed (`worn_relics`), or how many it has.
	signal worn_changed()
	## The relic `id` was taken with every relic slot full: it is carried in the bag, not worn.
	signal relic_carried(id: StringName)


## Not state: the object of its signals (`Signals`), made with it and kept for as long as it lives; a
## listener's connection is to that object.
var _signals: Signals = Signals.new()
var bag_changed: Signal:
	get:
		return _signals.bag_changed
var staff_changed: Signal:
	get:
		return _signals.staff_changed
var hands_changed: Signal:
	get:
		return _signals.hands_changed
var quick_changed: Signal:
	get:
		return _signals.quick_changed
var recharge_changed: Signal:
	get:
		return _signals.recharge_changed
var worn_changed: Signal:
	get:
		return _signals.worn_changed
var relic_carried: Signal:
	get:
		return _signals.relic_carried

## By bag (each of `ItemKinds.BAGS`): its stacks, in the order they came.
var _bags: Dictionary = {}
## By bag: its capacity in copies (UNLIMITED: none).
var _capacity: Dictionary = {}
## By hand (button): the staff on it, or null.
var _hands: Array[ItemStack] = []
## The number the next staff it is given gets.
var _next_number: int = HANDS
## True once the card bag was given (`give_cards`), so nobody fills it again.
var cards_given: bool = false
## By card id, how many copies of its card bag are lent (`lend_cards`): never in its `loadout()`.
var _lent: Dictionary[StringName, int] = {}
## True once its staffs and hands were given (`take_loadout`), so it takes none from the Caster.
var _staffs_given: bool = false
## True once it took the body's start staffs (`setup`).
var _started: bool = false
## True once anything it holds changed after its start (`at_rest`).
var _edited: bool = false
## True once it was given what its body carries from the start (`carry`: an enemy's coins).
var carried: bool = false
## Of what it carried from the start (`carry`), the bag and id, and how many it has held all along
## (`carried_kept`): lowered whenever it holds fewer, never raised by what it takes later.
var _carried_bag: StringName = &""
var _carried_id: StringName = &""
var _carried_kept: int = 0
## By quick-use slot: the bag and the id of the item bound to it (`&""`: none).
var _quick_bags: Array[StringName] = [&"", &"", &"", &""]
var _quick_ids: Array[StringName] = [&"", &"", &"", &""]
## By relic slot (as many as it has, `relic_slots`): the id of the relic worn there (`&""`: none), one
## copy of what the relics bag holds of it.
var _worn: Array[StringName] = []
## True when its relics are to be worn in the bag's order as it settles its slots (`_settle_worn`): a
## loadout taken that said nothing of them (`PlayerLoadout.worn_said`).
var _wear_unsaid: bool = false
## Scratch: the items (`_recharge_key`) whose told recharge changed in a step.
var _recharged: Array[StringName] = []
## The content registry (`ItemKinds.usable` reads an item's tag from it): set by its body's controller
## (`PlayerController`) or `take_loadout`; null: the registry autoload.
var registry: RegistryScript = null


func _init() -> void:
	for bag: StringName in ItemKinds.BAGS:
		var stacks: Array[ItemStack] = []
		_bags[bag] = stacks
		_capacity[bag] = UNLIMITED
	_hands.resize(HANDS)
	_worn.resize(SessionRules.RELIC_SLOTS)


## Its Caster's hands cast by their staffs' sigils (staff-language L4): a loadout's staffs went on the
## hands before the Caster was ready.
func attach() -> void:
	super.attach()
	for stack: ItemStack in _hands:
		if stack != null and not stack.sigils.is_empty():
			_tell_sigils(stack.number)
	# What its relics do (run loop RL7b, RL7c): told now, and again whenever Combat asks (a body
	# registered, a snapshot). Its own body's Mover is handed it too: a loadout's relics (carried from
	# the hub into a run) are worn as it is set up, and no change tells it then (Void Step's walk).
	if actor.events != null and not actor.events.relics_asked.is_connected(_on_relics_asked):
		actor.events.relics_asked.connect(_on_relics_asked)
	var effects: RelicEffects = relic_effects()
	_hand_mover(effects)
	_tell_relics(effects)


func detach() -> void:
	if actor != null and actor.events != null and actor.events.relics_asked.is_connected(_on_relics_asked):
		actor.events.relics_asked.disconnect(_on_relics_asked)
	super.detach()


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if _started:
		# Made again from a snapshot: its staffs are as they were saved.
		return
	_started = true
	var slots: int = relic_slots()
	if actor.sim != null and actor.sim.rules != null:
		for bag: StringName in ItemKinds.BAGS:
			_capacity[bag] = actor.sim.rules.bag_capacity(bag)
		slots = actor.sim.rules.relic_slot_count()
	# Its relic slots, as the run gives them (told as it attaches: `_tell_relics`, its Caster reads them):
	# a relic taken before its start worn in a free one, as if taken now; a loadout's slots as it said.
	if not _staffs_given:
		_wear_unsaid = true
		_take_data_relics()
	_settle_worn(slots)
	var caster: Caster = actor.caster
	if not _staffs_given:
		for at in actor.elite_staffs.size():
			if actor.rolled_hand(at) < 0:
				# An elite's rolled staff past its hands (or with no Caster) is carried in its bag (run
				# loop RL5b): it may drop all the same.
				add(actor.elite_staffs[at])
				_edited = true
	if caster == null or _staffs_given:
		return
	for at in mini(HANDS, caster.staff_count):
		if not caster.holds(at):
			continue
		var cards: Array[StringName] = []
		if at < caster.start_cards.size() and caster.start_cards[at] is Array:
			for id: Variant in caster.start_cards[at]:
				cards.append(StringName(str(id)))
		var stack := ItemStack.of_staff(caster.staff_of(at), cards)
		if at < caster.start_levels.size() and caster.start_levels[at] is PackedInt32Array:
			stack.levels = stack.fit_levels(caster.start_levels[at])
		var rolled: int = at - actor.own_staffs().size()
		if rolled >= 0 and actor.rolled_hand(rolled) == at:
			# An elite's rolled staff (run loop RL5b): its own stack as rolled, its numbers and sigils on
			# it (told to the Caster as it attaches). Two elites made alike hold staffs rolled apart.
			stack = actor.elite_staffs[rolled].copy()
			_edited = true
		else:
			# An enemy's staff entry may name sigils (`StaffCards.sigils`): the Caster holds them already.
			stack.sigils = caster.sigils_of(at)
		stack.number = at
		_hands[at] = stack


# --- The player loadout ------------------------------------------------------------------

## Everything it holds, as a run's start takes it along (items I4): every counted stack by bag,
## every staff (the hands' by button, then the staff bag's) under its number with its cards, and
## the hands. What passes the loadout's limits is left out.
func loadout() -> PlayerLoadout:
	var made := PlayerLoadout.new()
	# The lent copies are left out (`lend_cards`): off the card bag first, what is left of them off the
	# staffs' slots. `owed` counts what is still to leave out, by id.
	var card_bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var owed: Dictionary[StringName, int] = {}
	var kept_counts := PackedInt32Array()
	if not _lent.is_empty():
		owed = _lent.duplicate()
		var cards: Array[ItemStack] = _stacks(card_bag)
		for stack: ItemStack in cards:
			kept_counts.append(stack.count)
		# The first level's stacks first: a lent copy is at the first level, an owned one may be higher.
		for first_level: bool in [true, false]:
			for at in cards.size():
				var stack: ItemStack = cards[at]
				if (stack.level == CardLevels.FIRST) != first_level:
					continue
				var off: int = mini(int(owed.get(stack.id, 0)), kept_counts[at])
				if off > 0:
					owed[stack.id] = int(owed[stack.id]) - off
					kept_counts[at] -= off
	# The staffs and the hands first, so a loadout at its limit loses a stack, never a hand.
	for stack: ItemStack in _hands:
		if stack != null:
			_add_to_loadout(made, _without_owed(stack, owed))
	for stack: ItemStack in _stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		_add_to_loadout(made, _without_owed(stack, owed))
	var held: PackedInt32Array = hands()
	for at in held.size():
		if held[at] != NO_STAFF and made.staff_id(held[at]) == &"":
			held[at] = NO_STAFF
	made.set_hands(held)
	# What is worn before the bags' stacks, so a loadout at its limit loses a stack, never the slots.
	made.set_worn(_worn)
	for number: int in numbers():
		if _staff(number).is_lent():
			made.set_staff_peg(number, _staff(number).peg)
	for bag: StringName in ItemKinds.BAGS:
		var stacks: Array[ItemStack] = _stacks(bag)
		for at in stacks.size():
			var stack: ItemStack = stacks[at]
			var count: int = kept_counts[at] if bag == card_bag and not kept_counts.is_empty() else stack.count
			if stack.number == NO_STAFF and count > 0:
				made.add_stack(bag, stack.id, count, stack.level)
	for slot in QUICK_SLOTS:
		if _quick_ids[slot] != &"":
			made.set_quick(slot, _quick_bags[slot], _quick_ids[slot])
	return made


## `stack` (a staff) as a loadout takes it: itself while no lent copy is `owed`, else a copy with the
## owed cards' slots emptied (their levels the first), the last slot first, each taken off `owed`.
static func _without_owed(stack: ItemStack, owed: Dictionary[StringName, int]) -> ItemStack:
	var out: ItemStack = stack
	if owed.is_empty():
		return out
	for slot in range(stack.cards.size() - 1, -1, -1):
		var id: StringName = stack.cards[slot]
		if id == &"" or int(owed.get(id, 0)) <= 0:
			continue
		if out == stack:
			out = stack.copy()
		out.cards[slot] = &""
		if slot < out.levels.size():
			out.levels[slot] = CardLevels.FIRST
		owed[id] = int(owed[id]) - 1
	return out


## The staff `stack` written into `made`: its number, id and cards, its sigils and, when rolled, its
## numbers (run loop RL5a). What passes the loadout's limits is left out, with a warning.
static func _add_to_loadout(made: PlayerLoadout, stack: ItemStack) -> void:
	if not made.add_staff(stack.number, stack.id, stack.cards):
		return
	if not made.set_staff_levels(stack.number, stack.levels):
		push_warning("Inventory: the card levels of staff %d pass what a loadout carries; the next run's cards are at the first level." % stack.number)
	if not made.set_staff_sigils(stack.number, stack.sigils):
		push_warning("Inventory: the sigils of staff %d pass what a loadout carries; the next run's staff has none." % stack.number)
	if not made.set_staff_rolled(stack.number, stack.rolled):
		push_warning("Inventory: the rolled numbers of staff %d pass what a loadout carries; the next run's staff has its look's." % stack.number)


## Hold exactly what `loadout` says (before the actor is ready, in place of the start staffs and
## `give_cards`): its counted stacks in their bags, its staffs under their numbers (each the staff
## `registry` has of its id; one it has none of is left out; cards past its slots are cut, as
## `ItemStack.of_staff` cuts them), on the hands the loadout puts them on
## or else in the staff bag, every pool full. A bag it has not, and a hand past HANDS, hold nothing.
func take_loadout(loadout: PlayerLoadout, in_registry: Node) -> void:
	cards_given = true
	_lent.clear()
	_staffs_given = true
	_hands.fill(null)
	_next_number = HANDS
	# What it carried from the start is gone with the bags (`carried_kept`: 0 from now on).
	_carried_kept = 0
	if registry == null:
		registry = in_registry as RegistryScript
	for bag: StringName in _bags:
		_stacks(bag).clear()
	for slot in QUICK_SLOTS:
		var bag: StringName = loadout.quick_bag(slot)
		var id: StringName = loadout.quick_id(slot)
		var bound: bool = _bags.has(bag) and ItemKinds.usable(bag, id, _registry())
		_quick_bags[slot] = bag if bound else &""
		_quick_ids[slot] = id if bound else &""
	# Its relic slots as the loadout says (settled to its slots and its bag as it starts,
	# `_settle_worn`), or, said nothing of, worn in the bag's order then.
	_wear_unsaid = not loadout.worn_said()
	if loadout.worn_said():
		_worn.assign(loadout.worn())
	else:
		_worn.fill(&"")
	for bag: StringName in loadout.bags():
		if not _bags.has(bag):
			continue
		if ItemKinds.kind_in(bag) == ItemKinds.STAFF:
			# A staff is never counted: the loadout's staffs are below.
			continue
		var ids: Array[StringName] = loadout.stack_ids(bag)
		var counts: PackedInt32Array = loadout.stack_counts(bag)
		var stack_levels: PackedInt32Array = loadout.stack_levels(bag)
		for at in ids.size():
			var stack := ItemStack.new()
			# A bag of several kinds (the currency) knows each stack's by its id.
			stack.kind = ItemKinds.kind_in(bag, ids[at])
			stack.id = ids[at]
			stack.count = counts[at]
			# A card's level (run loop RL6a); a loadout written before levels reads as the first.
			if stack.kind == ItemKinds.CARD:
				stack.level = CardLevels.level_at(stack_levels, at)
			_put(stack)
	for number: int in loadout.staff_numbers():
		var base: StaffBase = staff_content(in_registry, loadout.staff_id(number))
		if base == null:
			continue
		# A rolled staff comes back with its numbers (run loop RL5a); a premade one, or one from a
		# loadout written before them, with its content's.
		var stack := ItemStack.of_rolled(base, loadout.staff_rolled(number), loadout.staff_cards(number))
		stack.levels = stack.fit_levels(loadout.staff_levels(number))
		stack.number = number
		stack.sigils = _known_sigils(loadout.staff_sigils(number), in_registry)
		stack.peg = loadout.staff_peg(number)
		_next_number = maxi(_next_number, number + 1)
		var hand: int = loadout.hand_of(number)
		if hand >= 0 and hand < HANDS:
			_hands[hand] = stack
		else:
			_stacks(ItemKinds.bag_of(ItemKinds.STAFF)).append(stack)


## Hold exactly what `loadout` says, in play (the Armory's pick in the hub, run loop RL8): as
## `take_loadout`, in place of everything it held (the staffs on its hands and in its bags, every bag's
## stacks, and so the recharges they kept), its Caster's hands following through `empty_hand` and `fill_hand` (each
## pool full), as a staff put on or off a hand does, so the look swaps it as it swaps any (the poof);
## every change is told.
func wear_loadout(loadout: PlayerLoadout, in_registry: Node) -> void:
	var gone: PackedInt32Array = numbers()
	var caster: Caster = actor.caster if actor != null else null
	# The hand on show is emptied last, so the show never moves through the others (one cloud).
	var on_show: int = caster.current if caster != null else 0
	for step in HANDS:
		var hand: int = (on_show + 1 + step) % HANDS
		if _hands[hand] != null:
			_off_hand(hand)
		elif caster != null:
			# A hand its Caster held behind the inventory's back (`Caster.replace_staffs`) goes too.
			caster.empty_hand(hand)
	var slots: int = relic_slots()
	take_loadout(loadout, in_registry)
	_settle_worn(slots)
	var worn: Array[ItemStack] = _hands.duplicate()
	_hands.fill(null)
	for hand in HANDS:
		if worn[hand] != null and caster != null and not _has_hand(hand):
			# A hand its Caster has not: the staff waits in the bag.
			_stacks(ItemKinds.bag_of(ItemKinds.STAFF)).append(worn[hand])
			worn[hand] = null
	# The relics first, so the staffs put on are built with what they do.
	for bag: StringName in _bags:
		_say_bag(bag)
	for hand in HANDS:
		if worn[hand] != null:
			_on_hand(worn[hand], hand)
	for number in gone:
		_say_staff(number)
	for number in numbers():
		if not gone.has(number):
			_say_staff(number)
	_say_hands()
	for slot in QUICK_SLOTS:
		_signals.quick_changed.emit(slot)
	_signals.worn_changed.emit()


## The mana of every staff it owns, by its number: a staff on a hand its Caster's pool, one in the
## bag what it kept (a rejoin keeps it, Flow's `LeftPlayers`).
func staff_mana() -> Dictionary:
	var out: Dictionary = {}
	var caster: Caster = actor.caster if actor != null else null
	for hand in HANDS:
		if _hands[hand] != null:
			out[_hands[hand].number] = caster.mana_of(hand) if caster != null and caster.holds(hand) else _hands[hand].mana
	for stack: ItemStack in _stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		out[stack.number] = stack.mana
	return out


## Staff `number` holds `mana` (kept within its pool): on a hand its Caster's pool, in the bag what it
## keeps. Nothing for a staff it does not own.
func set_staff_mana(number: int, mana: float) -> void:
	var caster: Caster = actor.caster if actor != null else null
	for hand in HANDS:
		if _hands[hand] != null and _hands[hand].number == number:
			if caster != null and caster.holds(hand):
				caster.set_mana(hand, mana)
			else:
				_hands[hand].mana = clampf(mana, 0.0, _hands[hand].numbers().max_mana if _hands[hand].staff != null else mana)
			return
	var stack: ItemStack = _staff(number)
	if stack != null:
		stack.mana = clampf(mana, 0.0, stack.numbers().max_mana if stack.staff != null else mana)


## The staff `content_registry` has of the id `id` in the staff kind's content folders, or null.
static func staff_content(content_registry: Node, id: StringName) -> StaffBase:
	if content_registry == null or id == &"":
		return null
	for folder: StringName in ItemKinds.content_of(ItemKinds.STAFF):
		var found: Resource = content_registry.call(&"get_resource", folder, id) as Resource
		if ItemKinds.is_content(ItemKinds.STAFF, found):
			return found as StaffBase
	return null


## By hand (button): the staff on it, or null for an empty hand: what its Caster is made with
## after `take_loadout` (`Caster.staffs`).
func hand_staffs() -> Array[StaffBase]:
	var out: Array[StaffBase] = []
	for stack: ItemStack in _hands:
		out.append(stack.as_staff() if stack != null else null)
	return out


## By hand (button): the cards of the staff on it by slot (none for an empty hand), beside
## `hand_staffs` (`Caster.start_cards`).
func hand_cards() -> Array:
	var out: Array = []
	for stack: ItemStack in _hands:
		var cards: Array[StringName] = []
		if stack != null:
			cards.assign(stack.cards)
		out.append(cards)
	return out


## By hand (button): the levels of the cards of the staff on it by slot (none for an empty hand), beside
## `hand_cards` (`Caster.start_levels`, run loop RL6a).
func hand_levels() -> Array:
	var out: Array = []
	for stack: ItemStack in _hands:
		out.append(stack.levels.duplicate() if stack != null else PackedInt32Array())
	return out


# --- Bags -------------------------------------------------------------------------------

## The dev bag (the hub's, and a wizard's given none): DEV_COPIES of every card
## `content_registry` finds in the card kind's content folders, card id to copies, in the registry's
## order (`ContentPool.whole`: whatever a save has locked, as the cheat code gives).
static func dev_cards(content_registry: Node) -> Dictionary:
	var out: Dictionary = {}
	if content_registry == null:
		return out
	for id: StringName in ContentPool.whole(content_registry).cards().ids:
		out[id] = DEV_COPIES
	return out


## Every relic of `content_registry` (the relics folder's ids, in its order, `ContentPool.whole`): what
## the hub's cheat code gives (run loop RL7a, `give_relics`).
static func dev_relics(content_registry: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	if content_registry == null:
		return out
	for relic: RelicBase in ContentPool.whole(content_registry).relics():
		out.append(relic.id)
	return out


## Every premade staff of `content_registry` (`ItemKinds.premade_of` the staff kind: content/items/
## staffs, its folder's ids in its order) as the stack it is taken as (`StaffItem.stack`): what the
## hub's cheat code gives besides every card and relic (hub awakening HA-C, `give_staffs`).
static func dev_staffs(content_registry: Node) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if content_registry == null:
		return out
	for folder: StringName in ItemKinds.premade_of(ItemKinds.STAFF):
		for id: StringName in content_registry.call(&"get_ids", folder):
			var resource := content_registry.call(&"get_resource", folder, id) as Resource
			if ItemKinds.kind_of(resource) == ItemKinds.STAFF:
				out.append(ItemKinds.stack_of(resource))
	return out


## Each staff of `stacks` it holds none like (`holds_staff_like`), into the staff bag (one the bag
## has no room for is left out), so a second cheat code gives none twice.
func give_staffs(stacks: Array[ItemStack]) -> void:
	for stack: ItemStack in stacks:
		if stack != null and not holds_staff_like(stack):
			add(stack)


## True when a staff it owns (on a hand or in the bag) is `stack`'s staff (and roll) holding the same cards. A
## premade staff taken is a staff like any other (`StaffItem`), so this is how one is known again.
func holds_staff_like(stack: ItemStack) -> bool:
	for number in numbers():
		var owned: ItemStack = _staff(number)
		if owned != null and owned.id == stack.id and owned.rolled == stack.rolled and owned.cards == stack.cards:
			return true
	return false


## One of each relic of `ids` it holds none of, in the relics bag (one the bag has no room for is left
## out); its Caster builds its staffs with them at once (`_say_bag`).
func give_relics(ids: Array[StringName]) -> void:
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in ids:
		if count_of(bag, id) == 0:
			add(ItemStack.of(ItemKinds.RELIC, id, 1))


## Give the card bag `counts` (card id to copies; before the actor is ready, or to start it over):
## what it holds is exactly that, in the order given.
func give_cards(counts: Dictionary) -> void:
	cards_given = true
	_lent.clear()
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var stacks: Array[ItemStack] = _bags[bag]
	stacks.clear()
	for id: Variant in counts:
		var copies: int = int(counts[id])
		if copies > 0:
			stacks.append(ItemStack.card(StringName(str(id)), copies))
	_say_bag(bag)


## Lend the card bag `counts` (card id to copies, in the order given; meta progression MP9b, the hub's
## bag for trying builds): put in beside what it holds, at the first level, and counted as lent, so its
## `loadout()` never carries them. Told as any change of the bag.
func lend_cards(counts: Dictionary) -> void:
	var lent_any: bool = false
	for id: Variant in counts:
		var copies: int = int(counts[id])
		if copies <= 0:
			continue
		var card_id := StringName(str(id))
		_put(ItemStack.card(card_id, copies))
		_lent[card_id] = int(_lent.get(card_id, 0)) + copies
		lent_any = true
	if lent_any:
		_say_bag(ItemKinds.bag_of(ItemKinds.CARD))


## How many copies of card `id` its card bag holds lent (`lend_cards`), 0 for none.
func lent_of(id: StringName) -> int:
	return int(_lent.get(id, 0))


## The capacity of `bag` in copies (UNLIMITED: none).
func capacity_of(bag: StringName) -> int:
	return int(_capacity.get(bag, UNLIMITED))


## Set the capacity of `bag` (UNLIMITED: none). What it holds already stays.
func set_capacity(bag: StringName, copies: int) -> void:
	if _capacity.has(bag):
		_capacity[bag] = maxi(copies, UNLIMITED)
		_say_bag(bag)


## How many copies `bag` holds (a stack of a kind that does not stack is one).
func copies(bag: StringName) -> int:
	var total: int = 0
	for stack: ItemStack in _stacks(bag):
		total += stack.count
	return total


## How many copies of `id` `bag` holds: at `level` (a card's, run loop RL6a), or of every level
## (ANY_LEVEL).
func count_of(bag: StringName, id: StringName, level: int = ANY_LEVEL) -> int:
	var total: int = 0
	for stack: ItemStack in _stacks(bag):
		if stack.id == id and (level == ANY_LEVEL or stack.level == level):
			total += stack.count
	return total


## The stacks of `bag`, as copies, in the order they came.
func stacks_in(bag: StringName) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for stack: ItemStack in _stacks(bag):
		out.append(stack.copy())
	return out


## True when `stack`'s bag has room for all of it.
func has_room(stack: ItemStack) -> bool:
	if stack == null or not ItemKinds.has(stack.kind) or stack.count <= 0:
		return false
	return _fits(ItemKinds.bag_of(stack.kind), stack.count)


## Put `stack` (a copy of it) in its kind's bag: a kind that stacks joins its id's stack, a staff
## gets a number. Returns false, and nothing changes, when the bag has no room (`has_room`).
func add(stack: ItemStack) -> bool:
	if not has_room(stack):
		return false
	var bag: StringName = ItemKinds.bag_of(stack.kind)
	var was: Vector2 = _recharge_of(bag, stack.id)
	if stack.is_recharging():
		# Not at rest any more, whenever it is taken (`is_recharging` asks that first).
		_edited = true
	var numbered: PackedInt32Array = _put(stack)
	var unworn: bool = false
	if ItemKinds.can(stack.kind, ItemKinds.WEAR):
		# A relic taken is worn in a free slot while there is one (the owner, 2026-12-07).
		for _copy in stack.count:
			var free: int = _free_relic_slot(true)
			if free != NO_RELIC_SLOT:
				_worn[free] = stack.id
			else:
				unworn = true
	_say_bag(bag)
	for number in numbered:
		_say_staff(number)
	_bind_if_free(bag, stack.id)
	_say_recharge_since(bag, stack.id, was)
	if unworn:
		_signals.relic_carried.emit(stack.id)
	return true


## A usable item just taken or put on, that no quick-use slot is bound to, fills the first slot bound to
## nothing (a relic only while worn).
func _bind_if_free(bag: StringName, id: StringName) -> void:
	if not ItemKinds.usable(bag, id, _registry()) or not in_use(bag, id):
		return
	if quick_slot_of(bag, id) != NO_QUICK:
		return
	for slot in QUICK_SLOTS:
		if _quick_ids[slot] == &"":
			_set_quick(slot, bag, id)
			return


## What its body carries from the start (an enemy's coins, its data's: `Actor`): `stack` added as
## `add` does, once (`carried`; a body made again from a snapshot holds what was saved). As its data
## made it, so it stays at rest (`at_rest`), unless the count was `rolled` by the run's chance (two
## bodies made alike may then differ, so the hash walks it).
func carry(stack: ItemStack, rolled: bool) -> bool:
	if carried:
		return false
	carried = true
	var was_edited: bool = _edited
	var added: bool = add(stack)
	_edited = was_edited or (added and rolled)
	if added:
		_carried_bag = ItemKinds.bag_of(stack.kind)
		_carried_id = stack.id
		_carried_kept = stack.count
	return added


## How many of what it carried from the start (`carry`) it has held all along: what it dropped or
## gave away since is not counted again when it takes more of the same (a dying foe shares only these
## coins, gameplay/rewards, so a player's dropped coin taken by a possessed foe is never shared). 0
## for nothing carried.
func carried_kept() -> int:
	return mini(_carried_kept, count_of(_carried_bag, _carried_id)) if _carried_bag != &"" else 0


## Lay on the ground, one copy at a time (`drop`), every copy of `kind` it holds but what it carried
## from the start and held all along (`carried_kept`): what it took later (a dying foe's coins it
## picked up while possessed, gameplay/rewards; the owner, 2026-11-19), so no copy is lost or made.
## Returns how many were laid.
func drop_taken(kind: StringName) -> int:
	var bag: StringName = ItemKinds.bag_of(kind)
	if not _bags.has(bag):
		return 0
	var kept: int = carried_kept()
	var ids: Array[StringName] = []
	for stack: ItemStack in _stacks(bag):
		if stack.kind == kind and not ids.has(stack.id):
			ids.append(stack.id)
	var laid: int = 0
	for id: StringName in ids:
		var more: int = count_of(bag, id) - (kept if bag == _carried_bag and id == _carried_id else 0)
		for i in more:
			if drop(bag, id) == Refusal.NONE:
				laid += 1
	return laid


## Take `count` copies of `id` out of `bag` (a stack left empty goes; of a kind that does not
## stack, `count` stacks of that id, the least ready first (`_least_ready`; with none recharging, in
## bag order): a staff taken is said gone, `staff_changed`).
## A card's copies are taken at `level` (run loop RL6a), or of any level (ANY_LEVEL: the stacks in bag
## order). Returns false, and nothing changes, when it holds fewer.
func take(bag: StringName, id: StringName, count: int = 1, level: int = ANY_LEVEL) -> bool:
	if count <= 0 or count_of(bag, id, level) < count:
		return false
	var was: Vector2 = _recharge_of(bag, id)
	var gone: PackedInt32Array = PackedInt32Array()
	if ItemKinds.stacks(ItemKinds.kind_in(bag, id)):
		_change_count(bag, id, -count, level)
	else:
		# The least ready copies go first (as a drop lets go), so the readiest is kept for a use.
		var stacks: Array[ItemStack] = _bags[bag]
		var left: int = count
		while left > 0:
			var going: ItemStack = _least_ready(bag, id)
			if going.number != NO_STAFF:
				gone.append(going.number)
			left -= going.count
			stacks.erase(going)
	_say_bag(bag)
	for number in gone:
		_say_staff(number)
	_say_recharge_since(bag, id, was)
	return true


# --- Quick-use slots ---------------------------------------------------------------------

## The bag of the item quick-use slot `slot` is bound to (`&""`: none, or no such slot).
func quick_bag(slot: int) -> StringName:
	return _quick_bags[slot] if slot >= 0 and slot < QUICK_SLOTS else &""


## The quick-use slot `id` of `bag` is bound to, NO_QUICK for none.
func quick_slot_of(bag: StringName, id: StringName) -> int:
	for slot in QUICK_SLOTS:
		if id != &"" and _quick_bags[slot] == bag and _quick_ids[slot] == id:
			return slot
	return NO_QUICK


## The id of the item quick-use slot `slot` is bound to (`&""`: none, or no such slot).
func quick_id(slot: int) -> StringName:
	return _quick_ids[slot] if slot >= 0 and slot < QUICK_SLOTS else &""


## Bind quick-use slot `slot` to `id` of `bag`, as the class doc says (`&""` lets the slot go).
## Refused, and nothing changes, for a slot it has not (NO_SLOT), an item with no use (NO_USE,
## `ItemKinds.usable`), a relic it holds and does not wear (NOT_WORN) and one it holds none of (NO_ITEM), unless that one is bound on another slot
## already: a binding with none left moves as any does (the owner, 2026-11-20: the inventory lists it
## greyed, to let go or bind again).
func bind_quick(slot: int, bag: StringName, id: StringName) -> Refusal:
	if slot < 0 or slot >= QUICK_SLOTS:
		return Refusal.NO_SLOT
	if id == &"" or (_quick_bags[slot] == bag and _quick_ids[slot] == id):
		_set_quick(slot, &"", &"")
		return Refusal.NONE
	if not ItemKinds.usable(bag, id, _registry()):
		return Refusal.NO_USE
	if count_of(bag, id) < 1 and quick_slot_of(bag, id) == NO_QUICK:
		return Refusal.NO_ITEM
	if _lies_unworn(bag, id):
		return Refusal.NOT_WORN
	for other in QUICK_SLOTS:
		if other != slot and _quick_bags[other] == bag and _quick_ids[other] == id:
			_set_quick(other, &"", &"")
	_set_quick(slot, bag, id)
	return Refusal.NONE


## What using `id` of `bag` does (`ItemKinds.use_of`), or null for an item with no use.
func use_of(bag: StringName, id: StringName) -> ItemUse:
	return ItemKinds.use_of(bag, id, _registry())


## The content registry `ItemKinds.usable` reads an item's tag from: `registry`, else the autoload
## (null outside the tree with none set: then nothing is usable).
func _registry() -> RegistryScript:
	if registry == null and actor != null and actor.registry != null:
		# Handed its body as it entered play in the tick's steps, out of the tree (`ActorServices`).
		registry = actor.registry as RegistryScript
	if registry == null and is_inside_tree():
		registry = get_node_or_null(^"/root/Registry") as RegistryScript
	return registry


## True when it holds `id` of `bag` and a use of it could do nothing: a relic not worn.
func _lies_unworn(bag: StringName, id: StringName) -> bool:
	return not in_use(bag, id) and count_of(bag, id) > 0


## Every quick-use slot bound to a relic held and not worn is let go. (One it holds none of stays bound, as
## any item with none left does.)
func _free_arms() -> void:
	for slot in QUICK_SLOTS:
		if _lies_unworn(_quick_bags[slot], _quick_ids[slot]):
			_set_quick(slot, &"", &"")


func _set_quick(slot: int, bag: StringName, id: StringName) -> void:
	if _quick_bags[slot] == bag and _quick_ids[slot] == id:
		return
	_quick_bags[slot] = bag
	_quick_ids[slot] = id
	_edited = _edited or _started
	_signals.quick_changed.emit(slot)


# --- Staffs and hands -------------------------------------------------------------------

## Every staff number it owns: the hands' by button, then the staff bag's in the order they came.
func numbers() -> PackedInt32Array:
	var out := PackedInt32Array()
	for stack: ItemStack in _hands:
		if stack != null:
			out.append(stack.number)
	for stack: ItemStack in _stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		out.append(stack.number)
	return out


## By hand (button): the number of the staff on it, NO_STAFF for none.
func hands() -> PackedInt32Array:
	var out := PackedInt32Array()
	for stack: ItemStack in _hands:
		out.append(stack.number if stack != null else NO_STAFF)
	return out


## The hand (button) staff `number` is on, or -1 (in the bag, or not owned).
func hand_of(number: int) -> int:
	for at in _hands.size():
		if _hands[at] != null and _hands[at].number == number:
			return at
	return -1


## A copy of staff `number`'s stack, or null when it owns none of that number.
func staff(number: int) -> ItemStack:
	var found: ItemStack = _staff(number)
	return found.copy() if found != null else null


## The levels of staff `number`'s cards by slot (a copy, run loop RL6a; empty for a staff it does not
## own).
func levels_of(number: int) -> PackedInt32Array:
	var found: ItemStack = _staff(number)
	return found.levels.duplicate() if found != null else PackedInt32Array()


## The cards of staff `number` by slot (a copy; empty for a staff it does not own).
func cards_of(number: int) -> Array[StringName]:
	var found: ItemStack = _staff(number)
	var out: Array[StringName] = []
	if found != null:
		out.assign(found.cards)
	return out


## The plain view of staff `number` for a builder (`Spells.staff_view`, as `Caster.plan_of`); empty
## for a staff it does not own, or without Spells.
func plan_of(number: int) -> Dictionary:
	var found: ItemStack = _staff(number)
	if found == null or found.staff == null or actor == null or actor.spells == null:
		return {}
	var view: Dictionary = actor.spells.staff_view(found.cards, found.as_staff(), found.levels, relics())
	# Its sigils (staff-language L4), for the corner panel and the builder: ids in the order put on.
	view["sigils"] = found.sigils.duplicate()
	return view


## Put `card_id` at `level` in slot `slot` of staff `number` (`&""` empties it), counted (see the class
## doc); the other slots keep their cards and levels.
func set_card(number: int, slot: int, card_id: StringName, level: int = CardLevels.FIRST) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	if slot < 0 or slot >= found.slots():
		return Refusal.NO_SLOT
	var row: Array[StringName] = found.cards.duplicate()
	var row_levels: PackedInt32Array = found.fit_levels(found.levels)
	row[slot] = card_id
	row_levels[slot] = CardLevels.clamp_level(level)
	return set_cards(number, row, row_levels)


## Make the cards of staff `number` `cards` by slot (fewer than its slots empties the rest) at `levels`
## (by slot; none, or a slot past it: the first level), counted by (id, level): refused, and nothing
## changes, as the class doc says.
func set_cards(number: int, cards: Array[StringName], levels: PackedInt32Array = PackedInt32Array()) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	if cards.size() > found.slots():
		return Refusal.NO_SLOT
	var row: Array[StringName] = found.fit(cards)
	var row_levels := PackedInt32Array()
	for slot in row.size():
		row_levels.append(CardLevels.level_at(levels, slot) if row[slot] != &"" else CardLevels.FIRST)
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	# What each card changes by in the bag, by `_card_key` (id and level): + given back, - taken.
	var change: Dictionary = {}
	var change_ids: Dictionary = {}
	var change_levels: Dictionary = {}
	for slot in found.cards.size():
		var id: StringName = found.cards[slot]
		if id != &"":
			var key: String = _card_key(id, found.level_at(slot))
			change[key] = int(change.get(key, 0)) + 1
			change_ids[key] = id
			change_levels[key] = found.level_at(slot)
	for slot in row.size():
		if row[slot] != &"":
			var key: String = _card_key(row[slot], row_levels[slot])
			change[key] = int(change.get(key, 0)) - 1
			change_ids[key] = row[slot]
			change_levels[key] = row_levels[slot]
	for key: String in change:
		var by: int = int(change[key])
		if by < 0 and count_of(bag, change_ids[key], change_levels[key]) < -by:
			return Refusal.NO_CARD
	var hand: int = hand_of(number)
	var caster: Caster = actor.caster if actor != null else null
	if hand >= 0 and caster != null and not caster.holds(hand):
		# The Caster lost the hand behind the inventory's back (`Caster.replace_staffs` called on its
		# own, not through `replace_hands`): refused.
		return Refusal.NO_STAFF
	var counted: bool = false
	# The cards taken first, so the room they leave takes cards given back.
	for key: String in change:
		if int(change[key]) < 0:
			_change_count(bag, change_ids[key], int(change[key]), change_levels[key])
			counted = true
	var dropped: Array[ItemStack] = []
	for key: String in change:
		var back: int = int(change[key])
		if back <= 0:
			continue
		var kept: int = back if capacity_of(bag) == UNLIMITED else clampi(capacity_of(bag) - copies(bag), 0, back)
		if kept > 0:
			_change_count(bag, change_ids[key], kept, change_levels[key])
			counted = true
		for _copy in back - kept:
			dropped.append(ItemStack.card(change_ids[key], 1, change_levels[key]))
	found.cards = row
	found.levels = row_levels
	if hand >= 0 and caster != null:
		caster.set_staff(hand, row, row_levels)
	if counted:
		_say_bag(bag)
	_say_staff(number)
	for stack: ItemStack in dropped:
		_drop(stack)
	return Refusal.NONE


## Staff `number` has `numbers` from now on (kept staffs KS6: a staff grown while it is held), its pool full. Cards past the
## slots it has left go back to the bag.
func renumber(number: int, numbers: StaffNumbers) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null or numbers == null:
		return Refusal.NO_STAFF
	if numbers.slots < found.slots():
		var refusal: Refusal = set_cards(number, found.cards.slice(0, numbers.slots), found.levels.slice(0, numbers.slots))
		if refusal != Refusal.NONE:
			return refusal
	var hand: int = hand_of(number)
	var caster: Caster = actor.caster if actor != null else null
	var shown: int = caster.current if caster != null else -1
	if hand >= 0:
		_off_hand(hand)
	found.rolled = numbers
	found.cards = found.fit(found.cards)
	found.levels = found.fit_levels(found.levels)
	found.mana = numbers.max_mana
	if hand >= 0:
		_on_hand(found, hand)
		if caster != null:
			caster.show_again(shown)
	_say_staff(number)
	return Refusal.NONE


# --- Sigils (staff-language L4) ----------------------------------------------------------

## Put the sigil `sigil_id` from the sigils bag on staff `number` (the inventory menu's
## `sigil_put_requested`): refused, and nothing changes, for a staff it does not own, a sigil it does
## not have, a staff with `SigilBase.MOST_A_STAFF` already, or one that has this sigil already.
## On a hand, its Caster casts by it from the next step.
func put_sigil(number: int, sigil_id: StringName) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	var bag: StringName = ItemKinds.bag_of(ItemKinds.SIGIL)
	if count_of(bag, sigil_id) < 1 or _sigil_content(sigil_id) == null:
		return Refusal.NO_ITEM
	if found.sigils.has(sigil_id):
		return Refusal.SIGIL_TWICE
	if found.sigils.size() >= SigilBase.MOST_A_STAFF:
		return Refusal.SIGILS_FULL
	_change_count(bag, sigil_id, -1)
	found.sigils.append(sigil_id)
	_tell_sigils(number)
	_say_bag(bag)
	_say_staff(number)
	return Refusal.NONE


## Take the sigil `sigil_id` off staff `number` into the sigils bag (`sigil_take_requested`):
## refused for a staff it does not own or one without it, and for a full bag (nothing changes).
func take_sigil(number: int, sigil_id: StringName) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	if not found.sigils.has(sigil_id):
		return Refusal.NO_ITEM
	var bag: StringName = ItemKinds.bag_of(ItemKinds.SIGIL)
	if capacity_of(bag) != UNLIMITED and copies(bag) >= capacity_of(bag):
		return Refusal.NO_ROOM
	found.sigils.erase(sigil_id)
	_change_count(bag, sigil_id, 1)
	_tell_sigils(number)
	_say_bag(bag)
	_say_staff(number)
	return Refusal.NONE


## The sigils of staff `number` (ids, in the order put on; none for a staff it does not own).
func sigils_of(number: int) -> Array[StringName]:
	var found: ItemStack = _staff(number)
	var out: Array[StringName] = []
	if found != null:
		out.assign(found.sigils)
	return out


## The relics it wears (its relic slots', as `RelicBase`), each copy (copies stack: the owner,
## 2026-12-03), in slot order; one the registry does not have is left out. Only these do anything (the
## owner, 2026-12-07): what its relics do is worked out from them (`relic_effects`, RL7c). A relic in the
## bag and not worn is carried, nothing more.
func relics() -> Array[RelicBase]:
	var out: Array[RelicBase] = []
	for id: StringName in _worn:
		if id == &"":
			continue
		var found := ItemKinds.content(ItemKinds.RELIC, id, _registry()) as RelicBase
		if found != null:
			out.append(found)
	return out


## What its relics do (run loop RL7c, `RelicEffects`): worked out from the worn ones, each copy counted.
func relic_effects() -> RelicEffects:
	return RelicEffects.of(relics())


## The relics its enemy's data wears (`EnemyBase.relics`), in its bag before it starts: as its data made
## it, so it stays at rest (`at_rest`).
func _take_data_relics() -> void:
	if actor.data == null:
		return
	var was_edited: bool = _edited
	for id: StringName in actor.data.relics:
		add(ItemStack.of(ItemKinds.RELIC, id, 1))
	_edited = was_edited


# --- Relic slots (the owner, 2026-12-07) ------------------------------------------------

## How many relic slots it has (the run's `SessionRules.relic_slots`, taken at its start).
func relic_slots() -> int:
	return _worn.size()


## By relic slot, the id of the relic worn there (`&""`: none; a copy).
func worn_relics() -> Array[StringName]:
	return _worn.duplicate()


## How many copies of the relic `id` its slots wear.
func worn_count(id: StringName) -> int:
	return _worn.count(id) if id != &"" else 0


## The last relic slot that wears `id`, NO_RELIC_SLOT for none.
func relic_slot_of(id: StringName) -> int:
	return _worn.rfind(id) if id != &"" else NO_RELIC_SLOT


## True when `id` of `bag` does what it does now: a kind that is worn (`ItemKinds.WEAR`: a relic) only
## while a slot wears it; anything else always.
func in_use(bag: StringName, id: StringName) -> bool:
	return not ItemKinds.can(ItemKinds.kind_in(bag, id), ItemKinds.WEAR) or worn_count(id) > 0


## Have `count` relic slots (kept within 1 and `SessionRules.MOST_RELIC_SLOTS`): fewer take off what
## the slots past them wore (into the bag); more are empty. What its relics do is told again.
func set_relic_slots(count: int) -> void:
	_settle_worn(count)
	_say_relics()


## Wear one copy of the relic `id` from the relics bag in relic slot `slot` (NO_RELIC_SLOT: the first
## free one): what that slot wore goes back into the bag. Refused, and nothing changes, for a slot it
## has not (NO_SLOT), every slot full when asked for a free one (SLOTS_FULL) and a relic it holds no
## unworn copy of (NO_ITEM). Wearing what the slot wears already changes nothing.
func wear_relic(slot: int, id: StringName) -> Refusal:
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	if slot == NO_RELIC_SLOT:
		if id == &"" or count_of(bag, id) - worn_count(id) < 1:
			return Refusal.NO_ITEM
		slot = _free_relic_slot(true)
		if slot == NO_RELIC_SLOT:
			return Refusal.SLOTS_FULL
	if slot < 0 or slot >= _worn.size():
		return Refusal.NO_SLOT
	if _worn[slot] == id and id != &"":
		return Refusal.NONE
	if id == &"" or count_of(bag, id) - worn_count(id) < 1:
		return Refusal.NO_ITEM
	var arm: int = quick_slot_of(bag, _worn[slot])
	_worn[slot] = id
	_say_relics()
	if arm != NO_QUICK and _quick_ids[arm] == &"" and quick_slot_of(bag, id) == NO_QUICK and ItemKinds.usable(bag, id, _registry()):
		# In the place of one that left its arm: it is used where that one was (the hand's memory).
		_set_quick(arm, bag, id)
	else:
		_bind_if_free(bag, id)
	return Refusal.NONE


## Take the relic worn in relic slot `slot` off into the relics bag. Refused for a slot it has not
## (NO_SLOT) or one that wears nothing (NO_ITEM).
func take_off_relic(slot: int) -> Refusal:
	if slot < 0 or slot >= _worn.size():
		return Refusal.NO_SLOT
	if _worn[slot] == &"":
		return Refusal.NO_ITEM
	_worn[slot] = &""
	_say_relics()
	return Refusal.NONE


## The first relic slot that wears nothing, NO_RELIC_SLOT for none.
## A body no seat plays has no limit (`Actor.is_seat_body`): it grows a slot when none is free.
func _free_relic_slot(grow: bool = false) -> int:
	var free: int = _worn.find(&"")
	if grow and free == NO_RELIC_SLOT and actor != null and not actor.is_seat_body():
		_worn.append(&"")
		free = _worn.size() - 1
	return free


## Its relic slots made `count` (within 1 and the most), and what they wear held to the relics bag
## (`_fit_worn`); a loadout's relics it said nothing of are worn now, in the bag's order. The arms are put
## right too (`_free_arms`, and one worn now takes a free arm). Tells only those (`quick_changed`).
func _settle_worn(count: int) -> void:
	var slots: int = clampi(count, 1, SessionRules.MOST_RELIC_SLOTS)
	if actor != null and not actor.is_seat_body():
		# No limit for a foe: the run's count is its least, never fewer than it has grown.
		slots = maxi(slots, _worn.size())
	if _worn.size() != slots:
		# Not an edit: every body made under the run's rules has its slots.
		_worn.resize(slots)
	_fit_worn()
	var worn_now: bool = _wear_unsaid
	if _wear_unsaid:
		_wear_unsaid = false
		var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
		for stack: ItemStack in _stacks(bag):
			while worn_count(stack.id) < count_of(bag, stack.id):
				var free: int = _free_relic_slot(true)
				if free == NO_RELIC_SLOT:
					break
				_worn[free] = stack.id
	_free_arms()
	if worn_now:
		for id: StringName in _worn:
			_bind_if_free(ItemKinds.bag_of(ItemKinds.RELIC), id)


## Its slots wear no more copies of a relic than the relics bag holds (a worn one dropped or taken
## out): the last slots wearing one past them are emptied. Tells nobody.
func _fit_worn() -> void:
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for slot in range(_worn.size() - 1, -1, -1):
		var id: StringName = _worn[slot]
		if id != &"" and worn_count(id) > count_of(bag, id):
			_worn[slot] = &""


## Hand its own body's Mover what its relics do (`Mover.sense_relics`: Void Step's walk), as it attaches
## and on every change.
func _hand_mover(effects: RelicEffects) -> void:
	if actor != null and actor.mover != null:
		actor.mover.sense_relics(effects)


## Tell what its relics do (`relics_changed`): Combat and the HUD each read their part. `effects`: the
## summary already worked out (null: worked out here).
func _tell_relics(effects: RelicEffects = null) -> void:
	if actor != null and actor.id >= 0 and actor.events != null:
		actor.events.relics_changed.emit(actor.id, effects if effects != null else relic_effects())


## Combat asks for the relics' effects of `asked` (-1: every actor's).
func _on_relics_asked(asked: int) -> void:
	if actor != null and (asked < 0 or asked == actor.id):
		_tell_relics()


## Its Caster's hand holding staff `number` casts by that staff's sigils now.
func _tell_sigils(number: int) -> void:
	var hand: int = hand_of(number)
	var caster: Caster = actor.caster if actor != null else null
	if hand >= 0 and caster != null:
		caster.set_sigils(hand, _sigil_contents(_staff(number).sigils))


## The sigil content of `ids` (each the registry's; an unknown id is left out).
func _sigil_contents(ids: Array[StringName]) -> Array[SigilBase]:
	var out: Array[SigilBase] = []
	for id: StringName in ids:
		var found: SigilBase = _sigil_content(id)
		if found != null:
			out.append(found)
	return out


func _sigil_content(id: StringName) -> SigilBase:
	return ItemKinds.content(ItemKinds.SIGIL, id, _registry()) as SigilBase


## The ids of `ids` that `in_registry` has as sigils, at most `SigilBase.MOST_A_STAFF`, each once (a
## loadout's, read from bytes).
static func _known_sigils(ids: Array[StringName], in_registry: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ids:
		if out.size() >= SigilBase.MOST_A_STAFF or out.has(id) or in_registry == null or not in_registry.has_method(&"get_resource"):
			continue
		# As `staff_content` finds a staff: any node that serves content by folder and id.
		for folder: StringName in ItemKinds.content_of(ItemKinds.SIGIL):
			if ItemKinds.is_content(ItemKinds.SIGIL, in_registry.call(&"get_resource", folder, id) as Resource):
				out.append(id)
				break
	return out


## Put `stack` in its bag (`add`), or, with no room there, lay it at the body's feet (`_drop`), to be
## taken later (the developer menu's gifts, gameplay/rewards `DevGifts`). True when it went in the bag.
func give_or_drop(stack: ItemStack) -> bool:
	if stack == null or not ItemKinds.has(stack.kind) or stack.count <= 0:
		return false
	if add(stack):
		return true
	_drop(stack.copy())
	return false


## Lay `stack` on the ground at the body's feet (`item_drop_requested`: the Items area finds the
## spot). It is gone from here already; with no bus it is gone for good.
func _drop(stack: ItemStack) -> void:
	if actor != null and actor.events != null:
		actor.events.item_drop_requested.emit(actor.id, stack)


## The first hand (button) that can take a staff: empty here, and a hand its Caster has; -1 for
## none, and always with no Caster (hands are a Caster's: a body that cannot cast keeps a staff in
## its bag).
func free_hand() -> int:
	var caster: Caster = actor.caster if actor != null else null
	if caster == null:
		return -1
	for at in _hands.size():
		if _hands[at] == null and at < caster.staff_count and not caster.holds(at):
			return at
	return -1


## Put the staff `stack` (a copy of it, given a new number) on the empty hand `hand`: its Caster's
## hand holds it with its cards and the mana it kept (`Caster.fill_hand`). Returns false, and
## nothing changes, for anything but a staff, a hand that is not free (`free_hand`'s kind) or a
## Caster that refuses it, or none (hands are a Caster's).
func put_on_hand(stack: ItemStack, hand: int) -> bool:
	if stack == null or not ItemKinds.can(stack.kind, ItemKinds.HAND) or stack.staff == null:
		return false
	if hand < 0 or hand >= HANDS or _hands[hand] != null:
		return false
	var made: ItemStack = stack.copy()
	made.count = 1
	made.cards = made.fit(made.cards)
	made.levels = made.fit_levels(made.levels)
	var caster: Caster = actor.caster if actor != null else null
	if caster == null or not caster.fill_hand(hand, made.as_staff(), made.cards, made.mana, made.levels):
		# Hands are a Caster's: with none, there is no hand to put it on.
		return false
	caster.set_sigils(hand, _sigil_contents(made.sigils))
	made.number = _next_number
	_next_number += 1
	_hands[hand] = made
	_say_staff(made.number)
	_say_hands()
	return true


# --- Hands and drops (items I7) ----------------------------------------------------------

## How many of `row` are cards (not empty slots).
static func _card_count(row: Array[StringName]) -> int:
	return row.size() - row.count(&"")


## "Equip + move cards" (the owner, 2026-12-21): put staff `number` on hand `hand` as `set_hand` does,
## and move the cards of the staff that was there onto it by `CardMove.plan` (in their order, closing
## up to the left, as many as fit; the rest and the cards it held go to the card bag). A hand that is
## empty, holds this staff, or (for a bag staff) a staff with no card is a plain `set_hand`. A staff
## from another slot changes places with the one there and the two trade cards (`CardMove.trade`:
## each slot keeps its cards, as many as fit; the owner, 2026-12-21). Refused as `set_hand` is,
## and NO_ROOM when a card bag with a capacity could not hold every card of both staffs at once (they
## pass through it: the old staff's given back, then the moved ones taken again), and then nothing
## changes.
func equip_moving_cards(number: int, hand: int) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	if hand < 0 or hand >= HANDS:
		return Refusal.NO_HAND
	var old: ItemStack = _hands[hand]
	var from: int = hand_of(number)
	var swap: bool = old != null and from >= 0 and from != hand
	if old == null or old.number == number or (not swap and _card_count(old.cards) == 0):
		# Nothing to move (an empty slot, this staff, or a staff with no card for a bag staff): a plain
		# equip.
		return set_hand(number, hand)
	# Every card of both staffs passes through the card bag (given back, then the moved ones taken
	# again): refused before anything changes unless the bag holds them all at once.
	var bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var passing: int = _card_count(old.cards) + _card_count(found.cards)
	if capacity_of(bag) != UNLIMITED and copies(bag) + passing > capacity_of(bag):
		return Refusal.NO_ROOM
	# Worked out before anything changes: the old staff's cards onto this one, and on a swap this
	# one's onto the old (each slot keeps its cards; `CardMove.trade`).
	var onto: Array[StringName] = []
	var onto_levels := PackedInt32Array()
	var back: Array[StringName] = []
	var back_levels := PackedInt32Array()
	if swap:
		var traded: Dictionary = CardMove.trade(found.cards, found.levels, found.slots(), old.cards, old.levels, old.slots())
		onto = traded["onto_first"]
		onto_levels = traded["onto_first_levels"]
		back = traded["onto_second"]
		back_levels = traded["onto_second_levels"]
	else:
		var moved: Dictionary = CardMove.plan(old.cards, old.levels, found.cards, found.levels, found.slots())
		onto = moved["onto"]
		onto_levels = moved["onto_levels"]
	var refusal: Refusal = set_hand(number, hand)
	if refusal != Refusal.NONE:
		return refusal
	var none: Array[StringName] = []
	refusal = set_cards(old.number, none)
	if refusal == Refusal.NONE and swap:
		refusal = set_cards(number, none)
	if refusal == Refusal.NONE:
		refusal = set_cards(number, onto, onto_levels)
	if refusal == Refusal.NONE and swap:
		refusal = set_cards(old.number, back, back_levels)
	return refusal


## Put staff `number` on hand `hand` (NO_HAND: into the staff bag), as the class doc says. Its
## Caster's hands follow: a staff off a hand keeps the mana it had there, one put on a hand comes
## with the mana it kept.
func set_hand(number: int, hand: int) -> Refusal:
	var found: ItemStack = _staff(number)
	if found == null:
		return Refusal.NO_STAFF
	var from: int = hand_of(number)
	if hand == from:
		return Refusal.NONE
	var bag: StringName = ItemKinds.bag_of(ItemKinds.STAFF)
	if hand == NO_HAND:
		if not _fits(bag, 1):
			return Refusal.NO_ROOM
		if not _hand_in_step(from):
			return Refusal.NO_STAFF
		_stacks(bag).append(_off_hand(from))
		_say_bag(bag)
		_say_staff(number)
		_say_hands()
		return Refusal.NONE
	if hand < 0 or hand >= HANDS or not _has_hand(hand):
		return Refusal.NO_HAND
	if not _hand_in_step(hand) or (from >= 0 and not _hand_in_step(from)):
		return Refusal.NO_STAFF
	var there: ItemStack = _off_hand(hand) if _hands[hand] != null else null
	if from >= 0:
		# From another hand: the two change places.
		_on_hand(_off_hand(from), hand)
		if there != null:
			_on_hand(there, from)
	else:
		# From the bag: the staff that was there goes into the bag in its place.
		var stacks: Array[ItemStack] = _stacks(bag)
		stacks.erase(found)
		if there != null:
			stacks.append(there)
		_on_hand(found, hand)
		_say_bag(bag)
	_say_staff(number)
	if there != null:
		_say_staff(there.number)
	_say_hands()
	return Refusal.NONE


## Hold `new_staffs` (one per button) with `new_cards` (card ids by slot, per staff; `new_levels` theirs, none: the first; `new_sigils` a list of SigilBase each) on its hands
## in place of the staffs there (items I8: a boss's phase, `Phases`): its Caster's staffs are
## replaced (`Caster.replace_staffs`, each pool full), the staffs that were on hands are gone (not
## into the bag), and each new one gets a new number and the cards its Caster built. The staff bag
## keeps what it holds. Nothing for an empty `new_staffs`.
func replace_hands(new_staffs: Array[StaffBase], new_cards: Array, new_levels: Array = [], new_sigils: Array = []) -> void:
	if new_staffs.is_empty():
		return
	var caster: Caster = actor.caster if actor != null else null
	var changed := PackedInt32Array()
	for at in HANDS:
		if _hands[at] != null:
			changed.append(_hands[at].number)
			_hands[at] = null
	if caster != null:
		caster.replace_staffs(new_staffs, new_cards, new_levels)
	for at in mini(HANDS, new_staffs.size()):
		var stack: ItemStack = null
		if caster != null:
			if not caster.holds(at):
				continue
			stack = ItemStack.of_staff(caster.staff_of(at), caster.cards_of(at))
			stack.levels = stack.fit_levels(caster.levels_of(at))
			if at < new_sigils.size():
				var held: Array[SigilBase] = []
				held.assign(new_sigils[at])
				caster.set_sigils(at, held)
				stack.sigils = caster.sigils_of(at)
		else:
			if new_staffs[at] == null:
				continue
			var cards: Array[StringName] = []
			if at < new_cards.size() and new_cards[at] is Array:
				for id: Variant in new_cards[at]:
					cards.append(StringName(str(id)))
			stack = ItemStack.of_staff(new_staffs[at], cards)
			stack.levels = stack.fit_levels(new_levels[at] if at < new_levels.size() else PackedInt32Array())
		stack.number = _next_number
		_next_number += 1
		_hands[at] = stack
		changed.append(stack.number)
	for number in changed:
		_say_staff(number)
	_say_hands()


## Hold `entry`'s staff on hand `hand` in place of the one there, as a phase puts its staffs on every hand
## (`replace_hands`): the old one is gone, the new one has a full pool and is ready at once. For a body whose
## list is longer than its hands (`AttackPlan`), its AI's to ask. Nothing for a hand it has not.
func take_up(entry: StaffCards, hand: int) -> void:
	var caster: Caster = actor.caster if actor != null else null
	if entry == null or entry.staff == null or caster == null or hand < 0 or hand >= caster.staff_count or not _hand_in_step(hand):
		return
	if _hands[hand] != null:
		var gone: ItemStack = _off_hand(hand)
		_say_staff(gone.number)
	var stack := ItemStack.of_staff(entry.staff, entry.cards)
	stack.levels = stack.fit_levels(entry.levels)
	for sigil: SigilBase in entry.sigils:
		if sigil != null:
			stack.sigils.append(sigil.id)
	stack.number = _next_number
	_next_number += 1
	_on_hand(stack, hand)
	caster.make_ready(hand)
	_say_staff(stack.number)
	_say_hands()


## Lay staff `number` on the ground (off its hand first, with the mana it had), as the class doc
## says. A staff moves whole (the owner, 2026-12-21: "A staff should drop with the cards in it!",
## "Sigils should also drop with a staff. No special cases there either"): its cards and sigils stay
## on it, and whoever takes it up holds it as it was dropped.
func drop_staff(number: int) -> Refusal:
	var gone: ItemStack = give_up(number)
	if gone == null:
		return Refusal.NO_STAFF
	_drop(gone)
	return Refusal.NONE


## Staff `number` taken from it whole, off its hand with the mana it had: the staff, of no number, or null (nothing
## changed) when it has none of that number.
func give_up(number: int) -> ItemStack:
	var found: ItemStack = _staff(number)
	if found == null:
		return null
	var hand: int = hand_of(number)
	if hand >= 0:
		if not _hand_in_step(hand):
			return null
		_off_hand(hand)
		_say_hands()
	else:
		var bag: StringName = ItemKinds.bag_of(ItemKinds.STAFF)
		_stacks(bag).erase(found)
		_say_bag(bag)
	_say_staff(number)
	var gone: ItemStack = found.copy()
	gone.number = NO_STAFF
	return gone


## The numbers of the rolled staffs it owns (run loop RL5b, `ItemStack.rolled`: an elite's), the
## hands' first by button, then the staff bag's.
func rolled_staffs() -> PackedInt32Array:
	var out := PackedInt32Array()
	for stack: ItemStack in _hands:
		if stack != null and stack.rolled != null:
			out.append(stack.number)
	for stack: ItemStack in _stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		if stack.rolled != null:
			out.append(stack.number)
	return out


## Lay one copy of `id` from `bag` on the ground, as the class doc says. A staff is dropped by its
## number (`drop_staff`): asked here, it is NO_ITEM.
func drop(bag: StringName, id: StringName, level: int = ANY_LEVEL) -> Refusal:
	var kind: StringName = ItemKinds.kind_in(bag, id)
	if kind == &"" or kind == ItemKinds.STAFF or count_of(bag, id, level) < 1:
		return Refusal.NO_ITEM
	if not ItemKinds.can(kind, ItemKinds.DROP) and not ItemKinds.can(kind, ItemKinds.DROP_ONE):
		# A kind that is never dropped (none today: everything is, the owner, 2026-11-19): the simulation checks.
		return Refusal.NO_DROP
	var was: Vector2 = _recharge_of(bag, id)
	var lying: ItemStack = null
	if ItemKinds.stacks(kind):
		lying = ItemStack.new()
		lying.kind = kind
		lying.id = id
		lying.count = 1
		# A card keeps its level (run loop RL6a): of ANY_LEVEL, the first stack's in bag order.
		lying.level = _first_stack(bag, id, level).level
		# The copy laid recharges as its stack does (the recharge is the item's).
		lying.join_recharge(_readiest(bag, id))
		_change_count(bag, id, -1, lying.level)
	else:
		# A kind that does not stack: that stack itself goes, with whatever it holds (its recharge
		# too); of several copies, the least ready, so the readiest is kept for a use.
		lying = _least_ready(bag, id)
		_bags[bag].erase(lying)
	_say_bag(bag)
	if kind == ItemKinds.CARD and lying.level == CardLevels.FIRST and lent_of(id) > 0:
		# A lent copy goes first, back to the hub, laid nowhere (`lend_cards`): nothing lent passes to
		# another holder, and what it owns stays its own.
		_lent[id] = lent_of(id) - 1
	else:
		_drop(lying)
	_say_recharge_since(bag, id, was)
	return Refusal.NONE


## True when hand `hand` exists on its Caster (none without one).
func _has_hand(hand: int) -> bool:
	var caster: Caster = actor.caster if actor != null else null
	return caster != null and hand < caster.staff_count


## True when hand `hand` (-1: none) holds a staff here exactly when its Caster's does: false once
## the Caster changed a hand behind the inventory's back (`Caster.replace_staffs`).
func _hand_in_step(hand: int) -> bool:
	var caster: Caster = actor.caster if actor != null else null
	if hand < 0 or caster == null:
		return true
	return (_hands[hand] != null) == caster.holds(hand)


## Take the staff off hand `hand` (it holds one): its Caster's hand is emptied, and the stack keeps
## the mana it had there. Returns the stack; tells nobody.
func _off_hand(hand: int) -> ItemStack:
	var stack: ItemStack = _hands[hand]
	_hands[hand] = null
	var caster: Caster = actor.caster if actor != null else null
	if caster != null:
		var mana: float = caster.empty_hand(hand)
		if mana >= 0.0:
			stack.mana = mana
	return stack


## Put `stack` (a staff off every hand) on the empty hand `hand`, its Caster's hand holding its
## cards and the mana it kept. Tells nobody.
func _on_hand(stack: ItemStack, hand: int) -> void:
	_hands[hand] = stack
	var caster: Caster = actor.caster if actor != null else null
	if caster != null:
		caster.fill_hand(hand, stack.as_staff(), stack.cards, stack.mana, stack.levels)
		caster.set_sigils(hand, _sigil_contents(stack.sigils))


# --- Inside -----------------------------------------------------------------------------

## As its actor's scene and data made it (props W2, `ActorComponent.at_rest`): nothing it holds
## changed since its start, so an untouched body's state hash sums it up with the body.
func at_rest() -> bool:
	return not _edited


# --- Recharging -------------------------------------------------------------------------

## The seconds before `id` of `bag` can be used again (0: ready, or none held): its readiest copy's.
func recharge_left(bag: StringName, id: StringName) -> float:
	var copy: ItemStack = _readiest(bag, id)
	return copy.recharge_left if copy != null else 0.0


## The whole cooldown `id` of `bag` recharges for (0: not recharging): its readiest copy's.
func recharge_whole(bag: StringName, id: StringName) -> float:
	var copy: ItemStack = _readiest(bag, id)
	return copy.recharge_whole if copy != null else 0.0


## `id` of `bag` (its readiest copy) recharges for `seconds` (its use's cooldown; nothing for none).
func start_recharge(bag: StringName, id: StringName, seconds: float) -> void:
	var copy: ItemStack = _readiest(bag, id)
	if copy == null or seconds <= 0.0:
		return
	copy.start_recharge(seconds)
	_edited = true
	_signals.recharge_changed.emit(bag, id)


## True while anything it holds recharges (its body steps it then: `step`). Asked of every actor
## every tick: an inventory untouched since its start (`at_rest`: most foes and props) holds nothing
## recharging, so it answers at once.
func is_recharging() -> bool:
	if not _edited:
		return false
	for bag: StringName in ItemKinds.BAGS:
		for stack: ItemStack in _stacks(bag):
			if stack.is_recharging():
				return true
	return false


## Every item recharging: [bag, id] each, once, in bag and stack order.
func recharging() -> Array:
	var out: Array = []
	for bag: StringName in ItemKinds.BAGS:
		for stack: ItemStack in _stacks(bag):
			if stack.is_recharging() and not out.has([bag, stack.id]):
				out.append([bag, stack.id])
	return out


## Every copy recharging, as a rejoin takes it back (`set_recharges`): [bag, id, left, whole] each,
## in bag and stack order.
func recharges() -> Array:
	var out: Array = []
	for bag: StringName in ItemKinds.BAGS:
		for stack: ItemStack in _stacks(bag):
			if stack.is_recharging():
				out.append([bag, stack.id, stack.recharge_left, stack.recharge_whole])
	return out


## Its copies recharge as `list` says (`recharges`' shape: a rejoining wizard's, Flow's
## `LeftPlayers`): each entry the next ready copy of its bag and id, one it holds none of left out.
func set_recharges(list: Array) -> void:
	for entry: Array in list:
		var bag: StringName = entry[0]
		var id: StringName = entry[1]
		for stack: ItemStack in _stacks(bag):
			if stack.id == id and not stack.is_recharging():
				stack.recharge_whole = float(entry[3])
				stack.recharge_left = minf(float(entry[2]), stack.recharge_whole)
				_edited = true
				_signals.recharge_changed.emit(bag, id)
				break


## Count every recharge down by `delta` (its body's step, the tick's delta): told at each step
## `ItemStack.step_recharge` tells (`recharge_changed`), and once ready.
func step(delta: float) -> void:
	_recharged.clear()
	for bag: StringName in ItemKinds.BAGS:
		for stack: ItemStack in _stacks(bag):
			if stack.step_recharge(delta):
				var key: StringName = _recharge_key(bag, stack.id)
				if not _recharged.has(key):
					_recharged.append(key)
	for key: StringName in _recharged:
		var parts: PackedStringArray = String(key).split("/", true, 1)
		_signals.recharge_changed.emit(StringName(parts[0]), StringName(parts[1]))


## Bag names hold no "/" (`ItemKinds.BAGS`), so the key splits back at its first.
static func _recharge_key(bag: StringName, id: StringName) -> StringName:
	return StringName("%s/%s" % [bag, id])


## The copy of `id` in `bag` with the least recharge left (the first of those), or null for none.
func _readiest(bag: StringName, id: StringName) -> ItemStack:
	var found: ItemStack = null
	for stack: ItemStack in _stacks(bag):
		if stack.id == id and (found == null or stack.recharge_left < found.recharge_left):
			found = stack
	return found


## The copy of `id` in `bag` with the most recharge left (the first of those, so with none
## recharging the first copy), or null for none.
func _least_ready(bag: StringName, id: StringName) -> ItemStack:
	var found: ItemStack = null
	for stack: ItemStack in _stacks(bag):
		if stack.id == id and (found == null or stack.recharge_left > found.recharge_left):
			found = stack
	return found


## What `recharge_left` and `recharge_whole` of `id` in `bag` are now (x, y).
func _recharge_of(bag: StringName, id: StringName) -> Vector2:
	var copy: ItemStack = _readiest(bag, id)
	return Vector2(copy.recharge_left, copy.recharge_whole) if copy != null else Vector2.ZERO


## Tell `recharge_changed` for `id` of `bag` when its recharge is no longer `was` (`_recharge_of`):
## a copy taken mid-recharge, or the recharging one let go.
func _say_recharge_since(bag: StringName, id: StringName, was: Vector2) -> void:
	if _recharge_of(bag, id) != was:
		_signals.recharge_changed.emit(bag, id)


## Say a change (`bag_changed`, `staff_changed`, `hands_changed`); after its start, it is no longer
## as made (`at_rest`).
func _say_bag(bag: StringName) -> void:
	_edited = _edited or _started
	if bag == ItemKinds.bag_of(ItemKinds.RELIC):
		# A worn relic dropped or taken out comes off its slot (`_fit_worn`).
		_fit_worn()
		_say_relics(false)
	_signals.bag_changed.emit(bag)
	if bag == ItemKinds.bag_of(ItemKinds.RELIC):
		# After the bag, so the HUD mirrors the slots against the bag as it is now.
		_signals.worn_changed.emit()


## What its worn relics do, worked out once (RL7c, `RelicEffects`): its own body's Caster is handed it and
## builds its staffs with their grafts and changes at once (RL7a); the other areas hear it in the one
## event (`relics_changed`: Combat its wards and passes, the HUD its signs); then every staff's plan (a
## builder's view: grafts, and the wards that strike its warning signs, RL7b) is told again, and what
## the slots wear (`worn_changed`, unless `tell_worn` is false: the caller tells it). (A re-tell asked after a snapshot, `relics_asked`, reaches the event
## only: the Caster reads the slots in its own `rebuild_derived`, and its compiled staffs are Spells'
## state.)
func _say_relics(tell_worn: bool = true) -> void:
	_edited = _edited or _started
	_free_arms()
	var effects: RelicEffects = relic_effects()
	if actor != null and actor.caster != null:
		actor.caster.set_relic_effects(effects)
	_hand_mover(effects)
	_tell_relics(effects)
	for number: int in numbers():
		_signals.staff_changed.emit(number)
	if tell_worn:
		_signals.worn_changed.emit()


func _say_staff(number: int) -> void:
	_edited = _edited or _started
	_signals.staff_changed.emit(number)


func _say_hands() -> void:
	_edited = _edited or _started
	_signals.hands_changed.emit()



## Put `stack` (a copy of it) in its kind's bag, whatever room there is, and tell nobody: a kind
## that stacks joins its id's stack, any other is a stack a copy, a staff each with a new number.
## Returns the numbers given.
func _put(stack: ItemStack) -> PackedInt32Array:
	var numbered := PackedInt32Array()
	var stacks: Array[ItemStack] = _bags[ItemKinds.bag_of(stack.kind)]
	if ItemKinds.stacks(stack.kind):
		for held: ItemStack in stacks:
			# By (id, level): a card at another level is a stack of its own (run loop RL6a).
			if held.joins(stack):
				held.count += stack.count
				held.join_recharge(stack)
				return numbered
		stacks.append(stack.copy())
		return numbered
	for _copy in stack.count:
		var made: ItemStack = stack.copy()
		made.count = 1
		if made.kind == ItemKinds.STAFF:
			made.number = _next_number
			_next_number += 1
			made.cards = made.fit(made.cards)
			made.levels = made.fit_levels(made.levels)
			numbered.append(made.number)
		stacks.append(made)
	return numbered


func _stacks(bag: StringName) -> Array[ItemStack]:
	if _bags.has(bag):
		return _bags[bag]
	var none: Array[ItemStack] = []
	return none


## The stack of staff `number`, on a hand or in the bag (the inventory's own), or null.
func _staff(number: int) -> ItemStack:
	if number == NO_STAFF:
		return null
	for stack: ItemStack in _hands:
		if stack != null and stack.number == number:
			return stack
	for stack: ItemStack in _stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		if stack.number == number:
			return stack
	return null


## True when `bag` has room for `more` copies.
func _fits(bag: StringName, more: int) -> bool:
	var most: int = capacity_of(bag)
	return most == UNLIMITED or copies(bag) + more <= most


## Change the copies of `id` at `level` in `bag` (a kind that stacks) by `by`: a stack is made for one
## it had none of, and goes when none are left. ANY_LEVEL (only to take: `by` below 0) takes from the
## stacks of `id` in bag order. The caller has checked there are enough.
func _change_count(bag: StringName, id: StringName, by: int, level: int = CardLevels.FIRST) -> void:
	var stacks: Array[ItemStack] = _bags[bag]
	var at: int = 0
	while at < stacks.size():
		if stacks[at].id != id or (level != ANY_LEVEL and stacks[at].level != level):
			at += 1
			continue
		var change: int = by if by >= 0 or level != ANY_LEVEL else maxi(by, -stacks[at].count)
		stacks[at].count += change
		by -= change
		if bag == _carried_bag and id == _carried_id:
			_carried_kept = mini(_carried_kept, maxi(count_of(bag, id), 0))
		if stacks[at].count <= 0:
			stacks.remove_at(at)
		else:
			at += 1
		if by == 0:
			return
	if by > 0:
		var made := ItemStack.new()
		made.kind = ItemKinds.kind_in(bag, id)
		made.id = id
		made.count = by
		if made.kind == ItemKinds.CARD:
			made.level = CardLevels.clamp_level(level)
		stacks.append(made)


## The first stack of `id` in `bag` at `level` (ANY_LEVEL: of any level), in bag order; null for none.
func _first_stack(bag: StringName, id: StringName, level: int) -> ItemStack:
	for stack: ItemStack in _stacks(bag):
		if stack.id == id and (level == ANY_LEVEL or stack.level == level):
			return stack
	return null


## The key a card's change is counted by in `set_cards`: its id and level.
static func _card_key(id: StringName, level: int) -> String:
	return "%s|%d" % [id, level]
