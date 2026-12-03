extends "res://tests/support/suite.gd"
## An elite's rolled staff (docs/milestones/run-loop.md, RL5b, "Rolled staffs"; gameplay/run/run.gd,
## gameplay/flow, gameplay/actor, gameplay/rewards): Run rolls each elite's staff as the room is filled
## (`staff_roll_elite`, keyed by the room, counted by the elites filled) and tells it as plain values in
## `run_room_filled`; the elite stands holding it as a stack of its inventory, its elite card on it, on
## the hand after its own staffs, and fights with it; on its death it lays the staff with its cards and
## sigils (a boss's staffs never); the staff lying keeps its numbers through a snapshot. On the real
## autoloads, in CB3's split test map (tests/support/biome_maps.gd), as test_special_rooms.gd.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const SPITTER: StringName = &"spitter"
const MITE: StringName = &"crypt_mite"
const WEST: int = 1
const EAST: int = 2

var flow: FlowScript
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var items: Node
var _sources: Array[Walk] = []


## A seat's frames: it walks `move`, nothing else.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	items = root.get_node("Items")
	_sources.clear()
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		frames.call("set_source", seat, null)
		input.leave(seat)
	frames.call("begin_step", DT)
	flow.stop_run()
	flow.mode = FlowScript.MODE_RUN
	tick.begin_run()


## The elites' rules (`content/staff_rolls/elite.tres`, the crypt's `MapRules.elite_staff`).
func _rules() -> StaffRollRules:
	return registry.call(&"get_resource", StaffRoll.FOLDER, &"elite") as StaffRollRules


## A rolled staff for an elite of card `card`, with the sigil `sigil` on it when given (a row, as Run
## tells it).
func _row(card: StringName, counter: int, sigil: StringName = &"") -> Array:
	var row: Array = RunScript.elite_staff_row(_rules(), card, Sim.seeded(5), EAST, counter)
	if sigil != &"":
		var sigils: PackedStringArray = row[StaffRow.SIGILS]
		sigils.append(String(sigil))
		row[StaffRow.SIGILS] = sigils
	return row


## The split map, the court's fight `east` with elites `elites` holding `staffs` (rows), one seat.
func _start(east: Array[StringName], elites: Array[StringName], staffs: Array) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = &"challenge"
	input.add_virtual_device(0)
	var walk := Walk.new()
	_sources.append(walk)
	frames.call("set_source", 0, walk)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of([]), RoomFight.of(east, 0, 0, 0.0, 0.0, elites, staffs)]
	check(flow.start_biome(0, map, fights), "the biome starts")
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


## The court's elites standing, its gather door passed.
func _stand(map: BiomeMap) -> Array[Actor]:
	_ticks(1)
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	_ticks(2)
	flow.stand_all_now()
	var stood: Array[Actor] = []
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body != null and body.room == EAST:
			stood.append(body)
	return stood


## The staffs lying on the ground.
func _staffs_lying() -> Array[GroundItem]:
	var out: Array[GroundItem] = []
	for row: GroundItem in items.call(&"lying"):
		if row.stack.kind == ItemKinds.STAFF:
			out.append(row)
	return out


func test_run_rolls_each_elite_s_staff_its_card_on_it_by_its_own_purpose() -> void:
	var rules: StaffRollRules = _rules()
	check(rules != null and rules.problems().is_empty(), "the elites' roll tier is there and sound")
	var sim := Sim.seeded(9)
	var row: Array = RunScript.elite_staff_row(rules, &"faster", sim, 3, 2)
	var stack: ItemStack = StaffRow.stack_of(row, registry)
	check(stack != null and stack.rolled != null, "a rolled staff, told as plain values")
	var again: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(sim, RunScript.ELITE_STAFF_PURPOSE, 3, 2))
	check(stack.rolled.same_as(again.rolled), "rolled under staff_roll_elite, keyed by the room, the elites filled its count")
	check_equal(stack.cards[0], &"faster", "its elite card in front")
	check(stack.cards.slice(1).any(func(id: StringName) -> bool: return id != &""), "and a card it fights with (the elites' rules always put one on)")
	var next: PackedFloat64Array = RunScript.elite_staff_row(rules, &"faster", sim, 3, 3)[StaffRow.NUMBERS]
	var other_room: PackedFloat64Array = RunScript.elite_staff_row(rules, &"faster", sim, 4, 2)[StaffRow.NUMBERS]
	check(next != row[StaffRow.NUMBERS] and other_room != row[StaffRow.NUMBERS], "another count, another room: another staff")
	check_equal(StaffRow.stack_of([], registry), null, "an empty row: no staff")


func test_a_staff_row_is_the_stack_again() -> void:
	var stack: ItemStack = StaffRoll.roll(registry.call(&"get_resource", StaffRoll.FOLDER, &"fabled") as StaffRollRules, StaffRoll.dice_of(Sim.seeded(3), &"staff_roll_chest", 0, 0))
	stack.sigils.append(&"cast_on_kill")
	var again: ItemStack = StaffRow.stack_of(StaffRow.of(stack), registry)
	check(again.rolled.same_as(stack.rolled), "its numbers and name")
	check_equal(again.staff, stack.staff, "its head")
	check_equal(again.cards, stack.cards, "its cards")
	check_equal(again.sigils, stack.sigils, "its sigils")
	var bad: Array = StaffRow.of(stack)
	var numbers: PackedFloat64Array = bad[StaffRow.NUMBERS]
	numbers[1] = -5.0
	bad[StaffRow.NUMBERS] = numbers
	check_equal(StaffRow.stack_of(bad, registry), null, "numbers out of a staff's ranges: none")


func test_an_elite_fights_with_its_rolled_staff_and_lays_it_with_its_cards_and_sigils() -> void:
	var staffs: Array = [_row(&"faster", 0, &"cast_on_kill"), _row(&"pierce", 1)]
	var map: BiomeMap = _start([SPITTER, MITE], [&"faster", &"pierce"], staffs)
	var stood: Array[Actor] = _stand(map)
	check_equal(stood.size(), 2, "both stand")
	var plain: EnemyBase = registry.call(&"get_resource", &"enemies", SPITTER) as EnemyBase
	for body: Actor in stood:
		var at: int = 0 if body.data.id == SPITTER else 1
		var want: ItemStack = StaffRow.stack_of(staffs[at], registry)
		var hand: int = body.elite_hand()
		if body.caster == null:
			# A foe that casts nothing (the mite) carries its staff in its bag.
			check_equal(hand, -1, "%s: no hand" % body.data.id)
			var carried: PackedInt32Array = body.inventory.rolled_staffs()
			check(carried.size() == 1 and body.inventory.staff(carried[0]).rolled.same_as(want.rolled), "%s carries it in its bag" % body.data.id)
			continue
		check_equal(hand, body.data.staffs.size(), "%s: its rolled staff on the hand after its own" % body.data.id)
		var held: ItemStack = body.inventory.staff(body.inventory.hands()[hand])
		check(held != null and held.rolled != null and held.rolled.same_as(want.rolled), "%s holds it as a stack of its inventory, its numbers the roll's" % body.data.id)
		check_equal(body.caster.cards_of(hand), want.cards, "its Caster casts its cards, its elite card first")
		check_equal(body.caster.slot_count(hand), want.rolled.slots, "with its slots")
		check_equal(body.caster.max_mana_of(hand), want.rolled.max_mana, "and its pool")
		check(body.caster.next_cast_sense(hand) != null, "it casts something: its AI plays it as any staff")
		check_equal(body.caster.sigils_of(hand), want.sigils, "its sigils on it")
		if body.data.id == SPITTER:
			check_equal(body.caster.slot_count(0), plain.staffs[0].staff.slots, "its own staff takes no card more now")
			check_equal(body.caster.cards_of(0), plain.staffs[0].cards, "and keeps its own cards")
	var snapshot: Snapshot = null
	# The elites standing, saved: after they die and the save is restored they hold their staffs again.
	var living: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(living.problems, PackedStringArray(), "the living elites: nothing it cannot save")
	for body: Actor in stood:
		EventBus.of(root).emit_signal("enemy_died", 0, body, body.position, -1)
	_ticks(2)
	var lying: Array[GroundItem] = _staffs_lying()
	check_equal(lying.size(), 2, "each elite laid its staff")
	for at in staffs.size():
		var want: ItemStack = StaffRow.stack_of(staffs[at], registry)
		var found: bool = false
		for row: GroundItem in lying:
			if row.stack.rolled != null and row.stack.rolled.same_as(want.rolled) and row.stack.cards == want.cards and row.stack.sigils == want.sigils:
				found = true
		check(found, "staff %d lies with its numbers, cards and sigils" % at)
	snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "nothing it cannot save")
	var before: Array = lying.map(func(row: GroundItem) -> Array: return StaffRow.of(row.stack))
	items.call(&"clear")
	check(_staffs_lying().is_empty(), "the ground cleared")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	var after: Array = _staffs_lying().map(func(row: GroundItem) -> Array: return StaffRow.of(row.stack))
	check_equal(after, before, "a dropped elite staff keeps its numbers, cards and sigils through a snapshot")
	var back: Array[GroundItem] = _staffs_lying()
	check(not back.is_empty() and back[0].stack.rolled != null, "rolled again after the restore")
	check_equal(living.restore(tick.state_areas(), root), PackedStringArray(), "the living elites restored")
	_ticks(1)
	var again: int = 0
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body == null or body.room != EAST or not body.is_elite():
			continue
		var want: ItemStack = StaffRow.stack_of(staffs[0 if body.data.id == SPITTER else 1], registry)
		var held: PackedInt32Array = body.inventory.rolled_staffs()
		check(held.size() == 1 and body.inventory.staff(held[0]).rolled.same_as(want.rolled), "%s holds its rolled staff again" % body.data.id)
		var hand: int = body.elite_hand()
		if hand >= 0:
			check_equal(body.caster.cards_of(hand), want.cards, "%s's Caster casts its cards again" % body.data.id)
			check_equal(body.caster.slot_count(hand), want.rolled.slots, "with its slots")
			check_equal(body.caster.sigils_of(hand), want.sigils, "and its sigils")
		again += 1
	check_equal(again, 2, "both elites stand again")


func test_a_boss_s_staffs_never_drop() -> void:
	# A boss holding a rolled staff (as an elite would) drops nothing of it.
	var boss_id: StringName = &""
	for found: Resource in registry.call(&"get_all", &"bosses"):
		boss_id = (found as EnemyBase).id
		break
	if boss_id == &"":
		check(false, "a boss to stand")
		return
	var map: BiomeMap = _start([boss_id], [&"faster"], [_row(&"faster", 0)])
	_ticks(1)
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	_ticks(2)
	var boss: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body != null and body.data != null and body.data.boss:
			boss = body
	check(boss != null, "the boss stands")
	if boss == null:
		return
	# A boss stands with no elite card, so no rolled staff of its own: give it one, as a test may.
	var stack: ItemStack = StaffRow.stack_of(_row(&"faster", 1), registry)
	boss.inventory.add(stack)
	check_equal(boss.inventory.rolled_staffs().size(), 1, "it holds a rolled staff")
	EventBus.of(root).emit_signal("enemy_died", 0, boss, boss.position, -1)
	_ticks(2)
	check(_staffs_lying().is_empty(), "a boss's staffs never drop")
