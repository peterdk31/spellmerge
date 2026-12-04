extends "res://tests/support/suite.gd"
## A waiting zap is taken off its shot's (`SpellZaps._take_due`) or beam's (`CarrierBeam._take_due`)
## list by moving the last one into its place. When the last one's body was freed while it waited
## (a rune lies 8 s; its foes die meanwhile), the typed array refused it with an engine error, and
## the zap just made stayed in place to be made again (seen as the Stormcaller's zapping runes in
## tests/content/test_starter_balance.gd). A freed body now moves as null: gone, dropped next.

const RuntimeScript := preload("res://core/spells/spells.gd")


func test_a_shots_list_moves_a_freed_body_as_gone() -> void:
	var runtime: Node = RuntimeScript.new()
	var due_body: Array[Node2D] = runtime.get(&"_rec_due_body")
	var due_at: PackedFloat64Array = PackedFloat64Array()
	var due_count: PackedInt32Array = PackedInt32Array()
	due_body.resize(2 * SpellRuntime.ZAP_DUE)
	due_at.resize(2 * SpellRuntime.ZAP_DUE)
	due_count.resize(2)
	runtime.set(&"_rec_due_at", due_at)
	runtime.set(&"_rec_due_count", due_count)
	var job: SpellZaps = runtime.get(&"_job_zaps")
	job.link(runtime)
	var slot: int = 1
	var first: int = slot * SpellRuntime.ZAP_DUE
	var kept: Node2D = Node2D.new()
	var freed: Node2D = Node2D.new()
	job._rec_due_body[first] = kept
	job._rec_due_body[first + 1] = freed
	job._rec_due_at[first] = 1.0
	job._rec_due_at[first + 1] = 2.0
	job._rec_due_count[slot] = 2
	freed.free()
	job._take_due(slot, 0)
	check_equal(job._rec_due_count[slot], 1, "one zap is left waiting")
	check(job._rec_due_body[first] == null, "the freed body moved as gone, not refused (the made zap would stay)")
	check_equal(job._rec_due_at[first], 2.0, "with its moment")
	check(job._rec_due_body[first + 1] == null, "the last place is cleared")
	kept.free()
	runtime.free()


func test_a_beams_list_moves_a_freed_body_as_gone() -> void:
	var beam: CarrierBeam = CarrierBeam.new()
	beam._bm_due_body.resize(2 * SpellRuntime.ZAP_DUE)
	beam._bm_due_at.resize(2 * SpellRuntime.ZAP_DUE)
	beam._bm_due_count.resize(2)
	var at: int = 1
	var first: int = at * SpellRuntime.ZAP_DUE
	var kept: Node2D = Node2D.new()
	var freed: Node2D = Node2D.new()
	beam._bm_due_body[first] = kept
	beam._bm_due_body[first + 1] = freed
	beam._bm_due_at[first + 1] = 2.0
	beam._bm_due_count[at] = 2
	freed.free()
	beam._take_due(at, 0)
	check_equal(beam._bm_due_count[at], 1, "one zap is left waiting")
	check(beam._bm_due_body[first] == null, "the freed body moved as gone, not refused")
	check_equal(beam._bm_due_at[first], 2.0, "with its moment")
	check(beam._bm_due_body[first + 1] == null, "the last place is cleared")
	kept.free()
