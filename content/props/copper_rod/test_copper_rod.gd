extends "res://tests/support/suite.gd"
## The small copper rod (docs/milestones/boss-lightning-rod.md, "Knocking a small rod over"): three hits however
## small, one heavy one or a player walking against it knocks it over; it gets up by itself, a burnt one is
## planted anew, and it never closes on anybody.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const ROD: PropBase = preload("res://content/props/copper_rod/copper_rod.tres")
const AT: Vector2 = Vector2(200.0, 200.0)
const DT: float = 1.0 / 60.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _rod() -> Actor:
	return _world.add(PropBody.make(ROD), AT)


func _state(rod: Actor) -> StringName:
	return rod.state_triggers.state_id()


func _wait(rod: Actor, seconds: float) -> void:
	for i in roundi(seconds / DT):
		rod.step(DT)


## A player's body, or nobody's, presses on it for `seconds`.
func _press(rod: Actor, seconds: float, by: Actor) -> void:
	for i in roundi(seconds / DT):
		rod.touched.emit(by.id)
		rod.step(DT)


## A hit as Combat tells it: the body first, then the bus.
func _hit(rod: Actor, amount: float, element: StringName = &"") -> void:
	rod.damaged.emit(-1, amount, element)
	rod.events.actor_hurt.emit(rod.id, amount, rod.place(), 0, &"shot")


func test_it_is_sound() -> void:
	check_equal(ROD.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(ROD.look_problems(), PackedStringArray(), "its looks")


## Its long shade grows with it as it gets up, and lies low while it lies.
func test_its_shade_gets_up_with_it() -> void:
	var rod: Actor = _rod()
	var look := rod.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is PropLook)[0] as PropLook
	var high: Callable = func() -> float: return (look.find_children("*", "Marker2D", true, false).filter(func(node: Node) -> bool: return node is CastShade)[0] as CastShade).height
	check(high.call() > 40.0, "it stands (%s)" % high.call())
	rod.state_triggers.enter(&"fallen")
	for n in 60:
		look._process(DT)
	check(high.call() < 12.0, "it lies (%s)" % high.call())
	rod.state_triggers.enter(&"rocking")
	for n in 30:
		look._process(DT)
	check(high.call() < 30.0, "it only rocks yet (%s)" % high.call())
	for n in 120:
		look._process(DT)
	check(high.call() > 40.0, "up (%s)" % high.call())


func test_three_small_hits_or_one_heavy_one() -> void:
	var rod: Actor = _rod()
	for want: StringName in [&"loose", &"looser", &"fallen"] as Array[StringName]:
		_hit(rod, 1.0)
		check_equal(_state(rod), want, "one hit more")
	check(not rod.footprint.solid and not rod.hurtbox.is_on(), "down, it is walked over and shot past")
	rod.state_triggers.enter(&"standing")
	_hit(rod, 20.0, &"fire")
	check_equal(_state(rod), &"fallen", "one heavy hit, of any element")


## Regression (review): a burn's tick and a hit a ward took whole are told to the body as well, and knocked it over.
func test_a_burn_s_tick_shakes_nothing() -> void:
	var rod: Actor = _rod()
	rod.damaged.emit(-1, 2.0, &"fire")
	rod.damaged.emit(-1, 0.0, &"")
	check_equal(_state(rod), &"standing", "only a hit does")


func test_a_real_shot_counts() -> void:
	var rod: Actor = _rod()
	check_equal(_world.shoot(rod, &"").size(), 1, "it lands")
	check_equal(_state(rod), &"loose", "and shakes it")


func test_a_player_walking_against_it() -> void:
	var rod: Actor = _rod()
	var player: Actor = _world.actor(AT + Vector2(20.0, 0.0), [&"health"])
	_world.table.set_driver(player.id, player.team(), 0)
	_press(rod, 0.5, player)
	_wait(rod, 0.1)
	_press(rod, 0.5, player)
	check_equal(_state(rod), &"standing", "let go in between, it begins again")
	_press(rod, 0.35, player)
	check_equal(_state(rod), &"fallen", "0.8 s in one go")
	rod.state_triggers.enter(&"standing")
	_world.table.set_driver(player.id, player.team(), -1)
	_press(rod, 2.0, player)
	check_equal(_state(rod), &"standing", "nobody but a player")


func test_it_gets_up() -> void:
	var rod: Actor = _rod()
	rod.state_triggers.enter(&"fallen")
	_wait(rod, 7.9)
	check_equal(_state(rod), &"fallen", "down for 8 s")
	_wait(rod, 0.2)
	check_equal(_state(rod), &"rocking", "then it rocks")
	_wait(rod, 2.3)
	check_equal(_state(rod), &"standing", "and stands")
	check(rod.footprint.solid and rod.hurtbox.is_on(), "in the way again")


func test_a_burnt_one_is_planted_anew() -> void:
	var rod: Actor = _rod()
	rod.state_triggers.enter(&"burnt")
	_wait(rod, 4.6)
	check_equal(_state(rod), &"planting", "its place is shown")
	_wait(rod, 1.5)
	check_equal(_state(rod), &"standing", "a new one")


## Its fence (`RodFences`): a beam it holds, that goes through a whole party.
func test_its_fence_casts_and_wastes_no_card() -> void:
	var entry: StaffCards = (load("res://content/props/copper_rod/copper_rod.tres") as PropBase).staffs[0]
	check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "the staff is valid")
	var spells: SpellRuntime = root.get_node("Spells") as SpellRuntime
	var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
	check(not bool(view.get("empty", true)), "it casts")
	check_equal(view.get("wasted"), {}, "and wastes no card")
	var compiled: CompiledStaff = spells.compile_staff(entry.cards, entry.staff)
	check(compiled.casts[0].group.spells[0].pierce >= 3, "through a party of four")
	check(entry.staff.wind_up >= 1.0, "after a second's warning")
	check_equal(TelegraphLanes.kind_of(&"", null, load("res://content/props/copper_rod/copper_rod.tres") as PropBase), TelegraphLanes.Kind.BOSS, "which shows as a boss's does, not hidden with the regular enemies'")
