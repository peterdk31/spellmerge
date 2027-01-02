extends "res://tests/support/suite.gd"
## The Tide Rod (docs/milestones/crypt-enemies.md): it throws a drop that leaves a puddle under its target,
## and lightning falls on the puddle. Played on the game's own floor, by its own profile.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/tide_rod/tide_rod.tres")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const STAFF_AT := Vector2(100.0, 140.0)
const WIZARD_AT := Vector2(210.0, 140.0)
## A wizard's own pace, px a second.
const WALK: float = 90.0
const LIGHTNING: Array[StringName] = [&"shot", &"floor", &"reaction"]

var _world: AiFixture
var _cover: CoverScript
var _body: Actor
## Seconds run, when water and lightning first touched the floor (-1: not yet), and where the water did.
var _t: float
var _water_at: float
var _strike_at: float
var _spot: Vector2
## Damage of the lightning to the wizard.
var _shocked: float


func before_each() -> void:
	_world = AiFixture.new(root)
	_cover = _floor()
	_t = 0.0
	_water_at = -1.0
	_strike_at = -1.0
	_shocked = 0.0
	var wizard: Actor = _world.players[0]
	wizard.health.max_health = 10000.0
	wizard.health.health = 10000.0
	wizard.set_place(WIZARD_AT)
	_world.bus.floor_touched.connect(func(_by: int, element: StringName, at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water" and _water_at < 0.0:
			_water_at = _t
			_spot = at
		if element == &"lightning" and _strike_at < 0.0:
			_strike_at = _t)
	_world.bus.hit_landed.connect(func(_by: int, to: Node, amount: float, _at: Vector2, kind: StringName, _tag: int, _card: StringName) -> void:
		if to == wizard and LIGHTNING.has(kind):
			_shocked += amount)
	_body = _world.enemy(FOE.scene, FOE, STAFF_AT)
	AiFixture.ai(_body).profile = FOE.profile
	AiFixture.ai(_body).started(_body)
	_body.mover.speed = 0.0


func after_each() -> void:
	LookCues.clear()
	_world.free_all()


func _step() -> void:
	_world.run_all(1)
	_cover.step(AiFixture.STEP)
	_t += AiFixture.STEP


func _till(until: Callable, most: float) -> bool:
	while _t < most:
		if until.call():
			return true
		_step()
	return false


func test_its_data_is_sound_and_it_is_switched_off() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"crypt"] as Array[StringName], "the crypt's alone")
	check_equal(FOE.min_depth, 32, "no run meets it yet")
	check_equal(FOE.most_in_room, 1, "one in a room")


func test_it_wets_the_floor_under_you_then_strikes_who_stays() -> void:
	check(_till(func() -> bool: return _water_at >= 0.0, 4.0), "it throws its drop")
	check(_spot.distance_to(WIZARD_AT) < 30.0, "and it lands at the wizard's feet (%s)" % _spot)
	check_equal(_strike_at, -1.0, "no lightning yet: the puddle is the warning")
	check(_till(func() -> bool: return _strike_at >= 0.0, 6.0), "then lightning falls")
	check(_strike_at - _water_at >= 0.9, "about a second later (%.2f s)" % (_strike_at - _water_at))
	_till(func() -> bool: return _t >= _strike_at + 1.0, 8.0)
	check(_shocked >= 9.0, "who stayed in the water is shocked (%.1f)" % _shocked)


## The answer: out of the water, not only from under the bolt, and in time with a moment to react.
func test_who_walks_out_of_the_puddle_is_not_shocked() -> void:
	check(_till(func() -> bool: return _water_at >= 0.0, 4.0), "the puddle appears")
	var wizard: Actor = _world.players[0]
	var left: float = 0.15
	while _t < _water_at + 3.0:
		if left <= 0.0:
			wizard.set_place(wizard.place() + Vector2.DOWN * WALK * AiFixture.STEP)
		left -= AiFixture.STEP
		_step()
	check(_strike_at >= 0.0, "the lightning fell")
	check_equal(_shocked, 0.0, "and found nobody in the water")


## The weak moment begins just before the lightning falls, and every attack throws its drop (a staff
## whose cooldown outlasts the attack is cut off by its own weak moment).
func test_it_is_open_after_each_throw_just_before_the_lightning() -> void:
	var mind: AIBrain = AiFixture.ai(_body).brain
	check(_till(func() -> bool: return mind.state == AIBrain.State.OPEN, 5.0), "it bends over")
	check(_water_at >= 0.0 and _strike_at < 0.0, "with the puddle down and the lightning still to fall")
	check(_body.combat.open_left(_body.id) > 2.0, "for long enough to get out first and then shoot")
	var throws: Array[int] = [0]
	_world.bus.floor_touched.connect(func(_by: int, element: StringName, _at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			throws[0] += 1)
	var opens: int = 0
	var was: bool = true
	var silent: int = 0
	var before: int = 0
	var from: float = _t
	while _t < from + 30.0:
		_step()
		var open: bool = mind.state == AIBrain.State.OPEN
		if open and not was:
			opens += 1
			silent += 1 if throws[0] == before else 0
			before = throws[0]
		was = open
	check(opens >= 4, "it goes on attacking (%d)" % opens)
	check_equal(silent, 0, "each weak moment after a throw of its own")


func test_its_weak_moment_is_heard() -> void:
	var mind: AIBrain = AiFixture.ai(_body).brain
	LookCues.clear()
	check(_till(func() -> bool: return mind.state == AIBrain.State.OPEN, 5.0), "it bends over")
	_step()
	var heard: Array[StringName] = []
	var listen: Callable = func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue)
	LookCues.play(listen)
	check_equal(heard.count(&"tide_rod_open"), 1, "heard as it begins (%s)" % [heard])
	for i in 16:
		_step()
	LookCues.play(listen)
	check_equal(heard.count(&"tide_rod_open"), 1, "once")
	var cue: CueBase = _world.registry.call("get_resource", &"cues", &"tide_rod_open") as CueBase
	check(cue != null and _world.registry.call("get_sound", cue.sound) != null, "its cue has a sound")


## The game's own floor under the fight, for its water.
func _floor() -> CoverScript:
	var layout := own(Node2D.new()) as Node2D
	var field := CoverField.new()
	field.kind = FLOOR.id
	field.offset_right = 480.0
	field.offset_bottom = 288.0
	layout.add_child(field)
	var cover := own(CoverScript.new()) as CoverScript
	cover.events = _world.bus
	cover.actors = _world.actors
	cover.registry = _world.registry
	cover.projectiles = _world.projectiles
	cover.sim = Sim.seeded(7)
	cover.use_kinds([FLOOR] as Array[CoverKind])
	root.add_child(cover)
	_world.bus.room_built.emit(&"none", 0, layout)
	_world.bus.room_entered.emit(&"none", 0)
	return cover
