extends "res://tests/support/suite.gd"
## Tests for the measure of a boss against players who keep far away (tests/bots/far_fights.gd): its builds are ones a
## run gives, a boss stands at the strength of its row, what threatens a player is read, and the counts add up.

const RegistryScript := preload("res://core/registry/registry.gd")
const Playtest := preload("res://tests/bots/playtest.gd")
const Fights := preload("res://tests/bots/far_fights.gd")
const Strong := preload("res://tests/bots/strong_builds.gd")
const FarBot := preload("res://tests/bots/far_bot.gd")
const Tally := preload("res://tests/bots/far_tally.gd")
const ThreatReader := preload("res://tests/support/threat_reader.gd")
const HitSizes := preload("res://tests/bots/hit_sizes.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const HURT: float = 6.0
const BOSS: int = 40


func after_each() -> void:
	(root.get_node("Flow") as FlowScript).stop_run()
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()


func _near(actual: float, expected: float, within: float, message: String) -> void:
	check(absf(actual - expected) <= within, "%s: %.3f, not %.3f" % [message, actual, expected])


func test_every_strong_build_is_one_cast_that_hurts_more_at_each_place() -> void:
	var head: StaffBase = Inventory.staff_content(root.get_node("Registry"), FlowScript.STARTER_HEADS[Strong.HAND])
	for build in Strong.names():
		var before: float = 0.0
		for place in range(1, Strong.PLACES + 1):
			var what: String = "%s at place %d" % [build, place]
			var staff: StaffBase = Strong.numbers_at(place).applied_to(head)
			var cards: Array[StringName] = Strong.cards_of(build, place)
			check_equal(Strong.levels_of(build, place).size(), cards.size(), "%s: a level a card" % what)
			check(cards.size() <= staff.slots, "%s fits its staff" % what)
			var compiled := root.get_node("Spells").call("compile_staff", cards, staff, 1.0, -1, Strong.levels_of(build, place)) as CompiledStaff
			check(compiled.wasted.is_empty(), "%s wastes no card: %s" % [what, compiled.wasted])
			check_equal(compiled.casts.size(), 1, "%s is one cast" % what)
			check(compiled.casts[0].sense.reach > ThreatReader.KEEPS, "%s reaches from where it keeps: %.0f px" % [what, compiled.casts[0].sense.reach])
			var hurts: float = compiled.casts[0].sense.damage * staff.damage_mult
			check(hurts > before, "%s hurts %.0f, more than the %.0f before it" % [what, hurts, before])
			before = hurts


func test_the_strong_staffs_are_ones_the_loot_rolls() -> void:
	for place in range(1, Strong.PLACES + 1):
		var tier: StringName = Strong.STAFFS[place - 1][5]
		var rules := root.get_node("Registry").call("get_resource", &"staff_rolls", tier) as StaffRollRules
		var worth: float = StaffRoll.value(Strong.numbers_at(place))
		check(worth <= rules.spend_high, "place %d's staff is worth %.2f, no more than the %s's best, %.2f" % [place, worth, tier, rules.spend_high])


func test_a_build_is_held_with_its_relics_and_its_sigil() -> void:
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var flow := root.get_node("Flow") as FlowScript
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	check(Strong.hold(wizard, &"lance", 1, 1), "the first place's is held")
	check(not wizard.caster.holds(2), "with no staff that casts by itself")
	check(Strong.hold(wizard, &"lance", 3, 4), "the third place's is held")
	check_equal(wizard.caster.cards_of(Strong.HAND).slice(0, 5), Strong.cards_of(&"lance", 3), "its cards")
	check_equal(wizard.caster.sigils_of(2), [Strong.SIGIL] as Array[StringName], "a second staff casts by itself")
	check_equal(wizard.inventory.worn_relics().filter(func(id: StringName) -> bool: return id != &""), Strong.RELICS + Strong.PARTY_RELICS, "and its relics are worn")
	check(not Strong.hold(wizard, &"none", 1, 1), "a build it does not know is not held")


func test_each_boss_stands_at_the_strength_of_its_row() -> void:
	var before: float = 0.0
	for boss in Fights.BOSSES:
		var alone: Vector2 = Fights.scale_of(boss, 1)
		check(alone.y >= before, "%s is as deep as the one before it, %.2f" % [boss, alone.y])
		before = alone.y
		for players in [1, 4]:
			var scale: Vector2 = Fights.scale_of(boss, players)
			var made: RunScaling = Fights.scaling_of(scale, players)
			_near(made.room_scale(0, 58, players), scale.x, 0.001, "%s with %d" % [boss, players])
			_near(made.room_scale(0, 58, 1), scale.y, 0.001, "%s's level with %d" % [boss, players])
	var harm: PlaceHarm = Fights.CHAMBERS.scaling.per_place[2]
	check_equal(Fights.scaling_of(Vector2.ONE, 1, harm).harm_table(), PackedFloat32Array([harm.bosses, harm.elites, harm.others]), "its one place's foes hit as the third place's do")
	_near(Fights.scale_of(&"castaway", 1).x, Fights.CHAMBERS.biome_room_scale(Fights.CHAMBERS.chambers[2].rules, 35, 1), 0.001, "the Castaway's is the 36th room")


func test_a_fall_costs_what_it_does_in_play() -> void:
	check_equal(Fights.taken(Fights.STURDY * 20.0, &"fall"), 20.0, "a fifth of a full bar, though the bot has many")
	check_equal(Fights.taken(20.0, &"bolt"), 20.0, "a hit as it is")


func test_a_shot_threatens_whom_it_will_pass() -> void:
	var reader := ThreatReader.new()
	reader.attack = 3
	reader.shots = {0: Vector3(0.0, 0.0, 5.0)}
	reader._shots_last = {0: Vector3(-3.0, 0.0, 5.0)}
	reader._attack_of = {0: 2}
	check_equal(reader.threats(Vector2(100.0, 20.0), HURT), PackedInt32Array([2]), "one it passes, by the attack it came of")
	check(reader.threats(Vector2(100.0, 60.0), HURT).is_empty(), "not one it misses by far")
	check(reader.threats(Vector2(-60.0, 0.0), HURT).is_empty(), "nor one it has passed")
	check(reader.threats(Vector2(260.0, 0.0), HURT).is_empty(), "nor one it is more than a second from")
	reader._lives = {0: 10.0}
	check(reader.threats(Vector2(100.0, 20.0), HURT).is_empty(), "nor one whose life ends on the way")


func test_what_is_shown_on_the_floor_threatens() -> void:
	var reader := ThreatReader.new()
	reader.attack = 1
	reader._own_ids = PackedInt32Array([BOSS])
	reader.marks = [Vector4(0.0, 0.0, 20.0, 90.0)] as Array[Vector4]
	reader.marks_of = PackedInt32Array([BOSS])
	check_equal(reader.threats(Vector2(40.0, 0.0), HURT), PackedInt32Array([1]), "a ring next to them")
	check(reader.threats(Vector2(80.0, 0.0), HURT).is_empty(), "not one across the room")
	reader.marks_of[0] = BOSS + 1
	check_equal(reader.threats(Vector2(40.0, 0.0), HURT), PackedInt32Array([ThreatReader.ADDS]), "an add's is not the boss's")
	reader.marks.clear()
	reader.blows = [Vector4(0.0, 0.0, 60.0, 90.0)] as Array[Vector4]
	reader._blows_of = PackedInt32Array([BOSS])
	check(not reader.threats(Vector2(75.0, 0.0), HURT).is_empty(), "a blow that comes down where they are")
	check(reader.threats(Vector2(10.0, 0.0), HURT).is_empty(), "not one that comes down farther out")
	reader.blows.clear()
	reader.waves = [Vector4(0.0, 0.0, 10.0, 2.0)] as Array[Vector4]
	reader._waves_of = PackedInt32Array([BOSS])
	reader._waves_end = PackedFloat32Array([90.0])
	check(not reader.threats(Vector2(120.0, 0.0), HURT).is_empty(), "a wave that comes")
	reader._waves_end[0] = 10.0
	check(reader.threats(Vector2(120.0, 0.0), HURT).is_empty(), "not one that ends before it is there")
	reader.waves.clear()
	reader.beams = {0: PackedFloat32Array([0.0, 0.0, 200.0, 0.0, 4.0])}
	check(not reader.threats(Vector2(100.0, 20.0), HURT).is_empty(), "a beam beside them")
	check(reader.threats(Vector2(100.0, 90.0), HURT).is_empty(), "not one far off")


func test_players_keep_apart() -> void:
	var reader := ThreatReader.new()
	var here := Vector2(ThreatReader.KEEPS, 0.0)
	var alone: float = reader._off_range(Vector2.ZERO, here, Vector2.ZERO)
	reader.mates = PackedVector2Array([here + Vector2(0.0, ThreatReader.APART)])
	check_equal(reader._off_range(Vector2.ZERO, here, Vector2.ZERO), alone, "one far enough off costs nothing")
	reader.mates = PackedVector2Array([here + Vector2(0.0, 60.0)])
	var beside: float = reader._off_range(Vector2.ZERO, here, Vector2.ZERO)
	reader.mates = PackedVector2Array([here])
	check(beside > alone and reader._off_range(Vector2.ZERO, here, Vector2.ZERO) > beside, "the nearer another stands, the worse the place")


## The whole way from the party to the stick: beside a teammate, with nothing in the air, it walks off to the other side.
func test_a_bot_walks_away_from_its_teammate() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var bot := FarBot.new()
	check(bot.join(0, FarBot.Mode.FIGHTER, root.get_node("PlayerInput"), flow), "it joins")
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	var mate := Actor.new()
	var foe := Actor.new()
	foe.position = wizard.place() + Vector2(ThreatReader.KEEPS, 0.0)
	bot.reader = ThreatReader.new()
	bot.wizard = wizard
	bot.foe = foe
	bot.party = [wizard, mate] as Array[Actor]
	bot.dashes = false
	bot.floor_box = Rect2(wizard.place() - Vector2(500.0, 500.0), Vector2(1000.0, 1000.0))
	for side: float in [1.0, -1.0]:
		mate.position = wizard.place() + Vector2(0.0, 30.0 * side)
		bot.ticks = 0
		var frame := InputFrame.new()
		bot.fill_frame(frame, 1.0 / 60.0)
		check(frame.move.y * side < 0.0, "from one at %.0f px: %s" % [30.0 * side, frame.move])
	bot.leave()
	mate.free()
	foe.free()


## It dashes from what is about to strike, to where nothing threatens, and else not at all.
func test_it_dashes_only_into_a_free_place() -> void:
	var bot := FarBot.new()
	var reader := ThreatReader.new()
	bot.reader = reader
	bot.floor_box = Rect2(-300.0, -300.0, 600.0, 600.0)
	reader.attack = 1
	var sense := CastSense.new()
	sense.moves_caster = true
	sense.move_reach = 90.0
	var none := Vector2.ZERO
	check_equal(bot._way_clear(none, none, HURT, sense), none, "nothing near: no dash")
	reader.shots = {0: Vector3(-30.0, 0.0, 5.0)} as Dictionary[int, Vector3]
	reader._shots_last = {0: Vector3(-34.0, 0.0, 5.0)} as Dictionary[int, Vector3]
	reader._attack_of = {0: 1} as Dictionary[int, int]
	reader._lives = {0: 90.0} as Dictionary[int, float]
	var way: Vector2 = bot._way_clear(none, none, HURT, sense)
	check(absf(way.y) > 0.5, "out of a shot's way, not along it: %s" % way)
	bot.grid = RoomGrid.new()
	bot.grid.size_to(Rect2(-320.0, -320.0, 640.0, 640.0))
	bot.grid.set_holes([Rect2(-320.0, 32.0, 640.0, 288.0), Rect2(-320.0, -320.0, 640.0, 288.0)] as Array[Rect2])
	check_equal(bot._way_clear(none, none, HURT, sense), none, "with pits on both sides it stays")
	bot.grid = null
	bot.floor_box = Rect2(-300.0, -20.0, 600.0, 40.0)
	check_equal(bot._way_clear(none, none, HURT, sense), none, "with walls on both sides it stays")


## One place of a run alone (`playtest.gd --place`): as hard as it is in the whole run.
func test_one_place_alone_is_as_hard_as_in_the_whole_run() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var whole := registry.get_resource(&"runs", &"chambers") as RunDefinition
	for place in range(2, whole.chambers.size() + 1):
		var alone := registry.get_resource(&"runs", Playtest._one_place(registry, &"chambers", place)) as RunDefinition
		var before: int = 0
		for level in place - 1:
			before += whole.chambers[level].rows
		check_equal(alone.chambers.size(), 1, "place %d alone" % place)
		for row: int in [0, alone.chambers[0].rows - 1]:
			_near(alone.biome_room_scale(alone.chambers[0].rules, row, 4), whole.biome_room_scale(whole.chambers[place - 1].rules, before + row, 4), 0.001, "place %d, row %d: its foes' health" % [place, row])
		check_equal(alone.scaling.harm_table(), whole.scaling.harm_table().slice(place * 3 - 3, place * 3), "place %d: how hard its foes hit" % place)
	check_equal(whole.scaling.per_place.size(), whole.chambers.size(), "the whole run is as it was")


func test_the_walker_keeps_far_and_the_boss_in_the_picture() -> void:
	var reader := ThreatReader.new()
	var none := Vector2.ZERO
	check(reader._off_range(none, Vector2(240.0, 0.0), none) < reader._off_range(none, Vector2(120.0, 0.0), none), "far is better than near")
	check(reader._off_range(none, Vector2(240.0, 0.0), none) < reader._off_range(none, Vector2(0.0, 240.0), none), "and beside it better than out of the picture under it")
	var round_it: float = reader._off_range(Vector2.DOWN, Vector2(240.0, 0.0), none)
	reader.side = -1.0
	check(absf(round_it - reader._off_range(Vector2.DOWN, Vector2(240.0, 0.0), none)) > 1.0, "it goes round one way, then the other")


func test_the_counts_add_up() -> void:
	var tally := Tally.new()
	tally.begin(&"one", 1, &"lance", 1, 100.0)
	var first: int = tally.attack(0, "A")
	var second: int = tally.attack(0, "A")
	for at in 60:
		tally.tick(0, 0.1, at < 6)
		tally.seat_tick(0, 0.1, 0, PackedInt32Array([first]) if at < 15 else PackedInt32Array(), 1.0 if at == 0 else 0.0)
	check_equal(second, first + 1, "attacks are numbered")
	tally.gap(0, 2.0)
	tally.wound(0, "C", 0.5)
	check_equal(tally.record["attacks"]["C"], {"made": 0, "reached": 0, "winds": [0.5]}, "a wind-up told before its attack is kept")
	tally.record["attacks"].erase("C")
	tally.shot(0, &"hit", 3)
	tally.shot(0, &"front")
	var phase: Dictionary = tally.phase(0)
	_near(phase["quiet"], 4.5, 0.01, "quiet for 45 of 60 ticks")
	_near(phase["longest"], 4.5, 0.01, "all at once")
	_near(phase["open"], 0.6, 0.01, "open for the first")
	check_equal(tally.record["attacks"]["A"]["reached"], 1, "one of the two attacks reached them, once")
	check_equal(tally.name_of(second), "A", "an attack by its number")
	check_equal(tally.name_of(-1), "", "and none")
	tally.struck(true, 5.0, "A (burst lob)")
	tally.struck(true, 12.0, "A (shot bolt)")
	tally.struck(true, 14.0, "A (shot bolt)")
	var quiet: Dictionary = JSON.parse_string(JSON.stringify(tally.record))
	var loud := Tally.new()
	loud.begin(&"two", 1, &"lance", 1, 100.0)
	loud.attack(0, "B")
	loud.tick(0, 1.0, false)
	loud.seat_tick(0, 1.0, 0, PackedInt32Array([0]), 0.0)
	var lines: PackedStringArray = Tally.tables([loud.record, quiet, quiet] as Array[Dictionary])
	var by: int = lines.find("| one | 1 | A (shot bolt) | 4 | 14 | 14 |")
	check(by > 0 and lines[by + 1] == "| one | 1 | A (burst lob) | 2 | 5 | 5 |", "what struck, the hardest first: %s" % "\n".join(lines))
	check(lines[2].begins_with("| one | 1 | all (0 of 2 fell"), "the quietest boss comes first: %s" % lines[2])
	check(lines[2].contains("| 6 | 75 | 4.5 | 10 | 2.00 |"), "seconds a fight, its quiet share, the longest: %s" % lines[2])
	check(lines[2].ends_with("| 75 | 0 | 25 | 0 | 0 | 0 |"), "and where the shots ended: %s" % lines[2])
	check(lines.has("| one | 1 | A | 4 | 50 | 0.00 |"), "an attack's row sums the fights")


func test_a_hit_is_told_by_what_strikes() -> void:
	var profile := HitProfile.new()
	check_equal(HitSizes.kind_of(profile, 5.0), "small shot", "a narrow shot")
	check_equal(HitSizes.kind_of(profile, HitSizes.BIG), "big shot", "one as wide as a wizard")
	for kind: Array in [[&"ray", "beam"], [&"swing", "melee"], [&"burst", "burst"]]:
		profile.kind = kind[0]
		check_equal(HitSizes.kind_of(profile, 20.0), kind[1], "a %s" % kind[0])


func test_hits_are_shares_of_a_wizards_health() -> void:
	var wizard := (load("res://content/wizard/base/wizard.tscn") as PackedScene).instantiate() as Actor
	check_equal((wizard.get_node("Health") as Health).max_health, HitSizes.HEALTH, "a wizard's health")
	wizard.free()
