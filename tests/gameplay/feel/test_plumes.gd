extends "res://tests/support/suite.gd"
## Smoke plumes (gameplay/feel/plumes.gd, `PlumeKind`, content/plumes; the owner, 2026-12-17): one
## emitter whose looks are data, raised by a carrier's flying shots (the Rocket's trail, from a view
## of its card body's drawn shots), a status (a burning body), a cue's `plume` part (a burst's
## smoke, standing and thinning) and a `MoteSource` naming one (a lit fire pit). Drawing only: it
## thins with the "Effects" row and stops with particles off, and every puff is a row of one ring.
## Its uses (the owner, 2026-12-17): a Lob's fuse and burst, the Rocket's back-blast, an exploding
## barrel's wreck, a Hammer's crater, a portal closing and a wall crumbling in pale dust, and burning
## ground (its per-room cap: tests/gameplay/feel/test_cover_motes.gd).
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const ROCKET := preload("res://content/spells/carriers/rocket/rocket.tres")
const BOLT := preload("res://content/spells/carriers/bolt/bolt.tres")
const FIRE_PIT := preload("res://content/props/fire_pit/fire_pit.tres")
const BARREL := preload("res://content/props/exploding_barrel/exploding_barrel.tres")
const FLOOR := preload("res://content/cover/floor/floor.tres")
const WALL := preload("res://content/spells/carriers/wall/wall.tres")

var registry: RegistryScript
var plumes: PlumesScript


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	plumes = PlumesScript.new()
	root.add_child(plumes)
	plumes.use_kinds(_kinds())


func after_each() -> void:
	plumes.free()


func _kinds() -> Array[PlumeKind]:
	var kinds: Array[PlumeKind] = []
	for found: Resource in registry.get_all(&"plumes"):
		kinds.append(found as PlumeKind)
	return kinds


func test_every_kind_is_sound_and_raised_by_something_real() -> void:
	var kinds: Array[PlumeKind] = _kinds()
	check(kinds.size() >= 4, "the kinds are found under plumes")
	var cues: Array[StringName] = []
	for found: Resource in registry.get_all(&"cues"):
		for part: Dictionary in (found as CueBase).parts:
			if StringName(part.get("part", "")) == &"plume":
				cues.append(StringName(part.get("kind", "")))
	for kind in kinds:
		check_equal(kind.problems(), PackedStringArray(), "%s has no problems" % kind.id)
		check(plumes.kind_index(kind.id) >= 0, "%s is in the table" % kind.id)
		for carrier: StringName in kind.carriers:
			var card := registry.get_resource(&"spells", carrier) as CarrierCard
			# Its shots found by their own shader, or a ball Feel draws and trails itself (a Lob's).
			check(card != null and (card.look_shader != null or carrier == LobLooksScript.CARRIER), "%s's carrier %s draws with its own shader, or Feel trails it" % [kind.id, carrier])
	for named: StringName in cues:
		check(plumes.kind_index(named) >= 0, "a cue's plume part names the kind %s" % named)
	check(cues.has(&"burst_smoke"), "the bursts' cues raise burst smoke")


func test_a_bad_kind_says_why() -> void:
	var kind := PlumeKind.new()
	kind.id = &"bad"
	kind.colours = PackedColorArray([Color(0.5, 0.5, 0.5, 0.5)])
	check(kind.problems().size() > 0, "a last colour that is not see-through would pop")
	kind.colours = PackedColorArray([Color(0.5, 0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5, 0.0)])
	check_equal(kind.problems(), PackedStringArray(), "")
	kind.life = Vector2(2.0, 1.0)
	check(kind.problems().size() > 0, "life runs from the least to the most")


func test_a_cue_plume_part_is_checked() -> void:
	var cue := CueBase.new()
	cue.id = &"test"
	cue.parts = [{"part": &"plume", "kind": &"burst_smoke", "reach": 0.5, "seconds": 1.0}]
	check_equal(cue.problems(), PackedStringArray(), "")
	cue.parts = [{"part": &"plume", "seconds": 99.0, "count": 3}]
	check_equal(cue.problems().size(), 3, "no kind, too long, an unknown key")


func test_the_rocket_trails_its_plume_behind_it_and_a_bolt_none() -> void:
	var mgr := own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 2000.0, 400.0))
	mgr.set_cap(64)
	root.add_child(mgr)
	var spells := own(SpellsScript.new()) as SpellRuntime
	spells.registry = registry
	spells.projectiles = mgr
	spells.register_bodies()
	mgr.still_shots_drawn.connect(plumes.see)
	var body: int = mgr.register_body(ROCKET.look_shader, ManagerScript.MESH_HEAD)
	plumes.attach(mgr.shot_view, spells)
	check(plumes.watches(body), "the rocket's body is watched")
	# A bolt first: no plume names it.
	var bolt: int = mgr.spawn(0, Vector2(100.0, 100.0), Vector2(200.0, 0.0), 5.0, BOLT.radius)
	mgr.set_carrier_card(bolt, BOLT.id)
	_run(mgr, 30)
	check_equal(plumes.given, 0, "a bolt raises no plume")
	# Fired right, left, up and down a diagonal: the plume is always behind it.
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(1.0, 1.0).normalized()]:
		var start: Vector2 = Vector2(1000.0, 200.0)
		var before: int = plumes.given
		var slot: int = mgr.spawn(0, start, way * 150.0, 5.0, ROCKET.radius)
		mgr.set_carrier_card(slot, ROCKET.id, body)
		_run(mgr, 40)
		var at: Vector2 = mgr.shot_view.get_position_of(slot)
		check(plumes.given - before > 15, "its flight gives off its plume (%d), way %s" % [plumes.given - before, way])
		var behind: int = 0
		for r in range(before, plumes.given):
			var born: Vector2 = plumes.born_at(r)
			if (born - at).dot(way) < 0.0 and absf((born - start).cross(way)) < 8.0:
				behind += 1
		check_equal(behind, plumes.given - before, "every puff is born behind it along its way %s" % way)
		mgr.end_life(slot)
		_run(mgr, 2)
	check(plumes.drawn() > 0, "the ring is drawn")


## Regression (the owner, 2026-12-18): a rocket of four Bigger is drawn its zoom times as long, so its
## smoke is born `behind` it times its zoom, at its grown tail, never inside it.
func test_a_bigger_rocket_s_smoke_leaves_its_grown_tail() -> void:
	var mgr := own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 2000.0, 400.0))
	mgr.set_cap(64)
	root.add_child(mgr)
	var spells := own(SpellsScript.new()) as SpellRuntime
	spells.registry = registry
	spells.projectiles = mgr
	spells.register_bodies()
	mgr.still_shots_drawn.connect(plumes.see)
	var body: int = mgr.register_body(ROCKET.look_shader, ManagerScript.MESH_HEAD)
	plumes.attach(mgr.shot_view, spells)
	var kind: PlumeKind = load("res://content/plumes/rocket_trail.tres") as PlumeKind
	var bigger: float = ROCKET.radius * pow(1.6, 4)
	var zoom: int = ManagerScript.look_zoom(bigger)
	check(zoom >= 6, "four Bigger draw it at zoom %d" % zoom)
	var nearest: Dictionary = {}
	for radius: float in [ROCKET.radius, bigger]:
		var before: int = plumes.given
		var slot: int = mgr.spawn(0, Vector2(400.0, 200.0), Vector2.RIGHT * 150.0, 5.0, radius)
		mgr.set_carrier_card(slot, ROCKET.id, body)
		_run(mgr, 20)
		var at: Vector2 = mgr.shot_view.get_position_of(slot)
		check(plumes.given > before, "it smokes at radius %.1f" % radius)
		var least: float = INF
		for r in range(before, plumes.given):
			least = minf(least, at.x - plumes.born_at(r).x)
		nearest[radius] = least
		mgr.end_life(slot)
		_run(mgr, 2)
	check(nearest[ROCKET.radius] < kind.behind * zoom * 0.5, "a plain rocket smokes close behind it (%.1f)" % nearest[ROCKET.radius])
	check(nearest[bigger] >= kind.behind * zoom - kind.spread - 1.0, "a bigger one at its grown tail, %.1f behind (at least %.1f)" % [nearest[bigger], kind.behind * zoom])


func _run(mgr: ManagerScript, frames: int) -> void:
	for n in frames:
		mgr.step(1.0 / 60.0)
		plumes.step(mgr.sim_time)
		mgr.update_draw(1.0)


func test_a_burning_body_smokes_and_another_status_does_not() -> void:
	_steps(func() -> void: plumes.status(&"chill", Vector2(50.0, 50.0), 1.0 / 60.0), 120)
	check_equal(plumes.given, 0, "chill raises no smoke")
	_steps(func() -> void: plumes.status(&"burn", Vector2(50.0, 50.0), 1.0 / 60.0), 120)
	check(plumes.given > 5, "two seconds of burning raise smoke (%d)" % plumes.given)
	var puff: Vector3 = plumes.puff_at(0, plumes.clock())
	check(puff.y < 50.0, "it rises off the body")


func _steps(each: Callable, frames: int) -> void:
	for n in frames:
		each.call()
		plumes.step(plumes.clock() + 1.0 / 60.0)


func test_low_effects_thin_it_and_no_particles_stop_it() -> void:
	check(EffectsQualityScript.new(EffectsQualityScript.Level.LOW).plume_share < EffectsQualityScript.new(EffectsQualityScript.Level.HIGH).plume_share, "Low thins the plumes")
	check(EffectsQualityScript.new(EffectsQualityScript.Level.LOW).plume_share > 0.0, "but never drops them whole")
	var k: int = plumes.kind_index(&"burst_smoke")
	plumes.share = 1.0
	var full: int = 0
	for n in 600:
		full += plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	plumes.share = 0.4
	var thin: int = 0
	for n in 600:
		thin += plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check(thin < full * 0.6 and thin > full * 0.2, "0.4 of the share gives off about 0.4 of the puffs (%d of %d)" % [thin, full])
	plumes.share = 0.0
	check_equal(plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0), 0, "none with no share")


func test_a_cue_plume_stands_thins_and_ends() -> void:
	plumes.stand(plumes.kind_index(&"burst_smoke"), Vector2(10.0, 10.0), 8.0, 1.0)
	check_equal(plumes.standing(), 1, "")
	var first: int = 0
	_steps(func() -> void: pass, 30)
	first = plumes.given
	_steps(func() -> void: pass, 30)
	var second: int = plumes.given - first
	check(first > 0, "it gives off at once")
	check(second < first, "and thins as its seconds run (%d then %d)" % [first, second])
	_steps(func() -> void: pass, 5)
	check_equal(plumes.standing(), 0, "its seconds over, it ends")
	_steps(func() -> void: pass, 240)
	check_equal(plumes.drawn(), 0, "once every puff is gone nothing is drawn")


func test_a_puff_grows_rises_and_is_never_bigger_than_its_kind() -> void:
	var k: int = plumes.kind_index(&"fire_pit_smoke")
	var kind: PlumeKind = plumes.kind_of(k)
	while plumes.given == 0:
		plumes.give_off(k, Vector2(0.0, 0.0), Vector2.ZERO, 0.1)
	var young: Vector3 = plumes.puff_at(0, plumes.clock() + 0.05)
	var old: Vector3 = plumes.puff_at(0, plumes.clock() + kind.life.x * 0.9)
	check(old.z > young.z, "it grows")
	check(old.y < young.y, "it rises")
	check(old.z <= kind.size.y * 1.2 + 0.001, "never past its kind's size")


func test_the_ring_never_grows() -> void:
	var k: int = plumes.kind_index(&"rocket_trail")
	for n in 400:
		plumes.give_off(k, Vector2.ZERO, Vector2.RIGHT, 0.1)
		plumes.step(plumes.clock() + 0.001)
	check(plumes.given > PlumesScript.CAP, "more were born than the ring holds")
	plumes.step(plumes.clock() + 0.01)
	check_equal(plumes.multimesh.instance_count, PlumesScript.CAP, "")
	check_equal(plumes.drawn(), PlumesScript.CAP, "")


func test_a_lit_fire_pit_names_its_smoke() -> void:
	var named: Array[StringName] = []
	for look: PropStateLook in FIRE_PIT.looks:
		for layer: PropLayer in look.layers:
			for source: MoteSource in layer.motes:
				if source.plume != &"":
					named.append(look.state_id)
					check(plumes.kind_index(source.plume) >= 0, "its plume %s is a kind" % source.plume)
	check_equal(named, [&"lit"] as Array[StringName], "only the lit pit smokes")


func test_the_effects_row_particles_and_split_set_its_share() -> void:
	var low := EffectsQualityScript.new(EffectsQualityScript.Level.LOW)
	var medium := EffectsQualityScript.new(EffectsQualityScript.Level.MEDIUM)
	var high := EffectsQualityScript.new(EffectsQualityScript.Level.HIGH)
	check(is_equal_approx(SpectacleScript.plume_share_of(low, true, 1.0, 1.0), 0.4), "Low gives off 0.4")
	check(is_equal_approx(SpectacleScript.plume_share_of(medium, true, 1.0, 1.0), 0.7), "Medium 0.7")
	check(is_equal_approx(SpectacleScript.plume_share_of(high, true, 1.0, 1.0), 1.0), "High all")
	check(is_equal_approx(SpectacleScript.plume_share_of(high, true, 0.5, 0.5), 0.25), "times the particle amount and the split's share")
	check_equal(SpectacleScript.plume_share_of(high, false, 1.0, 1.0), 0.0, "particles off: none")
	var spectacle := SpectacleScript.new()
	spectacle.particles_enabled = false
	check_equal(spectacle.plume_share(), 0.0, "a spectacle with particles off gives none")
	spectacle.free()


func test_a_cue_plume_part_stands_where_the_cue_played() -> void:
	var spectacle := SpectacleScript.new()
	spectacle.plumes = plumes
	var cue := CueContextScript.new()
	cue.at = Vector2(40.0, 30.0)
	cue.aim = Vector2.RIGHT
	cue.size = 40.0
	spectacle.play_plume_part({"part": &"plume", "kind": &"burst_smoke", "reach": 0.5, "seconds": 1.0, "along": 0.5}, cue)
	check_equal(plumes.standing(), 1, "the part leaves a plume standing")
	spectacle.play_plume_part({"part": &"plume", "kind": &"no_such_kind"}, cue)
	check_equal(plumes.standing(), 1, "an unknown kind stands nothing")
	_steps(func() -> void: pass, 20)
	check(plumes.given > 0, "it gives off")
	var near: int = 0
	var kind: PlumeKind = plumes.kind_of(plumes.kind_index(&"burst_smoke"))
	for r in plumes.given:
		if plumes.born_at(r).distance_to(Vector2(60.0, 30.0)) <= 20.0 + kind.spread + 0.01:
			near += 1
	check_equal(near, plumes.given, "born round its point along the cue's line, out to its size x reach")
	spectacle.plumes = null
	spectacle.free()


func test_out_of_every_view_it_gives_off_nothing() -> void:
	var views := ViewBoxesScript.new()
	views.set_one(Rect2(0.0, 0.0, 320.0, 180.0))
	plumes.seen = views
	var k: int = plumes.kind_index(&"burst_smoke")
	var far: int = 0
	var near: int = 0
	for n in 120:
		far += plumes.give_off(k, Vector2(2000.0, 2000.0), Vector2.ZERO, 1.0 / 60.0)
		near += plumes.give_off(k, Vector2(100.0, 100.0), Vector2.ZERO, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check_equal(far, 0, "a plume out of every view gives off nothing")
	check(near > 0, "one in view does")
	plumes.seen = null


func test_a_plume_and_a_frame_are_capped() -> void:
	var k: int = plumes.kind_index(&"rocket_trail")
	check_equal(plumes.give_off(k, Vector2.ZERO, Vector2.RIGHT, 10.0, 100.0), PlumesScript.PLUME_MOST, "one plume gives off at most PLUME_MOST at once")
	var total: int = PlumesScript.PLUME_MOST
	for n in 100:
		total += plumes.give_off(k, Vector2(float(n), 0.0), Vector2.RIGHT, 10.0, 100.0)
	check_equal(total, PlumesScript.FRAME_MOST, "a frame gives off at most FRAME_MOST however many plumes")
	plumes.step(plumes.clock() + 0.01)
	check(plumes.give_off(k, Vector2.ZERO, Vector2.RIGHT, 10.0, 100.0) > 0, "the next frame gives off again")


func test_a_long_burn_allocates_nothing_and_stays_in_its_ring() -> void:
	var k: int = plumes.kind_index(&"rocket_trail")
	# Warm: the ring full and every path taken once.
	for n in 120:
		plumes.give_off(k, Vector2.ZERO, Vector2.RIGHT, 1.0 / 60.0)
		plumes.status(&"burn", Vector2(10.0, 10.0), 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory: int = OS.get_static_memory_usage()
	var rows: int = plumes.multimesh.instance_count
	for n in 1200:
		if n % 60 == 0:
			plumes.stand(plumes.kind_index(&"burst_smoke"), Vector2(20.0, 20.0), 4.0, 0.8)
		plumes.give_off(k, Vector2(float(n % 50), 0.0), Vector2.RIGHT, 1.0 / 60.0)
		plumes.status(&"burn", Vector2(10.0, 10.0), 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check(plumes.given > PlumesScript.CAP, "more were born than the ring holds (%d)" % plumes.given)
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "no object is made in 20 s of plumes")
	check(OS.get_static_memory_usage() - memory < 64 * 1024, "nor does its memory grow (%d bytes)" % (OS.get_static_memory_usage() - memory))
	check_equal(plumes.multimesh.instance_count, rows, "the ring's rows never change")
	check(plumes.drawn() <= PlumesScript.CAP, "and at most CAP are drawn")


## The plume kinds the cue `id`'s plume parts name, in order.
func _cue_plumes(id: StringName) -> Array[StringName]:
	var named: Array[StringName] = []
	var cue := registry.get_resource(&"cues", id) as CueBase
	if cue == null:
		return named
	for part: Dictionary in cue.parts:
		if StringName(part.get("part", "")) == &"plume":
			named.append(StringName(part.get("kind", "")))
	return named


func test_each_use_names_its_plume() -> void:
	check_equal(_cue_plumes(&"lob_burst"), [&"burst_smoke"] as Array[StringName], "a lob's burst smokes")
	check_equal(_cue_plumes(&"cast_rocket"), [&"back_blast"] as Array[StringName], "a rocket's cast blasts out the back")
	check_equal(_cue_plumes(&"hammer"), [&"pale_dust"] as Array[StringName], "a slam's crater raises pale dust")
	check_equal(_cue_plumes(&"portal_close"), [&"pale_dust"] as Array[StringName], "a portal closing crumbles to pale dust")
	check_equal(_cue_plumes(&"wall_crumble"), [&"pale_dust"] as Array[StringName], "a wall crumbling raises pale dust")
	check_equal(WALL.expire_cue, &"wall_crumble", "a wall's life running out plays its crumble")
	check(plumes.kind_of(plumes.kind_index(&"lob_fuse")).carriers.has(&"lob"), "a lob trails its fuse")
	check_equal(plumes.kinds_of_carrier(&"lob").size(), 1, "and only its fuse")
	var wreck: Array[StringName] = []
	for look: PropStateLook in BARREL.looks:
		for layer: PropLayer in look.layers:
			for source: MoteSource in layer.motes:
				if source.plume != &"":
					wreck.append(look.state_id)
					check_equal(source.plume, &"wreck_smoke", "a burst barrel's wreck smokes")
	check_equal(wreck, [&"broken"] as Array[StringName], "only the burst barrel smokes")
	var burning: Array[StringName] = []
	for state: CoverState in FLOOR.states:
		for source: MoteSource in state.motes:
			if source.plume != &"":
				burning.append(state.state_id)
				check_equal(source.plume, &"ground_smoke", "burning floor smokes")
	check_equal(burning, [&"burning"] as Array[StringName], "only burning floor smokes")


func test_each_new_use_s_cue_raises_its_plume() -> void:
	var spectacle := SpectacleScript.new()
	spectacle.plumes = plumes
	var cue := CueContextScript.new()
	cue.at = Vector2(200.0, 200.0)
	cue.aim = Vector2.RIGHT
	cue.size = 30.0
	for id: StringName in [&"lob_burst", &"cast_rocket", &"hammer", &"portal_close", &"wall_crumble"]:
		var before: int = plumes.standing()
		for part: Dictionary in (registry.get_resource(&"cues", id) as CueBase).parts:
			if StringName(part.get("part", "")) == &"plume":
				spectacle.play_plume_part(part, cue)
		check_equal(plumes.standing(), before + 1, "%s leaves its plume standing" % id)
	var given: int = plumes.given
	_steps(func() -> void: pass, 10)
	check(plumes.given - given > 20, "and they give off (%d)" % (plumes.given - given))
	spectacle.plumes = null
	spectacle.free()


func test_a_back_blast_pushes_its_puffs_out_behind_the_aim() -> void:
	var spectacle := SpectacleScript.new()
	spectacle.plumes = plumes
	var cue := CueContextScript.new()
	cue.at = Vector2(200.0, 200.0)
	cue.aim = Vector2.RIGHT
	for part: Dictionary in (registry.get_resource(&"cues", &"cast_rocket") as CueBase).parts:
		if StringName(part.get("part", "")) == &"plume":
			spectacle.play_plume_part(part, cue)
	_steps(func() -> void: pass, 12)
	check(plumes.given > 5, "it gives off (%d)" % plumes.given)
	var behind: int = 0
	for r in plumes.given:
		if plumes.puff_at(r, plumes.clock() + 0.3).x < cue.at.x - 4.0:
			behind += 1
	check_equal(behind, plumes.given, "every puff is pushed out behind the aim")
	spectacle.plumes = null
	spectacle.free()


func test_a_lob_trails_its_fuse_behind_its_ball() -> void:
	var at := Vector2(300.0, 200.0)
	var back := Vector2(-1.0, 0.0)
	for n in 60:
		at -= back * 3.0
		plumes.trail(&"lob", at, back, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check(plumes.given > 10, "a second's flight lays its fuse's smoke (%d)" % plumes.given)
	var ahead: int = 0
	for r in plumes.given:
		if plumes.born_at(r).x > at.x:
			ahead += 1
	check_equal(ahead, 0, "none is born ahead of the ball")
	var before: int = plumes.given
	for n in 30:
		plumes.trail(&"bolt", at, back, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check_equal(plumes.given, before, "a carrier no kind names trails nothing")


func test_the_lob_looks_trail_the_fuse_from_a_moving_ball() -> void:
	var looks := LobLooksScript.new()
	looks.plumes = plumes
	root.add_child(looks)
	var view := LobView.new()
	view.hold(1)
	view.lobs = 1
	view.id[0] = 1
	view.from[0] = Vector2(100.0, 200.0)
	view.to[0] = Vector2(300.0, 200.0)
	view.seconds[0] = 1.0
	view.core[0] = Color.WHITE
	view.grown[0] = 1.0
	var ramp := func(_caster: int) -> int: return 0
	looks.step(view, ramp, null, 1.0 / 60.0)
	check_equal(plumes.given, 0, "a ball first seen has not moved yet")
	for n in 40:
		view.share[0] = float(n + 1) / 60.0
		looks.step(view, ramp, null, 1.0 / 60.0)
		plumes.step(plumes.clock() + 1.0 / 60.0)
	check(plumes.given > 5, "a ball moving trails its fuse (%d)" % plumes.given)
	looks.free()
