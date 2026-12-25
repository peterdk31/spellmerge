extends "res://tests/support/suite.gd"
## The strikes a body calls down (`SkyStrikes`): the bolts of a body that calls the storm are drawn by it, one
## strike a bolt, and leave the thunderbolts' own look; everybody else's stay there; and the strike is told the
## "Flashes" setting.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)


func after_each() -> void:
	fx.free_all()


func _view(casters: Array[int]) -> ThunderboltView:
	var view := ThunderboltView.new()
	view.hold(casters.size())
	view.bolts = casters.size()
	for r in casters.size():
		view.id[r] = 100 + r
		view.caster[r] = casters[r]
		view.at[r] = Vector2(10.0 * r, 0.0)
	return view


func test_a_dropped_bolt_leaves_the_others_whole() -> void:
	var view: ThunderboltView = _view([3, 4, 5])
	view.drop(0)
	check_equal(view.bolts, 2, "one less")
	check_equal([view.id[0], view.caster[0], view.at[0]], [102, 5, Vector2(20.0, 0.0)], "the last took its row")
	view.drop(1)
	check_equal([view.bolts, view.id[0]], [1, 102], "the last row goes alone")


## A body that calls the storm, in the fixture.
func _caller(data: EnemyBase) -> Actor:
	var body: Actor = data.scene.instantiate() as Actor
	var call := SkyCall.new()
	call.name = "SkyCall"
	call.call_cue = &"test_call"
	body.add_child(call)
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	fx.run(body, 1)
	return body


func _phase(torn: float) -> EnemyPhase:
	var phase := EnemyPhase.new()
	phase.transition = 1.0
	phase.look = PhaseLook.new()
	phase.look.storm_torn = torn
	return phase


func test_a_cue_brings_a_strike_down_with_no_bolt() -> void:
	var body: Actor = _caller(Fixture.staffed([["bolt"]]))
	var strikes: SkyStrikes = own(SkyStrikes.new()) as SkyStrikes
	root.add_child(strikes)
	var cue := SkyStrikes.CueContextScript.new()
	cue.caster = body.id
	var played: Array[StringName] = []
	strikes.play_cue = func(id: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: played.append(id)
	strikes.play_part({}, cue)
	strikes.take(null, fx.actors.view, null, STEP)
	check_equal(played, [SkyStrikes.STRUCK_CUE] as Array[StringName], "heard once, as the storm's")
	check_equal(strikes.get_child_count(), 1, "its strike")
	check(strikes.light() > 0.0, "lights the roof")
	var strike: StormStrike = strikes.get_child(0) as StormStrike
	var age: float = strike.age
	strikes.take(null, fx.actors.view, null, STEP)
	check(strike.age > age, "once: it goes on")


## An id is handed out again: a strike asked for by its new body is not drawn for the one before.
func test_an_id_handed_on_gets_a_strike_of_its_own() -> void:
	var body: Actor = _caller(Fixture.staffed([["bolt"]]))
	var strikes: SkyStrikes = own(SkyStrikes.new()) as SkyStrikes
	root.add_child(strikes)
	var gone := SkyStrikes.Caller.new()
	gone.body = Actor.new()
	strikes._callers[body.id] = gone
	strikes.add_child(gone.strike)
	gone.body.free()
	check(strikes._caller_of(body).body == body, "its own")
	check(gone.strike.is_queued_for_deletion(), "and the old one goes")


func test_the_latest_phase_that_says_so_tears_the_storm() -> void:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.phases = [_phase(0.5), _phase(-1.0), _phase(1.0)] as Array[EnemyPhase]
	var body: Actor = _caller(data)
	check_equal(SkyStrikes.torn_by(body), 0.0, "whole before any")
	var torn: Array[float] = []
	for at in 3:
		body.phases.begin(at)
		fx.run(body, 1)
		torn.append(SkyStrikes.torn_by(body))
	check_equal(torn, [0.5, 0.5, 1.0] as Array[float], "a phase that says nothing leaves it")


func test_a_callers_bolt_is_drawn_as_the_storms() -> void:
	var data: EnemyBase = Fixture.staffed([["thunderbolt"]])
	data.move_speed = 0.0
	data.staffs[0].staff.wind_cue = &"test_call"
	data.staffs[0].staff.wind_up = 2.0
	var body: Actor = _caller(data)
	var strikes: SkyStrikes = own(SkyStrikes.new()) as SkyStrikes
	root.add_child(strikes)
	strikes.flashes = false
	var table: ActorsView = fx.actors.view
	strikes.take(_view([body.id]), table, null, STEP)
	check_equal(strikes.get_child_count(), 0, "nothing of it before it has called")
	check(body.caster.cast(0), "it calls")
	fx.run(body, 30)
	for i in SkyStrikes.LOOK_EVERY:
		strikes.take(null, table, null, STEP)
	check_equal(strikes.get_child_count(), 1, "its strike is made while it calls")
	var view: ThunderboltView = _view([body.id, 7])
	view.at[0] = body.place()
	strikes.take(view, table, null, STEP)
	check(view.bolts == 1 and view.caster[0] == 7, "its bolt is taken, another's stays")
	var strike: StormStrike = strikes.get_child(0) as StormStrike
	check(strike.age > 0.0 and strike.age < StormStrike.SECONDS, "and drawn")
	check(not strike.flashes, "with no flash while the setting is off")
	var age: float = strike.age
	strikes.take(_view([body.id]), table, null, STEP)
	check(strike.age > age, "the same bolt goes on, it does not strike anew")
