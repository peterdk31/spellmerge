extends "res://tests/support/suite.gd"
## The staffs behind a deed (`StaffFinds`, docs/milestones/wizard-boss.md, "What you get"): the Favourite lies in chests
## only on a save that beat the wizard, surely in the first chest of the first run after, then about as rarely as a
## fabled staff and in a fabled one's place, at most once a run, and taken it is the staff of its file.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const FIND: StringName = &"favourite_staff"
const DEED: StringName = &"wizard_downed"

var _world: Fixture
var _rewards: RewardsScript
var _laid: Array[StringName] = []


func after_each() -> void:
	_end()


func _end() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	if _world != null:
		_world.free_all()
	_world = null


## A fresh game on `seed` of a save that did DEED (`won`) and in which the staff lay before (`lay`).
func _start(seed: int, won: bool, lay: bool) -> void:
	_end()
	_laid.clear()
	_world = Fixture.new(root)
	_world.bus.find_laid.connect(func(id: StringName) -> void: _laid.append(id))
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(seed)
	var meta: RunMeta = RunMeta.everything()
	if won:
		meta.add(RunMeta.DEEDS, DEED)
	if lay:
		meta.add(RunMeta.FINDS, FIND)
	_rewards.sim.meta = meta
	root.add_child(_rewards)
	_world.wizard(0, Vector2(-400, 0))


func _chest(room: int, table: StringName) -> RewardOffer:
	_world.bus.room_rewards_due.emit(room, table, PackedVector2Array())
	_rewards.step(Fixture.STEP)
	return _rewards._offers.back()


static func _place_of(offer: RewardOffer) -> int:
	return offer.ids.find(FIND)


func test_without_the_deed_it_never_lies() -> void:
	_start(7, false, false)
	for room in 60:
		check(_place_of(_chest(room + 1, &"secret")) < 0, "room %d's chest has none" % (room + 1))
	check(_laid.is_empty(), "and none is told")


func test_the_first_chest_after_the_deed_holds_it_whatever_the_chest() -> void:
	for table: StringName in [&"boss", &"treasure"] as Array[StringName]:
		for seed in 6:
			_start(seed, true, false)
			var offer: RewardOffer = _chest(1, table)
			var at: int = _place_of(offer)
			check(at >= 0, "%s, seed %d: it lies in the first chest" % [table, seed])
			if at < 0:
				continue
			check_equal(offer.kinds[at], ItemKinds.STAFF, "as a staff")
			check_equal(offer.stack_of(at).staff.slots, 20, "of twenty slots")
			check_equal(LootTier.of(offer.stack_of(at), _world.registry, _world.spells), LootTier.FABLED, "shown as fabled")
			check_equal(_laid, [FIND] as Array[StringName], "and it is told once")
			for room in 12:
				check(_place_of(_chest(room + 2, table)) < 0, "once a run is the most")


## After its first time it takes a fabled roll's place, and only that; a run in which it lies changes nothing else.
func test_later_it_lies_where_a_fabled_staff_would() -> void:
	var fabled: int = 0
	var found: int = 0
	for seed in 24:
		_start(seed, false, true)
		var tiers: Array[Array] = []
		for room in 30:
			tiers.append(_tiers(_chest(room + 1, &"secret")))
		_start(seed, true, true)
		for room in 30:
			var offer: RewardOffer = _chest(room + 1, &"secret")
			var at: int = _place_of(offer)
			check_equal(_tiers(offer), tiers[room], "seed %d room %d: the same staffs rolled, of the same tiers" % [seed, room])
			fabled += tiers[room].count(StaffFinds.FABLED)
			if at >= 0:
				found += 1
				check_equal(tiers[room][at], StaffFinds.FABLED, "in a fabled one's place")
		check(_laid.size() <= 1, "at most one a run")
	check(fabled > 0 and found > 0 and found < fabled, "%d of %d fabled staffs were it" % [found, fabled])


## Each choice's roll tier if it is a staff (empty: none; the find where it lies is as the fabled one it took the place of).
static func _tiers(offer: RewardOffer) -> Array[StringName]:
	var out: Array[StringName] = []
	for choice in offer.size():
		var staff: bool = offer.kinds[choice] == ItemKinds.STAFF and offer.stack_of(choice) != null
		out.append((StaffFinds.FABLED if offer.ids[choice] == FIND else offer.ids[choice]) if staff else &"")
	return out


func test_taken_it_is_the_staff_of_its_file() -> void:
	_start(3, true, false)
	var offer: RewardOffer = _chest(1, &"secret")
	var body: Actor = _world.table.node_of(0) as Actor
	_world.bus.reward_pick_requested.emit(0, offer.number, _place_of(offer))
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)
	var held: Array[StaffBase] = body.inventory.hand_staffs()
	for stack: ItemStack in body.inventory._stacks(ItemKinds.bag_of(ItemKinds.STAFF)):
		held.append(stack.staff)
	held = held.filter(func(staff: StaffBase) -> bool: return staff != null)
	check(held.any(func(staff: StaffBase) -> bool: return staff.id == FIND and staff.cooldown == 3.0 and staff.max_mana == 400.0), "it is in the bag, its own numbers (%s)" % [held.map(func(staff: StaffBase) -> StringName: return staff.id)])


func test_a_run_s_start_forgets_what_lay() -> void:
	_start(3, true, false)
	_chest(1, &"secret")
	check_equal(_rewards.finds.lain, [FIND] as Array[StringName], "it lay")
	_rewards.begin_run()
	check(_rewards.finds.lain.is_empty(), "a new run's may lie again")
