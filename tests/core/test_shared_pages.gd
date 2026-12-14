extends "res://tests/support/suite.gd"
## The shared texture pages (core/base/texture_page.gd, "The shared pages"; the drawing audit's
## follow-up, 2026-12-14): the small art of every foe kind, prop and room's decal packed onto a few
## pages behind the loading screen (core/loading/shared_page_task.gd), so the y-sorted bodies of any
## kind batch. Each region holds its texture's own pixels at its own size and detail (the same
## picture); foes of two kinds, a prop's layer and a laid decal draw from one page; the ground art
## stays off it; a texture on no page draws as it is.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SharedPageTask := preload("res://core/loading/shared_page_task.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const ImpData: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const HuskData: EnemyBase = preload("res://content/enemies/bone_husk/bone_husk.tres")
const Pillar: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const Arena01: PackedScene = preload("res://content/rooms/crypt/arena_01.tscn")

var _world: AiFixture


func before_each() -> void:
	TexturePage.forget_shared()
	TexturePage._made.clear()
	SharedPageTask.built = false
	SharedPageTask.build_now(root)
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()
	TexturePage.forget_shared()
	TexturePage._made.clear()
	SharedPageTask.built = false


func _rgba(texture: Texture2D) -> PackedByteArray:
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image.get_data()


func _page_of(texture: Texture2D) -> Texture2D:
	return (texture as AtlasTexture).atlas if texture is AtlasTexture else null


func test_the_task_builds_one_page_of_the_content_s_own_pixels() -> void:
	check(SharedPageTask.built, "built")
	check_equal(TexturePage.shared_pages.size(), 1, "the content's small art fits one page")
	check(TexturePage.shared_pages[0].get_width() <= TexturePage.SHARED_SIDE and TexturePage.shared_pages[0].get_height() <= TexturePage.SHARED_SIDE, "no bigger than WebGL 2 promises")
	var count: int = 0
	for source: Texture2D in TexturePage._shared.keys():
		var region: Texture2D = TexturePage.shared_of(source)
		check(region is AtlasTexture and region != source, "%s on the page" % source.resource_path)
		check_equal(region.get_size(), source.get_size(), "%s: its own size" % source.resource_path)
		check_equal(ArtDetail.of(region), ArtDetail.of(source), "%s: its own detail" % source.resource_path)
		check(TexturePage.pixels_of(region).get_data() == _rgba(source), "%s: its own pixels" % source.resource_path)
		check(not source.resource_path.begins_with("res://art/grounds/"), "no ground art: %s" % source.resource_path)
		count += 1
	check(count > 20, "the foes', props' and decals' art (%d)" % count)


func test_foes_of_two_kinds_draw_from_one_page() -> void:
	var imp: Actor = _world.imp()
	var husk: Actor = _world.enemy(HuskData.scene, HuskData, Vector2(64.0, 0.0))
	var page: Texture2D = _page_of((imp.get_node(^"Sprite") as Sprite2D).texture)
	check(page != null and TexturePage.shared_pages.has(page), "the imp's body is on the shared page")
	check(_page_of((husk.get_node(^"Sprite") as Sprite2D).texture) == page, "the husk's body on the same page")
	for body: Actor in [imp, husk]:
		for layer: Texture2D in (body.get_node(^"Face") as Face).layer_textures():
			check(_page_of(layer) == page, "%s's face on the same page" % body.name)


func test_a_prop_s_layer_and_a_laid_decal_draw_from_it_too() -> void:
	var layer: PropLayer = Pillar.looks[0].layers[0]
	var sprite := Sprite2D.new()
	own(sprite)
	layer.dress(sprite)
	check(TexturePage.shared_pages.has(_page_of(sprite.texture)), "a pillar's layer drawn from the shared page")
	check(TexturePage.source_of(sprite.texture) == layer.texture, "a copy of its own art")
	var layout: Node = own(Arena01.instantiate())
	var floor_textures: Array[Texture2D] = []
	var floor_node: Node = layout.get_node_or_null(^"Floor")
	if floor_node != null:
		for node: Node in floor_node.find_children("*", "Sprite2D", true, false):
			floor_textures.append((node as Sprite2D).texture)
	var changed: int = GroundLayoutScript.share_decals(layout)
	check(changed > 0, "the room's decals put on the page (%d)" % changed)
	if floor_node != null:
		var nodes: Array[Node] = floor_node.find_children("*", "Sprite2D", true, false)
		for i in nodes.size():
			check((nodes[i] as Sprite2D).texture == floor_textures[i], "the floor's art is left as it is")


func test_with_no_pages_everything_draws_as_it_is() -> void:
	TexturePage.forget_shared()
	TexturePage._made.clear()
	var layer: PropLayer = Pillar.looks[0].layers[0]
	check(TexturePage.shared_of(layer.texture) == layer.texture, "a texture on no page is itself")
	var sprite := Sprite2D.new()
	own(sprite)
	layer.dress(sprite)
	check(sprite.texture == layer.texture, "dressed with its own art")
	var imp: Actor = _world.imp()
	var body: Texture2D = (imp.get_node(^"Sprite") as Sprite2D).texture
	check(body is AtlasTexture and not TexturePage.shared_pages.has(_page_of(body)), "a kind's own page, as before")
