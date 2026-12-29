extends "res://tests/support/suite.gd"
## The Last Mourner (docs/milestones/graveyard.md): the graveyard's boss, a broken staff's pieces
## floating in a shroud of light (the owner's pick D, 2026-12-22). Its data is sound, the registry finds
## it, it guards the graveyard, it is as tall as planned, its shroud's shader hears everything its body
## tells it, and its fight is the plan's: the Vigil, ghost form and the Waking (GY10).
##
## This test is the Last Mourner's own: deleting its folder deletes it (decision 28).
const MOURNER: EnemyBase = preload("res://content/bosses/last_mourner/last_mourner.tres")
## Its attacks' warnings: how long each winds up, in seconds.
const WARNINGS: Dictionary[StringName, float] = {
	&"mourner_knell": 0.4, &"mourner_wheel": 0.8, &"mourner_lament": 0.6, &"mourner_breath": 0.8, &"mourner_threads": 0.8,
	&"mourner_lights": 1.2, &"mourner_sheet": 0.9, &"mourner_toll": 0.8, &"mourner_wreath": 0.8, &"mourner_seeds": 0.9,
	&"mourner_procession": 0.5, &"mourner_petals": 0.7, &"mourner_look": 0.8,
}
const SHROUD: Shader = preload("res://content/bosses/last_mourner/shroud.gdshader")
## The elements its raised staffs lend, in the order the owner settled (2026-12-22).
const LENT: Array[StringName] = [&"fire", &"frost", &"lightning"]
## The share of its enemy's damage a raised staff's own bolt does: charged by the others' elements it took 33 of 100
## health whole, and takes 18 so (docs/milestones/graveyard.md, "Why the call").
const RAISED: float = 0.55
const SpellsScript := preload("res://core/spells/spells.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
## How tall it is drawn, from its foot to its hood, and how far that may be out (px).
const TALL: float = 88.0
const TALL_WITHIN: float = 6.0


func test_it_is_sound() -> void:
	check_equal(MOURNER.problems(), PackedStringArray(), "its data")
	check_equal(MOURNER.id, &"last_mourner", "its id is its folder's")
	check(MOURNER.boss and MOURNER.stagger == &"boss", "a boss, with a boss's stagger")
	check(root.get_node("Registry").call("get_resource", &"bosses", &"last_mourner") == MOURNER, "the registry finds it")
	check_equal(MOURNER.biomes, [&"graveyard"] as Array[StringName], "the graveyard's")


func test_its_body_is_the_staffs_pieces_in_a_shroud() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node("Sprite"), parts)
	check_equal(parts.size(), 5, "the shroud, the ring, two shafts and the foot")
	var shroud := parts[0] as SpiritBody
	check(shroud != null and shroud.lamp != null, "the shroud is a body of light and lights the ground")
	for part in parts.slice(1):
		check(part.show_behind_parent, "%s is seen through it" % part.name)


func test_it_is_as_tall_as_planned() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	var shroud := body.get_node("Sprite/Shroud") as SpiritBody
	var image: Image = shroud.texture.get_image()
	var used: Rect2i = image.get_used_rect()
	check(absf(used.size.y / 2.0 - TALL) <= TALL_WITHIN, "%.0f px tall" % (used.size.y / 2.0))


## The owner, 2026-12-22: "Go back to casting from the center of the boss".
func test_its_spells_leave_from_its_heart_under_its_shroud() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	check_equal(body.muzzle_position() - body.place(), body.body_offset, "from its middle")
	check_equal(body.reach(), 0.0, "whichever way it aims")
	var shroud := body.get_node("Sprite/Shroud") as SpiritBody
	check(shroud.over_beams and (shroud.get_node("Ring") as BodyPart).over_beams, "its shroud and its ring over its beams")
	check(not (shroud.get_node("ShaftUpper") as BodyPart).over_beams and not (shroud.get_node("ShaftLower") as BodyPart).over_beams, "its staff under them")


func test_its_shader_hears_all_its_body_tells() -> void:
	var heard: Array = SHROUD.get_shader_uniform_list().map(func(row: Dictionary) -> StringName: return row["name"])
	for told: StringName in [&"clock", &"hurry", &"trail", &"gaze", &"casting", &"state", &"parting", &"echo", &"layer", &"lets_through", &"forming"]:
		check(heard.has(told), "'%s'" % told)


## The owner, 2026-12-22: "The last mourner staff should rise from the ground when a player comes near
## (center of the arena) and then its ghostly coat should materialize before the fight starts."
func test_its_staff_rises_and_then_its_shroud_forms() -> void:
	var entrance: BossEntrance = MOURNER.entrance
	check(entrance != null and MOURNER.boss_intro != null, "an entrance, then its intro")
	if entrance == null:
		return
	var registry: Node = root.get_node("Registry")
	var known: Callable = func(cue: StringName) -> bool: return registry.call("get_resource", &"cues", cue) != null
	check_equal(entrance.problems("it", known) + MOURNER.boss_intro.problems("it", known), PackedStringArray(), "both sound, their cues the game's")
	var body := own(MOURNER.scene.instantiate()) as Actor
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node("Sprite"), parts)
	var shroud := parts[0] as SpiritBody
	for part in parts:
		check(entrance.stage(part.comes) != null, "%s comes in a stage" % part.name)
		check((part.buried > 0.0) == (part != shroud), "%s: the staff out of the ground" % part.name)
	var up: float = entrance.stage(parts[1].comes).to
	check(entrance.stage(shroud.comes).from >= up, "its shroud after the staff")
	check(entrance.stage(shroud.comes).to <= entrance.stage(shroud.eyes_open).to and entrance.stage(shroud.eyes_open).to <= entrance.stage(shroud.tear_falls).to, "its eyes, then its tear")
	var ring := shroud.get_node("Ring") as BodyPart
	# The owner, 2026-12-22: "Yes, buried at last": the entrance backwards.
	var burial: BossBurial = MOURNER.burial
	check(burial != null and burial.problems("it", known).is_empty(), "a burial, sound, its cues the game's")
	if burial != null:
		check(burial.stage(shroud.eyes_open).to <= burial.stage(shroud.comes).to, "its eyes close before its shroud is gone")
		check(burial.stage(shroud.comes).to <= burial.stage(ring.comes).from, "the staff is bare as it sinks")
		check(burial.stage(ring.lights).to <= burial.stage(ring.comes).from and burial.stage(burial.breaks_in).from < burial.stage(ring.comes).from, "dark, into ground that is open")
	check(ring.buried < TALL + 10.0 and ring.buried > TALL - 10.0, "only the tip of its ring shows while it sleeps")


# --- Its fight (GY10) --------------------------------------------------------------------

## Its last phase in its data.
const RITES: int = 3


func _staffs(phase: int = -1) -> Array[StaffCards]:
	return MOURNER.staffs if phase < 0 else MOURNER.phases[phase].staffs


func _with(entry: StaffCards, lent: Array[StringName]) -> Array[StringName]:
	var cards: Array[StringName] = entry.cards.duplicate()
	while not lent.is_empty() and cards.has(&""):
		for element: StringName in lent:
			cards[cards.find(&"")] = element
	return cards


func test_every_staff_casts_wastes_no_card_and_has_room_for_the_elements() -> void:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	for phase in [-1, 1]:
		for entry: StaffCards in _staffs(phase):
			var name: String = entry.staff.display_name
			check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
			# What Last breath sends out comes home into the Mourner: charged by its own storm it would strike
			# whoever stands near with every bolt, so it has room for no element.
			check_equal(entry.cards.count(&""), 0 if phase < 0 or entry.cards.has(&"return") else LENT.size() * (entry.cards.count(&"bolt") + entry.cards.count(&"beam")), "%s: a free slot for each element lent, for each of its carriers" % name)
			for lent: Array[StringName] in [[] as Array[StringName], LENT] if phase == 1 else [[] as Array[StringName]]:
				var view: Dictionary = spells.staff_view(_with(entry, lent), entry.staff)
				check_equal(view.get("wasted"), {}, "%s with %s wastes no card" % [name, lent])
				check_equal((view.get("casts", []) as Array).size(), 1, "%s: one cast" % name)
				check(float(view["casts"][0]["mana"]) <= entry.staff.max_mana, "%s: it can pay for it" % name)


## Regression: a staff's own `wind_cue` plays in place of the plain `wind`, and Knell's had a sound alone,
## so its warning drew nothing. Each attack names its own, once, as long as its sound is cut to.
func test_every_attack_is_warned_of_by_its_own_cue() -> void:
	var registry: Node = root.get_node("Registry")
	var plain := registry.call("get_resource", &"cues", &"wind") as CueBase
	check(not plain.parts.is_empty(), "the plain warning shows something")
	for phase in [-1, 1]:
		for plan: AttackPlan in _plans(phase):
			var heard: Dictionary[StringName, bool] = {}
			for at: int in plan.staffs:
				var staff: StaffBase = _staffs(phase)[at].staff
				if staff.wind_cue == &"":
					# The Wreath's second staff: the two start as one, and one sound is enough.
					check_equal(staff.display_name, "Wreath", "only the Wreath has a staff with no sound")
					continue
				check(not heard.has(staff.wind_cue), "%s is not heard twice" % staff.wind_cue)
				heard[staff.wind_cue] = true
				check_equal(staff.wind_up, WARNINGS.get(staff.wind_cue, -1.0), "%s: its warning is as long as its sound is made for" % staff.display_name)
				check_equal((registry.call("get_resource", &"cues", staff.wind_cue) as CueBase).parts, plain.parts, "%s shows what the plain warning does" % staff.display_name)
			check(not heard.is_empty(), "an attack is heard coming")


func _plans(phase: int) -> Array[AttackPlan]:
	return (MOURNER.profile if phase < 0 else MOURNER.phases[phase].profile).attack_plans


## The owner, 2026-12-22: "They should just be one attack it uses. Maybe for 5 ish seconds?"
func test_its_lights_are_one_attack_of_five_seconds() -> void:
	for phase in [-1, 1]:
		var staffs: Array[StaffCards] = _staffs(phase)
		var lit: Array[AttackPlan] = _plans(phase).filter(func(plan: AttackPlan) -> bool: return Array(plan.staffs).any(func(at: int) -> bool: return staffs[at].cards.has(&"beam")))
		check_equal(lit.size(), 1, "one of its attacks")
		check(lit[0].at_rest, "from its resting place")
		var lights: StaffCards = staffs[lit[0].staffs[0]]
		check_equal(lights.cards[0], &"mirror", "two of them, opposite")
		check(lights.staff.orbit_turns_back and lights.staff.wind_up >= 1.2, "warned of, and the other way each second cast")
		var fx := Fixture.new(root)
		var data: EnemyBase = MOURNER.duplicate() as EnemyBase
		data.staffs = [lights] as Array[StaffCards]
		data.phases = [] as Array[EnemyPhase]
		data.profile = null
		var sense: CastSense = fx.enemy(MOURNER.scene, data).caster.next_cast_sense(0)
		check(is_equal_approx(sense.close_reach, 240.0), "reaching 240 px: %s" % sense.close_reach)
		check(absf(sense.lasts - 5.0) < 0.6, "about five seconds: %s" % sense.lasts)
		check(lights.staff.wind_up + lights.staff.cooldown >= lit[0].seconds, "once an attack")
		fx.free_all()


## The owner, 2026-12-22: "One at a time, then mixed".
func test_one_attack_at_a_time_then_two_mixed() -> void:
	for phase in [-1, 1]:
		var used: Dictionary[int, bool] = {}
		var mixed: int = 0
		for plan: AttackPlan in _plans(phase):
			var names: Dictionary[String, bool] = {}
			check(plan.pause >= 1.0, "then a breather")
			for at: int in plan.staffs:
				used[at] = true
				names[_staffs(phase)[at].staff.display_name] = true
				check(_staffs(phase)[at].staff.wind_up >= 0.4, "%s is warned of" % _staffs(phase)[at].staff.display_name)
			mixed += int(names.size() == 2)
			# Measured, it leaves too little room (docs/milestones/graveyard.md, "Fairness").
			check(not (names.has("Winding sheet") and names.has("Watch-lights")), "the sheet and the lights are no pair")
			check_equal(plan.raises > 0, names.has("Watch-lights"), "stones rise for the lights")
		check_equal(mixed, 0 if phase < 0 else 5, "how many are two at once")
		check_equal(used.size(), _staffs(phase).size(), "every staff has its turn")
	check(_plans(0).is_empty(), "a ghost makes none")


## The owner, 2026-12-22: a set opening for each form, and each quicker the worse it fares.
func test_each_form_has_its_opening() -> void:
	for phase in [-1, 1]:
		var opens: Array = _plans(phase).filter(func(plan: AttackPlan) -> bool: return plan.opens)
		check_equal(opens.size(), 1, "one")
		check_equal(_staffs(phase)[(opens[0] as AttackPlan).staffs[0]].staff.display_name, "Knell" if phase < 0 else "Winding sheet", "its name")


## The stones it calls up stand before the lights burn.
func test_the_stones_stand_before_the_lights() -> void:
	var registry: Node = root.get_node("Registry")
	var hall := registry.call("get_resource", &"rooms", &"boss_mourner") as RoomBase
	var rise := registry.call("get_resource", SpawnStyle.FOLDER, hall.regrowth.style) as SpawnStyle
	for phase in [-1, 1]:
		for plan: AttackPlan in _plans(phase):
			if plan.raises > 0:
				check(_staffs(phase)[plan.staffs[0]].staff.wind_up > rise.seconds + 0.2, "in time")


func test_its_resting_place_is_the_halls_and_its_picture_holds_it() -> void:
	var hall: Resource = root.get_node("Registry").call("get_resource", &"rooms", &"boss_mourner")
	var size: Vector2 = PieceShape.of_room(hall as RoomBase).size
	for profile: AIProfile in [MOURNER.profile, MOURNER.phases[0].profile, MOURNER.phases[1].profile]:
		check((profile.rest_at * size).distance_to((hall as RoomBase).places().enemy_spawns[0]) < 1.0, "where it rose: %s" % (profile.rest_at * size))
		check_equal(profile.most_below, 64.0, "nobody farther below it than that")


## Its moving about is two relics', as players wear them (the owner: "no special boss handling").
func test_it_moves_by_the_relics_it_wears() -> void:
	check_equal(MOURNER.relics, [&"glimmer_cape", &"trailing_hem"] as Array[StringName], "the vanish and the hover")
	check_equal(MOURNER.relic_drops, {&"trailing_hem": 0.25} as Dictionary[StringName, float], "the hover is its prize")
	check_equal(MOURNER.profile.relic_plans.size(), 1, "it uses the vanish")
	check(MOURNER.phases[0].profile.relic_plans.is_empty(), "not as a ghost, held")
	check(MOURNER.phases[RITES].profile.relic_plans.is_empty(), "nor in its last form, where it stays")
	var registry: Node = root.get_node("Registry")
	for cue: StringName in [MOURNER.vanish_cue, MOURNER.appear_cue]:
		check(registry.call("get_resource", &"cues", cue) != null, "heard as it goes and comes: %s" % cue)


func test_ghost_form_is_held_by_one_staff_of_each_element() -> void:
	for phase in [0, 2]:
		_check_ghost(MOURNER.phases[phase])


func _check_ghost(ghost: EnemyPhase) -> void:
	for cue: StringName in [ghost.holder_falls_cue, ghost.daze_cue]:
		check(root.get_node("Registry").call("get_resource", &"cues", cue) != null, "heard: %s" % cue)
	check(ghost.clears_air and ghost.held_most == 30.0 and ghost.profile.holds_fire and ghost.profile.rests, "the breather, and no dead end")
	check_equal([ghost.daze_seconds, ghost.daze_takes], [4.0, 1.5], "stunned, and hurt half as much again")
	check_equal(ghost.adds.size(), 3, "three hold it")
	for players in [1, 2, 3, 4]:
		for entry: EnemyAdds in ghost.adds:
			check(entry.holds and entry.dazes, "each holds it")
			check_equal(entry.burst_for(players), 1, "however many players")
			var data := root.get_node("Registry").call("get_resource", &"enemies", entry.enemy) as EnemyBase
			check(absf(entry.health_for(data, players) - [40.0, 66.67, 93.33, 120.0][players - 1]) < 0.1, "their health for %d" % players)


## Who keeps away from the three that hold it has something to dodge too: each calls at them across the hall, and is
## warned of as any staff is. Their own bolts may be charged by one another's elements, which doubles them.
func test_what_holds_it_reaches_across_the_hall_and_hits_no_harder_than_planned() -> void:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	for phase in 3:
		for entry: EnemyAdds in MOURNER.phases[phase].adds:
			var enemy := root.get_node("Registry").call("get_resource", &"enemies", entry.enemy) as EnemyBase
			check_equal(entry.staffs.size(), 1 if phase == 1 else 2, "a call in ghost form alone")
			check_equal(entry.staffs[0].cards, enemy.staffs[0].cards, "%s keeps its own pattern" % enemy.id)
			check_equal(entry.staffs[0].staff.damage_mult, RAISED, "%s: softer than in the open" % enemy.id)
			if phase == 1:
				continue
			var call: StaffCards = entry.staffs[1]
			check(call.cards.has(&"reach") and call.cards.back() == &"bolt", "%s calls far" % enemy.id)
			check(call.cards.has(enemy.staffs[0].cards[3]), "with its own element")
			check_equal(call.staff.wind_up, 0.7, "warned of")
			check_equal((spells.staff_view(call.cards, call.staff) as Dictionary).get("wasted"), {}, "%s wastes no card" % enemy.id)


func test_the_waking_raises_more_for_more_players_and_all_lend() -> void:
	var waking: EnemyPhase = MOURNER.phases[1]
	check_equal(waking.health_below, MOURNER.phases[0].health_below, "as soon as it is free")
	for players in [1, 2, 3, 4]:
		var up: int = 0
		var lent: Array[StringName] = []
		for entry: EnemyAdds in waking.adds:
			up += entry.burst_for(players)
			check_equal(entry.wave_for(players), entry.burst_for(players), "as many again")
			if entry.burst_for(players) > 0 and not lent.has(entry.lends):
				lent.append(entry.lends)
		check_equal(up, players + 2, "raised for %d" % players)
		check_equal(lent, LENT, "every element, in the order settled")
	for entry: EnemyAdds in waking.adds:
		check(entry.after_all and entry.after_last == 12.0 and entry.leaves_prop, "again once all are down, from the staffs they leave")


## Every staff it raises finds its prop in the hall, for four players too.
func test_the_hall_has_a_staff_for_each_it_raises() -> void:
	var places: RoomPlaces = (root.get_node("Registry").call("get_resource", &"rooms", &"boss_mourner") as RoomBase).places()
	var roles: Array = places.placed_of(PropBase).map(func(prop: Resource) -> StringName: return (prop as PropBase).role)
	for phase: EnemyPhase in MOURNER.phases:
		var wanted: Dictionary[StringName, int] = {}
		for entry: EnemyAdds in phase.adds:
			if entry.prop_roles.size() > 1:
				# Its ring, of whichever stand nearest.
				var fit: int = roles.filter(func(role: StringName) -> bool: return entry.prop_roles.has(role)).size()
				check(fit >= entry.burst_for(4), "%d of %d for its ring" % [entry.burst_for(4), fit])
				continue
			wanted[entry.prop_roles[0]] = wanted.get(entry.prop_roles[0], 0) + entry.burst_for(4)
		for role: StringName in wanted:
			check(roles.count(role) >= wanted[role], "%d %s of %d" % [wanted[role], role, roles.count(role)])


# --- Last Rites (GY14) -------------------------------------------------------------------

func _ring() -> EnemyAdds:
	return MOURNER.phases[RITES].adds[0]


func test_its_last_form_is_a_ring_that_fits_its_hall() -> void:
	var rites: EnemyPhase = MOURNER.phases[RITES]
	check_equal([MOURNER.phases[2].health_below, rites.health_below], [0.3, 0.3], "after the second ghost form, at 30%")
	var ring: EnemyAdds = _ring()
	for players in [1, 2, 3, 4]:
		check_equal([ring.burst_for(players), ring.wave_for(players)], [8, 4], "eight, then half as many, however many play")
	check(ring.dazes and ring.after_last > rites.daze_seconds, "all broken it is stunned, and they come again after")
	check(not ring.holds, "it can be hurt all the while")
	var size: Vector2 = PieceShape.of_room(root.get_node("Registry").call("get_resource", &"rooms", &"boss_mourner") as RoomBase).size
	var rest: Vector2 = rites.profile.rest_at * size
	check(Rect2(Vector2.ZERO, size).grow(-32.0 - 6.0).encloses(Rect2(rest, Vector2.ZERO).grow(ring.circle_radius)), "the ring turns clear of the walls: %s" % rest)
	check(rites.profile.rests, "where it stays")


## Its fight went on for its adds, not for itself: a wave of its ring had as much health as it had left
## itself, and took seven tenths of what the wizards dealt from there on (2026-12-25).
func test_a_wave_of_its_ring_has_less_health_than_it_has_left() -> void:
	var ring: EnemyAdds = _ring()
	var staff := root.get_node("Registry").call("get_resource", &"enemies", ring.enemy) as EnemyBase
	for players in [1, 2, 3, 4]:
		var left: float = MOURNER.health_for(players) * MOURNER.phases[RITES].health_below
		var wave: float = ring.health_for(staff, players) * ring.wave_for(players)
		check(wave <= 0.75 * left, "%d players: a wave of %.0f, and %.0f left of it" % [players, wave, left])


## A ring closer than this shot its bolts into the body it circles: the staffs behind it stand at the height
## its heart hangs at, and at 50 px the ring did most of the killing (2026-12-23).
func test_its_ring_fires_clear_of_its_own_body() -> void:
	var ring: EnemyAdds = _ring()
	var boss := own(MOURNER.scene.instantiate()) as Actor
	var staff := own((root.get_node("Registry").call("get_resource", &"enemies", ring.enemy) as EnemyBase).scene.instantiate()) as Actor
	var hurt := boss.get_node(^"Hurtbox") as Hurtbox
	var bolt := root.get_node("Registry").call("get_resource", &"spells", &"bolt") as CarrierCard
	for degrees in range(0, 360, 5):
		var at: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(degrees)) * ring.circle_radius + staff.hand_offset
		check(at.distance_to(hurt.offset) > hurt.radius + 2.0 * bolt.radius, "a bolt leaves clear of it at %d degrees" % degrees)


## The owner, 2026-12-22: "It should have more bullet patterns", no beams here, and every one drawn.
func test_its_ring_has_three_patterns_and_no_beam() -> void:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	var used: Dictionary[int, bool] = {}
	for plan: AttackPlan in _plans(RITES):
		check(plan.by_circle != plan.alone, "its ring's, or what it does itself with no ring")
		if plan.by_circle:
			check(plan.at_rest and plan.raises == 0, "at its resting place, calling up no stones")
			if plan.beat > 0.0:
				# Its last volley has left before the pause is over, so no two warnings run together.
				var staff: StaffBase = _ring().staffs[plan.staffs[0]].staff
				var step: float = plan.beat / plan.turns
				var last: float = (ceilf(plan.seconds / step) - 1.0) * step
				check(last + staff.wind_up < plan.seconds + plan.pause * MOURNER.phases[RITES].profile.attack_pause_least, "%s is over before the next" % staff.display_name)
			for at: int in plan.staffs:
				used[at] = true
	check_equal([used.size(), _ring().staffs.size()], [3, 3], "three patterns")
	check(_plans(RITES)[0].opens and _plans(RITES)[0].by_circle, "a set opening, its ring's")
	for entry: StaffCards in _ring().staffs:
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not entry.cards.has(&"beam") and entry.cards.has(&"bolt"), "bolts, no beam")
		check_equal([view.get("wasted"), (view.get("casts", []) as Array).size()], [{}, 1], "%s wastes no card" % entry.staff.display_name)
		check(entry.staff.wind_up >= 0.5, "%s is warned of" % entry.staff.display_name)


## The owner, 2026-12-22: "All good". Each beat has its own sound, and nothing of it is still heard when
## the world stops for the intro; between the dark and the reveal there is room for the first only.
func test_its_entrance_and_intro_are_heard_and_over_in_time() -> void:
	var entrance: BossEntrance = MOURNER.entrance
	for stage: EntranceStage in entrance.stages:
		if stage.id == &"dark":  # the room's light going down: silent on purpose
			check_equal(stage.cue, &"", "the dark comes unheard")
			continue
		check(String(stage.cue).begins_with("mourner_"), "%s has a cue of its own" % stage.id)
		check(stage.from + _longest(stage.cue) <= entrance.seconds + 0.01, "%s is over when it stands" % stage.cue)
	var intro: BossIntro = MOURNER.boss_intro
	check(_longest(intro.dark_cue) <= BossIntro.REVEAL_AT - BossIntro.DARK_AT, "its shape in the dark is heard before it is seen")
	check(String(intro.reveal_cue).begins_with("mourner_") and _longest(intro.reveal_cue) > 0.0, "a reveal of its own, not the shared door")


## Its burial is heard beat by beat too: all of it over before its tombstone comes, which is heard last.
func test_its_burial_is_heard() -> void:
	var burial: BossBurial = MOURNER.burial
	var heard: Array[StringName] = []
	for stage: EntranceStage in burial.stages:
		if stage.cue == &"":  # the shroud's light and the room's, going without a sound
			continue
		heard.append(stage.cue)
		check(stage.from + _longest(stage.cue) <= burial.leaves_after, "%s is over before the stone comes" % stage.cue)
	check_equal(heard, [&"mourner_rest", &"mourner_unravel", &"mourner_return", &"mourner_dim", &"mourner_open", &"mourner_sink", &"mourner_closed"] as Array[StringName], "its beats")
	var style := root.get_node("Registry").call("get_resource", &"spawn_styles", burial.leaves_style) as SpawnStyle
	check(style != null and style.cue == &"mourner_grave" and _longest(style.cue) > 0.0, "the stone is heard as it comes")


## Its last forms' moments are heard: into ghost form and out of it, the staffs raised one after another and a
## thread tied to each, the ring that slides in and turns, and the ring's three warnings, each its own.
func test_its_ghost_form_and_its_ring_are_heard() -> void:
	var registry: Node = root.get_node("Registry")
	for at in MOURNER.phases.size():
		var phase: EnemyPhase = MOURNER.phases[at]
		check_equal(phase.look.cue, &"mourner_ghost" if phase.profile.holds_fire else &"mourner_whole", "phase %d: into ghost form, or out of it" % at)
		check(_longest(phase.look.cue) <= phase.transition + 1.0, "%s is over soon after it changed" % phase.look.cue)
		var raised: Array[StringName] = []
		for entry: EnemyAdds in phase.adds:
			if entry.called_cue != &"":
				raised.append(entry.called_cue)
				check_equal(entry.least_players, 1, "heard however many play")
			check_equal(entry.tied_cue, &"mourner_tie" if entry.ties() else &"", "each thread is heard as it is tied")
		check_equal(raised, [&"mourner_gather" if at == RITES else &"mourner_raise"] as Array[StringName], "phase %d: one sound for all it calls" % at)
		check(_longest(raised[0]) > 0.0, "%s is heard" % raised[0])
	check(_longest(&"mourner_tie") <= 0.8, "short, as several are tied one after another")
	check_equal(_ring().circle_sound, &"mourner_ring", "the ring turning")
	check(registry.call("get_sound", _ring().circle_sound) != null, "it has its file")
	var warned: Array[StringName] = []
	for entry: StaffCards in _ring().staffs:
		check_equal(entry.staff.wind_up, WARNINGS.get(entry.staff.wind_cue, -1.0), "%s: its warning is as long as its sound is made for" % entry.staff.display_name)
		check(not warned.has(entry.staff.wind_cue), "%s is one pattern's" % entry.staff.wind_cue)
		warned.append(entry.staff.wind_cue)
		check(root.get_node("Audio").get_script().ONCE_IN.has(entry.staff.wind_cue), "%s: eight staffs together are one sound" % entry.staff.wind_cue)


## Its music follows the fight without ever starting again: the piece held back in the Vigil, all of it in
## the Waking, a bigger choir on top in Last Rites, and in ghost form only the piano and one voice.
func test_its_music_follows_the_fight() -> void:
	var piece: StringName = &"staff_graveyard"
	var waking: StringName = &"staff_graveyard_waking"
	var ghost: Array[StringName] = [&"staff_graveyard_ghost"]
	check_equal(_heard_at(MOURNER.music_from), [piece] as Array[StringName], "the Vigil")
	for at in MOURNER.phases.size():
		var phase: EnemyPhase = MOURNER.phases[at]
		var wanted: Array[StringName] = [piece, waking]
		if phase.profile.holds_fire:
			wanted = ghost
		elif at == RITES:
			wanted.append(&"staff_graveyard_rites")
		check_equal(_heard_at(phase.intensity), wanted, "phase %d" % at)
	for id: StringName in MOURNER.music.layers:
		check(root.get_node("Registry").call("get_sound", id) != null, "%s has its file" % id)


## The layers of its music heard at `intensity`.
func _heard_at(intensity: int) -> Array[StringName]:
	var out := PackedByteArray()
	MOURNER.music.audible(intensity, out)
	var found: Array[StringName] = []
	for i in MOURNER.music.layers.size():
		if out[i] == 1:
			found.append(MOURNER.music.layers[i])
	return found


## Each attack's warning has a sound of its own and still shows what the plain warning (`wind`) does: a
## staff's `wind_cue` plays in its place, so one with a sound alone would come unseen.
func test_its_warnings_are_heard_and_seen() -> void:
	var registry: Node = root.get_node("Registry")
	var plain := registry.call("get_resource", &"cues", &"wind") as CueBase
	for cue: StringName in WARNINGS:
		check(_longest(cue) <= WARNINGS[cue] + 0.5, "%s is over soon after its attack comes" % cue)
		check_equal((registry.call("get_resource", &"cues", cue) as CueBase).parts, plain.parts, "%s shows the warning" % cue)


## The seconds of the longest variant of the sound that `cue` plays, which has its name.
func _longest(cue: StringName) -> float:
	var registry: Node = root.get_node("Registry")
	var played := registry.call("get_resource", &"cues", cue) as CueBase
	check(played != null and played.sound == cue, "%s plays its sound" % cue)
	var variants := registry.call("get_sound", cue) as AudioStreamRandomizer
	check(variants != null and variants.streams_count > 0, "%s has its files" % cue)
	var longest: float = 0.0
	for at in variants.streams_count if variants != null else 0:
		longest = maxf(longest, variants.get_stream(at).get_length())
	check(longest > 0.0, "%s is heard" % cue)
	return longest
