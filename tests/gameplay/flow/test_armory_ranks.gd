extends "res://tests/support/suite.gd"
## The Armory's ranks (meta progression MP11, docs/milestones/meta-progression.md; gameplay/flow/
## armory.gd, `ranks`): a hub whose meta has the Armory Kit built dresses each seat's wizard in its
## build with that many of the build's rank cards in its bag; a rank bought in the hub (the place
## command, Progression's purchase, `meta_built`) hands each wizard there its build's next rank card at
## once; the run from the circle carries them, and its Armory counts the ranks from the run's meta; a
## pick made after a rank is worn with it.

const OwnedCards := preload("res://tests/support/owned_cards.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const KIT: StringName = &"armory_kit"

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `place_act_done` as [seat, why]; every `meta_built` as [id, rank].
var done: Array[Array] = []
var built: Array[Array] = []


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
	built.clear()
	events.place_act_done.connect(_on_done)
	events.meta_built.connect(_on_built)


func after_each() -> void:
	events.place_act_done.disconnect(_on_done)
	events.meta_built.disconnect(_on_built)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


func _on_built(id: StringName, rank: int) -> void:
	built.append([id, rank])


## The hub, its meta `meta` (held, as Progression holds the hub's), for seats 0 to `seats` - 1.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_tick()


## A meta with the Armory Kit at `rank` and `dust` Runedust.
func _meta(rank: int, dust: int = 0) -> RunMeta:
	var meta := RunMeta.new()
	if rank > 0:
		meta.set_rank(KIT, rank)
	meta.set_runedust(dust)
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


func _build(id: StringName) -> StarterBuild:
	return registry.call(&"get_resource", StarterBuild.FOLDER, id) as StarterBuild


## Seat `seat`'s wizard's bag of cards, a copy an entry.
func _bag(seat: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var wizard := flow.get_wizard(seat) as Actor
	if wizard == null:
		return out
	return _sorted(OwnedCards.ids(wizard.inventory))


## `build`'s bag with its first `ranks` rank cards: what a seat wearing it holds.
func _bag_of(build: StarterBuild, ranks: int) -> Array[StringName]:
	var out: Array[StringName] = build.bag.duplicate()
	out.append_array(build.rank_cards_of(ranks))
	return _sorted(out)


## `ids` by name: which cards a bag holds, not where (a card the hub lends already stands in it).
func _sorted(ids: Array[StringName]) -> Array[StringName]:
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


func _buy(seat: int) -> void:
	events.call("apply_command", &"place_act_requested", [seat, &"armory", KIT, 0])
	_tick()


## Seat `seat` picks `build` at its stand.
func _pick(seat: int, build: StringName) -> void:
	var stands: Array[Node2D] = Armory._sorted_stands(flow.contents)
	var at: int = StarterBuild.all_of(registry).map(func(b: StarterBuild) -> StringName: return b.id).find(build)
	Actor.set_local_place_of(flow.get_wizard(seat), Actor.local_place_of(stands[at]) + Vector2(0.0, 12.0))
	_tick()
	events.call("apply_command", &"starter_pick_requested", [seat, build])
	_tick()


## Every wizard onto the stone, and seat 0's A there: the run starts after the departure.
func _run_from_stone() -> void:
	var centre: Vector2 = HubRules.area_of((registry.call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase).places(), HubRules.ROLE_RUN_START).get_center()
	for seat in 4:
		var wizard: Node2D = flow.get_wizard(seat)
		if wizard != null:
			Actor.set_local_place_of(wizard, centre + Vector2(-24.0 + 16.0 * seat, 8.0))
	_tick()
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		_tick()


func test_every_build_has_a_rank_card_for_each_rank_its_staff_can_take() -> void:
	var entry := registry.call(&"get_resource", ContentPool.ENTRY_FOLDER, KIT) as MetaEntry
	check(entry != null and entry.place == &"armory", "the Armory sells its Kit")
	for build: StarterBuild in StarterBuild.all_of(registry):
		check(build.rank_cards.size() >= entry.ranks, "%s has a rank card a rank" % build.id)
		check_equal(build.problems(), PackedStringArray(), "%s's rank cards fit its rank staff" % build.id)
		for card: StringName in build.rank_cards:
			check(registry.call(&"get_resource", &"spells", card) is SpellComponent, "%s's rank card %s is a card" % [build.id, card])


func test_a_hub_with_ranks_built_dresses_every_seat_with_its_rank_cards() -> void:
	_land(_meta(1), 2)
	check_equal(flow.armory.ranks, 1, "the Armory counts the meta's rank")
	var first: StarterBuild = StarterBuild.all_of(registry)[0]
	check_equal(_bag(0), _bag_of(first, 1), "seat 0 wears the default with its first rank card")
	check_equal(_bag(1), _bag_of(first, 1), "and seat 1")
	_pick(1, &"marksman")
	check_equal(_bag(1), _bag_of(_build(&"marksman"), 1), "a pick is worn with its own rank card")


func test_a_hub_with_no_ranks_wears_the_builds_as_they_are() -> void:
	_land(_meta(0))
	check_equal(flow.armory.ranks, 0, "no rank")
	check_equal(_bag(0), _bag_of(StarterBuild.all_of(registry)[0], 0), "the default's bag alone")


func test_a_rank_bought_in_the_hub_hands_every_wizard_its_next_rank_card_and_the_run_carries_it() -> void:
	_land(_meta(0, 100), 2)
	_pick(1, &"warden")
	var first: StarterBuild = StarterBuild.all_of(registry)[0]
	var warden: StarterBuild = _build(&"warden")
	_buy(0)
	check_equal(done.back(), [0, ""], "the first rank bought")
	check(built.has([KIT, 1]), "meta_built told")
	check_equal(flow.armory.ranks, 1, "the Armory wears one rank now")
	check_equal(_bag(0), _bag_of(first, 1), "seat 0 handed its build's first rank card")
	check_equal(_bag(1), _bag_of(warden, 1), "seat 1 the Warden's")
	_buy(1)
	check_equal(done.back(), [1, ""], "the second rank bought, by the other seat")
	check_equal(_bag(0), _bag_of(first, 2), "seat 0 handed its second")
	check_equal(_bag(1), _bag_of(warden, 2), "seat 1 its second")
	_buy(0)
	check(String(done.back()[1]) != "", "a third rank is refused: %s" % done.back()[1])
	check_equal(_bag(0), _bag_of(first, 2), "and hands nothing")
	_pick(0, &"stormcaller")
	check_equal(_bag(0), _bag_of(_build(&"stormcaller"), 2), "a pick after the ranks is worn with both")
	_run_from_stone()
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started from the circle")
	check_equal(flow.armory.ranks, 2, "the run's Armory counts the ranks from the meta the hub held")
	check_equal(_bag(0), _bag_of(_build(&"stormcaller"), 2), "the run carries seat 0's rank cards, once")
	check_equal(_bag(1), _bag_of(warden, 2), "and seat 1's")


func test_a_seat_away_from_the_hub_comes_back_with_the_ranks_built_meanwhile() -> void:
	_land(_meta(0, 100), 2)
	_pick(1, &"warden")
	input.leave(1)
	await commands_applied()
	check(flow.get_wizard(1) == null, "seat 1 left the hub")
	_buy(0)
	check_equal(flow.armory.ranks, 1, "a rank built while it is away")
	input.add_virtual_device(1)
	await commands_applied()
	_tick()
	check_equal(_bag(1), _bag_of(_build(&"warden"), 1), "back with its build's first rank card")


func test_the_ranks_survive_a_snapshot() -> void:
	_land(_meta(0, 100))
	_buy(0)
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	_buy(0)
	check_equal(flow.armory.ranks, 2, "a second rank after the snapshot")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	check_equal(flow.armory.ranks, 1, "the ranks as the snapshot holds them")
	check_equal(_bag(0), _bag_of(StarterBuild.all_of(registry)[0], 1), "and the bag")


func test_a_builds_rank_cards_by_count() -> void:
	var build: StarterBuild = _build(&"marksman")
	var all: Array[StringName] = build.rank_cards
	check_equal(build.rank_cards_of(-1), [] as Array[StringName], "none below 0")
	check_equal(build.rank_cards_of(0), [] as Array[StringName], "none at 0")
	check_equal(build.rank_cards_of(1), all.slice(0, 1), "the first")
	check_equal(build.rank_cards_of(all.size() + 3), all, "every one past their count")
	check(build.ranked(0) == build, "ranked with none: itself")
	var ranked: StarterBuild = build.ranked(all.size())
	var staff: Array[StringName] = all.duplicate()
	staff.append_array(build.staffs[build.rank_staff].cards)
	check_equal(ranked.staffs[build.rank_staff].cards, staff, "every rank card in front of its rank staff's cards")
	check_equal(build.staffs[build.rank_staff].cards.size(), staff.size() - all.size(), "the build itself unchanged")
	var odd: StarterBuild = build.duplicate() as StarterBuild
	odd.rank_staff = 9
	check(odd.ranked(2) == odd, "a rank staff it has not: itself")
	check(not odd.problems().is_empty(), "and a problem")
