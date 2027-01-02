extends "res://tests/support/suite.gd"
## The barrier at a world's start (meta progression MP14b, the perk Warded Start; docs/milestones/
## meta-progression.md, "Perks: unlocks in groups"): Combat hears the run's stats as a run of rooms
## begins (`run_stats_ruled`, after the meta ruling's `stats` section) and, as each world of the run
## begins (`room_entered` FIRST_ROOM), gives every seat's wizard `start_barrier` barrier charges once
## it stands: none by default and none in the hub. A barrier goes along with a wizard that arrives somewhere.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const EventsScript := preload("res://core/events/events.gd")

var _world: Fixture
var _was: MetaRuling = null


func before_each() -> void:
	_world = Fixture.new(root)
	_was = Sim.found(_world.combat).meta_ruling


func after_each() -> void:
	Sim.found(_world.combat).meta_ruling = _was
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_world.combat.step(Fixture.STEP)


## The game's meta ruling with the perk `id` set (none for an empty id).
func _perk(id: StringName) -> void:
	var ruling := MetaRuling.new()
	if id != &"":
		var perk: PerkBase = _world.registry.get_resource(PerkBase.FOLDER, id) as PerkBase
		check(perk != null, "the perk '%s' is content" % id)
		MetaEffects.apply_all(perk.effects, 1, ruling)
	Sim.found(_world.combat).meta_ruling = ruling


func test_warded_start_gives_every_wizard_two_charges_as_each_world_begins() -> void:
	_perk(&"warded_start")
	var one: Actor = _world.wizard(0)
	var two: Actor = _world.wizard(1, Vector2(60, 0))
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal([_world.combat.shield(one), _world.combat.shield(two)], [2, 2], "two charges each")
	_tick()
	check_equal(_world.combat.shield(one), 2, "given once")
	_world.bus.room_entered.emit(&"test_room", 3)
	_tick()
	check_equal(_world.combat.shield(one), 2, "not at another room")
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_world.combat.shield(one), 4, "again as the next world begins, charges adding up")


func test_none_by_default_or_in_the_hub() -> void:
	_perk(&"warded_start")
	var one: Actor = _world.wizard(0)
	# The hub: no run stats ruled.
	_world.bus.room_entered.emit(&"hub", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_world.combat.shield(one), 0, "none in the hub")
	_perk(&"")
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_world.combat.shield(one), 0, "none without the perk")
	_world.bus.run_stats_ruled.emit([StatChange.make(&"start_barrier", 1.0)] as Array[StatChange])
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_world.combat.shield(one), 1, "a rule change's one")


## A wizard in play that arrives somewhere else (a chamber's door, a teleport on the map) brings its barrier,
## whoever gave it; what its foes did to it stays behind, and nothing reaches it until it stands.
func test_a_barrier_comes_along_as_its_wizard_arrives_somewhere() -> void:
	var one: Actor = _world.wizard(0)
	_tick()
	_world.combat.give_shield(one.id, 3, 20.0)
	_world.combat.apply_status(-1, one.id, &"burn", 5.0, 1.0)
	check(_world.combat.has_status(one.id, &"burn"), "burning")
	var health: float = one.health.health
	MapTeleport.arrive(0, one, Vector2(200, 0), _world.bus)
	check_equal(_world.combat.shield(one), 3, "its barrier came along")
	check(not _world.combat.has_status(one.id, &"burn"), "its burn did not")
	check_equal(_world.projectiles.get_target_count(), 0, "no target while it materializes")
	for i in 5:
		one.step(Fixture.STEP)
		_tick()
	check(one.is_spawning(), "still on its way")
	_world.combat.hit(-1, one.id, 10.0)
	var asked := RunCheckpoint.new()
	_world.bus.run_checkpoint_asked.emit(asked)
	var kept := KeptShields.new()
	asked.give_back(KeptShields.RECORD, kept)
	check_equal(kept.hits[0], 3, "no hit reached it, and a run saved meanwhile keeps it")
	check(is_equal_approx(kept.left[0], 20.0), "its time stands still")
	for i in ceili(MapTeleport.ARRIVE_SECONDS / Fixture.STEP) + 2:
		one.step(Fixture.STEP)
		_tick()
	check_equal([one.is_down(), _world.projectiles.get_target_count()], [false, 1], "it stands, a target again")
	check_equal([_world.combat.shield(one), one.health.health], [3, health], "its barrier whole, and it unhurt")


## A start barrier due while its wizard still materializes is given once it stands.
func test_a_start_barrier_waits_for_a_wizard_that_arrives() -> void:
	_perk(&"warded_start")
	var one: Actor = _world.wizard(0)
	_tick()
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])
	MapTeleport.arrive(0, one, Vector2(200, 0), _world.bus)
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_world.combat.shield(one), 0, "not while it materializes")
	for i in ceili(MapTeleport.ARRIVE_SECONDS / Fixture.STEP) + 2:
		one.step(Fixture.STEP)
		_tick()
	check_equal(_world.combat.shield(one), 2, "as it stands")
