extends "res://tests/support/suite.gd"
## A row of an enemy's shots has a way for each (Broadside, core/spells/broadside.gd): where its room has fewer than it
## has shots, the rest stay out (`CarrierKit.launch_count`). Two on one way hit as one for twice the harm, with nothing to
## show it: a row of the Rake's cost 58 of 100, and the Fishing Rod's shoals hid one in each. Every enemy's staffs with such a row, between walls
## near and far, so whatever room it comes to stand in; a player's own row is left whole.

const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")
const STEP: float = 1.0 / 60.0
## How far its walls stand off the aim, to its left and right (px): a corner, a narrow room, a wide one, and as good as none.
const ROOMS: Array[Vector2] = [Vector2(20.0, 20.0), Vector2(30.0, 200.0), Vector2(150.0, 150.0), Vector2(215.0, 260.0), Vector2(1500.0, 1500.0)]
const MANA: float = 10000.0


## Every staff any enemy or boss holds, in any form and with any it calls, that has a Broadside in it.
func _rows() -> Array[StaffCards]:
	var found: Array[StaffCards] = []
	var registry: Node = root.get_node("Registry")
	for folder: StringName in [&"bosses", &"enemies"]:
		for data: EnemyBase in registry.call("get_all", folder):
			var staffs: Array[StaffCards] = data.staffs.duplicate()
			for phase: EnemyPhase in data.phases:
				staffs.append_array(phase.staffs)
			for entry: StaffCards in staffs:
				if entry.cards.has(&"broadside") and not found.has(entry):
					found.append(entry)
	return found


## The most shots of a cast of `entry` by an actor of `team` between walls `off` its aim that flew on one way at once,
## and how many flew at all: (most, all).
func _cast(entry: StaffCards, team: int, off: Vector2) -> Vector2i:
	var fx := AIFixture.new(root, 0)
	var caster: int = fx.actors.open(team, ActorsScript.RAMP_ENEMY)
	var mgr := fx.projectiles as ProjectilesScript
	mgr.grid().add_wall(Rect2(-900.0, -off.x - 32.0, 1800.0, 32.0))
	mgr.grid().add_wall(Rect2(-900.0, off.y, 1800.0, 32.0))
	fx.spells.install_staff(caster, 0, fx.spells.compile_staff(entry.cards, entry.staff, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], true))
	check(fx.spells.cast_staff(caster, 0, Vector2.ZERO, Vector2.RIGHT, MANA) != SpellRuntime.REFUSED, "%s: cast" % entry.staff.display_name)
	var worst: int = 0
	var seen: Dictionary[int, bool] = {}
	for i in roundi((entry.staff.wind_up + 0.3) / STEP):
		mgr.step(STEP)
		fx.spells.step(STEP)
		var ways: Dictionary[String, int] = {}
		for slot in mgr.shot_view.slot_high():
			if not mgr.is_alive(slot):
				continue
			seen[slot] = true
			var way: String = "%s %s" % [mgr.get_position_of(slot).snappedf(0.1), mgr.get_velocity_of(slot).snappedf(0.1)]
			ways[way] = int(ways.get(way, 0)) + 1
			worst = maxi(worst, ways[way])
	fx.actors.close(caster)
	fx.free_all()
	return Vector2i(worst, seen.size())


func test_each_shot_of_a_foes_row_has_a_way_of_its_own() -> void:
	var rows: Array[StaffCards] = _rows()
	check(rows.size() >= 10, "there are rows to look at: %d" % rows.size())
	for entry: StaffCards in rows:
		for off: Vector2 in ROOMS:
			var flown: Vector2i = _cast(entry, ActorsScript.TEAM_ENEMIES, off)
			check(flown.y > 0, "%s, walls %s: it shoots" % [entry.staff.display_name, off])
			check(flown.x <= 1, "%s, walls %s: %d shots on one way" % [entry.staff.display_name, off, flown.x])


func test_a_warning_shows_each_way_once() -> void:
	var fx := AIFixture.new(root, 0)
	var mgr := fx.projectiles as ProjectilesScript
	mgr.grid().add_wall(Rect2(-900.0, -62.0, 1800.0, 32.0))
	mgr.grid().add_wall(Rect2(-900.0, 100.0, 1800.0, 32.0))
	var caster: int = fx.actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY)
	fx.spells.install_staff(caster, 0, fx.spells.compile_staff([&"broadside", &"plus_three", &"plus_three", &"bolt"] as Array[StringName], StaffKit.plain_staff(16), 1.0))
	fx.spells.cast_staff(caster, 0, Vector2.ZERO, Vector2.RIGHT, MANA)
	var starts: Dictionary[float, bool] = {}
	var flying: int = 0
	var tag: int = 0
	for slot in mgr.shot_view.slot_high():
		if mgr.is_alive(slot):
			flying += 1
			tag = mgr.get_tag_of(slot)
	var ways: PackedVector2Array = fx.spells.carrier_ways(tag, Vector2.ZERO, Vector2.RIGHT)
	for n in range(0, ways.size(), 2):
		starts[snappedf(ways[n].y, 0.1)] = true
	check(flying > 1 and flying < 7, "some stay out: %d fly" % flying)
	check_equal(ways.size(), flying * 2, "a way for each that flies")
	check_equal(starts.size(), flying, "each told once")
	fx.actors.close(caster)
	fx.free_all()


func test_a_players_row_is_left_whole() -> void:
	var entry := StaffCards.new()
	entry.staff = StaffKit.plain_staff(16)
	entry.cards = [&"broadside", &"plus_three", &"plus_three", &"bolt"] as Array[StringName]
	check_equal(_cast(entry, ActorsScript.TEAM_WIZARDS, Vector2(20.0, 20.0)).y, 7, "all seven leave, however narrow it is")
	check(_cast(entry, ActorsScript.TEAM_ENEMIES, Vector2(20.0, 20.0)).y < 7, "a foe's do not")
