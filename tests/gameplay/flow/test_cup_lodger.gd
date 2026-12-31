extends "res://tests/support/suite.gd"
## Who lives in the castle's big teacup (docs/milestones/wizards-castle.md, "Who lives in the cup";
## gameplay/flow/cup_lodger.gd, gameplay/rewards/lodger_gifts.gd), on the real autoloads in its trials: which room it may
## live in, hidden till that room is won, a gift for each player who comes near and never a second, and a snapshot.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const LodgerLooksScript := preload("res://gameplay/feel/lodger_looks.gd")
const LodgerMovesScript := preload("res://gameplay/feel/lodger_moves.gd")
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: TickScript
var input: Node
var rewards: RewardsScript
var events: EventBus
var shown: Array = []
var due: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	rewards = root.get_node("Rewards") as RewardsScript
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	for seat in 2:
		input.add_virtual_device(seat)
	events.hub_requested.emit(0)
	flow.step(DT)
	shown.clear()
	due.clear()
	events.lodger_shown.connect(_on_shown)
	events.lodger_gift_due.connect(_on_due)


func after_each() -> void:
	events.lodger_shown.disconnect(_on_shown)
	events.lodger_gift_due.disconnect(_on_due)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 2:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


func _on_shown(room: int, lodger: StringName, _at: Vector2, _seconds: float, _talk: int) -> void:
	shown.append([room, lodger])


func _on_due(_room: int, _lodger: StringName, player: int, _at: Vector2) -> void:
	due.append(player)


## The trial `run`, from the hub.
func _enter(run: StringName) -> void:
	if flow.mode == FlowScript.MODE_RUN:
		flow.stop_run()
		events.hub_requested.emit(0)
		flow.step(DT)
	events.apply_command(&"dev_run_requested", [0, run])
	await _until(func() -> bool: return flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING)
	check_equal(flow.lodger.id, StringName(String(run).trim_suffix("_trial")), "in %s, with its own lodger" % run)
	for seat in 2:
		_wizard(seat).health.invincible = true
	_ticks(30)


func _until(there: Callable) -> void:
	for i in 900:
		if there.call():
			return
		flow.step(DT)
		await physics_frame
	check(false, "in time")


func _ticks(count: int) -> void:
	for i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## Its room's fight won, group by group, and it is out. Seat 1 stands `other_from_home` from then on, if given: what the
## foes threw while they lived may have shoved a wizard right across the room.
func _win(other_from_home: Vector2 = Vector2.INF) -> void:
	for i in 40:
		for body: Variant in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(body):
				(body as Actor).health.lose(1.0e6)
		_ticks(30)
		if flow.life.has(flow.lodger.room, RoomLife.CLEARED):
			break
	if other_from_home.is_finite():
		_put(1, other_from_home)
	_ticks(roundi(CupLodger.COMES_OUT / DT) + 30)


func _put(seat: int, from_home: Vector2) -> void:
	_wizard(seat).set_local_place(flow.lodger.home() + from_home)


func _gifts(seat: int) -> int:
	return rewards.get(&"_offers").filter(func(offer: RewardOffer) -> bool: return offer.seat == seat and LodgerBase.is_gift(offer.table)).size()


func test_it_hides_until_the_fight_is_won_and_gives_each_player_once() -> void:
	await _enter(&"stirrer_trial")
	check(flow.lodger.home().is_finite(), "it lives somewhere")
	_put(0, Vector2(-30.0, 40.0))
	_put(1, Vector2(300.0, 60.0))
	_ticks(roundi(CupLodger.COMES_OUT / DT) + 30)
	check(not flow.lodger.is_awake(), "asleep while they fight")
	check(shown.all(func(said: Array) -> bool: return said[0] == CupLodger.NONE), "nobody is told of it")
	check_equal(due, [], "and it gives nothing")
	_win(Vector2(300.0, 60.0))
	check(flow.lodger.is_awake(), "awake once it is won")
	check_equal(shown.back(), [flow.lodger.room, &"stirrer"], "and told of")
	check_equal(LodgerMovesScript.NEAR, CupLodger.NEAR, "whoever it climbs out for is given to")
	check_equal(due, [0], "the player beside it is given to; nobody waits for the other")
	check_equal(_gifts(0), 1, "a gift lies there")
	check_equal(_gifts(1), 0, "none for who is away")
	_put(1, Vector2(0.0, CupLodger.NEAR + 20.0))
	_ticks(10)
	check_equal(due, [0], "still too far")
	_put(1, Vector2(0.0, CupLodger.NEAR - 4.0))
	_ticks(60)
	check_equal(due, [0, 1], "the other as they come")
	_put(0, Vector2(-300.0, 60.0))
	_ticks(30)
	_put(0, Vector2(-30.0, 40.0))
	_ticks(60)
	check_equal(due, [0, 1], "never a second one")


func test_every_lodgers_gift_is_a_pick_of_two_different_things_on_open_ground() -> void:
	for id: StringName in LodgerBase.ids_of(root.get_node("Registry")):
		await _enter(StringName("%s_trial" % id))
		_put(0, Vector2(-30.0, 40.0))
		_win()
		check_equal(_gifts(0), 1, "%s gives" % id)
		for offer: RewardOffer in rewards.get(&"_offers"):
			if LodgerBase.is_gift(offer.table):
				check_equal(offer.size(), 2, "%s: two to pick from" % id)
				check(offer.ids[0] != offer.ids[1], "%s: not the same twice (%s)" % [id, offer.ids])
		var grid: RoomGrid = root.get_node("Projectiles").call(&"grid") as RoomGrid
		var spots: Array[Vector2] = []
		for seat in CupLodger.SEATS:
			var spot: Vector2 = flow.lodger.gift_spot(seat)
			check(grid.nearest_ground(spot, CupLodger.GIFT_GROUND).distance_to(spot) < 1.0, "%s: seat %d's lies on open ground" % [id, seat])
			for other: Vector2 in spots:
				check(other.distance_to(spot) > 20.0, "%s: apart from the others' (%s, %s)" % [id, spot - flow.lodger.home(), other - flow.lodger.home()])
			spots.append(spot)


func test_one_run_always_has_the_same_and_runs_differ() -> void:
	await _enter(&"stirrer_trial")
	var ids: Array[StringName] = LodgerBase.ids_of(root.get_node("Registry"))
	var game: Sim = Sim.found(flow)
	var was: int = game.run_seed
	var seen: Dictionary[StringName, bool] = {}
	for run in 40:
		game.run_seed = 1000 + run
		var one := CupLodger.new()
		one.begin(flow.biome, PackedInt32Array([0]), ids, game)
		var again := CupLodger.new()
		again.begin(flow.biome, PackedInt32Array([0]), ids, game)
		check_equal([one.id, one.room, one.talk], [again.id, again.room, again.talk], "the seed's own")
		seen[one.id] = true
	game.run_seed = was
	check_equal(seen.size(), ids.size(), "each of them lives there in some run")


func test_it_never_lives_with_a_boss_nor_beside_a_talker() -> void:
	await _enter(&"stirrer_trial")
	var fight := RoomKind.new()
	var boss := RoomKind.new()
	boss.fill = RoomKind.FILL_BOSS
	var none := PackedInt32Array()
	check_equal(CupLodger.rooms_for(flow.biome, func(_room: int) -> RoomKind: return fight, none), PackedInt32Array([0]), "the room with the cup")
	check_equal(CupLodger.rooms_for(flow.biome, func(_room: int) -> RoomKind: return boss, none), none, "not a boss's")
	check_equal(CupLodger.rooms_for(flow.biome, func(_room: int) -> RoomKind: return fight, PackedInt32Array([0])), none, "not where somebody else talks")
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"))
	check(CupLodger.by_a_talker(map, 0, PackedInt32Array([2])), "nor beside them")
	check(not CupLodger.by_a_talker(map, 1, PackedInt32Array([2])), "a room farther it may")


## What Feel shows of it: as long awake as its room is won, wherever everybody was meanwhile; out for nobody it would
## not give to; and the same one after a restore, where it was.
func test_the_view_keeps_up_with_the_game() -> void:
	var feel: Node = root.get_node("Feel")
	await _enter(&"stirrer_trial")
	var looks := feel.get("_lodgers") as LodgerLooksScript
	for seat in 2:
		_put(seat, Vector2(600.0, 60.0))
	_frames(5)
	check(looks.show_now() == null, "nothing of it in the fight")
	_win()
	# Out of every picture for longer than it takes to wake.
	for i in 300:
		looks.step(DT, Rect2(5000.0, 5000.0, 10.0, 10.0), feel.call(&"_actor_view"), null, 0.0)
	check(looks.show_now() != null and looks.show_now().moves.time > LodgerMovesScript.CLIMBS_AT, "awake though nobody saw it")
	_put(0, Vector2(-30.0, 40.0))
	_wizard(0).health.invincible = true
	_look(looks, 150)
	check(looks.show_now().moves.is_out(), "out to who came")
	var kept := Snapshot.take(tick.state_areas(), root)
	var line: String = looks.show_now().moves.line
	check_equal(kept.restore(tick.state_areas(), root), PackedStringArray(), "restored whole")
	_look(looks, 1)
	check(looks.show_now().moves.is_out() and looks.show_now().moves.line == line, "still out, at the same line")
	events.lodger_shown.emit(CupLodger.NONE, &"", Vector2.ZERO, 0.0, 0)
	_look(looks, 1)
	check(looks.show_now() == null, "gone when told so")


func _frames(count: int) -> void:
	for i in count:
		tick.run(DT)
		root.get_node("Feel").call(&"step", DT)


## `count` frames of the game with the whole world in the picture.
func _look(looks: LodgerLooksScript, count: int) -> void:
	for i in count:
		tick.run(DT)
		looks.step(DT, Rect2(-9000.0, -9000.0, 18000.0, 18000.0), root.get_node("Feel").call(&"_actor_view"), null, 0.0)


func test_a_snapshot_keeps_who_it_gave_to_and_tells_the_view_again() -> void:
	await _enter(&"match_trial")
	_put(0, Vector2(-30.0, 40.0))
	_put(1, Vector2(300.0, 60.0))
	_win()
	var kept := Snapshot.take(tick.state_areas(), root)
	check_equal(kept.problems, PackedStringArray(), "taken whole")
	_put(1, Vector2(30.0, 40.0))
	_ticks(30)
	check_equal(due, [0, 1], "both, by now")
	shown.clear()
	check_equal(kept.restore(tick.state_areas(), root), PackedStringArray(), "restored whole")
	check_equal(flow.lodger.given, 1, "one had been given to")
	check_equal(shown.back(), [flow.lodger.room, &"match"], "and it is told of again")
	_ticks(30)
	check_equal(_gifts(0), 1, "still one gift for the first")


## What a player walks off with, its best choice priced as a shop would, over many rolls late in a run: every lodger's
## within 3 coins of the others', and less than a chamber's chest of cards.
func test_their_gifts_are_worth_about_the_same_and_less_than_a_chest() -> void:
	await _enter(&"stirrer_trial")
	var worths: Dictionary[StringName, float] = {}
	for id: StringName in LodgerBase.ids_of(root.get_node("Registry")):
		worths[id] = _worth(StringName(LodgerBase.GIFT + String(id)), 2)
	var chest: float = _worth(&"chamber_cards", 3)
	check(worths.values().max() - worths.values().min() <= 3.0, "about the same: %s" % worths)
	check(worths.values().max() < chest, "less than a chest's %.1f: %s" % [chest, worths])


## The best choice's price of `choices` from the table `id`, the mean of many rolls (coins).
func _worth(id: StringName, choices: int) -> float:
	const ROLLS: int = 300
	var cards: RewardCards = rewards.call(&"_cards")
	var table: RewardTable = rewards.call(&"_table", id)
	var odds: ChestOdds = rewards.call(&"_chest_odds", cards, &"worth", 0, table.richer)
	odds.tier_weights = LootRules.tier_weights(0.0, 30, LootRules.CHEST_RICHER + table.richer)
	var all: float = 0.0
	for n in ROLLS:
		var offer := RewardOffer.new()
		LodgerGifts.roll(offer, table, choices, Sim.found(flow), 0, n, cards, odds)
		check_equal(offer.size(), choices, "%s offers all it should" % id)
		var best: float = 0.0
		for at in offer.size():
			best = maxf(best, _price(offer, at, cards))
		all += best
	return all / ROLLS


func _price(offer: RewardOffer, at: int, cards: RewardCards) -> float:
	if offer.kinds[at] == &"coin":
		return offer.counts[at]
	var card: int = cards.ids.find(offer.ids[at])
	if card >= 0:
		return Altars.card_price(cards.complexities[card]) * offer.counts[at]
	for line: RewardEntry in (root.get_node("Registry").call(&"get_resource", &"rewards", &"shelf") as RewardTable).entries:
		if line.kind == offer.kinds[at] and line.id == offer.ids[at]:
			return line.price * offer.counts[at]
	check(false, "no shop sells '%s'" % offer.ids[at])
	return 0.0


## In the world run, whose castle has the Corridor, the Kitchen and the Feast among its thirteen rooms, somebody always lives
## in one of their cups.
func test_somebody_lives_in_the_castle_of_a_real_run() -> void:
	for world in 4:
		flow.stop_run()
		seed(world)
		check(flow.start_run(0), "the run starts")
		var map: BiomeMap = flow.biome.map
		var room: int = flow.lodger.room
		check(room >= 0 and map.biome_id_of(room) == &"castle", "world %d: somebody lives in the castle (room %d)" % [world, room])
		if room >= 0:
			check(_wizard(0) != null and flow.lodger.home().is_finite(), "at home")
