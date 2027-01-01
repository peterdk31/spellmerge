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
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")
const ThunderboltLooksScript := preload("res://gameplay/feel/thunderbolt_looks.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const BeamLooksScript := preload("res://gameplay/feel/beam_looks.gd")
const BeamUnionScript := preload("res://gameplay/feel/beam_union.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")

const CARRIERS_DIR: String = "res://content/spells/carriers/"
## How many size cards are stacked.
const SIZE_CARDS: int = 4
## A body's radius in the arena (`ArenaScript.IMP_RADIUS`) and a margin past it.
const MARGIN: float = 15.0
## Seconds a cast is played for: its wind-up, its blow, a chakram's flight there and back.
const PLAY: float = 4.0
## The carriers whose staff lands on the point they strike (their animation's `land`): a bigger one
## is a longer weapon, its caster where a plain one's is (the owner, 2026-12-18).
const LANDING: Array[StringName] = [&"hammer", &"javelin"]
## Steps a wizard's cast is watched for: its wind-up, its blow, back to rest.
const LAND_STEPS: int = 40
## Carriers whose size is also their reach (`ray_length`): a melee carrier's arc, lash, thrust, whirl,
## rakes, throw or impact, a spray's cone.
const REACH_IS_SIZE: Array[StringName] = [&"swing", &"flurry", &"claws", &"flail", &"smash", &"chakram", &"javelin", &"whip", &"hammer", &"spray"]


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
	for id: StringName in [&"katana", &"whip", &"pulse", &"black_hole"]:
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
	# A growing beam, long on, past the room's size (the cap its hits stop at): drawn as wide for its
	# hits as a plain one, so a bigger one is drawn no wider than it hits there either.
	var grows: Array[CompiledSpell] = []
	for sized: bool in [false, true]:
		var cards: Array = _cards(&"beam", sized)
		cards.insert(0, &"growth")
		grows.append(arena.install_cards(0, 0, cards).nodes[0])
	var long := BeamView.new()
	long.spell.assign(grows)
	long.room = 200.0
	long.span = PackedFloat32Array([30.0, 30.0])
	long.life = PackedFloat32Array([0.0, 0.0])
	var drawn: PackedFloat64Array = PackedFloat64Array()
	var hit: PackedFloat64Array = PackedFloat64Array()
	for at in 2:
		drawn.append(long.growth(at) * long.size(at))
		hit.append(CarrierBeam.width_of(grows[at], 30.0, long.room))
	check(_near(hit[0], long.room) and _near(hit[1], long.room), "both hit as wide as the room (%s)" % [hit])
	check(_near(drawn[1] / hit[1], drawn[0] / hit[0]), "and both are drawn as wide for it (%s)" % [drawn])
	arena.free_all()


## A grown beam is drawn as its look at rest scaled across by its size (the owner, 2026-12-18: "Draw
## it as wide as it hits"; #1453's four-Bigger beam was drawn about 100 pixels wide while it hit 26):
## played through the beams' look (`BeamLooks`, Feel's), a plain beam, one of four Bigger, and both
## growing long past the room's cap are handed to their union at rest's swell, with a size (what
## the shader scales its bands, rim and glow by) and a quad as many times their plain look's as
## they hit: drawn width over hit width the same for all four.
func test_a_grown_beam_is_drawn_as_its_plain_look_scaled_by_its_hits() -> void:
	var arena := ArenaScript.new(root)
	var spells: Array[CompiledSpell] = []
	for growth: bool in [false, true]:
		for sized: bool in [false, true]:
			var cards: Array = _cards(&"beam", sized)
			if growth:
				cards.insert(0, &"growth")
			spells.append(arena.install_cards(0, 0, cards).nodes[0])
	var view := BeamView.new()
	view.hold_own()
	view.hold(spells.size(), 4)
	view.clock = 10.0
	view.room = 200.0
	for r in spells.size():
		view.on[r] = 1
		view.count[r] = 2
		view.points[r * 4] = Vector2(0.0, 40.0 * r)
		view.points[r * 4 + 1] = Vector2(300.0, 40.0 * r)
		view.reach[r] = 300.0
		view.caster[r] = 0
		view.spell[r] = spells[r]
		# Long on (a growing one is past the room's cap) and past its flare.
		view.hit_at[r] = 0.0
		view.span[r] = 30.0
		view.life[r] = 0.0
	var union := BeamUnionScript.new(null, 0, 0.0)
	var looks := BeamLooksScript.new()
	looks.set_native(false)
	union.begin()
	looks.step(view, FeelPresetScript.new(), func(_card: StringName) -> BeamUnion: return union, func(_caster: int) -> int: return 0, null, 0.0)
	check(union.beams == spells.size(), "every beam is drawn (%d)" % union.beams)
	var image: Image = union.get(&"_image")
	var room: int = union.get(&"_beam_room")
	var plain_hit: float = CarrierBeam.width_of(spells[0], 30.0, view.room)
	for b in union.beams:
		var hit: float = CarrierBeam.width_of(spells[b], 30.0, view.room)
		var s: int = union.first_segments[b]
		var texel: Color = image.get_pixel((s % BeamUnionScript.SEGS_A_ROW) * BeamUnionScript.SEG_TEXELS + BeamUnionScript.S_WIDTH, room + s / BeamUnionScript.SEGS_A_ROW)
		var ratio: float = hit / plain_hit
		check(_near(texel.a, ratio), "beam %d: drawn %.3f times its look at rest, as it hits (%.3f)" % [b, texel.a, ratio])
		check(_near(union.widths[b], FeelScript.BEAM_WIDTH * ratio), "beam %d: its quad as many times wider (%.2f)" % [b, union.widths[b]])
		check(_near(union.swells[b], union.swells[0]), "beam %d: its look at rest the plain beam's (swell %.3f)" % [b, union.swells[b]])
	check(_near(CarrierBeam.width_of(spells[3], 30.0, view.room), view.room), "a growing one hits as wide as the room")
	union.node.free()
	arena.free_all()


## The lob's ball and the saw's teeth are drawn as many times bigger as they hit (their burst, their
## disc), and a dash's pass strikes as many times wider: what its land cue is drawn by.
func test_a_bigger_lob_saw_and_dash_draw_and_hit_alike() -> void:
	var s: float = _factor()
	var lobs: Array[LobView] = []
	var saws: Array[SawView] = []
	var lob_spells: Array[CompiledSpell] = []
	for sized: bool in [false, true]:
		var arena := ArenaScript.new(root)
		lob_spells.append(arena.install_cards(0, 0, _cards(&"lob", sized)).nodes[0])
		arena.install_cards(1, 0, _cards(&"saw", sized))
		arena.place_caster(1, Vector2(0.0, 120.0))
		check(arena.cast(0, 0) and arena.cast(1, 0), "a lob and a saw are cast")
		arena.run(0.2)
		var lob := LobView.new()
		(arena.spells.carrier(&"lob") as CarrierLob).read_view(lob)
		var saw := SawView.new()
		(arena.spells.carrier(&"saw") as CarrierSaw).read_view(saw)
		check(lob.lobs > 0 and saw.discs > 0, "a lob in the air and a disc rolling")
		lobs.append(lob)
		saws.append(saw)
		arena.free_all()
	if lobs[0].lobs == 0 or lobs[1].lobs == 0 or saws[0].discs == 0 or saws[1].discs == 0:
		return
	check(_near(lob_spells[1].radius / lob_spells[0].radius, s), "the lob bursts %.3f times as wide" % s)
	check(_near(LobLooksScript.ball_radius(lobs[1], 0) / LobLooksScript.ball_radius(lobs[0], 0), s), "and its ball is drawn %.3f times as big" % s)
	check(_near(saws[1].radius[0] / saws[0].radius[0], s), "the disc hits %.3f times as wide" % s)
	# Its look: the teeth (row slot 14, the shader's `extra.z`) and its square's pad as many times.
	var rows: Array[PackedFloat32Array] = []
	for at in 2:
		var look: SawLooksScript = own(SawLooksScript.new()) as SawLooksScript
		root.add_child(look)
		look.set_native(false)
		look.step(saws[at], func(_caster: int) -> int: return 0, null, 1.0)
		rows.append(look.get(&"_rows").duplicate())
	check(_near(rows[1][14] / rows[0][14], s), "its teeth are drawn %.3f times as long (%.2f, %.2f)" % [s, rows[0][14], rows[1][14]])
	check(_near(rows[0][14], 1.0), "a plain disc's teeth at their own size")


## A thunderbolt's bolt and its shockwave ring are drawn as many times wider as its circle strikes
## (docs/milestones/thunderbolt.md, "Bigger"; the lesson of #1468): its core and glow widths, its
## braid's swing and its ring, which runs out to the very circle it struck at any size.
func test_a_bigger_thunderbolt_draws_its_bolt_and_ring_as_wide_as_it_strikes() -> void:
	var s: float = _factor()
	var views: Array[ThunderboltView] = []
	var spells: Array[CompiledSpell] = []
	var widest: PackedFloat32Array = PackedFloat32Array()
	var thickest: PackedFloat32Array = PackedFloat32Array()
	for sized: bool in [false, true]:
		var arena := ArenaScript.new(root)
		spells.append(arena.install_cards(0, 0, _cards(&"thunderbolt", sized)).nodes[0])
		check(arena.cast(0, 0), "a thunderbolt is cast")
		var view := ThunderboltView.new()
		for step in 60:
			arena.run(1.0 / 60.0)
			(arena.spells.carrier(&"thunderbolt") as CarrierThunderbolt).read_view(view)
			if view.bolts > 0:
				break
		check(view.bolts > 0, "it struck")
		views.append(view)
		var look: ThunderboltLooksScript = own(ThunderboltLooksScript.new()) as ThunderboltLooksScript
		root.add_child(look)
		look.set_native(false)
		# Grown down whole: its look a moment after the strike.
		if view.bolts > 0:
			view.age[0] = ThunderboltLooksScript.GROW
		look.step(view, func(_caster: int) -> int: return 0)
		var wide: float = 0.0
		var thick: float = 0.0
		for n in look.segment_count():
			wide = maxf(wide, float(look.segment(n)[4]))
			thick = maxf(thick, float(look.segment(n)[5]))
		widest.append(wide)
		thickest.append(thick)
		arena.free_all()
	if views[0].bolts == 0 or views[1].bolts == 0:
		return
	check(_near(spells[1].radius / spells[0].radius, s), "it strikes %.3f times as wide" % s)
	check(_near(views[1].grown[0] / views[0].grown[0], s), "and says it grew as much")
	check(widest[0] > 0.0 and _near(widest[1] / widest[0], s), "its glow is drawn %.3f times as wide (%.2f, %.2f)" % [s, widest[0], widest[1]])
	check(thickest[0] > 0.0 and _near(thickest[1] / thickest[0], s), "its core %.3f times as thick (%.2f, %.2f)" % [s, thickest[0], thickest[1]])
	for at in 2:
		views[at].age[0] = ThunderboltLooksScript.RING_TIME
		check(_near(ThunderboltLooksScript.ring_radius(views[at], 0), spells[at].radius), "its ring runs out to the circle it struck (%.2f, %.2f)" % [ThunderboltLooksScript.ring_radius(views[at], 0), spells[at].radius])


## A bell is drawn as wide as its rim stands, at any size: `BellView.radius` is the wall's own, and its
## ring's, `BELL_RING` times it.
func test_a_bigger_bell_stands_as_wide_as_it_is_drawn() -> void:
	var stood: PackedFloat32Array = PackedFloat32Array()
	for sized: bool in [false, true]:
		var arena := ArenaScript.new(root)
		var spell: CompiledSpell = arena.install_cards(0, 0, _cards(&"bell", sized)).nodes[0]
		check(arena.cast(0, 0), "a bell is cast")
		arena.run(1.0)
		var view := BellView.new()
		(arena.spells.carrier(&"bell") as CarrierBell).read_view(view)
		check_equal(view.bells, 1, "it stands")
		if view.bells == 1:
			check(_near(view.radius[0], spell.radius), "drawn %.2f wide, as its card's radius %.2f" % [view.radius[0], spell.radius])
			stood.append(view.radius[0])
			var grid: RoomGrid = arena.projectiles.grid()
			var rim: Vector2 = view.at[0] + Vector2(view.radius[0], 0.0)
			check(not grid.line_clear(view.at[0], view.at[0] + Vector2(view.radius[0] * 1.6, 0.0)), "its wall is there")
			check(grid.clip_to_walls(view.at[0], rim + Vector2(40.0, 0.0)).distance_to(rim) < ProjectileWalls.reach_of_rim(SpellLimits.BELL_RIM), "at its rim")
		arena.free_all()
	if stood.size() == 2:
		check(_near(stood[1] / stood[0], _factor()), "a bigger one as many times as wide")


## A dash's pass: its body's hurt shape times its size (`CarrierDash._pass_reach`; played in
## tests/gameplay/actor/test_move_pass.gd), as its land cue (its radius) is drawn.
func test_a_bigger_dash_passes_wider_as_its_cue() -> void:
	var s: float = _factor()
	var arena := ArenaScript.new(root)
	var plain: CompiledSpell = arena.install_cards(0, 0, _cards(&"dash", false)).nodes[0]
	var big: CompiledSpell = arena.install_cards(0, 0, _cards(&"dash", true)).nodes[0]
	var body_big: CompiledSpell = arena.spells.compile_staff([&"dash"] as Array[StringName], ArenaScript.plain_staff(1), 2.0).nodes[0]
	check(_near(big.radius_scale / plain.radius_scale, s) and _near(big.radius / plain.radius, s), "a dash's pass and its land cue are %.3f times as wide" % s)
	check(_near(body_big.radius_scale, 2.0) and _near(body_big.radius / plain.radius, 2.0), "and a body twice the size's, twice")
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
		&"hammer":
			return Vector2(spell.ray_length, spell.ray_length + CarrierHammer.face_reach(spell))
		&"flail", &"chakram":
			return Vector2(spell.ray_length * 0.8, spell.ray_length + spell.radius)
		&"smash":
			return Vector2(spell.ray_length, Carriers.of(spell.carrier).reach_of(spell))
		&"flurry":
			# (Every one of its patch is struck; its cuts are as thick past it.)
			return Vector2(spell.ray_length * 0.7, spell.ray_length + spell.radius)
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


## The owner, 2026-12-18: "With bigger (x times) The hammer and the javelin moves the caster to the
## strike point. Instead the javelin should be longer and the hammers handle should grow to match its
## head. So the caster stays in the same location but the weapons get longer/bigger". A real wizard
## (its `StaffLook`) casts each plainly and with four Bigger along several aims: fully landed, its
## body is drawn where the plain one's is (within a pixel), its strike point is as many times further
## out, and its weapon's drawn point that strikes is on it (`StaffLook.contact_position`): the weapon
## reaches it, not the caster. Hits growing with it: `test_a_bigger_melee_carrier_strikes_...`.
func test_a_bigger_hammer_and_javelin_leave_their_caster_where_a_plain_one_does() -> void:
	var s: float = _factor()
	for card: StringName in LANDING:
		for aim: Vector2 in [Vector2.RIGHT, Vector2(1.0, 1.0).normalized(), Vector2.LEFT, Vector2(0.3, -1.0).normalized(), Vector2.DOWN]:
			var plain: Array = _landed_cast(card, false, aim)
			var big: Array = _landed_cast(card, true, aim)
			check(plain.size() == 3 and big.size() == 3, "%s aiming %s lands, plain and with four Bigger" % [card, aim])
			if plain.size() != 3 or big.size() != 3:
				continue
			var what: String = "%s aiming %s with four Bigger" % [card, aim]
			check((big[0] as Vector2).distance_to(plain[0]) <= 1.0, "%s: its caster is drawn at %s, where a plain one's is (%s)" % [what, big[0], plain[0]])
			check(_near((big[1] as Vector2).length() / (plain[1] as Vector2).length(), s), "%s strikes %.0f px out, %.2f times a plain one's %.0f" % [what, (big[1] as Vector2).length(), s, (plain[1] as Vector2).length()])
			check((big[2] as Vector2).distance_to(big[1]) <= 1.5, "%s: its weapon's point is drawn on the point it strikes (%s, struck %s)" % [what, big[2], big[1]])
			check((plain[2] as Vector2).distance_to(plain[1]) <= 1.5, "%s plain: its point on the point it strikes" % [card])


## The owner, 2026-12-31: "Yes, full length": "You stay where you are and the spear shoots out from you to
## its point." With and without the cards that lengthen it, every step a wizard's spear is landed its
## drawn point is where its stab has come to, out to its lane's end, its shaft reaching there from a
## body never drawn further forward than its lean. A foe's body goes to the point with its spear, as its warnings were made for.
func test_a_wizards_spear_reaches_its_lanes_end_while_they_stay() -> void:
	for cards: Array in [[&"javelin"], [&"reach", &"javelin"], [&"bigger", &"javelin"], [&"lumber", &"javelin"], [&"reach", &"bigger", &"javelin"]]:
		for aim: Vector2 in [Vector2.RIGHT, Vector2(1.0, 1.0).normalized(), Vector2(-0.3, -1.0).normalized()]:
			var what: String = "%s aiming %s" % [cards, aim]
			var stab: Dictionary = _spear_cast(cards, aim, false)
			check(is_equal_approx(stab["out"], stab["reach"]), "%s: its point runs out to its lane's end (%.1f of %.1f)" % [what, stab["out"], stab["reach"]])
			check(stab["off"] <= 1.0, "%s: its drawn point is where the stab has come to (%.2f px off)" % [what, stab["off"]])
			check(stab["body"] <= CarrierJavelin.GRIP_LEAN + 1.0, "%s: its body stays (%.1f px forward)" % [what, stab["body"]])
			check(stab["back"] >= -CarrierJavelin.GRIP_BACK - 4.0, "%s: nor is it thrown back (%.1f px)" % [what, stab["back"]])
	var foe: Dictionary = _spear_cast([&"javelin"], Vector2.RIGHT, true)
	check(foe["body"] > 10.0, "a foe's body still lunges with its spear (%.1f px forward)" % foe["body"])
	check(foe["off"] <= 1.0, "to the point it strikes (%.2f px off)" % foe["off"])


## A wizard, far from any wall, casting `cards` (a spear) along `aim`, their spell a `foe`'s or not: over the steps
## it is landed, how far `out` its point came and its spell's `reach`, the furthest its drawn point was
## `off` it, and how far forward (`body`) and least far (`back`) along the aim its grip was drawn.
func _spear_cast(cards: Array, aim: Vector2, foe: bool) -> Dictionary:
	var world := WizardFixture.new(root)
	var body: Actor = world.wizard(0, Vector2(600.0, 600.0), [cards, [], [], []], ArenaScript.plain_staff(cards.size()))
	var typed: Array[StringName] = []
	typed.assign(cards)
	var staff: CompiledStaff = world.spells.compile_staff(typed, ArenaScript.plain_staff(cards.size()), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe)
	world.spells.install_staff(body.id, 0, staff)
	var look: StaffLook = WizardFixture.look(body)
	var poses: StaffPoses = world.spells.poses()
	var found: Dictionary = {"out": 0.0, "reach": staff.nodes[0].ray_length, "off": 0.0, "body": -INF, "back": INF}
	world.input.send_virtual_aim(0, aim)
	world.run(2, false)
	world.spells.cast_staff(body.id, 0, body.aim_pivot(), aim, 100.0)
	for n in LAND_STEPS:
		var land: float = poses.staff_land(body.id)
		var point: Vector2 = poses.staff_land_point(body.id)
		var hand: Vector2 = body.aim_pivot()
		world.run(1, false)
		if land < 0.999 or not point.is_finite():
			continue
		var grip: float = ((body.get_node(^"Sprite") as Sprite2D).position - body.hand_offset).dot(aim)
		found["out"] = maxf(found["out"], point.length())
		found["off"] = maxf(found["off"], look.contact_position().distance_to(hand + point))
		found["body"] = maxf(found["body"], grip)
		found["back"] = minf(found["back"], grip)
	world.free_all()
	return found


## A wizard of `card` (with four Bigger when `sized`), far from any wall, casting it along `aim`:
## at the first fully landed step its strike point is furthest out (a stab's runs out), its body (its sprite's place from the hand), the point it strikes
## and its drawn point that strikes, both from the hand. Empty when it never lands.
func _landed_cast(card: StringName, sized: bool, aim: Vector2) -> Array:
	var world := WizardFixture.new(root)
	var body: Actor = world.wizard(0, Vector2(600.0, 600.0), [_cards(card, sized), [], [], []], ArenaScript.plain_staff(SIZE_CARDS + 1))
	var look: StaffLook = WizardFixture.look(body)
	var poses: StaffPoses = world.spells.poses()
	world.input.send_virtual_aim(0, aim)
	world.run(2, false)
	world.hold(0, &"staff_1")
	var found: Array = []
	for n in LAND_STEPS:
		var land: float = poses.staff_land(body.id)
		var point: Vector2 = poses.staff_land_point(body.id)
		var hand: Vector2 = body.aim_pivot()
		world.run(1, false)
		if n == 0:
			world.release(0, &"staff_1")
		if land >= 0.999 and point.is_finite() and (found.is_empty() or point.length() > (found[1] as Vector2).length() + 0.01):
			var sprite: Sprite2D = body.get_node(^"Sprite") as Sprite2D
			found = [sprite.position - body.hand_offset, point, look.contact_position() - hand]
	world.free_all()
	return found
