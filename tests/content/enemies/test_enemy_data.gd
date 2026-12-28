extends "res://tests/support/suite.gd"
## Enemy data (enemy AI AI4, docs/milestones/M2-enemy-ai.md): 1-4 staffs of cards, a profile and a
## boss's phases on `EnemyBase`, checked by `problems()`. Every enemy and boss in the registry is sound, and
## an actor holds every staff its data names.
const RegistryScript := preload("res://core/registry/registry.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")


func _enemies() -> Array[EnemyBase]:
	var registry := RegistryScript.new()
	registry.call("scan")
	var found: Array[EnemyBase] = []
	for folder: StringName in EnemyBase.FOLDERS:
		for item: Variant in registry.call("get_all", folder):
			if item is EnemyBase:
				found.append(item as EnemyBase)
	registry.free()
	return found


func _staff(slots: int) -> StaffBase:
	var staff := StaffBase.new()
	staff.slots = slots
	return staff


func test_every_enemy_is_sound() -> void:
	var all: Array[EnemyBase] = _enemies()
	check(all.size() >= 7, "the enemies are found: %d" % all.size())
	for data in all:
		check_equal(data.problems(), PackedStringArray(), "%s: its data is sound" % data.id)
		for entry: StaffCards in _came_with(data):
			check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: its staff is valid" % data.id)
		for phase: EnemyPhase in data.phases:
			for entry: StaffCards in phase.staffs:
				check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: its phase's staff is valid" % data.id)


## A biome's own mini boss is the one whose home it is (`EnemyBase.home_biome`): one a biome.
func test_no_two_mini_bosses_share_a_home() -> void:
	var homes: Dictionary[StringName, StringName] = {}
	for data in _enemies():
		if data.is_mini_boss():
			check(not homes.has(data.home_biome()), "%s and %s are both at home in '%s'" % [data.id, homes.get(data.home_biome(), &""), data.home_biome()])
			homes[data.home_biome()] = data.id
	check(not homes.is_empty(), "there is a mini boss")


## Every staff of every enemy, a phase's and its adds' too, can pay for each of its casts from a full pool: a
## card's new price (Slow's half more mana; the owner, 2026-12-23) would else leave an enemy that never casts.
func test_every_enemy_can_pay_for_its_casts() -> void:
	var world := Fixture.new(root)
	for data in _enemies():
		var entries: Array[StaffCards] = _came_with(data)
		for phase: EnemyPhase in data.phases:
			entries.append_array(phase.staffs)
			for adds: EnemyAdds in phase.adds:
				entries.append_array(adds.staffs)
		for entry: StaffCards in entries:
			for cast: CompiledCast in world.spells.compile_staff(entry.cards, entry.staff).casts:
				check(cast.mana <= entry.staff.max_mana, "%s, %s: a cast costs %.2f of its %.2f mana" % [data.id, entry.staff.display_name, cast.mana, entry.staff.max_mana])
	world.free_all()


## The enemies whose spells got dearer or slower on 2026-12-23 (Slow's mana, Lumber's wind-down) keep the pace
## they had: the seconds their mana takes to pay for the next cast, and the Old Broom's from one Sweep to the next.
func test_the_new_card_prices_left_every_enemys_pace_as_it_was() -> void:
	var world := Fixture.new(root)
	var by_id: Dictionary[StringName, EnemyBase] = {}
	for data in _enemies():
		by_id[data.id] = data
	var waits: Dictionary[StringName, float] = {&"fallen_fire": 2.0, &"fallen_frost": 2.0, &"fallen_storm": 2.0, &"shooting_dummy": 2.5, &"tomb_cudgel": 47.5 / 8.0}
	for id: StringName in waits:
		var entry: StaffCards = by_id[id].staffs[0]
		var cast: CompiledCast = world.spells.compile_staff(entry.cards, entry.staff).casts[0]
		check(is_equal_approx(cast.mana / entry.staff.mana_regen, waits[id]), "%s: %.3f s of mana a cast, as before (%.3f)" % [id, cast.mana / entry.staff.mana_regen, waits[id]])
	# The Old Broom's Sweeps, by name: the wait after a cast, wind-down and cooldown, in seconds.
	var broom: EnemyBase = by_id[&"old_broom"]
	var after: Dictionary[String, Array] = {"Sweep": [2.82], "Big Sweep": [20.42, 3.42], "Sweep, and back": [0.92], "Burning Sweep": [0.92]}
	var sweeps: Array[StaffCards] = broom.staffs.duplicate()
	for phase: EnemyPhase in broom.phases:
		sweeps.append_array(phase.staffs)
	var seen: int = 0
	for entry: StaffCards in sweeps:
		if not entry.cards.has(&"lumber"):
			continue
		seen += 1
		var delay: float = world.spells.compile_staff(entry.cards, entry.staff).casts[0].delay
		var kept: bool = false
		for was: float in after.get(entry.staff.display_name, []):
			kept = kept or absf(delay - was) < 0.01
		check(kept, "%s: %.3f s after a cast, as before" % [entry.staff.display_name, delay])
	check(seen >= 5, "each of its Sweeps was looked at (%d)" % seen)
	world.free_all()


## No enemy hurts by touch (the owner, 2026-12-14): every enemy and boss in the registry, its parts
## (the Bound Three's staffs) and adds included, has no contact damage; it hurts only by its telegraphed staffs.
func test_no_enemy_or_boss_hurts_by_touch() -> void:
	var ids: Array[StringName] = []
	for data in _enemies():
		ids.append(data.id)
		check_equal(data.contact_damage, 0, "%s: touching it hurts nobody" % data.id)
	for id: StringName in [&"crypt_mite", &"bone_husk", &"splinter", &"old_broom", &"bound_three", &"spade", &"cairn_staff", &"flare_staff", &"rime_staff"]:
		check(ids.has(id), "%s is one of the registry's enemies checked" % id)


## Boss plan OB13: every phase's adds name an enemy of the registry that is not a boss (a boss calling
## a boss would have two bars and two deaths to wait for), in any of `EnemyBase.FOLDERS`.
func test_every_phases_adds_are_enemies_of_the_registry() -> void:
	var registry := RegistryScript.new()
	registry.call("scan")
	for data in _enemies():
		for phase: EnemyPhase in data.phases:
			for adds: EnemyAdds in phase.adds:
				# Where Flow finds them (`Flow._enemy_data_of`): a boss's own pieces may live in its folder.
				for id: StringName in [adds.enemy] + adds.prop_enemies.values():
					var called: EnemyBase = null
					for folder: StringName in EnemyBase.FOLDERS:
						if called == null:
							called = registry.call("get_resource", folder, id) as EnemyBase
					check(called != null and not called.boss, "%s: its adds '%s' are an enemy of the registry" % [data.id, id])
	registry.free()


## Graveyard GY11: what a phase's adds name is there: the element card they lend is one, the props they
## wake are props' roles, and the state they leave a prop in is one of each such prop's.
func test_what_every_phases_adds_name_is_there() -> void:
	var registry := RegistryScript.new()
	registry.call("scan")
	var props: Array = registry.call("get_all", &"props")
	for data in _enemies():
		for phase: EnemyPhase in data.phases:
			for adds: EnemyAdds in phase.adds:
				if adds.lends != &"":
					var card := registry.call("get_resource", &"spells", adds.lends) as SpellComponent
					check(card != null and card.kind() == &"element", "%s: its adds lend '%s', an element card" % [data.id, adds.lends])
				for role: StringName in adds.prop_roles:
					var of_role: Array = props.filter(func(prop: PropBase) -> bool: return prop.role == role)
					check(not of_role.is_empty(), "%s: its adds wake '%s', some prop's role" % [data.id, role])
					for prop: PropBase in of_role:
						check(adds.leaves_state == &"" or prop.states.state_at(adds.leaves_state) >= 0, "%s: '%s' has the state '%s' its adds leave it in" % [data.id, prop.id, adds.leaves_state])
	registry.free()


## Boss plan OB15: every cue an enemy's data names (its staffs' moments, every phase's, and its phases'
## looks') is a cue of the registry, so a name mistyped is not silent.
func test_every_cue_an_enemy_names_is_a_cue() -> void:
	var registry := RegistryScript.new()
	registry.call("scan")
	for data in _enemies():
		var entries: Array[StaffCards] = _came_with(data)
		for phase: EnemyPhase in data.phases:
			entries.append_array(phase.staffs)
			if phase.look != null and phase.look.cue != &"":
				check(registry.call("get_resource", &"cues", phase.look.cue) != null, "%s: its phase look's cue '%s' is a cue" % [data.id, phase.look.cue])
		for entry: StaffCards in entries:
			if entry == null or entry.staff == null:
				continue
			for cue: StringName in [entry.staff.wind_cue, entry.staff.cast_cue, entry.staff.move_cue, entry.staff.wall_cue]:
				if cue != &"":
					check(registry.call("get_resource", &"cues", cue) != null, "%s: its staff %s's cue '%s' is a cue" % [data.id, entry.staff.display_name, cue])
	registry.free()


## Boss plan OB13: an entry's numbers for the players in play (each "per player" after the first), its
## cap of those alive, and what is wrong with one.
func test_adds_count_by_the_players_in_play() -> void:
	var adds := EnemyAdds.new()
	adds.enemy = &"ember_imp"
	adds.count = 4
	adds.per_player = 2
	adds.every = 10.0
	adds.wave_count = 2
	adds.wave_per_player = 1
	adds.cap = 6
	adds.cap_per_player = 2
	check_equal([adds.burst_for(1), adds.burst_for(4), adds.burst_for(0)], [4, 10, 4], "4 and 2 a player after the first")
	check_equal([adds.wave_for(1), adds.wave_for(3)], [2, 4], "waves of 2 and 1 a player")
	check_equal([adds.cap_for(1), adds.cap_for(4)], [6, 12], "the cap")
	check_equal(adds.allowed(10, 0, 4), 10, "under the cap: all")
	check_equal(adds.allowed(4, 9, 4), 3, "the cap's room only")
	check_equal(adds.allowed(4, 14, 4), 0, "never fewer than none")
	adds.least_players = 3
	check_equal([adds.burst_for(2), adds.wave_for(2), adds.burst_for(3)], [0, 0, 8], "only for three players or more")
	adds.least_players = 1
	adds.cap = 0
	check_equal(adds.allowed(40, 100, 1), 40, "no cap")
	check_equal(adds.problems(), PackedStringArray(), "sound")
	var bad := EnemyAdds.new()
	bad.wave_count = 2
	check_equal(bad.problems().size(), 3, "no enemy, nobody called, a wave with no time: %s" % bad.problems())
	var data := EnemyBase.new()
	data.id = &"boss"
	data.max_health = 100.0
	data.health_per_player = 0.7
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.adds = [bad, null] as Array[EnemyAdds]
	data.phases = [phase] as Array[EnemyPhase]
	check_equal(data.problems().size(), 4, "the phase's adds' problems, an empty entry too: %s" % data.problems())
	var many: Array[EnemyAdds] = []
	for k in Phases.ADDS_MOST + 1:
		many.append(adds)
	phase.adds = many
	check_equal(data.problems().size(), 1, "more entries than a phase may have: %s" % data.problems())
	check(is_equal_approx(data.health_for(4, 2.0), 100.0 * 2.0 * 3.1), "health by players and the room's scale")
	check(is_equal_approx(data.health_for(1), 100.0) and is_equal_approx(data.health_for(0), 100.0), "one player: its own")


## Graveyard GY11: what is wrong with an entry that wakes props, comes one after another, has numbers of
## its own or circles; an entry that names none of them is as it was.
func test_what_an_entry_s_pieces_need_is_checked() -> void:
	var sound: Dictionary = {"enemy": &"ember_imp", "count": 2}
	var good: Array[Dictionary] = [
		{},
		{"at": EnemyAdds.At.PROPS, "prop_roles": [&"grave"] as Array[StringName], "every_prop": true, "leaves_prop": true, "leaves_state": &"lying"},
		{"gap": 0.5, "after_last": 12.0, "wave_count": 1},
		{"health": 60.0, "health_per_player": 0.0, "staffs": [StaffCards.make(StaffBase.new(), [&"bolt"] as Array[StringName])] as Array[StaffCards]},
		{"circle_radius": 92.0, "circle_speed": -20.0},
		{"holds": true, "dazes": true},
		{"dazes": true, "after_last": 4.0, "wave_count": 1},
	]
	var bad: Array[Dictionary] = [
		{"at": EnemyAdds.At.PROPS},
		{"prop_roles": [&"grave"] as Array[StringName]},
		{"at": EnemyAdds.At.PROPS, "prop_roles": [&"grave"] as Array[StringName], "leaves_state": &"lying"},
		{"gap": -1.0},
		{"after_last": 2.0},
		{"every": 2.0, "after_last": 2.0, "wave_count": 1},
		{"wave_count": 1},
		{"health": -5.0},
		{"health_per_player": -0.5},
		{"staffs": [null] as Array[StaffCards]},
		{"circle_speed": 20.0},
		{"circle_radius": 100.0, "circle_speed": 90.0},
		{"circle_radius": -1.0},
		{"circle_radius": 50.0, "circle_slide": 0.0},
		{"holds": true, "after_last": 4.0, "wave_count": 1},
		{"holds": true, "count": 0, "per_player": 1},
		{"dazes": true, "stays": true},
	]
	for fields: Dictionary in good + bad:
		var entry := EnemyAdds.new()
		for name: String in sound:
			entry.set(name, sound[name])
		for name: String in fields:
			entry.set(name, fields[name])
		check_equal(entry.problems().size(), 1 if bad.has(fields) else 0, "%s: %s" % [fields, entry.problems()])


## Graveyard GY12: a phase's hold and its daze each need an adds entry that does it, and the other way round.
func test_what_a_phase_s_hold_and_daze_need_is_checked() -> void:
	var good: Array = [
		[{}, {}],
		[{"held_most": 30.0, "daze_seconds": 4.0, "daze_takes": 1.5}, {"holds": true, "dazes": true}],
		[{}, {"holds": true}],
		[{"daze_seconds": 4.0, "clears_air": true}, {"dazes": true}],
	]
	var bad: Array = [
		[{"held_most": 30.0}, {}],
		[{"held_most": -1.0}, {"holds": true}],
		[{"daze_seconds": 4.0}, {"holds": true}],
		[{}, {"dazes": true}],
		[{"daze_takes": 1.5}, {}],
		[{"daze_seconds": 4.0, "daze_takes": 0.5}, {"dazes": true}],
		[{"bursts": true}, {"holds": true}],
	]
	for row: Array in good + bad:
		var phase := EnemyPhase.new()
		var entry := EnemyAdds.new()
		for name: String in row[0]:
			phase.set(name, row[0][name])
		for name: String in row[1]:
			entry.set(name, row[1][name])
		phase.adds = [entry] as Array[EnemyAdds]
		check_equal(phase.hold_problems().size(), 1 if bad.has(row) else 0, "%s: %s" % [row, phase.hold_problems()])


## A phase that bursts (`EnemyPhase.bursts`) is the last, and leaves adds that stay behind it.
func test_a_bursting_phase_is_the_last_and_leaves_something() -> void:
	var data := EnemyBase.new()
	data.id = &"heap"
	data.max_health = 100.0
	var pieces := EnemyAdds.new()
	pieces.enemy = &"ember_imp"
	pieces.count = 3
	pieces.stays = true
	var burst := EnemyPhase.new()
	burst.health_below = 0.5
	burst.bursts = true
	burst.adds = [pieces] as Array[EnemyAdds]
	data.phases = [burst] as Array[EnemyPhase]
	check_equal(data.problems(), PackedStringArray(), "a last phase bursting into pieces that stay")
	pieces.stays = false
	check_equal(data.problems().size(), 1, "pieces that would crumble with it: nothing is left: %s" % data.problems())
	pieces.stays = true
	pieces.every = 1.0
	pieces.wave_count = 1
	check_equal(data.problems().size(), 1, "waves the gone body would never call: %s" % data.problems())
	pieces.every = 0.0
	pieces.wave_count = 0
	var later := EnemyPhase.new()
	later.after_seconds = 5.0
	data.phases = [burst, later] as Array[EnemyPhase]
	check_equal(data.problems().size(), 1, "a phase after the burst would never come: %s" % data.problems())


func test_a_face_of_its_own_can_be_drawn() -> void:
	# Boss plan OB9: a face's own art (`FaceArt`) has every sheet, whole frames and enough columns.
	for data in _enemies():
		var body: Node = data.scene.instantiate()
		for child in body.get_children():
			if child is Face and (child as Face).art != null:
				check_equal((child as Face).art.problems(), PackedStringArray(), "%s: its face's own art" % data.id)
		body.free()
	var art := FaceArt.new()
	art.frame = Vector2i(8, 8)
	check_equal(art.problems().size(), 2, "no sheets: two problems")
	var image := Image.create(72, 16, false, Image.FORMAT_RGBA8)
	art.eyes = ImageTexture.create_from_image(image)
	art.brows = ImageTexture.create_from_image(Image.create(44, 8, false, Image.FORMAT_RGBA8))
	check_equal(art.problems().size(), 2, "nine eye columns, and brows not whole frames: %s" % art.problems())
	art.eyes = ImageTexture.create_from_image(Image.create(80, 16, false, Image.FORMAT_RGBA8))
	art.brows = ImageTexture.create_from_image(Image.create(40, 8, false, Image.FORMAT_RGBA8))
	check_equal(art.problems(), PackedStringArray(), "ten eye columns and five brows: sound")


func test_every_enemy_plays_by_the_enemy_ai() -> void:
	# The dummies and the swarmers too (owner, 2026-11-01): one system for every enemy.
	for data in _enemies():
		check(data.profile != null, "%s names a profile" % data.id)
		var body: Node = data.scene.instantiate()
		var ai: AIController = null
		for child in body.get_children():
			if child is AIController:
				ai = child as AIController
		check(ai != null, "%s: an AIController drives it" % data.id)
		body.free()


func test_more_cards_than_slots_is_caught() -> void:
	var data := EnemyBase.new()
	data.id = &"crook"
	data.staffs = [StaffCards.make(_staff(2), [&"frost", &"pull", &"bolt"] as Array[StringName])] as Array[StaffCards]
	var problems: PackedStringArray = data.problems()
	check_equal(problems.size(), 1, "one problem: %s" % problems)
	check(problems.size() == 1 and problems[0].contains("bolt"), "it names the card cut off")


func test_too_many_staffs_and_bad_phases_are_caught() -> void:
	var data := EnemyBase.new()
	data.id = &"boss"
	for i in 5:
		data.staffs.append(StaffCards.make(_staff(1), [&"bolt"] as Array[StringName]))
	data.phases.append(EnemyPhase.new())
	check_equal(data.problems().size(), 2, "five staffs and a phase with no condition: %s" % data.problems())
	var empty := StaffCards.make(_staff(2), [&"", &""] as Array[StringName])
	check_equal(empty.problems().size(), 1, "a staff with no card")
	check_equal(StaffCards.new().problems().size(), 1, "an entry with no staff")


func test_an_actor_holds_every_staff_of_its_data() -> void:
	var fx := Fixture.new(root)
	var data: EnemyBase = ImpData.duplicate() as EnemyBase
	data.staffs = [
		StaffCards.make(_staff(2), [&"fire", &"bolt"] as Array[StringName]),
		StaffCards.make(_staff(1), [&"dash"] as Array[StringName]),
		StaffCards.make(_staff(2), [&"nova", &"bolt"] as Array[StringName]),
	] as Array[StaffCards]
	var body: Actor = fx.enemy(ImpData.scene, data, Vector2(100.0, 0.0))
	check(body.caster != null, "it has a caster")
	if body.caster != null:
		check_equal(body.caster.staff_count, 3, "of three staffs")
		for at in 3:
			check(body.caster.has_staff(at), "staff %d is built" % at)
		check(body.caster.next_cast_sense(1).moves_caster, "staff 1 is the dash")
		check(body.caster.next_cast_sense(2).area, "staff 2 the nova")
	fx.free_all()


func test_size_scales_the_body() -> void:
	var fx := Fixture.new(root)
	var data: EnemyBase = ImpData.duplicate() as EnemyBase
	data.size = 2.0
	var body: Actor = fx.enemy(ImpData.scene, data, Vector2(100.0, 0.0))
	check(body.scale.is_equal_approx(Vector2(2.0, 2.0)), "a body twice the size")
	check(body.hurtbox != null and is_equal_approx(body.hurtbox.radius, 22.0), "with a hurt circle twice as wide: %s" % (body.hurtbox.radius if body.hurtbox != null else 0.0))
	fx.free_all()


## Regression (ART1's review): every enemy's body, set up by its look, stands at its art's size in
## the world (a body drawn at 2x detail at half: ArtDetail), whatever look it has (a dummy's too).
## A body is one 32-unit cell, or a cell wide and half a cell taller (a Fallen Staff stuck in the
## ground, graveyard GY7): a body drawn at the wrong scale is neither. The hub's stuffed wizard is a prop
## in all but name, of a size of its own (docs/milestones/hub-look.md).
func test_every_enemy_body_is_fitted_to_its_art_s_detail() -> void:
	var world := Fixture.new(root, 1)
	for data: EnemyBase in _enemies():
		if data.scene == null or data.boss:
			continue
		var body: Actor = world.enemy(data.scene, data, Vector2(80.0, 0.0))
		world.run_all(1)
		var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
		if sprite != null and sprite.texture != null:
			# Give or take its breath (`StaffManner`).
			check(sprite.scale.distance_to(ArtDetail.draw_scale(sprite.texture)) < 0.03, "%s: its body at its art's scale (%s)" % [data.id, sprite.scale])
			var size: Vector2 = ArtDetail.size_of(sprite.texture) / Vector2(sprite.hframes, sprite.vframes)
			if data.id == &"training_dummy":
				check_equal(size, Vector2(52.0, 66.0), "the training dummy's own size")
				continue
			check(size == Vector2(32.0, 32.0) or size == Vector2(32.0, 48.0), "%s: a 32-unit body, or one half a cell taller: %s" % [data.id, size])
	world.free_all()


## A staff's uses (the owner, 2026-12-01: "A list of uses per staff"; `StaffCards.uses`, `StaffUses`):
## a name that is no use, a name twice, and a hop staff on a body that walks are refused by the data;
## a use the staff's first cast can never do by `AIBehaviours.use_problems`, asked here for every enemy.
func test_a_staffs_uses_are_checked() -> void:
	var entry := StaffCards.make(_staff(1), [&"bolt"] as Array[StringName])
	check_equal(entry.problems().size(), 0, "no list is sound")
	check_equal(entry.use_mask(), 0, "and offers the staff to every behaviour")
	entry = StaffCards.make(_staff(1), [&"bolt"] as Array[StringName])
	entry.uses = [StaffUses.FIGHT, &"smash", StaffUses.FIGHT] as Array[StringName]
	check_equal(entry.problems().size(), 2, "a name that is no use, and a use twice: %s" % entry.problems())
	var data := EnemyBase.new()
	data.id = &"hopper"
	var hop := StaffCards.make(_staff(1), [&"leap"] as Array[StringName])
	hop.uses = [StaffUses.HOP] as Array[StringName]
	data.staffs = [hop] as Array[StaffCards]
	check_equal(data.problems().size(), 0, "a hop staff on a body that does not walk is sound: %s" % data.problems())
	data.move_speed = 30.0
	check_equal(data.problems().size(), 1, "on one that walks it is refused: %s" % data.problems())
	for use: StringName in StaffUses.ALL:
		check(StaffUses.bit(use) != 0 and StaffUses.mask([use] as Array[StringName]) == StaffUses.bit(use), "%s has a bit of its own" % use)
	check(StaffUses.FIGHT_BIT == StaffUses.bit(StaffUses.FIGHT) and StaffUses.HOP_BIT == StaffUses.bit(StaffUses.HOP), "the bits the brain asks by are those uses' own")
	# A phase's staffs say their own uses, the same staff or not; a phase with none keeps those before.
	var boss := EnemyBase.new()
	var shared: StaffBase = _staff(1)
	var first := StaffCards.make(shared, [&"bolt"] as Array[StringName])
	first.uses = [StaffUses.FIGHT] as Array[StringName]
	var second := StaffCards.make(shared, [&"bolt"] as Array[StringName])
	second.uses = [StaffUses.GUARD] as Array[StringName]
	boss.staffs = [first] as Array[StaffCards]
	boss.phases = [EnemyPhase.new(), EnemyPhase.new(), EnemyPhase.new()] as Array[EnemyPhase]
	boss.phases[1].staffs = [second] as Array[StaffCards]
	check(boss.entry_of(0, shared) == first and boss.entry_of(0, shared, 0) == first, "before a phase with staffs: its own entry")
	check(boss.entry_of(0, shared, 1) == second and boss.entry_of(0, shared, 2) == second, "from that phase on: the phase's entry, though the staff is the same")
	check(boss.entry_of(0, _staff(1), 1) == null and boss.entry_of(1, shared) == null, "a staff that is none of its data's has no entry")
	var names: Dictionary = {}
	for behaviour: AIBehaviour in AIBehaviours.all():
		if behaviour.use() != &"":
			check(StaffUses.ALL.has(behaviour.use()) and behaviour.use_bit == StaffUses.bit(behaviour.use()), "%s presses staffs for a known use: %s" % [behaviour.name(), behaviour.use()])
			names[behaviour.use()] = true
	check_equal(names.size(), StaffUses.ALL.size(), "every use is some behaviour's")


func test_a_use_the_cast_can_never_do_is_caught() -> void:
	var fx := Fixture.new(root, 1)
	var body: Actor = fx.staffed_enemy([[&"bolt"]])
	var bolt: CastSense = body.caster.sense_of_build(_staff(1), [&"bolt"] as Array[StringName])
	var leap: CastSense = body.caster.sense_of_build(_staff(1), [&"leap"] as Array[StringName])
	check_equal(AIBehaviours.use_problems([StaffUses.FIGHT] as Array[StringName], bolt).size(), 0, "a bolt is for fighting")
	check_equal(AIBehaviours.use_problems([StaffUses.HOP, StaffUses.FIGHT] as Array[StringName], bolt).size(), 1, "it moves nobody, so it is no hop")
	check_equal(AIBehaviours.use_problems([StaffUses.HOP, StaffUses.FIGHT, StaffUses.CLOSE_IN, StaffUses.DODGE] as Array[StringName], leap).size(), 0, "a leap hops, strikes, closes in and dodges")
	check_equal(AIBehaviours.use_problems([StaffUses.HEAL_ALLY, StaffUses.RUN_UP] as Array[StringName], leap).size(), 2, "it heals nobody and runs along no way")
	# Every enemy's lists fit what its staffs cast first.
	for data in _enemies():
		var entries: Array[StaffCards] = _came_with(data)
		for phase: EnemyPhase in data.phases:
			entries.append_array(phase.staffs)
		for entry: StaffCards in entries:
			if entry != null and not entry.uses.is_empty():
				check_equal(AIBehaviours.use_problems(entry.uses, body.caster.sense_of_build(entry.staff, entry.cards)), PackedStringArray(), "%s: its staff's uses fit its cards" % data.id)
	fx.free_all()


## Its own staffs, the one only an elite of it holds too.
static func _came_with(data: EnemyBase) -> Array[StaffCards]:
	return (data.elite_staffs() if data.elite_staff != null else data.staffs).duplicate()


## `EnemyBase.elite_staff` counts as one more of its hands, and stands beside no phases.
func test_an_elite_staff_has_a_hand_of_its_own() -> void:
	var data := EnemyBase.new()
	data.id = &"test"
	for n in EnemyBase.MAX_STAFFS:
		data.staffs.append(StaffCards.make(_staff(1), [&"bolt"] as Array[StringName]))
	var before: int = data.problems().size()
	data.elite_staff = StaffCards.make(_staff(1), [&"bolt"] as Array[StringName])
	check_equal(data.problems().size(), before + 1, "a fifth staff has no hand: %s" % [data.problems()])
