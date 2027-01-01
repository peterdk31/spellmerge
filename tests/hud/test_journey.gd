extends "res://tests/support/suite.gd"
## The journey (hud/panels/journey/, docs/milestones/journey-map.md): its road and the places on it, the party's walk, the
## styles' turn, and its screen: over the loading screen as a run begins, and between two places while the game stands.
## Stepped by hand, on a bus of its own; its pictures are loaded from the repository.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const DevRows := preload("res://hud/menus/dev/dev_rows.gd")

const FRAME: float = 1.0 / 60.0
const PATH: String = "user://test_journey_settings.cfg"
## Frames any way is over in, its pictures loaded and the curtain drawn four times.
const LONG: int = 900


## A registry that has none of the art asked of it.
class NoArt:
	extends "res://core/registry/registry.gd"
	var asked: int = 0

	func art_request(_path: String) -> bool:
		asked += 1
		return true

	func art_status(_path: String) -> ArtStatus:
		return ArtStatus.FAILED

	func art_take(_path: String) -> Texture2D:
		return null


var _bus: EventsScript = null
var _screen: JourneyScreen = null
var _loading_up: bool = false
var _walked: Array[Vector2i] = []


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_loading_up = false
	_walked.clear()


func after_each() -> void:
	TreeLater.picture = TreeLater.Picture.STANDS
	DirAccess.remove_absolute(PATH)


func _settings() -> SettingsFile:
	return SettingsFile.new(PATH)


func _made() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_screen = JourneyScreen.new()
	_screen.settings = _settings()
	_screen.party = func() -> Array[int]: return [0, 2] as Array[int]
	_screen.seats_here = func() -> int: return 0b101
	_screen.loading_is_up = func() -> bool: return _loading_up
	root.add_child(own(_screen))
	_screen.bind(_bus, root.get_node(^"Registry") as RegistryScript)
	_bus.journey_walked_requested.connect(func(player: int, place: int) -> void: _walked.append(Vector2i(player, place)))


func _run_places() -> Array[StringName]:
	var out: Array[StringName] = []
	for place in JourneyRoad.shared().places.slice(1):
		out.append(place.id)
	return out


## Steps until `done`, LONG frames at most; how many it took.
func _step_until(done: Callable) -> int:
	for frame in LONG:
		if bool(done.call()):
			return frame
		_screen.step(FRAME)
	check(false, "it came to an end (phase %d)" % _screen.phase)
	return LONG


func _in_phase(phase: JourneyScreen.Phase) -> Callable:
	return func() -> bool: return _screen.phase == phase


# --- the road ---------------------------------------------------------------------------------------


func test_the_road_goes_through_every_place_of_the_chamber_run_by_its_name() -> void:
	var registry: RegistryScript = root.get_node(^"Registry") as RegistryScript
	var road: JourneyRoad = JourneyRoad.shared()
	var run: RunDefinition = registry.get_resource(&"runs", &"chambers") as RunDefinition
	check(run != null, "the chamber run is there")
	var ids: Array[StringName] = _run_places()
	var levels: Array[MapRules] = run.level_rules()
	check_equal(levels.map(func(rules: MapRules) -> StringName: return rules.biome), ids, "the picture's places are the run's, in its order")
	for at in ids.size():
		check_equal(road.places[at + 1].name, levels[at].display_name, "%s is called what the game calls it" % ids[at])
	check_equal(road.find(&"nowhere"), JourneyRoad.NONE, "a place it does not know")


func test_the_road_has_no_gap_and_its_waiters_stand_on_it() -> void:
	var road: JourneyRoad = JourneyRoad.shared()
	var last: Vector2 = road.at(0.0)
	var along: float = 0.0
	while along < road.length():
		along += 4.0
		var here: Vector2 = road.at(along)
		check(here.distance_to(last) <= 4.1, "no jump at %s" % along)
		check(Rect2(Vector2.ZERO, JourneyRoad.SIZE).has_point(here), "on the picture at %s" % along)
		last = here
	for place in road.places:
		if place.figure != &"":
			check(place.from < place.mini and place.mini < place.boss and place.boss < place.to, "%s: its mini boss, then its boss" % place.id)


# --- the walk ---------------------------------------------------------------------------------------


func _walk(from: int, to: int, count: int) -> JourneyWalk:
	var view := JourneyView.new()
	view.road = JourneyRoad.shared()
	for seat in count:
		var staff := JourneyView.Staff.new()
		staff.seat = seat
		view.staffs.append(staff)
	return JourneyWalk.new(view, from, to)


func test_every_party_walks_every_way_smoothly_and_in_time() -> void:
	for to in range(1, JourneyRoad.shared().places.size()):
		for count in range(1, 5):
			var walk: JourneyWalk = _walk(to - 1, to, count)
			var what: String = "%d to place %d" % [count, to]
			check(walk.length() >= 4.0 and walk.length() <= 6.0, "%s take 4 to 6 seconds (%s)" % [what, walk.length()])
			var feet: Array[Vector2] = []
			for staff in walk.view.staffs:
				feet.append(staff.foot)
			var most: float = 0.0
			var zoom: float = walk.view.zoom
			var turned: float = 0.0
			while not walk.is_done():
				walk.step(FRAME)
				for index in count:
					most = maxf(most, feet[index].distance_to(walk.view.staffs[index].foot))
					feet[index] = walk.view.staffs[index].foot
				turned = maxf(turned, absf(walk.view.zoom - zoom))
				zoom = walk.view.zoom
			check(most > 0.5 and most < 14.0, "%s: no staff jumps from one frame to the next (%s px)" % [what, most])
			check(turned < 0.05, "%s: the picture draws back smoothly" % what)
			check_equal(walk.view.awake[to], 1.0, "%s: the place is awake" % what)
			check_equal(walk.view.zoom, 1.0, "%s: the whole picture is seen at the end" % what)
			check_equal(walk.view.named, 1.0, "%s: its name is written" % what)
			for index in range(1, count):
				check(feet[index - 1].distance_to(feet[index]) > 12.0, "%s: none stands in another" % what)


func test_the_places_behind_are_beaten_and_the_ones_ahead_asleep() -> void:
	var walk: JourneyWalk = _walk(2, 3, 2)
	check_equal(Array(walk.view.beaten), [1, 1, 1, 0, 0, 0], "beaten, but for the one walked to and those after")
	check_equal(walk.view.awake[3], 0.0, "it sleeps until they come")
	check_equal(walk.view.awake[4], 0.0, "and so does the next")


func test_a_saved_run_only_shows_where_the_party_stands() -> void:
	var walk: JourneyWalk = _walk(3, 3, 4)
	check(walk.length() < 2.5, "it is short")
	var stood: Vector2 = walk.view.staffs[0].foot
	while not walk.is_done():
		walk.step(FRAME)
	check(stood.distance_to(walk.view.staffs[0].foot) < 1.0, "and nobody walks")


func test_a_press_hurries_the_walk() -> void:
	var walk: JourneyWalk = _walk(1, 2, 3)
	walk.hurry()
	var frames: int = 0
	while not walk.is_done():
		walk.step(FRAME)
		frames += 1
	check(frames < 90, "over in a second or so (%d frames)" % frames)
	check_equal(walk.view.awake[2], 1.0, "with nothing left out")


# --- the styles -------------------------------------------------------------------------------------


func test_new_runs_take_the_styles_in_turn_and_a_saved_one_keeps_its_own() -> void:
	var ids: Array[StringName] = JourneyStyles.ALL.keys()
	var seen: Array[StringName] = []
	for run in ids.size() + 1:
		var now: StringName = JourneyStyles.turn(_settings(), true)
		seen.append(now)
		check_equal(JourneyStyles.turn(_settings(), false), now, "gone on with, it keeps the style")
	check_equal(seen, ids + [ids[0]] as Array[StringName], "each in its turn, kept over a restart")


func test_a_pinned_style_always_shows() -> void:
	var pin: StringName = JourneyStyles.pin_next(_settings())
	check_equal(pin, JourneyStyles.ALL.keys()[0], "the first pin")
	for run in 3:
		check_equal(JourneyStyles.turn(_settings(), true), pin, "whatever the turn")
	for more in JourneyStyles.ALL.size():
		pin = JourneyStyles.pin_next(_settings())
	check_equal(pin, &"", "round to none again")


func test_every_style_draws_every_way() -> void:
	var registry: RegistryScript = root.get_node(^"Registry") as RegistryScript
	for id: StringName in JourneyStyles.ALL:
		check(JourneyStyles.name_of(id) != JourneyStyles.name_of(&""), "%s has a name" % id)
		for to in range(1, JourneyRoad.shared().places.size()):
			var style: JourneyStyle = JourneyStyles.made(id)
			for path in style.pictures():
				check(RegistryScript.is_art_path(path), "%s is loaded as art" % path)
				style.held[path] = registry.art_take(path)
				check(style.held[path] != null, "%s is there" % path)
			var walk: JourneyWalk = _walk(to - 1, to, 4)
			root.add_child(own(style))
			style.begin(walk.view)
			while not walk.is_done():
				walk.step(0.25)
				style.show_view(walk.view, 0.25)
		for moment: StringName in JourneyStyle.MOMENTS:
			var sound: StringName = (own(JourneyStyles.made(id)) as JourneyStyle).sound_of(moment)
			check(sound != &"", "%s has a sound for %s" % [id, moment])
			check(FileAccess.file_exists("res://audio/sfx/%s/%s.sound.json" % [sound, sound]), "%s is made" % sound)


# --- the screen -------------------------------------------------------------------------------------


func test_between_two_places_it_shows_the_way_and_then_says_so() -> void:
	_made()
	_bus.journey_opened.emit(_run_places(), 1, 2, true, [] as Array[StringName])
	check(_screen.is_showing(), "it shows")
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	check_equal(_screen.view.staffs.size(), 2, "the party's staffs, one a player")
	check_equal(_screen.view.staffs[1].seat, 2, "each in its seat's colour")
	check_equal(_screen.view.here, 3, "on the way to the third place")
	check(_walked.is_empty(), "nothing said yet")
	var frames: int = _step_until(_in_phase(JourneyScreen.Phase.DARK))
	check(frames > 240, "the walk is seen whole (%d frames)" % frames)
	check_equal(_walked, [Vector2i(0, 2), Vector2i(2, 2)] as Array[Vector2i], "said for each seat played here, for that place")
	_bus.journey_closed.emit()
	_step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(not _screen.visible, "and it is gone")


func test_a_press_hurries_it_and_a_second_ends_it() -> void:
	_made()
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	_screen.press()
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	_screen.press()
	_screen.press()
	var frames: int = _step_until(_in_phase(JourneyScreen.Phase.DARK))
	check(frames < 40, "over at once (%d frames)" % frames)
	check_equal(_walked.size(), 2, "and said")


func test_another_machine_s_word_takes_it_away_unsaid() -> void:
	_made()
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	_bus.journey_closed.emit()
	_step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(_walked.is_empty(), "the game went on already")


## The link is lost while the party walks: what says so must be seen, and the game is not left standing in the journey.
func test_it_goes_for_another_screen_though_the_game_stands() -> void:
	_made()
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	_screen.put_away()
	check(_screen.is_showing(), "by its curtain, not in one frame")
	var frames: int = _step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(frames < 60, "gone at once (%d frames)" % frames)
	check_equal(_walked.size(), 2, "it counts as walked")
	_bus.journey_opened.emit(_run_places(), 1, 2, true, [] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.DARK))
	_screen.step(FRAME)
	check_equal(_screen.phase, JourneyScreen.Phase.DARK, "the next one waits for the game again")


func test_a_run_s_world_waits_behind_the_first_walk() -> void:
	_made()
	_loading_up = true
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	check(not _screen.let_go(), "the world made, it waits for the walk")
	_step_until(func() -> bool: return _screen.phase == JourneyScreen.Phase.DARK or _screen.let_go())
	check_equal(_screen.phase, JourneyScreen.Phase.DARK, "it may go once the curtain is down")
	check(_walked.is_empty(), "nothing is said of a run's start: its world waits for its screens")
	_screen.step(FRAME)
	check_equal(_screen.phase, JourneyScreen.Phase.DARK, "dark as long as the loading screen is there")
	_loading_up = false
	_step_until(_in_phase(JourneyScreen.Phase.HIDDEN))


## The owner, 2026-12-31: "there was a loading bar for a second or so, before the map was shown". Its pictures were only
## asked for once the run had begun.
func test_its_pictures_are_there_before_the_run_begins() -> void:
	for saved: bool in [false, true]:
		_made()
		if saved:
			_bus.saved_run_foreseen.emit(&"chambers")
		else:
			_bus.run_foreseen.emit(&"chambers", 1)
		check(_screen.is_due(), "a run of rooms: its journey is what shows first")
		check_equal(String(_settings().get_setting(JourneyStyles.LAST_KEY, "")), "ink" if saved else "", "no turn is taken yet")
		_step_until(func() -> bool: return _screen._pictures.is_ready())
		var held: Array[String] = _screen._pictures.held.keys()
		check(not held.is_empty(), "loaded ahead")
		_loading_up = true
		_bus.journey_opened.emit(_run_places(), 0 if saved else -1, 0, true, [] as Array[StringName])
		var frames: int = _step_until(_in_phase(JourneyScreen.Phase.SHOWN))
		check(frames <= ceili(JourneyScreen.CURTAIN_TIME / FRAME) + 1, "shown as soon as the curtain is down (%d frames)" % frames)
		check_equal(_screen._pictures.held.keys(), held, "in the very style they were loaded for")
		check(not _screen.is_due(), "and no longer due")
		_settings().set_setting(JourneyStyles.LAST_KEY, "ink")


## A saved run goes on in one piece: its journey is told, and only then the loading screen comes.
func test_a_saved_run_shows_no_loading_bar_first() -> void:
	_made()
	var loading := LoadingScript.new()
	loading.events = _bus
	loading.is_quiet = _screen.is_due
	root.add_child(own(loading))
	loading.set_process(false)
	_bus.saved_run_foreseen.emit(&"chambers")
	_bus.journey_opened.emit(_run_places(), 0, 0, true, [] as Array[StringName])
	_bus.world_waiting_changed.emit(true)
	check(loading.visible, "it is there")
	check_equal(loading._words.modulate.a, 0.0, "and says nothing")
	_loading_up = true
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	_screen.step(FRAME)
	check_equal(TreeLater.picture, TreeLater.Picture.SWEEPS, "the picture draws back a little: the frame is its own")
	var zoom: float = 0.0
	while TreeLater.picture == TreeLater.Picture.SWEEPS:
		_screen.step(FRAME)
		zoom = _screen.view.zoom
	check_equal(zoom, 1.0, "to its end")


func test_a_run_without_a_journey_loads_none_and_none_stay_for_it() -> void:
	_made()
	_bus.run_foreseen.emit(&"chambers", 1)
	_step_until(func() -> bool: return _screen._pictures.is_ready())
	_bus.run_foreseen.emit(&"crypt", 1)
	check(not _screen.is_due() and _screen._pictures.held.is_empty(), "the switch chose another run: let go")
	_bus.saved_run_foreseen.emit(&"chambers")
	_bus.saved_run_foreseen.emit(&"")
	check(not _screen.is_due(), "back from the party screen: none comes")


## The owner, 2026-12-31: "When the map zoomed out, the framerate dropped significantly." The world was made in the same
## frames, at a loading screen's share of each.
func test_the_world_made_behind_it_gives_way_while_the_picture_moves() -> void:
	_made()
	_loading_up = true
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [] as Array[StringName])
	_screen.step(FRAME)
	check_equal(TreeLater.picture, TreeLater.Picture.MOVES, "the curtain comes down")
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	var zoom: float = _screen.view.zoom
	var foot: Vector2 = _screen.view.staffs[0].foot
	for frame in LONG:
		_screen.step(FRAME)
		if not is_equal_approx(_screen.view.zoom, zoom):
			check_equal(TreeLater.picture, TreeLater.Picture.SWEEPS, "drawn back: the frame is the picture's alone (zoom %.3f)" % zoom)
		elif _screen.view.staffs[0].foot != foot:
			check_equal(TreeLater.picture, TreeLater.Picture.MOVES, "walking")
		zoom = _screen.view.zoom
		foot = _screen.view.staffs[0].foot
	check_equal(zoom, 1.0, "drawn back whole")
	check_equal(TreeLater.picture, TreeLater.Picture.STANDS, "it stands: the world has the frame")
	_screen.is_held = func() -> bool: return true
	_screen.step(FRAME)
	check_equal(TreeLater.picture, TreeLater.Picture.STANDS, "held still by the pause menu")
	_screen.is_held = func() -> bool: return false
	_screen.clear()
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	check_equal(TreeLater.picture, TreeLater.Picture.STANDS, "between two places nothing is made in slices")


func test_a_run_s_start_shows_the_staffs_the_party_brings() -> void:
	_made()
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [&"star", &"", &"moon", &""] as Array[StringName])
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	var heads: Array[StringName] = []
	for staff in _screen.view.staffs:
		heads.append(staff.base.id if staff.base != null else &"")
	check_equal(heads, [&"star", &"moon"] as Array[StringName], "each its own, though no wizard stands yet")


func test_a_run_let_go_by_another_machine_does_not_stay_under_the_picture() -> void:
	_made()
	_loading_up = true
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [] as Array[StringName])
	_bus.world_waiting_changed.emit(false)
	_bus.world_waiting_changed.emit(true)
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	_screen.step(FRAME)
	check_equal(_screen.phase, JourneyScreen.Phase.SHOWN, "it shows while the world waits")
	_bus.world_waiting_changed.emit(false)
	_loading_up = false
	var frames: int = _step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(frames < 60, "gone at once (%d frames)" % frames)


func test_a_machine_on_its_way_in_sees_no_journey_and_comes_in_after_it() -> void:
	_made()
	_bus.online_coming_in_changed.emit(true, 0.4)
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	_bus.journey_closed.emit()
	check(not _screen.is_showing(), "one caught up on is not shown")
	_bus.journey_opened.emit(_run_places(), 1, 2, false, [] as Array[StringName])
	check(not _screen.is_showing(), "nor one under way, while the loading screen stands")
	var loading := own(LoadingScript.new()) as LoadingScript
	loading.events = _bus
	loading.stays = _screen.is_covering
	root.add_child(loading)
	loading.call(&"_on_coming_in_changed", true, 1.0)
	for frame in LoadingScript.COVER_FRAMES:
		loading.advance()
	_bus.online_coming_in_changed.emit(false, 0.0)
	loading.call(&"_on_coming_in_changed", false, 0.0)
	var curtain: ColorRect = _screen.get(&"_curtain")
	check(curtain.color.a < 0.1, "nothing jumps: the curtain draws down over the loading screen")
	for frame in 60:
		check(curtain.color.a >= 1.0 or loading.is_down(), "which stays until it is covered")
		_screen.step(FRAME)
		loading.advance()
	check(not loading.visible, "and goes then")
	check_equal(_screen.phase, JourneyScreen.Phase.DARK, "there while the others walk: dark")
	_bus.journey_closed.emit()
	_step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(_walked.is_empty(), "and in with them, with no word said for anybody")


func test_a_picture_that_cannot_be_had_is_asked_for_once() -> void:
	var without := own(NoArt.new()) as NoArt
	var pictures := JourneyPictures.new()
	pictures.registry = without
	pictures.want(["res://art/journey/none.png"] as Array[String])
	for frame in 10:
		pictures.step()
	check(pictures.has_failed() and not pictures.is_ready(), "it is known not to come")
	check_equal(without.asked, 1, "and asked for no more")


func test_the_picture_lives_on_while_a_run_s_world_is_made() -> void:
	_made()
	_loading_up = true
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [] as Array[StringName])
	for frame in LONG:
		_screen.step(FRAME)
	check_equal(_screen.phase, JourneyScreen.Phase.SHOWN, "the walk done, the picture still stands")
	check(not _screen.let_go(), "the world is made now")
	_step_until(func() -> bool: return _screen.let_go())


func test_the_loading_screen_keeps_its_world_until_it_may_go() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	var loading := LoadingScript.new()
	loading.events = _bus
	loading.seats_here = func() -> int: return 1
	var may: Array[bool] = [false]
	loading.may_show = func() -> bool: return may[0]
	root.add_child(own(loading))
	loading.set_process(false)
	var shown: Array[int] = []
	_bus.world_shown_requested.connect(func(player: int) -> void: shown.append(player))
	_bus.world_waiting_changed.emit(true)
	for frame in 30:
		loading.advance()
	check(shown.is_empty(), "held")
	may[0] = true
	loading.advance()
	check_equal(shown, [0] as Array[int], "let go")


func test_a_place_the_picture_does_not_know_holds_nobody_up() -> void:
	_made()
	_bus.journey_opened.emit([&"crypt", &"moon"] as Array[StringName], 0, 1, true, [] as Array[StringName])
	check(not _screen.is_showing(), "nothing shows")
	check_equal(_walked.size(), 2, "and the game is told to go on")


func test_where_nobody_looks_it_never_shows() -> void:
	_made()
	_screen.enabled = false
	_bus.journey_opened.emit(_run_places(), -1, 0, true, [] as Array[StringName])
	check(not _screen.is_showing() and _screen.let_go(), "a run's start is let go at once")
	_bus.journey_opened.emit(_run_places(), 0, 1, true, [] as Array[StringName])
	check(not _screen.is_showing(), "and so is the next place")
	check_equal(_walked.size(), 2, "said at once")


func test_the_developer_menu_shows_any_way_with_any_party() -> void:
	_made()
	var tries: JourneyTry = _screen.get_node(^"Try") as JourneyTry
	check(tries.is_in_group(JourneyTry.GROUP), "the menu finds it")
	var listed: Array[Dictionary] = DevRows.rows(DevRows.TOOLS, DevRows.JOURNEY_SECTION, null, null, 1, {DevRows.JOURNEY_SECTION: tries.rows()})
	check_equal(listed.size(), 2 + JourneyRoad.shared().places.size(), "style, staffs, every way, a saved run")
	check(not tries.pick(JourneyTry.STAFFS), "a choice shows nothing")
	check_equal(tries.staffs, 1, "one staff")
	check(tries.pick(&"4"), "the way to the fourth place")
	_step_until(_in_phase(JourneyScreen.Phase.SHOWN))
	check_equal(_screen.view.staffs.size(), 1, "with one staff")
	_step_until(_in_phase(JourneyScreen.Phase.HIDDEN))
	check(_walked.is_empty(), "the game never hears of it")
	check_equal(JourneyStyles.turn(_settings(), true), JourneyStyles.ALL.keys()[0], "and no turn is taken by it")


func test_only_a_staff_with_eyes_on_its_sheet_is_drawn_without_others() -> void:
	var registry := root.get_node(^"Registry") as RegistryScript
	check(JourneyFigure.has_eyes_drawn(registry.get_resource(&"wizard", &"favourite_staff") as StaffBase), "the Favourite's are on its sheet")
	check(not JourneyFigure.has_eyes_drawn(registry.get_resource(&"wizard", &"wellspring") as StaffBase), "the Wellspring's are not")
	check(not JourneyFigure.has_eyes_drawn(registry.get_resource(&"wizard", &"curl") as StaffBase), "nor the curl's")
