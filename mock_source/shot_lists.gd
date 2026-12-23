extends "res://tests/support/screenshot.gd"
func take() -> void:
	var spells: Node = root.get_node("Spells")
	for line: String in ["water spray","bigger hammer","reach whip","bigger lumber dash","plus_two sniper bolt","on_expire slow lob nova slow bolt","skyfall plus_two slow water bolt","field","bigger reach javelin","nova plus_two slow return bolt","skyfall plus_three slow water bolt","bigger water lumber plow dash","nova curl slow water bolt","plus_two nova curl slow bolt","on_near rune nova slow bolt","homing slow water bolt","bigger deflect katana","mirror slow bigger chakram","nova slow chakram","triple bolt bolt bolt","void pulse","fire slow bolt","orbit slow bolt","deflect nova bolt"]:
		var cards: Array[StringName] = []
		for c in line.split(" "): cards.append(StringName(c))
		var staff := StaffBase.new()
		staff.slots = 10
		var c: CompiledStaff = spells.call("compile_staff", cards, staff)
		print("LIST ", line, " | wasted ", c.wasted, " casts ", c.casts.size(), " empty ", c.is_empty())
	save(await grab(), "x")
