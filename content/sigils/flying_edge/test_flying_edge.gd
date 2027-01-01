extends "res://tests/support/sigil_rig.gd"
## Flying Edge (content/sigils/flying_edge/): a sigil that shapes (`SigilBase.edge`). Every strike from the hand sends its
## edge flying ahead as it is over: a real shot of the spell (`CompiledSpell.edge`, `StrikeEdges`) with every shot card on it,
## as wide as the strike, half its damage, for no mana, that spares whom its strike hit until something turns it back.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ID: StringName = &"flying_edge"
const WEAPONS: Array[StringName] = [&"katana", &"scythe", &"claws", &"hammer", &"javelin", &"whip", &"flail"]
const OTHERS: Array[StringName] = [&"bolt", &"beam", &"dash", &"pulse", &"spray", &"chakram"]
const FAR: Vector2 = Vector2(150.0, 0.0)

var _arena: ArenaScript


func before_each() -> void:
	super()
	_arena = ArenaScript.new(root)


func after_each() -> void:
	_arena.free_all()
	super()


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, SigilBase.SHAPES)
	check(sigil != null and sigil.edge != null and sigil.says_own_line(), "it shapes, and says a line of its own")


func test_every_weapon_sends_its_edge_and_nothing_else_does() -> void:
	for foe: bool in [false, true]:
		for weapon: StringName in WEAPONS:
			var spell: CompiledSpell = _spell([weapon], foe)
			check(spell.edge != null, "%s throws one (a foe's: %s)" % [weapon, foe])
			check_equal(_compile([weapon], foe).casts[0].mana, _compile([weapon], foe, false).casts[0].mana, "%s: for no mana" % weapon)
			check_equal(_compile([weapon], foe).casts[0].wind_down, _compile([weapon], foe, false).casts[0].wind_down, "%s: for no time" % weapon)
		for card: StringName in OTHERS:
			check(_spell([card], foe).edge == null, "%s throws none" % card)
	check(_compile([&"katana"], false, false).casts[0].group.spells[0].edge == null, "nor a katana without the sigil")


func test_it_hits_far_past_the_strike_and_spares_whom_the_strike_hit() -> void:
	for foe: bool in [false, true]:
		for weapon: StringName in WEAPONS:
			_fresh()
			var near: Node2D = _arena.add_imp(Vector2(26.0, 0.0))
			_install([weapon], foe, false)
			_arena.cast(0, 0)
			_arena.run(2.0)
			var strike: int = _arena.lost(near)
			_fresh()
			near = _arena.add_imp(Vector2(26.0, 0.0))
			# A flail's slam comes down far out: past that, but a ring goes no further than this.
			var spell: CompiledSpell = _install([weapon], foe)
			var reach: float = Carriers.of(spell.carrier).reach_of(spell)
			var far: Node2D = _arena.add_imp(Vector2(reach + 40.0, 0.0))
			_arena.cast(0, 0)
			_arena.run(2.5)
			check_equal(_arena.lost(near), strike, "%s (a foe's: %s): whom it struck is not hit by its edge" % [weapon, foe])
			check(_arena.lost(far) > 0, "%s (a foe's: %s): its edge hits one far past it" % [weapon, foe])
			check_equal(_arena.spells._edges._ed_on.count(StrikeEdges.OFF), _arena.spells._edges._ed_on.size(), "%s: nothing waits once it is over" % weapon)


func test_it_deals_its_share_of_all_the_strike_deals_one_body() -> void:
	var share: float = (load("res://content/sigils/flying_edge/flying_edge.tres") as SigilBase).edge.share
	check_equal(_spell([&"claws"]).edge.damage, _spell([&"claws"]).damage * 3.0 * share, "three rakes")
	check_equal(_spell([&"katana"]).edge.damage, _spell([&"katana"]).damage * 5.0 * share, "a burst of five cuts")
	check_equal(_spell([&"javelin"]).edge.damage, _spell([&"javelin"]).damage * share, "one thrust")
	check(_spell([&"lumber", &"javelin"]).edge.damage > _spell([&"javelin"]).edge.damage, "a card that makes the strike hit harder does the edge")


func test_it_is_as_wide_as_its_strike() -> void:
	var katana: CompiledSpell = _spell([&"katana"])
	check(is_equal_approx(katana.edge.radius, Carriers.of(katana.carrier).strike_round(katana).x), "a burst's patch")
	var swing: CompiledSpell = _spell([&"katana"], true)
	check(is_equal_approx(swing.edge.radius, swing.ray_length * sin(deg_to_rad(swing.arc * 0.5))), "an arc's width")
	check(_spell([&"bigger", &"katana"]).edge.radius > katana.edge.radius, "a bigger strike's is wider")
	check_equal(_spell([&"scythe"]).edge.carrier, &"pulse", "a whole turn's is a ring")
	check(katana.edge.look_shader != swing.edge.look_shader, "a burst's is two cuts crossed")


func test_the_shot_cards_work_on_it_and_are_not_wasted() -> void:
	for card: StringName in [&"homing", &"bounce", &"return", &"chain", &"curl", &"linger", &"second_look", &"sticky", &"ghost", &"pierce", &"spiral"]:
		check(_compile([card, &"javelin"], false, true).wasted.is_empty(), "%s goes along" % card)
	check(_compile([&"homing", &"javelin"], false, false).wasted.has(0), "without the sigil homing does nothing on a javelin")
	check(_compile([&"homing", &"scythe"], false, true).wasted.has(0), "a ring cannot home, and the builder says so")
	check_equal(_spell([&"return", &"javelin"]).behaviour(ModifierBase.Behaviour.RETURN), 0.0, "a card the strike cannot use stays off it")
	check(_spell([&"return", &"javelin"]).edge.behaviour(ModifierBase.Behaviour.RETURN) > 0.0, "and is on its edge")


func test_one_edge_a_strike() -> void:
	check_equal(_most_shots([&"katana"]), 1, "a burst sends one")
	check_equal(_most_shots([&"plus_two", &"katana"]), 3, "three bursts send three")
	check_equal(_most_shots([&"plus_two", &"broadside", &"javelin"]), 3, "side by side too")
	check_equal(_most_shots([&"mirror", &"claws"]), 2, "one ahead, one behind")
	check_equal(_most_shots([&"nova", &"javelin"]), roundi(_spell([&"nova", &"javelin"]).behaviour(ModifierBase.Behaviour.NOVA)), "one every way")
	check(not _compile([&"plus_two", &"broadside", &"javelin"], false, true).wasted.has(1), "Broadside works on three edges")


## Whatever makes more strikes, or strikes otherwise, every launch sends its edges once and none is left waiting.
func test_nothing_is_left_waiting_with_any_card_that_changes_the_cast() -> void:
	for weapon: StringName in WEAPONS:
		for with: StringName in [&"spiral", &"hold", &"echo", &"totem", &"nova", &"mirror", &"penta", &"plus_three", &"orbit", &"blast"]:
			_fresh()
			_arena.add_entities()
			_arena.add_imp(Vector2(30.0, 0.0))
			_install([with, weapon])
			_arena.cast(0, 0)
			_arena.run(3.0)
			var edges: StrikeEdges = _arena.spells._edges
			check(edges._ed_next_born > 0, "%s %s: it sent one" % [with, weapon])
			if with == &"hold" and not _compile([with, weapon], false).wasted.has(0):
				# Never let go here: cast anew each time it is over, an edge each time.
				check(edges._ed_next_born > 2 and _waiting(edges) <= 1, "held, %s goes on sending them" % weapon)
				continue
			_arena.run(9.0)
			check_equal(_waiting(edges), 0, "%s %s: none waits" % [with, weapon])


func _waiting(edges: StrikeEdges) -> int:
	return edges._ed_on.count(StrikeEdges.WAITING) + edges._ed_on.count(StrikeEdges.SENT)


func test_a_rebuilt_staff_sends_no_edge_of_the_old() -> void:
	_install([&"javelin"])
	_arena.cast(0, 0)
	_arena.run(0.05)
	_arena.spells.close_caster(0)
	_arena.run(1.0)
	check_equal(_arena.projectiles.get_count(), 0, "nothing flies")
	check_equal(_arena.spells._edges.waiting(), 0, "nothing waits")


func test_a_homing_edge_finds_its_body() -> void:
	# Off the aim, past the strike.
	var off: Vector2 = Vector2(130.0, 60.0)
	_arena.add_imp(off)
	_install([&"javelin"])
	_arena.cast(0, 0)
	_arena.run(2.0)
	check_equal(_arena.lost(_arena.imps[0]), 0, "a plain edge flies past")
	_fresh()
	_arena.add_imp(off)
	_install([&"homing", &"javelin"])
	_arena.cast(0, 0)
	_arena.run(2.0)
	check(_arena.lost(_arena.imps[0]) > 0, "a homing one does not")


func test_it_strikes_whom_it_spared_once_a_wall_or_a_return_brings_it_back() -> void:
	for card: StringName in [&"bounce", &"return"]:
		_fresh()
		var near: Node2D = _arena.add_imp(Vector2(40.0, 0.0))
		_install([&"javelin"])
		_arena.cast(0, 0)
		_arena.run(2.5)
		var once: int = _arena.lost(near)
		_fresh()
		if card == &"bounce":
			_arena.add_wall(Rect2(170.0, -100.0, 32.0, 200.0))
		near = _arena.add_imp(Vector2(40.0, 0.0))
		_install([card, &"pierce", &"javelin"])
		_arena.cast(0, 0)
		_arena.run(2.5)
		check(_arena.lost(near) > once, "%s: struck again on its way back (%d, %d)" % [card, _arena.lost(near), once])


func test_an_ai_knows_how_far_it_strikes_and_still_stands_close() -> void:
	var plain: CastSense = _compile([&"katana"], false, false).casts[0].sense
	var sense: CastSense = _compile([&"katana"], false).casts[0].sense
	check(not plain.strikes_at(200.0, 8.0) and sense.strikes_at(200.0, 8.0), "it swings at one far off")
	check_equal(sense.reach, plain.reach, "and fights from as near")


func test_its_infusions_and_triggers_go_along() -> void:
	check_equal(_spell([&"fire", &"javelin"]).edge.element_id, &"fire", "its element")
	var made: CompiledStaff = _compile([&"on_hit", &"javelin", &"bolt"], false, true)
	var thrown: CompiledSpell = made.casts[0].group.spells[0]
	check_equal([thrown.triggers.size(), thrown.edge.triggers.size()], [1, 1], "an On Hit fires from the strike's hits and the edge's")
	check(thrown.triggers[0].payload == thrown.edge.triggers[0].payload, "the same payload, made once")
	made = _compile([&"on_cast", &"javelin", &"bolt"], false, true)
	check_equal(made.casts[0].group.spells[0].edge.triggers.size(), 0, "an On Cast fires once, from the strike")


func test_what_only_the_edge_fires_is_read_and_counted_as_any_payload() -> void:
	var cards: Array[StringName] = [&"on_wall", &"javelin", &"bolt"]
	var alone: CompiledSpell = _compile(cards, false, false).casts[0].group.spells[0]
	check(alone.triggers.is_empty(), "a javelin alone fires nothing at a wall")
	var staff: CompiledStaff = _compile(cards, false)
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	check(spell.triggers.is_empty() and spell.edge.triggers.size() == 1, "its edge does")
	check_equal(spell.all_triggers().size(), 1, "and the spell tells so")
	check_equal(ChainPrice.count(staff.casts[0].group), 1, "the bolt is one of the chain's spells")
	check_equal(CopyRules.shots_of(staff.casts[0].group), 3, "the thrust, its edge and the bolt")
	var rows: Array[Dictionary] = []
	_arena.spells._job_views._tree_group(staff.casts[0].group, 0, -1, &"", rows)
	check_equal(rows.size(), 2, "the builder's tree has the bolt's row")
	check_equal(ChainPrice.count(_compile([&"on_hit", &"javelin", &"bolt"], false).casts[0].group), 2, "one both fire counts for both")
	check_equal(ChainPrice.count(_compile([&"on_hit", &"plus_two", &"scythe", &"bolt"], false).casts[0].group), 6, "and for each ring of three turns")


func test_a_trigger_grafted_on_both_is_told_once() -> void:
	var spell := CompiledSpell.new()
	spell.edge = CompiledSpell.new()
	for on: CompiledSpell in [spell, spell.edge]:
		for relic: StringName in [&"one", &"two"]:
			var fires := CompiledSpell.Trigger.new()
			fires.id = &"on_hit"
			fires.relic = relic
			on.triggers.append(fires)
	check_equal(spell.all_triggers().size(), 2, "one for each relic")


func test_a_totem_that_ends_takes_no_strike_of_its_spell_along() -> void:
	_arena.add_imp(Vector2(30.0, 0.0))
	_install([&"claws"])
	_arena.cast(0, 0)
	var edges: StrikeEdges = _arena.spells._edges
	for _tick in 60:
		if edges.waiting() > 0:
			break
		_arena.run(0.02)
	var tag: int = edges._ed_tag[edges._ed_on.find(StrikeEdges.WAITING)]
	_arena.spells.shot_started(tag)
	_arena.spells._kit.entity_ended(tag)
	check_equal(edges.waiting(), 1, "the strike still has its edge to send")


func test_a_mirrors_edge_curls_the_other_way() -> void:
	_install([&"mirror", &"curl", &"javelin"])
	_arena.cast(0, 0)
	for _tick in 60:
		if _arena.projectiles.get_count() >= 2:
			break
		_arena.run(0.02)
	_arena.run(0.15)
	var ways: Array[Vector2] = []
	for slot in _arena.projectiles.get_cap():
		if _arena.projectiles.is_alive(slot):
			ways.append(_arena.projectiles.get_velocity_of(slot))
	check_equal(ways.size(), 2, "one ahead and one behind")
	if ways.size() == 2:
		check(ways[0].x * ways[1].x < 0.0 and ways[0].y * ways[1].y > 0.0, "as in a mirror: %s" % [ways])


func test_a_wall_near_keeps_it_on_this_side() -> void:
	_arena.add_wall(Rect2(40.0, -100.0, 32.0, 200.0))
	var behind: Node2D = _arena.add_imp(Vector2(110.0, 0.0))
	_install([&"javelin"])
	_arena.cast(0, 0)
	_arena.run(2.0)
	check_equal(_arena.lost(behind), 0, "nobody behind the wall is hit")


func test_it_comes_through_a_snapshot() -> void:
	_staff.slots = 4
	var hands: Array[StaffBase] = [_staff, null, null, null]
	var body: Actor = _world.add(_world.wizard(0, Vector2.ZERO, [[&"homing", &"katana"], [], [], []], null, false, hands))
	body.inventory.registry = _world.registry
	body.inventory.add(ItemStack.of(ItemKinds.SIGIL, ID, 1))
	check_equal(body.inventory.put_sigil(0, ID), Inventory.Refusal.NONE, "put on")
	var edges: StrikeEdges = _world.spells._edges
	check(body.caster.cast(0), "cast")
	_run(0.25)
	check_equal(edges.waiting(), 1, "its burst under way, its edge waits")
	_check_through_snapshot(body, 0.5)


func _fresh() -> void:
	_arena.free_all()
	_arena = ArenaScript.new(root)


func _compile(cards: Array[StringName], foe: bool, with: bool = true) -> CompiledStaff:
	var shaping := StaffShaping.new()
	if with:
		shaping.sigils.append(load("res://content/sigils/flying_edge/flying_edge.tres") as SigilBase)
	return _arena.spells.compile_staff(cards, ArenaScript.plain_staff(cards.size()), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe, shaping)


func _spell(cards: Array[StringName], foe: bool = false) -> CompiledSpell:
	return _compile(cards, foe).casts[0].group.spells[0]


func _install(cards: Array[StringName], foe: bool = false, with: bool = true) -> CompiledSpell:
	var made: CompiledStaff = _compile(cards, foe, with)
	_arena.spells.install_staff(0, 0, made)
	return made.casts[0].group.spells[0]


## The most edges in the air at once in one cast of `cards`.
func _most_shots(cards: Array[StringName]) -> int:
	_fresh()
	_install(cards)
	_arena.cast(0, 0)
	var most: int = 0
	for step in 90:
		_arena.run(ArenaScript.STEP)
		most = maxi(most, _arena.projectiles.get_count())
	return most
