extends "res://tests/support/suite.gd"
## The great rune circle (hub awakening HA3, docs/milestones/hub-awakening.md, "The great rune
## circle"; content/props/rune_circle): the hub's run starter, a circle of runes cut into the floor
## that nobody bumps into. Asleep at first (a dark carving), a void hit wakes it (`unlit`: a portal
## of light, its runes turning); the hub's rules light it (`HubRules.LIT`) while every wizard stands
## in it, from asleep or awake, and put it back to `unlit` (never to sleep) as one steps out; asleep
## and unfilled it is left alone. Its looks: the waking played on the way in from asleep (the runes'
## sweep, three frames each, and its cue), lit with its cue and no column of light (the owner,
## 2026-12-04: the party turns to beams of light as it departs instead, Feel's DepartureRise), the
## layers that turn running on across the change.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const CIRCLE: PropBase = preload("res://content/props/rune_circle/rune_circle.tres")
## Its pictures.
const GLYPHS: Texture2D = preload("res://content/props/rune_circle/glyphs@2x.png")
const RUNES: Texture2D = preload("res://content/props/rune_circle/runes@2x.png")
const DISC: Texture2D = preload("res://content/props/rune_circle/disc@2x.png")
const WAKE_GLYPHS: Texture2D = preload("res://content/props/rune_circle/wake_glyphs@2x.png")
const WAKE_RUNES: Texture2D = preload("res://content/props/rune_circle/wake_runes@2x.png")
const WAKE_DISC: Texture2D = preload("res://content/props/rune_circle/wake_disc@2x.png")

## The circle's art: its size and middle in art pixels, the six glyphs' radius and colours (the
## palette's shadow, base and light shades, from the north clockwise: tools/rune_circle_art.py).
const SIZE: int = 272
const GLYPH_AT: float = 114.0
const GLYPH_COLOURS: Array[StringName] = [&"fire", &"spark", &"arc", &"ice", &"mana", &"void"]

var _world: Fixture
var _cues: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_cues.clear()
	_world.bus.cue_shown.connect(func(_caster: int, cue: StringName, _at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void: _cues.append(cue))


func after_each() -> void:
	_world.free_all()


func _circle(at: Vector2 = Vector2(200, 200)) -> Actor:
	return _world.add(PropBody.make(CIRCLE), at)


func _look(body: Actor) -> PropLook:
	return body.get_node("PropLook") as PropLook


## The look's nodes in `group`, still in the tree.
func _in_group(body: Actor, group: StringName) -> int:
	var count: int = 0
	for node in _look(body).get_children():
		if node.is_in_group(group) and not node.is_queued_for_deletion():
			count += 1
	return count


## The textures the look shows now, layer by layer (the body's first).
func _shown(body: Actor) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	for layer in _look(body).shown.layers:
		found.append(layer.texture)
	return found


## Count the circle's hub: `inside` of `wizards` stand in its area (plain nodes as wizards: the
## rules read only where each stands).
func _count(rules: HubRules, contents: RoomContents, body: Actor, inside: int, wizards: int) -> void:
	var party: Array[Node2D] = []
	for i in wizards:
		var wizard := Node2D.new()
		wizard.position = body.position + (Vector2(-20.0 + 10.0 * i, 0.0) if i < inside else Vector2(0.0, 200.0))
		party.append(wizard)
	rules.count(true, party, contents, _world.bus)
	for wizard in party:
		wizard.free()


func _contents(bodies: Array[Node]) -> RoomContents:
	var contents := RoomContents.new()
	contents.bodies = bodies
	return contents


func test_it_is_sound() -> void:
	check_equal(CIRCLE.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(CIRCLE.look_problems(), PackedStringArray(), "its looks")
	check_equal(CIRCLE.role, HubRules.ROLE_RUN_START, "the hub's run starter")
	check_equal(CIRCLE.states.list[0].state_id, HubRules.ASLEEP, "it starts asleep")
	check_equal(CIRCLE.area_rect(), Rect2(-48, -48, 96, 96), "the stone's area: 96 x 96 round its feet")


func test_it_is_walked_onto_and_lies_on_the_floor() -> void:
	var body: Actor = _circle()
	check(body.is_still(), "it stands still, never stepped")
	check(not body.footprint.solid, "nobody bumps into it")
	check(body.health.invincible, "invincible")
	check(body.hurtbox.is_on(), "a hit lands on it (so void can wake it, and it always answers)")
	check_equal((body.get_node("Sprite") as Sprite2D).z_index, RoomBase.FLOOR_Z, "its carving on the floor")
	check_equal(_in_group(body, LightSpot.GROUP) + _in_group(body, MoteSource.GROUP), 0, "asleep: no light, no motes")
	for state in CIRCLE.states.list:
		check(not state.blocks, "%s: walked onto" % state.state_id)
		check(state.hittable, "%s: a hit lands on it" % state.state_id)
		check(CIRCLE.look_of(state.state_id).flare != null, "%s: and its look answers it" % state.state_id)


func test_a_void_hit_wakes_it_and_nothing_else_does() -> void:
	var body: Actor = _circle()
	check_equal(_world.shoot(body, &"").slice(0, 1), [&""] as Array[StringName], "a plain hit lands")
	check_equal(_world.shoot(body, &"fire").slice(0, 1), [&"fire"] as Array[StringName], "a fire hit lands")
	check_equal(body.state_triggers.state_id(), HubRules.ASLEEP, "neither wakes it")
	check_equal(_cues, [] as Array[StringName], "nor plays anything")
	check_equal(_world.shoot(body, &"void").slice(0, 1), [&"void"] as Array[StringName], "a void hit lands")
	check_equal(body.state_triggers.state_id(), HubRules.UNLIT, "and wakes it")
	check_equal(_cues, [&"circle_wake"] as Array[StringName], "its waking chord")
	check(body.hurtbox.is_on() and not body.footprint.solid, "awake: walked through, still hit")


## The owner (2026-12-03): the circle always reacts. Awake or lit, a hit of any element changes no
## state; its look flares (a ring of light running out, whole pixels, ending clear on its last frame
## where the look at rest is), again from its start on the next hit, and Feel's flash and squash
## leave the carving alone. Asleep, a hit that does not wake it stirs it (its dim flare).
func test_a_hit_on_it_awake_flares_and_changes_no_state() -> void:
	var body: Actor = _circle()
	check_equal(_world.shoot(body, &"fire").slice(0, 1), [&"fire"] as Array[StringName], "a fire hit asleep")
	check_equal(body.state_triggers.state_id(), HubRules.ASLEEP, "still asleep")
	var flare := _look(body).get_node_or_null("Flare") as Sprite2D
	check(flare != null and flare.visible and flare.texture == CIRCLE.look_of(HubRules.ASLEEP).flare.texture, "its dim stir")
	for state: StringName in [HubRules.UNLIT, HubRules.LIT]:
		body.state_triggers.enter(state)
		_look(body)._process(_waking().settle_seconds() + 0.01)
		_look(body)._process(1.0)
		var cues: int = _cues.size()
		for element: StringName in [&"", &"fire", &"void", &"frost"]:
			check_equal(_world.shoot(body, element).slice(0, 1), [element] as Array[StringName], "%s: a %s hit lands" % [state, element])
			check_equal(body.state_triggers.state_id(), state, "%s: a %s hit changes no state" % [state, element])
		check_equal(_cues.size(), cues, "%s: and plays no state's cue" % state)
		flare = _look(body).get_node_or_null("Flare") as Sprite2D
		var layer: PropLayer = CIRCLE.look_of(state).flare
		check(flare != null and flare.visible and flare.texture == layer.texture, "%s: its flare plays" % state)
		check_equal(flare.frame, 0, "%s: from its first frame" % state)
		check((body.get_node("Sprite") as Sprite2D).get_meta(PropLook.OWN_HIT, false), "%s: Feel leaves the carving alone" % state)
		var seen: Array[int] = []
		for i in layer.frames + 2:
			_look(body)._process(1.0 / layer.fps)
			if flare.visible:
				seen.append(flare.frame)
		check(seen.size() >= 3, "%s: at least three frames (%s)" % [state, seen])
		check(not flare.visible, "%s: then gone, the look at rest" % state)
	var last: Image = layer_last_frame(CIRCLE.look_of(HubRules.UNLIT).flare)
	check(last.is_invisible(), "its last frame is clear: it ends where the look at rest is")


## The last frame of `layer`'s strip.
func layer_last_frame(layer: PropLayer) -> Image:
	var strip: Image = layer.texture.get_image()
	var w: int = strip.get_width() / layer.frames
	return strip.get_region(Rect2i(strip.get_width() - w, 0, w, strip.get_height()))


## Woken, it plays its waking (the passage from asleep), then rests awake with its light and motes;
## lit, its cue plays and no column of light rises (the owner, 2026-12-04); out, it rests awake at once.
func test_its_looks_play_the_way_in() -> void:
	var body: Actor = _circle()
	check(body.state_triggers.enter(HubRules.UNLIT), "woken")
	check_equal(_shown(body)[1], WAKE_GLYPHS, "the waking plays first")
	check_equal(_cues, [&"circle_wake"] as Array[StringName], "with its cue")
	check(_look(body).is_processing(), "and runs")
	_look(body)._process(_waking().settle_seconds() + 0.01)
	check_equal(_shown(body)[1], GLYPHS, "then it rests awake")
	check_equal(_in_group(body, LightSpot.GROUP), 1, "its light")
	check_equal(_in_group(body, MoteSource.GROUP), 1, "its motes rising")
	check_equal(_cues.size(), 1, "no other cue")
	check(body.state_triggers.enter(HubRules.LIT), "lit")
	check_equal(_cues.back(), &"stone_lit", "its lit cue")
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.LIT), "the lit look at once")
	check_equal(_shown(body).size(), CIRCLE.look_of(HubRules.LIT).layers.size(), "its layers only")
	check(body.state_triggers.enter(HubRules.UNLIT), "out")
	check(CIRCLE.look_of(HubRules.UNLIT).passage_from(HubRules.LIT) == null, "nothing to sink on the way out")
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.UNLIT), "it rests awake")
	check_equal(_cues.size(), 2, "with no cue")


## No column of light (the owner, 2026-12-04): none of its looks is taller than the circle itself.
func test_no_look_raises_a_column() -> void:
	for look: PropStateLook in CIRCLE.looks:
		var all: Array[PropStateLook] = [look]
		for passage: Resource in look.passages:
			all.append(passage as PropStateLook)
		for each: PropStateLook in all:
			for layer: PropLayer in each.layers:
				var h: int = layer.texture.get_height()
				check(h <= SIZE, "%s: a layer %d px tall, no taller than the circle" % [look.state_id, h])


## A party walking in before the awakening: lit straight from asleep, it wakes on the way (the
## waking and its chord), then the lit look with its own cue.
func test_lit_straight_from_asleep_wakes_on_the_way() -> void:
	var body: Actor = _circle()
	check(body.state_triggers.enter(HubRules.LIT), "lit while asleep")
	check_equal(_shown(body)[1], WAKE_GLYPHS, "the waking plays first")
	check_equal(_cues, [&"circle_wake"] as Array[StringName], "its chord")
	_look(body)._process(_waking().settle_seconds() + 0.01)
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.LIT), "then the lit look")
	check_equal(_cues, [&"circle_wake", &"stone_lit"] as Array[StringName], "and the lit cue")


## The turning runes run on across a change of state (Smooth): lit from awake, the tiny runes go on
## from the frame they were on, faster, never back to their first.
func test_its_turning_runs_on_across_a_change() -> void:
	var body: Actor = _circle()
	body.state_triggers.enter(HubRules.UNLIT)
	_look(body)._process(_waking().settle_seconds() + 0.01)
	# The tiny runes: the layer whose picture is theirs, in both looks.
	var at: int = _layer_of(CIRCLE.look_of(HubRules.UNLIT), RUNES)
	check_equal(at, _layer_of(CIRCLE.look_of(HubRules.LIT), RUNES), "at the same place in both looks")
	var slow: PropLayer = CIRCLE.look_of(HubRules.UNLIT).layers[at]
	var fast: PropLayer = CIRCLE.look_of(HubRules.LIT).layers[at]
	check(fast.fps > slow.fps, "turning faster lit")
	_look(body)._process(5.5 / slow.fps)
	var runes := _look(body).get_node("Layer%d" % at) as Sprite2D
	var before: int = runes.frame
	check(before > 0, "turned some way: frame %d" % before)
	body.state_triggers.enter(HubRules.LIT)
	runes = _look(body).get_node("Layer%d" % at) as Sprite2D
	check_equal(runes.frame, before, "the same frame as it lights")
	_look(body)._process(1.0 / fast.fps + 0.001)
	check_equal(runes.frame, fast.frame_at(float(before + 1) / fast.fps), "and on from there")


## A snapshot given back mid-waking: the look of its state at rest at once, the waking dropped, no
## cue of its own, and nothing left to play its way in later.
func test_a_snapshot_shows_its_state_at_rest() -> void:
	var body: Actor = _circle()
	body.state_triggers.enter(HubRules.LIT)
	check_equal(_shown(body)[1], WAKE_GLYPHS, "waking on the way")
	_look(body).sync()
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.LIT), "the lit look at once, no waking")
	_look(body)._process(_waking().settle_seconds() + 1.0)
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.LIT), "and it stays")
	check_equal(_cues, [&"circle_wake"] as Array[StringName], "no cue for the state given back, then or later")


## A state entered while a passage plays waits for its end (PropLook, "the way in"): lit, out and lit
## again during the waking show the lit look once it ends, with the lit cue once.
func test_a_change_during_the_waking_waits_for_it() -> void:
	var body: Actor = _circle()
	body.state_triggers.enter(HubRules.LIT)
	body.state_triggers.enter(HubRules.UNLIT)
	body.state_triggers.enter(HubRules.LIT)
	check_equal(_shown(body)[1], WAKE_GLYPHS, "the waking plays on")
	check_equal(_cues, [&"circle_wake"] as Array[StringName], "its chord once")
	_look(body)._process(_waking().settle_seconds() + 0.01)
	check_equal(_look(body).shown, CIRCLE.look_of(HubRules.LIT), "then the state the body is in")
	check_equal(_cues, [&"circle_wake", &"stone_lit"] as Array[StringName], "and its cue, once")


## The waking: the passage from asleep.
func _waking() -> PropStateLook:
	return CIRCLE.look_of(HubRules.UNLIT).passage_from(HubRules.ASLEEP)


## The place of the layer showing `texture` in `look` (-1: none).
func _layer_of(look: PropStateLook, texture: Texture2D) -> int:
	for i in look.layers.size():
		if look.layers[i].texture == texture:
			return i
	return -1


## The hub's rules (`HubRules.ASLEEP`): an asleep circle nobody fills stays asleep; with every wizard
## in it is lit, from asleep and from awake; lit and left, it goes to `unlit`, never back to sleep.
func test_the_hubs_rules_wake_it_only_to_light_it() -> void:
	for wizards: int in [1, 2, 4]:
		var body: Actor = _circle()
		var contents := _contents([body] as Array[Node])
		var rules := HubRules.new()
		_count(rules, contents, body, 0, wizards)
		check_equal(body.state_triggers.state_id(), HubRules.ASLEEP, "%d: nobody in, asleep" % wizards)
		if wizards > 1:
			_count(rules, contents, body, wizards - 1, wizards)
			check_equal(body.state_triggers.state_id(), HubRules.ASLEEP, "%d: all but one in, still asleep" % wizards)
		_count(rules, contents, body, wizards, wizards)
		check(rules.is_lit(), "%d: everyone in: lit" % wizards)
		check_equal(body.state_triggers.state_id(), HubRules.LIT, "%d: lit from asleep" % wizards)
		_count(rules, contents, body, wizards - 1, wizards)
		check_equal(body.state_triggers.state_id(), HubRules.UNLIT, "%d: one out: awake, not asleep" % wizards)
		_count(rules, contents, body, wizards, wizards)
		check_equal(body.state_triggers.state_id(), HubRules.LIT, "%d: lit from awake" % wizards)
		_world.actors.erase(body)
		body.free()


## A run starter with no `asleep` state (the stone it replaced) is asked as before: `unlit` from the
## first count, `lit` with everyone on it.
func test_a_run_starter_with_no_sleep_is_asked_as_before() -> void:
	var data: PropBase = CIRCLE.duplicate()
	var states := PropStates.new()
	states.list = [CIRCLE.states.list[2], CIRCLE.states.list[1]]
	data.states = states
	var lit_look: PropStateLook = CIRCLE.look_of(HubRules.LIT)
	data.looks = [lit_look, CIRCLE.look_of(HubRules.UNLIT)]
	var body: Actor = _world.add(PropBody.make(data), Vector2(200, 200))
	check_equal(body.state_triggers.state_id(), HubRules.LIT, "it starts in its first state")
	var rules := HubRules.new()
	var contents := _contents([body] as Array[Node])
	_count(rules, contents, body, 0, 1)
	check_equal(body.state_triggers.state_id(), HubRules.UNLIT, "put out at the first count")
	_count(rules, contents, body, 1, 1)
	check_equal(body.state_triggers.state_id(), HubRules.LIT, "lit with everyone on it")


## Smooth (docs/STYLE.md): in the waking each glyph lights in three frames, one shade more a frame
## (dim, half, full), in a sweep from the north round both sides to the south.
func test_its_glyphs_light_in_a_sweep_three_frames_each() -> void:
	var strip: Image = WAKE_GLYPHS.get_image()
	var frames: int = strip.get_width() / SIZE
	var starts: Array[int] = []
	for k in 6:
		var at := Vector2(SIZE * 0.5, SIZE * 0.5) + Vector2.UP.rotated(deg_to_rad(60.0 * k)) * GLYPH_AT
		var counts: Array[int] = []
		for f in frames:
			counts.append(_colours_near(strip, f * SIZE, at, 9.0).size())
		var start: int = counts.find(1)
		starts.append(start)
		check(start > 0, "glyph %d: dark at first" % k)
		check_equal(counts.slice(start - 1, start + 3), [0, 1, 2, 3], "glyph %d: three steps, a frame each" % k)
		check_equal(counts.back(), 3, "glyph %d: lit at the end" % k)
		var colours: Array = _colours_near(strip, (frames - 1) * SIZE, at, 9.0).keys()
		for c: Color in colours:
			check(_html(Palette.MATERIALS[GLYPH_COLOURS[k]]).has(c.to_html(false)), "glyph %d: in its colour, %s" % [k, c.to_html(false)])
	check(starts[0] < starts[1] and starts[1] < starts[2] and starts[2] < starts[3], "from the north round to the south: %s" % [starts])
	check_equal([starts[1], starts[2]], [starts[5], starts[4]], "both sides at once")


## The waking's last frame is the first of the look awake (Smooth: each stage ends where the next
## begins), for the glyphs, the tiny runes and the disc.
func test_the_waking_ends_where_the_awake_look_begins() -> void:
	var pairs: Dictionary[String, Array] = {"glyphs": [WAKE_GLYPHS, GLYPHS], "runes": [WAKE_RUNES, RUNES], "disc": [WAKE_DISC, DISC]}
	for name: String in pairs:
		var wake: Image = (pairs[name][0] as Texture2D).get_image()
		var rest: Image = (pairs[name][1] as Texture2D).get_image()
		var last: Image = wake.get_region(Rect2i(wake.get_width() - SIZE, 0, SIZE, SIZE))
		var first: Image = rest.get_region(Rect2i(0, 0, SIZE, SIZE))
		check(last.get_data() == first.get_data(), "%s: the waking ends on its first frame awake" % name)


## The colours of the opaque pixels within `radius` of `at` in the frame at `ox`.
func _colours_near(strip: Image, ox: int, at: Vector2, radius: float) -> Dictionary:
	var found: Dictionary = {}
	for y in range(int(at.y - radius), int(at.y + radius) + 1):
		for x in range(int(at.x - radius), int(at.x + radius) + 1):
			if Vector2(x + 0.5, y + 0.5).distance_to(at) > radius:
				continue
			var c: Color = strip.get_pixel(ox + x, y)
			if c.a > 0.5:
				found[Color(c.r, c.g, c.b, 1.0)] = true
	return found


func _html(colours: Array) -> PackedStringArray:
	var found := PackedStringArray()
	for c: Color in colours:
		found.append(c.to_html(false))
	return found
