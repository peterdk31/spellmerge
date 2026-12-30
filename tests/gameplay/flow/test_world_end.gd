extends "res://tests/support/suite.gd"
## The run's end and the boss's invitation in a world of two biomes (open-world OW12,
## docs/milestones/open-world.md, decisions 16 and 17), on the real autoloads:
## - the last gate (the portal home of the last boss's room to be cleared) stands nowhere until every
##   biome's boss is down; once open it counts its own biome's standing wizards
##   and brings every other standing wizard from anywhere (another biome), its target laid first, and
##   its portal ends the run (a departure for the hub, won);
## - a biome's boss gate opens with the wizards of its biome at it and moves nobody else; every other
##   standing wizard is offered the prompt (`boss_join_offered`);
## - the prompt taken (`boss_join_requested`) teleports that wizard into the boss's room, its spot laid
##   first; after the seal a take is refused;
## - a biome's scale is fixed as it is first entered: its world depth's base plus a step a boss down,
##   never shifting after.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
const SEED: int = 1

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var _offered: Array = []
var _teleported: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_offered.clear()
	_teleported.clear()
	events.boss_join_offered.connect(_on_offered)
	events.wizard_teleported.connect(_on_teleported)
	input.add_virtual_device(0)
	input.add_virtual_device(1)


func after_each() -> void:
	events.boss_join_offered.disconnect(_on_offered)
	events.wizard_teleported.disconnect(_on_teleported)
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_offered(seat: int, room: int, seconds: float) -> void:
	_offered.append([seat, room, seconds])


func _on_teleported(seat: int, _from: Vector2, to: Vector2) -> void:
	_teleported.append([seat, flow.laying.ready_at(to, flow.biome.laid_set())])


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## Seat `seat`'s wizard put at `at` (world).
func _put(seat: int, at: Vector2) -> void:
	_wizard(seat).set_local_place(at)
	_wizard(seat).velocity = Vector2.ZERO


func _ticks(count: int) -> void:
	for _tick in count:
		tick.run(DT)


## The world of two biomes started for seats 0 and 1, no fights; null when it did not start.
func _begin() -> WorldWalk:
	var walk := WorldWalk.new(root)
	if not walk.begin(SEED):
		return null
	return walk


## The middle of the second biome's rest room (its first room).
func _far(walk: WorldWalk) -> Vector2:
	return flow.biome.room_rect(walk.map.first_room(1)).get_center()


## The last offer told to seat `seat` ([room, seconds]; [-1, 0] for none told).
func _offer_of(seat: int) -> Array:
	for at in range(_offered.size() - 1, -1, -1):
		if _offered[at][0] == seat:
			return [_offered[at][1], _offered[at][2]]
	return [-1, 0.0]


## Seat 0 at the start biome's boss gate's door (on its bridge), seat 1 standing in the second biome's
## rest room; ticked until the gate opened (or `most` ticks). The boss's room.
func _open_boss_gate(walk: WorldWalk, most: int = 240) -> int:
	var boss: int = walk.boss_room(0)
	var door: int = flow.gates.door_rooms.find(boss)
	check(door >= 0 and flow.gates.rule_of(boss) == GatherDoors.RULE_GATE, "the start biome's boss room has its gate")
	_put(1, _far(walk))
	_ticks(30)
	check_equal(_wizard(1).room, walk.map.first_room(1), "seat 1 stands in the second biome's rest room")
	_put(0, flow.biome.bridge_rect(flow.gates.door_bridges[door]).get_center())
	for _tick in most:
		tick.run(DT)
		if flow.gates.is_open(boss):
			break
	return boss


func test_a_boss_gate_moves_only_the_wizards_at_it_and_offers_the_rest() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var boss: int = _open_boss_gate(walk)
	check(flow.gates.is_open(boss), "the gate opens with the one wizard of its biome at it: the other, in another biome, is not waited for")
	check_equal(_wizard(0).room, boss, "the wizard at it is brought in")
	check_equal(_wizard(1).room, walk.map.first_room(1), "the wizard in another biome is moved nowhere")
	check(_teleported.is_empty(), "nobody teleported")
	tick.run(DT)
	check_equal(_offer_of(1)[0], boss, "the far wizard is offered to join the boss")
	check(float(_offer_of(1)[1]) > 0.0 and float(_offer_of(1)[1]) <= BossJoins.SEAL_SECONDS, "with the seconds before the seal")
	check_equal(_offer_of(0)[0], -1, "the wizard in the boss's room is offered nothing")


func test_the_prompt_taken_teleports_in_until_the_seal_and_is_refused_after() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var boss: int = _open_boss_gate(walk)
	tick.run(DT)
	events.call(&"apply_command", &"boss_join_requested", [1])
	check_equal(flow.boss_joins.wanted[1], 1, "the take is kept while offered")
	for _tick in 30:
		tick.run(DT)
		if _wizard(1).room == boss:
			break
	check_equal(_wizard(1).room, boss, "the far wizard is teleported into the boss's room")
	check_equal(_teleported.size(), 1, "told once")
	check(not _teleported.is_empty() and _teleported[0][0] == 1 and bool(_teleported[0][1]), "its spot laid before it moved")
	check_equal(flow.boss_joins.wanted[1], 0, "its wish is done")
	check_equal(_offer_of(1)[0], -1, "and it is offered nothing more")
	# Another world: the far wizard waits past the seal.
	flow.stop_run()
	_offered.clear()
	_teleported.clear()
	walk = _begin()
	boss = _open_boss_gate(walk)
	check(flow.boss_joins.is_open(), "the invitation stands")
	_ticks(ceili(BossJoins.SEAL_SECONDS / DT) + 2)
	check(not flow.boss_joins.is_open(), "the seal closed")
	check_equal(_offer_of(1)[0], -1, "the prompt is gone after the seal")
	events.call(&"apply_command", &"boss_join_requested", [1])
	_ticks(10)
	check_equal(flow.boss_joins.wanted[1], 0, "a take after the seal is refused")
	check_equal(_wizard(1).room, walk.map.first_room(1), "and moves nobody")
	check(_teleported.is_empty(), "nobody teleported")


func test_the_last_gate_opens_only_with_every_boss_down() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var boss: int = walk.boss_room(0)
	var later: int = walk.boss_room(1)
	check(flow.gates.portal_room == GatherDoors.NONE, "no last gate stands anywhere from the start")
	flow.call(&"_enter_biome_room", boss)
	check(flow.life.has(boss, RoomLife.CLEARED), "the start biome's boss is down")
	check(flow.gates.portal_room == GatherDoors.NONE, "still none: the second biome's boss lives")
	# Both wizards stand where it would open: nothing happens.
	var middle: Vector2 = flow.biome.room_rect(boss).get_center()
	_put(0, middle)
	_put(1, middle + Vector2(6.0, 0.0))
	_ticks(30)
	check(not flow.departure.is_under_way(), "the run goes on")
	flow.call(&"_enter_biome_room", later)
	check(flow.gates.portal_room == later, "the last boss down opens the last gate where it fell, in the second biome")
	middle = flow.gates.portal_area.get_center()
	_put(0, middle)
	_put(1, middle + Vector2(6.0, 0.0))
	_ticks(2)
	check(flow.departure.is_under_way() and flow.departure.won, "every wizard in it: the run is won, the party departs for the hub")


func test_the_last_gate_brings_every_standing_wizard_and_its_portal_ends_the_run() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	_put(1, _far(walk))
	_ticks(30)
	flow.call(&"_enter_biome_room", walk.boss_room(1))
	flow.call(&"_enter_biome_room", walk.boss_room(0))
	check(flow.gates.portal_room != GatherDoors.NONE, "every boss down: the last gate opens")
	_put(0, flow.gates.portal_area.get_center())
	# The moving seats' views darken first: MoveFade.
	_ticks(MoveFade.STEPS)
	check_equal(flow.fades.darkness[1], MoveFade.STEPS, "the brought wizard's view darkens first")
	check(not flow.gates.portal_area.has_point(_wizard(1).local_place()), "nobody brought while it darkens")
	tick.run(DT)
	check(not flow.departure.is_under_way(), "one wizard in it does not end the run: the other is brought first")
	check(flow.gates.portal_area.has_point(_wizard(1).local_place()) and _wizard(1).is_spawning(), "the wizard in the other biome is brought into the last gate, materializing")
	tick.run(DT)
	check(not flow.departure.is_under_way(), "the run waits while it materializes: it is seen arriving")
	for _tick in 90:
		tick.run(DT)
		if flow.departure.is_under_way():
			break
	check(not _teleported.is_empty() and _teleported[0][0] == 1 and bool(_teleported[0][1]), "its spot laid before it moved")
	check(flow.departure.is_under_way() and flow.departure.won, "its portal ends the run, won")
	var outcome: Array = []
	var hear := func(victory: bool) -> void: outcome.append(victory)
	events.run_outcome_reached.connect(hear)
	_ticks(Departure.TICKS + 2)
	events.run_outcome_reached.disconnect(hear)
	check_equal(outcome, [true], "the run's end is told won, as every run's end")


## Open-world OW13: the last gate brings a wizard out of a pocket world too ("from anywhere"), and the
## pocket, cleared and empty then, closes behind it.
func test_the_last_gate_brings_a_wizard_out_of_a_pocket() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = walk.map.pocket_sources.find(PocketMaker.shard_source(0))
	check(pocket >= 0, "the world keeps a shard's pocket")
	events.pocket_open_requested.emit(_wizard(1).id, _wizard(1).place(), &"curio", &"rift_shard")
	tick.run(DT)
	check(flow.pockets.is_open(pocket), "a shard opened it")
	var span: Vector2i = PocketWorlds.rooms_of(walk.map, pocket)
	_put(1, flow.pockets.entries[pocket] + Vector2(40.0, 0.0))
	_ticks(2)
	_put(1, flow.pockets.entries[pocket])
	for _tick in 60:
		tick.run(DT)
		if walk.map.pocket_of(_wizard(1).room) == pocket:
			break
	check_equal(walk.map.pocket_of(_wizard(1).room), pocket, "seat 1 stands in the pocket")
	# Its rooms cleared with the wizard in it: it stays open while anyone is in it.
	for room in range(span.x, span.y):
		flow.life.set_flag(room, RoomLife.CLEARED, true)
	flow.call(&"_enter_biome_room", walk.boss_room(1))
	flow.call(&"_enter_biome_room", walk.boss_room(0))
	check(flow.gates.portal_room != GatherDoors.NONE, "every boss down: the last gate opens")
	_put(0, flow.gates.portal_area.get_center())
	for _tick in 90:
		tick.run(DT)
		if flow.departure.is_under_way():
			break
	check(flow.gates.portal_area.has_point(_wizard(1).local_place()), "the wizard in the pocket is brought into the last gate")
	check(flow.departure.is_under_way() and flow.departure.won, "and the run ends, won")
	check_equal(flow.pockets.states[pocket], PocketWorlds.GONE, "the pocket, cleared and empty, closed behind it")


func test_the_last_gate_never_pulls_a_wizard_out_of_a_sealed_fight() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	_put(1, _far(walk))
	_ticks(30)
	flow.call(&"_enter_biome_room", walk.boss_room(1))
	flow.call(&"_enter_biome_room", walk.boss_room(0))
	var far: int = walk.map.first_room(1)
	flow.life.set_flag(far, RoomLife.SEALED, true)
	_put(0, flow.gates.portal_area.get_center())
	_ticks(20)
	check_equal(_wizard(1).room, far, "a wizard sealed in a fight stays")
	check(not flow.departure.is_under_way(), "and the run waits for it")
	flow.life.set_flag(far, RoomLife.SEALED, false)
	for _tick in 90:
		tick.run(DT)
		if flow.departure.is_under_way():
			break
	check(flow.departure.is_under_way(), "once its seal opens it is brought and the run ends")


func test_a_biome_s_scale_is_fixed_at_its_first_entry() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var map: BiomeMap = walk.map
	# The walk's map is made by hand: give it the crypt's steps.
	var crypt: RunDefinition = WorldWalk.crypt_holding(root.get_node("Registry"), 2)
	map.world_steps = PackedFloat32Array([crypt.world.depth_step, crypt.world.boss_step])
	flow.biome.map.world_steps = map.world_steps
	check(crypt.world.depth_step > 0.0 and crypt.world.boss_step > 0.0, "the crypt's world has both steps")
	check_equal(flow.world_scaling.scale_of(0), 1.0, "the start biome, entered with no boss down, is at 1")
	flow.call(&"_enter_biome_room", walk.boss_room(0))
	var scaled: Array = []
	var hear := func(scale: float) -> void: scaled.append(scale)
	events.run_room_scaled.connect(hear)
	flow.life.fights[map.first_room(1)].scale = 2.0
	flow.call(&"_enter_biome_room", map.first_room(1))
	var want: float = WorldRules.biome_scale(1, 1, crypt.world.depth_step, crypt.world.boss_step)
	check_equal(flow.world_scaling.scale_of(1), want, "the second biome: its world depth's base plus a step for the boss down at its first entry")
	flow.call(&"_scale_for", map.first_room(1))
	events.run_room_scaled.disconnect(hear)
	check(not scaled.is_empty() and is_equal_approx(float(scaled.back()), 2.0 * want), "a fight of it is scaled by its biome's scale")
	flow.call(&"_enter_biome_room", walk.boss_room(1))
	check_equal(flow.world_scaling.scale_of(1), want, "fixed: a boss falling later changes nothing")
	check_equal(flow.world_scaling.scale_of(0), 1.0, "nor the start biome's")


func test_a_gather_door_and_the_gate_count_only_their_own_biome() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var boss: int = walk.boss_room(0)
	var far: int = walk.map.first_room(1)
	_put(1, _far(walk))
	_ticks(30)
	# A sealed fight in the other biome holds its wizard: the start biome's gate is not held by it.
	flow.life.set_flag(far, RoomLife.SEALED, true)
	check(not bool(flow.call(&"_gate_held", boss)), "a seal in another biome does not hold the gate")
	check_equal(int(flow.call(&"_wizard_biome", _wizard(1))), 1, "the far wizard counts in its own biome")
	check_equal(int(flow.call(&"_wizard_biome", _wizard(0))), 0, "the near one in the start biome")
	flow.life.set_flag(far, RoomLife.SEALED, false)


func test_the_invitation_holds_a_wish_past_the_seal_and_refuses_a_second_take() -> void:
	var joins := BossJoins.new()
	var always := func(_seat: int) -> bool: return true
	joins.open(5)
	check(joins.take(2, always), "offered: taken")
	check(not joins.take(2, always), "a second take while its wish waits is refused")
	joins.step(BossJoins.SEAL_SECONDS + 1.0)
	check(not joins.is_open(), "sealed")
	check_equal(joins.room, 5, "a wish taken in time keeps the invitation until its move")
	check(not joins.take(3, always), "a take after the seal is refused")
	joins.drop(2)
	joins.step(1.0 / 60.0)
	check_equal(joins.room, BossJoins.NONE, "once the wish is done the invitation is over")


func test_a_run_of_one_biome_offers_nobody() -> void:
	var walk := WorldWalk.new(root)
	check(walk.begin(SEED, 1), "a world of one biome starts")
	var boss: int = walk.boss_room(0)
	var door: int = flow.gates.door_rooms.find(boss)
	_put(1, flow.biome.room_rect(0).get_center())
	_put(0, flow.biome.bridge_rect(flow.gates.door_bridges[door]).get_center())
	for _tick in 240:
		tick.run(DT)
		if flow.gates.is_open(boss):
			break
	_put(1, flow.biome.bridge_rect(flow.gates.door_bridges[door]).get_center())
	for _tick in 240:
		tick.run(DT)
		if flow.gates.is_open(boss):
			break
	check(flow.gates.is_open(boss), "the gate opens with every wizard at it, as always")
	_ticks(2)
	check_equal(flow.boss_joins.room, BossJoins.NONE, "no invitation in a run of one biome")
	for offer: Array in _offered:
		check_equal(offer[1], -1, "nobody offered")
