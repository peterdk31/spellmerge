extends "res://tests/support/suite.gd"
## What a guide says (hub awakening HA-N; core/base/guide_lines.gd, `StoryValidator.check_guide`): every
## line within the speech limit and one line each, at least one intro line, at most a stir line a pulse
## before the last; the Runekeeper's lines through the story validator, as the registry checks them.

const RegistryScript := preload("res://core/registry/registry.gd")
const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")
const FILE: String = "res://content/story/test.tres"


func _rules(problems: Array[Dictionary]) -> Array[String]:
	var rules: Array[String] = []
	for problem in problems:
		rules.append(problem["rule"])
	return rules


func _lines(stirs: Array[String], intro: Array[String]) -> GuideLines:
	var lines := GuideLines.new()
	lines.stirs = stirs
	lines.intro = intro
	return lines


func test_the_runekeepers_lines_pass_the_story_validator() -> void:
	check(KEEPER.role == PropBase.ROLE_GUIDE and KEEPER.lines != null, "the Runekeeper is a guide with lines")
	if KEEPER.lines == null:
		return
	check_equal(KEEPER.lines.problems(KEEPER.lines.resource_path), PackedStringArray(), "its lines are fine")
	check_equal(KEEPER.lines.stirs.size(), StoryValidator.MAX_STIRS, "a stir line for each pulse before the last")
	check(not KEEPER.lines.intro.is_empty(), "an intro")
	for line: String in KEEPER.lines.stirs + KEEPER.lines.intro:
		check(line.length() <= StoryValidator.MAX_SPEECH_CHARS, "within %d characters: %s" % [StoryValidator.MAX_SPEECH_CHARS, line])


func test_the_registry_checks_every_guides_lines() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var mine: Array[String] = []
	for problem: Dictionary in registry.validate_story():
		if String(problem["file"]).begins_with("res://content/story/") or String(problem["file"]).begins_with("res://content/props/"):
			mine.append(StoryValidator.format(problem))
	check_equal(mine, [] as Array[String], "no guide's line has a problem")


func test_each_kind_of_mistake_is_named() -> void:
	check_equal(StoryValidator.check_guide(FILE, _lines(["Mm."] as Array[String], ["Hello."] as Array[String])), [] as Array[Dictionary], "short lines: fine")
	check_equal(_rules(StoryValidator.check_guide(FILE, null)), ["missing-lines"] as Array[String], "a guide with no lines")
	check_equal(_rules(StoryValidator.check_guide(FILE, _lines([] as Array[String], [] as Array[String]))), ["no-intro"] as Array[String], "no intro")
	check_equal(_rules(StoryValidator.check_guide(FILE, _lines(["A.", "B.", "C."] as Array[String], ["Hi."] as Array[String]))), ["too-many-lines"] as Array[String], "three stir lines")
	var long: String = "x".repeat(StoryValidator.MAX_SPEECH_CHARS + 1)
	var problems: Array[Dictionary] = StoryValidator.check_guide(FILE, _lines([] as Array[String], ["Fine.", long] as Array[String]))
	check_equal(_rules(problems), ["speech-too-long"] as Array[String], "a line one character too long")
	check(not problems.is_empty() and problems[0]["field"] == "intro[1]", "named by its number")
	check_equal(_rules(StoryValidator.check_guide(FILE, _lines(["  "] as Array[String], ["Hi."] as Array[String]))), ["empty-text"] as Array[String], "an empty stir line")
	check_equal(_rules(StoryValidator.check_guide(FILE, _lines([] as Array[String], ["Two\nlines."] as Array[String]))), ["text-not-a-line"] as Array[String], "a line break")
	check_equal("x".repeat(StoryValidator.MAX_SPEECH_CHARS).length(), 60, "the limit is 60")


func test_a_stir_line_by_its_pulse() -> void:
	var lines := _lines(["One.", "Two."] as Array[String], ["Hi."] as Array[String])
	check_equal([lines.stir_of(0), lines.stir_of(1), lines.stir_of(2), lines.stir_of(3)], ["", "One.", "Two.", ""], "pulse 1 and 2 have theirs, no other")


func test_talking_frames_are_checked_as_a_loop_among_the_bodies() -> void:
	var awake: PropStateLook = KEEPER.look_of(&"awake")
	check(awake != null and awake.talk != null and awake.talk_cue == &"guide_talk", "the Runekeeper talks awake, mumbling")
	check_equal(KEEPER.look_problems(), PackedStringArray(), "its looks are fine")
	var look := PropStateLook.new()
	look.layers = [awake.layers[0]] as Array[PropLayer]
	var once := PropLayer.new()
	once.texture = awake.talk.texture
	once.frames = awake.talk.frames
	once.fps = 8.0
	once.loop_from = once.frames - 1
	look.talk = once
	var found: PackedStringArray = look.problems("test")
	check(found.size() == 1 and found[0].contains("loops"), "a strip played once is no talk: %s" % [found])
