extends "res://tests/support/suite.gd"
## The Blast card (content/spells/modifiers/blast/, staffs C): the next carrier bursts at its end
## point and hurts everything in the circle, the caster too. Each of its combos does what it
## promises with the card and fails without it.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")

const COMBOS: Array[String] = ["blast_rocket", "blast_wall_burst"]


func _card() -> ModifierBase:
	return load("res://content/spells/modifiers/blast/blast.tres") as ModifierBase


func _combo(id: String) -> Dictionary:
	for combo: Dictionary in ComboFiles.read_all():
		if combo["id"] == id:
			return combo
	return {}


## Plays `combo` without `drop`; returns each imp's lost health. Handles only the `imps` and `walls` keys, which the two Blast combos use; a combo with `pushed`, `mates` or `guard` needs the setup in test_combos.gd.
func _lost(combo: Dictionary, drop: String = "") -> Array[int]:
	var arena := ArenaScript.new(root)
	for at: Array in combo["imps"]:
		arena.add_imp(Vector2(float(at[0]), float(at[1])))
	for rect: Array in combo.get("walls", []):
		arena.add_wall(Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])))
	var entry: Dictionary = combo["casts"][0]
	var cards: Array = []
	for id: Variant in entry["cards"]:
		if str(id) != drop:
			cards.append(id)
	arena.install_cards(0, int(entry["staff"]), cards)
	arena.cast(0, int(entry["staff"]))
	arena.run(float(combo["seconds"]))
	var out: Array[int] = []
	for imp in arena.imps:
		out.append(arena.lost(imp))
	arena.free_all()
	return out


func test_the_card_is_a_valid_modifier() -> void:
	var card: ModifierBase = _card()
	check(card != null, "blast.tres loads as a ModifierBase")
	if card == null:
		return
	check_equal(card.id, &"blast", "its id is its folder")
	check_equal(card.behaviour, ModifierBase.Behaviour.BLAST, "the blast behaviour")
	check(card.behaviour_strength > 0.0, "it has a radius")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_a_blast_bolt_carries_the_radius() -> void:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["blast", "bolt"])
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	check_equal(spell.behaviour(ModifierBase.Behaviour.BLAST), _card().behaviour_strength, "the card's radius")
	var plain: CompiledStaff = arena.install_cards(0, 1, ["bolt"])
	check(is_equal_approx(staff.casts[0].mana, plain.casts[0].mana * 1.5), "for half more of its carrier's mana (the owner, 2026-12-23)")
	arena.free_all()


func test_the_combos_hold_with_the_card_and_fail_without_it() -> void:
	for id: String in COMBOS:
		var combo: Dictionary = _combo(id)
		check(not combo.is_empty(), "the combo %s exists" % id)
		if combo.is_empty():
			continue
		var with_card: Array[int] = _lost(combo)
		var without: Array[int] = _lost(combo, "blast")
		check(with_card.size() > 0 and with_card.min() > 0, "%s: every imp is hurt (%s)" % [id, with_card])
		check(without.size() > 0 and without.min() == 0, "%s: an imp is spared without Blast (%s)" % [id, without])


func test_a_blast_pulse_goes_off_at_its_centre_as_its_ring_ends() -> void:
	# Props W9a (owner, 2026-11-12): the blast where the ring ends, at its centre; it hits whoever is
	# there, its caster too, as every blast does.
	var arena := ArenaScript.new(root)
	var guard: Node2D = arena.add_guard(0, Vector2.ZERO)
	arena.add_imp(Vector2(20.0, 0.0))
	arena.install_cards(0, 0, ["blast", "pulse"])
	arena.cast(0, 0)
	arena.run(0.2)
	check_equal(arena.lost(guard), 0, "nothing on the caster while the ring is out")
	arena.run(0.5)
	check(arena.lost(guard) > 0, "its blast hits the caster still standing at its centre")
	check(arena.lost(arena.imps[0]) > 0, "and the imp beside them")
	arena.free_all()


func test_four_players_at_once() -> void:
	var arena := ArenaScript.new(root)
	var near: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 250.0 * player)
		arena.place_caster(player, at)
		arena.add_imp(at + Vector2(100.0, 0.0))
		near.append(arena.add_imp(at + Vector2(100.0, 30.0)))
		arena.install_cards(player, 0, ["blast", "bolt"])
	for player in 4:
		check(arena.cast(player, 0), "player %d casts" % player)
	arena.run(1.5)
	for player in 4:
		check(arena.lost(near[player]) > 0, "player %d's blast hurts the imp beside the hit" % player)
	arena.free_all()


## Health an imp at `at` lost after `cards` were cast to the right and `seconds` went by.
func _lost_at(cards: Array, at: Vector2, seconds: float) -> int:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(at)
	arena.install_cards(0, 0, cards)
	arena.cast(0, 0)
	arena.run(seconds)
	var lost: int = arena.lost(imp)
	arena.free_all()
	return lost


func test_a_pulling_shot_that_misses_blasts_where_it_ends() -> void:
	# Rule 1 (docs/milestones/M2-rules.md, R1d): every carrier blasts at its end point, a pulling
	# one too (its blast waits for the arrival only when a hit spent it). The bolt flies 264 px
	# and passes the imp by; it ends beside it.
	var at := Vector2(264.0, 30.0)
	check_equal(_lost_at(["pull", "bolt"], at, 2.0), 0, "the pull bolt passes the imp by")
	check(_lost_at(["blast", "pull", "bolt"], at, 2.0) > 0, "its blast where it ends reaches the imp")



func test_a_bigger_blast_is_wider_by_the_bigger_cards_radius() -> void:
	var arena := ArenaScript.new(root)
	var bigger: ModifierBase = load("res://content/spells/modifiers/bigger/bigger.tres") as ModifierBase
	var plain: CompiledSpell = arena.install_cards(0, 0, ["blast", "bolt"]).casts[0].group.spells[0]
	var big: CompiledSpell = arena.install_cards(0, 1, ["bigger", "blast", "bolt"]).casts[0].group.spells[0]
	check(is_equal_approx(big.behaviour(ModifierBase.Behaviour.BLAST), plain.behaviour(ModifierBase.Behaviour.BLAST) * bigger.radius_mult), "a bigger card grows the blast as it grows the shot (the owner, 2026-11-18): %s against %s" % [big.behaviour(ModifierBase.Behaviour.BLAST), plain.behaviour(ModifierBase.Behaviour.BLAST)])
	arena.free_all()


func test_its_cue_sounds_as_an_explosion_made_at_its_own_radius() -> void:
	var cue: CueBase = load("res://content/cues/%s.tres" % _card().cue) as CueBase
	check(cue != null and cue.sound != &"", "its cue has a sound of its own")
	check_equal(cue.size_ref, _card().behaviour_strength, "made at one Blast card's radius, so it plays as made there and bigger past it")
