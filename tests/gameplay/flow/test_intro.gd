extends "res://tests/support/suite.gd"
## The intro (living staffs H6, docs/milestones/M2-living-staffs.md, "The intro"): Play on a new
## save shows it, and the next Play does not; any joined player's button skips it at once; played
## out it starts the run within LENGTH (under 15 s); one staff is dropped per player, each later
## than the one before and faster each time; the captions run in order. Uses the real autoloads
## with a save of its own; time moves only by Flow.step.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const IntroScript := preload("res://gameplay/flow/intro.gd")
const SAVE_PATH: String = "user://test_intro_save.cfg"
const STEP: float = 0.0625

var flow: FlowScript
var input: Node
var events: EventBus


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	DirAccess.remove_absolute(SAVE_PATH)
	flow.save = SaveFile.new(SAVE_PATH)
	flow.intro_enabled = true
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.intro_enabled = false
	flow.save = null
	for seat in 4:
		input.leave(seat)
	DirAccess.remove_absolute(SAVE_PATH)


## Step Flow until the intro is gone or `seconds` have passed; the seconds it took.
func _run(seconds: float) -> float:
	var spent: float = 0.0
	while flow.intro != null and spent < seconds:
		flow.step(STEP)
		spent += STEP
	return spent


func test_the_first_play_on_a_new_save_shows_the_intro_and_the_next_does_not() -> void:
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	check_equal(flow.state, FlowScript.State.INTRO, "a new save gets the intro")
	check(flow.intro != null and flow.intro.is_inside_tree(), "the intro is on show")
	var spent: float = _run(20.0)
	check(spent <= IntroScript.LENGTH + STEP and spent < 15.0, "it ends within its time (%.2f s)" % spent)
	check_equal(flow.state, FlowScript.State.RUNNING, "then the run starts")
	check(flow.get_wizard(0) != null, "with the player's staff in it")
	check(flow.world_parent.get_node_or_null(FlowScript.INTRO_NAME) == null, "and the intro is gone")
	flow.stop_run()
	events.play_requested.emit(0)
	check_equal(flow.state, FlowScript.State.RUNNING, "the next Play starts the run at once")
	# The flag is on disk: a new session on the same save skips it too.
	check(SaveFile.new(SAVE_PATH).has_flag(FlowScript.INTRO_SEEN), "the save remembers it")


## Save slots (the owner's request of 2026-12-04): the intro plays on a slot just made (New game), not
## on a used slot that has seen it, and not with no slot chosen (a joiner).
func test_the_intro_plays_on_a_new_slot_only() -> void:
	var slots: SaveSlots = SaveSlots.new("user://test_intro_slot_")
	var kept: SaveSlots = flow.slots
	flow.slots = slots
	slots.create(0)
	events.save_slot_chosen.emit(0)
	check(flow.save != null and flow.save.path == slots.path_of(0), "Flow plays on the chosen slot's save")
	check(flow.wants_intro(), "a new slot gets the intro")
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	_run(20.0)
	check(slots.open(0).has_flag(FlowScript.INTRO_SEEN), "the slot remembers it")
	flow.stop_run()
	slots.create(1)
	events.save_slot_chosen.emit(0)
	check(not flow.wants_intro(), "the used slot: no intro")
	events.save_slot_chosen.emit(1)
	check(flow.wants_intro(), "another new slot: the intro again")
	events.save_slot_chosen.emit(SaveSlots.NONE)
	check(flow.save == null and not flow.wants_intro(), "no slot: no intro")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	flow.slots = kept


func test_any_players_button_skips_it_at_once() -> void:
	input.add_virtual_device(2)
	for action: StringName in [&"accept", &"staff_3"]:
		DirAccess.remove_absolute(SAVE_PATH)
		flow.save = SaveFile.new(SAVE_PATH)
		flow.stop_run()
		root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
		events.play_requested.emit(0)
		check(flow.intro != null, "the intro shows")
		flow.step(STEP)
		check(flow.intro != null, "nobody pressed anything yet")
		input.send_virtual(2, action, 1.0)
		flow.step(STEP)
		input.send_virtual(2, action, 0.0)
		check(flow.intro == null, "player 3's %s skips it on the next step" % action)
		check_equal(flow.state, FlowScript.State.RUNNING, "and the run starts for everyone")
		check(flow.save.has_flag(FlowScript.INTRO_SEEN), "a skipped intro counts as seen")


func test_one_staff_drops_per_player_faster_each_time() -> void:
	for seat in [1, 2, 3]:
		input.add_virtual_device(seat)
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	var shown: IntroScript = flow.intro
	check(shown != null, "the intro shows")
	if shown == null:
		return
	check_equal(shown.drops(), 4, "one staff per player")
	var gap: float = INF
	for i in range(1, 4):
		var this_gap: float = shown.drop_time(i) - shown.drop_time(i - 1)
		check(this_gap > 0.0 and this_gap < gap, "drop %d comes sooner after the last than the one before" % i)
		gap = this_gap
		check(shown.hit_time(i) > shown.drop_time(i), "staff %d lands after it is dropped" % i)
	check(shown.hit_time(3) + 5.4 < IntroScript.LENGTH, "the last one lands with time for the closing lines")
	check_equal(shown.caption_at(shown.drop_time(3) + 0.1), "\"Oops. Oops. Oops. Oops.\"", "an oops for each drop")


## Every staff leaves the hand over the hole and falls inside the shaft's walls, for 1-4 players.
func test_every_staff_drops_down_the_hole_and_falls_inside_the_shaft() -> void:
	for count in range(1, 5):
		var seats: Array[int] = []
		for seat in count:
			seats.append(seat)
		var shown := IntroScript.new()
		own(shown)
		shown.setup(seats, null)
		var inside: bool = true
		var seen_in_shaft: PackedInt32Array = PackedInt32Array()
		seen_in_shaft.resize(count)
		while not shown.is_done():
			shown.step(STEP)
			for i in count:
				var at: Vector2 = shown.staff_position(i)
				var falling: bool = shown.time >= shown.drop_time(i) and shown.time < shown.hit_time(i)
				if falling and at.y > IntroScript.SHAFT_TOP - 4.0 and at.y < IntroScript.SHAFT_END:
					seen_in_shaft[i] += 1
					if at.x <= IntroScript.SHAFT_LEFT or at.x >= IntroScript.SHAFT_RIGHT:
						inside = false
						check(false, "%d players: staff %d at %s is outside the shaft" % [count, i, at])
						break
			if not inside:
				break
		for i in count:
			check(seen_in_shaft[i] > 0, "%d players: staff %d falls down the shaft" % [count, i])


func test_the_captions_run_in_order() -> void:
	var shown := IntroScript.new()
	own(shown)
	shown.setup([0] as Array[int], null)
	var seen: PackedStringArray = PackedStringArray()
	var at: float = 0.0
	while at < IntroScript.LENGTH:
		var line: String = shown.caption_at(at)
		if line != "" and (seen.is_empty() or seen[seen.size() - 1] != line):
			seen.append(line)
		at += STEP
	var wanted: PackedStringArray = ["New staff day.", "\"Oops.\"", "\"Oh well.\"", "THUD.", "An accident. The wizard even said oops.", "Home is at the top."]
	var from: int = 0
	for line in wanted:
		var found: int = seen.find(line, from)
		check(found >= 0, "\"%s\" comes, in order (saw %s)" % [line, seen])
		from = maxi(found, from)


func test_it_stays_off_when_disabled() -> void:
	flow.intro_enabled = false
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	check_equal(flow.state, FlowScript.State.RUNNING, "with the intro off, Play starts the run")


## A run that is recorded or played back never shows the intro (online lobby L2): the intro
## takes the machine's own time, and a recording must start the same on the machine that made it
## and on every one that plays it (an online host's among them).
func test_a_run_recorded_or_played_back_shows_no_intro_on_a_new_save() -> void:
	var frames: Node = root.get_node("Frames")
	var replay: Replay = frames.call(&"record", &"hub_requested", 0) as Replay
	check_equal([flow.state, flow.intro == null], [FlowScript.State.RUNNING, true], "recorded: the hub starts at once, with no intro")
	flow.stop_run()
	frames.call(&"stop_recording")
	check(not flow.save.has_flag(FlowScript.INTRO_SEEN), "which it has not seen")
	check(bool(frames.call(&"play", replay)), "the replay plays")
	check_equal([flow.state, flow.intro == null], [FlowScript.State.RUNNING, true], "the hub starts at once, with no intro")
	check_equal(flow.mode, FlowScript.MODE_HUB, "in the hub")
	frames.call(&"stop_playing")


## The last shot is the hub's dark (hub awakening HA8): the dark falls down the view in whole bands,
## in at least three stages, and covers it all from DARK_START + DARK_SECONDS to the end; the
## staffs' eyes are lifted over it, glancing at the Runekeeper first, and its slits and rune show.
func test_it_ends_in_the_dark_with_only_the_eyes_and_the_rune() -> void:
	var shown := IntroScript.new()
	own(shown)
	shown.setup([0, 1, 2, 3] as Array[int], null)
	check_equal(shown.dark_rows_at(IntroScript.DARK_START - STEP), 0.0, "lit before the dark starts")
	check_equal(shown.caption_at(IntroScript.DARK_START - STEP), "Merge spells and climb back up.", "the closing lines are said in the light")
	var stages: Dictionary = {}
	var last: float = 0.0
	var at: float = IntroScript.DARK_START
	while at <= IntroScript.LENGTH:
		var rows: float = shown.dark_rows_at(at)
		check(rows >= last, "the dark only grows (%.2f s)" % at)
		check_equal(fmod(rows, IntroScript.DARK_BAND), 0.0, "by whole bands (%.2f s)" % at)
		stages[rows] = true
		last = rows
		at += 1.0 / 60.0
	check(stages.size() - 2 >= 3, "it falls in at least three stages between lit and dark (%d)" % (stages.size() - 2))
	check_equal(shown.dark_rows_at(IntroScript.DARK_START + IntroScript.DARK_SECONDS), IntroScript.VIEW_H, "all dark once it has fallen")
	check(IntroScript.LENGTH - (IntroScript.DARK_START + IntroScript.DARK_SECONDS) >= 1.0, "held dark a second before the hub")
	var glanced: bool = false
	while not shown.is_done():
		shown.step(STEP)
		if not glanced and shown.time >= IntroScript.DARK_START + 0.25:
			glanced = true
			check(shown._eyes[3].frame_coords.x == 3, "the eyes glance left, at the Runekeeper, as the dark falls")
	check(glanced, "the glance was looked at")
	check(shown.is_dark(), "its last frame is dark")
	for i in 4:
		check_equal(shown._eyes[i].z_index, IntroScript.OVER_DARK_Z, "staff %d's eyes are over the dark" % i)
		check(shown._eyes[i].visible, "and shown")
	check(shown._veil.z_index < IntroScript.OVER_DARK_Z, "the veil is under them")
	check(shown._keeper.visible, "the Runekeeper sleeps on the landing")


## The Runekeeper's look in the dark is the hub's own (gameplay/feel/hub_dark.gd), so the cut to the
## hub's dark changes nothing in it, and its rune is where its sleeping look's light is.
func test_the_runekeeper_in_the_dark_is_the_hubs() -> void:
	var dark: GDScript = load("res://gameplay/feel/hub_dark.gd") as GDScript
	var theirs: Dictionary = dark.get_script_constant_map()
	check_equal(IntroScript.KEEPER_EYES, theirs["GUIDE_EYES"], "the slits")
	check_equal(IntroScript.KEEPER_EYE_COLOUR, theirs["GUIDE_EYE_COLOUR"], "their colour")
	for name: String in ["EYE_OPEN", "ART_PIXEL", "RUNE_STEPS", "RUNE_STEP", "RUNE_SECONDS", "RUNE_GLOW", "RUNE_CORE"]:
		check_equal((IntroScript as GDScript).get_script_constant_map()[name], theirs[name], name)
	var keeper: PropBase = load("res://content/props/runekeeper/runekeeper.tres") as PropBase
	var light: Vector2 = Vector2.INF
	for look: PropStateLook in keeper.looks:
		if look != null and look.state_id == &"smoulder":
			light = look.light_at
			check_equal(look.layers[0].frames, IntroScript.KEEPER_FRAMES, "its sleeping frames")
			check_equal(look.layers[0].fps, IntroScript.KEEPER_FPS, "at its speed")
			check_equal(look.layers[0].offset, Vector2.ZERO, "drawn from its feet")
	check_equal(IntroScript.KEEPER_RUNE, light, "the rune at its sleeping look's light")
	var texture: Texture2D = IntroScript.KEEPER_ASLEEP
	check_equal(ArtDetail.size_of(texture) / Vector2(float(IntroScript.KEEPER_FRAMES), 1.0), IntroScript.KEEPER_FRAME, "its frame's size")


## Every caption is a line players read, held to the story validator's rule (docs/STORY.md), to its
## end in the dark (hub awakening HA8).
func test_every_caption_passes_the_story_validator() -> void:
	var shown := IntroScript.new()
	own(shown)
	shown.setup([0, 1, 2, 3] as Array[int], null)
	var seen: Dictionary = {}
	var at: float = 0.0
	while at <= IntroScript.LENGTH:
		var line: String = shown.caption_at(at)
		if line != "" and not seen.has(line):
			seen[line] = true
			for problem: Dictionary in StoryValidator.check_line("gameplay/flow/intro.gd", "caption", line, StoryValidator.MAX_SPEECH_CHARS):
				check(false, StoryValidator.format(problem))
		at += STEP
	check(seen.has("Merge spells and climb back up."), "the last line is read")


## The wizard comes in from out of the picture, holds each staff in his fist until it drops, and his hand is open as it falls.
func test_the_wizard_holds_each_staff_and_lets_go() -> void:
	var shown := IntroScript.new()
	own(shown)
	shown.setup([0, 1, 2, 3] as Array[int], null)
	check(shown._wizard.position.x + 44.0 <= 0.0, "he is not in the picture at the start")
	for staff: Sprite2D in shown._staffs:
		check(shown._fingers.get_index() > staff.get_index(), "his fingers lie over what he holds")
	for i in 4:
		while shown.time < shown.drop_time(i) - STEP:
			shown.step(STEP)
		check(shown._staffs[i].visible, "staff %d is in his hand" % i)
		check(shown.staff_position(i).x > IntroScript.SHAFT_LEFT, "over the hole")
		check(_fingers_over(shown, shown.staff_position(i)), "his fist round it")
		check_equal(shown._wizard.frame, IntroScript.Pose.WHISTLE, "whistling")
		var hand: Vector2 = shown.staff_position(i)
		shown.step(STEP * 2.0)
		check_equal(shown._wizard.frame, IntroScript.Pose.LET_GO, "his hand opens")
		check(not _fingers_over(shown, hand), "and no fist is left")
		if i < 3:
			check(not shown._staffs[i + 1].visible, "the next is not there before he has taken it")
	check(shown._camera > 0.0, "the camera is on its way down")


## The whole time he is in the picture he is drawn: the camera leaves him, he never goes at once.
func test_the_camera_leaves_the_wizard() -> void:
	for count in range(1, 5):
		var shown := IntroScript.new()
		own(shown)
		var seats: Array[int] = []
		seats.assign(range(count))
		shown.setup(seats, null)
		var left_at: float = -1.0
		while shown.time < IntroScript.HIT_TIME:
			shown.step(STEP)
			check(shown._wizard.visible, "he stays where he is")
			if left_at < 0.0 and shown._camera > IntroScript.GROUND + 3.0:
				left_at = shown.time
			elif left_at >= 0.0 and shown._camera <= IntroScript.GROUND + 3.0:
				check(false, "%d players: he comes into the picture again" % count)
				return
		check(left_at > 0.0 and left_at < 5.2, "%d players: he is out of it soon after the drop" % count)


## Whether his fingers' picture covers the world point `at`.
func _fingers_over(shown: IntroScript, at: Vector2) -> bool:
	var picture: Image = shown._fingers.texture.get_image()
	var wide: int = picture.get_width() / shown._fingers.hframes
	var pixel := Vector2i((at - shown._fingers.position) * 2.0) + Vector2i(shown._fingers.frame * wide, 0)
	return picture.get_pixelv(pixel).a > 0.5
