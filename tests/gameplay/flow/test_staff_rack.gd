extends "res://tests/support/suite.gd"
## The hub's rack (kept staffs KS4, docs/milestones/kept-staffs.md; gameplay/flow/staff_rack.gd): a wizard at it takes a
## staff along, in the place of its first one and with that one's cards; one a seat, a staff to one seat; it goes into
## the run exactly as it was left, and hangs on the rack again after it.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var input: Node
var events: EventBus
var tick: TickScript
## The last `rack_told` ([stands, staffs, takes]), and every `rack_refused` ([player, reason]).
var told: Array = []
var refused: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	told = []
	refused = []
	events.rack_told.connect(_on_told)
	events.rack_refused.connect(_on_refused)


func after_each() -> void:
	events.rack_told.disconnect(_on_told)
	events.rack_refused.disconnect(_on_refused)
	flow.stop_run()
	flow.world_parent = null
	root.get_node("Frames").call(&"hold_meta", null)
	root.get_node("Frames").call(&"set_meta_source", Callable(root.get_node("Run"), &"meta_now"))
	for seat in 4:
		input.leave(seat)
	await commands_applied()


func _on_told(stands: bool, _at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array) -> void:
	told = [stands, staffs.size(), takes]


func _on_refused(player: int, reason: StringName) -> void:
	refused.append([player, reason])


## The hub of `seats` players, its rack hung with a Moon staff of 16 slots and a sigil, and a Star staff of 9.
func _land(seats: int = 1) -> void:
	var meta := RunMeta.new()
	for row: Array in [[&"moon", 16, [&"swift"]], [&"star", 9, []]]:
		var kept := KeptStaff.new()
		kept.id = row[0]
		kept.numbers = StaffNumbers.new()
		kept.numbers.slots = row[1]
		kept.numbers.damage_mult = 2.0
		kept.sigils.assign(row[2])
		check(meta.hang(kept), "%s hangs there" % row[0])
	meta.set_heartwood(100)
	root.get_node("Frames").call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


func _bag(seat: int) -> Inventory:
	return (flow.get_wizard(seat) as Actor).inventory


func _to_rack(seat: int) -> void:
	Actor.set_local_place_of(flow.get_wizard(seat), Actor.local_place_of(flow.contents.with_role(StaffRack.ROLE)[0]) + Vector2(-30.0 + 20.0 * seat, 16.0))
	_tick()


func _take(seat: int, peg: int) -> void:
	events.apply_command(&"rack_take_requested", [seat, peg])
	_tick()


## What `bag` holds: its hands' staffs, its staffs' cards and its bags' stacks, for a whole round to compare.
func _holdings(bag: Inventory) -> Array:
	var out: Array = []
	for number: int in bag.hands():
		out.append([bag.staff(number).id, bag.cards_of(number)] if number != Inventory.NO_STAFF else [])
	out.append(bag.stacks_in(ItemKinds.bag_of(ItemKinds.STAFF)).map(func(stack: ItemStack) -> StringName: return stack.id))
	out.append(bag.stacks_in(&"cards").map(func(stack: ItemStack) -> Array: return [stack.id, stack.level, stack.count]))
	return out


func _run_from_stone() -> void:
	var hub := root.get_node("Registry").call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase
	for seat in 4:
		if flow.get_wizard(seat) != null:
			Actor.set_local_place_of(flow.get_wizard(seat), HubRules.area_of(hub.places(), HubRules.ROLE_RUN_START).get_center() + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.apply_command(&"run_requested", [0])
	_tick(Departure.ticks_to(Departure.To.RUN))


func test_a_staff_taken_along_holds_the_build_s_cards() -> void:
	_land()
	check_equal(told, [true, 2, PackedInt32Array([-1, -1, -1, -1])], "the rack is told, nobody has one")
	_take(0, 0)
	check_equal(refused, [[0, StaffRack.REFUSED_REACH]], "not from afar")
	_to_rack(0)
	var bag: Inventory = _bag(0)
	var before: Array = _holdings(bag)
	var first: int = bag.hands()[0]
	var cards: Array[StringName] = bag.cards_of(first).filter(func(id: StringName) -> bool: return id != &"")
	_take(0, 0)
	var held: ItemStack = bag.staff(bag.hands()[0])
	check_equal([held.id, held.peg, held.slots(), held.sigils, held.numbers().damage_mult], [&"moon", 0, 16, [&"swift"] as Array[StringName], 2.0], "on its first hand, as it was left")
	check_equal(bag.cards_of(held.number).filter(func(id: StringName) -> bool: return id != &""), cards, "with that hand's cards")
	check_equal(bag.hand_of(first), Inventory.NO_HAND, "the one it replaces is in the bag")
	check_equal(told[2], PackedInt32Array([0, -1, -1, -1]), "told")
	_take(0, 0)
	check_equal(_holdings(bag), before, "hung back, everything is as it was")
	check_equal(told[2], PackedInt32Array([-1, -1, -1, -1]), "and nobody has one")


func test_one_a_seat_and_a_staff_to_one_seat() -> void:
	_land(2)
	for seat in 2:
		_to_rack(seat)
	_take(0, 0)
	_take(1, 0)
	check_equal(refused, [[1, StaffRack.REFUSED_TAKEN]], "the other player has it")
	_take(0, 1)
	check_equal(told[2], PackedInt32Array([1, -1, -1, -1]), "taking another hangs the first back")
	check_equal(_lent(0), [&"star"], "it holds just the one")
	_take(1, 0)
	check_equal(told[2], PackedInt32Array([1, 0, -1, -1]), "which the other takes now")
	_take(1, 7)
	check_equal(refused.back(), [1, StaffRack.REFUSED_NO_STAFF], "no staff on a bare peg")
	check_equal(_lent(1), [&"moon"], "nothing changed")


func _lent(seat: int) -> Array:
	var out: Array = []
	for number: int in _bag(seat).numbers():
		if _bag(seat).staff(number).is_lent():
			out.append(_bag(seat).staff(number).id)
	return out


## Every card seat `seat` has, in its bag and its staffs, in order.
func _cards(seat: int) -> Array:
	var out: Array = []
	for stack: ItemStack in _bag(seat).stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		for copy in stack.count:
			out.append(String(stack.id))
	for number: int in _bag(seat).numbers():
		for id: StringName in _bag(seat).cards_of(number):
			if id != &"":
				out.append(String(id))
	out.sort()
	return out


func test_another_build_goes_into_the_staff_taken_along() -> void:
	_land()
	_to_rack(0)
	_take(0, 0)
	var stands: Array[Node2D] = Armory._sorted_stands(flow.contents)
	var build: StarterBuild = StarterBuild.all_of(root.get_node("Registry"))[2]
	Actor.set_local_place_of(flow.get_wizard(0), Actor.local_place_of(stands[2]) + Vector2(0.0, 12.0))
	_tick()
	events.apply_command(&"starter_pick_requested", [0, build.id])
	_tick()
	var held: ItemStack = _bag(0).staff(_bag(0).hands()[0])
	check_equal([held.id, held.peg], [&"moon", 0], "the staff is still with it")
	check_equal(held.cards.slice(0, build.staffs[0].cards.size()), build.staffs[0].cards, "holding the new build's cards")
	check_equal([_lent(0), told[2][0]], [[&"moon"], 0], "once, and told")


func test_it_goes_into_the_run_and_hangs_there_again_after_it() -> void:
	_land(2)
	_to_rack(1)
	_take(1, 0)
	var before: Array = _holdings(_bag(1))
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	_tick()
	check_equal(told[0], false, "no rack there")
	var held: ItemStack = _bag(1).staff(_bag(1).hands()[0])
	check_equal([held.id, held.slots(), held.peg, _holdings(_bag(1))[0]], [&"moon", 16, 0, before[0]], "the staff and its cards, in the run")
	check_equal(_lent(0), [], "the other has none")
	# The save's rack goes into the next hub as it went into this one.
	var kept: RunMeta = Sim.found(flow).meta.copy()
	root.get_node("Frames").call(&"set_meta_source", func() -> RunMeta: return kept)
	for seat in 2:
		var health: Health = (flow.get_wizard(seat) as Actor).health
		health.take(health.max_health)
	for i in 600:
		if flow.mode == FlowScript.MODE_HUB:
			break
		_tick()
	_tick(2)
	check_equal(flow.mode, FlowScript.MODE_HUB, "back in the hub")
	check_equal(told, [true, 2, PackedInt32Array([-1, -1, -1, -1])], "both hang there")
	check_equal(_lent(1), [], "and its player holds none")


func test_who_leaves_the_hub_leaves_it_on_the_rack() -> void:
	_land(2)
	_to_rack(1)
	_take(1, 1)
	input.leave(1)
	await commands_applied()
	_tick()
	check_equal(told[2], PackedInt32Array([-1, -1, -1, -1]), "it hangs there again")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	check_equal(_lent(1), [], "and does not come back with its player")


## Two players, two staffs, one tick: each gets its own (four players act in one tick).
func test_two_take_one_each_in_one_tick() -> void:
	_land(2)
	for seat in 2:
		_to_rack(seat)
	for seat in 2:
		events.apply_command(&"rack_take_requested", [seat, seat])
	_tick()
	check_equal([told[2], _lent(0), _lent(1)], [PackedInt32Array([0, 1, -1, -1]), [&"moon"], [&"star"]], "each its own")


## Dropped in the hub it hangs on the rack again, so neither another build nor another taker has it beside one on the floor.
func test_one_dropped_in_the_hub_is_never_had_twice() -> void:
	_land()
	_to_rack(0)
	_take(0, 0)
	var cards: Array = _cards(0)
	events.apply_command(&"bag_drop_requested", [0, ItemKinds.bag_of(ItemKinds.STAFF), &"moon", StaffRack.number_of(0, _bag(0)), (flow.get_wizard(0) as Actor).key(), Inventory.ANY_LEVEL])
	_tick()
	check_equal([_lent(0), told], [[], [true, 2, PackedInt32Array([-1, -1, -1, -1])]], "dropped: it hangs there again")
	check_equal(_cards(0), cards, "and its cards are in the bag")
	var ground: GroundLoadout = (root.get_node("Items") as Object).call(&"ground_now")
	check_equal(ground.count(), 0, "and nothing lies on the floor")
	events.apply_command(&"starter_pick_requested", [0, flow.armory.picks[0]])
	_tick()
	check_equal(_lent(0), [], "another build brings none")


## Grown while a player has it with them (kept staffs KS6), it is so in their hands at once, its cards where they were, and
## the run has it so; undone, what its slots hold no more is in the bag.
func test_one_grown_is_grown_in_its_taker_s_hands() -> void:
	_land(2)
	_to_rack(0)
	_take(0, 1)
	var bag: Inventory = _bag(0)
	var number: int = StaffRack.number_of(1, bag)
	var cards: Array = _cards(0)
	var row: Array[StringName] = bag.cards_of(number)
	var poofs: Array = []
	var poof: Callable = func(_actor: int, _body: Node, at: int) -> void: poofs.append(at)
	events.staff_shown.connect(poof)
	events.apply_command(&"place_act_requested", [1, StaffRack.PLACE, &"grow_slots", 1])
	_tick()
	events.staff_shown.disconnect(poof)
	check_equal([poofs, bag.hand_of(number)], [[], 0], "no staff was swapped, and none is shown as swapped")
	check_equal(bag.staff(number).slots(), 10, "another player grew it: one slot more")
	check_equal(bag.cards_of(number).slice(0, 9), row, "its cards stay")
	check_equal(bag.hand_of(number), 0, "on its hand")
	check_equal(flow.rack.staffs[1].spent, 8, "and on the rack")
	bag.set_cards(number, [] as Array[StringName])
	var last: Array[StringName] = []
	last.resize(10)
	last[9] = bag.stacks_in(ItemKinds.bag_of(ItemKinds.CARD))[0].id
	check_equal(bag.set_cards(number, last), Inventory.Refusal.NONE, "a card in the new slot")
	events.apply_command(&"place_act_requested", [0, StaffRack.PLACE, UngrowRow.ID, 1])
	_tick()
	check_equal([bag.staff(number).slots(), _cards(0)], [9, cards], "undone: no card is lost")
	events.apply_command(&"place_act_requested", [0, StaffRack.PLACE, &"grow_max_mana", 1])
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	check_equal(_bag(0).staff(StaffRack.number_of(1, _bag(0))).numbers().max_mana, 150.0, "it is in the run as it was grown")


## A card the Staffsmith builds in while a player has the staff with them (docs/milestones/staffsmith.md) is on what it
## casts at once, in the hub and in the run.
func test_a_card_built_in_is_cast_from_its_taker_s_hands() -> void:
	_land(2)
	_to_rack(0)
	_take(0, 1)
	var bag: Inventory = _bag(0)
	var number: int = StaffRack.number_of(1, bag)
	var own: int = bag.staff(number).as_staff().built_in.size()
	events.apply_command(&"place_act_requested", [1, Staffsmith.PLACE, OpenPlaceRow.ID, Staffsmith.arg_of(1)])
	_tick()
	var card: StringName = flow.rack.staffs[1].numbers.built_in[0]
	check_equal(bag.staff(number).as_staff().built_in.size(), own + 1, "in the staff it holds")
	check_equal(bag.staff(number).as_staff().built_in[-1].card, card, "the one drawn")
	events.apply_command(&"place_act_requested", [0, Staffsmith.PLACE, AnotherCardRow.ID, Staffsmith.arg_of(1)])
	_tick()
	check(flow.rack.staffs[1].numbers.built_in[0] != card, "another")
	_run_from_stone()
	check_equal(_bag(0).staff(StaffRack.number_of(1, _bag(0))).numbers().built_in, flow.rack.staffs[1].numbers.built_in, "and so in the run")
