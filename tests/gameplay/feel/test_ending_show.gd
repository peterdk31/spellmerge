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
const DT: float = 1.0 / 30.0

var bus: EventsScript
var show: ShowScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	show = own(ShowScript.new()) as ShowScript
	root.add_child(show)
	show.bind(bus)


func _open_at(beat: int, into: float) -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), int((EndingBeats.start_of(beat) + into) * 60.0), false)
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


func test_nothing_on_his_way_jumps() -> void:
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), 0, true)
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
	bus.ending_opened.emit(2, Vector2(500.0, 340.0), int((EndingBeats.start_of(EndingBeats.FEELS) + 1.1) * 60.0), false)
	show.step(DT, null, Rect2())
	check_equal(Array(show.stage._coming), [2], "that one left: now the next")


func test_there_is_one_of_him() -> void:
	var desk: PropBase = load("res://content/props/wizards_desk/wizards_desk.tres") as PropBase
	check(desk.looks[0].layers.any(func(layer: PropLayer) -> bool: return layer.texture == DeskScript.AT_DESK), "he sits at the desk as a layer of its own")
	bus.ending_opened.emit(0, Vector2(500.0, 340.0), 0, true)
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
