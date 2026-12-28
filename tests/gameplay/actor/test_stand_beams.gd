extends "res://tests/support/suite.gd"
## The lines that show where a planted staff's beams will stand (`StandBeams`), on the wizard's own in the small world of the
## AI's tests: as many as the beams, there as the cast winds up, gone once it has come.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 480.0, 320.0))
	fx.players[0].set_local_place(Vector2(420.0, 280.0))


func after_each() -> void:
	fx.free_all()


func _lines_of(cards: Array[StringName]) -> Array:
	var plants := StaffPlant.new()
	var pattern := AttackPlan.new()
	pattern.staffs = PackedInt32Array([0])
	pattern.seconds = 0.6
	pattern.plants = plants
	pattern.stays = 4.0
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.attack_plans = [pattern] as Array[AttackPlan]
	profile.attack_order = PackedInt32Array([0])
	var data: EnemyBase = Fixture.staffed([])
	var entry: StaffCards = Fixture.staff_entry(cards, 1000.0, 1000.0, 0.2)
	entry.staff.wind_up = 0.5
	data.staffs.append(entry)
	data.contact_damage = 0
	data.profile = profile
	var body: Actor = fx.imp(Vector2(200.0, 160.0), data)
	Fixture.ai(body).profile = profile
	Fixture.ai(body).brain.profile = profile
	var beams := StandBeams.new()
	body.add_child(beams)
	var marks := StandMarks.new()
	marks.shader = load("res://content/bosses/wizard/light_mark.gdshader")
	body.add_child(marks)
	var lit: float = 0.0
	var most: int = 0
	var after: bool = false
	for i in 40:
		fx.run_all(1)
		beams._process(Fixture.STEP)
		marks._process(Fixture.STEP)
		lit = maxf(lit, marks._shown[0])
		if beams._shown[0] > 0.5:
			most = maxi(most, beams._ways[0])
	check(is_equal_approx(lit, 1.0), "and a light where it stands")
	fx.spells.call(&"lift_stand", body.id, 0)
	for i in 20:
		beams._process(1.0)
		marks._process(1.0)
	check_equal(marks._shown[0], 0.0, "gone with it")
	after = beams._ways[0] == 0
	return [most, after]


func test_a_line_for_each_beam_and_none_for_shots() -> void:
	check_equal(_lines_of([&"nova", &"beam"] as Array[StringName]), [8, true], "a nova's eight")
	fx.free_all()
	before_each()
	check_equal(_lines_of([&"mirror", &"beam"] as Array[StringName]), [2, true], "a mirror's two")
	fx.free_all()
	before_each()
	check_equal(_lines_of([&"nova", &"bolt"] as Array[StringName]), [0, true], "shots fly, and are seen to come")


func test_a_line_ends_at_the_rooms_edge() -> void:
	var beams := own(StandBeams.new()) as StandBeams
	beams._room = Rect2(0.0, 0.0, 400.0, 300.0)
	check(is_equal_approx(beams._within(Vector2(100.0, 100.0), Vector2.RIGHT, 1000.0), 300.0), "to the right wall")
	check(is_equal_approx(beams._within(Vector2(100.0, 100.0), Vector2.UP, 1000.0), 100.0), "to the top")
	check(is_equal_approx(beams._within(Vector2(100.0, 100.0), Vector2.RIGHT, 50.0), 50.0), "no farther than its beam")
