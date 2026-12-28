extends "res://tests/support/suite.gd"
## What an element sounds in a hit and on the bodies that have its status (`element_sounds.gd`): a fire
## bolt lands as fire, a burning body burns aloud, and a crowd of either stays one sound. On the game's
## own cards, with silent streams (`SoundRegistry`).

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FeelSoundsSuite := preload("res://tests/gameplay/feel/test_feel_sounds.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const ElementSoundsScript := preload("res://gameplay/feel/element_sounds.gd")
const CardSoundsScript := preload("res://gameplay/feel/card_sounds.gd")
const CrowdLoopsScript := preload("res://gameplay/feel/crowd_loops.gd")
const HOLDER: int = ElementSoundsScript.HOLDER

var fx: Fixture
var reg: FeelSoundsSuite.SoundRegistry
var feel: FeelScript
var sounds: ElementSoundsScript


func before_each() -> void:
	reg = FeelSoundsSuite.SoundRegistry.new()
	reg.base = RegistryScript.new()
	reg.base.scan()
	own(reg.base)
	own(reg)
	for id: StringName in [&"bolt_hit", &"fire_hit", &"frost_hit", &"storm_hit", &"fire_hum", &"frost_hum", &"storm_hum", &"void_hum", &"fire_chime", &"frost_chime"]:
		reg.known[id] = true
	fx = Fixture.new(root, 1)
	feel = fx.with_feel() as FeelScript
	feel.registry = reg
	fx.audio.registry = reg
	sounds = ElementSoundsScript.new()
	sounds.audio = fx.audio
	sounds.held = HeldSoundsScript.new()
	sounds.held.audio = fx.audio
	sounds.cards.registry = reg


func after_each() -> void:
	fx.free_all()


## A frame with `places` burning, in the picture round `middle`.
func _burn(places: Array[Vector2], middle: Vector2 = Vector2.ZERO, delta: float = 0.016) -> int:
	sounds.begin_bodies()
	for place in places:
		sounds.afflicted(&"fire", place)
	return sounds.end_bodies(delta, middle)


func test_as_many_bodies_are_counted_as_feel_shows_statuses_on() -> void:
	check_equal(CrowdLoopsScript.MOST_THINGS, FeelScript.STATUS_SLOTS, "one past them shows no status, and hums none")


func test_every_element_that_casts_a_sound_hits_with_one_and_hums_its_status() -> void:
	for card: Resource in reg.get_all(&"spells"):
		var element := card as ElementBase
		if element == null or element.cast_hint == &"":
			continue
		check_equal(element.hit_hint != &"", not element.heals, "%s is heard in its hits, unless it heals" % element.id)
		check_equal(element.status_hum != &"", element.status_id != &"", "%s: a loop just when it has a status" % element.id)
		for id: StringName in [element.hit_hint, element.status_hum]:
			check(id == &"" or reg.base.get_sound(id) != null, "%s: the sound %s exists" % [element.id, id])


func test_a_fire_bolts_hit_sounds_the_bolt_and_fire_through_the_game() -> void:
	var wizard: Actor = fx.wizard(1, Vector2.ZERO, null, null, [[&"fire", &"bolt"], [], [], []])
	var imp: Actor = fx.imp(Vector2(60, 0))
	var profile := HitProfile.new()
	profile.damage = 1.0
	profile.card = &"bolt"
	profile.element_id = &"fire"
	profile.element_ids = [&"fire"] as Array[StringName]
	var table: HitTable = feel.projectiles.hit_table
	table.write_damage(wizard.id, imp, imp.id, imp.global_position, 1.0, &"shot", -1, profile.card, Color.WHITE, profile.element_ids)
	feel._job_hits.read_rows(table)
	check_equal(fx.audio.voices.voices_of(&"bolt_hit"), 1, "the bolt's own hit")
	check_equal(fx.audio.voices.voices_of(&"fire_hit"), 1, "and fire's voice over it")


func test_combat_tells_the_elements_of_the_hits_it_deals() -> void:
	var wizard: Actor = fx.wizard(1, Vector2.ZERO, null, null, [[&"fire", &"frost", &"bolt"], [], [], []])
	fx.imp(Vector2(60, 0))
	var seen: Array = []
	fx.bus.damage_dealt.connect(func(_by: int, _target: Node, _amount: float, _at: Vector2) -> void:
		var table: HitTable = feel.projectiles.hit_table
		if table.told >= 0:
			seen.append(table.elements[table.told]))
	fx.spells.call(&"cast_staff", wizard.id, 0, Vector2(20, 0), Vector2.RIGHT, 1000.0)
	for i in 60:
		fx.projectiles.call(&"step", 1.0 / 60.0)
		if not seen.is_empty():
			break
	check(not seen.is_empty(), "the bolt hit")
	if not seen.is_empty():
		check_equal(seen[0], [&"fire", &"frost"], "in its elements, in order")


func test_many_hits_in_an_element_are_a_few_sounds() -> void:
	for i in 20:
		sounds.hit([&"fire"], Vector2(i, 0), 1.0 + 0.001 * i)
	check_equal(fx.audio.voices.started, 1, "twenty at once are one")
	check_equal(sounds.hit([&"fire"], Vector2.ZERO, 1.0 + ElementSoundsScript.HIT_EVERY + 0.001), 1, "the next a moment later")
	check_equal(sounds.hit([&"fire"], Vector2.ZERO, 0.0), 1, "a clock that started again holds nothing back")
	check_equal(sounds.hit([&"fire", &"frost", &"storm"], Vector2.ZERO, 9.0), ElementSoundsScript.MOST_HIT_VOICES, "a hit of many elements sounds the first ones")
	check_equal(sounds.hit([&"bigger", &"oil"], Vector2.ZERO, 12.0), 0, "a card with no voice in a hit is silent")


func test_a_burning_crowd_is_one_fire_a_little_louder() -> void:
	check_equal(_burn([Vector2(100, 0)]), 1, "one body burns aloud")
	var one: float = sounds.held.volume_of(HOLDER, &"fire_hum")
	var crowd: Array[Vector2] = []
	for i in 20:
		crowd.append(Vector2(100 + i, 0))
	check_equal(_burn(crowd), 1, "twenty are one loop")
	check_equal(sounds.held.count, 1, "held once")
	var many: float = sounds.held.volume_of(HOLDER, &"fire_hum")
	check(many > one and many <= one + CrowdLoopsScript.CROWD_MOST + 0.01, "a little louder (%s, %s)" % [one, many])


func test_the_fire_is_heard_from_the_bodies_near_the_middle_of_the_picture() -> void:
	_burn([Vector2(100, 0), Vector2(200, 0), Vector2(3000, 0)])
	check_equal(sounds.held.held_at(HOLDER, &"fire_hum"), Vector2(150, 0), "among the near ones, not halfway to a far one")
	_burn([Vector2(200, 0)])
	var at: Vector2 = sounds.held.held_at(HOLDER, &"fire_hum")
	check(at.x > 150.0 and at.x < 160.0, "one put out moves it smoothly, no jump (%s)" % at)


func test_the_fire_ends_with_the_last_that_burns() -> void:
	_burn([Vector2.ZERO])
	check(sounds.held.is_held(HOLDER, &"fire_hum"), "burning")
	for i in 10:
		_burn([])
		fx.audio.step_world(0.1)
	check(not sounds.held.is_held(HOLDER, &"fire_hum"), "out")


func test_only_the_most_common_statuses_are_heard_and_they_do_not_take_turns() -> void:
	var told: Callable = func(counts: Dictionary) -> int:
		sounds.begin_bodies()
		for element: StringName in counts:
			for i in counts[element] as int:
				sounds.afflicted(element, Vector2(i, 0))
		return sounds.end_bodies(0.016, Vector2.ZERO)
	check_equal(told.call({&"fire": 3, &"frost": 2, &"void": 1}), CrowdLoopsScript.MOST_LOOPS, "at most so many")
	check(not sounds.held.is_held(HOLDER, &"void_hum"), "the rarest is left out")
	told.call({&"fire": 3, &"frost": 1, &"void": 2})
	check(sounds.held.is_held(HOLDER, &"frost_hum") and not sounds.held.is_held(HOLDER, &"void_hum"), "one more body does not take a loop's place")


func test_a_status_nobody_hears_is_silent() -> void:
	fx.audio.ears.heard = func(at: Vector2) -> bool: return at.x < 500.0
	check_equal(_burn([Vector2(900, 0)]), 0, "in a room nobody is in")
	check_equal(_burn([Vector2(100, 0), Vector2(900, 0)]), 1, "the one heard counts")
	check_equal(sounds.held.held_at(HOLDER, &"fire_hum"), Vector2(100, 0), "from where it is")


func test_a_burning_enemy_burns_aloud_in_feel_until_it_is_out() -> void:
	var imp: Actor = fx.imp(Vector2(60, 0))
	feel.combat = fx.combat
	fx.combat.apply_status(-1, imp, &"burn", 0.5, 1.0)
	fx.run_all(2)
	feel.step(0.016)
	check(feel.held_sounds().is_held(HOLDER, &"fire_hum"), "it burns, and is heard")
	for i in 60:
		fx.run_all(1)
		feel.step(1.0 / 60.0)
		fx.audio.step_world(1.0 / 60.0)
	check(not feel.held_sounds().is_held(HOLDER, &"fire_hum"), "and is silent once it is out")


## Every flower bed's element has a chime of its own.
func test_every_bed_has_its_chime() -> void:
	var heard: Array[StringName] = []
	for kind: Resource in reg.get_all(&"cover"):
		for state in (kind as CoverKind).states:
			if state == null or state.lends == &"":
				continue
			var chime: StringName = sounds.cards.sound_of(state.lends, CardSoundsScript.Use.LENT)
			check(chime != &"" and reg.base.get_sound(chime) != null, "%s: %s has a chime" % [kind.get("id"), state.lends])
			if not heard.has(chime):
				heard.append(chime)
	check_equal(heard.size(), 3, "three beds, three chimes: %s" % [heard])


## A spray through a bed is one chime, and two beds in a row are two.
func test_a_spray_through_a_bed_chimes_once() -> void:
	check(sounds.lent(&"fire", Vector2.ZERO, 1.0), "the first shot")
	check(not sounds.lent(&"fire", Vector2.ZERO, 1.05), "not the next, close behind")
	check(sounds.lent(&"frost", Vector2.ZERO, 1.05), "another bed's at once")
	check(sounds.lent(&"fire", Vector2.ZERO, 1.01 + ElementSoundsScript.LENT_EVERY), "and fire's again after a while")
	check_equal(fx.audio.voices.voices_of(&"fire_chime"), 2, "two of fire's")
	check(not sounds.lent(&"void", Vector2.ZERO, 2.0), "an element no bed lends has none")


func test_feel_hears_a_shot_take_an_element() -> void:
	fx.bus.element_lent.emit(&"frost", Vector2.ZERO)
	check_equal(fx.audio.voices.voices_of(&"frost_chime"), 1, "its chime")
