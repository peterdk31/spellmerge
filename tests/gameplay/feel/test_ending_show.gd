extends "res://tests/support/suite.gd"
## The run's ending as it is drawn (gameplay/feel/ending/), on a bus and a clock of the test's own, with no bodies: every
## beat draws with nobody there and for one who joins late; the cameras are asked for a picture from the shadow until the
## Favourite is gone; what he holds and drops, and what falls down the shaft; nothing on its way jumps; the sounds are
## in the ending's own order, with none between the pats and the taking; it is all put away as it closes.

const EventsScript := preload("res://core/events/events.gd")
const ShowScript := preload("res://gameplay/feel/ending/ending_show.gd")
const RoomScript := preload("res://gameplay/feel/ending/ending_room.gd")
const DeskScript := preload("res://gameplay/feel/ending/desk_wizard.gd")
const SoundsScript := preload("res://gameplay/feel/ending/ending_sounds.gd")
const HandScript := preload("res://gameplay/feel/ending/wizard_hand.gd")
const ArtScript := preload("res://gameplay/feel/ending/ending_art.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const LeapsScript := preload("res://gameplay/feel/ending/ending_leaps.gd")
const StageScript := preload("res://gameplay/feel/ending/ending_stage.gd")
const DT: float = 1.0 / 30.0
const PICTURE := Rect2(0.0, 0.0, 640.0, 360.0)

var bus: EventsScript
var show: ShowScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	show = own(ShowScript.new()) as ShowScript
	show.art.registry = root.get_node("Registry") as RegistryScript
	root.add_child(show)
	show.bind(bus)


func _open_at(beat: int, into: float) -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), int((EndingBeats.start_of(beat) + into) * 60.0), false, false)
	show.step(DT, null, Rect2(0.0, 0.0, 640.0, 360.0))


func test_every_beat_draws_for_a_late_joiner() -> void:
	for beat in EndingBeats.SECONDS.size():
		_open_at(beat, 0.5)
		check(show.is_showing(), "beat %d shows" % beat)
		check_equal(show.view().has_area(), beat > EndingBeats.FALLS, "beat %d asks for its picture" % beat)
		check_equal(show.markers_shown(), beat == EndingBeats.FALLS, "beat %d: no marks over it" % beat)
		check_equal(show.stage._fallen != null, beat >= EndingBeats.CREDITS, "beat %d: the Favourite is where it should be" % beat)
		bus.ending_closed.emit()
		for i in 120:
			show.step(DT, null, Rect2())
		check(not show.is_showing(), "beat %d: put away" % beat)
		check(show.markers_shown(), "beat %d: the marks are back" % beat)


func _farewell_at(beat: int, into: float, table: Actors = null) -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), int((EndingBeats.start_of(beat) + into) * 60.0), false, true)
	show.step(DT, table, PICTURE)


func test_the_farewell_draws_for_a_late_joiner_with_nobody_s_hand() -> void:
	for beat in range(EndingBeats.FAREWELL, EndingBeats.SECONDS.size()):
		_farewell_at(beat, 0.5)
		check(show.is_showing() and show.is_staged(), "beat %d shows" % beat)
		check(show.view().has_area(), "beat %d asks for its picture" % beat)
		check(show.room == null and show.leaps != null, "beat %d: no hand in the room" % beat)
		check(show.stage._fallen == null and not show.stage._near.visible, "beat %d: nobody falls after them, nothing is held near" % beat)
		check_equal(show.art._which, ArtScript.SHAFT, "beat %d: three pictures are loaded, not twelve" % beat)
		bus.ending_closed.emit()
		for i in 120:
			show.step(DT, null, PICTURE)
		check(not show.is_showing() and show.leaps == null and not show._worn, "beat %d: put away" % beat)


func test_the_party_leaps_one_after_another_and_is_whole_again() -> void:
	var world := preload("res://tests/gameplay/actor/actor_fixture.gd").new(root)
	var bodies: Array[Actor] = []
	for seat in 2:
		var body: Actor = world.actor(Vector2(300.0 + 200.0 * seat, 300.0), [])
		world.table.set_home(body.id, seat)
		bodies.append(body)
	_farewell_at(EndingBeats.FAREWELL, 0.0, world.table)
	check_equal(show.leaps.order, PackedInt32Array([1, 0]), "both go, the one that did the most last")
	var was: Array[Vector2] = [Vector2.INF, Vector2.INF]
	var worst: float = 0.0
	var seen: Array[bool] = [false, false]
	for i in ceili(EndingBeats.SECONDS[EndingBeats.FAREWELL] / DT) - 1:
		show.step(DT, world.table, PICTURE)
		for at in 2:
			var double: Node2D = show.leaps._doubles[at]
			if not double.visible:
				was[at] = Vector2.INF
				continue
			if was[at].is_finite():
				worst = maxf(worst, was[at].distance_to(double.global_position))
			elif not seen[at]:
				check(double.global_position.distance_to(show.leaps._from[at]) < 8.0, "%d sets off where it stood" % at)
			was[at] = double.global_position
			seen[at] = true
	check_equal(seen, [true, true] as Array[bool], "both were seen to go")
	check(worst < 40.0, "with no jump: at most %.1f px in a frame" % worst)
	check(not show.leaps._doubles[0].visible and not show.leaps._doubles[1].visible, "and are gone before the dark closes")
	check_equal(show.away.size(), 2, "with no shadow left where they stood")
	check(bodies[0].place() == Vector2(300.0, 300.0), "no body is moved")
	show.leaps.clear(world.table)
	check(show.leaps.order.is_empty() and show.away.is_empty(), "put away")
	world.free_all()


## Its place under the mouth is another parent's: its eyes trail by how it moves, never by that (2026-12-27).
func test_a_leaper_s_eyes_do_not_jump_at_the_lip() -> void:
	var world := preload("res://tests/gameplay/actor/actor_fixture.gd").new(root)
	var body: Actor = world.actor(Vector2(300.0, 300.0), [])
	world.table.set_home(body.id, 0)
	_farewell_at(EndingBeats.FAREWELL, 0.0, world.table)
	var double: Node2D = show.leaps._doubles[0]
	var was: Vector2 = Vector2.INF
	var worst: float = INF
	for i in 60:
		var over: bool = double.get_parent() != show.leaps._mouth
		show.step(DT, world.table, PICTURE)
		var eyes: Vector2 = double._eyes.position
		if over and double.get_parent() == show.leaps._mouth:
			worst = was.distance_to(eyes)
		was = eyes
	check(worst < 2.5, "%.1f px in the frame it goes past the lip" % worst)
	world.free_all()


func test_one_that_leaves_before_its_leap_is_not_seen_to_leap() -> void:
	var world := preload("res://tests/gameplay/actor/actor_fixture.gd").new(root)
	for seat in 2:
		var body: Actor = world.actor(Vector2(300.0 + 200.0 * seat, 300.0), [])
		world.table.set_home(body.id, seat)
	_farewell_at(EndingBeats.FAREWELL, 0.0, world.table)
	world.table.set_home(world.actors[1].id, -1)
	for i in 60:
		show.step(DT, world.table, PICTURE)
	check(show.leaps._doubles[0] == null, "it is gone with its body")
	check(show.leaps._doubles[1] != null, "the other goes")
	show.leaps.clear(world.table)
	world.free_all()


## The credits stand on the left: four falling beside them never cross a word.
func test_nobody_falls_over_the_credits() -> void:
	const WordsScript := preload("res://hud/panels/ending/ending_words.gd")
	# A staff's reach from its grip, on the picture of 1280.
	const REACH: float = 56.0
	_farewell_at(EndingBeats.CREDITS, 0.0)
	show.stage.cast(PackedInt32Array([0, 1, 2, 3]), PackedInt32Array([0, 1, 2, 3]), [null, null, null, null] as Array[Actor])
	var text: float = (WordsScript.COLUMN_X + WordsScript.COLUMN_WIDE * 0.5) * 2.0
	var least: float = INF
	var most: float = 0.0
	# Until the last page has gone.
	for i in roundi((WordsScript.PAGE_TO[-1] + WordsScript.FADES) / DT):
		show.stage._step_party(float(i) * DT, float(i) * DT - EndingBeats.SECONDS[EndingBeats.CREDITS], DT)
		for comer: Node2D in show.stage._comers:
			least = minf(least, comer.position.x)
			most = maxf(most, comer.position.x)
	check(least - REACH > text, "the nearest at %.0f, the words end at %.0f" % [least, text])
	check(most < 900.0, "nor into the wall: %.0f" % most)


func test_four_are_down_the_hole_before_the_dark_closes() -> void:
	var last: float = LeapsScript.leaps_at(3, 4) + LeapsScript.LEAP_MOST + LeapsScript.FALLS_FOR
	check(last < EndingBeats.SECONDS[EndingBeats.FAREWELL] - 0.6, "the last is gone at %.1f s" % last)
	check(StageScript.lands_at(3) < EndingBeats.SECONDS[EndingBeats.BOTTOM] - 1.0, "and at the bottom before it is over")


func test_nothing_on_his_way_jumps() -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), 0, true, false)
	var was: Vector3 = Vector3.INF
	var frame_was: int = -1
	var worst: float = 0.0
	var seconds: float = 0.0
	while seconds < EndingBeats.start_of(EndingBeats.CREDITS):
		seconds += DT
		bus.ending_beat_told.emit(EndingBeats.beat_at(seconds))
		show.step(DT, null, Rect2(0.0, 0.0, 640.0, 360.0))
		var hand: HandScript = show.room.hand
		if not hand.visible:
			was = Vector3.INF
			continue
		var now := Vector3(hand.ground.x, hand.ground.y, hand.high)
		if was.is_finite():
			worst = maxf(worst, was.distance_to(now))
		was = now
		frame_was = hand.frame
	check(worst < 60.0, "at most %.1f px in a frame" % worst)
	check(frame_was >= HandScript.OPEN, "the hand let go")


func test_the_silence_after_the_pats() -> void:
	var last: float = -1.0
	var patted: float = EndingBeats.start_of(EndingBeats.PATS) + 1.8
	var taken: float = EndingBeats.start_of(EndingBeats.TAKES)
	for moment in SoundsScript.MOMENTS:
		var at: float = EndingBeats.start_of(int(moment[0])) + float(moment[1])
		check(at > last, "%s comes after the one before it" % moment[2])
		check(at <= patted or at >= taken, "nothing is heard while it looks up")
		last = at
	check(SoundsScript.music_now(show.clock) == null, "and no music")


func test_the_music_is_the_credits_alone() -> void:
	_open_at(EndingBeats.PATS, 1.0)
	check(show.is_staged() and show.music() == null, "his room is still")
	bus.ending_closed.emit()
	show.step(DT, null, Rect2())
	_open_at(EndingBeats.CREDITS, 1.0)
	check_equal(show.music(), SoundsScript.CREDITS, "the credits' own")


func test_a_skip_leaves_his_room_until_the_lid_is_shut() -> void:
	_open_at(EndingBeats.PATS, 1.0)
	check(show.room.hand.visible, "his hand is there")
	bus.ending_closed.emit()
	show.step(DT, null, Rect2())
	check(show.room != null and show.room.hand.visible, "skipped: it does not vanish in one frame")
	while not show.stage.is_shut():
		show.step(DT, null, Rect2())
	show.step(DT, null, Rect2())
	check(show.room == null, "gone under the lid")


func test_the_main_menu_has_no_lid_over_it() -> void:
	_open_at(EndingBeats.FEELS, 1.0)
	bus.main_menu_requested.emit(0)
	check(not show.is_showing(), "gone at once")
	bus.ending_closed.emit()
	show.step(DT, null, Rect2())
	check(not show.is_showing(), "and it stays gone as the run is stopped")


func test_who_leaves_is_not_who_comes_down_last() -> void:
	_open_at(EndingBeats.FEELS, 1.0)
	check_equal(Array(show.stage._coming), [0], "the one he is after comes down last")
	bus.ending_opened.emit(2, Vector2(500.0, 340.0), int((EndingBeats.start_of(EndingBeats.FEELS) + 1.1) * 60.0), false, false)
	show.step(DT, null, Rect2())
	check_equal(Array(show.stage._coming), [2], "that one left: now the next")


func test_there_is_one_of_him() -> void:
	var desk: PropBase = load("res://content/props/wizards_desk/wizards_desk.tres") as PropBase
	check(desk.looks[0].layers.any(func(layer: PropLayer) -> bool: return layer.texture == DeskScript.AT_DESK), "he sits at the desk as a layer of its own")
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), 0, true, false)
	show.step(DT, null, Rect2())
	var him := own(Sprite2D.new()) as Sprite2D
	show.room._at_desk = him
	show.step(DT, null, Rect2())
	check_equal(him.modulate, Color.WHITE, "he sits there as it falls")
	for beat: int in [EndingBeats.FEELS, EndingBeats.PATS, EndingBeats.TAKES, EndingBeats.DROPS]:
		show.clock.seconds = EndingBeats.start_of(beat) + 0.5
		show.room._step_desk(show.clock, null)
		check_equal(him.modulate.a, 0.0, "beat %d: nobody sits there while the hand is in the room" % beat)
	show.room.clear(null)
	check_equal(him.modulate, Color.WHITE, "put back as it is over")


## The one after the last boss (`last_foe_show.gd`): his desk empties as he rises, and he takes up the very staff that fell.
func test_he_leaves_his_desk_and_takes_up_the_staff_that_fell() -> void:
	const FoeScript := preload("res://gameplay/feel/ending/last_foe_show.gd")
	var world := preload("res://tests/gameplay/actor/actor_fixture.gd").new(root)
	var foe := own(FoeScript.new()) as FoeScript
	root.add_child(foe)
	var data: EnemyBase = load("res://content/bosses/wizard/wizard.tres") as EnemyBase
	var body := data.scene.instantiate() as Actor
	body.data = data
	world.add(body, Vector2(300.0, 300.0))
	foe.step(world.table)
	check(foe._bearer != null, "his own bearer is found")
	var him := own(Sprite2D.new()) as Sprite2D
	foe._desk = him
	foe.step(world.table)
	check_equal(him.modulate.a, 0.0, "nobody sits there while he stands")
	check_equal(foe._bearer.staff_there, 1.0, "with nothing on the floor he has his own")
	foe.clear()
	check(foe._bearer == null and foe._desk == null, "another world has none of it")
	world.free_all()


func _his_room_at(at: Vector2) -> Node2D:
	var layout := own(Node2D.new()) as Node2D
	layout.position = at
	root.add_child(layout)
	return layout


## 72 MB of pictures no run holds that never gets there (2026-12-27).
func test_its_pictures_load_as_his_room_comes_near_one_a_frame() -> void:
	check((root.get_node("Registry") as RegistryScript).call("get_resource", &"rooms", ShowScript.HIS_ROOM) is RoomBase, "his room is a room")
	bus.room_built.emit(&"crypt_start", EventsScript.FIRST_ROOM, null)
	bus.room_built.emit(ShowScript.HIS_ROOM, 7, _his_room_at(Vector2(20000.0, 0.0)))
	for i in 5:
		show.step(DT, null, PICTURE)
	check(not show.art.is_wanted() and show.art._held.is_empty(), "far off: none")
	var frames: int = 0
	while not show.art.is_ready() and frames < 600:
		var had: int = show.art._held.size()
		show.step(DT, null, Rect2(18500.0, 0.0, 640.0, 360.0))
		check(show.art._held.size() <= had + 1, "one a frame at most")
		frames += 1
		await process_frame
	check(show.art.is_ready(), "near: all of them, in %d frames" % frames)
	bus.piece_laid.emit(&"crypt_start", EventsScript.FIRST_ROOM, null)
	check(show.art.is_ready(), "the first room laid again is no new world")
	bus.room_built.emit(&"hub", EventsScript.FIRST_ROOM, null)
	check(show.art._held.is_empty() and not show.art.is_wanted(), "a new world: let go")


func test_no_picture_of_it_loads_where_another_boss_comes_instead() -> void:
	var near := Rect2(-320.0, -180.0, 640.0, 360.0)
	bus.last_foe_told.emit(&"wizard")
	bus.room_built.emit(ShowScript.HIS_ROOM, 7, _his_room_at(Vector2.ZERO))
	for i in 5:
		show.step(DT, null, near)
	check(not show.art.is_wanted() and show.art._held.is_empty(), "no ending follows him")
	bus.last_foe_told.emit(&"")
	show.step(DT, null, near)
	check(show.art.is_wanted(), "a world without him has its ending")


func test_its_pictures_are_on_from_the_shadow_and_gone_after() -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), 0, true, false)
	show.step(DT, null, PICTURE)
	check(not show._worn, "while it falls there is time to load them")
	_open_at(EndingBeats.SHADOW, 0.0)
	check(show._worn and show.room.hand._hand.texture != null, "the hand's shadow has its hand")
	for sprite: Sprite2D in show.stage._dressed:
		check(sprite.texture != null, "%s is on" % show.stage._dressed[sprite])
	bus.ending_closed.emit()
	for i in 120:
		show.step(DT, null, PICTURE)
	check(not show._worn and show.art._held.is_empty(), "put away, they are let go")
	for sprite: Sprite2D in show.stage._dressed:
		check(sprite.texture == null, "%s is off" % show.stage._dressed[sprite])


func test_the_main_menu_lets_its_pictures_go() -> void:
	bus.room_built.emit(ShowScript.HIS_ROOM, EventsScript.FIRST_ROOM, _his_room_at(Vector2.ZERO))
	for i in 5:
		show.step(DT, null, PICTURE)
	check(show.art.is_wanted(), "his room is near")
	bus.main_menu_requested.emit(0)
	for i in 5:
		show.step(DT, null, PICTURE)
	check(not show.art.is_wanted() and show.art._held.is_empty(), "left before it opened: let go, and not asked for again")
	_open_at(EndingBeats.FEELS, 1.0)
	bus.main_menu_requested.emit(0)
	check(not show._worn and show.art._held.is_empty(), "left in the middle of it: let go too")


func test_a_new_world_begun_in_the_ending_keeps_its_own_room() -> void:
	bus.room_built.emit(ShowScript.HIS_ROOM, EventsScript.FIRST_ROOM, _his_room_at(Vector2.ZERO))
	_open_at(EndingBeats.FEELS, 1.0)
	var next: Node2D = _his_room_at(Vector2.ZERO)
	bus.room_built.emit(ShowScript.HIS_ROOM, EventsScript.FIRST_ROOM, next)
	bus.ending_closed.emit()
	for i in 120:
		show.step(DT, null, PICTURE)
	check(not show._worn and show._his_room == next, "the lid open, the new world's room is known")
	check(show.art.is_wanted(), "and near, its pictures load")


## On the loader's threads (a headless game's art loads on none): let go with one under way and wanted again.
func test_its_pictures_load_on_threads() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	var was: bool = registry.art_threads
	registry.art_threads = true
	var art := ArtScript.new()
	art.registry = registry
	art.want()
	art.step()
	art.let_go()
	art.want()
	var frames: int = 0
	while not art.is_ready() and frames < 600:
		art.step()
		frames += 1
		await process_frame
	check(art.is_ready(), "all of them, in %d frames" % frames)
	art.let_go()
	art.want()
	art.step()
	art.let_go()
	for i in 60:
		art.step()
		await process_frame
	check(art._held.is_empty() and art._asked == "", "one under way as they are let go is taken and dropped")
	registry.art_threads = was


## No script or scene holds one of them from the start.
func test_nothing_else_holds_its_pictures() -> void:
	for path: String in ArtScript.ALL:
		check(not ResourceLoader.has_cached(path), "%s is not loaded with the game" % path)
