extends "res://tests/support/suite.gd"
## Copy cards (`CopyBase`, `WrittenRow`; docs/milestones/copy-cards.md): written out into the row before it is
## read, so a staff with copies reads exactly as the row with their cards in slots of their own, at the same
## mana; and reading ends, whatever copies what. Played on the game's own cards.
const RegistryScript := preload("res://core/registry/registry.gd")

const SLOTS: int = 20
## Random staffs compared with their written-out rows, and the seed they come from.
const STAFFS: int = 400
const SEED: int = 20270101
## The most milliseconds the worst 20-slot staffs may take to read, far over what they do take (about 1).
const MOST_MS: float = 100.0

var _registry: RegistryScript = null
var _staff: StaffBase = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_staff = StaffBase.new()
	_staff.slots = SLOTS
	_staff.cooldown = 1.0


func _card(id: StringName) -> SpellComponent:
	return _registry.get_resource(&"spells", id) as SpellComponent


func _ids(row: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for word: String in row.split(" ", false):
		out.append(&"" if word == "_" else StringName(word))
	return out


func _compile(ids: Array[StringName], levels: PackedInt32Array = PackedInt32Array()) -> CompiledStaff:
	return StaffCompiler.new(_card).compile(ids, _staff, 1.0, ids.size(), levels)


## What a compiled staff does, its slots left out.
func _says(made: CompiledStaff) -> Array:
	var out: Array = []
	for cast: CompiledCast in made.casts:
		out.append([cast.description, cast.mana, cast.wind_up, cast.wind_down, cast.delay, cast.chain, cast.ends_cycle, cast.cards, cast.card_levels])
	return out


func _reads_as(row: String, written: String) -> CompiledStaff:
	var made: CompiledStaff = _compile(_ids(row))
	check_equal(_says(made), _says(_compile(_ids(written))), "'%s' reads as '%s'" % [row, written])
	return made


func test_the_rows_of_the_design() -> void:
	_reads_as("fire bolt encore", "fire bolt fire bolt")
	_reads_as("overcharge encore blast bolt", "overcharge blast bolt blast bolt")
	_reads_as("triple encore encore plus_three bolt", "triple plus_three bolt plus_three bolt plus_three bolt")
	_reads_as("double fire bolt likewise", "double fire bolt bolt")
	_reads_as("overcharge likewise likewise bolt", "overcharge overcharge overcharge bolt")
	_reads_as("on_hit likewise bolt nova bolt pulse", "on_hit on_hit bolt nova bolt pulse")
	_reads_as("on_hit bolt encore encore", "on_hit bolt on_hit bolt on_hit bolt")
	_reads_as("encore on_hit bolt", "on_hit bolt on_hit bolt")
	_reads_as("bolt encore _ blast frost pool", "bolt blast frost pool blast frost pool")
	_reads_as("encore likewise bolt", "bolt bolt bolt")
	_reads_as("encore overcharge likewise bolt", "overcharge overcharge bolt overcharge overcharge bolt")
	_reads_as("encore fire bolt likewise", "bolt fire bolt bolt")
	_reads_as("fire bolt encore likewise", "fire bolt fire bolt fire bolt")
	check_equal(_reads_as("likewise bolt", "bolt").wasted, {0: true}, "a Likewise with nothing before it is wasted")
	check_equal(_reads_as("encore fire", "fire").wasted, {0: true, 1: true}, "an Encore of no spell is wasted")


func test_a_multicast_is_not_the_last_spells_own() -> void:
	_reads_as("fire double bolt encore bolt", "fire double bolt bolt bolt")
	_reads_as("bolt fire burst blast pulse encore", "bolt fire burst blast pulse fire blast pulse")
	_reads_as("double likewise bolt encore pulse", "double double bolt pulse pulse")


func test_a_likewise_counts_as_what_it_became() -> void:
	_reads_as("fire bolt likewise encore", "fire bolt bolt bolt")
	_reads_as("encore fire likewise bolt", "fire fire bolt fire fire bolt")
	_reads_as("likewise _ bolt _ likewise", "bolt bolt")


func test_a_copy_wraps_and_is_used_once() -> void:
	# The second cast reads the blast, goes round to the Encore's spell and ends at the used blast.
	_reads_as("encore bolt blast", "bolt bolt blast")
	var made: CompiledStaff = _reads_as("double encore on_hit bolt", "double on_hit bolt on_hit bolt")
	check_equal(made.casts.size(), 1, "one cast reads it all")
	check_equal(made.casts[0].slots, PackedInt32Array([0, 1, 2, 3]), "each slot once")


func test_inside_a_payload() -> void:
	var made: CompiledStaff = _reads_as("on_hit pulse encore fire bolt", "on_hit pulse fire bolt fire bolt")
	var held: CompiledGroup = made.casts[0].group.spells[0].triggers[0].payload
	check_equal([held.spells[0].carrier_card_id, held.spells[0].element_id, held.spells[0].slot], [&"bolt", &"fire", 2], "the payload is the last spell")


func test_every_copy_pays_in_full() -> void:
	var one: float = _compile(_ids("overcharge plus_three bolt")).casts[0].mana
	var three: CompiledCast = _compile(_ids("triple encore encore overcharge plus_three bolt")).casts[0]
	var triple: float = (_card(&"triple") as MulticastBase).mana_cost
	check(is_equal_approx(three.mana, one * 3.0 + triple), "three times the spell's mana: %s of %s" % [three.mana, one])
	var chain: CompiledCast = _compile(_ids("encore encore encore encore plus_three plus_three on_hit bolt")).casts[0]
	check(chain.chain > ChainPrice.FREE and chain.chain_mana > 0.0, "a chain of copies is priced as any: %d spells" % chain.chain)


func test_a_copys_level() -> void:
	var made: CompiledStaff = _compile(_ids("encore likewise overcharge bolt"), PackedInt32Array([2, 1, 1, 2]))
	check_equal(made.casts[0].card_levels, PackedInt32Array([2, 3]), "one level over the cards it copies")
	made = _compile(_ids("overcharge likewise likewise bolt"), PackedInt32Array([1, 2, 3, 1]))
	check_equal(made.casts[0].card_levels, PackedInt32Array([1, 2, 3, 1]), "each over the one before it, the top at most")


func test_a_copy_whose_level_adds_nothing_is_told() -> void:
	for row: Array in [
		["bolt likewise", [3, 2], [1]], ["bolt likewise", [2, 2], []], ["bolt likewise", [3, 1], []],
		["encore fire bolt", [2, 3, 3], [0]], ["encore fire bolt", [2, 1, 3], []],
	]:
		check_equal(_compile(_ids(row[0]), PackedInt32Array(row[1])).copies_topped.keys(), row[2], "%s at %s" % [row[0], row[1]])


func test_what_the_staff_tells_of_its_slots() -> void:
	var made: CompiledStaff = _compile(_ids("encore likewise on_hit fire bolt pulse blast rune"))
	check_equal(made.copies, {0: _ids("blast rune"), 1: _ids("blast rune")}, "what each copy stands for, a Likewise after an Encore one too")
	check_equal(made.casts[0].slots, PackedInt32Array([0]), "a copy is one slot, whatever it stands for")
	var spell: CompiledSpell = made.casts[0].group.spells[0]
	check_equal([spell.slot, spell.card_slots, spell.copied_cards], [0, PackedInt32Array([0]), _ids("blast rune")], "the spell knows its copy's slot and cards")
	made = _compile(_ids("encore homing pulse"))
	check(not made.wasted.has(0), "an Encore works though a card it brings along does not")
	check_equal(made.casts[0].group.spells[0].copied_cards, _ids("pulse"), "that card is not told")
	made = _compile(_ids("on_block bolt encore pulse"))
	check(made.casts[0].wasted.has(0) and made.casts[0].wasted.has(2), "a copy in the payload of a trigger that never fires is wasted with it")


## Random staffs of every card, a third of it copies, each as its written-out row.
func test_any_staff_reads_as_its_written_out_row() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var all: Array[StringName] = []
	for card: Resource in _registry.get_all(&"spells"):
		if card is SpellComponent:
			all.append((card as SpellComponent).id)
	all.sort()
	var bad: int = 0
	for n in STAFFS:
		var ids: Array[StringName] = []
		var levels := PackedInt32Array()
		for slot in rng.randi_range(1, SLOTS):
			var roll: float = rng.randf()
			ids.append(&"encore" if roll < 0.2 else (&"likewise" if roll < 0.35 else (&"" if roll < 0.4 else all[rng.randi_range(0, all.size() - 1)])))
			levels.append(rng.randi_range(1, 3))
		var row: Array[SpellComponent] = []
		for id: StringName in ids:
			row.append(_card(id) if id != &"" else null)
		var written: WrittenRow = WrittenRow.of(row, levels)
		var out: Array[StringName] = []
		var carriers: int = 0
		for card: SpellComponent in written.cards:
			out.append(card.id if card != null else &"")
			carriers += 1 if card is CarrierCard else 0
			if card is CopyBase:
				bad += 1
		if carriers > ids.size() or _says(_compile(ids, levels)) != _says(_compile(out, written.levels)):
			bad += 1
			print("    differs: %s" % [ids])
	check_equal(bad, 0, "every staff reads as its written-out row, with at most a spell a slot")


func test_the_worst_staffs_read_at_once() -> void:
	# As many copies as spells' cards: the longest row 20 slots write out. And copies of a trigger in a trigger.
	for row: String in ["encore ".repeat(10) + "on_hit ".repeat(9) + "bolt", "encore ".repeat(16) + "nova on_hit on_expire bolt", "on_hit " + "likewise ".repeat(9) + "bolt " + "encore ".repeat(9)]:
		var ids: Array[StringName] = _ids(row)
		check_equal(ids.size(), SLOTS, "a full staff")
		var from: int = Time.get_ticks_usec()
		var made: CompiledStaff = _compile(ids)
		var took: float = float(Time.get_ticks_usec() - from) / 1000.0
		print("    %d spells, %d cards read, %.0f mana, %.2f ms: %s..." % [made.nodes.size(), made.casts[0].cards.size(), made.casts[0].mana, took, row.left(40)])
		check(made.nodes.size() <= SLOTS * 2 and took < MOST_MS, "read at once: %d spells in %.1f ms" % [made.nodes.size(), took])
