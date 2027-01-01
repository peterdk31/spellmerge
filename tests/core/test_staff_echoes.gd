extends "res://tests/support/suite.gd"
## Echoes of a staff's strikes (the owner, 2026-12-17, "Draw each extra weapon"): a cast whose cards
## make several strikes (Double, Triple, Plus Two) on a carrier that plays its own staff animation
## (the Javelin, the Whip, the Flail, the Chakram, the Hammer, the Swing) strikes N times, but its staff plays one.
## Each other strike is told to the looks as an echo (`StandInView.echo`, `Carrier.echo_rank`) at its
## own place: its hand where the strike is held and its point the one it strikes (a spear's on its
## thrust line, a lash's end, a flail's head on its own ring), playing the staff's animation.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0
## Each carrier's rows, by the names of its arrays: on, born, origin, aim, spell, age, wind, life.
const ROWS: Dictionary = {
	&"javelin": ["_jv_on", "_jv_born", "_jv_origin", "_jv_dir", "_jv_spell", "_jv_age", "_jv_wind", "_jv_life"],
	&"whip": ["_wp_on", "_wp_born", "_wp_origin", "_wp_dir", "_wp_spell", "_wp_age", "_wp_wind", "_wp_life"],
	&"chakram": ["_ck_on", "_ck_born", "_ck_origin", "_ck_dir", "_ck_spell", "_ck_age", "_ck_wind", "_ck_life"],
	&"flail": ["_fl_on", "_fl_born", "_fl_origin", "_fl_dir", "_fl_spell", "_fl_age", "_fl_wind", "_fl_life"],
	&"hammer": ["_sl_on", "_sl_born", "_sl_origin", "_sl_dir", "_sl_spell", "_sl_age", "_sl_wind", "_sl_life"],
	&"swing": ["_sw_on", "_sw_born", "_sw_origin", "_sw_dir", "_sw_spell", "_sw_age", "_sw_wind", "_sw_life"],
	&"flurry": ["_fr_on", "_fr_born", "_fr_origin", "_fr_dir", "_fr_spell", "_fr_age", "_fr_wind", "_fr_life"],
	&"claws": ["_cl_on", "_cl_born", "_cl_origin", "_cl_dir", "_cl_spell", "_cl_age", "_cl_wind", "_cl_life"],
}
## Each carrier's side its strike turns (`StaffPoses.up_side` of its aim when it keeps none).
const SIDES: Dictionary = {&"flail": "_fl_side", &"swing": "_sw_side", &"claws": "_cl_side"}

var _arena: ArenaScript = null
## Whether the next cast is a foe's build (a Flail whirls only there; a wizard's balls are each drawn themselves).
var _foe: bool = false
var _view: StandInView = StandInView.new()


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null
	_foe = false


## The live rows of `carrier`: [born, origin, aim, the point it strikes (INF for none), its spell,
## its age, wind-up, strike and side, and `carrier`] each.
func _rows(carrier: StringName) -> Array:
	var made: Carrier = _arena.spells.carrier(carrier)
	var names: Array = ROWS[carrier]
	var on: PackedByteArray = made.get(names[0])
	var rows: Array = []
	for at in on.size():
		if on[at] == 0:
			continue
		var point: Vector2 = Vector2.INF
		match carrier:
			&"javelin":
				point = (made as CarrierJavelin).thrust_point(at)
			&"whip":
				point = (made as CarrierWhip).lash_point(at)
			&"flail":
				point = (made as CarrierFlail).head_of(at)
			&"chakram":
				point = (made as CarrierChakram).head_of(at)
			&"hammer":
				point = (made as CarrierHammer).slam_impact(at)
		var dir: Vector2 = made.get(names[3])[at]
		var side: int = made.get(SIDES[carrier])[at] if SIDES.has(carrier) else StaffPoses.up_side(dir)
		rows.append([made.get(names[1])[at], made.get(names[2])[at], dir, point, made.get(names[4])[at], made.get(names[5])[at], made.get(names[6])[at], made.get(names[7])[at], side, carrier])
	return rows


## The cards of `multi` on `carrier`: a Double or a Triple leads that many carriers, which leave as
## one cast; Plus Two makes the one carrier three.
static func _cards(multi: StringName, carrier: String) -> Array:
	match multi:
		&"double":
			return [multi, carrier, carrier]
		&"triple":
			return [multi, carrier, carrier, carrier]
	return [multi, carrier]


## Casts `cards` and steps until `strikes` of `carrier` are out and have struck (where they strike a
## point), at most 2 s; the rows then, or [] when they never were.
func _cast_until(cards: Array, carrier: StringName, strikes: int) -> Array:
	return _cast_until_all(cards, [carrier], strikes)


## Casts `cards` and steps until `strikes` of `carriers` together are out and have struck (where they
## strike a point), at most 2 s; the rows of them all then, or [] when they never were.
func _cast_until_all(cards: Array, carriers: Array, strikes: int) -> Array:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, cards, 0.0, _foe)
	check(_arena.cast(0, 0), "cast %s" % [cards])
	for _n in 120:
		var rows: Array = []
		for carrier: StringName in carriers:
			rows.append_array(_rows(carrier))
		var struck: bool = rows.size() == strikes
		for row: Array in rows:
			struck = struck and (row[9] == &"swing" or row[9] == &"flurry" or row[9] == &"claws" or (row[3] as Vector2).is_finite())
		if struck:
			return rows
		_arena.run(STEP)
	return []


## Each strike but the one its staff plays (the first along the staff's aim of the spell it plays)
## has an echo at its place: held where the strike is (set aside across its line when another is
## along the same aim, so it is seen), along its aim, its point on its strike's point (as far aside),
## in its own carrier's form; one of another carrier than the staff plays plays its own carrier's
## animation at its own age; and no two are drawn in one place.
func _check_echoes(cards: Array, carrier: StringName, strikes: int) -> void:
	_check_mixed(cards, [carrier], strikes)


func _check_mixed(cards: Array, carriers: Array, strikes: int) -> void:
	var rows: Array = _cast_until_all(cards, carriers, strikes)
	check_equal(rows.size(), strikes, "%s: %d strikes" % [cards, strikes])
	if rows.size() != strikes:
		return
	_arena.spells.read_stand_ins(_view)
	var poses: StaffPoses = _arena.spells.poses()
	var aim: Vector2 = poses.staff_pose_dir(0)
	var playing: StringName = poses.staff_form_id(0)
	# Each echo by its form and its row's birth (two carriers' rows may share a birth).
	var echoes: Dictionary = {}
	for n in _view.count:
		check_equal(_view.echo[n], 1, "%s: an echo, not a stand-in" % [cards])
		check_equal(_view.actor[n], 0, "of the caster's staff")
		echoes["%s/%d" % [_view.form[n], _view.id[n] % StandInView.KIND_STEP]] = n
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var played: int = 0
	var drawn: Array = []
	var own: PackedFloat32Array = PackedFloat32Array()
	own.resize(StandInView.SIZE)
	for row: Array in rows:
		var dir: Vector2 = row[2]
		var spell: CompiledSpell = row[4]
		if played == 0 and dir.is_equal_approx(aim) and spell.staff_form == playing:
			played += 1
			drawn.append([row[1], dir])
			check(not echoes.has("%s/%d" % [spell.staff_form, row[0]]), "%s: the strike its staff plays has none" % [cards])
			continue
		var key: String = "%s/%d" % [spell.staff_form, row[0]]
		check(echoes.has(key), "%s: a %s strike along %s has an echo in its own form (%s)" % [cards, row[9], dir, spell.staff_form])
		if not echoes.has(key):
			continue
		var n: int = echoes[key]
		var from: int = n * StandInView.SIZE
		var aside: Vector2 = _view.hand[n] - (row[1] as Vector2)
		check(aside.length() <= StandInView.ECHO_SHIFT * 2.0 + 0.01 and absf(aside.dot(dir)) < 0.01, "%s: held where the strike is, or beside it across its line (%s)" % [cards, aside])
		var look_dir: Vector2 = Vector2(_view.look[from + StaffPoses.Look.DIR_X], _view.look[from + StaffPoses.Look.DIR_Y])
		if row[9] != &"flail":
			check(look_dir.is_equal_approx(dir), "%s: along its strike's aim (%s, %s)" % [cards, look_dir, dir])
		var point: Vector2 = row[3]
		if point.is_finite():
			check((_view.hand[n] + _view.land[n] - aside).distance_to(point) < 0.01, "%s: striking its own point (%s, %s)" % [cards, _view.hand[n] + _view.land[n] - aside, point])
		check_equal(_view.form[n], spell.staff_form, "%s: in its own carrier's form" % [cards])
		if spell.staff_form != &"":
			check(_view.look[from + StandInView.FORM] > 0.0, "%s: its %s shows its weapon (%f)" % [cards, row[9], _view.look[from + StandInView.FORM]])
		if spell.staff_form != playing:
			# Another carrier than its staff's: its own animation, at its own age.
			check(poses.read_stand_in(spell, row[5], row[6], row[7], look_dir, row[8], own, 0), "%s: its %s plays an animation" % [cards, row[9]])
			for c in StandInView.SIZE:
				check(is_equal_approx(_view.look[from + c], own[c]), "%s: its %s's own animation (number %d: %f, %f)" % [cards, row[9], c, _view.look[from + c], own[c]])
		for other: Array in drawn:
			check((other[0] as Vector2).distance_to(_view.hand[n]) > 1.0 or not dir.is_equal_approx(other[1]), "%s: not drawn over another" % [cards])
		drawn.append([_view.hand[n], dir])
	check_equal(played, 1, "%s: its staff plays one" % [cards])
	check_equal(_view.count, strikes - 1, "%s: an echo for each other" % [cards])


func test_the_javelins_other_thrusts_have_echoes() -> void:
	for multi: StringName in [&"double", &"triple", &"plus_two"]:
		_check_echoes(_cards(multi, "javelin"), &"javelin", 2 if multi == &"double" else 3)
		after_each()


func test_the_whips_other_lashes_have_echoes() -> void:
	for multi: StringName in [&"double", &"triple", &"plus_two"]:
		_check_echoes(_cards(multi, "whip"), &"whip", 2 if multi == &"double" else 3)
		after_each()


func test_the_flails_other_heads_have_echoes() -> void:
	for multi: StringName in [&"double", &"triple", &"plus_two"]:
		_foe = true
		_check_echoes(_cards(multi, "flail"), &"flail", 2 if multi == &"double" else 3)
		after_each()


func test_the_claws_other_rakes_have_echoes() -> void:
	for multi: StringName in [&"double", &"plus_two"]:
		_check_echoes(_cards(multi, "claws"), &"claws", 2 if multi == &"double" else 3)
		after_each()


func test_the_chakrams_other_rings_have_echoes() -> void:
	for multi: StringName in [&"double", &"triple", &"plus_two"]:
		_check_echoes(_cards(multi, "chakram"), &"chakram", 2 if multi == &"double" else 3)
		after_each()


func test_the_slams_and_swings_other_blows_have_echoes() -> void:
	_check_echoes(_cards(&"double", "hammer"), &"hammer", 2)
	after_each()
	_check_echoes(_cards(&"triple", "katana"), &"flurry", 3)
	after_each()
	_check_echoes(_cards(&"plus_two", "scythe"), &"swing", 3)


## A Double of two different carriers (the owner, 2026-12-17: "each echo shows its own carrier's
## weapon"): the staff plays the first; the other's echo is its own weapon, its own animation, on its
## own point, set aside from the staff's along the same aim.
func test_a_double_of_two_carriers_echoes_each_ones_weapon() -> void:
	_check_mixed([&"double", "javelin", "whip"], [&"javelin", &"whip"], 2)
	after_each()
	_foe = true
	_check_mixed([&"double", "flail", "hammer"], [&"flail", &"hammer"], 2)
	after_each()
	_check_mixed([&"double", "katana", "javelin"], [&"flurry", &"javelin"], 2)
	after_each()
	_check_mixed([&"triple", "javelin", "whip", "javelin"], [&"javelin", &"whip"], 3)


## A strike of another carrier older than the animation its staff plays is an earlier cast's (the
## staff began another since): it shows no echo, and never follows the newer cast's staff.
func test_an_older_casts_other_carrier_shows_no_echo() -> void:
	_foe = true
	var rows: Array = _cast_until_all([&"double", "javelin", "flail"], [&"javelin", &"flail"], 2)
	check_equal(rows.size(), 2, "a thrust and a whirl")
	if rows.size() != 2:
		return
	for _n in 6:
		_arena.run(STEP)
	check_equal(_rows(&"flail").size(), 1, "the whirl still out, older than a step")
	_arena.spells.read_stand_ins(_view)
	check_equal(_view.count, 1, "the whirl's echo")
	for row: Array in rows:
		if row[9] == &"javelin":
			# The staff starts over now for the thrust's spell, as a new cast of it would.
			var poses: StaffPoses = _arena.spells.poses()
			poses.start(0, row[4], poses.played_tag(0), 0.0, row[7], row[2], StaffPoses.up_side(row[2]), true)
	_arena.spells.read_stand_ins(_view)
	check_equal(_view.count, 0, "the older whirl shows none")


func test_a_single_strike_has_no_echo() -> void:
	for carrier: StringName in [&"javelin", &"whip", &"flail", &"claws", &"chakram"]:
		_foe = carrier == &"flail"
		var rows: Array = _cast_until([carrier], carrier, 1)
		check_equal(rows.size(), 1, "%s strikes" % carrier)
		_arena.spells.read_stand_ins(_view)
		check_equal(_view.count, 0, "%s: its staff plays it, with no echo" % carrier)
		after_each()


func test_an_echo_goes_with_its_strike() -> void:
	var rows: Array = _cast_until(_cards(&"triple", "javelin"), &"javelin", 3)
	check_equal(rows.size(), 3, "three thrusts")
	var steps: int = 0
	while steps < 240 and not _rows(&"javelin").is_empty():
		_arena.run(STEP)
		steps += 1
	check(_rows(&"javelin").is_empty(), "the thrusts end")
	_arena.spells.read_stand_ins(_view)
	check_equal(_view.count, 0, "and their echoes with them")


## The staff's own strike lands on its own point, not on the last of its cast's (each tells the
## animation where it struck: only the one it plays is heard).
func test_the_staff_lands_on_the_strike_it_plays() -> void:
	for carrier: StringName in [&"javelin", &"whip"]:
		var rows: Array = _cast_until(_cards(&"plus_two", carrier), carrier, 3)
		check_equal(rows.size(), 3, "%s: three strikes" % carrier)
		var poses: StaffPoses = _arena.spells.poses()
		var aim: Vector2 = poses.staff_pose_dir(0)
		var landed: Vector2 = poses.staff_land_point(0)
		for row: Array in rows:
			if (row[2] as Vector2).is_equal_approx(aim):
				check(((row[1] as Vector2) + landed).distance_to(row[3]) < 0.01, "%s: the staff's lands on its own point (%s, %s)" % [carrier, (row[1] as Vector2) + landed, row[3]])
		after_each()


## A single strike's staff still lands on its point (the strike it plays is the one along its aim).
func test_a_single_strike_still_lands_the_staff() -> void:
	for carrier: StringName in [&"javelin", &"whip", &"hammer"]:
		var rows: Array = _cast_until([carrier], carrier, 1)
		check_equal(rows.size(), 1, "%s strikes" % carrier)
		if rows.size() == 1:
			var landed: Vector2 = _arena.spells.poses().staff_land_point(0)
			check(((rows[0][1] as Vector2) + landed).distance_to(rows[0][3]) < 0.01, "%s: the staff lands on its point (%s, %s)" % [carrier, (rows[0][1] as Vector2) + landed, rows[0][3]])
		after_each()
