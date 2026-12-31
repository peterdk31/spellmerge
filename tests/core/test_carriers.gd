extends "res://tests/support/suite.gd"
## The carriers (docs/CARRIERS.md, core/spells/carriers/): every one is found by its name and fired
## by a carrier card, and which cards work on it follows from its tags (`CarrierTraits`) and
## what each card needs (`ModifierBase.RULES` "needs", `TriggerBase.NEEDS`). Whether that is right in play is
## tested by tests/core/test_card_rules.gd.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const BEHAVIOURS := ModifierBase.Behaviour
const EVENTS := TriggerBase.Event


func _carriers() -> Array[Carrier]:
	var all: Array[Carrier] = []
	for id: StringName in Carriers.ids():
		all.append(Carriers.of(id))
	return all


func test_every_carrier_is_found_by_its_name() -> void:
	for id: StringName in Carriers.ids():
		check_equal(Carriers.of(id).id(), id, "%s's carrier says it is" % id)
	check_equal(Carriers.of(&"fissure").id(), &"", "a name no carrier has runs as nothing")
	check(not Carriers.of(&"fissure").works(BEHAVIOURS.NONE), "and no card works on it")
	check(not Carriers.exists(&"fissure") and not Carriers.exists(&""), "and neither is a carrier")
	check(Carriers.exists(&"atom"), "an atom is")
	check_equal(Carriers.ids().size(), 30, "every carrier script in the folder is found, and none of the bases: %s" % [Carriers.ids()])
	var ids: Array[StringName] = Carriers.ids()
	check(ids.find(&"dash") < ids.find(&"beam") and ids.find(&"beam") < ids.find(&"swing") and ids.find(&"swing") < ids.find(&"hammer"), "the runtime steps a dash's strikes, then beams, swings and slams: %s" % [ids])


func test_a_card_whose_carrier_is_unknown_casts_nothing() -> void:
	# The runtime falls back to the carrier that runs nothing, which is never bound: it once ran
	# the default fan and called the runtime it does not have.
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.spells.compile_staff([&"bolt"] as Array[StringName], ArenaScript.plain_staff(1))
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	spell.carrier = &"fissure"
	check_equal(arena.spells._launch(spell, 1, 0, Vector2.ZERO, Vector2.RIGHT, null), 0, "nothing is launched")
	check_equal(arena.projectiles.get_count(), 0, "and no shot flies")
	arena.free_all()


func test_every_carrier_card_names_a_carrier_and_every_carrier_has_one() -> void:
	var arena := ArenaScript.new(root)
	var cards: Array = arena.registry.call("get_all", "spells")
	arena.free_all()
	var named: Dictionary = {}
	for card: Variant in cards:
		if card is CarrierCard:
			var carrier_card := card as CarrierCard
			check(Carriers.ids().has(carrier_card.carrier), "%s names a carrier: %s" % [carrier_card.id, carrier_card.carrier])
			for move: CarrierCard in carrier_card.moves():
				named[move.carrier] = true
	# Or what one of a card's becomes with a card on it (a Whip with Spiral).
	for made: Array in _with_one_card(named.keys(), cards):
		named[made[1]] = true
	for id: StringName in Carriers.ids():
		check(named.has(id), "a carrier card fires the %s, or becomes it with a card" % id)


## [the carrier, what it becomes, the card] for each carrier of `ids` one modifier of `cards` makes another of.
func _with_one_card(ids: Array, cards: Array) -> Array[Array]:
	var out: Array[Array] = []
	for id: StringName in ids:
		for card: Variant in cards:
			if card is ModifierBase:
				var made: StringName = Carriers.of(id).with_cards([card as ModifierBase], false).id()
				if made != id:
					out.append([id, made, (card as ModifierBase).id])
	return out


func test_a_whip_with_spiral_is_the_one_carrier_a_card_changes() -> void:
	var arena := ArenaScript.new(root)
	var cards: Array = arena.registry.call("get_all", "spells")
	arena.free_all()
	check_equal(_with_one_card(Carriers.ids(), cards), [[&"whip", &"whip_waves", &"spiral"]] as Array[Array], "only a whip, only with Spiral")


## Tags and number fields are two sets of flags that both start at bit 0: one read as the other
## would compile, so each carrier's answers stay inside their own set.
func test_tags_and_numbers_are_their_own_flags() -> void:
	# ALL is each field once: a field added past it (or a tag in its place) is caught here.
	check_equal(CarrierNumbers.ALL, CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE | CarrierNumbers.REACH | CarrierNumbers.SWARMS, "CarrierNumbers.ALL is every number field")
	for carrier in _carriers():
		check_equal(carrier.traits() & ~CarrierTraits.ALL, 0, "%s names only tags in traits()" % carrier.id())
		check_equal(carrier.numbers() & ~CarrierNumbers.ALL, 0, "%s names only number fields in numbers()" % carrier.id())


func test_what_works_follows_the_traits() -> void:
	for carrier in _carriers():
		var name: StringName = carrier.id()
		check_equal(carrier.fires_with(EVENTS.HIT, {}, false), carrier.has(CarrierTraits.HIT), "on hit fires on a bare %s exactly when it hits" % name)
		check(carrier.fires_with(EVENTS.HIT, {BEHAVIOURS.BLAST: true}, false), "and with a blast on a %s too: its strikes are its hits" % name)
		check_equal(carrier.fires(EVENTS.TIMER), carrier.has(CarrierTraits.DURATION), "a timer ticks on a %s exactly when it lasts" % name)
		check_equal(carrier.works(BEHAVIOURS.HOMING), carrier.has(CarrierTraits.STEERABLE) or carrier.has(CarrierTraits.GRANTS), "homing works on a %s exactly when it steers or gives it (a field)" % name)
		check_equal(carrier.works(BEHAVIOURS.RETURN), carrier.has(CarrierTraits.PROJECTILE) or carrier.has(CarrierTraits.WAVE) or carrier.has(CarrierTraits.ARC) or carrier.has(CarrierTraits.GRANTS), "return works on a %s exactly when it flies, goes out all round (a ring), is thrown in an arc (a lob) or gives it (a field)" % name)
		for behaviour: int in [BEHAVIOURS.SIPHON, BEHAVIOURS.POSSESS, BEHAVIOURS.HEAVY]:
			check_equal(carrier.works(behaviour), carrier.has(CarrierTraits.HIT), "%s works on a %s exactly when it hits" % [BEHAVIOURS.keys()[behaviour], name])
		# The thing that hit flies on (the owner, 2026-12-18): what flies, or a beam that bends on; a
		# strike from the sky strikes again from the sky (the owner, 2026-12-20).
		check_equal(carrier.works(BEHAVIOURS.PULL), carrier.has(CarrierTraits.HIT) and not carrier.has(CarrierTraits.UNDER), "pull works on a %s exactly when it hits and does not come up out of the ground" % name)
		check_equal(carrier.works(BEHAVIOURS.CHAIN), carrier.has(CarrierTraits.FLIES) or carrier.has(CarrierTraits.RAY) or carrier.has(CarrierTraits.SKY), "CHAIN works on a %s exactly when what hits flies, is a line or strikes from the sky" % name)
		if carrier.has(CarrierTraits.FLIES):
			check(carrier.has(CarrierTraits.HIT), "what flies of a %s hits" % name)
		check_equal(carrier.works(BEHAVIOURS.PENTA), not carrier.has(CarrierTraits.MOVEMENT), "penta works on a %s exactly when it does not move its caster" % name)
		# A ring too (the owner, 2026-11-30: a mirror's or a nova's rings stack).
		for behaviour: int in [BEHAVIOURS.NONE, BEHAVIOURS.BLAST, BEHAVIOURS.ECHO, BEHAVIOURS.RECOIL, BEHAVIOURS.MIRROR, BEHAVIOURS.NOVA]:
			check(carrier.works(behaviour), "%s works on every carrier, a %s too" % [BEHAVIOURS.keys()[behaviour], name])


func test_a_blast_hits_for_a_carrier_that_hits_nothing() -> void:
	# What a blast strikes is the carrier's hit (rules R4 F2), but a blast's hits move nothing.
	var still: Carrier = Carriers.of(&"field")
	check(not still.works(BEHAVIOURS.HEAVY), "heavy does nothing on a bare field (it hits nothing itself)")
	check(still.works(BEHAVIOURS.HEAVY, true) and still.works(BEHAVIOURS.SIPHON, true), "a blast carries it, and siphon")
	check(not still.works(BEHAVIOURS.PULL, true), "but not pull")
	check(Carriers.of(&"atom").takes_infusion(false), "a bolt takes one on its own hits")


func test_what_a_trigger_needs_from_its_cards_is_in_its_need() -> void:
	# The cards a trigger needs are data (`TriggerBase.NEEDS`), not a case per event in the compiler.
	var shield: Dictionary = {BEHAVIOURS.SHIELD: true}
	var blast: Dictionary = {BEHAVIOURS.BLAST: true}
	var bolt: Carrier = Carriers.of(&"atom")
	var still: Carrier = Carriers.of(&"field")
	check(not bolt.fires_with(EVENTS.BLOCK, {}, false) and bolt.fires_with(EVENTS.BLOCK, shield, false), "on block needs a shield")
	check(bolt.fires_with(EVENTS.BLOCK, {BEHAVIOURS.DEFLECT: true}, false), "or a deflect")
	check(not still.fires_with(EVENTS.KILL, {}, false) and still.fires_with(EVENTS.KILL, blast, false), "on a kill on a carrier that hits nothing needs a blast")
	check(still.fires(EVENTS.KILL), "so it can go off on a field")
	check(bolt.fires_with(EVENTS.KILL, {}, false), "a bolt hits on its own")
	check(not bolt.fires_with(EVENTS.REACTION, {}, false), "on a reaction needs an infusion")
	check(bolt.fires_with(EVENTS.REACTION, {}, true), "and fires with one")
	check(not still.fires_with(EVENTS.REACTION, {}, true) and still.fires_with(EVENTS.REACTION, blast, true), "and a blast where it hits nothing")
	check(bolt.fires_with(EVENTS.WALL, {}, false) and not bolt.fires_with(EVENTS.WALL, {BEHAVIOURS.GHOST: true}, false), "a ghost never meets a wall")
	check(not Carriers.of(&"portal").fires_with(EVENTS.BLOCK, shield, false), "a shield on a carrier that meets no shots blocks nothing")


func test_asking_about_one_card_says_what_a_compile_says() -> void:
	# `Spells.card_works` is what the builder, a reward screen or a bot asks before a card is
	# placed: for every card in the game on every carrier it must agree with a compile of that card
	# on that carrier (a trigger with a payload after it).
	var arena := ArenaScript.new(root)
	var cards: Array = arena.registry.call("get_all", "spells")
	# A carrier card of each carrier, to compile on: the card of its id where there is one (a carrier's
	# id need not be a card's: the Scythe's carrier is a swing).
	var card_of: Dictionary[StringName, StringName] = {}
	for card: Variant in cards:
		if card is CarrierCard and (card as CarrierCard).carrier != &"":
			# (As a wizard casts it: what `card_works` answers for.)
			var carrier_card: CarrierCard = (card as CarrierCard).in_hands(false)
			if not card_of.has(carrier_card.carrier) or carrier_card.id == carrier_card.carrier:
				card_of[carrier_card.carrier] = carrier_card.id
	var asked: int = 0
	for card: Variant in cards:
		if not (card is ModifierBase or card is ElementBase or card is TriggerBase):
			continue
		var component := card as SpellComponent
		for carrier: StringName in Carriers.ids():
			# (None for what only a card makes of another: a Whip's waves, asked through the Whip.)
			if not card_of.has(carrier):
				continue
			var on: StringName = card_of[carrier]
			var ids: Array[StringName] = [component.id, on]
			if card is TriggerBase:
				ids.append(&"bolt")
			var built: CompiledStaff = arena.spells.compile_staff(ids, ArenaScript.plain_staff(ids.size()))
			check_equal(not built.wasted.has(0), arena.spells.card_works(component.id, on), "%s on a %s" % [component.id, on])
			asked += 1
	arena.free_all()
	check(asked > 100, "every card on every carrier was asked: %d" % asked)


## `Carriers.<CONSTANT>` or `Carriers.is_<something>`: a carrier picked out by name.
static var _PICKS: RegEx = RegEx.create_from_string("Carriers\\.([A-Z_]+\\b|is_)")


func test_carriers_ask_the_runtime_only_through_the_kit_and_the_runtime_names_none() -> void:
	# A carrier knows the runtime only as `CarrierKit` (docs/CARRIERS.md), so the kit is all a new
	# carrier has to learn; the runtime hands launches, rows and looks to carriers by id, so a new
	# carrier never edits it. Read from the scripts: what typing cannot see (a kit's own `_rt`, a
	# static private of `SpellRuntime`, a carrier's name or class in spells.gd).
	var users: PackedStringArray = ["res://core/spells/caster_moves.gd", "res://core/spells/staff_poses.gd"]
	for file_name in DirAccess.get_files_at("res://core/spells/carriers/"):
		if file_name.get_extension() == "gd":
			users.append("res://core/spells/carriers/" + file_name)
	check(users.size() > 10, "the carrier scripts are read: %d" % users.size())
	for path in users:
		var number: int = 0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			number += 1
			check(not line.contains("._rt") and not line.contains("SpellRuntime._"), "%s:%d asks the runtime only through the kit: %s" % [path, number, line.strip_edges()])
	var names: PackedStringArray = []
	for id: StringName in Carriers.ids():
		names.append('&"%s"' % id)
		names.append(String(Carriers.of(id).get_script().get_global_name()))
	# The runtime, the compiler and the AI's summary ask a carrier its tags and its own answers, never which
	# one it is: no id, no class, and no carrier picked out through `Carriers` (a constant or an
	# `is_` question about one; props W9a: a Pulse is a `CarrierTraits.WAVE`, not `Carriers.is_pulse`).
	var paths: Array[String] = ["res://core/spells/spells.gd", "res://core/spells/staff_compiler.gd", "res://core/spells/cast_sense.gd"]
	# The runtime's jobs are the runtime's code (core/README.md, "The spell runtime").
	for job: String in ["views", "generations", "casts", "launches", "fires", "strikes", "lasting", "zaps", "hits"]:
		paths.append("res://core/spells/spell_%s.gd" % job)
	for path: String in paths:
		var number: int = 0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			number += 1
			var code: String = line.get_slice("#", 0)
			if code.contains("const RAY_CARD"):
				continue
			for name in names:
				check(not code.contains(name) if name.begins_with("&") else not _names_class(code, name), "%s:%d names the carrier %s: %s" % [path.get_file(), number, name, line.strip_edges()])
			var picks: RegExMatch = _PICKS.search(code)
			check(picks == null, "%s:%d picks out a carrier through Carriers: %s" % [path.get_file(), number, line.strip_edges()])


## True when `code` names the class `name` as a whole word.
static func _names_class(code: String, name: String) -> bool:
	var at: int = code.find(name)
	while at >= 0:
		var after: int = at + name.length()
		var before_ok: bool = at == 0 or not (code[at - 1].is_valid_identifier() or code[at - 1].is_valid_int())
		var after_ok: bool = after >= code.length() or not (code[after].is_valid_identifier() or code[after].is_valid_int())
		if before_ok and after_ok:
			return true
		at = code.find(name, after)
	return false
