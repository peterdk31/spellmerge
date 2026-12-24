extends "res://tests/support/suite.gd"
## The thicket (BJ1, docs/milestones/third-place.md): a wall of green. It stands in the way and stops
## shots; fire burns it down and goes on to the thicket beside it; hits wear it down slowly; it comes up
## again as shoots that block nothing, at once in water, and never closes on anybody.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const THICKET: PropBase = preload("res://content/props/thicket/thicket.tres")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const AT: Vector2 = Vector2(200.0, 200.0)
const DT: float = 1.0 / 60.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _thicket(at: Vector2 = AT) -> Actor:
	return _world.add(PropBody.make(THICKET), at)


func _state(thicket: Actor) -> StringName:
	return thicket.state_triggers.state_id()


## The tick's bodies for `seconds`: a still body is not stepped, as in the game.
func _wait(seconds: float) -> void:
	for i in ceili(seconds / DT):
		for body in _world.actors:
			if is_instance_valid(body) and not _world.table.is_still(body.id):
				body.step(DT)
				if body.mover != null:
					body.move(DT)


func _stands(thicket: Actor) -> bool:
	return thicket.footprint.solid and thicket.hurtbox.is_on()


func test_it_is_sound() -> void:
	check_equal(THICKET.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(THICKET.look_problems(), PackedStringArray(), "its looks")
	check(THICKET.role == &"" and THICKET.staffs.is_empty(), "it means nothing and casts nothing")


func test_it_blocks_feet_and_shots() -> void:
	var thicket: Actor = _thicket()
	check(_stands(thicket), "it stands")
	check(_world.projectiles.grid().circle_blocked(AT + Vector2(0.0, -16.0), 4.0), "nobody walks through")
	check_equal(_world.shoot(thicket, &"").size(), 1, "a shot ends on it")


func test_standing_it_costs_no_step() -> void:
	var thicket: Actor = _thicket()
	check(_world.table.is_still(thicket.id), "thick, the Tick never steps it")
	thicket.state_triggers.enter(&"burnt")
	check(not _world.table.is_still(thicket.id), "burnt, it counts to its shoots")
	_wait(26.0)
	check_equal(_state(thicket), &"thick", "grown")
	check(_world.table.is_still(thicket.id), "still again")


func test_hits_wear_it_down_slowly() -> void:
	var thicket: Actor = _thicket()
	for i in 5:
		_world.combat.hit(ActorsScript.NONE, thicket, 20.0)
	check_equal(_state(thicket), &"thick", "a hundred damage does not fell it")
	_world.combat.hit(ActorsScript.NONE, thicket, 20.0)
	check_equal(_state(thicket), &"cut", "then it is cut down")
	check(not _stands(thicket), "and walked over and shot over")


func test_it_comes_up_whole_after_twenty_seconds_and_a_warning() -> void:
	var thicket: Actor = _thicket()
	_world.combat.hit(ActorsScript.NONE, thicket, 500.0)
	_wait(19.5)
	check_equal(_state(thicket), &"cut", "down for some twenty seconds")
	_wait(1.0)
	check_equal(_state(thicket), &"shoots", "then shoots")
	check(not _stands(thicket), "which block nothing")
	_wait(3.5)
	check_equal(_state(thicket), &"thick", "then it closes")
	check(_stands(thicket), "and stands in the way again")
	check_equal(thicket.health.health, thicket.health.max_health, "as sound as it was")


func test_fire_burns_it_down_and_goes_along_the_wall() -> void:
	var row: Array[Actor] = []
	for i in 4:
		row.append(_thicket(AT + Vector2(32.0 * float(i), 0.0)))
	var apart: Actor = _thicket(AT + Vector2(32.0 * 5.0, 0.0))
	_world.shoot(row[0], &"fire")
	check_equal(_state(row[0]), &"burning", "a fire shot lights it")
	check_equal(_state(row[1]), &"catching", "the one beside it catches")
	check_equal(_state(row[2]), &"thick", "the next not yet")
	_wait(1.0)
	check_equal(_state(row[1]), &"burning", "then burns")
	_wait(5.0)
	for thicket in row:
		check_equal(_state(thicket), &"burnt", "the whole wall burns down")
	check_equal(_state(apart), &"thick", "a gap stops it")


func test_a_burn_put_on_it_lights_it() -> void:
	var thicket: Actor = _thicket()
	_world.combat.apply_status(0, thicket, &"burn", 2.0, 1.0)
	check_equal(_state(thicket), &"burning", "a fire pool's burn is fire too")


func test_water_puts_it_out() -> void:
	var thicket: Actor = _thicket()
	thicket.state_triggers.enter(&"burning")
	_world.shoot(thicket, &"water")
	check_equal(_state(thicket), &"thick", "out, and standing")


## The wet floor under it (a water shot, a wave, rain) is what waters what cannot be hit.
func test_a_wet_floor_makes_it_grow_at_once() -> void:
	var layout := Node2D.new()
	var field := CoverField.new()
	field.kind = FLOOR.id
	field.offset_right = 400.0
	field.offset_bottom = 400.0
	layout.add_child(field)
	var cover := CoverScript.new()
	cover.events = _world.bus
	cover.actors = _world.table
	cover.registry = _world.registry
	cover.projectiles = _world.projectiles
	cover.sim = Sim.seeded(3)
	cover.use_kinds([FLOOR] as Array[CoverKind])
	root.add_child(cover)
	_world.bus.room_built.emit(&"none", 0, layout)
	_world.bus.room_entered.emit(&"none", 0)
	var burnt: Actor = _thicket()
	var dry: Actor = _thicket(AT + Vector2(120.0, 0.0))
	burnt.state_triggers.enter(&"burnt")
	dry.state_triggers.enter(&"burnt")
	_world.bus.floor_touched.emit(0, &"water", AT, 20.0, 0)
	for i in 90:
		_wait(DT)
		cover.step(DT)
	check_equal(_state(burnt), &"thick", "watered, it has closed within a second and a half")
	check_equal(_state(dry), &"burnt", "a dry one has not")
	cover.free()
	layout.free()


func test_it_never_closes_on_anybody() -> void:
	var thicket: Actor = _thicket()
	thicket.state_triggers.enter(&"shoots")
	var walker: Actor = _world.actor(AT + Vector2(4.0, -10.0), [&"health", &"hurtbox", &"mover"] as Array[StringName], Fixture.Scripted.new())
	walker.set_down(true)
	_wait(10.0)
	check_equal(_state(thicket), &"closing", "it waits while a body lies in it, a downed one too")
	check(not _stands(thicket), "and blocks nothing")
	walker.set_down(false)
	Actor.set_place_of(walker, AT + Vector2(26.0, -10.0))
	_wait(1.0)
	check_equal(_state(thicket), &"closing", "nor on one at its edge")
	Actor.set_place_of(walker, AT + Vector2(60.0, -10.0))
	_wait(1.0)
	check_equal(_state(thicket), &"thick", "clear of it, it closes")
	check(not _world.projectiles.grid().circle_blocked(walker.place(), walker.wall_radius()), "and the walker walks free")


func test_a_hit_rustles_it_and_paints_it_no_flash() -> void:
	var thicket: Actor = _thicket()
	var sprite := thicket.get_node("Sprite") as Sprite2D
	check(sprite.get_meta(PropLook.OWN_HIT, false), "Feel's white flash leaves it alone")
	check_equal(_world.shoot(thicket, &"").size(), 1, "a shot lands")
	var flares: Array[Node] = thicket.find_children("Flare", "Sprite2D", true, false)
	check(flares.size() == 1 and (flares[0] as Sprite2D).visible, "its leaves turn")
	var strip: Image = THICKET.look_of(&"thick").flare.texture.get_image()
	var wide: int = strip.get_width() / THICKET.look_of(&"thick").flare.frames
	check(strip.get_region(Rect2i(strip.get_width() - wide, 0, wide, strip.get_height())).is_invisible(), "and settle: its last frame is clear")
