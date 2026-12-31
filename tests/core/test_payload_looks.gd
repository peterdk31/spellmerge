extends "res://tests/support/suite.gd"
## A carrier made by a trigger looks as it does cast straight from a staff (the owner, 2026-12-17, of
## a spear a body's timer cast that did not animate: "This should be fixed generally so it doesn't
## happen again"). The body's timer (a card's body then, since gone) cast a
## thrust that lunged with no animation at all: no staff held it (the body's look held no staff of
## its own) and no stand-in played it (`Carrier.stood_in` counted only a point or a shot as holding nothing).
##
## It keeps no list of carriers: every carrier card of the registry is cast straight from a staff,
## then as the payload of `timer` on every other carrier (`timer · host · payload`). What a player
## sees of a carrier is read from what the looks read (`SpellsView`): its own shots (the live shots
## whose build is that carrier), each carrier's view (beams, swings, rings, gates, lobs, saws,
## wisps), and its staff animation (the wizard's, `StaffPoses`, while the carrier's own spell plays
## it, or a stand-in's, `StandInView`). A part *animates* when it shows more than one state over the
## run. Every part that animates when the carrier is cast straight must animate when a trigger
## casts it, from whatever host casts it: the wizard's body (a dash's timer), a shot or a
## point. For the staff animation that holds for the carriers whose look it is
## (`Carrier.poses_itself`: swing, slam, javelin, whip, flail); another carrier's flick of the
## staff is the wizard's own and is not asked of a payload (docs/CARRIERS.md, "A carrier no staff holds: its stand-in").
##
## A host whose `timer` is wasted there (`CompiledStaff.wasted`) is skipped, as is a host that
## casts the payload's own carrier (their parts could not be told apart). The full cross is
## played (about 300 casts, 40 s in one process), the payloads dealt round PARTS tests so the
## runner plays them side by side (about 10 s each).
# unit-test-shards: 4

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const STEP: float = 1.0 / 60.0
## How long each cast is watched.
const SECONDS: float = 2.5
## The parts a player sees, by name (`_parts`).
const STAFF: String = "staff animation"
const SHOTS: String = "shots"
const VIEWS: Array[String] = ["beams", "swings", "cuts", "pulses", "portals", "lobs", "saws", "wisps"]

var _registry: Node = null
var _carriers: Array[CarrierCard] = []


## The tests the payloads are dealt round (`_play_part`).
const PARTS: int = 4


## Every carrier card of the registry, by id.
func _discover() -> void:
	_carriers.clear()
	_registry = own(RegistryScript.new()) as Node
	_registry.call("scan")
	for card: Resource in _registry.call("get_all", &"spells"):
		if card is CarrierCard:
			# (As the wizard who casts it holds it: `CarrierCard.wizard_move`.)
			_carriers.append((card as CarrierCard).in_hands(false))
	_carriers.sort_custom(func(a: CarrierCard, b: CarrierCard) -> bool: return String(a.id) < String(b.id))


## The parts of `carrier`'s look as a player sees them now, each a hash (0: none shown).
func _parts(arena: ArenaScript, carrier: StringName, poses_itself: bool) -> Dictionary:
	var parts: Dictionary = {}
	var view: SpellsView = arena.spells.view
	var shots: Array = []
	for slot in arena.projectiles.get_cap():
		if not arena.projectiles.is_alive(slot):
			continue
		var spell: CompiledSpell = arena.spells.profile(arena.projectiles.get_tag_of(slot))
		if spell != null and spell.carrier == carrier:
			shots.append([arena.projectiles.get_position_of(slot), arena.projectiles.get_radius_of(slot)])
	parts[SHOTS] = hash(shots) if not shots.is_empty() else 0
	var seen: Array = [view.beams(), view.swings(), view.cuts(), view.pulses(), view.portals(), view.lobs(), view.saws(), view.wisps()]
	for n in VIEWS.size():
		parts[VIEWS[n]] = _hash_of(seen[n] as Object)
	var staff: Array = []
	if poses_itself:
		var ins: StandInView = view.stand_ins()
		if ins.count > 0:
			staff.append(ins.look.slice(0, ins.count * StandInView.SIZE))
			staff.append(ins.hand.slice(0, ins.count))
	var poses: StaffPoses = arena.spells.poses()
	var posed: CompiledSpell = poses._pose_spell[0] as CompiledSpell
	var row := PackedFloat32Array()
	row.resize(StaffPoses.Look.SIZE)
	if posed != null and posed.carrier == carrier and poses.read_look(0, row):
		staff.append(row)
	parts[STAFF] = hash(staff) if not staff.is_empty() else 0
	return parts


## A hash of what view `seen` holds now (0 when it holds nothing).
static func _hash_of(seen: Object) -> int:
	var held: Array = []
	var shown: bool = false
	for property: Dictionary in seen.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = seen.get(property.name)
		held.append(value)
		if value is int and (property.name in [&"rows", &"rings", &"portals", &"lobs", &"discs", &"wisps"]) and int(value) > 0:
			shown = true
	if seen is SwingView:
		shown = (seen as SwingView).on.count(1) > 0
	elif seen is BeamView:
		shown = (seen as BeamView).on.count(1) > 0
	return hash(held) if shown else 0


## Casts `cards` and watches `carrier`'s parts for SECONDS: the names of those that animate (showed
## two states or more).
func _animated(cards: Array, carrier: StringName, poses_itself: bool) -> Dictionary:
	var arena := ArenaScript.new(root)
	arena.add_entities()
	arena.install_cards(0, 0, cards)
	var states: Dictionary = {}
	if arena.cast(0, 0):
		for _n in int(SECONDS / STEP):
			arena.run(STEP)
			var parts: Dictionary = _parts(arena, carrier, poses_itself)
			for part: String in parts:
				if int(parts[part]) == 0:
					continue
				if not states.has(part):
					states[part] = {}
				(states[part] as Dictionary)[parts[part]] = true
	arena.free_all()
	var animated: Dictionary = {}
	for part: String in states:
		if (states[part] as Dictionary).size() >= 2:
			animated[part] = true
	return animated


func test_payloads_look_as_when_cast_straight_part_0() -> void:
	_play_part(0)


func test_payloads_look_as_when_cast_straight_part_1() -> void:
	_play_part(1)


func test_payloads_look_as_when_cast_straight_part_2() -> void:
	_play_part(2)


func test_payloads_look_as_when_cast_straight_part_3() -> void:
	_play_part(3)


## The payloads `part` of PARTS deals (every PARTS-th carrier, from the `part`-th), each cast
## straight and then by `timer` on every other carrier.
func _play_part(part: int) -> void:
	var started: int = Time.get_ticks_msec()
	_discover()
	check(_carriers.size() >= 2, "the registry has carriers (%d)" % _carriers.size())
	var compiler := ArenaScript.new(root)
	var cells: int = 0
	var skipped: int = 0
	for p in _carriers.size():
		if p % PARTS != part:
			continue
		var payload: CarrierCard = _carriers[p]
		var poses_itself: bool = compiler.spells.carrier(payload.carrier).poses_itself()
		var straight: Dictionary = _animated([payload.id], payload.carrier, poses_itself)
		if not poses_itself:
			straight.erase(STAFF)
		else:
			check(straight.has(STAFF), "`%s` cast straight plays its staff animation" % payload.id)
		if straight.is_empty():
			continue
		for host: CarrierCard in _carriers:
			if host.carrier == payload.carrier:
				continue
			var cards: Array[StringName] = [&"timer", host.id, payload.id]
			if compiler.spells.compile_staff(cards, ArenaScript.plain_staff(cards.size())).wasted.has(0):
				skipped += 1
				continue
			cells += 1
			var fired: Dictionary = _animated(cards, payload.carrier, poses_itself)
			for part_name: String in straight:
				check(fired.has(part_name), "`timer · %s · %s`: the payload's %s animate as when it is cast straight (animated: %s)" % [host.id, payload.id, part_name, fired.keys()])
	compiler.free_all()
	print("payload looks, part %d: %d cells played, %d hosts' timers wasted, in %d ms" % [part, cells, skipped, Time.get_ticks_msec() - started])
