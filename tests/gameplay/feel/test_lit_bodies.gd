extends "res://tests/support/suite.gd"
## What the spells' light is drawn through (gameplay/feel/lit_bodies.gd, `LitArt`; the owner, 2026-12-26) and how
## strongly by place (`RoomLights.glow_in`, `RoomBase.spell_glow`; `WorldGlow.uncover`): a body's own sprites are
## lit, its eyes, warnings and drawn shadows are not, and nothing is left behind with "Dynamic lighting" off.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const WorldGlowScript := preload("res://gameplay/feel/world_glow.gd")
const GlowScript := preload("res://gameplay/feel/spell_glow.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")

var _world: Fixture = null
var _lit: LitBodiesScript = null


func before_each() -> void:
	_world = Fixture.new(root)
	_lit = LitBodiesScript.new()


func after_each() -> void:
	_lit.let_go()
	_world.free_all()


static func _sprite(under: Node, z: int = 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.z_index = z
	under.add_child(sprite)
	return sprite


func _step(frames: int = 1) -> void:
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, null)
	for frame in frames:
		_lit.step(_world.table.view, near)


func test_a_bodys_own_sprites_are_lit_and_its_eyes_and_warnings_are_not() -> void:
	var body: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var staff: Sprite2D = _sprite(body)
	var hat: Sprite2D = _sprite(staff)
	var face := Face.new()
	body.add_child(face)
	var eyes: Sprite2D = _sprite(face)
	var warning: Sprite2D = _sprite(body, RoomBase.LIT_Z)
	var under: Sprite2D = _sprite(body, -1)
	var shade: Sprite2D = _sprite(body)
	shade.add_to_group(LightSpot.DRAWN_SHADOW)
	_step()
	check(staff.has_meta(LitArt.META) and hat.has_meta(LitArt.META), "the staff and its hat are lit")
	check(staff.material == null, "and its material stays null")
	check(not eyes.has_meta(LitArt.META), "the eyes keep their colour")
	check(not warning.has_meta(LitArt.META), "a warning over the dark is left out")
	check(not under.has_meta(LitArt.META) and not shade.has_meta(LitArt.META), "what lies under, and a drawn shadow, too")


func test_what_a_body_takes_up_later_is_lit_soon() -> void:
	var body: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	_step()
	var late: Sprite2D = _sprite(body)
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, null)
	check(near.mover_count > 0, "it moves")
	for frame in LitBodiesScript.LOOK_AGAIN * near.mover_count + 1:
		_lit.step(_world.table.view, near)
	check(late.has_meta(LitArt.META), "found within a round")


func test_nothing_is_left_lit_with_the_light_off() -> void:
	var body: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var staff: Sprite2D = _sprite(body)
	_step()
	_lit.let_go()
	check(not staff.has_meta(LitArt.META), "taken off")
	LitArt.again(staff)
	check(not staff.has_meta(LitArt.META), "and not put on again")


func test_a_place_says_how_strongly_its_spells_light_it() -> void:
	check_equal(RoomLightsScript.glow_in(0.5, 0.0), Vector2.ZERO, "0: none")
	check_equal(RoomLightsScript.glow_in(0.0, 0.0), Vector2.ZERO, "nor in a dark hall")
	var dusk: Vector2 = RoomLightsScript.glow_in(0.5, 1.0)
	check(is_equal_approx(RoomLightsScript.glow_in(0.5, 0.5).x * 2.0, dusk.x), "half asked is half")
	check(RoomLightsScript.glow_in(1.0, 1.0).x < dusk.x * 0.5, "by day it is faint")
	check_equal(dusk.y, 0.0, "only a dark hall is uncovered")
	check(RoomLightsScript.glow_in(0.0, 1.0).y > 0.0, "a dark hall is")


func test_a_dark_hall_is_uncovered_after_the_carried_lights() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	var carried := CarriedLightsScript.new()
	carried.count = 2
	glow.lights.burst(Vector2(100.0, 100.0), 60.0, 1.0, 0.4, Color(1.0, 0.5, 0.2))
	for slot in glow.lights.source.size():
		glow.lights.hall[slot] = 0.0
		glow.lights.hall_to[slot] = 0.0
	glow.lights.write(1.0, 1.0 / 60.0)
	check_equal(glow.uncover(carried), 2, "a lit place: no more rows")
	glow.lights.hall.fill(1.0)
	glow.lights.hall_to.fill(1.0)
	glow.lights.write(1.02, 1.0 / 60.0)
	check_equal(glow.uncover(carried), 3, "a dark one: one a light")
	carried.count = carried.rows.size() / WorldGlowScript.SpellLightScript.STRIDE
	check_equal(glow.uncover(carried), carried.count, "never past the rows there are")
	glow.let_go()


## A beam's spell gives its light its colour and its element (it once read a member no spell has).
func test_a_beam_lights_as_its_spell() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	glow.spells = SpellsView.new()
	var beams: BeamView = glow.spells.beams()
	beams.hold_own()
	beams.hold(1, 2)
	beams.on[0] = 1
	beams.count[0] = 2
	beams.points[0] = Vector2.ZERO
	beams.points[1] = Vector2(100.0, 0.0)
	beams.reach[0] = 100.0
	var spell := CompiledSpell.new()
	spell.look = 1
	spell.tint = Color(1.0, 0.4, 0.1)
	beams.spell[0] = spell
	glow.lights.begin()
	glow._follow_beams()
	check_equal(glow.lights.kind[0], GlowScript.FIRE, "a fire beam lights as fire")
	check_equal(glow.lights.colour[0], glow._colour_of(WorldGlowScript.ActorsScript.NONE, spell.look, spell.tint), "in its spell's colour")
	glow.let_go()


func test_a_beam_lights_as_far_as_it_is_drawn() -> void:
	var glow := WorldGlowScript.new(LightGridScript.new())
	glow.spells = SpellsView.new()
	var beams: BeamView = glow.spells.beams()
	beams.hold_own()
	beams.hold(1, 3)
	beams.on[0] = 1
	beams.count[0] = 3
	beams.points[0] = Vector2.ZERO
	beams.points[1] = Vector2(100.0, 0.0)
	beams.points[2] = Vector2(300.0, 0.0)
	beams.reach[0] = 60.0
	glow.lights.begin()
	glow._follow_beams()
	check_equal(glow.lights.end[0], Vector2(60.0, 0.0), "stopped by a wall, it lights no farther")
	check_equal(glow.lights.source[1], GlowScript.NONE, "nor the stretch beyond")
	glow.new_world()
	check_equal(glow.lights.source[0], GlowScript.NONE, "another world begins dark")
	glow.let_go()


## A body, the parts that draw with its material and its face wear one paint where the shared page tells how each is lit:
## a paint for each was a draw call wherever two overlapped (2026-12-27: 25 a frame in the castle's Kitchen).
func test_what_is_on_a_shared_page_wears_one_paint() -> void:
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	_lit.reads_pages = true
	var place: StringName = TexturePage.shared_places()[0]
	var foe: Texture2D = TexturePage.shared_of(load("res://content/enemies/ember_imp/rod@2x.png") as Texture2D, place)
	check_equal(TexturePage.lit_as(foe), TexturePage.Lit.CREATURE, "on the page")
	var body: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var holder: Sprite2D = _sprite(body)
	var part: Sprite2D = _sprite(holder)
	part.use_parent_material = true
	part.texture = foe
	var other: Sprite2D = _sprite(body)
	var stray: Sprite2D = _sprite(other)
	stray.use_parent_material = true
	stray.texture = Face.EYES_SHEET
	var face := Face.new()
	body.add_child(face)
	var eyes: Sprite2D = _sprite(face)
	eyes.texture = TexturePage.shared_of(Face.EYES_SHEET, place)
	_step()
	check_equal(holder.get_meta(LitArt.META), LitBodiesScript.PAGED, "a body for its parts")
	check_equal(eyes.get_meta(LitArt.META), LitBodiesScript.PAGED, "its eyes the same")
	check_equal(other.get_meta(LitArt.META), LitBodiesScript.CREATURE, "with a part on no page: a creature's")
	_lit.numbered = true
	_step(LitBodiesScript.LOOK_AGAIN * 2 + 1)
	check(holder.get_meta(LitArt.META) == LitBodiesScript.NUMBERED and eyes.get_meta(LitArt.META) == LitBodiesScript.NUMBERED, "with its number, its eyes too")
	_lit.numbered = false
	_lit.reads_pages = false
	_step(LitBodiesScript.LOOK_AGAIN * 2 + 1)
	check(holder.get_meta(LitArt.META) == LitBodiesScript.CREATURE and not eyes.has_meta(LitArt.META), "the desktop's: as with no page")
	_lit.reads_pages = true
	_step(LitBodiesScript.LOOK_AGAIN * 2 + 1)
	check(holder.get_meta(LitArt.META) == LitBodiesScript.PAGED and eyes.has_meta(LitArt.META), "one paint again")
	part.texture = Face.EYES_SHEET
	eyes.texture = Face.EYES_SHEET
	_step(LitBodiesScript.LOOK_AGAIN * 2 + 1)
	check_equal(holder.get_meta(LitArt.META), LitBodiesScript.CREATURE, "off the page: a creature's again")
	check(not eyes.has_meta(LitArt.META), "and the eyes are left out")
	TexturePage.forget_shared()
	SharedPageTask.built = false


## The rooms' long shades lie on a body where no spell's light is on too: only LIT_BODY's own gate, which asks for
## either, stands before them in its shaders.
func test_the_shades_need_no_spell_light() -> void:
	for named: String in ["lit_body", "lit_body_numbered"]:
		var code: String = FileAccess.get_file_as_string("res://gameplay/feel/%s.gdshader" % named)
		check(code.contains("LIT_BODY(") and not code.contains("glow_view.w"), "%s asks for no light itself" % named)
	check(FileAccess.get_file_as_string("res://gameplay/feel/lit_body.gdshaderinc").contains("glow_view.w > 0.5 || room_shade_on > 1.0"), "the gate asks for either")
