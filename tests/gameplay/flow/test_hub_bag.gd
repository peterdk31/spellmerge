extends "res://tests/support/suite.gd"
## The hub's bag for trying builds (meta progression MP9b, gameplay/flow/hub_bag.gd; the owner,
## 2026-12-16: "the hub's bag holds only the cards this save has unlocked, so unlocking a card also lets
## you try it in the hub"): every wizard in the hub is lent Inventory.DEV_COPIES of every card the run's
## pool holds beside its build, none locked; a card's blueprint built at the table (the place command,
## Progression's `meta_built`) is lent to every wizard there at once and to one made later; the run from
## the circle carries only what each owns, never a lent copy, a lent card built into a staff neither.

const OwnedCards := preload("res://tests/support/owned_cards.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const TABLE: StringName = &"blueprint_table"
const CARDS: StringName = &"cards"

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `place_act_done`'s why.
var done: Array[String] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	done.clear()
	events.place_act_done.connect(_on_done)


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(_seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append(why)


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## The card ids of a fresh save's pool (the core set) and a locked card whose blueprint drops.
func _core() -> Array[StringName]:
	return ContentPool.of(registry, RunMeta.new()).cards().ids


func _locked_card() -> StringName:
	for id: StringName in ContentPool.of(registry, RunMeta.new()).blueprints_unfound():
		if ItemKinds.content(ItemKinds.CARD, id, registry) != null:
			return id
	return &""


## A fresh save's meta with `card`'s blueprint found and Runedust to build it.
func _found(card: StringName) -> RunMeta:
	var meta := RunMeta.new()
	meta.add(RunMeta.BLUEPRINTS, card)
	meta.set_runedust(999)
	return meta


## Every wizard onto the circle, and seat 0's A there: the run starts after the departure.
func _run_from_circle() -> void:
	var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, centre + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		_tick()


func test_a_fresh_saves_hub_lends_every_core_card_and_no_locked_one() -> void:
	_land(RunMeta.new(), 2)
	var core: Array[StringName] = _core()
	var locked: StringName = _locked_card()
	check(not core.is_empty() and locked != &"", "a fresh save has a core set and a locked card")
	var default: StarterBuild = flow.armory.default_of(registry)
	for seat in 2:
		var bag: Inventory = _wizard(seat).inventory
		for id: StringName in core:
			check_equal(bag.lent_of(id), HubBag.COPIES, "seat %d is lent %s" % [seat, id])
		check_equal(bag.count_of(CARDS, locked), 0, "seat %d holds no locked card" % seat)
		check_equal(OwnedCards.ids(bag), default.bag, "seat %d owns its build's bag beside them" % seat)


func test_a_pick_wears_its_build_and_is_lent_the_bag_again() -> void:
	_land(RunMeta.new())
	var other: StarterBuild = StarterBuild.all_of(registry)[1]
	var stands: Array[Node2D] = Armory._sorted_stands(flow.contents)
	Actor.set_local_place_of(_wizard(0), Actor.local_place_of(stands[1]) + Vector2(0.0, 12.0))
	_tick()
	events.call("apply_command", &"starter_pick_requested", [0, other.id])
	_tick()
	check_equal(flow.armory.picks[0], other.id, "the pick is taken")
	var core: Array[StringName] = _core()
	check_equal(_wizard(0).inventory.lent_of(core[0]), HubBag.COPIES, "lent the bag again, once")
	check_equal(OwnedCards.ids(_wizard(0).inventory), other.bag, "beside the build it wears")


func test_a_card_built_at_the_table_is_in_every_hub_bag_at_once_and_a_joiners() -> void:
	var card: StringName = _locked_card()
	_land(_found(card), 2)
	check_equal(_wizard(0).inventory.count_of(CARDS, card), 0, "locked: not in the bag")
	events.call("apply_command", &"place_act_requested", [1, TABLE, card, 0])
	_tick()
	check_equal(done, [""] as Array[String], "built")
	for seat in 2:
		check_equal(_wizard(seat).inventory.count_of(CARDS, card), HubBag.COPIES, "seat %d is lent it on the build's tick" % seat)
		check_equal(_wizard(seat).inventory.lent_of(card), HubBag.COPIES, "lent, not given")
	check_equal(flow.hub_bag.built, [card] as Array[StringName], "kept for a wizard made later")
	input.add_virtual_device(2)
	_tick(2)
	check(_wizard(2) != null, "seat 2 joined the hub")
	check_equal(_wizard(2).inventory.lent_of(card), HubBag.COPIES, "a joiner is lent it too")
	check(not flow.hub_bag.card_built(card, registry, flow.call(&"_pool")), "a card built once is not lent again")
	check_equal(flow.hub_bag.built.size(), 1, "kept once")
	check(not flow.hub_bag.card_built(_core()[0], registry, flow.call(&"_pool")), "nor one the pool holds")
	check(not flow.hub_bag.card_built(&"armory_kit", registry, flow.call(&"_pool")), "nor a hub entry")


func test_the_run_carries_what_each_owns_never_a_lent_copy() -> void:
	var card: StringName = _locked_card()
	_land(_found(card))
	events.call("apply_command", &"place_act_requested", [0, TABLE, card, 0])
	_tick()
	var wizard: Actor = _wizard(0)
	# A lent card built into a staff in the hub: its slot is left empty in the run.
	var number: int = wizard.inventory.hands()[0]
	var slot: int = wizard.inventory.cards_of(number).find(&"")
	check(slot >= 0, "the default's first staff has an empty slot")
	check_equal(wizard.inventory.set_card(number, slot, card), Inventory.Refusal.NONE, "the built card put in a staff")
	var owned: Array = OwnedCards.pairs(wizard.inventory)
	var staff: Array[StringName] = wizard.inventory.cards_of(number)
	_run_from_circle()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var run: Actor = _wizard(0)
	check_equal(OwnedCards.pairs(run.inventory), owned, "the run's bag is what it owned in the hub")
	var lent_none: bool = true
	for id: StringName in _core():
		lent_none = lent_none and run.inventory.lent_of(id) == 0
	check(lent_none, "nothing lent in a run")
	check_equal(run.inventory.count_of(CARDS, card), 0, "the built card stays in the hub")
	staff[slot] = &""
	check_equal(run.inventory.cards_of(run.inventory.hands()[0]), staff, "and off the staff it was put in")


func test_the_cheat_codes_cards_are_given_and_carried() -> void:
	_land(RunMeta.new())
	events.call("apply_command", &"all_cards_requested", [0])
	_tick()
	var bag: Inventory = _wizard(0).inventory
	check_equal(bag.lent_of(_core()[0]), 0, "every card given, none lent")
	check_equal(bag.count_of(CARDS, _locked_card()), Inventory.DEV_COPIES, "locked ones too")


func test_the_built_and_the_lent_survive_a_snapshot() -> void:
	var card: StringName = _locked_card()
	_land(_found(card))
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	events.call("apply_command", &"place_act_requested", [0, TABLE, card, 0])
	_tick()
	check_equal(_wizard(0).inventory.lent_of(card), HubBag.COPIES, "built after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	check(flow.hub_bag.built.is_empty(), "nothing built, as the snapshot holds it")
	check_equal(_wizard(0).inventory.lent_of(card), 0, "nor lent")
	check_equal(_wizard(0).inventory.lent_of(_core()[0]), HubBag.COPIES, "the core set still lent")
