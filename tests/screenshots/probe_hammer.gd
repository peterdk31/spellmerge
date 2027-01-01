extends "res://tests/support/suite.gd"
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const Variants := preload("res://tests/screenshots/hammer_variants.gd")
const CURL := preload("res://content/wizard/staffs/curl/curl.tres")
func test_probe() -> void:
	for name: String in ["today", "march", "swings", "grow"]:
		Variants.use(name)
		var arena := ArenaScript.new(root)
		var made: CompiledStaff = arena.spells.compile_staff([&"hammer"] as Array[StringName], CURL)
		arena.spells.install_staff(0, 0, made)
		var clock: Array[float] = [0.0]
		var at: Array[String] = []
		arena.bus.carrier_shown.connect(func(_c: int, _card: StringName, where: Vector2, _d: Vector2, _l: float, _t: Color, _k: int) -> void: at.append("%.2f@%d" % [clock[0], where.x]))
		for n in 300:
			arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 100.0)
			arena.run(1.0 / 60.0)
			clock[0] += 1.0 / 60.0
		print("PROBE ", name, " delay ", made.casts[0].delay, " wind ", made.casts[0].wind_up, " ", at)
		arena.free_all()
	check(true, "x")
