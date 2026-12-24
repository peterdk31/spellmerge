extends "res://tests/support/suite.gd"
## A's note over the seat's own wizard (hud/panels/boss_join_prompts.gd `set_note`; the owner,
## 2026-12-17: "Over the wizard"): "Open reward" and "Play online" stand just over where Feel draws the
## seat's wizard (`SeatSpots`), follow it as it moves, stay inside the seat's view at the screen's edge
## and in a split screen's cell, show nowhere before the wizard is first drawn, and stand under the corner panel only with no Feel.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const BossJoinPromptsScript := preload("res://hud/panels/boss_join_prompts.gd")
const NotePlacesScript := preload("res://hud/panels/note_places.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

const DT: float = 1.0 / 60.0
const NO_MENUS: Array[bool] = [false, false, false, false]
const CORNERS: PackedVector2Array = [Vector2(100, 90), Vector2(1180, 90), Vector2(100, 630), Vector2(1180, 630)]

var _bus: EventsScript
var _input: InputManagerScript
var _prompts: BossJoinPromptsScript
var _spots: SeatSpots


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.joy_name_provider = func(_device: int) -> String: return "Xbox One Controller"
	_prompts = BossJoinPromptsScript.new()
	root.add_child(_prompts)
	own(_prompts)
	_prompts.bind(_bus, _input)
	_input.join(InputManagerScript.KEYBOARD)
	_input.join(0)
	_spots = SeatSpots.new()


func _frames(count: int, views: ScreenViews = null) -> void:
	for i in count:
		_prompts.step(DT, NO_MENUS, views, Transform2D.IDENTITY, CORNERS, false, _spots)


## Where seat `seat`'s prompt's lower middle stands.
func _foot(seat: int) -> Vector2:
	var hint: ItemHintScript = _prompts.prompt_of(seat)
	return hint.position + Vector2(hint.size.x * 0.5, hint.size.y)


func _screen() -> Vector2:
	return _prompts.get_viewport_rect().size


## Two views side by side, seat 0 in the left, seat 1 in the right.
func _split() -> ScreenViews:
	var views := ScreenViews.new()
	var screen: Vector2 = _screen()
	var half: float = screen.x * 0.5
	views.screen = screen
	views.count = 2
	views.set_view(0, 0b01, Transform2D.IDENTITY, Vector2(half * 0.5, screen.y * 0.5))
	views.set_view(1, 0b10, Transform2D.IDENTITY, Vector2(half * 1.5, screen.y * 0.5))
	var cells: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2.ZERO, Vector2(half, 0.0), Vector2(half, screen.y), Vector2(0.0, screen.y)]),
		PackedVector2Array([Vector2(half, 0.0), Vector2(screen.x, 0.0), screen, Vector2(half, screen.y)]),
	]
	for view in 2:
		for at in 4:
			views.set_corner(view, at, cells[view][at])
		views.set_corners(view, 4)
	return views


func test_a_note_stands_over_the_wizard_and_follows_it() -> void:
	_spots.set_spot(0, Vector2(400, 420))
	_prompts.set_note(0, "Open", "reward")
	_frames(30)
	check(_prompts.prompt_of(0).visible, "the note shows")
	var foot: Vector2 = _foot(0)
	check(absf(foot.x - 400.0) <= 1.0, "over the wizard's middle (%s)" % foot)
	check(foot.y <= 420.0 and foot.y >= 420.0 - NotePlacesScript.GAP - 1.0, "just over its spot, never on it (%s)" % foot)
	var worst: float = 0.0
	for i in 60:
		_spots.set_spot(0, Vector2(400.0 + i * 2.0, 420.0 - i))
		var before: Vector2 = _foot(0)
		_frames(1)
		worst = maxf(worst, _foot(0).distance_to(before))
	check(_foot(0).distance_to(Vector2(518, 361 - NotePlacesScript.GAP)) <= 1.5, "it follows the wizard (%s)" % _foot(0))
	check(worst <= 3.0, "a step at a time as the wizard walks, never a jump (%.1f)" % worst)


func test_it_stays_inside_the_screen_at_its_edge() -> void:
	var screen: Vector2 = _screen()
	_spots.set_spot(0, Vector2(2.0, 6.0))
	_spots.set_spot(1, Vector2(screen.x - 1.0, screen.y + 40.0))
	_prompts.set_note(0, "Play", "online")
	_prompts.set_note(1, "Open", "reward")
	_frames(40)
	for seat in 2:
		var rect: Rect2 = _prompts.prompt_of(seat).get_rect()
		check(rect.size.x > 0.0, "seat %d's note is laid out" % seat)
		check(Rect2(Vector2.ZERO, screen).grow(-NotePlacesScript.EDGE + 0.5).encloses(rect), "seat %d's note stays on screen (%s)" % [seat, rect])


func test_two_players_split_each_note_over_its_own_wizard_in_its_own_view() -> void:
	var views: ScreenViews = _split()
	var half: float = _screen().x * 0.5
	_spots.set_spot(0, Vector2(300, 400))
	_spots.set_spot(1, Vector2(half + 300.0, 300))
	_prompts.set_note(0, "Play", "online")
	_prompts.set_note(1, "Open", "reward")
	_frames(30, views)
	check(absf(_foot(0).x - 300.0) <= 1.0 and absf(_foot(0).y - 400.0) <= NotePlacesScript.GAP + 1.0, "P1's over P1's wizard (%s)" % _foot(0))
	check(absf(_foot(1).x - (half + 300.0)) <= 1.0 and absf(_foot(1).y - 300.0) <= NotePlacesScript.GAP + 1.0, "P2's over P2's wizard (%s)" % _foot(1))
	# P2's wizard by the divider: its note stays in P2's view, never over P1's.
	_spots.set_spot(1, Vector2(half + 4.0, 300))
	_frames(2, views)
	var rect: Rect2 = _prompts.prompt_of(1).get_rect()
	check(rect.position.x >= half, "P2's note stays in P2's view at the divider (%s)" % rect)
	_spots.set_spot(1, Vector2(half + 300.0, 300))
	_frames(1, views)
	check(absf(_foot(1).x - (half + 300.0)) <= 1.0, "and follows its wizard back")


func test_no_note_before_its_wizard_is_drawn_then_over_it_never_from_elsewhere() -> void:
	_prompts.set_note(0, "Open", "reward")
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "no wizard drawn yet: no note anywhere")
	_spots.set_spot(0, Vector2(500, 500))
	_frames(1)
	check(_prompts.prompt_of(0).visible and absf(_foot(0).x - 500.0) <= 1.0, "it fades in over the wizard (%s)" % _foot(0))
	_frames(20)
	var foot: Vector2 = _foot(0)
	_spots.clear()
	_frames(5)
	check_equal(_foot(0), foot, "a wizard no longer drawn: the note stays where it was")


func test_with_no_feel_it_stands_under_the_corner_panel() -> void:
	_prompts.set_note(0, "Open", "reward")
	for i in 30:
		_prompts.step(DT, NO_MENUS, null, Transform2D.IDENTITY, CORNERS, false, null)
	var rect: Rect2 = _prompts.prompt_of(0).get_rect()
	check(_prompts.prompt_of(0).visible and absf(rect.get_center().x - CORNERS[0].x) <= 1.0, "under the seat's corner panel (%s)" % rect)


func test_split_at_a_layer_s_scale_each_note_over_its_wizard() -> void:
	var views: ScreenViews = _split()
	var half: float = _screen().x * 0.5
	var layer := Transform2D.IDENTITY.scaled(Vector2(0.5, 0.5))
	_spots.set_spot(0, Vector2(300, 400))
	_spots.set_spot(1, Vector2(half + 6.0, 300))
	_prompts.set_note(0, "Play", "online")
	_prompts.set_note(1, "Open", "reward")
	for i in 30:
		_prompts.step(DT, NO_MENUS, views, layer, CORNERS, false, _spots)
	var want: Vector2 = layer * _spots.at[0]
	check(absf(_foot(0).x - want.x) <= 1.0 and _foot(0).y < want.y and _foot(0).y >= want.y - NotePlacesScript.GAP - 1.0, "P1's over its wizard in the layer's pixels (%s, wizard %s)" % [_foot(0), want])
	var rect: Rect2 = _prompts.prompt_of(1).get_rect()
	check(rect.position.x >= layer.x.x * half, "P2's by the divider stays in its view (%s)" % rect)


func test_the_spot_leaves_the_camera_s_shake_out() -> void:
	var zoom: float = 2.0
	var centre := Vector2(100, 50)
	var screen := Vector2(1280, 720)
	var feet := Vector2(130, 70)
	var still: Vector2 = SeatSpots.unshaken(Transform2D(0.0, Vector2(zoom, zoom), 0.0, screen * 0.5 - centre * zoom), feet, Vector2.ZERO)
	for shake in [Vector2(3, -2), Vector2(-5, 4)]:
		# A split view's transform as the split camera writes it, the shake (Camera2D's offset) in it.
		var shaken := Transform2D(0.0, Vector2(zoom, zoom), 0.0, screen * 0.5 - (centre + shake) * zoom)
		check(SeatSpots.unshaken(shaken, feet, shake).is_equal_approx(still), "the spot holds still while the camera shakes by %s" % shake)


func test_the_invitation_stays_under_the_corner_panel() -> void:
	_spots.set_spot(0, Vector2(500, 500))
	_bus.boss_join_offered.emit(0, 7, 10.0)
	_frames(30)
	check_equal(_prompts.showing(0), BossJoinPromptsScript.BOSS_JOIN, "the invitation shows")
	var rect: Rect2 = _prompts.prompt_of(0).get_rect()
	check(absf(rect.get_center().x - CORNERS[0].x) <= 1.0, "where it was: under the corner panel (%s)" % rect)


func test_seat_spots_are_published_and_withdrawn() -> void:
	var viewport: Viewport = root.get_viewport() if root.get_viewport() != null else root
	var before: SeatSpots = SeatSpots.on(viewport)
	SeatSpots.publish(viewport, _spots)
	check(SeatSpots.on(viewport) == _spots, "published on the viewport")
	SeatSpots.withdraw(viewport, SeatSpots.new())
	check(SeatSpots.on(viewport) == _spots, "another's withdraw leaves it")
	SeatSpots.withdraw(viewport, _spots)
	check(SeatSpots.on(viewport) == null, "withdrawn")
	if before != null:
		SeatSpots.publish(viewport, before)
	check(not _spots.has(2), "a seat not drawn")
	_spots.set_spot(2, Vector2(1, 2))
	check(_spots.has(2) and _spots.at[2] == Vector2(1, 2), "drawn at its spot")
	_spots.clear()
	check(not _spots.has(2), "and cleared")


## Regression: the prompt never stepped its row, so a note's new words ("Play online" after "Open
## reward") never cross-faded in and the old ones stayed on screen.
func test_a_note_s_new_words_replace_the_old() -> void:
	_spots.set_spot(0, Vector2(400, 420))
	_prompts.set_note(0, "Open", "reward")
	_frames(30)
	_prompts.set_note(0, "Play", "online")
	_frames(60)
	var row: Control = _prompts.prompt_of(0).row()
	check_equal(row.call("words"), "Play online", "the new words show")
	check(not bool(row.call("is_moving")), "and the row has settled")
