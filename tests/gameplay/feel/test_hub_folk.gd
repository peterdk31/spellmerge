extends "res://tests/support/suite.gd"
## The hub's folk and a folk's beam, drawn (meta progression MP8, gameplay/feel/hub_folk.gd,
## folk_beams.gd), and the islet's chord (islet_rise.gd): a folk waits beside its islet's dark rune at
## the coast, says its waiting line to a seat beside it, walks the lit bridge to its place once its islet
## is raised here (never jumping), and stands at its place at a landing where its islet is up; a folk
## freed rises in its beam, the shaft grown from a line and narrowed away, the folk lifted by whole
## pixels a little more each frame; the raising's chord sounds once, as it starts.

const FolkMarkersScript := preload("res://gameplay/feel/folk_markers.gd")
const HubFolkScript := preload("res://gameplay/feel/hub_folk.gd")
const FolkBeamsScript := preload("res://gameplay/feel/folk_beams.gd")
const IsletRiseScript := preload("res://gameplay/feel/islet_rise.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const WRIGHT_ISLET: IsletBase = preload("res://content/islets/wright/wright_islet.tres")
const SOCKET: Vector2 = Vector2(200, 500)
const FACING: int = RoomSocket.Facing.WEST

var _bus: EventsScript
var _folk: HubFolkScript
var _played: Array[Array] = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_folk = own(HubFolkScript.new()) as HubFolkScript
	root.add_child(_folk)
	_folk.setup(root.get_node("Registry") as RegistryScript)
	_folk.bind(_bus)
	_played.clear()


func _show(stage: int, ticks: int = 0) -> void:
	_bus.islet_shown.emit(WRIGHT_ISLET.id, stage, ticks, SOCKET, FACING, Rect2(), Rect2())


func _wright() -> Array:
	return _folk.shown().get(&"wright", [])


func test_it_waits_at_the_coast_says_its_line_and_walks_to_its_place() -> void:
	_show(IsletBase.Stage.READY)
	var way: PackedVector2Array = HubFolkScript.way_of(WRIGHT_ISLET, SOCKET, FACING)
	check_equal(_wright(), [HubFolkScript.Walk.WAITING, way[0]], "waiting beside the rune")
	check(way[0].distance_to(SOCKET) < 40.0 and way[0].x > SOCKET.x, "on the island's side of its socket")
	_bus.place_near_changed.emit(0, WRIGHT_ISLET.id, SOCKET)
	var row: Array = _folk.get(&"_folk")[WRIGHT_ISLET.id]
	check(row[5] in (load("res://content/folk/wright/wright.tres") as FolkBase).waiting, "a seat beside it hears its waiting line")
	_show(IsletBase.Stage.RISING, 1)
	check_equal(_wright()[0], HubFolkScript.Walk.WAITING, "waits while its islet climbs")
	_show(IsletBase.Stage.UP)
	check_equal(_wright()[0], HubFolkScript.Walk.WALKING, "walks once the bridge is lit")
	var last: Vector2 = _wright()[1]
	var biggest: float = 0.0
	for frame in 600:
		_folk._process(1.0 / 60.0)
		var now: Vector2 = _wright()[1]
		biggest = maxf(biggest, now.distance_to(last))
		last = now
		if _wright()[0] == HubFolkScript.Walk.AT_PLACE:
			break
	check_equal(_wright()[0], HubFolkScript.Walk.AT_PLACE, "it arrives")
	check_equal(_wright()[1], way[way.size() - 1], "at its place")
	check(biggest <= HubFolkScript.WALK_SPEED / 60.0 + 0.01, "never a jump (%.2f px a frame at most)" % biggest)
	var origin: Vector2 = CoastSocket.islet_origin(SOCKET, FACING, WRIGHT_ISLET.bridge, WRIGHT_ISLET.landing)
	check_equal(way[way.size() - 1], origin + WRIGHT_ISLET.place_at, "its place is its islet's")


func test_at_a_landing_with_its_islet_up_it_stands_at_its_place() -> void:
	_show(IsletBase.Stage.UP)
	var way: PackedVector2Array = HubFolkScript.way_of(WRIGHT_ISLET, SOCKET, FACING)
	check_equal(_wright(), [HubFolkScript.Walk.AT_PLACE, way[way.size() - 1]], "at its place")
	_show(IsletBase.Stage.HIDDEN)
	check(_folk.shown().is_empty(), "hidden: gone")
	_show(IsletBase.Stage.READY)
	_bus.guide_placed.emit(-1, Vector2.ZERO, null)
	check(_folk.shown().is_empty(), "the hub left: gone")


func test_a_folk_freed_rises_in_its_beam() -> void:
	var beams: FolkBeamsScript = own(FolkBeamsScript.new()) as FolkBeamsScript
	root.add_child(beams)
	beams.setup(root.get_node("Registry") as RegistryScript, func(id: StringName, at: Vector2) -> void: _played.append([id, at]))
	beams.bind(_bus)
	_bus.folk_freed.emit(0, &"wright", Vector2(40, 50))
	check_equal(beams.playing(), [[&"wright", 0]], "its beam plays")
	check_equal(_played, [[FolkBeamsScript.SOUND, Vector2(40, 50)]], "its chime sounds there")
	_bus.folk_freed.emit(0, &"nobody", Vector2.ZERO)
	check_equal(beams.playing().size(), 1, "a folk the registry has not: nothing")
	var last_lift: float = 0.0
	var last_step: float = 0.0
	for frame in FolkBeamsScript.frames():
		var lift: float = FolkBeamsScript.lift_at(frame)
		check(is_equal_approx(lift, floorf(lift)) and lift >= last_lift, "frame %d: whole pixels, never back" % frame)
		check(lift - last_lift >= last_step - 1.0, "frame %d: a little more each frame" % frame)
		last_step = lift - last_lift
		last_lift = lift
	check_equal(FolkBeamsScript.width_at(FolkBeamsScript.LEAVE_FROM), 0.0, "no shaft till it goes")
	check_equal(FolkBeamsScript.width_at(FolkBeamsScript.LEAVE_FROM + FolkBeamsScript.GROW_FRAMES), FolkBeamsScript.SHAFT_WIDTH, "then it grows whole")
	check(FolkBeamsScript.width_at(FolkBeamsScript.frames() - 1) <= 1.0, "and narrows away")
	for frame in FolkBeamsScript.frames() - 2:
		beams._process(1.0 / 60.0)
	check_equal(beams.playing().size(), 1, "it plays till the folk is gone")
	for frame in FolkBeamsScript.SIGN_FROM + ceili(FolkBeamsScript.SIGN_SECONDS * 60.0):
		beams._process(1.0 / 60.0)
	check(beams.playing().is_empty(), "over: gone")


func test_a_folk_freed_steps_out_of_its_cage_without_a_jump() -> void:
	check_equal(FolkBeamsScript.stands_at(0), FolkBeamsScript.INSIDE, "where it was seen in it")
	check(FolkBeamsScript.stands_at(FolkBeamsScript.GIVE_FROM).is_equal_approx(FolkBeamsScript.OUTSIDE), "out of it as it gives")
	for frame in range(1, FolkBeamsScript.LEAVE_FROM + FolkBeamsScript.GROW_FRAMES):
		var step: float = FolkBeamsScript.stands_at(frame).distance_to(FolkBeamsScript.stands_at(frame - 1))
		check(step < 3.0, "frame %d: no jump (%.1f)" % [frame, step])


## The bars that fly out of it start in the cage, bounce without a jump and come to lie past the round floor.
func test_the_bars_tumble_out_without_a_jump() -> void:
	for bar in FolkBeamsScript.BARS_TO.size():
		check_equal(FolkBeamsScript.bar_at(bar, 0), Vector3.ZERO, "from the cage")
		for frame in range(1, 100):
			check(FolkBeamsScript.bar_at(bar, frame).distance_to(FolkBeamsScript.bar_at(bar, frame - 1)) < 16.0, "bar %d, frame %d: no jump" % [bar, frame])
		var lies: Vector3 = FolkBeamsScript.bar_at(bar, 100)
		check(Vector2(lies.x, lies.y).is_equal_approx(FolkBeamsScript.BARS_TO[bar]) and lies.z < 0.01, "lying")


func test_a_gift_worn_is_seen_and_one_laid_by_the_cage_is_not() -> void:
	for folk: FolkBase in FolkBase.all_of(root.get_node("Registry") as RegistryScript):
		if folk.gift != null:
			check_equal(folk.gift.picture != null, not folk.gift.effects.is_empty(), "%s: what it gives is seen once" % folk.id)


func test_the_raising_s_chord_sounds_once_as_it_starts() -> void:
	var rise: IsletRiseScript = own(IsletRiseScript.new()) as IsletRiseScript
	root.add_child(rise)
	rise.set_sound(func(id: StringName, at: Vector2) -> void: _played.append([id, at]))
	rise.bind(_bus)
	_show(IsletBase.Stage.READY)
	for ticks in range(1, 10):
		_bus.islet_shown.emit(WRIGHT_ISLET.id, IsletBase.Stage.RISING, ticks, SOCKET, FACING, Rect2(), Rect2())
	check_equal(_played, [[IsletRiseScript.RISE_SOUND, SOCKET]], "once, at its socket")
	_played.clear()
	_show(IsletBase.Stage.HIDDEN)
	_bus.islet_shown.emit(WRIGHT_ISLET.id, IsletBase.Stage.RISING, 60, SOCKET, FACING, Rect2(), Rect2())
	check(_played.is_empty(), "a raising seen late (after a restore): silent")


## So a player sees where something new is: it hails from the coast until a seat comes up to it, and at its place until
## something was bought there, whatever the Runedust at hand (the owner, 2027-01-02).
func test_it_hails_until_something_is_bought_at_its_place() -> void:
	var islet: IsletBase = load("res://content/islets/scribe/scribe_islet.tres") as IsletBase
	_bus.islet_shown.emit(islet.id, IsletBase.Stage.READY, 0, SOCKET, FACING, Rect2(), Rect2())
	check(_folk.is_hailing(islet.id), "from the coast, nobody near yet")
	_bus.place_near_changed.emit(0, islet.id, SOCKET)
	check(not _folk.is_hailing(islet.id), "a seat beside it: no more")
	_bus.guide_placed.emit(-1, Vector2.ZERO, null)
	# A later landing, its islet up.
	_bus.islet_shown.emit(islet.id, IsletBase.Stage.UP, 0, SOCKET, FACING, Rect2(), Rect2())
	var meta := RunMeta.new()
	_bus.hub_meta_told.emit(meta)
	check(_folk.is_hailing(islet.id), "nothing bought at the tome: it hails")
	for frame in 60:
		_folk._process(1.0 / 60.0)
	check_equal((_folk.get(&"_hails") as Dictionary)[islet.id], 1.0, "eased in")
	check_equal(_folk.picture_of(islet.id)[0], _folk.folk_of(islet.id).wave, "waving")
	_bus.place_near_changed.emit(0, &"tome", SOCKET)
	check(_folk.is_hailing(islet.id), "looking in is not enough")
	meta.set_rank(&"might", 1)
	_bus.hub_meta_told.emit(meta)
	check(not _folk.is_hailing(islet.id), "a boon bought: no more")
	check_equal(_folk.picture_of(islet.id)[0], _folk.folk_of(islet.id).wave, "the wave begun is waved out")
	for frame in ceili(HubFolkScript.HAIL_SECONDS * 60.0):
		_folk._process(1.0 / 60.0)
	check_equal(_folk.picture_of(islet.id)[0], _folk.folk_of(islet.id).look, "then it stands")


## A place is new to a save while it sells something and sold it nothing: a place that sells nothing (the codex) never is.
func test_which_places_are_new_to_a_save() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	for folk: FolkBase in FolkBase.all_of(registry):
		var meta := RunMeta.new()
		var sells: bool = folk.id in [&"scribe", &"binder", &"steward"]
		check_equal(PlaceRow.is_unused(registry, folk.place, folk.sells, meta), sells, "%s: for sale and nothing bought yet (no blueprint is found)" % folk.id)
		var ids: Callable = func(row: PlaceRow) -> StringName: return row.row_id()
		var priced: Callable = func(row: PlaceRow) -> bool: return not (row is IsletBase) and row.view(meta).price > 0
		var all: Array = PlaceRow.rows_at(registry, folk.place).filter(priced).map(ids)
		check_equal(PlaceRow.rows_in(registry, folk.place, folk.sells).filter(priced).map(ids), all, "%s: what its place sells is in the folders it names" % folk.id)
		if not all.is_empty():
			meta.set_rank(all[0], 1)
			check(not PlaceRow.is_unused(registry, folk.place, folk.sells, meta), "%s: bought there once" % folk.id)


## The registry, telling how often the whole content was asked for.
class CountingRegistry:
	extends RegistryScript
	var all_asked: int = 0

	func get_folders() -> Array[StringName]:
		all_asked += 1
		return super.get_folders()


## Regression (2027-01-02): to know who hails, the whole content was gone through at a run's first step, which loaded every
## staff's art. Nothing is asked in a run, and in the hub only what the place sells from.
func test_who_hails_is_known_without_the_whole_content() -> void:
	var registry := own(CountingRegistry.new()) as CountingRegistry
	registry.scan()
	_folk.setup(registry)
	_bus.hub_meta_told.emit(RunMeta.new())
	check((_folk.get(&"_unused") as Dictionary).is_empty(), "in a run nothing is asked")
	_bus.islet_shown.emit(&"scribe_islet", IsletBase.Stage.UP, 0, SOCKET, FACING, Rect2(), Rect2())
	check(_folk.is_hailing(&"scribe_islet"), "in the hub the Scribe hails")
	check_equal(registry.all_asked, 0, "and the whole content was not gone through")


## Its hand comes up, goes to and fro and comes down again, and it is over.
func test_a_wave_ends_as_it_began() -> void:
	for folk: FolkBase in FolkBase.all_of(root.get_node("Registry") as RegistryScript):
		check(folk.wave != null and folk.wave.get_width() == (FolkBase.WAVE_RISE + FolkBase.WAVE_LOOP) * folk.frame_size.x, "%s: its strip has its frames" % folk.id)
		var beats: int = FolkBase.WAVE_RISE * 2 + FolkBase.WAVE_LOOP * 2
		check_equal(folk.wave_rect(beats - 1, 2), folk.wave_rect(0, 2), "down the way it came")
		check(not folk.wave_rect(beats, 2).has_area(), "then over")


## Who hails from out of the picture is seen at its edge, the way to it, and goes as it comes into the picture.
func test_a_folk_out_of_the_picture_calls_from_its_edge() -> void:
	var markers: FolkMarkersScript = own(FolkMarkersScript.new()) as FolkMarkersScript
	root.add_child(markers)
	var views := ScreenViews.new()
	_bus.islet_shown.emit(WRIGHT_ISLET.id, IsletBase.Stage.READY, 0, SOCKET, FACING, Rect2(), Rect2())
	var at: Vector2 = _folk.calling()[WRIGHT_ISLET.id]
	var screen := Vector2(640, 360)
	views.set_single(screen, Transform2D(0.0, screen * 0.5 - at + Vector2(0, -400)), 1)
	for frame in 30:
		markers.step(1.0 / 60.0, _folk, views)
	var shown: Dictionary = markers.shown()
	check(shown.has(WRIGHT_ISLET.id), "seen at the edge")
	if shown.has(WRIGHT_ISLET.id):
		check((shown[WRIGHT_ISLET.id][0] as Vector2).is_equal_approx(Vector2(320, FolkMarkersScript.INSET)), "the edge nearest it (%s)" % shown[WRIGHT_ISLET.id][0])
		check((shown[WRIGHT_ISLET.id][1] as Vector2).is_equal_approx(Vector2.UP), "pointing to it")
		check_equal(shown[WRIGHT_ISLET.id][2], 1.0, "faded in")
	# The hub left while it calls: it fades, with nobody to ask any more.
	_bus.guide_placed.emit(-1, Vector2.ZERO, null)
	markers.step(1.0 / 60.0, _folk, views)
	check_equal(markers.shown().size(), 1, "fading")
	await root.get_tree().process_frame
	for frame in 30:
		markers.step(1.0 / 60.0, _folk, views)
	check(markers.shown().is_empty(), "the hub left: gone")
	_bus.islet_shown.emit(WRIGHT_ISLET.id, IsletBase.Stage.READY, 0, SOCKET, FACING, Rect2(), Rect2())
	for frame in 30:
		markers.step(1.0 / 60.0, _folk, views)
	views.set_single(screen, Transform2D(0.0, screen * 0.5 - at), 1)
	for frame in 30:
		markers.step(1.0 / 60.0, _folk, views)
	check(markers.shown().is_empty(), "in the picture: gone")


## Who is caged calls from there, and the call fades as the cage breaks; the gift's sign outlasts the beam.
func test_a_caged_folk_calls() -> void:
	var beams: FolkBeamsScript = own(FolkBeamsScript.new()) as FolkBeamsScript
	root.add_child(beams)
	beams.setup(root.get_node("Registry") as RegistryScript, Callable())
	beams.bind(_bus)
	_bus.folk_called.emit(&"scribe", Vector2(40, 50))
	var calls: Array = beams.get(&"_calls")
	check_equal(calls.size(), 1, "it calls")
	_bus.folk_freed.emit(0, &"scribe", Vector2(40, 50))
	for frame in FolkBeamsScript.LINE_FADE + 2:
		beams._process(1.0 / 60.0)
	check(calls.is_empty(), "freed: what it called fades")
	check_equal(beams.playing().size(), 1, "and its beam plays on")
