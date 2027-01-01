extends "res://tests/support/suite.gd"
## The floor's ways (native/README.md, `ShotKernel.trail_ways`): what the shots of staffs with elements
## and without, over flower beds and beside them, pass over the floor with (`Events.floor_passed`) and
## take of the beds is the same with the native kernel as with `SpellStrikes._trail_shot` for each.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const CORNER: Vector2 = Vector2(-320.0, -320.0)
const SIDE: int = 60
const STAFFS: Array[Array] = [
	["fire", "plus_three", "bolt"], ["plus_two", "atom"], ["frost", "lightning", "rocket"], ["fire", "on_expire", "bolt", "nova", "atom"],
]

var _arena: ArenaScript = null


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
	_arena = null


## Everything passed over and lent while the staffs are cast, with the kernel or without.
func _heard(native: bool, beds: bool) -> Array:
	var heard: Array = []
	for cards: Array in STAFFS:
		_arena = ArenaScript.new(root)
		_arena.projectiles.set_native(native)
		if native and not _arena.projectiles._kernel_asks:
			return []
		if beds:
			_lay()
		_arena.bus.floor_passed.connect(func(casters: PackedInt32Array, tags: PackedInt64Array, elements: Array[StringName], at: PackedVector2Array) -> void:
			heard.append([casters.duplicate(), tags.duplicate(), elements.duplicate(), at.duplicate()]))
		_arena.bus.element_lent.connect(func(element: StringName, at: Vector2) -> void: heard.append([element, at]))
		_arena.install_cards(0, 0, cards)
		for again in 3:
			check(_arena.run_until_ready(0, 0) and _arena.cast(0, 0), "%s: cast" % [cards])
			_arena.run(0.6)
		_arena.free_all()
		_arena = null
	return heard


## Two beds on the way of a cast along +x, each of its element.
func _lay() -> void:
	var lends := FloorLends.new()
	lends.lay(CORNER, SIDE, SIDE)
	lends.elements = [&"frost", &"fire"] as Array[StringName]
	lends.bounds = Rect2(32.0, -96.0, 128.0, 192.0)
	for cell in lends.cells.size():
		var middle: Vector2 = CORNER + Vector2(float(cell % SIDE) + 0.5, float(cell / SIDE) + 0.5) * float(CoverLayout.CELL)
		if Rect2(32.0, -96.0, 32.0, 192.0).has_point(middle):
			lends.put(cell, 1)
		elif Rect2(128.0, -96.0, 32.0, 192.0).has_point(middle):
			lends.put(cell, 2)
	_arena.bus.floor_lends_told.emit(0, lends)


func test_the_kernel_passes_over_the_floor_as_the_gdscript() -> void:
	for beds: bool in [false, true]:
		var native: Array = _heard(true, beds)
		if native.is_empty():
			check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the kernel does not answer")
			print("NOTE: the native module is not built; nothing to compare")
			return
		var plain: Array = _heard(false, beds)
		check(plain.size() > 60, "the staffs pass over the floor (%d)" % plain.size())
		check(not beds or plain.any(func(told: Array) -> bool: return told.size() == 2), "the beds lend")
		check_equal(native.size(), plain.size(), "as many told (beds: %s)" % beds)
		for n in mini(native.size(), plain.size()):
			if var_to_bytes(native[n]) != var_to_bytes(plain[n]):
				check(false, "beds %s, told %d: %s, by the GDScript %s" % [beds, n, native[n], plain[n]])
				return
