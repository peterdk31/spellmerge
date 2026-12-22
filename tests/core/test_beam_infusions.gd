extends "res://tests/support/suite.gd"
## A live beam that takes on other infusions as it burns (`Spells.change_infusions`, `Carrier.change_tag`;
## the owner, 2026-12-22: a boss's beams change element as an element is lent to it or goes): only its
## elements change, whatever its staff does meanwhile, and nothing else of its caster's.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")
const DT: float = 1.0 / 60.0

var _arena: ArenaScript
var _beams: CarrierBeam


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_beams = CarrierBeam.of(_arena.spells)


func after_each() -> void:
	_arena.free_all()


## `cards` on staff 0 of caster 0, cast, and `ticks` run.
func _burn(cards: Array, ticks: int = 5) -> void:
	_arena.install_cards(0, 0, cards)
	check(_arena.run_until_ready(0, 0) and _arena.cast(0, 0), "%s: cast" % [cards])
	_arena.run(DT * ticks)


## The live beams' rows.
func _rows() -> Array[int]:
	var on: Array[int] = []
	for at in _beams.beam_slots():
		if _beams.beam_on(at):
			on.append(at)
	return on


func _change(cards: Array) -> void:
	var row: Array[StringName] = []
	row.assign(cards)
	_arena.spells.change_infusions(0, 0, StaffKit.compile(_arena.spells, row))


func _in_order(what: String) -> void:
	check_equal(_arena.spells.actor_part_problems(), PackedStringArray(), "%s: its counts hold" % what)


func test_only_its_element_changes() -> void:
	var body: Node2D = _arena.add_imp(Vector2(80.0, 0.0))
	_burn(["slow", "beam"])
	check_equal(_rows().size(), 1, "it burns")
	var at: int = _rows()[0]
	var before: Array = [_beams._bm_born[at], _beams._bm_life[at], _beams._bm_tick[at], _beams.beam_origin(at), _beams.beam_end(at), _beams.beam_reach(at)]
	var plain: int = _beams.beam_tag(at)
	_change(["fire", "slow", "beam"])
	check_equal([_beams._bm_born[at], _beams._bm_life[at], _beams._bm_tick[at], _beams.beam_origin(at), _beams.beam_end(at), _beams.beam_reach(at)], before, "it burns on where it was, as old")
	check_equal(_beams.beam_elements(at), [&"fire"] as Array[StringName], "of fire")
	check(_beams.beam_tint(at) != Color.WHITE, "in its colour")
	var tag: int = _beams.beam_tag(at)
	var spell: CompiledSpell = _arena.spells.profile(tag)
	check(_arena.spells.hit_profile(tag) == spell.hit and spell.status_id != &"", "it hits as fire does, burning")
	check_equal([_arena.spells.live_shots(plain), _arena.spells.live_shots(tag)], [0, 1], "it counts under its new spell alone")
	check_equal(_arena.spells.cards_of(_arena.spells.current_tag(0, 0)), [&"beam", &"slow"] as Array[StringName], "its staff is as it was")
	_in_order("changed")
	var hits: Array[int] = []
	_arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, of: int, _slot: int) -> void:
		if target == body:
			hits.append(of))
	_arena.run(0.5)
	check(hits.size() >= 2 and hits.count(tag) == hits.size(), "every later hit is the new spell's: %s" % [hits])
	_change(["slow", "beam"])
	check_equal([_beams.beam_elements(at), _beams.beam_tag(at)], [[] as Array[StringName], plain], "and plain again")
	_arena.run(6.0)
	check_equal(_rows(), [] as Array[int], "it ends when it would have")
	check_equal(_arena.spells.generations_held(0, 0), 1, "and leaves nothing behind")
	_in_order("over")


func test_what_is_the_same_or_another_spell_is_left() -> void:
	_burn(["fire", "slow", "beam"])
	var at: int = _rows()[0]
	var tag: int = _beams.beam_tag(at)
	for cards: Array in [["fire", "slow", "beam"], ["frost", "beam"], ["frost", "slow", "bolt"], ["frost", "slow", "plus_two", "beam"], []]:
		_change(cards)
		check_equal(_beams.beam_tag(at), tag, "%s: as it was" % [cards])
	check_equal(_arena.spells.generations_held(0, 0), 1, "no build was made for it")


## What has left its caster keeps what it was cast with.
func test_a_bolt_in_the_air_keeps_its_element() -> void:
	_burn(["slow", "bolt"], 2)
	var tag: int = _arena.spells.current_tag(0, 0)
	check(_arena.spells.live_shots(tag) > 0, "it flies")
	_change(["fire", "slow", "bolt"])
	check(_arena.spells.live_shots(tag) > 0, "as it was cast")
	check_equal(_arena.spells.generations_held(0, 0), 1, "and no build was made")


## Beams of one cast change together: an echo's still hits at half, a hold still holds until it is let go.
func test_an_echo_and_a_hold_go_on_as_they_are() -> void:
	_burn(["echo", "slow", "beam"], 40)
	var echoes: int = 0
	check_equal(_rows().size(), 2, "a beam and its echo")
	_change(["fire", "echo", "slow", "beam"])
	for at in _rows():
		var spell: CompiledSpell = _beams._bm_spell[at]
		check(spell.element_id == &"fire" and _beams._bm_hit[at] == (spell.echo_hit if _beams._bm_echoed[at] != 0 else null), "each with its own share of the new hit")
		echoes += _beams._bm_echoed[at]
	check_equal(echoes, 1, "one is the echo's")
	_in_order("echo")
	_arena.spells.clear()
	_burn(["hold", "beam"])
	var spells: Node = _arena.spells
	var kept: float = spells.reserved_mana(0, 0)
	_change(["fire", "hold", "beam"])
	check(spells.is_holding(0, 0) and spells.reserved_mana(0, 0) == kept and kept > 0.0, "still held, for the same mana")
	_arena.run(1.0)
	check_equal(_beams.beam_elements(_rows()[0]), [&"fire"] as Array[StringName], "burning as fire")
	_arena.cast(0, 0)
	check_equal([_rows(), spells.is_holding(0, 0), spells.reserved_mana(0, 0)], [[] as Array[int], false, 0.0], "a press lets it go")
	_in_order("hold")


## Its echo still to come, a held beam that changed is one hold with it, and a press ends both.
func test_a_hold_whose_echo_is_still_to_come() -> void:
	for early in 2:
		_arena.spells.clear()
		_burn(["hold", "echo", "beam"], 1)
		check_equal(_rows().size(), 1, "its echo is still to come")
		var changed: Array = ["fire", "hold", "echo", "beam"]
		_change(changed)
		if early == 0:
			for step in 60:
				_arena.run(DT)
				_change(changed)
			check_equal(_rows().size(), 2, "both burn")
			for at in _rows():
				check_equal(_beams.beam_elements(at), [&"fire"] as Array[StringName], "of fire")
			_arena.spells.let_go(0)
			check_equal([_arena.spells.is_holding(0, 0), _arena.spells.reserved_mana(0, 0)], [false, 0.0], "ended, nothing is held")
		else:
			# As a press lets it go (`Spells.press_staff`), whatever the staff's delay.
			_arena.spells._release_hold(0)
			_arena.run(1.0)
			check_equal([_rows(), _arena.spells.is_holding(0, 0)], [[] as Array[int], false], "let go before its echo: none comes")
		_in_order("early %d" % early)


## A held totem that casts beams is held under its own spell: its beams change, its hold stays its own.
func test_a_held_totem_is_still_let_go() -> void:
	_arena.add_entities()
	_burn(["hold", "totem", "beam"], 1)
	for step in 240:
		if not _rows().is_empty():
			break
		_arena.run(DT)
	check(not _rows().is_empty(), "its totem casts a beam")
	if _rows().is_empty():
		return
	var own: int = _arena.spells.current_tag(0, 0)
	check(_arena.spells.is_holding(0, 0), "it is held")
	_change(["fire", "hold", "totem", "beam"])
	check_equal(_beams.beam_elements(_rows()[0]), [&"fire"] as Array[StringName], "the beam changed")
	check(_arena.spells.live_shots(own) > 0, "the totem stands under its own")
	_arena.cast(0, 0)
	check_equal([_arena.spells.live_shots(own), _arena.spells.is_holding(0, 0)], [0, false], "a press ends it")
	_in_order("totem")


## A timer on it goes on to its next, and fires the new build's payload.
func test_a_trigger_on_it_goes_on() -> void:
	_burn(["slow", "timer", "beam", "bolt"], 2)
	var at: int = _rows()[0]
	_change(["fire", "slow", "timer", "beam", "bolt"])
	check_equal(_beams.beam_elements(at), [&"fire"] as Array[StringName], "it changed")
	var tag: int = _beams.beam_tag(at)
	var payload: int = SpellTag.make(0, 0, _arena.spells.profile(tag).payload.spells[0].node, SpellTag.generation_of(tag))
	var fired: int = 0
	for step in 120:
		_arena.run(DT)
		fired = maxi(fired, _arena.spells.live_shots(payload))
	check(fired > 0, "its timer casts the new build's bolt")


## A leg out of a portal changes with its beam, and keeps what the portal gave it.
func test_a_leg_out_of_a_portal_changes_too() -> void:
	_arena.place_caster(1, Vector2(70.0, 0.0))
	_arena.install_cards(1, 0, ["frost", "portal"])
	_arena.cast(1, 0)
	_burn(["slow", "beam"], 6)
	var legs: int = 0
	_change(["fire", "slow", "beam"])
	for at in _rows():
		check_equal(_beams.beam_elements(at), [&"fire"] as Array[StringName], "of fire")
		if _beams._bm_parent[at] >= 0:
			legs += 1
			check(_beams._bm_hit[at] != null and _beams._bm_hit[at] != _beams._bm_spell[at].hit, "with the portal's frost on it")
	check(legs > 0, "it has a leg")
	_arena.run(0.3)
	check(_rows().size() >= 2, "both burn on")


## A leg of a leg came through two portals, and keeps what both gave it: as if cast so.
func test_a_leg_of_a_leg_keeps_both_portals() -> void:
	var kept: Array = []
	for changed in 2:
		_arena.spells.clear()
		_arena.projectiles.clear()
		for n in 2:
			_arena.place_caster(1 + n, [Vector2(70.0, 0.0), Vector2(150.0, 0.0)][n])
			_arena.install_cards(1 + n, 0, [["frost", "storm"][n], "portal"])
			_arena.cast(1 + n, 0)
			_arena.run(0.3)
		_burn(["fire", "slow", "beam"] if changed == 0 else ["slow", "beam"], 6)
		if changed == 1:
			_change(["fire", "slow", "beam"])
		var hits: Array = []
		for at in _rows():
			var hit: HitProfile = _beams._bm_hit[at] if _beams._bm_hit[at] != null else _beams._bm_spell[at].hit
			hits.append([_beams._bm_parent[at], hit.element_ids.duplicate(), hit.status_id, hit.later_status_ids.duplicate(), hit.damage])
		kept.append(hits)
	check(kept[0].any(func(row: Array) -> bool: return row[1].size() == 3), "a leg came through both: %s" % [kept[0]])
	check_equal(kept[1], kept[0], "each leg hits as if it had been cast as fire")


## Changed more often than a staff keeps builds, its staff never built anew: the beam and the staff's
## own build both stay.
func test_it_may_change_over_and_over() -> void:
	_burn(["slow", "beam"])
	var at: int = _rows()[0]
	var born: int = _beams._bm_born[at]
	var own: int = _arena.spells.current_tag(0, 0)
	for n in 30:
		var element: String = ["fire", "frost", "storm"][n % 3]
		_change([element, "slow", "beam"])
		check_equal([_beams._bm_on[at], _beams._bm_born[at], _beams.beam_elements(at)], [1, born, [StringName(element)] as Array[StringName]], "change %d" % n)
		_in_order("change %d" % n)
	check_equal(_arena.spells.current_tag(0, 0), own, "the staff's build stands")
	check(_arena.spells.profile(own) != null, "and is whole")
	_arena.run(6.0)
	_arena.install_cards(0, 0, ["bolt"])
	check_equal([_arena.spells.generations_held(0, 0), _arena.spells.cards_of(_arena.spells.current_tag(0, 0))], [1, [&"bolt"] as Array[StringName]], "a new one goes in as ever")
	_in_order("a new build")


func test_a_snapshot_keeps_a_changed_beam() -> void:
	_burn(["slow", "beam"])
	_change(["fire", "slow", "beam"])
	_arena.run(DT * 3)
	var areas: Dictionary = {"projectiles": _arena.projectiles, "spells": _arena.spells}
	var snapshot := Snapshot.take(areas)
	var ends: Array = []
	for round in 2:
		if round == 1:
			check(snapshot.restore(areas).is_empty(), "restored without problems")
			_beams = CarrierBeam.of(_arena.spells)
		var at: int = _rows()[0]
		_change(["storm", "slow", "beam"])
		_arena.run(0.3)
		ends.append([_beams.beam_tag(at), _beams._bm_life[at], _beams.beam_elements(at), _beams.beam_reach(at)])
	check_equal(ends[1], ends[0], "it plays on the same")


## Let go (its caster begins to fade away), the beams of its hand end; one its shot casts burns on.
func test_let_go_ends_the_beams_of_the_hand_alone() -> void:
	_burn(["slow", "beam"])
	_arena.spells.let_go(1)
	check_equal(_rows().size(), 1, "another's hand is another's")
	_arena.spells.let_go(0)
	check_equal(_rows().size(), 0, "it ends at once")
	_burn(["timer", "bolt", "slow", "beam"], 2)
	for step in 90:
		if not _rows().is_empty():
			break
		_arena.run(DT)
	check_equal(_rows().size(), 1, "a bolt's timer casts one")
	_arena.spells.let_go(0)
	check_equal(_rows().size(), 1, "it is the bolt's, and stays")
