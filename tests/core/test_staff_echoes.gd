extends "res://tests/support/suite.gd"
## Echoes of a staff's strikes (the owner, 2026-12-17, "Draw each extra weapon"): a cast whose cards
## make several strikes (Double, Triple, Plus Two) on a carrier that plays its own staff animation
## (the Javelin, the Whip, the Flail, the Slam, the Swing) strikes N times, but its staff plays one.
## Each other strike is told to the looks as an echo (`StandInView.echo`, `Carrier.echo_rank`) at its
## own place: its hand where the strike is held and its point the one it strikes (a spear's on its
## thrust line, a lash's end, a flail's head on its own ring), playing the staff's animation.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0
## Each carrier's rows, by the names of its arrays: on, born, origin, aim.
const ROWS: Dictionary = {
	&"javelin": ["_jv_on", "_jv_born", "_jv_origin", "_jv_dir"],
	&"whip": ["_wp_on", "_wp_born", "_wp_origin", "_wp_dir"],
	&"flail": ["_fl_on", "_fl_born", "_fl_origin", "_fl_dir"],
	&"slam": ["_sl_on", "_sl_born", "_sl_origin", "_sl_dir"],
	&"swing": ["_sw_on", "_sw_born", "_sw_origin", "_sw_dir"],
}

var _arena: ArenaScript = null
var _view: StandInView = StandInView.new()


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


## The live rows of `carrier`: [born, origin, aim, the point it strikes (INF for none)] each.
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
			&"slam":
				point = (made as CarrierSlam).slam_impact(at)
		rows.append([made.get(names[1])[at], made.get(names[2])[at], made.get(names[3])[at], point])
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
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, cards)
	check(_arena.cast(0, 0), "cast %s" % [cards])
	for _n in 120:
		var rows: Array = _rows(carrier)
		var struck: bool = rows.size() == strikes
		for row: Array in rows:
			struck = struck and (carrier == &"swing" or (row[3] as Vector2).is_finite())
		if struck:
			return rows
		_arena.run(STEP)
	return []


## Each strike but the one its staff plays (the first along the staff's aim) has an echo at its
## place: held where the strike is (set aside across its line when one before it is along the same
## aim, so it is seen), along its aim, its point on its strike's point (as far aside), in its form;
## and no two are drawn in one place.
func _check_echoes(cards: Array, carrier: StringName, strikes: int) -> void:
	var rows: Array = _cast_until(cards, carrier, strikes)
	check_equal(rows.size(), strikes, "%s: %d strikes" % [cards, strikes])
	if rows.size() != strikes:
		return
	_arena.spells.read_stand_ins(_view)
	var aim: Vector2 = _arena.spells.poses().staff_pose_dir(0)
	var echoes: Dictionary = {}
	for n in _view.count:
		check_equal(_view.echo[n], 1, "%s: an echo, not a stand-in" % [cards])
		check_equal(_view.actor[n], 0, "of the caster's staff")
		echoes[_view.id[n] % StandInView.KIND_STEP] = n
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var played: int = 0
	var drawn: Array[Vector2] = []
	for row: Array in rows:
		var dir: Vector2 = row[2]
		if played == 0 and dir.is_equal_approx(aim):
			played += 1
			check(not echoes.has(row[0]), "%s: the strike its staff plays has none" % [cards])
			drawn.append(row[1])
			continue
		check(echoes.has(row[0]), "%s: a strike along %s has an echo" % [cards, dir])
		if not echoes.has(row[0]):
			continue
		var n: int = echoes[row[0]]
		var aside: Vector2 = _view.hand[n] - (row[1] as Vector2)
		check(aside.length() <= StandInView.ECHO_SHIFT * 2.0 + 0.01 and absf(aside.dot(dir)) < 0.01, "%s: held where the strike is, or beside it across its line (%s)" % [cards, aside])
		var look_dir: Vector2 = Vector2(_view.look[n * StandInView.SIZE + StaffPoses.Look.DIR_X], _view.look[n * StandInView.SIZE + StaffPoses.Look.DIR_Y])
		if carrier != &"flail":
			check(look_dir.is_equal_approx(dir), "%s: along its strike's aim (%s, %s)" % [cards, look_dir, dir])
		var point: Vector2 = row[3]
		if point.is_finite():
			check((_view.hand[n] + _view.land[n] - aside).distance_to(point) < 0.01, "%s: striking its own point (%s, %s)" % [cards, _view.hand[n] + _view.land[n] - aside, point])
		check_equal(_view.form[n], _arena.spells.poses().staff_form_id(0), "%s: in its staff's form" % [cards])
		for other: Vector2 in drawn:
			check(other.distance_to(_view.hand[n]) > 1.0 or not dir.is_equal_approx(aim), "%s: not drawn over another" % [cards])
		drawn.append(_view.hand[n])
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
		_check_echoes(_cards(multi, "flail"), &"flail", 2 if multi == &"double" else 3)
		after_each()


func test_the_slams_and_swings_other_blows_have_echoes() -> void:
	_check_echoes(_cards(&"double", "slam"), &"slam", 2)
	after_each()
	_check_echoes(_cards(&"triple", "swing"), &"swing", 3)
	after_each()
	_check_echoes(_cards(&"plus_two", "scythe"), &"swing", 3)


func test_a_single_strike_has_no_echo() -> void:
	for carrier: StringName in [&"javelin", &"whip", &"flail"]:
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
	for carrier: StringName in [&"javelin", &"whip", &"slam"]:
		var rows: Array = _cast_until([carrier], carrier, 1)
		check_equal(rows.size(), 1, "%s strikes" % carrier)
		if rows.size() == 1:
			var landed: Vector2 = _arena.spells.poses().staff_land_point(0)
			check(((rows[0][1] as Vector2) + landed).distance_to(rows[0][3]) < 0.01, "%s: the staff lands on its point (%s, %s)" % [carrier, (rows[0][1] as Vector2) + landed, rows[0][3]])
		after_each()
