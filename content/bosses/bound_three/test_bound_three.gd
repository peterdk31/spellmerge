extends "res://tests/support/suite.gd"
## The Bound Three (the owner, 2026-12-08 and 2026-12-09: the crypt's first mini boss, "emphasizing
## the whole staff theme"): three old staffs lashed at the hilt, their heads its three faces, each its
## own element and spell, taking turns; at half health the binding snaps and the three fly apart, each
## fighting alone, and the room ends when all three fall. Its data and the free staffs' are sound and
## found by the registry; it is a mini boss of the crypt from a depth on; every staff casts, wastes no
## card and winds up with a cue of its own (never a hit without warning); no spell of it hurts its
## caster; each head has its own element and attack, and each free staff a role of its own; its body
## is layered; its music goes on through the snap; and on the
## real autoloads, in a lair of its own, it snaps into its three as its transition ends, each rising
## protected, its payoff told once as the last falls and the room cleared only then.
##
## This test is the Bound Three's own: deleting its folder deletes it (decision 28).
const StaffKit := preload("res://tests/support/staff_kit.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const CardWorld := preload("res://tests/support/card_rules_world.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const BOUND: EnemyBase = preload("res://content/bosses/bound_three/bound_three.tres")
const FLARE: EnemyBase = preload("res://content/bosses/bound_three/flare_staff/flare_staff.tres")
const RIME: EnemyBase = preload("res://content/bosses/bound_three/rime_staff/rime_staff.tres")
const CAIRN: EnemyBase = preload("res://content/bosses/bound_three/cairn_staff/cairn_staff.tres")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## A copy of it fighting in a biome of its own, so a pinned run of one room stands it.
const COPY_ID: StringName = &"test_bound_three_copy"
const LAIR: StringName = &"test_bound_three_lair"


func _free() -> Array[EnemyBase]:
	return [FLARE, RIME, CAIRN] as Array[EnemyBase]


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	return spells


func _all_staffs() -> Array[StaffCards]:
	var entries: Array[StaffCards] = BOUND.staffs.duplicate()
	for data: EnemyBase in _free():
		entries.append_array(data.staffs)
	return entries


func test_it_is_sound() -> void:
	check_equal(BOUND.problems(), PackedStringArray(), "its data")
	check_equal(BOUND.id, &"bound_three", "its id is its folder's")
	check(BOUND.boss and BOUND.stagger == &"mini_boss", "a mini boss: a boss's bar and a mini boss's stagger")
	check_equal(BOUND.shown_name(), "The Bound Three", "its name")
	check(BOUND.boss_intro == null and BOUND.health_per_player > 0.0, "no intro; more players face more of it")
	var registry: Node = root.get_node("Registry")
	check(registry.call("get_resource", &"bosses", &"bound_three") == BOUND, "the registry finds it under bosses")
	check(BOUND.fights_in(&"crypt", BOUND.min_depth) and BOUND.min_depth <= 2, "the crypt's, from depth %d" % BOUND.min_depth)
	for data: EnemyBase in _free():
		check_equal(data.problems(), PackedStringArray(), "%s's data" % data.id)
		check(registry.call("get_resource", &"bosses", data.id) == data, "%s found in its folder" % data.id)
		check(not data.boss and data.biomes.is_empty(), "%s is no boss and stands in no run by itself" % data.id)
		check(data.shows_bar, "%s shows a bar of its own" % data.id)


func test_its_lore_is_one_short_line() -> void:
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		check(data.lore != "", "%s has its line of lore" % data.id)
		check_equal(StoryValidator.check_lore(data.resource_path, data.lore, data.boss).size(), 0, "%s: within the story's rules" % data.id)


func test_every_staff_casts_and_wastes_no_card() -> void:
	var spells: SpellsScript = _spells()
	var registry: Node = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		for id: StringName in entry.cards:
			check(registry.call("get_resource", &"spells", id) is SpellComponent, "%s: %s is a card" % [name, id])
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card (slot: wasted)" % name)


func test_every_move_is_telegraphed() -> void:
	var registry: Node = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check(entry.staff.wind_up >= 0.7, "%s winds up long enough to read (%s s)" % [name, entry.staff.wind_up])
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s: its wind-up cue '%s'" % [name, entry.staff.wind_cue])
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		for entry: StaffCards in data.staffs:
			check(data.profile.aim_lock >= entry.staff.wind_up, "%s: its aim locks as %s winds up: it goes where it showed" % [data.id, entry.staff.display_name])
			if entry.staff.cast_cue != &"":
				check(registry.call("get_resource", &"cues", entry.staff.cast_cue) is CueBase, "%s: its cast cue '%s'" % [entry.staff.display_name, entry.staff.cast_cue])
		check(registry.call("get_sound", data.death_sound) != null, "%s: its death sound '%s' is made" % [data.id, data.death_sound])
	check(registry.call("get_resource", &"cues", BOUND.phases[0].look.cue) is CueBase, "its strain's cue")
	check(registry.call("get_sound", BOUND.phases[0].burst_sound) != null, "its snap's sound is made")


## The owner, 2026-12-12: "the triple staff boss has an attack that hits itself". Every spell of the
## Bound Three and its free staffs, cast at a foe near and far, never hurts the body casting it. A
## falling cast opens its hole over the body that casts it and spares no one under it (core/spells/
## skyfall.gd, the owner: "just following the general rule"), so a head's Skyfall falls on the
## caster itself: a fall is only ever a payload here, cast where its shot ends.
func test_no_spell_hurts_its_caster() -> void:
	var shelf := own(CardWorld.Shelf.new()) as CardWorld.Shelf
	shelf.base = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var reached: bool = false
		# A wall rises 28 px ahead of its caster and touches a foe only about there.
		var distances: Array[float] = [24.0, 40.0, 90.0, 180.0]
		if entry.cards.has(&"wall"):
			distances.append(32.0)
		for distance: float in distances:
			# Its press is the first step's: a staff that waits first would not cast at all.
			var staff: StaffBase = entry.staff.duplicate() as StaffBase
			staff.first_wait = 0.0
			var world := CardWorld.new(root, shelf, staff)
			world.add_wizard([&"bolt"] as Array[StringName])
			world.add_enemy(&"caster", Vector2(distance, 0.0), CardWorld.HEALTH, entry.cards, Vector2.LEFT)
			world.run(6.0, 4.0)
			var hurts: PackedStringArray = PackedStringArray()
			for line: String in world.trace:
				if line.contains(" hurt caster ") or line.contains("-> caster "):
					hurts.append(line)
				reached = reached or line.contains(" hurt wizard ")
			check_equal(hurts, PackedStringArray(), "%s, a foe %d px away: it never hurts its caster" % [entry.staff.display_name, int(distance)])
			world.free_all()
		check(reached, "%s reaches its foe at one of the distances: the check above saw a real cast" % entry.staff.display_name)


## The owner, 2026-12-12: the heads set each other up, each shows a card combination a player could
## build, some leave a hazard that lasts, and each free staff has a role of its own, not a smaller
## copy of its head. The Rime head marks a foe and drops a frost pool on it (a trigger, a fall, a
## pool: a chill that lasts); the Flare head's fan of embers hangs, then flies (fire on a chill
## thaws); the Cairn head's slam throws stones all round (a trigger and a nova); the Rime head
## opens, the Flare head follows, the Cairn head last. Free: the Flare Staff chases and rushes, the
## Rime Staff keeps away, needling a foe and lobbing a bolt that calls hail down on whom it hits, the
## Cairn Staff is the slow heavy one that leaps in and swats.
func test_each_head_and_free_staff_has_its_role() -> void:
	check_equal(BOUND.staffs.size(), 4, "three heads, three staffs that take turns, and the rope they share")
	var flare: StaffCards = BOUND.staffs[0]
	var rime: StaffCards = BOUND.staffs[1]
	var cairn: StaffCards = BOUND.staffs[2]
	check(flare.cards.has(&"fire") and flare.cards.has(&"linger") and flare.cards.has(&"plus_two"), "the Flare head: a fan of embers that hang, then fly")
	check(rime.cards.has(&"frost") and rime.cards.has(&"pool") and rime.cards.has(&"on_expire"), "the Rime head: a lasting frost pool where its bolt ends")
	check(rime.cards.find(&"skyfall") > rime.cards.find(&"bolt"), "the Rime head's fall is its bolt's payload, falling where the bolt ends, never over the boss")
	check(cairn.cards.has(&"hammer") and cairn.cards.has(&"on_cast") and cairn.cards.has(&"nova"), "the Cairn head: a slam throwing stones all round")
	check(rime.staff.first_wait < flare.staff.first_wait and flare.staff.first_wait < cairn.staff.first_wait, "the Rime head sets up first, the Flare head follows, the Cairn head last")
	check(FLARE.staffs[0].cards.has(&"dash") and FLARE.staffs[0].cards.has(&"fire"), "the Flare Staff alone: a chaser's burning rush")
	check(RIME.staffs.size() == 4 and RIME.staffs[0].cards.has(&"on_hit") and RIME.staffs[1].cards.has(&"frost"), "the Rime Staff alone: a lobber's hail on whom it hits, and frost needles, from afar")
	check(RIME.staffs[2].cards.has(&"rune") and RIME.staffs[2].cards.has(&"homing"), "and a homing rune creeping at its foe")
	check(RIME.staffs[3].cards.has(&"wall"), "and a wall of ice between them")
	# The owner, 2026-12-12: both ways. An enemy holds at most four staffs, so the rune's and the
	# wall's staffs each cast the direct one, and one carried to range as a bolt's payload where it
	# ends, in turn (gameplay/ai/README.md, "Placing"). A staff's cooldown comes after its cycle, so
	# with two casts in it, twice the cooldown keeps them as often as before (6 s and 7 s for one).
	for at: int in [2, 3]:
		var cards: Array[StringName] = RIME.staffs[at].cards
		var second: int = cards.find(&"on_expire")
		# (The wall's carried one flies first: the direct one stood in its way.)
		check((second > 0) == (at == 2) and cards.find(&"bolt") > second and cards.rfind(&"frost") > cards.find(&"bolt"), "%s: a bolt that carries its frost payload to where it ends" % RIME.staffs[at].staff.display_name)
	check(RIME.staffs[2].cards.rfind(&"rune") > RIME.staffs[2].cards.find(&"skyfall") and RIME.staffs[2].cards.find(&"skyfall") > RIME.staffs[2].cards.find(&"bolt"), "the carried rune falls where the bolt ends (its hole a telegraph)")
	check(not RIME.staffs[3].cards.has(&"skyfall"), "the carried wall rises across the bolt's way (a falling one would lie flat across the screen)")
	check(is_equal_approx(RIME.staffs[2].staff.cooldown, 12.0) and is_equal_approx(RIME.staffs[3].staff.cooldown, 14.0), "a rune every 6 s and a wall every 7 s, as before")
	check(RIME.staffs[0].cards.find(&"skyfall") > RIME.staffs[0].cards.find(&"bolt"), "its hail is its bolt's payload, falling where the bolt hits, never over its own head")
	check(CAIRN.staffs.size() == 2 and CAIRN.staffs[0].cards.has(&"leap") and CAIRN.staffs[1].cards.has(&"hammer"), "the Cairn Staff alone: a bruiser's leap and swat")
	check(FLARE.move_speed > RIME.move_speed and RIME.move_speed > CAIRN.move_speed, "the chaser fastest, the bruiser slowest")
	check(RIME.profile.caution > FLARE.profile.caution and RIME.profile.aggression < FLARE.profile.aggression, "the lobber keeps away, the chaser presses in")
	check(CAIRN.max_health > RIME.max_health and RIME.max_health > FLARE.max_health, "the bruiser toughest, the chaser frailest")
	for data: EnemyBase in _free():
		check(data.move_speed > BOUND.move_speed, "%s is faster free" % data.id)
		check(data.max_health < BOUND.max_health * 0.25, "%s is weaker free (%s health)" % [data.id, data.max_health])
		for entry: StaffCards in data.staffs:
			check(not entry.cards.has(&"skyfall") or entry.cards.find(&"skyfall") > entry.cards.find(&"bolt"), "%s: a fall only as a payload, never over its own head" % data.id)
	for at in BOUND.staffs.size():
		for data: EnemyBase in _free():
			check(data.staffs[0].cards != BOUND.staffs[at].cards, "%s is no copy of a head" % data.id)


## The owner, 2026-12-29: "One slow pattern". The rope unwinds: three thin, slow rings from the knot, one of each head's
## element, never before each head has shown its own spell; cut loose, each staff keeps its own strand.
func test_the_rope_unwinds_in_its_three_elements() -> void:
	var rope: StaffCards = BOUND.staffs[3]
	for element: StringName in [&"fire", &"frost", &"heavy"]:
		check_equal(rope.cards.count(element), 1, "a strand of %s" % element)
	check_equal(rope.cards.count(&"slow"), 3, "each of them slow")
	for head: int in 3:
		check(rope.staff.first_wait >= BOUND.staffs[head].staff.first_wait + 1.0, "it comes after %s" % BOUND.staffs[head].staff.display_name)
	check_equal(rope.cards[0], &"frost", "the first one burns nobody: one player may see no other")
	for data: EnemyBase in _free():
		var own_ones: Array[StaffCards] = data.staffs.filter(func(entry: StaffCards) -> bool: return entry.cards.has(&"nova") and entry.cards.has(&"slow"))
		check_equal(own_ones.size(), 1, "%s keeps a strand" % data.id)
	# The chaser's and the bruiser's open where their rush and their leap end: a ring from the hand is a far one's spell, and
	# they would keep off as far as it flies.
	var fx := AIFixture.new(root, 1)
	for data: EnemyBase in [FLARE, CAIRN]:
		var body: Actor = fx.enemy(data.scene, data, Vector2(900.0, 0.0))
		fx.run_all(40)
		var brain: AIBrain = (body.controller as AIController).brain
		check(brain.target != null, "%s has seen its foe" % data.id)
		check(brain.band_max < 60.0, "%s still closes in (stays within %.0f px)" % [data.id, brain.band_max])
	fx.free_all()


## Each strand, and the rope, leaves a wizard who only walks a way through, from wherever they start.
func test_the_strands_leave_a_way_through() -> void:
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		for entry: StaffCards in data.staffs:
			if not entry.cards.has(&"slow"):
				continue
			# The ring alone: what a rush or a leap throws where it ends.
			var cards: Array[StringName] = entry.cards.slice(maxi(entry.cards.rfind(&"dash"), entry.cards.rfind(&"leap")) + 1)
			# (With nobody in it: a cast that winds up leaves from the body of its actor, if there is one.)
			var fx := AIFixture.new(root, 0)
			var way := WayThrough.new(fx.spells, fx.projectiles)
			way.play([StaffKit.foes_staff(fx.spells, cards, entry.staff, data.stats.spell_scale)] as Array[CompiledStaff], PackedFloat32Array([entry.staff.wind_up]), 14.0, 0.0)
			check(way.struck and way.most >= 24, "%s: its ring was thrown (%d shots at once)" % [entry.staff.display_name, way.most])
			check(way.lost().is_empty(), "%s: no way out from %s" % [entry.staff.display_name, way.lost()])
			fx.free_all()


## Who stands against a body as its ring opens pays for it (the owner, 2026-12-29: "Attacks should hurt, and if a player is
## not positioner correctly they shall pay"); who walks off as its warning starts has two shots of it to fear at most:
## straight away from it, or out of the way of one that comes after them (a rush, a leap).
func test_who_walks_off_at_the_warning_is_out_of_the_dense_part() -> void:
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		for entry: StaffCards in data.staffs:
			for ring: int in entry.cards.size():
				if entry.cards[ring] != &"nova" or not entry.cards.has(&"slow"):
					continue
				var moved: int = maxi(entry.cards.rfind(&"dash", ring), entry.cards.rfind(&"leap", ring))
				var last: int = entry.cards.rfind(&"bolt", ring)
				# The one cast with that ring in it, its rush or leap and all.
				if moved > last:
					last = maxi(entry.cards.rfind(&"bolt", moved), entry.cards.rfind(&"leap", moved - 1))
				var cards: Array[StringName] = entry.cards.slice(last + 1, entry.cards.find(&"bolt", ring) + 1)
				var what: String = "%s, %s" % [data.id, cards[cards.find(&"nova") - 2]]
				for around: int in 8:
					var shots: int = _shots_walking(data, entry.staff, cards, TAU * around / 8.0, 90.0, moved >= 0 and cards.has(entry.cards[moved]))
					check(_most_in_air >= 20, "%s: its ring opened (%d shots)" % [what, _most_in_air])
					check(shots <= 2, "%s: %d shots strike who walks off from %d eighths round it" % [what, shots, around])
				if moved <= last:
					# (At its heads, where it leaves.)
					check(_shots_walking(data, entry.staff, cards, -PI / 2.0, 0.0, false) > 2, "%s: and who stays pays" % what)


## The most shots in the air at once in the last `_shots_walking`.
var _most_in_air: int = 0


## The shots of the ring in one cast of `cards` by `data`'s body, playing by itself, that strike a wizard who stands against it, at `angle`
## round it, until its warning starts, and walks from then on at `speed`: straight away, or `aside`, across its aim.
func _shots_walking(data: EnemyBase, staff: StaffBase, cards: Array[StringName], angle: float, speed: float, aside: bool) -> int:
	var fx := AIFixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-320.0, -200.0, 640.0, 400.0))
	var alone := data.duplicate() as EnemyBase
	alone.staffs = [StaffCards.make(staff, cards)] as Array[StaffCards]
	alone.phases = [] as Array[EnemyPhase]
	var body: Actor = fx.enemy(data.scene, alone, Vector2.ZERO, _with_its_mind)
	var wizard: Actor = fx.players[0]
	wizard.health.max_health = 10000.0
	wizard.health.health = 10000.0
	var way: Array[Vector2] = [Vector2.ZERO]
	var casts: Array[int] = [0]
	var shots: Array[int] = [0]
	# What one of its shots takes: all that strike in one tick are told as one hit.
	var ring_cards: Array[StringName] = cards.slice(maxi(cards.rfind(&"dash"), cards.rfind(&"leap")) + 1)
	var worth: float = StaffKit.foes_staff(fx.spells, ring_cards, staff, data.stats.spell_scale).casts[0].group.spells[0].damage * data.stats.power
	fx.bus.cast_winding.connect(func(caster: int, _s: int, _c: StringName, _o: Vector2, aim: Vector2, _t: float, _i: Color, _l: int, _g: int, _q: StringName, _k: Array[StringName], _w: PackedFloat32Array) -> void:
		if caster != body.id:
			return
		casts[0] += 1
		if casts[0] == 1:
			var off: Vector2 = body.place().direction_to(wizard.place())
			way[0] = aim.orthogonal() if aside else off)
	fx.bus.hit_landed.connect(func(caster: int, target: Node, amount: float, _p: Vector2, _k: StringName, _s: int, card: StringName) -> void:
		if caster == body.id and target == wizard and card == &"bolt":
			shots[0] += roundi(amount / worth))
	_most_in_air = 0
	var dt: float = 1.0 / 60.0
	for tick in 60 * 12:
		if casts[0] == 0:
			wizard.set_local_place(body.place() + Vector2.from_angle(angle) * 26.0)
		elif casts[0] > 1:
			break
		else:
			wizard.set_local_place((wizard.place() + way[0] * speed * dt).clamp(Vector2(-310.0, -190.0), Vector2(310.0, 190.0)))
		body.step(dt)
		body.set_local_place(body.position + body.velocity * dt)
		fx.combat.step(dt)
		fx.projectiles.step(dt)
		fx.spells.step(dt)
		fx.board.step(dt)
		_most_in_air = maxi(_most_in_air, fx.projectiles.get_count())
	fx.free_all()
	check(casts[0] >= 1, "%s: cast" % data.id)
	return shots[0]


## It plays by its own profile (a fixture's bodies aim exactly, and never stop following).
func _with_its_mind(body: Actor) -> void:
	AIFixture.ai(body).profile = body.data.profile


## One player alone breaks the knot after 7 seconds: the first strand is in the air before that.
func test_one_player_alone_sees_the_first_strand() -> void:
	var fx := AIFixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-320.0, -200.0, 640.0, 400.0))
	fx.enemy(BOUND.scene, BOUND, Vector2.ZERO, _with_its_mind)
	fx.players[0].set_place(Vector2(200.0, 0.0))
	fx.players[0].health.invincible = true
	var most: int = 0
	var ticks: int = 0
	while most < 20 and float(ticks) * AIFixture.STEP < 7.0:
		fx.run_all(1)
		ticks += 1
		most = maxi(most, fx.projectiles.get_count())
	check(most >= 20, "a ring of it within 7 s (%.1f s, %d shots at once)" % [float(ticks) * AIFixture.STEP, most])
	fx.free_all()


## The owner, 2026-12-12: the free Rime Staff casts a homing rune and an ice wall again, now that
## every AI walks round and out of lasting hazards (gameplay/ai/README.md, "Hazards"). Played by its
## own data and brain against a wizard standing still in its range, it casts its rune and its wall
## and takes no damage from either: it walks clear.
func test_the_rime_staff_walks_clear_of_its_own_rune_and_wall() -> void:
	var fx := AIFixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))
	var rime: Actor = fx.enemy(RIME.scene, RIME, Vector2.ZERO)
	var start: float = rime.health.health
	var hazards: int = 0
	var lowest: float = start
	var casts: Array[int] = [0, 0, 0, 0]
	var found: PackedInt32Array = PackedInt32Array()
	var inside: int = 0
	var longest: int = 0
	rime.caster.cast_done.connect(func(staff: int, _o: Vector2, _d: Vector2) -> void: casts[staff] += 1)
	for i in 60 * 14:
		# The wizard keeps close, as one who rushes in would: the AI casts its rune and wall at its
		# hand then (`AIBrain.places_on`), and its carried ones' bolts hit the wizard.
		fx.players[0].set_local_place(rime.place() + Vector2(28.0, 0.0))
		fx.run(rime, 1)
		hazards = maxi(hazards, fx.projectiles.hazard_count())
		lowest = minf(lowest, rime.health.health)
		# Standing in a hazard's keep-out (the brain's own test) only until it has walked out.
		var count: int = fx.projectiles.hazards_hurting(rime, found)
		if AISight.in_hazard(fx.projectiles, found, count, rime.place() + rime.body_offset, rime.wall_radius()) >= 0:
			inside += 1
			longest = maxi(longest, inside)
		else:
			inside = 0
	check(casts[2] > 0 and casts[3] > 0, "it cast its rune and its wall (%d, %d times)" % [casts[2], casts[3]])
	check(hazards > 0, "they lasted on the floor as hazards (%d at most at once)" % hazards)
	check(longest < 60, "it never stands in one for a second (longest %d steps): it walks out" % longest)
	check_equal(lowest, start, "and it took no damage from its own hazards")
	fx.free_all()


func test_the_binding_snaps_at_half_health() -> void:
	check_equal(BOUND.phases.size(), 1, "one phase: the snap")
	var snap: EnemyPhase = BOUND.phases[0]
	check(is_equal_approx(snap.health_below, 0.5), "at half health")
	check(snap.bursts and snap.transition >= 1.0, "it snaps after a protected strain of %s s" % snap.transition)
	check(snap.look != null and snap.look.cue != &"" and snap.look.motes != null, "it strains with a cue and splinters")
	check(snap.burst_sound != &"" and snap.burst_sound != BOUND.death_sound, "its snap sounds its own; its death sound waits for the last staff")
	var enemies: Array[StringName] = []
	for entry: EnemyAdds in snap.adds:
		check(entry.stays and entry.burst_for(1) == 1 and entry.burst_for(4) == 1, "one of each, staying, for any number of players")
		enemies.append(entry.enemy)
	check_equal(enemies, [&"flare_staff", &"rime_staff", &"cairn_staff"] as Array[StringName], "the three staffs fly apart")
	var total: float = 0.0
	for data: EnemyBase in _free():
		total += data.max_health
	check(total <= BOUND.max_health * 0.5 + 1.0, "together no more than its other half")


## Its movement is drawing alone: no cue of its body stops the game (`CueBase`: only a boss's death does).
func test_its_snap_does_not_stop_the_game() -> void:
	var registry: Node = root.get_node("Registry")
	for id: StringName in [BOUND.phases[0].look.cue, BOUND.phases[0].adds[0].called_cue, &"bound_lands_flare", &"bound_lands_rime", &"bound_lands_cairn"]:
		var cue := registry.call("get_resource", &"cues", id) as CueBase
		check(cue != null and cue.stop_game == 0.0 and cue.hold == 0.0, "%s holds nothing" % id)


## It lies toppled, its heads asleep, until a player is near (`EnemyBase.entrance`); then it stands with all awake.
func test_it_lies_asleep_until_it_enters() -> void:
	var scene: Node = own(BOUND.scene.instantiate())
	var sprite := scene.get_node("Sprite") as Sprite2D
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	var pose := BodyPose.new()
	pose.passage = BOUND.entrance
	for part: BodyPart in parts:
		part.take_rest()
	for ends: Array in [[0.0, true], [1.0, false]]:
		pose.into = BOUND.entrance.seconds * float(ends[0])
		for tick in 60:
			pose.time += 1.0 / 60.0
			for part: BodyPart in parts:
				part.show_pose(pose)
		var foot := sprite.get_node("Foot") as BodyPart
		check((absf(foot.rotation) > 1.0) == ends[1], "it lies: %s (%.2f)" % [ends[1], foot.rotation])
		for part: BodyPart in parts:
			if part is HeadPart:
				check_equal(part.face_sleeps(), ends[1], "%s sleeps" % part.name)


func test_its_music_goes_on_through_the_snap() -> void:
	var registry: Node = root.get_node("Registry")
	check(BOUND.music != null and BOUND.music.problems("bound_three").is_empty(), "a track of its own")
	for layer: StringName in BOUND.music.layers:
		check(registry.call("get_sound", layer) != null, "its layer '%s' is made" % layer)
	check_equal(BOUND.phases[0].intensity, 2, "its snap raises the music")
	for data: EnemyBase in _free():
		check(data.music == BOUND.music and data.music_from == 2, "%s wears the same track from where the snap left it" % data.id)


func test_its_layered_body_reads_as_three_staffs() -> void:
	var body: Node = BOUND.scene.instantiate()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node("Sprite"), parts)
	var names: Array[StringName] = []
	for part: BodyPart in parts:
		names.append(part.name)
		check(part.texture != null and part.texture.resource_path.contains("@2x"), "%s is drawn at 2x detail" % part.name)
		check(part.fling > 0.0 or part.taken_up, "%s flies apart on its death" % part.name)
	check_equal(names, [&"Foot", &"StaffLeft", &"FlareHead", &"FlareEyes", &"StaffRight", &"RimeHead", &"RimeEyes", &"StaffMiddle", &"CairnHead", &"Binding", &"BindingMiddle", &"BindingLow"] as Array[StringName], "its parts")
	check_equal(parts.filter(func(part: BodyPart) -> bool: return part.carries_face).size(), 1, "one head carries the live face")
	body.free()
	# Each free staff its own art: its head and a shaft, the very staff it was in the binding.
	for data: EnemyBase in _free():
		var free: Node = data.scene.instantiate()
		var staff := free.get_node("Sprite/Staff") as BodyPart
		check(staff != null and staff.texture.resource_path.begins_with("res://content/bosses/bound_three/%s/" % data.id), "%s: its own staff art" % data.id)
		free.free()


## The owner, 2026-12-24: the three staffs and their tie "stay exactly as drawn". Its staffs and its cord are
## cut out of their pictures to move: at rest every cut lies where the whole picture did, and none is left out.
func test_at_rest_its_cut_pictures_lie_whole() -> void:
	var body: Node = BOUND.scene.instantiate()
	var foot: Node = body.get_node("Sprite/Foot")
	for limb: String in ["StaffLeft", "StaffRight", "StaffMiddle"]:
		var shaft := foot.get_node(limb) as BodyPart
		var head := shaft.get_children().filter(func(child: Node) -> bool: return child is HeadPart)[0] as BodyPart
		_check_whole(limb, [shaft, head] as Array[BodyPart], [Vector2.ZERO, head.position] as Array[Vector2], Vector2(0.0, -46.0))
	var cord: Array[BodyPart] = []
	var none: Array[Vector2] = []
	for winding: String in ["Binding", "BindingMiddle", "BindingLow"]:
		cord.append(foot.get_node(winding) as BodyPart)
		none.append(Vector2.ZERO)
	_check_whole("the cord", cord, none, Vector2.ZERO)
	body.free()


## Drawn whole, the picture's middle was at `middle`: each cut of it, hung at its `at`, has it there too, and
## together they show every row.
func _check_whole(what: String, cuts: Array[BodyPart], at: Array[Vector2], middle: Vector2) -> void:
	var size: Vector2 = cuts[0].texture.get_size()
	var rows: Dictionary[int, bool] = {}
	for i in cuts.size():
		var cut: Rect2 = cuts[i].region_rect
		check(cuts[i].texture == cuts[0].texture and cut.size.x == size.x and at[i].x == 0.0, "%s: cut across one picture" % what)
		check_equal(at[i].y + cuts[i].offset.y - cut.size.y * 0.5 - cut.position.y, middle.y - size.y * 0.5, "%s: %s lies where it was drawn" % [what, cuts[i].name])
		for row in range(int(cut.position.y), int(cut.end.y)):
			rows[row] = true
	check_equal(rows.size(), int(size.y), "%s: every row of it is shown" % what)


## The wind-up's ring and glow are drawn at the head that casts (`ActorLook.cast_rise`), wherever it leans.
func test_its_wind_up_is_drawn_at_the_head_that_casts() -> void:
	var fx := AIFixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))
	var bound: Actor = fx.enemy(BOUND.scene, BOUND, Vector2.ZERO)
	fx.players[0].set_local_place(Vector2(110.0, 10.0))
	var seen: Dictionary[StringName, bool] = {}
	var farthest: float = 0.0
	for i in 60 * 14:
		fx.run(bound, 1)
		var casting: Array[Node] = bound.find_children("*Head", "Sprite2D", true, false).filter(func(node: Node) -> bool: return (node as HeadPart).casting() > 0.0)
		var rise: Vector2 = bound.seen.cast_rise()
		if casting.is_empty():
			check_equal(rise, Vector2.ZERO, "none casts: at its hand")
			continue
		casting.sort_custom(func(a: Node, b: Node) -> bool: return (a as HeadPart).casting() > (b as HeadPart).casting())
		var head := casting[0] as HeadPart
		seen[head.name] = true
		var off: float = (bound.global_position + bound.hand_offset + rise).distance_to(head.to_global(head.middle()))
		farthest = maxf(farthest, off)
	check(farthest < 0.1, "on the head's middle (%s px off)" % farthest)
	check(seen.size() >= 2, "more than one head cast: %s" % [seen.keys()])
	fx.free_all()


## On the real autoloads: it alone in a lair of its own; under half health it strains, protected,
## then snaps into its three free staffs, which rise round it (spawning: nothing hits them yet); its
## payoff is told once, as the last falls, and the room is cleared only then.
func test_it_snaps_into_three_and_the_room_ends_when_all_fall() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var events: EventBus = EventBus.of(root)
	var combat: Node = root.get_node("Combat")
	var registry: Node = root.get_node("Registry")
	var copy: EnemyBase = BOUND.duplicate() as EnemyBase
	copy.id = COPY_ID
	copy.biomes = [LAIR] as Array[StringName]
	copy.min_depth = 0
	registry.call("add", &"bosses", copy)
	var was_run: StringName = flow.run_id_to_play
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_MINI_BOSS)
	var cleared: Array[int] = [0]
	var on_cleared: Callable = func(_room: StringName, _number: int) -> void: cleared[0] += 1
	events.connect("room_cleared", on_cleared)
	var paid: Array = []
	var on_paid: Callable = func(_actor: int, data: EnemyBase, _killer: int, _position: Vector2) -> void: paid.append(data)
	events.burst_paid.connect(on_paid)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)
	var bound: Actor = null
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data == copy:
			bound = enemy as Actor
	check(bound != null, "it stands")
	if bound != null:
		combat.call("hit", -1, bound, bound.health.max_health * 0.55)
		bound.phases.step(0.01)
		check_equal(bound.phases.current, 0, "under half health the binding strains")
		check(bound.health.is_protected(), "protected while it strains")
		check_equal(flow.enemies_left(), 1, "nothing yet")
		var burst_at: Vector2 = Actor.place_of(bound)
		for i in 100:
			if not is_instance_valid(bound) or bound.is_dying():
				break
			bound.phases.step(0.05)
		check(not is_instance_valid(bound) or bound.is_dying(), "it snaps as its transition ends")
		var free: Array[Actor] = []
		var ids: Array[StringName] = []
		for enemy: Node in flow._enemies:
			var body := enemy as Actor
			if body.data != copy:
				free.append(body)
				ids.append(body.data.id)
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		check_equal(ids, [&"cairn_staff", &"flare_staff", &"rime_staff"] as Array[StringName], "its three staffs, one of each")
		check(free.all(func(body: Actor) -> bool: return body.is_spawning()), "each rising: nothing hits it while it comes")
		check(free.all(func(body: Actor) -> bool: return body.called_from.is_equal_approx(burst_at)), "each leaps out of where it stood")
		Spawning.land(flow)
		flow.step(0.01)
		check_equal(flow.enemies_left(), 3, "they fight on as the room's own")
		for body in free:
			for other in free:
				if other != body:
					combat.call("hit", other.id, body, 1.0)
			check((body.controller as AIController).brain.grudge == null, "%s goes for none of the other two" % body.data.id)
		for at in free.size():
			check_equal(cleared[0], 0, "not cleared with %d down" % at)
			check(paid.is_empty(), "no payoff with %d down" % at)
			combat.call("hit", -1, free[at], 10000.0)
			flow.step(0.01)
		check_equal(cleared[0], 1, "cleared once the third falls")
		check_equal(paid, [copy], "its payoff (coins, stop, death sound) told once, as the last falls")
	events.disconnect("room_cleared", on_cleared)
	events.burst_paid.disconnect(on_paid)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	registry.call("remove", &"bosses", COPY_ID)
	input.leave(0)
	await commands_applied()
