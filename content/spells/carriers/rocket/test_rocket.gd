extends "res://tests/support/card_rig.gd"
## The Rocket card (content/spells/carriers/rocket/; the owner, 2026-12-17): a shot that starts slow
## and speeds up hard, bursts big where it hits, wobbles and smokes as it flies (its look), while its
## caster's staff turns into a bazooka (its staff form).
const ComboFiles := preload("res://tests/support/combo_files.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

const COMBOS: Array[String] = ["rocket_splash", "rocket_wall_burst", "rocket_burning_burst"]
## Steps of its wind-up and a few more, before its shot flies.
const WIND_STEPS: int = 12


func test_the_card_is_a_rocket() -> void:
	var card := _check_card(&"rocket", 2) as CarrierCard
	if card == null:
		return
	check_equal(card.carrier, &"rocket", "it fires a rocket")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder description is short (%d)" % card.description.length())
	check_equal(card.staff_form, &"bazooka", "its staff turns into a bazooka while it fires")
	check(card.blueprint != null, "behind a blueprint: not in the core set")
	check(card.look_shader == preload("res://content/spells/carriers/rocket/rocket.gdshader"), "drawn by its folder's shader")
	check(card.look_problems().is_empty(), "a canvas-item shader")
	check_equal(card.end_cue, &"rocket_burst", "its burst's cue")


func test_its_staff_eases_into_the_bazooka_and_back() -> void:
	var card: CarrierCard = _carrier_card(&"rocket")
	var forms: Array[float] = []
	for key: Dictionary in card.staff_pose:
		forms.append(float(key.get("form", 0.0)))
	check(card.wind_up > 0.0 and forms[0] > 0.0, "it forms through its wind-up, before it fires")
	check_equal(forms[forms.size() - 1], 0.0, "and goes back to the staff after")
	check(not StaffForms.contact(&"bazooka", Vector2(16.0, 0.0), Vector2(1.0, 1.0)).is_equal_approx(Vector2(16.0, 0.0)), "it fires from the bazooka's muzzle, past the tip")


func test_the_combos_exist() -> void:
	var found: Array[String] = []
	for combo: Dictionary in ComboFiles.read_all():
		found.append(combo["id"])
	for id: String in COMBOS:
		check(found.has(id), "the combo %s exists" % id)


func test_its_tags_are_a_flying_shot_s() -> void:
	var rocket: Carrier = Carriers.of(&"rocket")
	check_equal(rocket.traits(), Carriers.of(&"atom").traits(), "a flying shot of the manager's, as the atom")
	check_equal(rocket.numbers(), Carriers.of(&"atom").numbers(), "and its numbers count as an atom's")
	check(rocket.works(ModifierBase.Behaviour.BOUNCE) and rocket.works(ModifierBase.Behaviour.HOMING), "bounce and homing work on it")
	check(rocket.own_blast() > 0.0 and Carriers.of(&"atom").own_blast() == 0.0, "it bursts of its own; the atom does not")


## Its own burst is a blast under its cards': a Blast card makes it bigger, with the rocket's cue.
func test_its_burst_is_a_blast_and_a_blast_card_grows_it() -> void:
	var bare: CompiledSpell = _compile_with(&"rocket", [])
	check_equal(bare.behaviour(ModifierBase.Behaviour.BLAST), CarrierRocket.BURST, "a bare rocket bursts BURST round")
	check_equal(bare.cue_of(ModifierBase.Behaviour.BLAST), &"rocket_burst", "with its card's burst")
	check(bare.blast_hit != null, "and hits with a burst")
	var blasted: CompiledSpell = _compile_with(&"rocket", [&"blast"])
	check_equal(blasted.behaviour(ModifierBase.Behaviour.BLAST), CarrierRocket.BURST + _modifier(&"blast").behaviour_strength, "a Blast card adds its own")
	check_equal(blasted.cue_of(ModifierBase.Behaviour.BLAST), &"rocket_burst", "and it is still the rocket's burst")
	var bolt: CompiledSpell = _compile_with(&"bolt", [])
	check_equal(bolt.behaviour(ModifierBase.Behaviour.BLAST), 0.0, "a bolt bursts not")


func test_it_starts_slow_and_speeds_up_hard() -> void:
	var card: CarrierCard = _carrier_card(&"rocket")
	var tag: int = _cast_carrier(&"rocket", 0, Vector2.ZERO)
	_tick(WIND_STEPS)
	var slots: Array[int] = _slots(tag)
	check_equal(slots.size(), 1, "one rocket flies")
	if slots.is_empty():
		return
	var early: float = _mgr.get_velocity_of(slots[0]).length()
	# Near its life's end (its shot flew a step or two of WIND_STEPS already).
	_tick(ceili(card.lifetime * 0.9 / DT))
	var late: float = _mgr.get_velocity_of(slots[0]).length() if _mgr.is_alive(slots[0]) else 0.0
	check(early < card.speed * 0.5, "slow off the tube: %.0f of its %.0f" % [early, card.speed])
	check(late > card.speed * 1.5, "fast late: %.0f" % late)
	check(early > 0.0, "but never still")


## As far as its speed and life say: flown into the open, it ends about speed x life from where it
## left, as every shot does, most of the way late.
func test_it_goes_as_far_as_its_speed_and_life_say() -> void:
	var card: CarrierCard = _carrier_card(&"rocket")
	var tag: int = _cast_carrier(&"rocket", 0, Vector2.ZERO)
	_tick(WIND_STEPS)
	var slots: Array[int] = _slots(tag)
	check_equal(slots.size(), 1, "one rocket flies")
	if slots.is_empty():
		return
	var start: Vector2 = _mgr.get_position_of(slots[0])
	var half_way: float = 0.0
	var last: Vector2 = start
	var steps: int = 0
	while _mgr.is_alive(slots[0]) and steps < ceili(card.lifetime / DT) + 10:
		last = _mgr.get_position_of(slots[0])
		_tick(1)
		steps += 1
		if steps == ceili(card.lifetime * 0.5 / DT):
			half_way = last.distance_to(start)
	var flown: float = last.distance_to(start)
	var says: float = card.speed * card.lifetime
	check(absf(flown - says) < says * 0.12, "it flew %.0f of the %.0f its speed and life say" % [flown, says])
	check(half_way < flown * 0.35, "under a third of it in the first half of its life: %.0f" % half_way)


func test_it_bursts_where_it_hits_and_catches_what_stands_near() -> void:
	var first := _target(Vector2(120.0, 0.0))
	var beside := _target(Vector2(120.0, 34.0))
	var far := _target(Vector2(120.0, 120.0))
	_cast_carrier(&"rocket", 0, Vector2.ZERO)
	_tick(120)
	var hit: Array = _hit_targets()
	check(hit.has(first), "it struck the target on its way")
	check(hit.has(beside), "its burst caught the one beside it")
	check(not hit.has(far), "and not one far off")


func test_it_bursts_on_a_wall_it_hits() -> void:
	var walls: Array[Rect2] = [Rect2(160.0, -80.0, 16.0, 160.0)]
	_mgr.set_walls(walls)
	var near := _target(Vector2(140.0, 34.0))
	_cast_carrier(&"rocket", 0, Vector2.ZERO)
	_tick(120)
	check(_hit_targets().has(near), "its burst on the wall caught the target tucked beside it")


func test_it_works_for_all_four_players_at_once() -> void:
	_seat_wizards()
	var targets: Array[Node2D] = _four_players_cast([&"rocket"])
	_tick(120)
	_check_own_targets_hit(targets, "rocket")


## Regression (the owner, 2026-12-18: "bigger, bigger, bigger, bigger, rocket" hit far wider than it
## was drawn): its look grew by a fixed part and a little a zoom, so four Bigger drew it under three
## times as big while it hit six and a half times as wide. Now what it draws is its zoom-1 rocket
## times its zoom, so a grown rocket's drawn size to its hit radius is a plain one's.
func test_a_bigger_rocket_is_drawn_as_many_times_bigger_as_it_hits() -> void:
	var plain: CompiledSpell = _compile_with(&"rocket", [])
	var bigger: CompiledSpell = _compile_with(&"rocket", [&"bigger", &"bigger", &"bigger", &"bigger"])
	if plain == null or bigger == null:
		return
	var grown: float = bigger.radius / plain.radius
	check(grown > 6.0, "four Bigger hit over six times as wide (%.2f)" % grown)
	var plain_drawn: Vector2 = CarrierRocket.drawn_reach(plain.radius)
	var bigger_drawn: Vector2 = CarrierRocket.drawn_reach(bigger.radius)
	# In whole zoom steps (a plain rocket's radius 5 rounds down to zoom 1): within a step's share.
	for axis in 2:
		var drawn_grown: float = bigger_drawn[axis] / plain_drawn[axis]
		check(drawn_grown >= grown * 0.8 and drawn_grown <= grown * 1.25, "drawn as many times bigger as it hits, axis %d (%.2f against %.2f)" % [axis, drawn_grown, grown])
	check(bigger_drawn.x / bigger.radius >= plain_drawn.x / plain.radius * 0.8, "its length to its hit radius is a plain rocket's")


## A large stack too (the owner, 2026-12-19: the look's zoom once stopped at 15, so from six Bigger a
## rocket hit wider while it was drawn no bigger): eight Bigger (43 times) are drawn as many times
## bigger as they hit, under LOOK_ZOOM_MAX.
func test_eight_bigger_are_drawn_as_many_times_bigger_as_they_hit() -> void:
	var plain: CompiledSpell = _compile_with(&"rocket", [])
	var cards: Array = []
	for n in 8:
		cards.append(&"bigger")
	var bigger: CompiledSpell = _compile_with(&"rocket", cards)
	if plain == null or bigger == null:
		return
	var grown: float = bigger.radius / plain.radius
	check(grown > 40.0, "eight Bigger hit over forty times as wide (%.1f)" % grown)
	check(Manager.look_zoom(bigger.radius) < Manager.LOOK_ZOOM_MAX, "its zoom (%d) is under the cap (%d)" % [Manager.look_zoom(bigger.radius), Manager.LOOK_ZOOM_MAX])
	# Its length to its hit radius is what the zoom's rule makes it (LOOK_CELL_PER_RADIUS zoom a pixel
	# of radius), as a four-Bigger one's: a plain rocket's radius 5 rounds down to zoom 1, so the ratio
	# is taken against the rule, not the plain one.
	var rule: float = CarrierRocket.LOOK_LONG * Manager.LOOK_CELL_PER_RADIUS / ArtDetail.DETAIL
	var four: float = plain.radius * pow(1.6, 4)
	for radius: float in [four, bigger.radius]:
		var ratio: float = CarrierRocket.drawn_reach(radius).x / radius
		check(ratio >= rule * 0.9 and ratio <= rule * 1.1, "at radius %.1f its length is its hit radius times the rule (%.3f against %.3f)" % [radius, ratio, rule])
	# Its zoom comes through the drawn row whole.
	var rows := PackedFloat32Array()
	rows.resize(Manager.DRAW_STRIDE)
	rows[8] = Manager.look_color(1, Manager.look_zoom(bigger.radius), 0).r
	check_equal(Manager.row_zoom(rows, 0), Manager.look_zoom(bigger.radius), "and its row carries that zoom")
	# The cap is past the whole picture: a shot at it reaches over the screen (640 x 360 world pixels)
	# from its middle every way.
	check(float(Manager.LOOK_ZOOM_MAX) / Manager.LOOK_CELL_PER_RADIUS > Vector2(640.0, 360.0).length(), "the cap is past the whole picture")


## Its head shader draws it by CarrierRocket's numbers, each times its zoom (`drawn_reach`), never a
## fixed part plus a little a zoom.
func test_its_shader_draws_it_by_its_numbers_times_its_zoom() -> void:
	var code: String = (load("res://content/spells/carriers/rocket/rocket.gdshader") as Shader).code
	var numbers: Dictionary = {
		"LOOK_LONG": CarrierRocket.LOOK_LONG, "LOOK_WIDE": CarrierRocket.LOOK_WIDE, "LOOK_NOSE": CarrierRocket.LOOK_NOSE,
		"LOOK_FIN": CarrierRocket.LOOK_FIN, "LOOK_FLAME": CarrierRocket.LOOK_FLAME,
	}
	for name: String in numbers:
		var line := RegEx.create_from_string("const float %s = ([0-9.]+);" % name).search(code)
		check(line != null and is_equal_approx(float(line.get_string(1)), numbers[name]), "the shader's %s is CarrierRocket's" % name)
	check(code.contains("float long_half = LOOK_LONG * z;"), "its length grows with its zoom alone")
	check(code.contains("float wide = LOOK_WIDE * z;"), "its width too")
	check(code.contains("float taper = LOOK_NOSE * grown;") and code.contains("float fin = LOOK_FIN * grown;") and code.contains("float flame = LOOK_FLAME * grown"), "and its nose, fins and flame")


## Its smoke leaves its tail at any size: a shot's zoom reads back from its drawn row as it was
## written (`row_zoom`, `StillShotView.zoom`), and the plume is born `behind` it times that.
func test_its_drawn_row_tells_its_zoom() -> void:
	for zoom: int in [0, 1, 8, 15, 63, Manager.LOOK_ZOOM_MAX]:
		for ramp: int in [0, 3, 9]:
			var rows := PackedFloat32Array()
			rows.resize(Manager.DRAW_STRIDE)
			rows[8] = Manager.look_color(ramp, zoom, 0).r
			check_equal(Manager.row_zoom(rows, 0), zoom, "zoom %d, ramp %d reads back" % [zoom, ramp])
