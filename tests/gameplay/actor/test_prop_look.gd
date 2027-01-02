extends "res://tests/support/suite.gd"
## A prop's look (props W7, docs/milestones/props.md, "W7: the look"): `PropLook` on the shared
## prop body shows the look of the state it is in (`PropBase.looks`, `PropStateLook`, `PropLayer`):
## the body's own `Sprite` as its first layer, its other layers, a node giving off each of their
## `MoteSource`s (a mask reading its layer), a light spot, and its cue as a state is entered. The
## exploding barrel (content/props/exploding_barrel, its art by tools/prop_art.py) idle, lit and broken; a snapshot giving a state back; an animated layer;
## Feel's source motes reading a prop's sources; the looks' problems.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SourceMotesScript := preload("res://gameplay/feel/source_motes.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const PropFireScript := preload("res://gameplay/actor/prop_fire.gd")
const EXPLODING_BARREL: PropBase = preload("res://content/props/exploding_barrel/exploding_barrel.tres")
const ART: String = "res://content/props/exploding_barrel/%s@2x.svg"

var _world: Fixture
## [caster, cue] of every `cue_shown`.
var _cues: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_cap(512)
	_cues.clear()
	_world.bus.cue_shown.connect(func(caster: int, cue: StringName, _at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void: _cues.append([caster, cue]))


func after_each() -> void:
	_world.free_all()


func _barrel(data: PropBase = EXPLODING_BARREL, at: Vector2 = Vector2(200, 200)) -> Actor:
	return _world.add(PropBody.make(data), at)


func _look(body: Actor) -> PropLook:
	return body.get_node("PropLook") as PropLook


func _body_art(body: Actor) -> String:
	var sprite := body.get_node("Sprite") as Sprite2D
	# Its art as drawn, from the shared pages or not (core/base/texture_page.gd).
	return TexturePage.source_of(sprite.texture).resource_path if sprite.texture != null else ""


## The look's nodes in a group (`MoteSource.GROUP`, `LightSpot.GROUP`), still in the tree.
func _in_group(body: Actor, group: StringName) -> Array[Node]:
	var found: Array[Node] = []
	for node in _look(body).get_children():
		if node.is_in_group(group) and not node.is_queued_for_deletion():
			found.append(node)
	return found


func _enter(body: Actor, state: StringName) -> void:
	check(body.state_triggers.enter(state), "%s entered" % state)


func test_the_exploding_barrels_looks_are_sound() -> void:
	check_equal(EXPLODING_BARREL.look_problems(), PackedStringArray(), "every state has a sound look")
	for state in EXPLODING_BARREL.states.list:
		check(EXPLODING_BARREL.look_of(state.state_id) != null, "a look for %s" % state.state_id)


## A picture at 2x detail (`<name>@2x`, ArtDetail) stands as big as its 1x art did: its frames
## measured in world units, drawn at half its pixels, its 1x mask laid over it at its own size, and
## nothing moved by half a pixel (ART3).
func test_a_picture_at_2x_stands_its_1x_size() -> void:
	var layer: PropLayer = EXPLODING_BARREL.look_of(&"idle").layers[0]
	check_equal([layer.frame_px(), layer.frame_size()], [Vector2i(48, 64), Vector2i(24, 32)], "48x64 art pixels, 24x32 world units")
	var body: Actor = _barrel()
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.scale, Vector2(0.5, 0.5), "drawn at half its pixels")
	var mask := _look(body).get_node("Layer1") as Sprite2D
	check_equal(mask.scale, Vector2.ONE, "its 1x mask at its own size")
	check_equal(mask.position, sprite.position, "on the same feet")
	var flat := PropLayer.new()
	flat.texture = load("res://content/props/dust_heap/scattered@2x.svg") as Texture2D
	var shown := Sprite2D.new()
	flat.dress(shown)
	check_equal(flat.frame_size(), Vector2i(32, 16), "the scattered heap: 32x16 world units")
	check_equal([shown.position, shown.offset], [Vector2(0, -8), Vector2.ZERO], "its bottom middle on the feet, no half pixel")
	shown.free()


func test_it_shows_the_state_it_starts_in_with_its_body_sprite_first() -> void:
	var body: Actor = _barrel()
	check_equal(_body_art(body), ART % "idle", "the body's own Sprite shows the idle art")
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.position, Vector2(0, -16), "a 24x32 picture stands on the feet")
	var mask := _look(body).get_node("Layer1") as Sprite2D
	check(mask != null and not mask.visible, "its mask layer is there, hidden")
	var sources: Array[Node] = _in_group(body, MoteSource.GROUP)
	check_equal(sources.size(), 1, "one mote source: the flame mark standing")
	check(MoteSource.art_of(sources[0]) == mask, "the mask source reads its own layer")
	check(MoteSource.of(sources[0]).stand, "it stands")
	check_equal(_in_group(body, LightSpot.GROUP).size(), 0, "no light while idle")
	check_equal(_cues, [], "no cue for the state it starts in")


func test_a_lit_prop_that_spawns_in_lights_up_with_it() -> void:
	var data: PropBase = load("res://content/props/tombstone_mourner/tombstone_mourner.tres") as PropBase
	var body: Actor = PropBody.make(data)
	body.position = Vector2(200, 200)
	body.spawn(1.0, &"rise")
	_world.add(body, Vector2(200, 200))
	var spot: Node = _in_group(body, LightSpot.GROUP)[0]
	var look: PropLook = _look(body)
	var last: float = LightSpot.strength_of(spot)
	check_equal(last, 0.0, "dark as it starts")
	for step in range(1, 61):
		body.spawn_left = maxf(1.0 - float(step) / 60.0, 0.0)
		look._process(1.0 / 60.0)
		check(LightSpot.strength_of(spot) - last <= 0.05 and LightSpot.strength_of(spot) >= last, "step %d: no jump" % step)
		last = LightSpot.strength_of(spot)
	check_equal(last, data.looks[0].light_strength, "whole as it stands")


func test_entering_a_state_shows_its_look_light_and_motes() -> void:
	var body: Actor = _barrel()
	_enter(body, &"fusing")
	check_equal(_body_art(body), ART % "fusing", "lit: the fusing art")
	var sources: Array[Node] = _in_group(body, MoteSource.GROUP)
	check_equal(sources.size(), 2, "its embers and the sparks off its fuse")
	var lights: Array[Node] = _in_group(body, LightSpot.GROUP)
	check_equal(lights.size(), 1, "a light")
	if lights.size() == 1:
		check(LightSpot.problems(lights[0]).is_empty(), "a sound light spot: %s" % [LightSpot.problems(lights[0])])
		check_equal((lights[0] as Node2D).position, Vector2(1.5, -27.5), "at its fuse")
		check_equal(LightSpot.reach_of(lights[0]), 40.0, "its reach")
	for source in sources:
		var art: Sprite2D = MoteSource.art_of(source)
		check(art != null and art.texture != null, "each source has art to read: %s" % source.name)
	_enter(body, &"broken")
	check_equal(_body_art(body), ART % "broken", "broken: the rubble")
	check_equal(_in_group(body, MoteSource.GROUP).size(), 2, "its ash and last embers")
	check_equal(_in_group(body, LightSpot.GROUP).size(), 0, "its light gone")
	check(_look(body).get_node_or_null("Layer1") == null, "the fusing look's mask gone")


func test_a_look_with_a_cue_plays_it_as_its_state_is_entered() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	data.looks = EXPLODING_BARREL.looks.duplicate()
	var broken: PropStateLook = data.look_of(&"broken").duplicate()
	broken.cue = &"test_crumble"
	data.looks[2] = broken
	var body: Actor = _barrel(data)
	check_equal(_cues, [], "nothing at the start")
	_enter(body, &"broken")
	check_equal(_cues, [[body.id, &"test_crumble"]], "its cue, by the prop")


## Two states of one look: entering the second plays its cue and keeps what is shown (its motes'
## clocks, its light) as it is.
func test_entering_a_state_of_the_same_look_plays_its_cue_and_keeps_it() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var every: PropStateLook = data.look_of(&"idle").duplicate()
	every.state_id = &""
	every.cue = &"test_flicker"
	data.looks = [every]
	var body: Actor = _barrel(data)
	var sprite := _look(body).get_node("Layer1")
	_enter(body, &"fusing")
	check_equal(_cues, [[body.id, &"test_flicker"]], "its cue")
	check(_look(body).get_node_or_null("Layer1") == sprite, "the same nodes, not made again")
	check(not body.state_triggers.enter(&"nowhere"), "a state it does not have is not entered")


func test_a_snapshot_gives_back_the_look_of_the_state_it_gives_back() -> void:
	var body: Actor = _barrel()
	_enter(body, &"fusing")
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	_enter(body, &"broken")
	check_equal(_body_art(body), ART % "broken", "broken since")
	_cues.clear()
	check_equal(snapshot.restore(_areas(), root, _world.prepare), PackedStringArray(), "restored")
	check_equal(body.state_triggers.state_id(), &"fusing", "lit again")
	check_equal(_body_art(body), ART % "fusing", "and it looks lit again")
	check_equal(_in_group(body, LightSpot.GROUP).size(), 1, "its light back")
	check_equal(_cues, [], "a state given back plays no cue")
	check(body.prop == EXPLODING_BARREL, "the body keeps its data as itself")


## A body gone since the snapshot is made again from the shared scene and its saved state, as a
## joining machine makes it: its data, and so its look, come back with it.
func test_a_body_made_again_from_a_snapshot_has_its_look() -> void:
	var body: Actor = _barrel()
	_enter(body, &"fusing")
	var place: Vector2 = body.position
	var snapshot := Snapshot.take(_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	_world.actors.erase(body)
	body.get_parent().remove_child(body)
	body.free()
	var made: Array[Actor] = []
	var problems: PackedStringArray = snapshot.restore(_areas(), root, func(node: Node) -> void:
		_world.prepare(node)
		made.append(node as Actor))
	check_equal(problems, PackedStringArray(), "restored")
	check_equal(made.size(), 1, "the barrel made again")
	if made.is_empty():
		return
	var again: Actor = made[0]
	check_equal(again.position, place, "where it stood")
	check(again.prop == EXPLODING_BARREL, "its data back, as itself")
	check_equal(again.state_triggers.state_id(), &"fusing", "lit")
	check_equal(_body_art(again), ART % "fusing", "and it looks lit")
	check_equal(_in_group(again, LightSpot.GROUP).size(), 1, "its light")
	check_equal(_cues, [], "no cue")


func test_a_layer_of_frames_plays_them_on_its_own_clock() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	# The idle art's 16 px across as two 8 px frames.
	layer.texture = load(ART % "idle") as Texture2D
	layer.frames = 2
	layer.fps = 4.0
	look.layers = [layer]
	data.looks = [look]
	var body: Actor = _barrel(data)
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.hframes, 2, "two frames")
	check(_look(body).is_processing(), "an animated look runs its clock")
	_look(body)._process(0.1)
	check_equal(sprite.frame, 0, "the first frame for a quarter second")
	_look(body)._process(0.2)
	check_equal(sprite.frame, 1, "then the second")
	var still: Actor = _barrel()
	check(not _look(still).is_processing(), "a still look runs nothing")


## A strip played as its state is entered (docs/STYLE.md "Smooth", `PropLayer.loop_from`): the
## frames between the last look and this one once, then round from `loop_from` (its last: held
## there, and the look stops running); a look only shown (set up, a snapshot) starts at rest.
func test_a_strip_plays_once_as_its_state_is_entered_then_holds_or_loops() -> void:
	var held := PropLayer.new()
	held.frames = 4
	held.fps = 10.0
	held.loop_from = 3
	check_equal([held.frame_at(0.0), held.frame_at(0.15), held.frame_at(0.35), held.frame_at(9.0)], [0, 1, 3, 3], "once, then its last held")
	check_equal(held.rest_frame(), 3, "it rests on its last")
	var tail := PropLayer.new()
	tail.frames = 5
	tail.fps = 10.0
	tail.loop_from = 2
	check_equal([tail.frame_at(0.45), tail.frame_at(0.55), tail.frame_at(0.65), tail.frame_at(0.85)], [4, 2, 3, 2], "its first two once, then 2 to 4 round")
	check_equal([tail.rest_frame(), tail.settle_seconds()], [2, 0.2], "it rests where its loop starts")
	var odd := PropLayer.new()
	odd.frames = 16
	odd.fps = 11.0
	odd.loop_from = 15
	check_equal(odd.frame_at(odd.settle_seconds()), 15, "a clock set to its rest is on its rest frame, whatever the rounding")
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	look.state_id = &"fusing"
	var layer := PropLayer.new()
	# The idle art's 16 px across as two 8 px frames: a strip of two, its last held.
	layer.texture = load(ART % "idle") as Texture2D
	layer.frames = 2
	layer.fps = 10.0
	layer.loop_from = 1
	look.layers = [layer]
	var idle: PropStateLook = EXPLODING_BARREL.look_of(&"idle")
	data.looks = [idle, look]
	var body: Actor = _barrel(data)
	check(body.state_triggers.enter(&"fusing"), "lit")
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.frame, 0, "entered: the strip from its first frame")
	_look(body)._process(0.15)
	check_equal(sprite.frame, 1, "then its last")
	check(not _look(body).is_processing(), "held: nothing runs")
	_look(body).show_state(&"idle", false)
	_look(body).show_state(&"fusing", false)
	check_equal(sprite.frame, 1, "only shown (a snapshot's state): at rest, with no change played")
	check(not _look(body).is_processing(), "and nothing runs")
	# Two layers only shown: each at its own rest (a slow strip held, a quick one at its loop's start).
	var slow := PropLayer.new()
	slow.texture = layer.texture
	slow.frames = 2
	slow.fps = 2.0
	slow.loop_from = 1
	var quick := PropLayer.new()
	quick.texture = layer.texture
	quick.frames = 8
	quick.fps = 10.0
	quick.loop_from = 2
	quick.drawn = PropLayer.Drawn.OVER_BODIES
	look.layers = [slow, quick]
	var both: Actor = _barrel(data, Vector2(300, 200))
	_look(both).show_state(&"fusing", false)
	var sprites: Array[Sprite2D] = []
	sprites.append(both.get_node("Sprite") as Sprite2D)
	sprites.append(_look(both).get_node("Layer1") as Sprite2D)
	check_equal([sprites[0].frame, sprites[1].frame], [1, 2], "each layer at its own rest")
	var bad := PropLayer.new()
	bad.texture = layer.texture
	bad.frames = 2
	bad.loop_from = 2
	check("\n".join(bad.problems("bad")).contains("loop_from"), "a loop from past its frames is named")


## Each layer at the depth it says (props W8: a slab on the floor, as the hub's stone): among the
## bodies, over them, on the floor (as the room's floor, under the marks), or not drawn.
func test_a_layer_is_drawn_where_it_says() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var depths: Array[PropLayer.Drawn] = [PropLayer.Drawn.ON_FLOOR, PropLayer.Drawn.AMONG_BODIES, PropLayer.Drawn.OVER_BODIES, PropLayer.Drawn.HIDDEN]
	for drawn in depths:
		var layer := PropLayer.new()
		layer.texture = load(ART % "idle") as Texture2D
		layer.drawn = drawn
		look.layers.append(layer)
	data.looks = [look]
	check(data.look_problems().is_empty(), "a body on the floor is sound: %s" % "\n".join(data.look_problems()))
	var body: Actor = _barrel(data)
	var floor_body := body.get_node("Sprite") as Sprite2D
	check_equal(floor_body.z_index, RoomBase.FLOOR_Z, "the body's own picture on the floor")
	check(floor_body.visible, "and shown")
	var sprites: Array[Node] = _look(body).find_children("Layer*", "Sprite2D", false, false)
	check_equal(sprites.size(), 3, "three sprites of its own")
	if sprites.size() == 3:
		check_equal((sprites[0] as Sprite2D).z_index, 0, "among the bodies")
		check_equal((sprites[1] as Sprite2D).z_index, 1, "over them")
		check(not (sprites[2] as Sprite2D).visible, "a hidden one not drawn")


func test_feels_source_motes_read_a_props_sources() -> void:
	var body: Actor = _barrel()
	var sources := SourceMotesScript.new(RampTableScript.new())
	sources.take(tree)
	check_equal(sources.source_count(), 1, "the idle flame mark")
	_enter(body, &"fusing")
	sources.watch(tree)
	check_equal(sources.source_count(), 2, "the lit barrel's two")
	_enter(body, &"broken")
	sources.give_off(0.0, null)
	check_equal(sources.source_count(), 2, "left as the state is left; the rubble's two read at the next frame")


func test_the_problems_of_looks() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var none := "\n".join(data.look_problems())
	check(none.is_empty(), "sound: %s" % none)
	data.looks = []
	check("\n".join(data.look_problems()).contains("has no look"), "a state with no look")
	var odd := PropStateLook.new()
	odd.state_id = &"nowhere"
	var masked := PropLayer.new()
	masked.texture = load(ART % "idle") as Texture2D
	masked.drawn = PropLayer.Drawn.HIDDEN
	odd.layers = [masked]
	odd.light_reach = 30.0
	odd.light_layer = 3
	data.looks = [odd, odd]
	var found := "\n".join(data.look_problems())
	for words: String in ["two looks for nowhere", "which it does not have", "first layer is the body", "layer 3"]:
		check(found.contains(words), "names %s: %s" % [words, found])
	var body_mask := PropStateLook.new()
	var body_layer := PropLayer.new()
	body_layer.texture = load(ART % "idle") as Texture2D
	var mask := MoteSource.new()
	mask.kind = &"spark"
	mask.from = MoteSource.From.MASK
	body_layer.motes = [mask]
	body_mask.layers = [body_layer]
	body_mask.light_reach = 20.0
	body_mask.light_strength = 2.0
	var masked_lines := "\n".join(body_mask.problems("p"))
	check(masked_lines.contains("never the body's"), "a mask on the body's layer: %s" % masked_lines)
	check(masked_lines.contains("0 to 1"), "a light out of range: %s" % masked_lines)
	var bad := PropLayer.new()
	bad.frames = 5
	bad.texture = load(ART % "idle") as Texture2D
	bad.offset = Vector2(0.5, 0)
	bad.motes = [MoteSource.new()]
	var lines := "\n".join(bad.problems("bad"))
	for words: String in ["not 5 frames", "whole pixels", "mote source 0"]:
		check(lines.contains(words), "names %s: %s" % [words, lines])


## The way into a state (hub awakening HA3, `PropStateLook.passages`): a passage names another state
## the prop has, one passage a state, none of its own, and an end to wait for; a flare (its answer
## to a hit) plays once and ends.
func test_the_problems_of_passages() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var fusing: PropStateLook = data.look_of(&"fusing").duplicate()
	var still := PropStateLook.new()
	still.state_id = &"fusing"
	still.layers = [data.look_of(&"idle").layers[0]]
	var nowhere := PropStateLook.new()
	nowhere.state_id = &"nowhere"
	nowhere.layers = still.layers
	nowhere.passages = [still]
	var from_idle := PropStateLook.new()
	from_idle.state_id = &"idle"
	from_idle.layers = still.layers
	fusing.passages = [still, from_idle, from_idle, nowhere]
	data.looks = [data.look_of(&"idle"), fusing, data.look_of(&"broken")]
	var found := "\n".join(data.look_problems())
	var looping := PropLayer.new()
	looping.texture = load(ART % "idle") as Texture2D
	looping.frames = 2
	looping.fps = 10.0
	fusing.flare = looping
	found = "\n".join(data.look_problems())
	for words: String in ["its flare: a strip played once", "another than its own", "two passages from one state", "no end to wait for", "has no passages of its own", "from 'nowhere', which it does not have"]:
		check(found.contains(words), "names %s: %s" % [words, found])


func _areas() -> Dictionary:
	var areas: Dictionary = {"Actors": _world.table, "Projectiles": _world.projectiles, "Spells": _world.spells, "Combat": _world.combat}
	for body in _world.actors:
		if is_instance_valid(body) and body.is_inside_tree() and body.id != ActorsScript.NONE:
			areas["actor %d" % body.id] = body
	return areas


## A layer that blends (docs/STYLE.md, "Smooth", `PropLayer.blend`): each frame cross-fades into the
## next over the end of its time, by a sprite of the next frame over its own that fades in as its
## own fades out; none into a held last frame, and none on a layer with no blend.
func test_a_loop_that_starts_by_place_is_out_of_step_with_another_of_its_kind() -> void:
	var lantern := load("res://content/props/iron_lantern/iron_lantern.tres") as PropBase
	check(lantern.looks[0].layers[1].starts_by_place, "a lantern's flame asks for it")
	var ahead := PackedFloat32Array()
	for by_place: bool in [true, false]:
		var data := lantern.duplicate(true) as PropBase
		data.looks[0].layers[1].starts_by_place = by_place
		for at: Vector2 in [Vector2(96.0, 96.0), Vector2(260.0, 96.0)]:
			var body: Actor = _barrel(data)
			body.set_local_place(at)
			ahead.append(_look(body)._place_ahead(data.looks[0].layers[1]))
	check(absf(ahead[0] - ahead[1]) > 0.05, "two places, two starts: %s" % ahead)
	check(ahead[2] == 0.0 and ahead[3] == 0.0, "a layer that does not ask starts at its start")


func test_a_layer_that_blends_cross_fades_into_its_next_frame() -> void:
	var strip := PropLayer.new()
	strip.frames = 4
	strip.fps = 10.0
	strip.blend = 0.5
	check_equal(strip.blend_at(0.02), Vector2(1.0, 0.0), "early in a frame: the next, not yet")
	var half: Vector2 = strip.blend_at(0.075)
	check(half.x == 1.0 and absf(half.y - 0.5) < 0.01, "half way through its blend: half (%s)" % half)
	check_equal(strip.blend_at(0.395), Vector2(0.0, smoothstep(0.0, 1.0, (0.95 + PropLayer.FRAME_SLACK - 0.5) / 0.5)), "a loop's last frame blends into its first")
	strip.loop_from = 3
	check_equal(strip.blend_at(0.395).x, -1.0, "held on its last: nothing comes after it")
	strip.loop_from = 0
	strip.blend = 0.0
	check_equal(strip.blend_at(0.075).x, -1.0, "no blend: a step")
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.frames = 2
	layer.fps = 4.0
	layer.blend = 0.5
	look.layers = [layer]
	data.looks = [look]
	var body: Actor = _barrel(data)
	var sprite := body.get_node("Sprite") as Sprite2D
	var next := sprite.get_node_or_null("Blend") as Sprite2D
	check(next != null, "the body's layer has a sprite of its next frame, over its own")
	if next == null:
		return
	_look(body)._process(0.05)
	check(not next.visible, "early in its first frame: only its own")
	_look(body)._process(0.14)
	check(next.visible and next.frame == 1, "past half its time: the next frame shows over it")
	check(next.self_modulate.a > 0.0 and next.self_modulate.a < 1.0, "part way in")
	check(sprite.self_modulate.a < 1.0 and sprite.self_modulate.a > next.self_modulate.a, "its own fading out, more slowly")
	check(next.use_parent_material, "a hit's flash takes it too")
	var plain: Actor = _barrel()
	check((plain.get_node("Sprite") as Sprite2D).get_node_or_null("Blend") == null, "a still layer has none")


## A layer's idle motion (`sway`, `bob`, `pulse`): one eased round every `motion_seconds`, round its
## bottom middle, so its foot stays on the feet; the look runs while it moves.
func test_a_layer_sways_bobs_and_breathes_round_its_feet() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.sway = 4.0
	layer.pulse = 0.5
	layer.motion_seconds = 1.0
	look.layers = [layer]
	data.looks = [look]
	check_equal(layer.motion_at(0.0), Vector3(0.0, 0.0, 1.0), "it starts upright, whole")
	var lean: Vector3 = layer.motion_at(0.25)
	check(is_equal_approx(lean.x, deg_to_rad(4.0)), "a quarter round: leant its whole sway")
	check(is_equal_approx(layer.motion_at(0.5).z, 0.5), "half a round: faded by its pulse")
	var body: Actor = _barrel(data)
	var sprite := body.get_node("Sprite") as Sprite2D
	check(_look(body).is_processing(), "a moving look runs")
	var rest: Vector2 = sprite.position
	_look(body)._process(0.25)
	check(is_equal_approx(sprite.rotation, deg_to_rad(4.0)), "leant")
	# Its bottom middle (the feet moved by its offset) where it was.
	var half: float = float(layer.frame_size().y) * 0.5
	var foot_before: Vector2 = rest + Vector2(0.0, half)
	var foot_now: Vector2 = sprite.position + Vector2(0.0, half).rotated(sprite.rotation)
	check(foot_before.distance_to(foot_now) < 1.0, "round its foot (%s, %s)" % [foot_before, foot_now])
	var still: Actor = _barrel()
	check(not _look(still).is_processing(), "a look that does not move runs nothing")


## A gust that passes (`Gusts`) rocks a layer that is `blown`, no farther than it says, and it comes to rest.
func test_a_gust_rocks_a_blown_layer() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.bob = 0.25
	layer.blown = 6.0
	look.layers = [layer]
	data.looks = [look]
	var body: Actor = _barrel(data, (root.get_canvas_transform().affine_inverse() * root.get_visible_rect()).get_center())
	var sprite := body.get_node("Sprite") as Sprite2D
	_look(body)._process(0.1)
	check(is_zero_approx(sprite.rotation), "still")
	Gusts.blow(body.global_position - Vector2(80.0, 0.0), 400.0)
	var most: float = 0.0
	var dimmest: float = 1.0
	for n in 60:
		_look(body)._process(1.0 / 60.0)
		most = maxf(most, absf(sprite.rotation))
		dimmest = minf(dimmest, _look(body)._guttering())
	check(dimmest < 0.95 and dimmest > 0.3, "its light gutters (%s)" % dimmest)
	check(most > deg_to_rad(2.0) and most <= deg_to_rad(6.0), "rocked (%s degrees)" % rad_to_deg(most))
	for n in 60:
		_look(body)._process(1.0 / 60.0)
	check(is_zero_approx(sprite.rotation), "and at rest again")
	check_equal(_look(body)._guttering(), 1.0, "its light too")


## A breath drawn in its room (`Gusts.draw_in`) leans an `indrawn` layer toward who draws it, eased, and lets it go.
func test_a_breath_leans_an_indrawn_layer_toward_it() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.indrawn = 30.0
	look.layers = [layer]
	data.looks = [look]
	var body: Actor = _barrel(data, (root.get_canvas_transform().affine_inverse() * root.get_visible_rect()).get_center())
	var sprite := body.get_node("Sprite") as Sprite2D
	for way: float in [1.0, -1.0] as Array[float]:
		Gusts.draw_in(body.global_position + Vector2(100.0 * way, 0.0), 1000.0, 1.0)
		var most: float = 0.0
		var last: float = 0.0
		var jump: float = 0.0
		for n in 90:
			_look(body)._process(1.0 / 60.0)
			most = maxf(most, sprite.rotation * way)
			jump = maxf(jump, absf(sprite.rotation - last))
			last = sprite.rotation
		check(most > deg_to_rad(15.0) and most <= deg_to_rad(30.0), "leaned toward it (%s degrees)" % rad_to_deg(most))
		check(jump < deg_to_rad(7.0), "with no jump (%s)" % rad_to_deg(jump))
		check(is_zero_approx(sprite.rotation), "and upright again")


## A look that stood still through a gust and a breath (a candle that was out) does not replay them as it moves again.
func test_what_blew_while_it_stood_still_is_over() -> void:
	var data: PropBase = preload("res://content/props/castle_stick_mid/castle_stick_mid.tres")
	var body: Actor = _barrel(data, (root.get_canvas_transform().affine_inverse() * root.get_visible_rect()).get_center())
	body.state_triggers.enter(&"unlit")
	for n in 60:
		_look(body)._process(1.0 / 60.0)
	check(not _look(body).is_processing(), "out, it stands still")
	Gusts.draw_in(body.global_position + Vector2(100.0, 0.0), 1000.0, 1.0)
	Gusts.blow(body.global_position - Vector2(80.0, 0.0), 400.0)
	body.state_triggers.enter(&"lit")
	var most: float = 0.0
	for n in 90:
		_look(body)._process(1.0 / 60.0)
		for sprite: Node in body.find_children("*", "Sprite2D", true, false):
			most = maxf(most, absf((sprite as Sprite2D).rotation))
	check(is_zero_approx(most), "lit later, its flame stands up (%s degrees)" % rad_to_deg(most))


## Far past every view only the clocks run: the layers are left as they were, and the frame the prop comes
## into view they are where they would have been. A strip that comes to rest out of sight rests on its last.
func test_out_of_sight_only_the_clocks_run() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var look := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.sway = 4.0
	layer.motion_seconds = 1.0
	look.layers = [layer]
	data.looks = [look]
	var shown: Rect2 = root.get_canvas_transform().affine_inverse() * root.get_visible_rect()
	var picture: Transform2D = root.canvas_transform
	var seen: Actor = _barrel(data, shown.get_center())
	var far: Actor = _barrel(data, shown.end + Vector2(PropLook.SEEN_MARGIN + 64.0, 0.0))
	check(SeenWorld.shows(root, shown.end + Vector2(PropLook.SEEN_MARGIN - 1.0, 0.0), PropLook.SEEN_MARGIN), "within the margin counts as shown")
	var sprite := far.get_node("Sprite") as Sprite2D
	_look(seen)._process(0.25)
	_look(far)._process(0.25)
	check(is_equal_approx((seen.get_node("Sprite") as Sprite2D).rotation, deg_to_rad(4.0)), "in view: leant")
	check(is_zero_approx(sprite.rotation), "out of sight: left as it was")
	check(_look(far).is_processing(), "its clock runs on")
	root.canvas_transform = Transform2D(0.0, -far.global_position + shown.size * 0.5)
	SeenWorld.forget()
	_look(far)._process(0.0)
	check(is_equal_approx(sprite.rotation, deg_to_rad(4.0)), "come into view: where it would have been")
	root.canvas_transform = picture
	SeenWorld.forget()


## A state entered out of sight carries on the layers it keeps from where their clocks are, as in view, not
## from the frame the sprite was left on.
func test_a_state_entered_out_of_sight_carries_its_layers_on() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var looks: Array[PropStateLook] = []
	for state: StringName in [&"idle", &"fusing"]:
		var layer := PropLayer.new()
		layer.texture = load(ART % "idle") as Texture2D
		layer.frames = 4
		layer.fps = 4.0
		var look := PropStateLook.new()
		look.state_id = state
		look.layers = [layer]
		looks.append(look)
	data.looks = looks
	var shown: Rect2 = root.get_canvas_transform().affine_inverse() * root.get_visible_rect()
	var in_view: Actor = _barrel(data, shown.get_center())
	var far: Actor = _barrel(data, shown.end + Vector2(PropLook.SEEN_MARGIN + 64.0, 0.0))
	for body: Actor in [in_view, far]:
		_look(body)._process(0.55)
	check_equal((far.get_node("Sprite") as Sprite2D).frame, 0, "out of sight: its sprite was left")
	for body: Actor in [in_view, far]:
		_enter(body, &"fusing")
	check_equal((in_view.get_node("Sprite") as Sprite2D).frame, 2, "in view it runs on from the frame it was on")
	check_equal((far.get_node("Sprite") as Sprite2D).frame, 2, "out of sight the same")


## A look's fade (`PropStateLook.fade`): as its state is entered, what the look before showed fades out
## over it and its own layers past the body fade in; once the fade is done nothing of the look before
## is left; a look only shown (a snapshot's state given back) shows whole at once.
func test_a_look_fades_from_the_look_before() -> void:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var fusing: PropStateLook = EXPLODING_BARREL.look_of(&"fusing").duplicate()
	fusing.fade = 0.4
	data.looks = [EXPLODING_BARREL.look_of(&"idle"), fusing, EXPLODING_BARREL.look_of(&"broken")]
	var body: Actor = _barrel(data)
	_enter(body, &"fusing")
	var ghosts: Array[Node] = _look(body).find_children("Ghost", "Sprite2D", false, false)
	check(not ghosts.is_empty(), "the idle look left to fade out")
	if ghosts.is_empty():
		return
	var ghost := ghosts[0] as Sprite2D
	check_equal(TexturePage.source_of(ghost.texture).resource_path, ART % "idle", "the idle art over the fusing art")
	var spark := _look(body).get_node_or_null("Layer1") as Sprite2D
	check(spark != null and spark.self_modulate.a < 0.01, "its spark not yet shown")
	_look(body)._process(0.2)
	check(ghost.modulate.a > 0.0 and ghost.modulate.a < 1.0, "half way: the idle art part gone")
	check(spark != null and spark.self_modulate.a > 0.0 and spark.self_modulate.a < 1.0, "and its spark part shown")
	_look(body)._process(0.3)
	check(_look(body).find_children("Ghost", "Sprite2D", false, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty(), "done: nothing of the idle look left")
	check(spark != null and is_equal_approx(spark.self_modulate.a, 1.0), "its spark whole")
	var again: Actor = _barrel(data)
	_enter(again, &"fusing")
	_look(again).sync()
	check(_look(again).find_children("Ghost", "Sprite2D", false, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty(), "only shown: no fade")
	var spark_again := _look(again).get_node_or_null("Layer1") as Sprite2D
	check(spark_again != null and is_equal_approx(spark_again.self_modulate.a, 1.0), "whole at once")


## A guise (`PropStateLook.guise`, `prop_guise_changed`): the great rune circle's gold portal fades in over its blue one, and
## back, in the state it is in, with no cue; only for the prop told, and a state entered since is the guise's too.
func test_a_guise_cross_fades_into_its_own_look() -> void:
	var circle: PropBase = load("res://content/props/rune_circle/rune_circle.tres")
	check_equal(circle.look_problems(), PackedStringArray(), "sound with its guise")
	var body: Actor = _barrel(circle)
	_enter(body, &"unlit")
	_look(body)._process(3.0)
	_cues.clear()
	body.events.prop_guise_changed.emit(body.id + 1, &"world")
	check_equal(_look(body).shown, circle.look_of(&"unlit"), "another prop's guise is not its own")
	var light: Callable = func() -> Color: return LightSpot.colour_of(_in_group(body, LightSpot.GROUP)[0])
	var blue: Color = light.call()
	_look(body)._process(0.1)
	body.events.prop_guise_changed.emit(body.id, &"world")
	var gold: PropStateLook = circle.look_of(&"unlit", &"world")
	check((light.call() as Color).is_equal_approx(blue), "its light starts from the blue one's")
	_look(body)._process(gold.fade * 0.5)
	check(not (light.call() as Color).is_equal_approx(blue) and not (light.call() as Color).is_equal_approx(gold.light_tint), "turns over the fade")
	_look(body)._process(gold.fade * 0.5)
	check((light.call() as Color).is_equal_approx(gold.light_tint), "to gold")
	body.events.prop_guise_changed.emit(body.id, &"")
	_look(body)._process(3.0)
	body.events.prop_guise_changed.emit(body.id, &"world")
	check(gold != circle.look_of(&"unlit") and _look(body).shown == gold, "the guise's look of the state it is in")
	check(not _look(body).find_children("Ghost*", "Sprite2D", true, false).is_empty(), "over the one before, fading out")
	check(_cues.is_empty(), "with no cue")
	_enter(body, &"lit")
	check_equal(_look(body).shown, circle.look_of(&"lit", &"world"), "a state entered is the guise's")
	check_equal(circle.look_of(&"asleep", &"world"), circle.look_of(&"asleep"), "one it has no look of is the plain one")
	body.events.prop_guise_changed.emit(body.id, &"")
	check_equal(_look(body).shown, circle.look_of(&"lit"), "and back")


func test_the_problems_of_smooth_numbers() -> void:
	var layer := PropLayer.new()
	layer.texture = load(ART % "idle") as Texture2D
	layer.blend = 1.5
	check_equal(layer.problems("x").size(), 1, "a blend above 1 is named")
	var look := PropStateLook.new()
	look.layers = [PropLayer.new()]
	look.layers[0].texture = layer.texture
	look.fade = -1.0
	check_equal(look.problems("x").size(), 1, "a fade below 0 is named")


## The barrel's fusing look with a layer of fire, going on to another that burns too.
func _burning_barrel() -> PropBase:
	var data: PropBase = EXPLODING_BARREL.duplicate()
	var fire := PropLayer.new()
	fire.texture = load("res://content/props/dust_heap/scattered@2x.svg") as Texture2D
	fire.burns = 0.7
	var idle: PropStateLook = EXPLODING_BARREL.look_of(&"idle").duplicate()
	idle.fade = 0.4
	var looks: Array[PropStateLook] = [idle]
	for state: StringName in [&"fusing", &"broken"]:
		var look := PropStateLook.new()
		look.state_id = state
		look.fade = 0.4
		look.layers = [EXPLODING_BARREL.look_of(&"idle").layers[0], fire]
		looks.append(look)
	data.looks = looks
	return data


## A burning layer (`PropLayer.burns`) is the ground's own fire, fed by its picture: it climbs as its look comes in, runs
## on from where it was into the next look, and leaves as fire too, never as the picture it is fed by.
func test_a_burning_layer_climbs_and_runs_on_without_a_jump() -> void:
	var body: Actor = _barrel(_burning_barrel())
	_enter(body, &"fusing")
	var fire := _look(body).get_node("Layer1") as Sprite2D
	check_equal((fire.material as ShaderMaterial).shader, PropFireScript.SHADER, "drawn as fire")
	check(fire.self_modulate.a < 0.01, "not climbed yet")
	_look(body)._process(0.2)
	var half: float = fire.self_modulate.a
	check(half > 0.3 and half < 0.7, "half way up")
	_enter(body, &"broken")
	fire = _look(body).get_node("Layer1") as Sprite2D
	check(absf(fire.self_modulate.a - half) < 0.01, "the next look goes on from there (%.2f, %.2f)" % [half, fire.self_modulate.a])
	_look(body)._process(0.5)
	check(is_equal_approx(fire.self_modulate.a, 1.0), "to its top")
	_enter(body, &"idle")
	var ghosts: Array[Node] = _look(body).find_children("Ghost*", "Sprite2D", true, false)
	check(ghosts.any(func(ghost: Node) -> bool: return (ghost as Sprite2D).material == PropFireScript.material_of(0.7)), "and it sinks as fire")


func test_fires_as_high_share_one_material() -> void:
	check_equal(PropFireScript.material_of(0.7), PropFireScript.material_of(0.7), "so they join in one draw")
	check(PropFireScript.material_of(0.7) != PropFireScript.material_of(0.4), "another height is another")


## The effects' row changed while a prop burns: its look stands still then, so nothing is dressed again, and its fire
## hears it all the same, for its shader reads the global uniform `PropLayer.waters_move` sets (the game can't read one
## back; `film_ground_fire.gd --low` shows it).
func test_a_burning_prop_reads_the_effects_row_from_a_global() -> void:
	check((PropFireScript.SHADER as Shader).code.contains("global uniform bool waters_move;"), "read by the fire")
	check_equal((ProjectSettings.get_setting("shader_globals/waters_move", {}) as Dictionary).get("type"), "bool", "and named in project.godot")


func test_the_problems_of_a_burning_layer() -> void:
	var fire: PropLayer = _burning_barrel().looks[1].layers[1]
	check_equal(fire.problems("x"), PackedStringArray(), "a still picture at 2x detail feeds a fire")
	var small: PropLayer = fire.duplicate()
	small.texture = PlaceholderTexture2D.new()
	check_equal(small.problems("x").size(), 1, "one at 1x does not")
	var look := PropStateLook.new()
	look.layers = [fire]
	check_equal(look.problems("x").size(), 1, "the body itself does not burn: there is something under a fire")
	fire.smoulders = true
	check_equal(fire.problems("x").size(), 1, "nor does one that smoulders")
	check_equal(look.problems("x").size(), 2, "which is no body either")


## Regression (2026-12-23): every prop heard the speech box on the bus, and each hearing looks through
## every one before it, so a big world's start grew with the square of its props (over a second).
func test_only_a_prop_that_talks_hears_the_speech_box() -> void:
	var before: int = _world.bus.speech_changed.get_connections().size()
	_barrel()
	_barrel(EXPLODING_BARREL, Vector2(260, 200))
	check_equal(_world.bus.speech_changed.get_connections().size(), before, "two barrels hear nothing of it")
	var talker := EXPLODING_BARREL.duplicate(true) as PropBase
	check(not talker.talks(), "a barrel does not talk")
	talker.look_of(&"idle").talk_cue = &"test_mumble"
	check(talker.talks(), "with a cue a line, it does")
	var strip := EXPLODING_BARREL.duplicate(true) as PropBase
	strip.look_of(&"idle").talk = PropLayer.new()
	check(strip.talks(), "with talking frames too")
	var way := EXPLODING_BARREL.duplicate(true) as PropBase
	var passage := PropStateLook.new()
	passage.talk_cue = &"test_mumble"
	way.look_of(&"idle").passages = [passage] as Array[Resource]
	check(way.talks(), "or in a way into a look")
	var body: Actor = _barrel(talker, Vector2(320, 200))
	check_equal(_world.bus.speech_changed.get_connections().size(), before + 1, "it hears the box")
	_world.bus.speech_changed.emit(body.id, "Hm?")
	check(_cues.has([body.id, &"test_mumble"]), "and mumbles its line")


## docs/milestones/crypt-looks.md: a prop with other drawings shows one of them by where it stands, the
## same one in every state (the block pillar and the statue).
func test_a_prop_shows_one_of_its_drawings_by_where_it_stands() -> void:
	var pillar: PropBase = load("res://content/props/cracked_pillar/cracked_pillar.tres") as PropBase
	check_equal(pillar.look_problems(), PackedStringArray(), "its drawings are of one size")
	var layer: PropLayer = pillar.look_of(&"intact").layers[0]
	var shown: Dictionary[String, bool] = {}
	for column in 4:
		var body: Actor = _barrel(pillar, Vector2(144.0 + 128.0 * float(column), 200.0))
		var own_drawing: bool = layer.drawing_at(body.global_position) == layer.texture
		for state: StringName in [&"intact", &"cracked", &"rubble"]:
			if state != &"intact":
				_enter(body, state)
				ViewLater.run()
			check_equal(_body_art(body).contains("_statue"), not own_drawing, "pillar %d, %s: the same drawing" % [column, state])
		shown[_body_art(body)] = true
	check_equal(shown.size(), 2, "both drawings in a row of four")
	var alone := PropLayer.new()
	alone.texture = layer.texture
	check_equal(alone.drawing_at(Vector2(333.0, 77.0)), layer.texture, "a layer with no others shows its own")
	alone.others = [load("res://content/props/crate/idle@2x.svg") as Texture2D]
	check(not alone.problems("it").is_empty(), "another drawing of another size is a problem")


## The crypt pillar's roots are a layer over it (`PropLayer.others` with empty places): some pillars have
## none, the others each one way down, the same as it cracks, splits and falls.
func test_a_pillar_s_roots_are_its_own_from_whole_to_heap() -> void:
	var pillar: PropBase = load("res://content/props/crypt_pillar/crypt_pillar.tres") as PropBase
	check_equal(pillar.look_problems(), PackedStringArray(), "an empty place among a layer's drawings is no problem")
	var ways: Dictionary[String, bool] = {}
	for column in 12:
		var body: Actor = _barrel(pillar, Vector2(120.0 + 21.0 * float(column), 200.0))
		var first: String = _way_of(body)
		ways[first] = true
		for state: StringName in [&"cracked", &"split", &"rubble"]:
			_enter(body, state)
			ViewLater.run()
			check_equal(_way_of(body), first, "pillar %d, %s: the same roots" % [column, state])
	check_equal(ways.size(), 4, "none, and each of three ways: %s" % [ways.keys()])


## The roots are part of the stone's picture (`PropLayer.on_body`): what a hit does to the body's sprite, its
## flash's material and its squash, it does to them, and at rest they are drawn as a layer of their own is.
func test_a_pillar_s_roots_flash_and_squash_with_it() -> void:
	var pillar: PropBase = load("res://content/props/crypt_pillar/crypt_pillar.tres") as PropBase
	var body: Actor = _barrel(pillar)
	for state: StringName in [&"intact", &"cracked", &"split", &"rubble"]:
		if state != &"intact":
			_enter(body, state)
			ViewLater.run()
		var stone := body.get_node("Sprite") as Sprite2D
		var grown: Sprite2D = _look(body)._sprites[1]
		check(grown.get_parent() == stone and grown.use_parent_material, "%s: under the stone's sprite, in its material" % state)
		var alone := own(Sprite2D.new()) as Sprite2D
		pillar.look_of(state).layers[1].dress(alone)
		check((stone.transform * grown.transform).is_equal_approx(alone.transform), "%s: where its layer says, as big" % state)
	var bad := PropStateLook.new()
	var layer := PropLayer.new()
	layer.texture = pillar.look_of(&"intact").layers[1].texture
	layer.on_body = true
	bad.layers = [layer] as Array[PropLayer]
	check(not bad.problems("it").is_empty(), "the body's own layer is not on the body")


## Which way the roots of `body` go down it: the letter in its second layer's file ("": none).
func _way_of(body: Actor) -> String:
	var texture: Texture2D = (_look(body)._sprites[1] as Sprite2D).texture
	return TexturePage.source_of(texture).resource_path.get_file().trim_prefix("roots_").left(1) if texture != null else ""


## A pillar that is hit lets dust fall from its top (`PropStateLook.hit_cue`), its state unchanged.
func test_a_hit_plays_the_looks_hit_cue() -> void:
	var pillar: PropBase = load("res://content/props/crypt_pillar/crypt_pillar.tres") as PropBase
	var body: Actor = _barrel(pillar)
	body.damaged.emit(-1, 1.0, &"")
	ViewLater.run()
	check(_cues.has([body.id, &"pillar_dust"]), "dust falls: %s" % [_cues])
	var barrel: Actor = _barrel(EXPLODING_BARREL, Vector2(400.0, 200.0))
	_cues.clear()
	barrel.damaged.emit(-1, 1.0, &"")
	ViewLater.run()
	check_equal(_cues, [], "a look with none plays none")


## The Shears' cut: a hedge's long shade (`PropStateLook.casts`, `CastShade`) shortens with its top, over the
## look's fade and never at once; a look only shown (a snapshot) has its own at once.
func test_a_hedges_shade_shortens_as_it_is_cut() -> void:
	var hedge: PropBase = load("res://content/props/hedge/hedge.tres")
	var tall: float = hedge.look_of(&"tall").casts
	var cut: PropStateLook = hedge.look_of(&"cut")
	check(tall > cut.casts and cut.casts > 0.0, "a long shade tall, a short one cut")
	var body: Actor = _barrel(hedge)
	var shade := _in_group(body, CastShade.GROUP)[0] as CastShade
	check_equal(shade.height, tall, "tall: at its height")
	check_equal(shade.world_ground(), Rect2(Vector2(200, 200) + hedge.ground_rect().position, hedge.ground_rect().size), "from the ground it stands on")
	_enter(body, &"cut")
	check_equal(shade.height, tall, "the cut begins: as long as before")
	_look(body)._process(cut.fade * 0.5)
	check(shade.height < tall and shade.height > cut.casts, "half way: between the two (%s)" % shade.height)
	_look(body)._process(cut.fade * 0.6)
	check_equal(shade.height, cut.casts, "cut: short")
	check_equal(_in_group(body, CastShade.GROUP).size(), 1, "one shade all along")
	check_equal(_in_group(_barrel(), CastShade.GROUP).size(), 0, "a barrel casts none")
	_look(body).show_state(&"tall", false)
	check_equal(shade.height, tall, "only shown: at once")


## A stone's shade in its own shape: it comes up as the stone spawns, stays one while its states throw one shape,
## is another where a state throws another, and shrinks as the stone falls though that look has no fade.
func test_a_stones_shade_comes_and_goes_with_it() -> void:
	var stone: PropBase = (load("res://content/props/tombstone_ring/tombstone_ring.tres") as PropBase).duplicate()
	var simple: Texture2D = load("res://content/props/tombstone_round/intact@2x.png")
	var looks: Array[PropStateLook] = []
	for look: PropStateLook in stone.looks:
		look = look.duplicate()
		look.casts = 0.0 if look.state_id == &"rubble" else 34.0
		look.casts_shape = true
		look.casts_art = simple if look.state_id != &"split" else null
		check(look.problems("stone").is_empty(), "a sound look: %s" % [look.problems("stone")])
		looks.append(look)
	stone.looks = looks
	var body: Actor = PropBody.make(stone)
	body.spawn(1.0, &"rise")
	_world.add(body, Vector2(200, 200))
	var shade := _in_group(body, CastShade.GROUP)[0] as CastShade
	check_equal(shade.height, 0.0, "none as it starts to rise")
	var last: float = 0.0
	for step in range(1, 61):
		body.spawn_left = maxf(1.0 - float(step) / 60.0, 0.0)
		_look(body)._process(1.0 / 60.0)
		check(shade.height >= last and shade.height - last < 3.0, "it comes up smoothly")
		last = shade.height
	check_equal(last, 34.0, "whole as it stands")
	check_equal([shade.art, shade.global_position], [simple, Vector2(200, 200)], "the picture named, from its feet")
	_enter(body, &"cracked")
	check(_in_group(body, CastShade.GROUP)[0] == shade and shade.height == 34.0, "cracked: the same shade")
	_enter(body, &"split")
	var other := _in_group(body, CastShade.GROUP)
	check(other.size() == 1 and other[0] != shade, "another shape: another shade in its place")
	shade = other[0] as CastShade
	check_equal(shade.region, Rect2i(Vector2i(6 * stone.looks[2].layers[0].frame_px().x, 0), stone.looks[2].layers[0].frame_px()), "its art's, as it rests")
	_enter(body, &"rubble")
	last = shade.height
	for step in 60:
		_look(body)._process(1.0 / 60.0)
		check(shade.height <= last and last - shade.height < 3.0, "it falls smoothly")
		last = shade.height
	check_equal(last, 0.0, "and is gone")


## A prop with several drawings throws the shape of the one it shows (`PropStateLook.casts_others`).
func test_each_drawing_throws_its_own_shape() -> void:
	var palm: PropBase = load("res://content/props/palm/palm.tres") as PropBase
	var first: Texture2D = palm.looks[0].casts_art
	var other: Texture2D = palm.looks[0].casts_others[0]
	var seen: Dictionary[Texture2D, bool] = {}
	for n in 12:
		var body: Actor = _barrel(palm, Vector2(100 + 32 * n, 200))
		var shade := _in_group(body, CastShade.GROUP)[0] as CastShade
		var shows_first: bool = _body_art(body) == palm.looks[0].layers[0].texture.resource_path
		check_equal(shade.art, first if shows_first else other, "at %s: its drawing's own" % body.global_position)
		seen[shade.art] = true
	check_equal(seen.size(), 2, "both are met")


## A passage between two states (`PropStateLook.passages`) leaves the shade as it was; the state's look eases it.
func test_a_passage_leaves_the_shade_as_it_was() -> void:
	var hedge: PropBase = (load("res://content/props/hedge/hedge.tres") as PropBase).duplicate()
	var tall: PropStateLook = hedge.look_of(&"tall")
	var cut: PropStateLook = hedge.look_of(&"cut").duplicate()
	var passage: PropStateLook = tall.duplicate()
	passage.casts = 0.0
	var strip: PropLayer = passage.layers[0].duplicate()
	passage.layers = [strip]
	cut.passages = [passage]
	hedge.looks = [tall, cut]
	var body: Actor = _barrel(hedge)
	var shade := _in_group(body, CastShade.GROUP)[0] as CastShade
	_enter(body, &"cut")
	check_equal(_look(body).shown, passage, "the passage plays")
	check_equal(shade.height, tall.casts, "the shade as tall as before")
	for i in 60:
		_look(body)._process(0.05)
	check_equal(_look(body).shown, cut, "then the cut look")
	check_equal(shade.height, cut.casts, "and its short shade")


## The gardens' statue pours; at Low effects its water stands still where it was, as the floor's calm liquids do, and
## runs on from there.
func test_quiet_water_holds_its_frame_while_the_waters_stand() -> void:
	var body: Actor = _barrel(load("res://content/props/garden_spout/garden_spout.tres") as PropBase)
	var look: PropLook = _look(body)
	var strips: Array[int] = [1, 2]
	var frames: Callable = func() -> Array:
		return strips.map(func(at: int) -> int: return (look.get_node("Layer%d" % at) as Sprite2D).frame)
	for i in 20:
		look._process(1.0 / 60.0)
	var ran: Array = frames.call()
	check(ran[0] > 0 and ran[1] > 0, "the bowl's rings and the stream run (%s)" % [ran])
	PropLayer.waters_move = false
	# Long enough that a clock which drifted would step a frame.
	var stood: bool = true
	for i in 20000:
		look._process(1.0 / 60.0)
		stood = stood and frames.call() == ran
	check(stood, "held on the frames they were on")
	PropLayer.waters_move = true
	look._process(1.0 / 60.0)
	var on: Array = frames.call()
	check(on[0] - ran[0] in [0, 1] and on[1] - ran[1] in [0, 1], "and on from there, no jump (%s)" % [on])
