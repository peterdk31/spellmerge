extends "res://tests/support/suite.gd"
## The HUD's panels work only on change (the performance pass of 2026-12-14, Audit B; hud/README.md,
## "Work only on change"): each part made change-driven is played beside its every-frame twin (its
## `every_frame` switch on), both fed the same frames, and compared frame by frame: what the two show
## is the same at every frame, and the change-driven one skipped work on the quiet frames.
##
## - **The staff tiles** (`staff_row.gd`): two HUDs on one bus with the real `Spells` play a fight of
##   four seats: casts, delays, recharges, fizzles for want of mana, a staff long enough to scroll, the
##   reload style switched and a menu opened and closed, with frames between the ticks (a frame with no
##   tick reads the same numbers). Then a row stepped by hand through seeded numbers with sigils,
##   so the glow, the arrows and the slide are in it too.
## - **The map's legend** (`map_legend.gd`): the peek, the large map, the pick and its tag, each
##   rising and sinking, then quiet; laid out the same every frame.
## - **The boss's invitation** (`boss_join_prompts.gd`): offered, fading in and out, its bar draining;
##   the same prompts and bars every frame, and no redraw while none shows.
## - **The seats' poll** (`panels.gd`, `poll`): two HUDs, each on its own bus, input and focus, fed the
##   same presses of four seats (taps and holds of the map, the builder, the Select menu, the pause
##   menu, the d-pad, take, alternate, extra, an item and a stone in reach); every request each sends
##   and every seat's menus are the same at every frame, and quiet seats were skipped.
const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const RowScript := preload("res://hud/panels/player_panel/staff_row.gd")
const MapLegendScript := preload("res://hud/panels/map_legend.gd")
const BossJoinPromptsScript := preload("res://hud/panels/boss_join_prompts.gd")
const DevComboScript := preload("res://hud/menus/dev/dev_combo.gd")
const FakeCards := preload("res://tests/support/fake_cards.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
## Loaded, not preloaded: the scene is also the "Hud" autoload (tests/README.md).
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
## A save no test writes, so a Hud never reads the real settings (`user://settings.cfg`).
const NO_SAVE: String = "user://test_no_save.cfg"

const DT: float = 1.0 / 60.0
const CARDS: int = 20
const FIRST_WIZARD: int = 3
const SEATS: int = 4
const STAFFS: int = 4
## The fight's frames, and every how many a tick is left out (a frame between two ticks).
const FIGHT_FRAMES: int = 720
const NO_TICK_EVERY: int = 3

var _bus: EventsScript
var _spells: SpellsScript
var _mgr: ManagerScript
var _staff: StaffBase


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_mgr = own(ManagerScript.new()) as ManagerScript
	_mgr.events = _bus
	_mgr.set_cap(512)
	_mgr.actors = own(ActorSeats.table(SEATS, FIRST_WIZARD)) as ActorSeats.ActorsScript
	_spells = own(SpellsScript.new()) as SpellsScript
	_spells.registry = own(FakeCards.registry(CARDS, &"carrier"))
	_spells.bind(_mgr, _bus)
	_staff = StaffBase.new()
	_staff.slots = CARDS
	_staff.cooldown = 0.3


## A HUD on the test's bus, its frame stepped by hand (`step_staffs`), every staff row every frame
## when `every_frame`.
func _hud(every_frame: bool) -> HudScript:
	var hud := (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	hud.events = _bus
	hud.settings = SettingsFile.new(NO_SAVE)
	hud.ui_focus = own(UIFocusScript.new()) as UIFocusScript
	hud.spells = _spells
	root.add_child(hud)
	own(hud)
	hud.set_process(false)
	for player in SEATS:
		for staff in STAFFS:
			hud.get_panel(player).staff_row(staff).every_frame = every_frame
	return hud


func _caster(player: int) -> int:
	return _mgr.actors.home_of_seat(player)


func _build(player: int, staff: int, count: int) -> void:
	var row: Array[StringName] = []
	for at in CARDS:
		row.append(FakeCards.id(at) if at < count else &"")
	_spells.install_staff(_caster(player), staff, _spells.compile_staff(row, _staff))
	_bus.staff_changed.emit(player, staff, _spells.staff_view(row, _staff))


## What a row shows and will step from, as one list: two rows with equal lists draw the same pixels
## (its looks' numbers, and those it last asked to be drawn, are what its redraws follow) and step on
## alike.
static func _row_state(row: RowScript) -> Array:
	return [row.visible, row.next_cast(), row.face_card(), row.scroll(), row.scroll_target(), row.arrow_in(-1), row.arrow_in(1),
		row.glow(), row.is_rimmed(), row.is_fizzling(), row.cooldown_fill(), row.is_recharging(), row.is_winding(),
		row.call(&"_tile_looks"), row.call(&"_strip_looks"), row.call(&"_cover_looks"), row.glyph().modulate, row.size,
		row.get(&"_tile_drawn"), row.get(&"_strip_drawn"), row.get(&"_cover_drawn")]


## Every row of `fast` against its twin in `slow`; the first difference, or "".
static func _differs(fast: HudScript, slow: HudScript) -> String:
	for player in SEATS:
		for staff in STAFFS:
			var a: Array = _row_state(fast.get_panel(player).staff_row(staff))
			var b: Array = _row_state(slow.get_panel(player).staff_row(staff))
			if a != b:
				return "P%d staff %d: %s, every frame %s" % [player + 1, staff + 1, a, b]
	return ""


func test_the_staff_tiles_over_a_played_fight_match_their_every_frame_twin() -> void:
	var fast: HudScript = _hud(false)
	var slow: HudScript = _hud(true)
	for player in SEATS:
		_bus.player_joined.emit(player)
	_bus.room_entered.emit(&"arena_01", 0)
	_build(0, 0, CARDS)
	_build(0, 1, 3)
	_build(1, 0, 2)
	_build(2, 2, 4)
	_build(3, 3, 1)
	for player in SEATS:
		for staff in STAFFS:
			_bus.staff_mana_changed.emit(player, staff, 100.0, 100.0)
	# Who casts what, and every how many frames.
	var plays: Array[Vector3i] = [Vector3i(0, 0, 5), Vector3i(0, 1, 23), Vector3i(1, 0, 11), Vector3i(2, 2, 17), Vector3i(3, 3, 41)]
	var first_difference: String = ""
	var at_frame: int = -1
	for frame in FIGHT_FRAMES:
		match frame:
			150:
				# Seat 2's mana runs dry: its presses fizzle, and its casts read short.
				_bus.staff_mana_changed.emit(1, 0, 0.0, 100.0)
			300:
				_bus.staff_mana_changed.emit(1, 0, 100.0, 100.0)
				for hud: HudScript in [fast, slow]:
					hud.call(&"_on_reload_style_changed", false)
			420:
				fast.ui_focus.opened.emit(2)
				slow.ui_focus.opened.emit(2)
			460:
				fast.ui_focus.closed.emit(2)
				slow.ui_focus.closed.emit(2)
			520:
				# A staff built anew mid-fight.
				_build(2, 2, 6)
		for play: Vector3i in plays:
			if frame % play.z == 0:
				var mana: float = 0.0 if play.x == 1 and frame >= 150 and frame < 300 else 1000.0
				_spells.cast_staff(_caster(play.x), play.y, Vector2.ZERO, Vector2.RIGHT, mana)
		if frame % NO_TICK_EVERY != NO_TICK_EVERY - 1:
			_mgr.step(DT)
			_spells.step(DT)
		fast.step_staffs()
		slow.step_staffs()
		if first_difference == "":
			first_difference = _differs(fast, slow)
			at_frame = frame
	check_equal(first_difference, "", "the change-driven tiles show what the every-frame ones do (first differing at frame %d)" % at_frame)
	var rested: int = 0
	for player in SEATS:
		for staff in STAFFS:
			rested += fast.get_panel(player).staff_row(staff).rests
			check_equal(slow.get_panel(player).staff_row(staff).rests, 0, "an every-frame row never rests")
	check(rested > FIGHT_FRAMES, "the quiet frames were skipped (%d)" % rested)


func test_a_row_with_sigils_and_a_long_strip_matches_its_every_frame_twin() -> void:
	var rows: Array[RowScript] = []
	for every_frame: bool in [false, true]:
		var row := RowScript.new()
		row.every_frame = every_frame
		root.add_child(row)
		own(row)
		rows.append(row)
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.GOLD)
	var icon: Texture2D = ImageTexture.create_from_image(image)
	var casts: Array = []
	var icons: Array[Texture2D] = []
	for c in 12:
		casts.append({"slots": PackedInt32Array([c]), "wasted": {}})
		icons.append(icon)
	var plan: Dictionary = {"casts": casts}
	var sigils: Array[Texture2D] = [icon, icon]
	for row in rows:
		row.strip_width = 120.0
		row.set_plan(plan, icons, sigils)
	var random := RandomNumberGenerator.new()
	random.seed = 20261214
	var cursor: int = 0
	var left: float = 0.0
	var winding: bool = false
	var firing: int = RowScript.FIRING_UNKNOWN
	var live: bool = false
	var shut: float = 0.0
	var first_difference: String = ""
	for frame in 900:
		# A change every few frames, else the same numbers (the quiet frames between).
		if random.randi() % 6 == 0:
			match random.randi() % 8:
				0:
					cursor = (cursor + 1) % 12
					left = 0.4
				1:
					cursor = random.randi() % 12
				2:
					left = maxf(left - 0.1, 0.0)
				3:
					winding = not winding
					left = 0.3 if winding else 0.0
				4:
					firing = random.randi_range(-1, 11)
				5:
					live = not live
					for row in rows:
						row.set_sigils_live(live)
				6:
					var fizzle: bool = random.randi() % 2 == 0
					var width: float = 100.0 + float(random.randi() % 40)
					for row in rows:
						if fizzle:
							row.fizzle()
						else:
							row.strip_width = width
				7:
					shut = 0.0 if shut > 0.0 else 5.0
		for row in rows:
			row.set_timing(cursor, left, winding, firing, shut)
		if first_difference == "":
			var a: Array = _row_state(rows[0])
			var b: Array = _row_state(rows[1])
			if a != b:
				first_difference = "frame %d: %s, every frame %s" % [frame, a, b]
	# At rest, then the strip resized or the style switched under the same numbers: the next frame
	# draws the new look.
	var changes: Array[Callable] = [
		func(row: RowScript) -> void: row.strip_width = 60.0,
		func(row: RowScript) -> void: row.style = RowScript.Style.NEXT_CAST,
		func(row: RowScript) -> void: row.strip_width = 140.0,
		func(row: RowScript) -> void: row.style = RowScript.Style.BUTTON,
		func(row: RowScript) -> void: row.strip_width = 90.0,
	]
	for change: Callable in changes:
		var settled: bool = false
		for frame in 60:
			for row in rows:
				row.set_timing(7, 0.4, false, RowScript.FIRING_UNKNOWN)
			if rows[0].get(&"_at_rest"):
				settled = true
				break
		check(settled, "the row came to rest before the change")
		for row in rows:
			change.call(row)
		for frame in 6:
			for row in rows:
				row.set_timing(7, 0.4, false, RowScript.FIRING_UNKNOWN)
			if first_difference == "":
				var a: Array = _row_state(rows[0])
				var b: Array = _row_state(rows[1])
				if a != b:
					first_difference = "change %d, frame %d: %s, every frame %s" % [changes.find(change), frame, a, b]
	check_equal(first_difference, "", "the hand-stepped row shows what its every-frame twin does")
	check(rows[0].rests > 0 and rows[1].rests == 0, "the change-driven row rested (%d), the twin never" % rows[0].rests)


## Every strip and tag of `legend` as laid out: shown or not, and where.
static func _legend_state(legend: MapLegendScript) -> Array:
	var out: Array = []
	for seat in MapLegendScript.SEATS:
		var strip: Control = legend.strip_of(seat)
		var tag: Control = legend.tag_of(seat)
		out.append([legend.stage_of(seat), legend.tag_stage_of(seat), legend.says(seat), strip.visible, tag.visible])
		if strip.visible:
			out.append(strip.get_rect())
		if tag.visible:
			out.append(tag.get_rect())
	return out


func test_the_map_legend_matches_its_every_frame_twin() -> void:
	var legends: Array[MapLegendScript] = []
	var input := own(InputManagerScript.new()) as InputManagerScript
	for every_frame: bool in [false, true]:
		var legend := MapLegendScript.new()
		legend.every_frame = every_frame
		root.add_child(legend)
		own(legend)
		legend.bind(_bus, input)
		legends.append(legend)
	var step: float = 1.0 / MapLegendScript.FPS
	var first_difference: String = ""
	# Quiet, the peek, the large map and its pick, a moved frame, the pick gone, closed, quiet again.
	for frame in 160:
		var full: int = 1 if frame >= 40 and frame < 120 else 0
		var picking: int = 1 if frame >= 50 and frame < 100 else 0
		match frame:
			20:
				_bus.map_frame_shown.emit(0, Rect2i(40, 30, 200, 120), true)
			55:
				_bus.map_pick_shown.emit(0, Rect2i(100, 50, 30, 20))
			70:
				_bus.map_frame_shown.emit(0, Rect2i(60, 40, 200, 120), true)
			90:
				_bus.map_pick_shown.emit(0, Rect2i())
			125:
				_bus.map_frame_shown.emit(0, Rect2i(60, 40, 200, 120), false)
		for legend in legends:
			legend.step(step, full, picking, Transform2D.IDENTITY)
		if first_difference == "":
			var a: Array = _legend_state(legends[0])
			var b: Array = _legend_state(legends[1])
			if a != b:
				first_difference = "frame %d: %s, every frame %s" % [frame, a, b]
	check_equal(first_difference, "", "the change-driven legend lays out what its every-frame twin does")
	check(legends[0].skips > 0 and legends[1].skips == 0, "the quiet frames laid nothing out (%d), the twin's every one" % legends[0].skips)


## What `prompts` shows of seats 0 and 1: each one's bar, whether it is wanted, and its prompt if made.
static func _prompts_state(prompts: BossJoinPromptsScript) -> Array:
	var out: Array = []
	var hints: Array = prompts.get(&"_hints")
	for player in 2:
		out.append([prompts.bar_of(player), prompts.wants(player)])
		var hint: Control = hints[player]
		if hint != null:
			out.append([hint.visible, hint.position, hint.modulate])
	return out


func test_the_boss_invitation_matches_its_every_frame_twin_and_draws_nothing_while_none_shows() -> void:
	var input := own(InputManagerScript.new()) as InputManagerScript
	input.joy_name_provider = func(_device: int) -> String: return "Xbox One Controller"
	input.join(InputManagerScript.KEYBOARD)
	input.join(0)
	var prompts: Array[BossJoinPromptsScript] = []
	var draws: Array[int] = [0, 0]
	for every_frame: bool in [false, true]:
		var made := BossJoinPromptsScript.new()
		made.every_frame = every_frame
		root.add_child(made)
		own(made)
		made.bind(_bus, input)
		var at: int = prompts.size()
		made.draw.connect(func() -> void: draws[at] += 1)
		prompts.append(made)
	var menus: Array[bool] = [false, false, false, false]
	var first_difference: String = ""
	var quiet_draws: int = -1
	var was_shown: bool = false
	var cleared: int = 0
	for frame in 240:
		match frame:
			30:
				_bus.boss_join_offered.emit(1, 7, 1.5)
			60:
				_bus.boss_join_offered.emit(0, 7, 2.0)
			200:
				_bus.boss_join_offered.emit(1, -1, 0.0)
				_bus.boss_join_offered.emit(0, -1, 0.0)
			225:
				quiet_draws = draws[0]
		var drawn_before: int = draws[0]
		for made in prompts:
			made.step(DT, menus)
		await process_frame
		var shown: bool = false
		for hint: Control in prompts[0].get(&"_hints"):
			shown = shown or (hint != null and hint.visible)
		if was_shown and not shown:
			# The last prompt gone: its bar is drawn away once.
			check_equal(draws[0], drawn_before + 1, "the frame the last prompt goes draws once, clearing its bar")
			cleared += 1
		was_shown = shown
		if first_difference == "":
			var a: Array = _prompts_state(prompts[0])
			var b: Array = _prompts_state(prompts[1])
			if a != b:
				first_difference = "frame %d: %s, every frame %s" % [frame, a, b]
	check_equal(first_difference, "", "the change-driven prompts show what their every-frame twins do")
	check(draws[0] > 0 and draws[0] < draws[1], "it drew while a prompt showed (%d), fewer than every frame (%d)" % [draws[0], draws[1]])
	check_equal(draws[0], quiet_draws, "nothing drawn once every prompt has gone")
	check(cleared > 0, "a last prompt went")


## One twin of the poll test: its own bus, input, focus and HUD; every `*_requested` signal the HUD
## sends written down, a frame at a time.
class PollTwin:
	extends RefCounted
	var bus: EventsScript
	var input: InputManagerScript
	var focus: UIFocusScript
	var hud: HudScript
	var sent: Array = []

	func record(...args: Array) -> void:
		sent.append(args)


func _poll_twin(every_frame: bool) -> PollTwin:
	var twin := PollTwin.new()
	twin.bus = own(EventsScript.new()) as EventsScript
	twin.input = own(InputManagerScript.new()) as InputManagerScript
	twin.focus = own(UIFocusScript.new()) as UIFocusScript
	twin.focus.input = twin.input
	twin.focus.events = twin.bus
	twin.focus._ready()
	twin.hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	twin.hud.events = twin.bus
	twin.hud.settings = SettingsFile.new(NO_SAVE)
	twin.hud.ui_focus = twin.focus
	twin.hud.input = twin.input
	twin.hud.poll_every_frame = every_frame
	root.add_child(twin.hud)
	own(twin.hud)
	twin.hud.set_process(false)
	for info: Dictionary in twin.bus.get_signal_list():
		var named: String = info["name"]
		if named.ends_with("_requested"):
			twin.bus.connect(named, twin.record.bind(named))
	for seat in SEATS:
		twin.input.add_virtual_device(seat)
		twin.bus.player_joined.emit(seat)
	twin.bus.room_entered.emit(&"arena_01", 0)
	return twin


## What a twin's seats show of their menus, and what its HUD sent this frame.
static func _poll_state(twin: PollTwin) -> Array:
	var out: Array = [twin.sent.duplicate()]
	for seat in SEATS:
		var dev: Object = twin.hud.get(&"_dev")
		out.append([twin.hud.get_map_full().is_open(seat), twin.hud.get_map_picker().pick_of(seat), twin.hud.get_radial(seat).is_open(),
			twin.hud.get_equipment(seat).is_open(), twin.hud.get_reward(seat).is_open(),
			twin.focus.is_open(seat), twin.hud.get(&"_had_menu")[seat], dev.call(&"is_open", seat), dev.get(&"_alpha")[seat], dev.get(&"_line")[seat]])
	return out


func test_the_seats_poll_matches_its_every_frame_twin() -> void:
	var twins: Array[PollTwin] = [_poll_twin(false), _poll_twin(true)]
	# A press of seat x's action y held from frame z for w frames (a tap: one frame; a hold: more).
	var presses: Array = [
		[0, HudScript.MAP_ACTION, 10, 1], [0, HudScript.MAP_ACTION, 30, 40], [0, HudScript.MAP_ACTION, 90, 1],
		[0, HudScript.MAP_ACTION, 100, 1], [1, HudScript.BUILDER_ACTION, 120, 1], [1, HudScript.BUILDER_ACTION, 150, 1],
		[2, HudScript.INVENTORY_ACTION, 170, 2], [2, &"back", 200, 1], [3, HudScript.PAUSE_ACTION, 220, 1],
		[3, HudScript.PAUSE_ACTION, 250, 1], [3, &"quick_up", 265, 1], [3, HudScript.TAKE_ACTION, 280, 1],
		[1, HudScript.ALTERNATE_ACTION, 290, 1], [1, HudScript.EXTRA_ACTION, 300, 1], [2, HudScript.START_ACTION, 310, 1],
		[3, HudScript.TAKE_ACTION, 330, 1], [0, &"cast_1", 340, 20],
	]
	var first_difference: String = ""
	var requests: Dictionary[String, bool] = {}
	var opened: Dictionary[String, bool] = {}
	var frames: int = 0
	for frame in 640:
		frames += 1
		for twin in twins:
			var dev: Node = twin.hud.get(&"_dev")
			match frame:
				5:
					# Rooms to pick on seat 0's large map.
					twin.bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 3, 5]), PackedVector2Array([Vector2(500, 500), Vector2(100, 500), Vector2(900, 100)]))
				410, 450:
					# The keyboard's developer combo (raw keys, no press counted): held a while and let
					# go (its line eases back), then held until the developer menu opens.
					dev.call(&"_input", _key(KEY_F12, true))
				430, 600:
					dev.call(&"_input", _key(KEY_F12, false))
				60:
					# An item in seat 3's reach (its take asks for it), then the hub's stone lit for its next.
					twin.bus.item_near_changed.emit(3, 42, Vector2(10, 10), {"name": "Wand"})
				180:
					# Seat 1's builder shut by the HUD, not by a press: the seat is quiet meanwhile.
					twin.hud.get_radial(1).close_builder()
				320:
					twin.bus.start_stone_changed.emit(1, 1, true)
			for press: Array in presses:
				if frame == int(press[2]):
					twin.input.send_virtual(int(press[0]), StringName(press[1]), 1.0)
				elif frame == int(press[2]) + int(press[3]):
					twin.input.send_virtual(int(press[0]), StringName(press[1]), 0.0)
			twin.sent.clear()
			twin.hud.poll(DT)
		for sent: Array in twins[0].sent:
			requests[String(sent[-1])] = true
		for seat in SEATS:
			if twins[0].hud.get_map_full().is_open(seat):
				opened["map"] = true
			if twins[0].hud.get_radial(seat).is_open():
				opened["builder"] = true
			if twins[0].hud.get_equipment(seat).is_open():
				opened["select"] = true
			if twins[0].hud.get_map_picker().picking(seat):
				opened["pick"] = true
			if (twins[0].hud.get(&"_dev") as Object).call(&"is_open", seat):
				opened["developer"] = true
		if first_difference == "":
			var a: Array = _poll_state(twins[0])
			var b: Array = _poll_state(twins[1])
			if a != b:
				first_difference = "frame %d: %s, every frame %s" % [frame, a, b]
	check_equal(first_difference, "", "the change-driven poll does what the every-frame one does")
	for named: String in ["map", "pick", "builder", "select", "developer"]:
		check(opened.has(named), "%s opened (opened: %s)" % [named, opened.keys()])
	for named: String in ["quick_use_requested", "item_take_requested", "run_requested"]:
		check(requests.has(named), "%s was sent (sent: %s)" % [named, requests.keys()])
	# Most seat-frames are quiet: each seat presses a few times, then rests.
	check(twins[0].hud.polls_skipped > frames * SEATS / 2 and twins[1].hud.polls_skipped == 0, "quiet seats were skipped (%d of %d), never by the twin" % [twins[0].hud.polls_skipped, frames * SEATS])


static func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	return event


## The developer combo's whole state for seat `seat`.
static func _combo_state(combo: DevComboScript, seat: int) -> Array:
	return [combo.get(&"_pending")[seat], combo.get(&"_spoiled"), combo.get(&"_latched"), combo.get(&"_held")[seat]]


func test_an_idle_developer_combo_changes_nothing_without_a_press() -> void:
	# The poll skips a seat whose combo `is_idle`: whenever it says so, a gate and a hold with no new
	# press must pass nothing on and change nothing. Seeded presses and holds of a pad seat and a
	# keyboard one, free and not, may and not.
	var combo := DevComboScript.new()
	var random := RandomNumberGenerator.new()
	random.seed = 1214
	var idle_seen: int = 0
	for step in 4000:
		var seat: int = random.randi() % 2
		var pad: bool = seat == 0
		var held: int = random.randi() % 4
		var free: bool = random.randi() % 3 != 0
		if random.randi() % 2 == 0 and combo.is_idle(seat, held):
			idle_seen += 1
			var before: Array = _combo_state(combo, seat)
			var out: int = combo.gate(seat, pad, free, 0, held)
			var opened: bool = combo.hold(seat, held & DevComboScript.BOTH == DevComboScript.BOTH, free, DT)
			check_equal(out, 0, "an idle gate passes nothing on (step %d)" % step)
			check(not opened, "an idle hold opens nothing (step %d)" % step)
			check_equal(_combo_state(combo, seat), before, "an idle seat's combo stays as it was (step %d)" % step)
			continue
		var pressed: int = random.randi() % 4 if random.randi() % 2 == 0 else 0
		combo.gate(seat, pad, free, pressed, held)
		combo.hold(seat, held & DevComboScript.BOTH == DevComboScript.BOTH, free, 0.5)
	check(idle_seen > 100, "idle states were met (%d)" % idle_seen)
