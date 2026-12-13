extends "res://tests/support/suite.gd"
## The light's readers in each view (gameplay/feel/view_readers.gd): their copies for the third and
## fourth views follow their items, and the views' materials their items' materials, only where
## something changed (the perf plan's F2, 2026-11-28), and never miss a change: what an item shows,
## a uniform set (handed to every view's material where it is set, `set_uniform`: the perf plan's
## F2b), a view coming back with a uniform set while it was away, a reader gone between others.
const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")

var _readers: ViewReadersScript
var _material: ShaderMaterial
var _holder: Node2D
var _views: Array[Viewport] = []


func before_each() -> void:
	_readers = ViewReadersScript.new()
	_material = ShaderMaterial.new()
	_material.shader = preload("res://gameplay/feel/mote.gdshader")
	_holder = own(Node2D.new()) as Node2D
	root.add_child(_holder)
	_views.clear()
	for k in 4:
		var view := own(SubViewport.new()) as SubViewport
		view.size = Vector2i(320 + k, 180)
		view.disable_3d = true
		root.add_child(view)
		view.canvas_transform = Transform2D(0.0, Vector2(10.0 * float(k), 0.0))
		_views.append(view)
	_readers.watch(_material, null)


func after_each() -> void:
	_readers.clear()


func _item(z: int = 0) -> MultiMeshInstance2D:
	var item := MultiMeshInstance2D.new()
	item.material = _material
	item.z_index = z
	_holder.add_child(item)
	_readers.take(item)
	return item


func _follow(count: int) -> void:
	_readers.use(count)
	_readers.follow(_views.slice(0, count))


func test_nothing_changed_nothing_is_followed() -> void:
	_item(1)
	_item(2)
	_follow(4)
	check_equal(_readers.made, 4, "two copies a reader")
	var followed: int = _readers.followed
	_follow(4)
	_follow(4)
	check_equal(_readers.followed, followed, "a frame with nothing changed touches no copy")


func test_what_an_item_shows_reaches_its_copies() -> void:
	var item: MultiMeshInstance2D = _item(1)
	var other: MultiMeshInstance2D = _item(5)
	_follow(4)
	var followed: int = _readers.followed
	item.z_index = 7
	item.position = Vector2(3.0, 4.0)
	item.modulate = Color(0.5, 0.25, 1.0, 1.0)
	item.self_modulate = Color(1.0, 0.0, 0.0, 0.5)
	item.multimesh = BatchesScript.multimesh()
	item.texture = PlaceholderTexture2D.new()
	# Its place, z, colours and MultiMesh have no signal: their writer tells (F2c).
	ViewReadersScript.mark_changed(item)
	_follow(4)
	check_equal(_readers.followed - followed, 2, "only the changed item's two copies followed")
	for view in [2, 3]:
		var copy := _readers.copy_of(item, view) as MultiMeshInstance2D
		check_equal(copy.z_index, 7, "view %d's copy at the item's z" % view)
		check_equal(copy.position, Vector2(3.0, 4.0), "and its place")
		check_equal(copy.modulate, item.modulate, "and its modulate")
		check_equal(copy.self_modulate, item.self_modulate, "and its self modulate")
		check(copy.multimesh == item.multimesh and copy.texture == item.texture, "and its MultiMesh and texture")
		check_equal((_readers.copy_of(other, view) as CanvasItem).z_index, 5, "the other's copy untouched")
	item.visible = false
	_follow(4)
	check(not (_readers.copy_of(item, 2) as CanvasItem).visible and not (_readers.copy_of(item, 3) as CanvasItem).visible, "a hidden item's copies are hidden")
	item.visible = true
	_follow(4)
	check((_readers.copy_of(item, 3) as CanvasItem).visible, "and shown again")


func test_fewer_views_hide_copies_and_more_show_them() -> void:
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	_follow(3)
	check((_readers.copy_of(item, 2) as CanvasItem).visible, "three views: the third's copy shown")
	check(not (_readers.copy_of(item, 3) as CanvasItem).visible, "the fourth's hidden")
	_follow(2)
	check(not (_readers.copy_of(item, 2) as CanvasItem).visible, "two views: no copy shown")
	_follow(4)
	check((_readers.copy_of(item, 2) as CanvasItem).visible and (_readers.copy_of(item, 3) as CanvasItem).visible, "four again: both shown")


func test_a_uniform_set_reaches_every_view_material() -> void:
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	ViewReadersScript.set_uniform(_material, &"sim_time", 12.5)
	_follow(4)
	for view in [2, 3]:
		var own := (_readers.copy_of(item, view) as CanvasItem).material as ShaderMaterial
		check_equal(own.get_shader_parameter(&"sim_time"), 12.5, "view %d's material has the uniform set" % view)
		check_equal(int(own.get_shader_parameter(ViewReadersScript.VIEW_ID)), view, "and still names its view")


func test_what_was_set_before_a_view_s_material_is_made_is_in_it() -> void:
	ViewReadersScript.set_uniform(_material, &"lit_hue", 0.75)
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	var own := (_readers.copy_of(item, 3) as CanvasItem).material as ShaderMaterial
	check_equal(own.get_shader_parameter(&"lit_hue"), 0.75, "made as a copy of the material as it stands")
	check_equal(_readers.unhanded(), 0, "nothing set past set_uniform")


func test_a_uniform_set_past_set_uniform_is_told() -> void:
	# Nothing is read back a frame: a plain set reaches the material alone, and `unhanded` tells it.
	_item()
	_follow(4)
	_material.set_shader_parameter(&"sim_time", 9.0)
	_follow(4)
	check_equal(_readers.unhanded(), 2, "the two views' materials miss it, and it is told")


func test_a_material_let_go_is_set_alone() -> void:
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	var own := (_readers.copy_of(item, 2) as CanvasItem).material as ShaderMaterial
	_readers.forget(_material)
	ViewReadersScript.set_uniform(_material, &"sim_time", 5.0)
	check_equal(_material.get_shader_parameter(&"sim_time"), 5.0, "the material set")
	check(own.get_shader_parameter(&"sim_time") != 5.0, "its old view's material not")


func test_a_view_back_takes_what_was_set_while_it_was_away() -> void:
	# The fourth view's material is not copied to while three views are drawn: back at four, it takes
	# what was set meanwhile, though the material itself has not changed since the frame before.
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	_follow(3)
	ViewReadersScript.set_uniform(_material, &"sim_time", 3.0)
	_follow(3)
	_follow(4)
	var fourth := (_readers.copy_of(item, 3) as CanvasItem).material as ShaderMaterial
	check_equal(fourth.get_shader_parameter(&"sim_time"), 3.0, "the fourth view's material caught up")
	# The same at two views (nothing copied at all) and back.
	_follow(2)
	ViewReadersScript.set_uniform(_material, &"sim_time", 4.0)
	_follow(2)
	_follow(4)
	for view in [2, 3]:
		var own := (_readers.copy_of(item, view) as CanvasItem).material as ShaderMaterial
		check_equal(own.get_shader_parameter(&"sim_time"), 4.0, "view %d's material caught up from two views" % view)


func test_a_reader_gone_between_others_keeps_the_rest_followed() -> void:
	var first: MultiMeshInstance2D = _item(1)
	var second: MultiMeshInstance2D = _item(2)
	var third: MultiMeshInstance2D = _item(3)
	var fourth: MultiMeshInstance2D = _item(4)
	_follow(4)
	# The second of four goes: what the others showed is kept in their own places.
	_readers.release(second)
	second.queue_free()
	first.z_index = 10
	Actor.set_local_place_of(third, Vector2(9.0, 0.0))
	fourth.modulate = Color(0.0, 1.0, 0.0, 1.0)
	for told: CanvasItem in [first, third, fourth]:
		ViewReadersScript.mark_changed(told)
	_follow(4)
	check_equal(_readers.items().size(), 3, "three readers left")
	check_equal((_readers.copy_of(first, 3) as CanvasItem).z_index, 10, "the first's copies follow it")
	check_equal((_readers.copy_of(third, 2) as Node2D).position, Vector2(9.0, 0.0), "the third's too")
	check_equal((_readers.copy_of(fourth, 3) as CanvasItem).modulate, Color(0.0, 1.0, 0.0, 1.0), "and the fourth's")
	# Set back to what an item showed before: followed again, not mistaken for another's.
	Actor.set_local_place_of(third, Vector2.ZERO)
	ViewReadersScript.mark_changed(third)
	_follow(4)
	check_equal((_readers.copy_of(third, 3) as Node2D).position, Vector2.ZERO, "the third's back in place")
	var followed: int = _readers.followed
	_follow(4)
	check_equal(_readers.followed, followed, "and then rest")


func test_the_shared_views_keys_follow_the_views() -> void:
	_item()
	_follow(2)
	check(bool(_material.get_shader_parameter(ViewReadersScript.SHARED_ON)), "two views told apart")
	check_equal(_material.get_shader_parameter(ViewReadersScript.SHARED_SIZES[1]), Vector2(321.0, 180.0), "the second view's size")
	(_views[1] as SubViewport).canvas_transform = Transform2D(0.0, Vector2(77.0, 5.0))
	_follow(2)
	var shown: Viewport = _views[1]
	check_equal(_material.get_shader_parameter(ViewReadersScript.SHARED_KEYS[1]), ViewReadersScript.key_of(shown.global_canvas_transform * shown.canvas_transform), "a view moved: its key handed")
	var later := ShaderMaterial.new()
	later.shader = _material.shader
	_readers.watch(later, null)
	check_equal(later.get_shader_parameter(ViewReadersScript.SHARED_KEYS[1]), _material.get_shader_parameter(ViewReadersScript.SHARED_KEYS[1]), "a material watched later is handed the keys at once")
	_follow(0)
	check(not bool(_material.get_shader_parameter(ViewReadersScript.SHARED_ON)), "one picture: no view told apart")



func test_a_reader_gone_leaves_no_others_place_seen_in_its_own() -> void:
	_gone_between(true)


func test_a_reader_gone_leaves_no_others_colour_seen_in_its_own() -> void:
	_gone_between(false)


## Readers alike but for their place and colour, the second gone: the first moved onto the second's
## place (`place`) or given its colour, alone, must still be followed. Had the second's kept values
## stayed in the first's slot, the first would be taken for unchanged.
func _gone_between(place: bool) -> void:
	var places: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(2.0, 0.0), Vector2(3.0, 0.0)]
	var colors: Array[Color] = [Color(1.0, 0.0, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Color(0.0, 0.0, 1.0, 1.0)]
	var made: Array[MultiMeshInstance2D] = []
	for k in 3:
		var item: MultiMeshInstance2D = _item()
		item.position = places[k]
		item.modulate = colors[k]
		item.self_modulate = colors[k]
		made.append(item)
	_follow(4)
	_readers.release(made[1])
	made[1].queue_free()
	if place:
		made[0].position = places[1]
	else:
		made[0].modulate = colors[1]
		made[0].self_modulate = colors[1]
	ViewReadersScript.mark_changed(made[0])
	_follow(4)
	var copy := _readers.copy_of(made[0], 3) as Node2D
	check_equal(copy.position, places[1] if place else places[0], "the first's copy at the first's place")
	check_equal(copy.modulate, colors[0] if place else colors[1], "in its colour")
	check_equal(copy.self_modulate, colors[0] if place else colors[1], "and self colour")
	check_equal((_readers.copy_of(made[2], 2) as Node2D).position, places[2], "the third's copy where it was")


## What the full follow of every frame (before F2) would leave: every copy as its item, shown only for
## the views drawn, and every view's material holding its item material's uniforms.
func _check_followed(count: int, step: int) -> int:
	var wrong: int = 0
	for item: CanvasItem in _readers.items():
		var batch := item as MultiMeshInstance2D
		for view in range(ViewReadersScript.SHARED, ViewReadersScript.VIEWS_MOST):
			var copy := _readers.copy_of(item, view) as MultiMeshInstance2D
			if copy == null:
				continue
			var shown: bool = view < count and item.visible
			if copy.visible != shown:
				wrong += 1
			if not shown:
				continue
			if copy.z_index != batch.z_index or copy.transform != batch.transform or copy.modulate != batch.modulate or copy.self_modulate != batch.self_modulate or copy.multimesh != batch.multimesh or copy.texture != batch.texture:
				wrong += 1
			var own := copy.material as ShaderMaterial
			for named: StringName in [&"sim_time", &"lit_hue", &"light_on"]:
				if own.get_shader_parameter(named) != _material.get_shader_parameter(named):
					wrong += 1
	if wrong > 0:
		check(false, "step %d: %d copies or uniforms not as the full follow leaves them" % [step, wrong])
	return wrong


func test_random_changes_leave_what_the_full_follow_leaves() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 20261128
	var meshes: Array[MultiMesh] = [BatchesScript.multimesh(), BatchesScript.multimesh()]
	var items: Array[MultiMeshInstance2D] = []
	for k in 6:
		items.append(_item(k))
	var count: int = 4
	var wrong: int = 0
	for step in 400:
		var roll: int = dice.randi_range(0, 11)
		var item: MultiMeshInstance2D = items[dice.randi_range(0, items.size() - 1)] if not items.is_empty() else null
		match roll:
			0:
				count = dice.randi_range(0, 4)
			1:
				if item != null:
					item.z_index = dice.randi_range(-3, 3)
					ViewReadersScript.mark_changed(item)
			2:
				if item != null:
					item.position = Vector2(float(dice.randi_range(-2, 2)), 0.0)
					ViewReadersScript.mark_changed(item)
			3:
				if item != null:
					item.modulate = Color(float(dice.randi_range(0, 1)), 1.0, 1.0, 1.0)
					ViewReadersScript.mark_changed(item)
			4:
				if item != null:
					item.self_modulate = Color(1.0, float(dice.randi_range(0, 1)), 1.0, 1.0)
					ViewReadersScript.mark_changed(item)
			5:
				if item != null:
					item.visible = not item.visible
			6:
				if item != null:
					item.multimesh = meshes[dice.randi_range(0, 1)]
					ViewReadersScript.mark_changed(item)
			7:
				ViewReadersScript.set_uniform(_material, &"sim_time", float(dice.randi_range(0, 3)))
			8:
				ViewReadersScript.set_uniform(_material, &"lit_hue", float(dice.randi_range(0, 2)) * 0.25)
			9:
				ViewReadersScript.set_uniform(_material, &"light_on", dice.randi_range(0, 1) == 1)
			10:
				if item != null and items.size() > 2:
					items.erase(item)
					_readers.release(item)
					item.free()
			11:
				if items.size() < 8:
					items.append(_item(dice.randi_range(0, 3)))
		_follow(count)
		wrong += _check_followed(count, step)
		if wrong > 0:
			break
	check_equal(wrong, 0, "400 frames of random changes: the copies and their materials as the full follow leaves them")


func test_a_reader_moved_among_its_siblings_takes_its_copies_along() -> void:
	var first: MultiMeshInstance2D = _item()
	var second: MultiMeshInstance2D = _item()
	_follow(4)
	_holder.move_child(second, 0)
	_follow(4)
	check_equal((_readers.copy_of(second, 2) as Node).get_index(), second.get_index() + 1, "the third view's copy just after its moved reader")
	check_equal((_readers.copy_of(second, 3) as Node).get_index(), second.get_index() + 2, "the fourth's after it")
	check_equal((_readers.copy_of(first, 2) as Node).get_index(), first.get_index() + 1, "the other reader's copies still just after it")


func test_a_control_reader_s_copies_follow_its_place_and_size() -> void:
	var rect := ColorRect.new()
	rect.material = _material
	_holder.add_child(rect)
	_readers.take(rect)
	_follow(4)
	rect.position = Vector2(5.0, 6.0)
	rect.size = Vector2(40.0, 30.0)
	_follow(4)
	for view in [2, 3]:
		var copy := _readers.copy_of(rect, view) as Control
		check_equal(copy.position, Vector2(5.0, 6.0), "view %d's copy at the rect's place" % view)
		check_equal(copy.size, Vector2(40.0, 30.0), "and its size")
	var followed: int = _readers.followed
	_follow(4)
	check_equal(_readers.followed, followed, "then rests")


## Only the items told changed are looked at (the perf plan's F2c): a frame where nothing is told
## looks at none, whatever the views.
func test_a_frame_with_nothing_told_looks_at_no_item() -> void:
	for k in 6:
		_item(k)
	_follow(4)
	var looked: int = _readers.looked_at
	_follow(4)
	_follow(4)
	check_equal(_readers.looked_at, looked, "nothing told: no item looked at")
	_follow(3)
	check_equal(_readers.looked_at - looked, 6, "the views drawn changed: every item looked at once")


## Every kind of change reaches the copies: those with a signal of their own by themselves (visible,
## a sprite's texture, a control's place and size, the order among siblings), the rest (place, z,
## top level, colours, material, MultiMesh, a sprite's region and offset) once told by `mark_changed`, as their writers do; a
## change of those untold is not followed (the contract `cover_flat.gd` and `placed_motes.gd` keep).
func test_every_kind_of_change_is_caught() -> void:
	var batch: MultiMeshInstance2D = _item()
	var sprite := Sprite2D.new()
	sprite.material = _material
	_holder.add_child(sprite)
	_readers.take(sprite)
	var rect := ColorRect.new()
	rect.material = _material
	_holder.add_child(rect)
	_readers.take(rect)
	_follow(4)
	var by_signal: Array[Callable] = [
		func() -> void: batch.texture = PlaceholderTexture2D.new(),
		func() -> void: sprite.texture = PlaceholderTexture2D.new(),
		func() -> void: rect.position += Vector2(3.0, 1.0),
		func() -> void: rect.size += Vector2(2.0, 5.0),
		func() -> void: _holder.move_child(sprite, 0),
		func() -> void: batch.visible = false,
		func() -> void: batch.visible = true,
	]
	for k in by_signal.size():
		by_signal[k].call()
		_follow(4)
		check_equal(_check_followed_all(), 0, "a change with a signal of its own (%d) reaches the copies untold" % k)
	var other := ShaderMaterial.new()
	other.shader = preload("res://gameplay/feel/mist.gdshader")
	_readers.watch(other, null)
	var told: Array[Callable] = [
		func() -> void: batch.position += Vector2(4.0, 0.0),
		func() -> void: sprite.scale = Vector2(2.0, 2.0),
		func() -> void: batch.z_index += 1,
		func() -> void: batch.top_level = not batch.top_level,
		func() -> void: batch.modulate = Color(0.5, 1.0, 1.0, 1.0),
		func() -> void: batch.self_modulate = Color(1.0, 0.5, 1.0, 1.0),
		func() -> void: batch.multimesh = BatchesScript.multimesh(),
		func() -> void: sprite.material = other,
		func() -> void: sprite.region_enabled = true,
		func() -> void: sprite.region_rect = Rect2(1.0, 2.0, 3.0, 4.0),
		func() -> void: sprite.offset = Vector2(1.0, 2.0),
	]
	for k in told.size():
		told[k].call()
		_follow(4)
		var untold: int = _check_followed_all()
		check(untold > 0, "a change with no signal (%d) untold is not followed" % k)
		for item: CanvasItem in [batch, sprite, rect]:
			ViewReadersScript.mark_changed(item)
		_follow(4)
		check_equal(_check_followed_all(), 0, "and once told it reaches the copies (%d)" % k)


## How many copies of the views drawn (4) differ from their items: place, z, top level, colours,
## material's shader, MultiMesh, texture, a control's place and size, the place just after it.
func _check_followed_all() -> int:
	var wrong: int = 0
	for item: CanvasItem in _readers.items():
		for view in [2, 3]:
			var copy: CanvasItem = _readers.copy_of(item, view)
			if copy == null:
				continue
			if copy.visible != item.visible:
				wrong += 1
			if not item.visible:
				# A hidden copy is not followed (as before F2c): it follows once its item is shown.
				continue
			if copy.z_index != item.z_index or copy.top_level != item.top_level or copy.modulate != item.modulate or copy.self_modulate != item.self_modulate:
				wrong += 1
			if (copy.material as ShaderMaterial) != _readers_material(item, view):
				wrong += 1
			if copy.get_index() != item.get_index() + view - ViewReadersScript.SHARED + 1:
				wrong += 1
			if item is Node2D and (copy as Node2D).transform != (item as Node2D).transform:
				wrong += 1
			if item is MultiMeshInstance2D and ((copy as MultiMeshInstance2D).multimesh != (item as MultiMeshInstance2D).multimesh or (copy as MultiMeshInstance2D).texture != (item as MultiMeshInstance2D).texture):
				wrong += 1
			if item is Sprite2D and (copy as Sprite2D).texture != (item as Sprite2D).texture:
				wrong += 1
			if item is Sprite2D and ((copy as Sprite2D).region_enabled != (item as Sprite2D).region_enabled or (copy as Sprite2D).region_rect != (item as Sprite2D).region_rect or (copy as Sprite2D).offset != (item as Sprite2D).offset):
				wrong += 1
			if item is Control and ((copy as Control).position != (item as Control).position or (copy as Control).size != (item as Control).size):
				wrong += 1
	return wrong


## View `view`'s material for `item`'s (a copy's material is a copy of its item's, `light_view_id`
## its view): read as what the readers hold for it.
func _readers_material(item: CanvasItem, view: int) -> ShaderMaterial:
	var copy: CanvasItem = _readers.copy_of(item, view)
	var own := copy.material as ShaderMaterial
	if own == null or own.shader != (item.material as ShaderMaterial).shader or int(own.get_shader_parameter(ViewReadersScript.VIEW_ID)) != view:
		return null
	return own


## A reader let go, or every one (`clear`), is heard no more: its signals and its parent's are
## disconnected, and `mark_changed` reaches this object no more.
func test_a_reader_let_go_is_heard_no_more() -> void:
	var item: MultiMeshInstance2D = _item()
	_follow(4)
	check(item.visibility_changed.get_connections().size() > 0, "a reader's visibility is heard")
	_readers.take(item)
	var connections: int = item.visibility_changed.get_connections().size()
	_readers.take(item)
	check_equal(item.visibility_changed.get_connections().size(), connections, "taken again: not heard twice")
	_readers.release(item)
	check_equal(item.visibility_changed.get_connections().size(), 0, "let go: heard no more")
	var heard: Callable = _readers._mark_children.bind(_holder)
	check(_holder.child_order_changed.is_connected(heard), "its parent's order still heard while the readers watch")
	_readers.clear()
	check(not _holder.child_order_changed.is_connected(heard), "cleared: the parent heard no more")
	check(not ViewReadersScript._watching.has(_readers), "and mark_changed reaches it no more")



## A reader's parent and its copies freed before the readers let go of them (a test's or a room's
## teardown before the light's `clear`): `clear` lets go of what is left and casts nothing freed
## (#1020 printed "Trying to cast a freed object" there).
func test_a_parent_and_copies_freed_before_clear_are_let_go_quietly() -> void:
	var parent := Node2D.new()
	root.add_child(parent)
	var item := MultiMeshInstance2D.new()
	item.material = _material
	parent.add_child(item)
	_readers.take(item)
	_follow(4)
	check(_readers.copy_of(item, 3) != null, "the item has its copies")
	# Its copies and its parent freed first, the item not yet let go (no node_removed heard).
	for view in [2, 3]:
		_readers.copy_of(item, view).free()
	parent.free()
	_readers.clear()
	check(_readers.items().is_empty(), "every reader let go")


## A reader and a copy of another freed without being let go (no `release`): the frames after look
## past them (`follow`, `use`, a sibling moved, `forget`) and `clear` lets them go, casting nothing
## freed.
func test_readers_freed_unreleased_are_passed_over_by_every_frame() -> void:
	var gone: MultiMeshInstance2D = _item(1)
	var kept: MultiMeshInstance2D = _item(2)
	_follow(4)
	_readers.copy_of(kept, 3).free()
	gone.free()
	_follow(3)
	_follow(4)
	_holder.move_child(kept, 0)
	_follow(4)
	check(_readers.copy_of(kept, 2) != null and (_readers.copy_of(kept, 2) as Node).get_index() == kept.get_index() + 1, "the kept reader's copy still just after it")
	_readers.forget(_material)
	check(_readers.items().is_empty(), "forgetting the material lets every reader go")



## Materials watched together (`watch_all`: a cover's flat looks laid together) take the items in the
## tree drawn with any of them in one walk; with `under` (materials just made for one branch: a mist,
## the cover's flat looks) only that branch is walked, and a branch not in the tree is walked as its
## nodes come (`take`).
func test_materials_watched_together_take_their_items_in_one_walk() -> void:
	var made: Array[ShaderMaterial] = []
	for n in 3:
		var material := ShaderMaterial.new()
		material.shader = _material.shader
		made.append(material)
	var drawn: Array[CanvasItem] = []
	for material in made:
		var item := own(Sprite2D.new()) as Sprite2D
		item.material = material
		_holder.add_child(item)
		drawn.append(item)
	_readers.watch_all(made, root.get_tree())
	for item in drawn:
		check(_readers._items.has(item), "an item drawn with one of the materials is taken")
	# A branch named: only its items, though another drawn with the same fresh material stands outside.
	var fresh := ShaderMaterial.new()
	fresh.shader = _material.shader
	var branch := own(Node2D.new()) as Node2D
	_holder.add_child(branch)
	var inside := own(Sprite2D.new()) as Sprite2D
	inside.material = fresh
	branch.add_child(inside)
	var outside := own(Sprite2D.new()) as Sprite2D
	outside.material = fresh
	_holder.add_child(outside)
	_readers.watch(fresh, root.get_tree(), branch)
	check(_readers._items.has(inside), "the branch's item is taken")
	check(not _readers._items.has(outside), "and only the branch is walked")
	# A branch not in the tree: nothing walked now, its item taken as it comes.
	var later := ShaderMaterial.new()
	later.shader = _material.shader
	var away := own(Node2D.new()) as Node2D
	var coming := own(Sprite2D.new()) as Sprite2D
	coming.material = later
	away.add_child(coming)
	_readers.watch(later, root.get_tree(), away)
	check(not _readers._items.has(coming), "a branch out of the tree is not walked")
	_readers.take(coming)
	check(_readers._items.has(coming), "its item is taken as it comes")


## With no view past the shared ones the readers are not walked a frame (the web's frame of
## 2026-12-13: ~200 open-world readers walked every frame for nothing); a reader gone stale meanwhile
## (drawn with a material no longer watched) is drawn as the world's is there, and is let go at the
## first third view, before any copy is made.
func test_one_picture_or_two_views_walk_no_reader_and_a_third_view_lets_the_stale_go_first() -> void:
	var stale: MultiMeshInstance2D = _item(1)
	var kept: MultiMeshInstance2D = _item(2)
	for count in [0, 1, 2, 1]:
		_follow(count)
	check_equal(_readers.walks, 0, "no walk over the readers with no third view")
	var other := ShaderMaterial.new()
	other.shader = _material.shader
	stale.material = other
	_follow(2)
	check(_readers.items().has(stale), "two views: the stale reader not walked, so not let go yet")
	check(stale.visibility_layer & ViewReadersScript.view_mask(1) != 0 and stale.visibility_layer & ViewReadersScript.view_mask(0) != 0, "and drawn in both shared views as the world is")
	_follow(3)
	check_equal(_readers.walks, 1, "a third view walks them")
	check(not _readers.items().has(stale), "the stale reader let go")
	check_equal(stale.visibility_layer, ViewReadersScript.WORLD_LAYER, "drawn as any of the world's")
	check(_readers.copy_of(kept, 2) != null, "the kept reader has its third view's copy")
	check_equal(_readers.made, 1, "and no copy was made for the stale one")
