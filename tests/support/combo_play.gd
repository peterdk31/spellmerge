extends RefCounted
## Plays a card's combo file (`combo_files.gd`) in the arena, whole or without one of its cards, and tells
## what came of it: what a card's own test compares.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")


## What came of it.
class Played:
	extends RefCounted
	var found: bool = false
	var staff: CompiledStaff = null
	## What each imp lost, by its place in the file.
	var lost: Array[int] = []
	## The mana that came back to the caster.
	var mana_back: float = 0.0

	func total() -> int:
		return lost.reduce(func(sum: int, one: int) -> int: return sum + one, 0)


## The combo `id`, every card `drop` in it left out.
static func play(root: Node, id: String, drop: String = "") -> Played:
	var played := Played.new()
	for combo: Dictionary in ComboFiles.read_all():
		if combo["id"] != id:
			continue
		played.found = true
		var arena := ArenaScript.new(root)
		arena.bus.mana_refund_requested.connect(func(actor: int, _staff: int, amount: float) -> void:
			if actor == 0:
				played.mana_back += amount)
		for at: Array in combo["imps"]:
			arena.add_imp(Vector2(float(at[0]), float(at[1])))
		var entry: Dictionary = combo["casts"][0]
		var cards: Array = (entry["cards"] as Array).filter(func(card: Variant) -> bool: return str(card) != drop)
		played.staff = arena.install_cards(0, int(entry["staff"]), cards, 1.0)
		arena.cast(0, int(entry["staff"]))
		arena.run(float(combo["seconds"]))
		for imp in arena.imps:
			played.lost.append(arena.lost(imp))
		arena.free_all()
	return played
