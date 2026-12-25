extends "res://tests/support/suite.gd"
## The Voronoi split's views (connected biomes CB6, gameplay/feel/split_camera.gd; decision 27):
## one picture while everyone fits; past that a view a group of wizards, the cells covering the
## screen, each holding its own wizards; a split starts as the picture it splits from and a merge
## ends on it, so nothing jumps but the divider, which grows and shrinks a pixel a drawn frame.
## With 1 to 4 seats in the rooms of a biome (the hand-made twelve-room row, tests/support/biome_maps.gd),
## the world's camera driven by the party camera as in the game.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const SplitCameraScript := preload("res://gameplay/feel/split_camera.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

const SCREEN := Vector2(640.0, 360.0)
## A drawn frame (real seconds).
const FRAME: float = 1.0 / 60.0

var _table: ActorsScript
var _holder: SubViewport
var _camera: Camera2D
var _party: PartyCameraScript
var _split: SplitCameraScript
var _bodies: Array[Node2D] = []
## The middles of the biome's rooms, west to east.
var _rooms: PackedVector2Array = PackedVector2Array()


func before_each() -> void:
	_table = own(ActorsScript.new()) as ActorsScript
	root.add_child(_table)
	# The world's camera in a viewport of its own the screen's size, so its picture is read as drawn.
	_holder = own(SubViewport.new()) as SubViewport
	_holder.size = Vector2i(SCREEN)
	_holder.disable_3d = true
	root.add_child(_holder)
	_camera = Camera2D.new()
	_holder.add_child(_camera)
	_camera.make_current()
	_party = PartyCameraScript.new()
	_party.follow(_camera)
	_split = SplitCameraScript.new()
	_bodies.clear()
	_rooms = _room_middles()


func _room_middles() -> PackedVector2Array:
	var out := PackedVector2Array()
	var registry: Object = root.get_node_or_null(^"Registry")
	if registry == null:
		return out
	var map: BiomeMap = BiomeMaps.twelve_rooms(registry)
	var bounds := Rect2()
	for room in map.rooms():
		var shape: PieceShape = BiomeMaps.shape(registry, map.room_templates[room]).mirrored(map.room_mirrors[room])
		var rect := Rect2(map.room_places[room], shape.size)
		bounds = rect if room == 0 else bounds.merge(rect)
		out.append(rect.get_center())
	# The camera keeps to the biome (CB3 moves the world camera's limits to the biome's bounds).
	_camera.limit_left = int(bounds.position.x)
	_camera.limit_top = int(bounds.position.y) - 400
	_camera.limit_right = int(bounds.end.x)
	_camera.limit_bottom = int(bounds.end.y) + 400
	return out


## Seat `seat`'s wizard at `at`.
func _wizard(seat: int, at: Vector2) -> Node2D:
	var node := own(Node2D.new()) as Node2D
	root.add_child(node)
	node.global_position = at
	var id: int = _table.open(ActorsScript.TEAM_WIZARDS, seat, seat)
	_table.set_node(id, node)
	_table.set_home(id, seat)
	_bodies.append(node)
	return node


## A drawn frame: the party camera, then the split, as Feel steps them.
func _frame(seats: int = 0) -> void:
	_party.look(_table, seats)
	_party.step(FRAME)
	_split.step(FRAME, _table, seats, _camera, SCREEN)


func _frames(count: int, seats: int = 0) -> void:
	for i in count:
		_frame(seats)


## The world camera's picture as drawn (its transform).
func _root_transform() -> Transform2D:
	return _holder.get_canvas_transform()


## How far two pictures are apart on screen (pixels), at the screen's corners.
static func _gap(a: Transform2D, b: Transform2D) -> float:
	var most: float = 0.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(SCREEN.x, 0.0), SCREEN, Vector2(0.0, SCREEN.y)]:
		most = maxf(most, (a.affine_inverse() * corner).distance_to(b.affine_inverse() * corner) * a.x.x)
	return most


## The cells cover the screen without overlap: their areas add up to the screen's, and every point
## of a grid over it is in at least one cell (two only on a line between them).
func _check_cover(views: ScreenViewsScript, what: String) -> void:
	var total: float = 0.0
	for view in views.count:
		var cell := PackedVector2Array()
		for at in views.corners(view):
			cell.append(views.corner(view, at))
		total += _area(cell)
	check(absf(total - SCREEN.x * SCREEN.y) < 1.0, "%s: the cells' areas add up to the screen's (%.1f)" % [what, total])
	for y in range(5, int(SCREEN.y), 20):
		for x in range(5, int(SCREEN.x), 20):
			var p := Vector2(x, y) + Vector2(0.37, 0.21)
			var held: int = 0
			for view in views.count:
				if views.cell_holds(view, p, 0.0):
					held += 1
			if held != 1:
				check(false, "%s: the point %s is in %d cells" % [what, p, held])
				return


static func _area(polygon: PackedVector2Array) -> float:
	var twice: float = 0.0
	for i in polygon.size():
		twice += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return absf(twice) * 0.5


## Every wizard of view `view` is drawn inside its cell.
func _check_own_cells(views: ScreenViewsScript, what: String) -> void:
	for view in views.count:
		for seat in ActorsScript.SEATS:
			if views.seats[view] & (1 << seat) == 0:
				continue
			var body := _table.node_of(_table.home_of_seat(seat)) as Node2D
			var drawn: Vector2 = views.to_screen[view] * body.global_position
			check(views.cell_holds(view, drawn, 0.5), "%s: seat %d is drawn in its own view's cell (%s)" % [what, seat, drawn])


func test_one_wizard_never_splits() -> void:
	if _rooms.size() < 12:
		check(false, "the biome's rooms were read")
		return
	_wizard(0, _rooms[0])
	_frames(30)
	check_equal(_split.views.count, 0, "one wizard: one picture, no view")
	_bodies[0].global_position = _rooms[11]
	_frames(30)
	check_equal(_split.views.count, 0, "still one picture after walking to the far room")


func test_wizards_that_fit_share_the_one_picture() -> void:
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[0] + Vector2(200.0, 40.0))
	_frames(30)
	check(not _split.split, "two wizards in one room fit: no split")
	check_equal(_split.views.count, 0, "and no view")


## The owner, 2026-12-16: "the split screen camera should trigger much closer than it does now".
## The screen splits once the wizards' box (the party camera's margin each side) does not fit a
## picture at SPLIT_FIT, not at the party camera's widest zoom: side by side at 704 px of the world
## (it was 1184), one above the other at 354 (it was 624); it merges again only with MERGE_ROOM to
## spare (600 and 295 px), with two to four seats alike: the whole box decides.
func test_splits_at_split_fit_with_room_to_merge() -> void:
	if _rooms.size() < 12:
		check(false, "the biome's rooms were read")
		return
	check(SplitCameraScript.SPLIT_FIT > PartyCameraScript.MIN_ZOOM + 0.2, "the split's zoom is its own, well short of the party camera's widest")
	var margin: float = PartyCameraScript.CAMERA_MARGIN * 2.0
	var wide: float = SCREEN.x / SplitCameraScript.SPLIT_FIT - margin
	var tall: float = SCREEN.y / SplitCameraScript.SPLIT_FIT - margin
	check(is_equal_approx(wide, 704.0) and is_equal_approx(tall, 354.0), "splits at 704 x 354 px of the world (%.1f x %.1f)" % [wide, tall])
	var merge_wide: float = SCREEN.x / (SplitCameraScript.SPLIT_FIT * SplitCameraScript.MERGE_ROOM) - margin
	var merge_tall: float = SCREEN.y / (SplitCameraScript.SPLIT_FIT * SplitCameraScript.MERGE_ROOM) - margin
	check(wide - merge_wide >= 96.0 and tall - merge_tall >= 48.0, "room to spare before it merges (%.1f, %.1f px)" % [wide - merge_wide, tall - merge_tall])
	var a: Node2D = _wizard(0, _rooms[5])
	var b: Node2D = _wizard(1, _rooms[5] + Vector2(wide - 12.0, 0.0))
	_frames(30)
	check(not _split.split, "side by side just inside the fit: one picture")
	check(_party.target_zoom >= SplitCameraScript.SPLIT_FIT - 0.001, "the one picture zoomed out to SPLIT_FIT at most (%.3f)" % _party.target_zoom)
	b.global_position = a.global_position + Vector2(wide + 12.0, 0.0)
	_frames(30)
	check(_split.split and _split.views.count == 2, "side by side just past it: two views")
	b.global_position = a.global_position + Vector2(merge_wide + 12.0, 0.0)
	_frames(30)
	check(_split.split, "back inside the fit but not by MERGE_ROOM: still split")
	b.global_position = a.global_position + Vector2(merge_wide - 12.0, 0.0)
	_frames(60)
	check(not _split.split and _split.views.count == 0, "back with room to spare: one picture again")
	b.global_position = a.global_position + Vector2(0.0, tall - 12.0)
	_frames(30)
	check(not _split.split, "one above the other just inside the fit: one picture")
	b.global_position = a.global_position + Vector2(0.0, tall + 12.0)
	_frames(30)
	check(_split.split, "one above the other just past it: split")
	b.global_position = a.global_position + Vector2(0.0, merge_tall - 12.0)
	_frames(60)
	check(not _split.split and _split.views.count == 0, "back with room to spare: one picture again")
	# Four in a line, each a quarter of the way: no two close, the whole box decides.
	var c: Node2D = _wizard(2, a.global_position)
	var d: Node2D = _wizard(3, a.global_position)
	for i in 2:
		var span: float = wide + (12.0 if i == 1 else -12.0)
		b.global_position = a.global_position + Vector2(span / 3.0, 0.0)
		c.global_position = a.global_position + Vector2(span * 2.0 / 3.0, 0.0)
		d.global_position = a.global_position + Vector2(span, 0.0)
		_frames(60)
		check(_split.split == (i == 1), "four in a line %.0f px long: %s" % [span, "split" if i == 1 else "one picture"])


func test_two_to_four_seats_in_separate_rooms_split_into_cells_that_cover_the_screen() -> void:
	if _rooms.size() < 12:
		check(false, "the biome's rooms were read")
		return
	var places: Array[int] = [0, 4, 8, 11]
	for seats in range(2, 5):
		before_each()
		for seat in seats:
			_wizard(seat, _rooms[places[seat]])
		_frames(120)
		var views: ScreenViewsScript = _split.views
		check(_split.split, "%d seats in separate rooms split" % seats)
		check_equal(views.count, seats, "%d seats in separate rooms: a view each" % seats)
		_check_cover(views, "%d views" % seats)
		_check_own_cells(views, "%d views" % seats)
		for view in views.count:
			check_equal(_split.stage_of(view), SplitCameraScript.DIVIDER_WIDTH, "the divider has grown in")
			check(absf(views.to_screen[view].x.x - SplitCameraScript.SPLIT_ZOOM) < 0.01, "a split view eases to the split's zoom")
		_free_bodies()


func test_two_wizards_together_share_a_view_while_a_third_is_far() -> void:
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[0] + Vector2(60.0, 0.0))
	_wizard(2, _rooms[9])
	_frames(120)
	var views: ScreenViewsScript = _split.views
	check_equal(views.count, 2, "the two together share a view, the third has its own")
	var pair: int = views.view_of_seat(0)
	check(pair >= 0 and pair == views.view_of_seat(1), "seats 0 and 1 are in one view")
	check(views.view_of_seat(2) != pair, "seat 2 in another")
	_check_cover(views, "the pair and one")
	_check_own_cells(views, "the pair and one")


func test_a_split_starts_as_the_picture_it_splits_from() -> void:
	var a: Node2D = _wizard(0, _rooms[3])
	var b: Node2D = _wizard(1, _rooms[3] + Vector2(40.0, 0.0))
	_frames(60)
	check_equal(_split.views.count, 0, "together: one picture")
	# B walks east; the first frame with views, each is the world camera's picture.
	var frames: int = 0
	while _split.views.count == 0 and frames < 2000:
		Actor.set_place_of(b, b.global_position + Vector2(6.0, 0.0))
		_frame()
		frames += 1
	check_equal(_split.views.count, 2, "walked apart: two views")
	var drawn: Transform2D = _root_transform()
	for view in _split.views.count:
		check(_gap(_split.views.to_screen[view], drawn) < 0.01, "view %d starts as the picture drawn (%.4f px off)" % [view, _gap(_split.views.to_screen[view], drawn)])
		check_equal(_split.stage_of(view), 1, "its divider starts a pixel wide")
	# Then the divider grows a pixel a frame, and the views ease apart without a jump.
	var before: Array[Transform2D] = [_split.views.to_screen[0], _split.views.to_screen[1]]
	var most: float = 0.0
	for step in 60:
		_frame()
		for view in _split.views.count:
			var moved: float = _gap(_split.views.to_screen[view], before[view])
			if step < 2:
				check(moved < 1.0, "view %d sets off gently (%.2f px in frame %d)" % [view, moved, step])
			most = maxf(most, moved)
			before[view] = _split.views.to_screen[view]
	check(most < 32.0, "the views ease apart without a jump (at most %.2f px a frame)" % most)
	print("SPLIT: the views moved at most %.2f px a frame easing apart" % most)
	check(a != null, "the wizards stand")


func test_a_merge_ends_on_the_one_picture_and_only_the_divider_shrinks() -> void:
	_wizard(0, _rooms[2])
	var b: Node2D = _wizard(1, _rooms[7])
	_frames(120)
	check_equal(_split.views.count, 2, "apart: two views")
	# B walks back to A; the views ease onto each other and the one picture. By slot: each view's
	# divider and picture the last frame it was drawn, with the one picture drawn that frame.
	var stages := {}
	var last := {}
	var last_root := {}
	var frames: int = 0
	while _split.views.count > 0 and frames < 4000:
		var to: Vector2 = _rooms[2] + Vector2(48.0, 0.0) - b.global_position
		Actor.set_place_of(b, b.global_position + to.limit_length(6.0))
		_frame()
		frames += 1
		for view in _split.views.count:
			var slot: int = _split.slot_of(view)
			if stages.has(slot):
				check(absi(_split.stage_of(view) - int(stages[slot])) <= 1, "a divider changes a pixel a frame at most")
			stages[slot] = _split.stage_of(view)
			last[slot] = _split.views.to_screen[view]
			last_root[slot] = _root_transform()
	check_equal(_split.views.count, 0, "together again: one picture")
	check(not _split.split, "not split")
	check_equal(stages.size(), 2, "both views were seen")
	for slot in last.keys():
		var off: float = _gap(last[slot], last_root[slot])
		check(off < SplitCameraScript.SETTLED * 4.0, "the last view's picture was the one drawn then (%.4f px off)" % off)
		# Its divider had shrunk to a pixel (the next width, none, is its going).
		check(int(stages[slot]) <= 1, "the divider had shrunk out (%d)" % int(stages[slot]))


## Sets the seats whose views are fully dark (Feel hands both cameras the same).
func _hide(seats: int) -> void:
	_party.hidden_seats = seats
	_split.hidden_seats = seats


## The view that shows seat `seat` (-1: none).
func _view_with(seat: int) -> int:
	for view in _split.views.count:
		if _split.views.seats[view] & (1 << seat) != 0:
			return view
	return -1


## A far move (2026-12-25): one of two on a shared picture teleported, and the other's picture jumped from
## 640 px of the world wide to 2,275 and eased back in over a second, its view never dark.
func test_a_far_move_leaves_the_view_of_who_stays_as_it_was() -> void:
	if _rooms.size() < 12:
		check(false, "the biome's rooms were read")
		return
	_wizard(0, _rooms[0] + Vector2(400.0, 0.0))
	_wizard(1, _rooms[0] + Vector2(440.0, 0.0))
	_frames(60, 0b0011)
	check_equal(_split.views.count, 0, "together: one picture")
	var before: Transform2D = _root_transform()
	_bodies[1].global_position = _rooms[8]
	_hide(0b0010)
	_frame(0b0011)
	check_equal(_split.views.count, 2, "apart: a view each")
	var stays: int = _view_with(0)
	check(_gap(before, _split.views.to_screen[stays]) < 1.0, "who stays sees the picture it saw (%.1f px off)" % _gap(before, _split.views.to_screen[stays]))
	var seen: Transform2D = _split.views.to_screen[_view_with(1)]
	check(is_equal_approx(seen.x.x, SplitCameraScript.SPLIT_ZOOM), "who left is seen at the split's zoom at once")
	check(Rect2(Vector2.ZERO, SCREEN).has_point(seen * _bodies[1].global_position), "and is in the picture")
	_hide(0)
	var widest: float = 0.0
	for frame in 90:
		_frame(0b0011)
		for view in _split.views.count:
			widest = maxf(widest, SCREEN.x / _split.views.to_screen[view].x.x)
	check(widest < SCREEN.x + 1.0, "no view is drawn wider than the split's zoom after it (%.0f px)" % widest)


## Everyone taken from their split views to one far place in the dark (a chamber's door): the one picture is
## there as it lightens, not eased to across the world.
func test_views_that_merge_after_a_far_move_land_in_the_dark() -> void:
	if _rooms.size() < 12:
		check(false, "the biome's rooms were read")
		return
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[2])
	_frames(90, 0b0011)
	check_equal(_split.views.count, 2, "apart: a view each")
	_bodies[0].global_position = _rooms[8]
	_bodies[1].global_position = _rooms[8] + Vector2(40.0, 0.0)
	_hide(0b0011)
	_frames(2, 0b0011)
	for seat in 2:
		check(Rect2(Vector2.ZERO, SCREEN).has_point(_root_transform() * _bodies[seat].global_position), "the one picture has seat %d" % seat)
	for view in _split.views.count:
		check(_gap(_root_transform(), _split.views.to_screen[view]) < 1.0, "view %d is the one picture already" % view)
	_hide(0)
	_frames(30, 0b0011)
	check_equal(_split.views.count, 0, "and the one picture is left once the divider is gone")


func test_this_machines_seats_only() -> void:
	# Online: seat 1 plays elsewhere, far away; this machine plays seat 0 alone.
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[11])
	_frames(60, 0b0001)
	check_equal(_split.views.count, 0, "a teammate on another machine never splits this screen")
	_wizard(2, _rooms[6])
	_frames(120, 0b0101)
	check_equal(_split.views.count, 2, "two seats here, apart: two views")
	check(_split.views.view_of_seat(1) < 0, "the other machine's seat is in none")


func test_a_view_keeps_its_slot() -> void:
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[5])
	_wizard(2, _rooms[10])
	_frames(90)
	var slots: Array[int] = []
	for seat in 3:
		slots.append(_split.slot_of(_split.views.view_of_seat(seat)))
	_frames(90)
	for seat in 3:
		check_equal(_split.slot_of(_split.views.view_of_seat(seat)), slots[seat], "seat %d's view keeps its slot" % seat)


func test_a_new_room_drops_the_views() -> void:
	_wizard(0, _rooms[0])
	_wizard(1, _rooms[8])
	_frames(60)
	check(_split.views.count > 0, "split")
	_split.reset()
	check_equal(_split.views.count, 0, "a new room: no view")
	check(not _split.split, "and not split until the next frame finds it")


func _free_bodies() -> void:
	for body in _bodies:
		if is_instance_valid(body):
			body.free()
	_bodies.clear()


## A copy of the views as laid out now.
func _snapshot() -> ScreenViewsScript:
	var copy := ScreenViewsScript.new()
	var views: ScreenViewsScript = _split.views
	copy.screen = views.screen
	copy.count = views.count
	for view in views.count:
		copy.set_view(view, views.seats[view], views.to_screen[view], views.anchor[view])
		for at in views.corners(view):
			copy.set_corner(view, at, views.corner(view, at))
		copy.set_corners(view, views.corners(view))
	return copy


## The world point drawn at screen point `p` (the world camera's with no view).
func _world_at(views: ScreenViewsScript, p: Vector2) -> Vector2:
	if views.count == 0:
		return _root_transform().affine_inverse() * p
	var view: int = views.view_at(p)
	return views.to_screen[maxi(view, 0)].affine_inverse() * p


## No part of the screen shows a far other part of the world from one frame to the next: a pixel in
## the same view as before shows what it showed moved at most `most` screen pixels (the views' own
## easing); a pixel that changed view lies within LINE_MOVE of its new cell's edge (a divider moving
## on, a few pixels a frame, never a region of the screen changing picture at once).
const LINE_MOVE: float = 6.0


func _check_no_jump(before: ScreenViewsScript, before_root: Transform2D, after: ScreenViewsScript, most: float, what: String) -> bool:
	for y in range(3, int(SCREEN.y), 12):
		for x in range(3, int(SCREEN.x), 12):
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var was_view: int = before.view_at(p) if before.count > 0 else -1
			var now_view: int = after.view_at(p) if after.count > 0 else -1
			var was_seats: int = before.seats[was_view] if was_view >= 0 else -1
			var now_seats: int = after.seats[now_view] if now_view >= 0 else -1
			var was: Vector2 = before.to_screen[was_view].affine_inverse() * p if was_view >= 0 else before_root.affine_inverse() * p
			var now: Vector2 = _world_at(after, p)
			var zoom: float = after.to_screen[now_view].x.x if now_view >= 0 else _root_transform().x.x
			var moved: float = was.distance_to(now) * zoom
			if moved <= most:
				continue
			if now_view >= 0 and was_view >= 0 and was_seats != now_seats and not after.cell_holds(now_view, p, -LINE_MOVE):
				continue
			check(false, "%s: the screen point %s jumped %.1f px (view %d to %d)" % [what, p, moved, was_view, now_view])
			return false
	return true


func test_a_wizard_leaving_a_shared_view_splits_off_it_without_a_jump() -> void:
	_wizard(0, _rooms[1])
	var walker: Node2D = _wizard(1, _rooms[1] + Vector2(40.0, 0.0))
	_wizard(2, _rooms[9])
	_frames(150)
	check_equal(_split.views.count, 2, "the pair shares a view, the third its own")
	var shared: int = _split.views.view_of_seat(0)
	var frames: int = 0
	while _split.views.count == 2 and frames < 600:
		var before: ScreenViewsScript = _snapshot()
		var before_root: Transform2D = _root_transform()
		walker.global_position += Vector2(0.0, 5.0)
		_frame()
		frames += 1
		if _split.views.count == 3:
			var left: Transform2D = before.to_screen[shared]
			var new_view: int = _split.views.view_of_seat(1)
			check(_gap(_split.views.to_screen[new_view], left) < 0.01, "the new view starts as the view its wizard left (%.3f px off)" % _gap(_split.views.to_screen[new_view], left))
			_check_no_jump(before, before_root, _snapshot(), 40.0, "the split-off frame")
	check_equal(_split.views.count, 3, "walked off: a view of its own")
	for i in 60:
		var before: ScreenViewsScript = _snapshot()
		var before_root: Transform2D = _root_transform()
		walker.global_position += Vector2(0.0, 5.0)
		_frame()
		if not _check_no_jump(before, before_root, _snapshot(), 40.0, "easing apart"):
			break


func test_three_views_where_one_merges_into_another_without_a_jump() -> void:
	_wizard(0, _rooms[0])
	var walker: Node2D = _wizard(1, _rooms[5])
	_wizard(2, _rooms[11])
	_frames(150)
	check_equal(_split.views.count, 3, "three views")
	var frames: int = 0
	var target: Vector2 = _rooms[0] + Vector2(40.0, 0.0)
	while frames < 3000 and (_split.views.count > 2 or walker.global_position.distance_to(target) > 1.0):
		var before: ScreenViewsScript = _snapshot()
		var before_root: Transform2D = _root_transform()
		walker.global_position += (target - walker.global_position).limit_length(8.0)
		_frame()
		frames += 1
		# A frame where the walker's view goes, or the cells shift: what each pixel shows moves no
		# more than the views' easing does.
		if not _check_no_jump(before, before_root, _snapshot(), 40.0, "merging (frame %d)" % frames):
			break
	check_equal(_split.views.count, 2, "merged: two views")
	check_equal(_split.views.view_of_seat(0), _split.views.view_of_seat(1), "seats 0 and 1 share one")


# --- The default zoom (the owner, 2026-11-23) -------------------------------------------------------

## The same zoom everywhere (the owner, 2026-11-23; 1 since 2026-11-25): a split view rests at the one
## picture's default zoom, 1, and closer only where the camera's limits are smaller than that picture.
func test_a_split_view_rests_at_the_one_pictures_default_zoom() -> void:
	check_equal(SplitCameraScript.SPLIT_ZOOM, PartyCameraScript.MAX_ZOOM, "one number for both")
	check(is_equal_approx(SplitCameraScript.SPLIT_ZOOM, 1.0), "1")
	check(is_equal_approx(SplitCameraScript.view_zoom_in(Rect2(), SCREEN, 1.0), 1.0), "no limits: 1")
	check(is_equal_approx(SplitCameraScript.view_zoom_in(Rect2(0.0, 0.0, 4000.0, 2000.0), SCREEN, 1.0), 1.0), "a big biome: 1")
	check(is_equal_approx(SplitCameraScript.view_zoom_in(Rect2(0.0, 0.0, 4000.0, 2000.0), SCREEN * 2.0, 2.0), 2.0), "a picture twice as big: twice the zoom")
	check(is_equal_approx(SplitCameraScript.view_zoom_in(Rect2(0.0, 0.0, 4000.0, 300.0), SCREEN, 1.0), 1.2), "limits 300 px tall: no picture taller than them (1.2)")
