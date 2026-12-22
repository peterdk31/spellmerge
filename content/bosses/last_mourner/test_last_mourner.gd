extends "res://tests/support/suite.gd"
## The Last Mourner (docs/milestones/graveyard.md): the graveyard's boss, a broken staff's pieces
## floating in a shroud of light (the owner's pick D, 2026-12-22). So far its body and look (GY9): its
## data is sound, the registry finds it, it stands in no run yet, it is as tall as planned, and its
## shroud's shader hears everything its body tells it.
##
## This test is the Last Mourner's own: deleting its folder deletes it (decision 28).
const MOURNER: EnemyBase = preload("res://content/bosses/last_mourner/last_mourner.tres")
## Its attacks' warnings: how long each winds up, in seconds.
const WARNINGS: Dictionary[StringName, float] = {
	&"mourner_knell": 0.4, &"mourner_wheel": 0.8, &"mourner_lament": 0.6, &"mourner_breath": 0.8, &"mourner_threads": 0.8,
	&"mourner_lights": 1.2, &"mourner_sheet": 0.9, &"mourner_toll": 0.8, &"mourner_wreath": 0.8, &"mourner_seeds": 0.9,
}
const SHROUD: Shader = preload("res://content/bosses/last_mourner/shroud.gdshader")
## How tall it is drawn, from its foot to its hood, and how far that may be out (px).
const TALL: float = 88.0
const TALL_WITHIN: float = 6.0


func test_it_is_sound() -> void:
	check_equal(MOURNER.problems(), PackedStringArray(), "its data")
	check_equal(MOURNER.id, &"last_mourner", "its id is its folder's")
	check(MOURNER.boss and MOURNER.stagger == &"boss", "a boss, with a boss's stagger")
	check(root.get_node("Registry").call("get_resource", &"bosses", &"last_mourner") == MOURNER, "the registry finds it")
	check(MOURNER.biomes.is_empty(), "in no run until its fight is made")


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
