extends "res://tests/support/suite.gd"
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const Variants := preload("res://tests/screenshots/hammer_variants.gd")
const CURL := preload("res://content/wizard/staffs/curl/curl.tres")
func test_probe() -> void:
	for cards: Array in [["lumber", "hammer"], ["reach", "hammer"], ["bigger", "hammer"], ["bigger", "bigger", "hammer"], ["bigger", "bigger", "bigger", "hammer"], ["bigger", "bigger", "bigger", "bigger", "hammer"]]:
		for name: String in ["new", "today"]:
			Variants.use(name)
			var line: String = ""
			for away: float in [12.0, 16.0, 22.0, 28.0, 36.0, 48.0, 60.0, 80.0, 96.0, 110.0]:
				var arena := ArenaScript.new(root)
				var foe: Node2D = arena.add_imp(Vector2(away, 0.0))
				var ids: Array[StringName] = []
				ids.assign(cards)
				arena.spells.install_staff(0, 0, arena.spells.compile_staff(ids, CURL))
				var blows: Array[int] = [0]
				arena.bus.spell_cast.connect(func(_a: int, _b: StringName, _c: Vector2, _d: Vector2) -> void: pass)
				var was: float = 0.0
				var hits: Array[float] = []
				for n in 400:
					if blows[0] < 3 and arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 100.0) != -1.0:
						blows[0] += 1
					arena.run(1.0 / 60.0)
					var lost: float = arena.lost(foe)
					if lost != was:
						hits.append(snappedf(lost - was, 0.1))
						was = lost
				line += " %d:%s" % [away, hits]
				arena.free_all()
			print("PROBE ", cards, " ", name, line)
	check(true, "x")
