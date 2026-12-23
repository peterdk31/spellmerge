extends "res://tests/support/screenshot.gd"
func take() -> void:
	var spells: Node = root.get_node("Spells")
	for line: String in ["fire slow bolt","nova slow water bolt","slow oil lob","teleport","triple slow lightning bolt bolt bolt",
		"on_expire slow reach leap nova slow water bolt","skyfall plus_three slow bolt","skyfall plus_three slow fire bolt","faster_casting faster_casting nova slow fire bolt","nova spiral slow void bolt","plus_two plus_two slow bolt","bigger hammer","heavy heavy bigger orbit fire beam","bigger heavy hammer","mirror heavy heavy bigger orbit fire beam"]:
		var cards: Array[StringName] = []
		for c in line.split(" "): cards.append(StringName(c))
		var staff := StaffBase.new()
		staff.slots = 10
		var c: CompiledStaff = spells.call("compile_staff", cards, staff)
		print("LIST ", line, " | wasted ", c.wasted, " casts ", c.casts.size(), " empty ", c.is_empty())
	save(await grab(), "x")
