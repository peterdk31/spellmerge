extends "res://tests/support/starter_checks.gd"
## The Warden (content/starter_builds/warden): one of the Armory's starter builds (run loop RL8). The
## checks every build runs are tests/support/starter_checks.gd's: sound, no card wasted, a dash, fair
## staffs, no cast that can hit its own caster, and its loadout. Its own (the owner, 2026-12-04): the
## Curl staff with a dash on RB, and on RT a staff of its own, six slots, a bolt and the Staff Souls
## sigil, so the Warden never casts it and its souls do; nothing in the bag.
const BUILD: StarterBuild = preload("res://content/starter_builds/warden/warden.tres")
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")


func build() -> StarterBuild:
	return BUILD


func test_its_staffs_are_a_dash_and_a_staff_its_souls_cast() -> void:
	check_equal(BUILD.staffs.size(), 2, "two staffs")
	var dash: StaffItem = BUILD.staffs[0]
	check_equal(dash.staff.id, &"curl", "RB: the Curl staff")
	check_equal(dash.staff.slots, 6, "of six slots")
	check_equal(dash.cards, [&"dash"] as Array[StringName], "with the dash")
	check(dash.sigils.is_empty(), "and no sigil")
	var souls: StaffItem = BUILD.staffs[1]
	check_equal(souls.staff.slots, 6, "RT: a staff of six slots")
	check_equal(souls.cards, [&"fire", &"bolt"] as Array[StringName], "with a burning bolt")
	check_equal(souls.sigil_ids(), [&"staff_souls"] as Array[StringName], "carrying the Staff Souls sigil")
	check(souls.sigils[0].summons(), "a sigil that summons")
	check(BUILD.bag.is_empty(), "nothing in the bag")
	check(not BUILD.measured_damage, "its damage is not held to the median")


func test_worn_its_rt_staff_is_never_its_own_to_cast_and_calls_souls() -> void:
	var world := Fixture.new(root)
	# In the tree already (`wizard` adds it).
	var body: Actor = world.wizard(0)
	body.inventory.registry = world.registry
	body.inventory.wear_loadout(BUILD.loadout(world.registry), world.registry)
	var asked: Array[int] = []
	world.bus.entity_spawn_requested.connect(func(_caster: int, kind: StringName, _at: Vector2, _seconds: float, tag: int) -> void:
		if kind == SigilBase.SOUL:
			asked.append(tag))
	check_equal(body.caster.sigils_of(1), [&"staff_souls"] as Array[StringName], "RT's staff holds the sigil")
	check(not body.caster.may_cast(1) and not body.caster.cast(1), "the Warden cannot cast it")
	check(body.caster.may_cast(0), "but casts its dash")
	world.run(roundi(10.0 / Fixture.STEP), false)
	check_equal(asked, [1, 1, 1, 1] as Array[int], "it called a soul each 2.5 s, from RT")
	world.free_all()
