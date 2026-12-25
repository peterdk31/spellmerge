extends "res://tests/support/suite.gd"
## The line of fire minds what of a prop hits meet (2026-11-18: enemies fired into a pillar a wizard hid
## behind). A shot is spent on a world hit shape, and a crypt pillar's (the owner, 2026-12-24: "Bullets
## should go through the top, like a player can walk through") is its foot: its ground (26 × 12) and a
## shot's height over it, so who stands level with its ground is covered and who stands farther up is
## shot over it, as they would walk past behind it.
## The real pillar and imp, in the AI fixture's world.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const PILLAR: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
## Where the pillar stands (its feet).
const PILLAR_AT := Vector2(300.0, 200.0)

var fx: Fixture
var pillar: Actor


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(ROOM)
	pillar = PropBody.make(PILLAR)
	pillar.position = PILLAR_AT
	fx.wire(pillar)
	root.add_child(pillar)
	pillar.ticking = false
	fx.projectiles.step(Fixture.STEP)


func after_each() -> void:
	if is_instance_valid(pillar):
		pillar.free()
	fx.free_all()


func test_a_pillars_foot_stops_a_shot_and_its_top_does_not() -> void:
	# Shots fly 12 over the feet: level with the pillar's ground, and level with its shaft.
	for feet: float in [200.0, 194.0, 188.0]:
		var from := Vector2(200.0, feet - 12.0)
		var to := Vector2(400.0, feet - 12.0)
		check(AISight.line_clear(fx.projectiles, from, to), "no wall on it")
		check(not fx.projectiles.props_clear(from, to), "the pillar is in the way of who stands at %s" % feet)
		check(not AISight.fire_clear(fx.projectiles, from, to), "so a shot along it would not get through")
	for y: float in [172.0, 160.0, 148.0]:
		check(fx.projectiles.props_clear(Vector2(200.0, y), Vector2(400.0, y)), "a shot at %s goes by behind its shaft" % y)
	check(not fx.projectiles.props_clear(Vector2(200.0, 168.0), Vector2(400.0, 168.0), 8.0), "a wide shot grazing its foot does not")


func test_a_shot_from_above_or_below_is_stopped_at_the_foot() -> void:
	check(not fx.projectiles.props_clear(Vector2(300.0, 100.0), Vector2(300.0, 260.0)), "from above")
	check(not fx.projectiles.props_clear(Vector2(300.0, 260.0), Vector2(300.0, 100.0)), "from below")
	check(fx.projectiles.props_clear(Vector2(300.0, 100.0), Vector2(300.0, 170.0)), "but one that ends behind its shaft gets there")


func test_only_the_worlds_bodies_count() -> void:
	# A wizard on the line is a foe's body, not cover: the line minds props only.
	fx.players[0].set_local_place(Vector2(300.0, 100.0))
	fx.projectiles.step(Fixture.STEP)
	check(fx.projectiles.props_clear(Vector2(200.0, 88.0), Vector2(400.0, 88.0)), "a body of a team is no prop")
	check(fx.projectiles.props_clear(Vector2(200.0, 182.0), Vector2(250.0, 182.0)), "a line that stops short of the pillar is clear")


func test_the_flank_way_ends_where_the_shot_is_clear() -> void:
	var eye := Vector2(0.0, -12.0)
	var from := Vector2(270.0, 194.0)
	var aim := Vector2(340.0, 182.0)
	check(not AISight.fire_clear(fx.projectiles, from + eye, aim), "the pillar is between")
	var way: Vector2 = AISight.flank(fx.projectiles, from, aim - eye, aim, eye, 40.0)
	check(way != Vector2.ZERO, "a way out is found")
	check(AISight.walk_clear(fx.projectiles, from, from + way * 40.0), "it can be walked")
	check(AISight.fire_clear(fx.projectiles, from + way * 40.0 + eye, aim) or AISight.fire_clear(fx.projectiles, from + way * 80.0 + eye, aim), "and from its end, a probe or two out, the shot is clear")
	check(AISight.flank(null, from, aim - eye, aim, eye, 40.0) == Vector2.ZERO, "no manager, no flank")


func test_a_wizard_hugging_a_pillar_is_hit_from_its_open_side() -> void:
	# Review: the line was asked out to the wizard's centre, so a wizard whose body overlaps the
	# pillar's (standing just in front of it) or stands within a shot's width of its side was hidden
	# from every side. The shot meets the wizard first from its open side.
	var front := Vector2(300.0, 194.0)  # body just south of the pillar's box bottom, inside its reach
	check(AISight.fire_clear(fx.projectiles, Vector2(300.0, 300.0), front, 4.0, 12.0), "from the south the shot meets the wizard first")
	check(not AISight.fire_clear(fx.projectiles, Vector2(300.0, 60.0), front, 4.0, 12.0), "from the north the pillar is between")
	var side := Vector2(318.0, 186.0)  # body 7 px off the box's right edge
	check(AISight.fire_clear(fx.projectiles, Vector2(420.0, 186.0), side, 8.0, 16.0), "from the right a wide shot meets it first")
	check(not AISight.fire_clear(fx.projectiles, Vector2(180.0, 186.0), side, 8.0, 16.0), "from the left the pillar is between")


func test_an_imp_shoots_a_wizard_standing_in_front_of_a_pillar() -> void:
	fx.players[0].set_local_place(Vector2(300.0, 208.0))
	var imp: Actor = fx.imp(Vector2(300.0, 290.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 2)
	check(brain.line_clear, "the wizard in front of the pillar is in its line of fire")


func test_an_imp_does_not_fire_into_the_pillar_a_wizard_hides_behind() -> void:
	# The wizard stands level with the pillar's foot, on its other side.
	fx.players[0].set_local_place(Vector2(340.0, 196.0))
	var imp: Actor = fx.imp(Vector2(260.0, 196.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 2)
	check(not brain.line_clear, "it sees the pillar's foot in its line of fire")
	var full: float = pillar.health.health
	var wizard_full: float = fx.players[0].health.health
	for i in 240:
		fx.run(imp, 1)
		if fx.players[0].health.health < wizard_full:
			break
	check_equal(pillar.health.health, full, "no shot of it hit the pillar")
	check(fx.players[0].health.health < wizard_full, "it went round and hit the wizard")


func test_an_imp_shoots_a_wizard_past_a_pillars_top() -> void:
	fx.players[0].set_local_place(Vector2(360.0, 172.0))
	var imp: Actor = fx.imp(Vector2(240.0, 172.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 2)
	check(brain.line_clear, "its shaft is no cover")
	var full: float = pillar.health.health
	var wizard_full: float = fx.players[0].health.health
	for i in 240:
		fx.run(imp, 1)
		if fx.players[0].health.health < wizard_full:
			break
	check(fx.players[0].health.health < wizard_full, "it hit the wizard")
	check_equal(pillar.health.health, full, "and not the pillar")
