extends "res://tests/support/suite.gd"
## What a borne staff leaves behind it (`StaffSmear`, `StrikeScar`), and the rings at the players' feet while its bearer
## is there (`PartyRings`).

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SCAR: Shader = preload("res://content/bosses/wizard/strike_scar.gdshader")
const FRAME: float = 1.0 / 60.0


func test_only_a_fast_staff_smears_and_it_clears() -> void:
	var smear := own(StaffSmear.new()) as StaffSmear
	smear.step(Vector2.ZERO, 0.0, 0.0, FRAME)
	check(not smear.visible, "a staff held still leaves nothing")
	for i in 6:
		smear.step(Vector2.ZERO, 0.25 * i, 0.5, FRAME)
	check(smear.visible, "a fast one does")
	for i in ceili(StaffSmear.SHOWS / FRAME) + 1:
		smear.step(Vector2.ZERO, 1.25, 0.0, FRAME)
	check(not smear.visible, "and it is clear again soon after")


func test_a_scar_opens_stays_and_closes_and_knows_the_floor() -> void:
	var grid := RoomGrid.new()
	grid.size_to(Rect2(0.0, 0.0, 400.0, 300.0))
	grid.add_hole(Rect2(80.0, 120.0, 80.0, 64.0))
	var scar := own(StrikeScar.new(SCAR)) as StrikeScar
	root.add_child(scar)
	scar.strike(Vector2(200.0, 150.0), 90.0, 80.0, grid)
	check(scar.visible, "there at once")
	scar.step(1.0)
	check(is_equal_approx(scar._open(), 1.0), "wide open a second later")
	check(scar._is_floor(Vector2(40.0, 0.0)) and not scar._is_floor(Vector2(-60.0, 0.0)), "on the floor, and not over the hole")
	scar.step(StrikeScar.LASTS)
	check(not scar.visible, "closed in the end")


func test_an_orb_is_no_clod() -> void:
	check(ProjectilesScript.is_clod(ProjectilesScript.LOOK_CLOD), "a clod is one")
	check(not ProjectilesScript.is_clod(ProjectilesScript.LOOK_ORB), "an orb is none")


func test_the_players_have_rings_while_he_is_there_brighter_at_night() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.add(Actor.new(), Vector2(100.0, 80.0))
	world.table.set_driver(body.id, 0, 0)
	world.table.set_home(body.id, 0)
	var rings := own(PartyRings.new()) as PartyRings
	root.add_child(rings)
	rings.step(world.table.view, 0.0, 1.0)
	check_equal(rings.strength_of(0), 0.0, "none in another fight")
	var tall := own(Node.new()) as Node
	tall.add_to_group(StaffBearer.GROUP)
	root.add_child(tall)
	rings.step(world.table.view, 0.0, 1.0)
	check(is_equal_approx(rings.strength_of(0), PartyRings.DAY), "by day %.2f" % rings.strength_of(0))
	rings.step(world.table.view, 1.0, 1.0)
	check(is_equal_approx(rings.strength_of(0), PartyRings.NIGHT), "by night %.2f" % rings.strength_of(0))
	check_equal(rings.strength_of(1), 0.0, "nobody plays the second seat")
	root.remove_child(tall)
	world.free_all()
