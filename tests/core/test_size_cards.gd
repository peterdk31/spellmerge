extends "res://tests/support/suite.gd"
## A size card grows what every carrier hits as much as it grows how it is drawn (the owner,
## 2026-12-18: "bigger, bigger, bigger, bigger, (melee carrier)" does seem to increase the size of
## the carriers, but not the hit boxes ... some of the other carriers does not seem to scale in size.
## Like wisp swarm"; docs/CARRIERS.md, "Size"). Every carrier card is compiled with and without four
## Bigger cards: its drawn size (`CompiledSpell.radius_scale`, what the staff forms, the beams and the
## wisps are drawn by, and its `radius`, what the shots are drawn by) and what it hits (its radius and
## the rest of its size, `Carrier.scale_reach`) grow by the same factor. Then the melee carriers and
## the wisps are played: a bigger one strikes a body as many times further out, and no further.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const WispLooksScript := preload("res://gameplay/feel/wisp_looks.gd")

const CARRIERS_DIR: String = "res://content/spells/carriers/"
## How many size cards are stacked.
const SIZE_CARDS: int = 4
## A body's radius in the arena (`ArenaScript.IMP_RADIUS`) and a margin past it.
const MARGIN: float = 15.0
## Seconds a cast is played for: its wind-up, its blow, a chakram's flight there and back.
const PLAY: float = 4.0
## Carriers whose size is also their reach (`ray_length`): a melee carrier's arc, lash, thrust, whirl,
## rakes, throw or impact, a spray's cone.
const REACH_IS_SIZE: Array[StringName] = [&"swing", &"claws", &"flail", &"chakram", &"javelin", &"whip", &"slam", &"spray"]


func _bigger() -> ModifierBase:
	return load("res://content/spells/modifiers/bigger/bigger.tres") as ModifierBase


## The factor four Bigger cards grow a spell by.
func _factor() -> float:
	return pow(_bigger().radius_mult, SIZE_CARDS)


func _cards(card: StringName, sized: bool) -> Array:
	var cards: Array = []
	if sized:
		for n in SIZE_CARDS:
			cards.append(&"bigger")
	cards.append(card)
	return cards


## A bigger body (boss plan OB7, a spell scale) grows the rest of a carrier's size with its radius
## by the same hook (`Carrier.scale_size`, `scale_reach`), as the cards do.
func test_a_bigger_body_grows_its_carriers_reach_as_its_size() -> void:
	var arena := ArenaScript.new(root)
	var staff: StaffBase = ArenaScript.plain_staff(1)
	for id: StringName in [&"swing", &"whip", &"pulse", &"black_hole"]:
		var cards: Array[StringName] = [id]
		var plain: CompiledSpell = arena.spells.compile_staff(cards, staff).nodes[0]
		var big: CompiledSpell = arena.spells.compile_staff(cards, staff, 2.0).nodes[0]
		check(_near(big.radius_scale / plain.radius_scale, 2.0) and _near(big.radius / plain.radius, 2.0), "%s: twice as big, drawn and hit" % id)
		check(_near(big.ray_length / plain.ray_length, 2.0) or id == &"pulse" or id == &"black_hole", "%s reaches twice as far" % id)
		if id == &"pulse":
			check(_near(big.speed / plain.speed, 2.0), "the pulse's ring reaches twice as far")
		if id == &"black_hole":
			check(_near(big.pull_reach / plain.pull_reach, 2.0), "the hole pulls twice as far")
	arena.free_all()


## A beam is drawn as many times wider as its size (`BeamView.size`), which its hits are (half its radius).
func test_a_bigger_beam_is_drawn_as_much_wider() -> void:
	var arena := ArenaScript.new(root)
	var plain: CompiledSpell = arena.install_cards(0, 0, _cards(&"beam", false)).nodes[0]
	var big: CompiledSpell = arena.install_cards(0, 0, _cards(&"beam", true)).nodes[0]
	var view := BeamView.new()
	view.spell.assign([plain, big])
	check(_near(view.size(1) / view.size(0), _factor()), "drawn %.3f times as wide" % _factor())
	check(_near(CarrierBeam.width_of(big, 0.0, 10000.0) / CarrierBeam.width_of(plain, 0.0, 10000.0), _factor()), "and hits as wide")
	arena.free_all()


func _carrier_cards() -> Array[StringName]:
	var ids: Array[StringName] = []
	for folder in DirAccess.get_directories_at(CARRIERS_DIR):
		if ResourceLoader.exists("%s%s/%s.tres" % [CARRIERS_DIR, folder, folder]):
			ids.append(StringName(folder))
	return ids


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 0.0001 * maxf(absf(b), 1.0)


func test_every_carrier_hits_as_much_bigger_as_it_is_drawn() -> void:
	var arena := ArenaScript.new(root)
	var s: float = _factor()
	var ids: Array[StringName] = _carrier_cards()
	check(ids.size() >= 20, "the carriers are found (%d)" % ids.size())
	for id in ids:
		var plain: CompiledSpell = arena.install_cards(0, 0, _cards(id, false)).nodes[0]
		var big: CompiledSpell = arena.install_cards(0, 0, _cards(id, true)).nodes[0]
		var carrier: Carrier = Carriers.of(big.carrier)
		# Drawn: the staff forms, beams and wisps by `radius_scale`, the shots by `radius`.
		check(_near(big.radius_scale / plain.radius_scale, s), "%s is drawn %.3f times as big (%.3f)" % [id, s, big.radius_scale / plain.radius_scale])
		check(_near(big.card_scale / plain.card_scale, s), "%s: its cards grew it %.3f times" % [id, s])
		check(_near(big.radius / plain.radius, s), "%s hits %.3f times as wide (its radius: %.3f)" % [id, s, big.radius / plain.radius])
		if REACH_IS_SIZE.has(big.carrier):
			check(_near(big.ray_length / plain.ray_length, s), "%s reaches %.3f times as far (%.3f)" % [id, s, big.ray_length / plain.ray_length])
		else:
			check(_near(big.ray_length, plain.ray_length), "%s: its reach stays its cards' (a flight's, a beam's: decision 16)" % id)
		match big.carrier:
			&"pulse":
				# Its ring grows at its speed: as many times faster, times the card's own slowing.
				var slowed: float = pow(_bigger().speed_mult, SIZE_CARDS)
				check(_near(big.speed / plain.speed, s * slowed), "the pulse's ring reaches %.3f times as far" % s)
			&"black_hole":
				check(_near(big.pull_reach / plain.pull_reach, s), "the black hole pulls %.3f times as far" % s)
			&"wall":
				check(_near(big.spread / plain.spread, s), "the wall's stones stand %.3f times as far apart, as each is" % s)
			&"teleport":
				check(_near(carrier.landing_strike(big) / carrier.landing_strike(plain), s), "a teleport strikes %.3f times as wide where it lands" % s)
	arena.free_all()


## Plays `card` (with the size cards when `sized`) from the origin along +x at a body `at` pixels
## out: true when it was struck.
func _strikes(card: StringName, sized: bool, at: float) -> bool:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(at, 0.0))
	arena.install_cards(0, 0, _cards(card, sized))
	var cast: bool = arena.cast(0, 0)
	arena.run(PLAY)
	var struck: bool = cast and arena.lost(imp) > 0
	arena.free_all()
	return struck


## A point a plain cast of `spell` strikes on its aim, and how far out it strikes at most along it
## (a body's edge past that is out of it), for the melee carriers and the spray.
func _point_and_extent(spell: CompiledSpell) -> Vector2:
	match spell.carrier:
		&"slam":
			return Vector2(spell.ray_length, spell.ray_length + spell.radius)
		&"flail", &"chakram":
			return Vector2(spell.ray_length * 0.8, spell.ray_length + spell.radius)
		&"claws":
			return Vector2(spell.ray_length * 0.8, CarrierClaws.rake_reach(spell.ray_length, CarrierClaws.RAKES - 1))
	return Vector2(spell.ray_length * 0.8, spell.ray_length)


func test_a_bigger_melee_carrier_strikes_as_many_times_further_out_and_no_further() -> void:
	var s: float = _factor()
	var arena := ArenaScript.new(root)
	var cards: Array[StringName] = []
	for id in _carrier_cards():
		var spell: CompiledSpell = arena.install_cards(0, 0, [id]).nodes[0]
		if REACH_IS_SIZE.has(spell.carrier):
			cards.append(id)
	arena.free_all()
	check(cards.size() >= 9, "every melee carrier and the spray (%s)" % [cards])
	for id in cards:
		var probe := ArenaScript.new(root)
		var spell: CompiledSpell = probe.install_cards(0, 0, [id]).nodes[0]
		probe.free_all()
		var reach: Vector2 = _point_and_extent(spell)
		check(_strikes(id, false, reach.x), "%s strikes a body %.0f px out" % [id, reach.x])
		check(not _strikes(id, false, reach.x * s), "%s: not one %.0f px out" % [id, reach.x * s])
		check(_strikes(id, true, reach.x * s), "%s with four Bigger strikes one %.0f px out, %.2f times as far" % [id, reach.x * s, s])
		check(not _strikes(id, true, (reach.y + MARGIN) * s), "%s with four Bigger: not one past %.2f times its reach (%.0f px)" % [id, s, (reach.y + MARGIN) * s])


func test_bigger_wisps_mill_on_a_wider_ring_and_are_drawn_bigger() -> void:
	var s: float = _factor()
	var rings: PackedFloat32Array = PackedFloat32Array()
	var grown: PackedFloat32Array = PackedFloat32Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for sized: bool in [false, true]:
		var arena := ArenaScript.new(root)
		arena.install_cards(0, 0, _cards(&"wisps", sized))
		check(arena.cast(0, 0), "the swarm is cast")
		arena.run(0.5)
		var wisps: CarrierWisps = CarrierWisps.of(arena.spells)
		var ring: PackedFloat32Array = wisps.get(&"_wp_ring")
		var most: float = 0.0
		for at in wisps.wisp_rows():
			if wisps.wisp_on(at):
				most = maxf(most, ring[at])
		rings.append(most)
		var view := WispView.new()
		wisps.read_view(view)
		check(view.wisps > 0, "wisps to see")
		grown.append(view.grown[0] if view.wisps > 0 else 0.0)
		radii.append(view.radius[0] if view.wisps > 0 else 0.0)
		arena.free_all()
	check(rings[0] > 0.0 and _near(rings[1] / rings[0], s), "they mill %.3f times as far round their spot (%s)" % [s, rings])
	check(_near(radii[1] / radii[0], s), "each hits %.3f times as wide (%s)" % [s, radii])
	check(_near(grown[1] / grown[0], s), "each is drawn %.3f times as big (%s)" % [s, grown])
	# Its look draws it in a square as many times bigger (every disc in it with it), as the native
	# kernel does (tests/gameplay/feel/test_native_wisp_looks.gd).
	var look: WispLooksScript = own(WispLooksScript.new()) as WispLooksScript
	root.add_child(look)
	look.set_native(false)
	var drawn := WispView.new()
	drawn.hold(2)
	drawn.wisps = 2
	for r in 2:
		drawn.id[r] = r + 1
		drawn.row[r] = r
		drawn.at[r] = Vector2(10.0 * r, 0.0)
		drawn.age[r] = 1.0
		drawn.caster[r] = 0
		drawn.core[r] = Color.WHITE
		drawn.grown[r] = grown[r]
	look.step(drawn, func(_caster: int) -> int: return 0, null)
	var rows: PackedFloat32Array = look.get(&"_rows")
	check(_near(rows[WispLooksScript.STRIDE] / rows[0], s), "its square is %.3f times as wide (%.2f, %.2f)" % [s, rows[0], rows[WispLooksScript.STRIDE]])
