extends "res://tests/support/suite.gd"
## An elite's rolled staffs (docs/milestones/run-loop.md, RL5b, "Rolled staffs"; the owner, 2026-12-03:
## "The staffs they use are the staffs that can drop - no extra logic for moving cards etc."; gameplay/
## run/elite_staffs.gd, gameplay/flow, gameplay/actor, gameplay/rewards): Run rolls each elite's staffs
## as the room is filled (more and richer by depth, each a full build: `EliteStaffs`, `staff_roll_elite`,
## keyed by the room, counted by the elite staffs filled) and tells them as plain values in
## `run_room_filled`; the elite stands holding exactly those staffs beside its own (its elite card on its
## own first staff, none moved onto a rolled one) and fights with them; on its death it rarely lays one as it
## was, cards and sigils on, else one of their cards and a pile of coins (`EliteSpoils`; the owner,
## 2026-12-29), and always what a player put on them (`EliteDrops`; a boss's staffs never); a staff lying keeps its numbers through a snapshot,
## and a living elite restored holds its staffs again. On the real autoloads, in CB3's split test map
## (tests/support/biome_maps.gd), as test_special_rooms.gd.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const DT: float = 1.0 / 60.0
const SPITTER: StringName = &"spitter"
const MITE: StringName = &"crypt_mite"
const WEST: int = 1
const EAST: int = 2
## A depth that gives an elite two staffs.
const DEEP: int = EliteStaffs.SECOND_AT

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


## The roll tiers' rules by id, as Run hands them to `EliteStaffs`.
func _rules() -> Dictionary:
	return RunScript.elite_rules(registry)


func _builder() -> StaffBuilder:
	return RunScript.elite_builder(registry, (registry.call(&"run_content") as RunContent).cards)


## One elite's staffs at depth `depth` (rows, as Run tells them), the first the `counter`th of the run,
## with the sigil `sigil` added to the first when given.
func _rows(depth: int, counter: int, sigil: StringName = &"") -> Array:
	var rows: Array = EliteStaffs.rows_of(_rules(), _builder(), Sim.seeded(5), EAST, depth, counter)
	if sigil != &"" and not rows.is_empty():
		var row: Array = rows[0]
		var sigils: PackedStringArray = row[StaffRow.SIGILS]
		if not sigils.has(String(sigil)):
			sigils.append(String(sigil))
		row[StaffRow.SIGILS] = sigils
	return rows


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
	# The moving seat's view darkens first: MoveFade.
	_ticks(2 + MoveFade.STEPS)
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


## The cards lying on the ground.
func _cards_lying() -> Array[StringName]:
	var out: Array[StringName] = []
	for row: GroundItem in items.call(&"lying"):
		if row.stack.kind == ItemKinds.CARD:
			out.append(row.stack.id)
	return out


func _coins_lying() -> int:
	return (root.get_node("Rewards").get(&"_coin_numbers") as PackedInt32Array).size()


## The foes `bodies` fall, an elite's staff falling by `chance` for the while (`EliteSpoils.staff_chance`).
func _kill(bodies: Array[Actor], chance: float) -> void:
	var spoils: EliteSpoils = RewardsScript.SPOILS
	var was: float = spoils.staff_chance
	spoils.staff_chance = chance
	for body: Actor in bodies:
		EventBus.of(root).emit_signal("enemy_died", 0, body, body.position, -1)
	_ticks(2)
	spoils.staff_chance = was


func test_an_elite_s_staffs_are_full_builds_more_and_richer_by_depth() -> void:
	var sim := Sim.seeded(9)
	check_equal([EliteStaffs.count_at(3), EliteStaffs.count_at(EliteStaffs.SECOND_AT), EliteStaffs.count_at(EliteStaffs.THIRD_AT)], [1, 2, 3], "one staff, a second from depth 5, a third from depth 8")
	var rows: Array = EliteStaffs.rows_of(_rules(), _builder(), sim, 3, DEEP, 2)
	check_equal(rows.size(), 2, "two staffs at depth %d" % DEEP)
	for at in rows.size():
		var stack: ItemStack = StaffRow.stack_of(rows[at], registry)
		check(stack != null and stack.rolled != null, "staff %d: a rolled staff, told as plain values" % at)
		var tier: int = LootRules.tier_of(EliteStaffs.tier_weights(DEEP), sim.chance(EliteStaffs.TIER_PURPOSE, 3, 2 + at))
		var want: ItemStack = StaffRoll.roll(_rules()[EliteStaffs.TIER_RULES[tier]], StaffRoll.dice_of(sim, EliteStaffs.PURPOSE, 3, 2 + at))
		check(stack.rolled.same_as(want.rolled), "staff %d: its tier's numbers, staff_roll_elite by room, counted on" % at)
		var built: Array[StringName] = stack.cards.filter(func(id: StringName) -> bool: return id != &"")
		check(not built.is_empty() and built.size() <= mini(EliteStaffs.BUILD_CARDS[tier], stack.slots()), "staff %d: a build of at most its tier's cards (%s)" % [at, built])
	var other: Array = EliteStaffs.rows_of(_rules(), _builder(), sim, 4, DEEP, 2)
	check(other[0] != rows[0], "another room: other staffs")
	# Deeper, richer: the chests' depth shift (RL3b), measured.
	var shallow: float = 0.0
	var deep: float = 0.0
	for n in 400:
		shallow += float(LootRules.tier_of(EliteStaffs.tier_weights(3), sim.chance(EliteStaffs.TIER_PURPOSE, 1, n)))
		deep += float(LootRules.tier_of(EliteStaffs.tier_weights(9), sim.chance(EliteStaffs.TIER_PURPOSE, 1, n)))
	check(deep > shallow, "deeper elites roll richer staffs (%s against %s)" % [deep / 400.0, shallow / 400.0])
	check_equal(EliteStaffs.tier_weights(6), LootRules.tier_weights(0.0, 6, LootRules.CHEST_RICHER), "by the chests' weights at the room's depth")


## The owner, 2026-12-23: elites' staffs were "often having unusable card combinations" (more than half of
## them had a card that did nothing). Read off the compiled staff here, not by `BuildCheck`.
func test_over_thousands_of_rolls_no_staff_has_a_dud() -> void:
	var rules: Dictionary = _rules()
	var builder: StaffBuilder = _builder()
	var rolled: int = 0
	var builds: Dictionary[Array, bool] = {}
	for depth: int in [3, 5, 8, 10]:
		for style: StringName in StaffRecipe.STYLES:
			for at in 130:
				for row: Array in EliteStaffs.rows_of(rules, builder, Sim.seeded(at + 1), at % 40, depth, at * 3, style):
					var stack: ItemStack = StaffRow.stack_of(row, registry)
					rolled += 1
					builds[stack.cards] = true
					var made: CompiledStaff = builder.compiled(stack.cards, stack)
					var well: bool = not made.is_empty() and made.wasted.is_empty()
					for cast: CompiledCast in made.casts:
						well = well and cast.sense.harms() and cast.mana <= stack.numbers().max_mana
					for spell: CompiledSpell in made.nodes:
						well = well and (spell.hit == null or (spell.hit.heal <= 0 and spell.hit.barrier <= 0))
					check(well, "depth %d, %s, roll %d: every card of %s works" % [depth, style, at, stack.cards])
	check(rolled > 2000 and builds.size() > 500, "%d staffs, %d builds" % [rolled, builds.size()])


## Its staffs go together: a wizard at range holding three has a pattern, an aimed one and one for whoever
## comes near, unless one was rolled wild.
func test_an_elite_s_staffs_each_have_a_part() -> void:
	for style: StringName in EliteStaffs.PLANS:
		var plans: Array = EliteStaffs.PLANS[style]
		check_equal(plans.size(), EliteStaffs.count_at(EliteStaffs.THIRD_AT), "%s: a plan for each number of staffs" % style)
		for count in plans.size():
			check_equal((plans[count] as Array).size(), count + 1, "%s: a part for each of %d" % [style, count + 1])
			for roles: Array in plans[count]:
				for role: StringName in roles:
					check(StaffRecipe.ROLES.has(role), "%s is a role" % role)
	check_equal(EliteStaffs.style_of(registry.call(&"get_resource", &"enemies", &"bone_husk") as EnemyBase), StaffRecipe.NEAR, "a husk goes in")
	check_equal(EliteStaffs.style_of(registry.call(&"get_resource", &"enemies", SPITTER) as EnemyBase), StaffRecipe.FAR, "a spitter keeps its range")


## Each staff is filled from a recipe of its own part: with one marked recipe a role, all but the wild ones
## hold the mark of a role their plan names.
func test_each_staff_is_filled_for_its_part() -> void:
	var marks: Dictionary[StringName, StringName] = {StaffRecipe.PATTERN: &"nova", StaffRecipe.AIMED: &"plus_two", StaffRecipe.GROUND: &"curl", StaffRecipe.CLOSE: &"spiral"}
	var recipes: Array[StaffRecipe] = []
	for role: StringName in marks:
		var recipe := StaffRecipe.new()
		recipe.id = role
		recipe.role = role
		recipe.slots = PackedStringArray([marks[role], "bolt"])
		recipes.append(recipe)
	var builder := StaffBuilder.new(_builder().cards, recipes)
	for style: StringName in StaffRecipe.STYLES:
		var plan: Array = EliteStaffs.PLANS[style][2]
		var fits: int = 0
		for at in 40:
			var rows: Array = EliteStaffs.rows_of(_rules(), builder, Sim.seeded(at + 1), EAST, EliteStaffs.THIRD_AT, 0, style)
			for staff in rows.size():
				var held: StringName = StaffRow.stack_of(rows[staff], registry).cards[0]
				fits += int((plan[staff] as Array).any(func(role: StringName) -> bool: return marks[role] == held))
		check(fits >= 85, "%s: all but the wild ones fit their part (%d of 120)" % [style, fits])


## A build takes its own rolls alone: the same staff numbers whatever is built on them, and the same build again.
func test_the_same_rolls_give_the_same_staffs_and_the_build_shifts_no_other_roll() -> void:
	var rules: Dictionary = _rules()
	var bare := StaffBuilder.new(_builder().cards, [] as Array[StaffRecipe])
	for at in 20:
		var rows: Array = EliteStaffs.rows_of(rules, _builder(), Sim.seeded(at + 1), EAST, 8, 0)
		check_equal(EliteStaffs.rows_of(rules, _builder(), Sim.seeded(at + 1), EAST, 8, 0), rows, "seed %d: the same again" % at)
		var others: Array = EliteStaffs.rows_of(rules, bare, Sim.seeded(at + 1), EAST, 8, 0)
		for staff in rows.size():
			check_equal(others[staff][StaffRow.NUMBERS], rows[staff][StaffRow.NUMBERS], "seed %d: its numbers are the build's to read only" % at)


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
	check_equal(StaffRow.stack_of([], registry), null, "an empty row: no staff")


## Checks that `body` holds exactly the staffs of `rows`, as rolled, its own staffs as its data has them.
func _holds_exactly(body: Actor, rows: Array, plain: EnemyBase) -> void:
	var held: PackedInt32Array = body.inventory.rolled_staffs()
	check_equal(held.size(), rows.size(), "%s holds each of its rolled staffs" % body.data.id)
	for at in rows.size():
		var want: ItemStack = StaffRow.stack_of(rows[at], registry)
		var found: bool = false
		for number in held:
			var stack: ItemStack = body.inventory.staff(number)
			if stack.rolled.same_as(want.rolled) and stack.cards == want.cards and stack.sigils == want.sigils:
				found = true
		check(found, "%s's staff %d as rolled: its numbers, cards and sigils, nothing moved onto it" % [body.data.id, at])
		var hand: int = body.rolled_hand(at)
		if hand < 0:
			continue
		check_equal(body.caster.cards_of(hand), want.cards, "%s fights with staff %d's cards exactly" % [body.data.id, at])
		check_equal(body.caster.slot_count(hand), want.rolled.slots, "with its slots")
		check_equal(body.caster.max_mana_of(hand), want.rolled.max_mana, "and its pool")
		check_equal(body.caster.sigils_of(hand), want.sigils, "and its sigils")
	if plain != null and body.caster != null:
		check_equal(body.caster.cards_of(0)[0], body.elite_card, "its elite card stays in front of its own first staff's cards")
		check_equal(body.caster.slot_count(0), plain.staffs[0].staff.slots + 1, "in its slot more, as before")


func test_an_elite_fights_with_exactly_its_staffs_and_lays_one_as_it_was() -> void:
	var spitter_rows: Array = _rows(DEEP, 0, &"cast_on_kill")
	var mite_rows: Array = _rows(3, 2)
	var staffs: Array = [spitter_rows, mite_rows]
	var map: BiomeMap = _start([SPITTER, MITE], [&"faster", &"pierce"], staffs)
	var stood: Array[Actor] = _stand(map)
	check_equal(stood.size(), 2, "both stand")
	var plain: EnemyBase = registry.call(&"get_resource", &"enemies", SPITTER) as EnemyBase
	var plain_mite: EnemyBase = registry.call(&"get_resource", &"enemies", MITE) as EnemyBase
	for body: Actor in stood:
		if body.data.id == SPITTER:
			check_equal(spitter_rows.size(), 2, "the spitter has two staffs at depth %d" % DEEP)
			check_equal([body.rolled_hand(0), body.rolled_hand(1)], [plain.staffs.size(), plain.staffs.size() + 1], "on the hands after its own")
			check(body.caster.next_cast_sense(body.rolled_hand(0)) != null, "it casts with them: its AI plays them as any staff")
			_holds_exactly(body, spitter_rows, plain)
		else:
			# The mite has its swing (the owner, 2026-12-14: no enemy hurts by touch), so a caster:
			# its rolled staff goes on the hand after its swing, as the spitter's after its own.
			check(body.caster != null and body.rolled_hand(0) == plain_mite.staffs.size(), "the mite's rolled staff on the hand after its swing")
			_holds_exactly(body, mite_rows, plain_mite)
	var living: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(living.problems, PackedStringArray(), "the living elites: nothing it cannot save")
	_kill(stood, 1.0)
	var lying: Array[GroundItem] = _staffs_lying()
	check_equal(lying.size(), 2, "each elite laid one of its staffs, never more")
	for ground: GroundItem in lying:
		var found: bool = false
		for row: Array in spitter_rows + mite_rows:
			var want: ItemStack = StaffRow.stack_of(row, registry)
			if ground.stack.rolled != null and ground.stack.rolled.same_as(want.rolled) and ground.stack.cards == want.cards and ground.stack.sigils == want.sigils:
				found = true
		check(found, "%s lies as it was used: its numbers, cards and sigils" % ground.stack.shown_name())
	check(_cards_lying().is_empty(), "and no card beside it")
	var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "nothing it cannot save")
	var before: Array = lying.map(func(row: GroundItem) -> Array: return StaffRow.of(row.stack))
	items.call(&"clear")
	check(_staffs_lying().is_empty(), "the ground cleared")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	var after: Array = _staffs_lying().map(func(row: GroundItem) -> Array: return StaffRow.of(row.stack))
	check_equal(after, before, "a dropped elite staff keeps its numbers, cards and sigils through a snapshot")
	check_equal(living.restore(tick.state_areas(), root), PackedStringArray(), "the living elites restored")
	_ticks(1)
	var again: int = 0
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body == null or body.room != EAST or not body.is_elite():
			continue
		_holds_exactly(body, spitter_rows if body.data.id == SPITTER else mite_rows, plain if body.data.id == SPITTER else plain_mite)
		again += 1
	check_equal(again, 2, "both elites stand again, holding their staffs")


func test_an_elite_gives_one_card_it_fought_with_and_a_pile_of_coins() -> void:
	var rows: Array = _rows(DEEP, 0, &"cast_on_kill")
	var stood: Array[Actor] = _stand(_start([SPITTER], [&"faster"], [rows]))
	var carried: int = stood[0].inventory.carried_kept()
	_kill(stood, 0.0)
	check(_staffs_lying().is_empty(), "no staff")
	var cards: Array[StringName] = _cards_lying()
	check_equal(cards.size(), 1, "one card")
	var had: Array[StringName] = []
	for row: Array in rows:
		had.append_array(StaffRow.stack_of(row, registry).cards)
	check(cards.size() == 1 and had.has(cards[0]), "of a staff it fought with (%s of %s)" % [cards, had])
	check_equal(_coins_lying(), carried + RewardsScript.SPOILS.coins, "its coins and a pile on top")


## A room of many elites pays for the first few to fall: the rest leave only the coins they carried.
func test_only_the_first_few_elites_of_a_room_give_spoils() -> void:
	var most: int = RewardsScript.SPOILS.most_a_room
	var foes: Array[StringName] = []
	var elites: Array[StringName] = []
	var staffs: Array = []
	for at in most + 2:
		foes.append(SPITTER)
		elites.append(&"faster")
		staffs.append(_rows(DEEP, at * 2))
	var stood: Array[Actor] = _stand(_start(foes, elites, staffs))
	check_equal(stood.size(), most + 2, "they stand")
	var carried: int = 0
	for body: Actor in stood:
		carried += body.inventory.carried_kept()
	_kill(stood, 0.0)
	check_equal(_cards_lying().size(), most, "a card each for the first %d" % most)
	check_equal(_coins_lying(), carried + most * RewardsScript.SPOILS.coins, "and a pile")


func test_an_add_gives_no_spoils() -> void:
	var stood: Array[Actor] = _stand(_start([SPITTER], [&"faster"], [_rows(DEEP, 0)]))
	stood[0].is_add = true
	_kill(stood, 1.0)
	check(_staffs_lying().is_empty() and _cards_lying().is_empty() and _coins_lying() == 0, "waves without end give nothing")


## What a player put on a possessed elite falls whatever the elite gives, and nothing of its own with it.
func test_what_a_player_put_on_an_elite_always_falls() -> void:
	for chance: float in [0.0, 1.0]:
		items.call(&"clear")
		var rows: Array = _rows(DEEP, 0)
		var stood: Array[Actor] = _stand(_start([SPITTER], [&"faster"], [rows]))
		var body: Actor = stood[0]
		var bag: Inventory = body.inventory
		var mine: PackedInt32Array = bag.rolled_staffs()
		# A card on its rolled staff (at a level of its own), one left in the bag, a sigil, and a whole staff of the player's.
		bag.add(ItemStack.card(&"rocket", 1, 2))
		bag.add(ItemStack.card(&"rocket", 1, 3))
		bag.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt"))
		var cards: Array[StringName] = bag.cards_of(mine[0])
		var levels: PackedInt32Array = bag.levels_of(mine[0])
		var out: StringName = cards[0]
		cards[0] = &"rocket"
		levels[0] = 2
		check_equal(bag.set_cards(mine[0], cards, levels), Inventory.Refusal.NONE, "the player's card for one of its own")
		check_equal(bag.put_sigil(mine[1], &"cast_when_hurt"), Inventory.Refusal.NONE, "the player's sigil")
		var given: ItemStack = StaffRow.stack_of(_rows(3, 9)[0], registry)
		bag.add(given.copy())
		_kill(stood, chance)
		var staffs: Array[GroundItem] = _staffs_lying()
		var rockets: PackedInt32Array = PackedInt32Array()
		var sigils: int = 0
		for row: GroundItem in items.call(&"lying"):
			if row.stack.kind == ItemKinds.CARD and row.stack.id == &"rocket":
				rockets.append(row.stack.level)
			sigils += 1 if row.stack.kind == ItemKinds.SIGIL else 0
			if row.stack.kind == ItemKinds.STAFF:
				for slot in row.stack.cards.size():
					if row.stack.cards[slot] == &"rocket" and row.stack.level_at(slot) == 2:
						rockets.append(2)
				sigils += 1 if row.stack.sigils.has(&"cast_when_hurt") else 0
		rockets.sort()
		check(rockets.has(2) and rockets.has(3), "both rockets are back at their levels (%s)" % rockets)
		check(sigils >= 1, "and the sigil")
		check(staffs.any(func(row: GroundItem) -> bool: return row.stack.rolled.same_as(given.rolled) and row.stack.cards == given.cards), "and the player's staff, whole")
		check_equal(staffs.size(), 1 + roundi(chance), "beside at most one of its own")
		if chance == 1.0:
			check(not _cards_lying().has(out), "its own %s, moved to the bag, is no player's (%s)" % [out, _cards_lying()])
		if chance == 0.0:
			check(_cards_lying().size() <= 3, "its own %s, moved to the bag, is not given with them (%s)" % [out, _cards_lying()])
		flow.stop_run()
		tick.begin_run()


func test_the_card_an_elite_gives_leans_to_the_rarer_ones() -> void:
	var tiers: Dictionary[StringName, int] = {&"a": LootTier.COMMON, &"b": LootTier.RARE}
	var tier_of: Callable = func(card: StringName) -> int: return tiers[card]
	var cards: Array[StringName] = [&"a", &"a", &"b"]
	var rare: int = 0
	for at in 100:
		rare += 1 if EliteDrops.drawn(cards, RewardsScript.SPOILS, tier_of, float(at) / 100.0) == &"b" else 0
	check(rare > 60, "the rare one of three most of the time (%d of 100)" % rare)
	check_equal(EliteDrops.drawn([], RewardsScript.SPOILS, tier_of, 0.5), &"", "no cards: none")
	check_equal(RewardsScript.SPOILS.problems(), PackedStringArray(), "the numbers are sound")


func test_a_boss_s_staffs_never_drop() -> void:
	# A boss holding a rolled staff drops nothing of it.
	var boss_id: StringName = &""
	for found: Resource in registry.call(&"get_all", &"bosses"):
		boss_id = (found as EnemyBase).id
		break
	if boss_id == &"":
		check(false, "a boss to stand")
		return
	var map: BiomeMap = _start([boss_id], [], [])
	_ticks(1)
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	# The moving seat's view darkens first: MoveFade.
	_ticks(2 + MoveFade.STEPS)
	var boss: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		var body := enemy as Actor
		if body != null and body.data != null and body.data.boss:
			boss = body
	check(boss != null, "the boss stands")
	if boss == null:
		return
	boss.inventory.add(StaffRow.stack_of(_rows(3, 0)[0], registry))
	check_equal(boss.inventory.rolled_staffs().size(), 1, "it holds a rolled staff")
	EventBus.of(root).emit_signal("enemy_died", 0, boss, boss.position, -1)
	_ticks(2)
	check(_staffs_lying().is_empty(), "a boss's staffs never drop")


## `souls` hard to fell (each 1000 health): a test about something else keeps them standing.
func _keep_standing(souls: Array) -> void:
	for soul: Actor in souls:
		if soul.health.max_health < 1000.0:
			soul.health.max_health = 1000.0
			soul.health.reset(1000.0)


## An elite whose rolled staff carries Staff Souls (the owner, 2026-12-04: "Yes, staffs and elites
## too"): the elite never casts that staff; its souls come for it (Entities' unseated part, at most
## PER_ENEMY a staff), on its side and kept by it, its AI's, warning as an enemy's attacks do and going
## for the wizard; and they end with the elite (`enemy_gone`).
func test_an_elite_with_staff_souls_summons_souls_that_fight_the_players_and_end_with_it() -> void:
	var entities: Node = root.get_node("Entities")
	var rows: Array = _rows(3, 0, &"staff_souls")
	check_equal(rows.size(), 1, "one staff at depth 3")
	var map: BiomeMap = _start([SPITTER], [&"faster"], [rows])
	var stood: Array[Actor] = _stand(map)
	check_equal(stood.size(), 1, "the elite stands")
	if stood.is_empty():
		return
	var elite: Actor = stood[0]
	var wizard := flow.get_wizard(0) as Actor
	# Not kept from harm: an invincible wizard is no target (it takes about a third of its health here).
	var hand: int = elite.rolled_hand(0)
	check(hand >= 0, "its rolled staff on a hand")
	check(elite.caster.sigils_of(hand).has(&"staff_souls"), "holding the sigil")
	check(not elite.caster.may_cast(hand), "the elite may not cast that staff")
	check(elite.caster.next_cast_sense(hand) == null, "its AI never weighs it")
	# Its souls stand through the fight (a soul has 1 health, the owner's 2026-12-04): this is about who
	# they are and whom they go for.
	for _i in roundi(SigilBase.MOST_SOULS * 2.5 * 60.0) + 30:
		_ticks(1)
		_keep_standing(entities.call(&"souls_of", elite.id))
	var souls: Array[Actor] = entities.call(&"souls_of", elite.id)
	check_equal(souls.size(), EntitiesScript.PER_ENEMY, "its souls came, the most an enemy's staff has")
	check_equal(entities.call(&"souls_of_staff", elite.id, hand), EntitiesScript.PER_ENEMY, "all of that staff")
	var aimed: int = 0
	for soul: Actor in souls:
		check_equal(soul.team(), elite.team(), "a soul on the elite's side")
		check(soul.team() != wizard.team(), "against the wizards")
		check_equal(soul.belongs_to, elite.id, "belonging to the elite")
		var mind := soul.get_node_or_null(^"Mind") as AIController
		check(mind != null and mind.brain.ward == elite, "an AI kept by the elite (its leash)")
		check(mind != null and mind.brain.warns(), "warning of its attacks as an enemy does")
		check(mind != null and mind.profile.leash > 0.0, "on a leash")
		check(soul.place().distance_to(elite.place()) <= EntitiesScript.SOUL_LEASH, "within its leash of the elite")
	for _i in 120:
		_ticks(1)
		_keep_standing(entities.call(&"souls_of", elite.id))
		for soul: Actor in entities.call(&"souls_of", elite.id):
			var mind := soul.get_node_or_null(^"Mind") as AIController
			if mind != null and mind.brain.target == wizard:
				aimed += 1
	check(aimed > 0, "its souls go for the wizard")
	var its_id: int = elite.id
	# It falls in earnest: its staff may well not (`EliteSpoils`), so the souls must go with the body.
	elite.health.take(elite.health.health + 1000.0)
	await process_frame
	_ticks(2)
	check_equal(entities.call(&"count", EntitiesScript.SOUL, its_id), 0, "its souls end with it")


## A card that says so (`SpellComponent.elites_roll`: a Polymorph) is on no elite's staff, whatever is rolled.
func test_a_card_not_for_elites_is_none_of_theirs() -> void:
	var cards: RewardCards = _builder().cards
	check(not cards.ids.has(&"polymorph") and cards.ids.has(&"bolt"), "an elite's builder has no polymorph to draw")
	check((registry.call(&"run_content") as RunContent).cards.ids.has(&"polymorph"), "a player's rewards have")
