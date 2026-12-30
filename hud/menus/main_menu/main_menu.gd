extends Control
## The main menu: the name, the tagline, the buttons and the build version, at the left of a picture
## that fills the window (`picture/menu_backdrop.gd`; README.md in this folder).
## Play first opens the save picker (`hud/menus/save_picker/`, save slots, the owner's request of
## 2026-12-04): a slot chosen there (it sends `save_slot_chosen`) opens the start screen (`hud/menus/party/`,
## every time: the owner, 2026-12-30), where the players join; at its start the menu only sends the intent
## event `hub_requested`; the flow area hears it and takes everyone to the hub, where more may join
## and start a run from the teleporter stone (docs/milestones/online-lobby.md, L1). The picker's
## Back brings the menu's buttons again. Between that start and `hub_requested` the picture's staffs fall
## down the hole and it goes dark (`_backdrop.drop`); any press hurries it, and with no living picture
## (headless, or still loading) nothing is waited for. The menu never calls flow and never changes the scene
## itself. Play has the focus in every build, so one press opens the picker.
## **A slot with a run in it** (run saves RS6, docs/milestones/run-saves.md): the start screen has its
## wizards to pick, and its start goes on with that run, without the hub (`run_checkpoint_chosen`, then
## `run_continue_requested`); its Back opens the picker again. A run this build cannot go on with goes to the hub.
## Host by code opens the same picker (the host plays on its own save); Join picks none: it sends
## `save_slot_chosen(SaveSlots.NONE)`, so a joiner plays in the host's game on no save of its own.
## **Unlocked save** (below Play; docs/milestones/meta-progression.md, answers 29 and 30: in every
## build): the same picker, whose chosen slot gets a fully unlocked save (`SaveSlots.create_unlocked`
## with the registry; a used slot is asked about first), and then the game starts on it as Play's
## does. It is an ordinary save: nothing else here differs.
## Below them, "Fullscreen: Off" (or On) asks `Display` (core) to fill the screen: on the web a
## click or key press is what lets the browser do it (owner, 2026-10-27). F11 or Alt+Enter do the
## same anywhere.
## **Host and Join** (netcode spike S4, docs/milestones/netcode-spike.md; in every build): two
## players on two machines play together by swapping one code each way, by copy and
## paste. The menu knows no network: it sends what its player asked (`online_host_requested`,
## `online_join_requested` with the host's code, `online_answer_requested` with the code that came
## back, `online_leave_requested`) and shows what `online_changed` says: this machine's code with a
## Copy button, a box for the other player's code, and a line of plain words. A pasted code is
## only passed on, as it is; net/ checks it.
## **Pasting** (the Paste button, or the paste keys in the box) is the menu's own: it replaces
## what the box holds with the clipboard's text, so a second paste never adds to the first. In a
## browser the clipboard reaches the game a moment after it is asked for (the engine's web build
## hands over what it held before, and the browser may first ask the player to allow it), so there
## the box is filled when the text has arrived: it is asked for at once and read again
## PASTE_CHECKS times, PASTE_WAIT apart.
## **The pad** (the owner, 2026-12-16: "easier to navigate using a controller"): the focus is Godot's, moved by
## the one menu stepper every menu has (`MenuPad`, hud/menus/pad_menu/, since no seat has joined here for
## `UIFocus`): the stick, the d-pad and the arrow keys, a held push repeating, a fresh push wrapping round
## past the last button and a held repeat stopping at the end. Host and Join are one row (left and right);
## B in the online box is Cancel; Join focuses Paste first (Connect once a code is filled), so the d-pad
## never moves a caret; a row of prompts along the bottom shows the glyphs of the pad in use.
## **Licences** (small, over the version at the right): the page of every licence the game is made with
## (`hud/menus/licences/`), made the first time it is asked for, in the place of the menu's lines.
## **Sounds** (sound plan AU8; `hud/widgets/ui_sounds.gd`): a button pressed is `ui_choose` (Cancel
## `ui_back`), sent as `ui_sound_requested`; the focus moving makes no sound (owner, 2026-11-19), and
## no seat has joined here for a pad to rumble.

const EventsScript := preload("res://core/events/events.gd")
const OnlineWords := preload("res://hud/widgets/online_words.gd")
const OnlineLineScript := preload("res://hud/widgets/online_line.gd")
const PickerScript := preload("res://hud/menus/save_picker/save_picker.gd")
const PartyScript := preload("res://hud/menus/party/party_screen.gd")
const SavedRunsScript := preload("res://hud/panels/saved_runs.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const PadScript := preload("res://hud/menus/pad_menu/menu_pad.gd")
const LicencesScript := preload("res://hud/menus/licences/licences_page.gd")
const BackdropScript := preload("res://hud/menus/main_menu/picture/menu_backdrop.gd")

## Layout pixels from the left edge to the menu's lines and prompts (the picker's too), and from the top
## of what a 16:9 window shows to the name.
const LEFT: float = PickerScript.LEFT
const TOP: float = 10.0
## Kept free under the lines, for the row of prompts.
const PROMPT_ROOM: float = 26.0
## Seconds after `hub_requested` until the menu's lines are there again, should no hub have come.
const LINES_BACK_AFTER: float = 1.0
## The "Flashes" setting's name in the settings file (the pause menu's, hud/menus/pause/).
const FLASH_SETTING: StringName = &"screen_flash"

## What a slot chosen in the save picker goes on to: Play's hub, or Host's code.
const PICK_PLAY: StringName = &"play"
const PLAY_TITLE: String = "Choose a save"
const PICK_HOST: StringName = &"host"
const PICK_UNLOCKED: StringName = &"unlocked"

## The player index sent with the online requests: the menu is used by P1 (the mouse
## and keyboard, or the gamepad that joined first).
const MENU_PLAYER: int = 0

## The user argument (`-- --four-bot`) that starts the 4-bot test, and its script.
const FOUR_BOT_ARGUMENT: String = "--four-bot"
const FOUR_BOT_RUNNER: String = "res://tests/smoke/four_bot_runner.gd"
const FOUR_BOT_NODE: String = "FourBotRunner"
## The user arguments that start the stress run and the projectile timings (tests/benchmark/),
## with the scripts and node names of their runners. Same rules as the 4-bot test.
const STRESS_ARGUMENT: String = "--stress"
const STRESS_RUNNER: String = "res://bench/stress_runner.gd"
const STRESS_NODE: String = "StressRunner"
const TIMING_ARGUMENT: String = "--projectile-timing"
const TIMING_RUNNER: String = "res://tests/benchmark/projectile_timing_runner.gd"
const TIMING_NODE: String = "ProjectileTimingRunner"
## The hub storm (`--storm`, tests/benchmark/hub_storm_runner.gd): in the Web Test export it
## is the storm on a real GPU in a browser (the owner's harness, tests/benchmark/README.md).
const STORM_ARGUMENT: String = "--storm"
const STORM_RUNNER: String = "res://tests/benchmark/hub_storm_runner.gd"
const STORM_NODE: String = "HubStormRunner"
## The camera spike's split screen (`--split-views`, tests/benchmark/split_views_runner.gd; connected
## biomes CB1): the stress fight in 0 to 4 Voronoi views; in the Web Test export, the web's numbers.
const SPLIT_VIEWS_ARGUMENT: String = "--split-views"
const SPLIT_VIEWS_RUNNER: String = "res://tests/benchmark/split_views_runner.gd"
const SPLIT_VIEWS_NODE: String = "SplitViewsRunner"
## The replay hashes (`--replay-hashes`, tests/platforms/replay_hashes_runner.gd): the same recorded
## runs on Linux, Windows and the web, every tick's state hash printed (online-ready N2b).
const REPLAY_HASHES_ARGUMENT: String = "--replay-hashes"
const REPLAY_HASHES_RUNNER: String = "res://tests/platforms/replay_hashes_runner.gd"
const REPLAY_HASHES_NODE: String = "ReplayHashesRunner"

## Two game processes linked through Host and Join (`--online`, tests/net/online_runner.gd; netcode
## spike S4).
const ONLINE_ARGUMENT: String = "--online"
const ONLINE_RUNNER: String = "res://tests/net/online_runner.gd"
const ONLINE_NODE: String = "OnlineRunner"

## The benchmark of the shipped builds (`--benchmark`, bench/benchmark.gd; D1, 2026-11-22): the
## play frames' scenarios on the fixed clock, then a results screen and `user://benchmark.txt`. It is
## in every build (bench/ is exported), so the owner can measure on their own PC.
const BENCHMARK_ARGUMENT: String = "--benchmark"
const BENCHMARK_RUNNER: String = "res://bench/benchmark.gd"
const BENCHMARK_NODE: String = "Benchmark"
## How evenly the picture moves (`--pacing`, bench/frame_pacing_runner.gd; the owner, 2026-12-14, on
## frame pacing): the hub and a run's room on the real clock, a wizard walking, `BENCH: pacing` lines;
## in every build (bench/ is exported), so the web's is measured in a browser (tools/web_profile.py).
const PACING_ARGUMENT: String = "--pacing"
const PACING_RUNNER: String = "res://bench/frame_pacing_runner.gd"
const PACING_NODE: String = "FramePacing"
## A walk through the world as new rooms come in (`--walk-frames`, tests/benchmark/walk_frames_runner.gd):
## every frame timed, the slow ones named with what ran in them; in the test exports only.
const WALK_FRAMES_ARGUMENT: String = "--walk-frames"
const WALK_FRAMES_RUNNER: String = "res://tests/benchmark/walk_frames_runner.gd"
const WALK_FRAMES_NODE: String = "WalkFrames"
## The frames after each load, as the runner `tests/benchmark/load_frames_runner.gd` times them (`--load-frames`; the owner,
## 2026-12-14: "the game lags after the loading screen"): in the test exports only.
const LOAD_FRAMES_ARGUMENT: String = "--load-frames"
const LOAD_FRAMES_RUNNER: String = "res://tests/benchmark/load_frames_runner.gd"
const LOAD_FRAMES_NODE: String = "LoadFrames"
## Whether `--benchmark` has started its run in this process: its results screen brings this menu
## back, which must not start it again (the other runners quit the game at their end).
static var _benchmark_argument_used: bool = false

## The most characters of a pasted code passed on (the box's limit; net/ has its own).
const CODE_MAX_CHARS: int = 16384
## In a browser: how often the clipboard is read again after a paste, and the seconds between.
const PASTE_CHECKS: int = 4
const PASTE_WAIT: float = 0.3
## What the online box says in each phase of `online_changed`, as the host and as the joining
## player (a phase's reason, when it has one, is worded before it: `online_words.gd`).
const ONLINE_TEXT: Dictionary[StringName, Array] = {
	EventsScript.ONLINE_OFF: ["", "Type the room code below, or paste the host's code, then press Connect. The host gets a room code at the altar in their hub."],
	EventsScript.ONLINE_MAKING: ["Making your code...", "Connecting..."],
	EventsScript.ONLINE_CODE: [
		"Copy your code and send it to the other player. Paste the code they send back, then press Connect.",
		"Copy your code and send it back to the host. The game starts when the host has pasted it.",
	],
	EventsScript.ONLINE_LINKING: ["Looking for the other player...", "Looking for the other player..."],
	EventsScript.ONLINE_LINKED: ["Found each other. Starting...", "Found each other. Joining the host..."],
	EventsScript.ONLINE_PLAYING: ["", ""],
	EventsScript.ONLINE_ENDED: ["", ""],
	EventsScript.ONLINE_FAILED: ["Cancel, then press Host to try again.", "Type the room code or paste the host's code and press Connect to try again."],
}

## The event bus. Only tests set this, before adding the node; otherwise the
## "Events" autoload is used.
var events: EventsScript = null

## The save slots' catalogue the picker reads (core/save); only tests set their own.
var slots: SaveSlots = null
## The content a fully unlocked save is made from (the `Registry` autoload; tests may set their own).
var registry: Object = null
## The save picker, made in `_ready`, and what a slot chosen in it goes on to (PICK_PLAY, PICK_HOST).
var picker: PickerScript = null
## The licences page (null until first asked for).
var licences: LicencesScript = null
## The pad's stepping and prompts for the menu's own buttons (the picker has its own).
var _pad: PadScript = PadScript.new()
var _picking_for: StringName = &""
## The party screen (`_make_picker`), the device layer it seats players by (tests give their own), and the device
## pressed last: who chooses the save has joined already.
var party: PartyScript = null
var input: InputManagerScript = null
var _device: int = InputManagerScript.KEYBOARD
## The saved run that goes on once the picture is dark (null: the hub), and the seat that started it.
var _continuing: RunCheckpoint = null
var _starter: int = MENU_PLAYER

## Only tests set this: makes the node to add instead of loading the runner script.
var runner_factory: Callable = Callable()
## The window service (`core/display`, the `Display` autoload); tests may set their own first.
var display: Node = null

@onready var _backdrop: BackdropScript = %Backdrop
@onready var _lines: Control = %Lines
@onready var _version: Label = %Version
@onready var _licences: Button = %Licences
@onready var _play: Button = %Play
@onready var _unlocked: Button = %Unlocked
@onready var _fullscreen: Button = %Fullscreen
@onready var _benchmark: Button = %Benchmark
@onready var _hint: Label = %Hint
@onready var _host: Button = %Host
@onready var _join: Button = %Join
@onready var _online: Control = %Online
@onready var _online_status: Label = %OnlineStatus
@onready var _mine_row: Control = %MineRow
@onready var _mine: LineEdit = %Mine
@onready var _copy: Button = %Copy
@onready var _theirs_row: Control = %TheirsRow
@onready var _theirs: LineEdit = %Theirs
@onready var _paste: Button = %Paste
@onready var _connect: Button = %Connect
@onready var _cancel: Button = %Cancel

## Whether this menu's player asked to host (else to join), while the online box is open.
var _hosting: bool = false
## Reads the clipboard's text (the window service's; tests give their own).
var clipboard_reader: Callable = DisplayServer.clipboard_get
## Whether the clipboard arrives a moment after it is asked for (a browser; tests may set it).
var clipboard_is_late: bool = OS.has_feature("web")
## Clipboard reads still to make after a paste, and the seconds to the next.
var _paste_checks: int = 0
var _paste_wait: float = 0.0


func _ready() -> void:
	if input == null:
		input = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	# Over the world's layer, whatever draws there (a run left for the menu: its last motes fading,
	# the spell light's multiply at its z), as a screen that covers it should be.
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_place()
	get_viewport().size_changed.connect(_place)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_backdrop.dropped.connect(_ask_for_hub)
	_online.minimum_size_changed.connect(_make_room_online)
	_online.visibility_changed.connect(_make_room_online)
	_version.text = BuildInfo.describe()
	if events == null:
		events = EventBus.of(self)
	# The sounds first, so a press is marked before its handler moves the focus.
	for chosen: Button in [_play, _unlocked, _fullscreen, _benchmark, _host, _join, _licences, _copy, _paste, _connect]:
		chosen.pressed.connect(_chose.bind(UiSounds.CHOOSE))
	_cancel.pressed.connect(_chose.bind(UiSounds.BACK))
	_play.pressed.connect(_on_play_pressed)
	_unlocked.pressed.connect(_on_unlocked_pressed)
	if registry == null:
		registry = get_node_or_null(^"/root/Registry")
	_benchmark.pressed.connect(_on_benchmark_pressed)
	_fullscreen.pressed.connect(_on_fullscreen_pressed)
	_fullscreen.visible = display != null
	if display != null:
		display.connect(&"fullscreen_changed", func(_on: bool) -> void: _show_fullscreen())
		_show_fullscreen()
	_licences.pressed.connect(_on_licences_pressed)
	_host.pressed.connect(_on_host_pressed)
	_join.pressed.connect(_on_join_pressed)
	_copy.pressed.connect(_on_copy_pressed)
	_paste.pressed.connect(_on_paste_pressed)
	_connect.pressed.connect(_on_connect_pressed)
	_theirs.text_submitted.connect(func(_text: String) -> void: _on_connect_pressed())
	_cancel.pressed.connect(_on_cancel_pressed)
	_theirs.max_length = CODE_MAX_CHARS
	_theirs.gui_input.connect(_on_box_input)
	set_process(false)
	_make_picker()
	_pad.name = "Pad"
	_pad.row_left = LEFT
	_pad.kind_changed.connect(_show_prompts)
	add_child(_pad)
	_pad.open(_menu_rows())
	_show_prompts()
	if events != null:
		ViewLater.hear(events.online_changed, _on_online_changed)
	_play.grab_focus()
	print("Spellmerge %s: main menu ready" % BuildInfo.describe())
	var args: PackedStringArray = _cmdline_arguments()
	_start_four_bot_test(args)
	_start_stress_test(args)
	_start_timing_test(args)
	_start_storm(args)
	_start_runner(args, SPLIT_VIEWS_ARGUMENT, SPLIT_VIEWS_NODE)
	_start_replay_hashes(args)
	_start_runner(args, ONLINE_ARGUMENT, ONLINE_NODE)
	_start_runner(args, PACING_ARGUMENT, PACING_NODE)
	_start_runner(args, WALK_FRAMES_ARGUMENT, WALK_FRAMES_NODE)
	_start_runner(args, LOAD_FRAMES_ARGUMENT, LOAD_FRAMES_NODE)
	_start_benchmark(args)


func _enter_tree() -> void:
	# The backdrop reads these as it enters the tree, after this.
	if display == null:
		display = get_node_or_null(^"/root/Display")
	var backdrop: BackdropScript = get_node(^"%Backdrop") as BackdropScript
	backdrop.display = display
	backdrop.flashes = bool(SettingsFile.new().get_setting(FLASH_SETTING, true))


## Laid out in layout pixels (640 x 360 and more, by the window's shape) and drawn at the picture's scale
## (core/display/picture_grid.gd): the lines at the window's left edge, as high as the picture's middle.
func _place() -> void:
	PictureGrid.fit_control(self)
	_backdrop.fit()
	_lines.position = Vector2(LEFT, TOP + floorf((size.y - PictureGrid.SIZE.y) * 0.5))


## The picture's eyes follow the focus, in the picker too.
func _on_focus_changed(control: Control) -> void:
	_backdrop.look_at_control(control)


## The menu's buttons as the pad steps them: a row each, Host and Join side by side, Licences last.
func _menu_rows() -> Array[Array]:
	return [[_play], [_unlocked], [_fullscreen], [_benchmark], [_host, _join], [_licences]]


## The online box's buttons: its code's Copy, the other's Paste and Connect, and Cancel.
func _online_rows() -> Array[Array]:
	return [[_copy], [_paste, _connect], [_cancel]]


## The prompts for what shows: Choose, and in the online box Cancel as B.
func _show_prompts() -> void:
	var pairs: Array[Array] = [[&"accept", "Choose", "Enter: Choose"]]
	if _online.visible:
		pairs.append([&"back", "Cancel", "Esc: Cancel"])
	_pad.show_prompts(_pad.prompts_for(pairs))


## The prompts shown now (tests read them).
func prompts() -> Array[Dictionary]:
	return _pad.prompts()


## The pad (tests step it).
func pad() -> PadScript:
	return _pad


## A press while the picture falls hurries it.
func _input(event: InputEvent) -> void:
	if event.is_pressed() and input != null:
		var device: int = input.device_of_event(event)
		_device = device if device != InputManagerScript.NO_DEVICE else _device
	if _backdrop.is_falling() and event.is_pressed() and not event.is_echo() and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		_backdrop.hurry()


## B (Esc) in the online box is Cancel.
func _unhandled_input(event: InputEvent) -> void:
	if _online.visible and not picker.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel.pressed.emit()


## Every command line argument, with or without a "--" before it. The web page
## config (`args`) may pass `--four-bot` without one, so look in both lists.
func _cmdline_arguments() -> PackedStringArray:
	return OS.get_cmdline_user_args() + OS.get_cmdline_args()


## Starts the 4-bot test when `args` has the 4-bot argument. Only the `Linux Test`
## export keeps tests/, so the runner is added only where its script exists; in
## every other build the argument logs a warning and does nothing. Returns true if
## a runner was queued. Only one is ever added, even if the menu is entered again.
func _start_four_bot_test(args: PackedStringArray) -> bool:
	return _start_runner(args, FOUR_BOT_ARGUMENT, FOUR_BOT_NODE)


## The same for the stress run (`--stress`, bench/stress_runner.gd).
func _start_stress_test(args: PackedStringArray) -> bool:
	return _start_runner(args, STRESS_ARGUMENT, STRESS_NODE)


## The same for the projectile timings (`--projectile-timing`).
func _start_timing_test(args: PackedStringArray) -> bool:
	return _start_runner(args, TIMING_ARGUMENT, TIMING_NODE)


## The same for the hub storm (`--storm`).
func _start_storm(args: PackedStringArray) -> bool:
	return _start_runner(args, STORM_ARGUMENT, STORM_NODE)


## The same for the benchmark (`--benchmark`), but once a process: its results screen brings this
## menu back, which must not start it again.
func _start_benchmark(args: PackedStringArray) -> bool:
	if _benchmark_argument_used or not _start_runner(args, BENCHMARK_ARGUMENT, BENCHMARK_NODE):
		return false
	_benchmark_argument_used = true
	return true


## Only tests call this: `--benchmark` may start its run again.
static func forget_benchmark_argument() -> void:
	_benchmark_argument_used = false


## The same for the replay hashes (`--replay-hashes`).
func _start_replay_hashes(args: PackedStringArray) -> bool:
	return _start_runner(args, REPLAY_HASHES_ARGUMENT, REPLAY_HASHES_NODE)


func _start_runner(args: PackedStringArray, argument: String, node_name: String) -> bool:
	if not argument in args:
		return false
	return _launch(node_name)


## Adds the runner of `node_name` to the root (the stub `runner_factory` makes, in a test). Returns
## true if one was queued.
func _launch(node_name: String) -> bool:
	var runner: Node = null
	if runner_factory.is_valid():
		runner = runner_factory.call() as Node
	else:
		runner = _make_runner(node_name)
	if runner == null:
		push_warning("Main menu: %s needs a build that includes its runner; ignored." % node_name)
		return false
	runner.name = node_name
	# It measures the game's own picture, not this menu's window-wide one.
	_backdrop.fill_window(false)
	# On the root, so the node outlives this menu when the flow swaps the scene.
	_add_runner.call_deferred(runner)
	return true


## The runner of a node name, or null when its script is not in the build.
func _make_runner(node_name: String) -> Node:
	var script: GDScript = _runner_script(node_name)
	return script.new() as Node if script != null else null


## The script of a runner, or null. Literal paths only (computed ones are not allowed
## here): the main menu test checks each equals its *_RUNNER constant.
func _runner_script(node_name: String) -> GDScript:
	match node_name:
		FOUR_BOT_NODE:
			if ResourceLoader.exists(FOUR_BOT_RUNNER):
				return load("res://tests/smoke/four_bot_runner.gd") as GDScript
		STRESS_NODE:
			if ResourceLoader.exists(STRESS_RUNNER):
				return load("res://bench/stress_runner.gd") as GDScript
		TIMING_NODE:
			if ResourceLoader.exists(TIMING_RUNNER):
				return load("res://tests/benchmark/projectile_timing_runner.gd") as GDScript
		STORM_NODE:
			if ResourceLoader.exists(STORM_RUNNER):
				return load("res://tests/benchmark/hub_storm_runner.gd") as GDScript
		SPLIT_VIEWS_NODE:
			if ResourceLoader.exists(SPLIT_VIEWS_RUNNER):
				return load("res://tests/benchmark/split_views_runner.gd") as GDScript
		REPLAY_HASHES_NODE:
			if ResourceLoader.exists(REPLAY_HASHES_RUNNER):
				return load("res://tests/platforms/replay_hashes_runner.gd") as GDScript
		ONLINE_NODE:
			if ResourceLoader.exists(ONLINE_RUNNER):
				return load("res://tests/net/online_runner.gd") as GDScript
		BENCHMARK_NODE:
			if ResourceLoader.exists(BENCHMARK_RUNNER):
				return load("res://bench/benchmark.gd") as GDScript
		PACING_NODE:
			if ResourceLoader.exists(PACING_RUNNER):
				return load("res://bench/frame_pacing_runner.gd") as GDScript
		WALK_FRAMES_NODE:
			if ResourceLoader.exists(WALK_FRAMES_RUNNER):
				return load("res://tests/benchmark/walk_frames_runner.gd") as GDScript
		LOAD_FRAMES_NODE:
			if ResourceLoader.exists(LOAD_FRAMES_RUNNER):
				return load("res://tests/benchmark/load_frames_runner.gd") as GDScript
	return null


## Only one runner is ever added with a name, even if the menu is entered again.
func _add_runner(runner: Node) -> void:
	var root: Node = get_tree().root
	if root.has_node(NodePath(runner.name)):
		runner.free()
		return
	root.add_child(runner)


## A button pressed: its sound.
func _chose(id: StringName) -> void:
	UiSounds.send(events, id)


func _on_play_pressed() -> void:
	if events == null:
		push_warning("Main menu: the Events autoload is missing, so Play does nothing.")
		return
	_open_picker(PICK_PLAY, PLAY_TITLE)


## Unlocked save: the picker, whose chosen slot gets a fully unlocked save; then the game starts.
func _on_unlocked_pressed() -> void:
	if events == null:
		push_warning("Main menu: the Events autoload is missing, so Unlocked save does nothing.")
		return
	if registry == null:
		push_warning("Main menu: the Registry autoload is missing, so Unlocked save does nothing.")
		return
	_open_picker(PICK_UNLOCKED, "Choose a slot for the unlocked save", _make_unlocked)


## A fully unlocked save written to `slot` (the picker's `fresh`); false when it could not be.
func _make_unlocked(slot: int) -> bool:
	return picker.slots.create_unlocked(slot, registry) != null


func _make_picker() -> void:
	picker = PickerScript.new()
	picker.name = "SavePicker"
	picker.events = events
	picker.slots = slots
	picker.picked.connect(_on_slot_picked)
	picker.closed.connect(_on_picker_closed)
	add_child(picker)
	party = PartyScript.new()
	party.name = "PartyScreen"
	party.events = events
	party.registry = registry as PartyScript.RegistryScript
	party.input = input
	party.started.connect(_on_party_started)
	party.closed.connect(_on_party_closed)
	add_child(party)


## The picker in the place of the menu's lines, for what a chosen slot goes on to (`what`).
## With `fresh`, the chosen slot's save is made by it (the picker's `open`).
func _open_picker(what: StringName, title: String, fresh: Callable = Callable(), replaces_run: bool = false) -> void:
	_picking_for = what
	_hide_lines()
	picker.open(title, fresh, replaces_run)


## A slot chosen (the picker sent `save_slot_chosen`): Play's (and Unlocked save's) hub, or Host's
## code.
func _on_slot_picked(slot: int) -> void:
	var what: StringName = _picking_for
	_picking_for = &""
	if what == PICK_HOST:
		_show_lines()
		_hosting = true
		_open_online()
		events.online_host_requested.emit(MENU_PLAYER)
	else:
		party.open(_saved_run_of(slot) if what == PICK_PLAY else null, _device)


func _leave_for_the_game() -> void:
	_version.visible = false
	_backdrop.drop()


## The saved run of `slot`, to go on with once the party starts (`_continuing`); null with none that can go on.
func _saved_run_of(slot: int) -> SavedRun:
	var reader := SavedRunsScript.new(events, picker.slots)
	var checkpoint: RunCheckpoint = reader.read(slot)
	if checkpoint == null:
		return null
	var told: SavedRun = reader.look(checkpoint)
	if told.problem != "":
		push_warning("Main menu: the saved run cannot go on: %s" % told.problem)
		return null
	_continuing = checkpoint
	return told


func _on_party_started(starter: int) -> void:
	_starter = starter
	_leave_for_the_game()


## Back from the party screen: the picker again (Play's: an unlocked save is made by now), no slot in play.
func _on_party_closed() -> void:
	_continuing = null
	events.save_slot_chosen.emit(SaveSlots.NONE)
	_open_picker(PICK_PLAY, PLAY_TITLE)


## The picture has fallen into the dark: everyone goes to the hub, or on in the saved run.
func _ask_for_hub() -> void:
	# In the dark nobody sees the window's shape change, and the hub is built for the game's own.
	_backdrop.fill_window(false)
	if _continuing != null:
		var checkpoint: RunCheckpoint = _continuing
		_continuing = null
		events.run_checkpoint_chosen.emit(checkpoint)
		events.run_continue_requested.emit(_starter)
	else:
		events.hub_requested.emit(_starter)
	# The loading screen or the hub covers the menu by then; if neither came, there is something to press.
	if is_inside_tree():
		get_tree().create_timer(LINES_BACK_AFTER).timeout.connect(_come_back)


func _come_back() -> void:
	if is_inside_tree() and not picker.visible and not party.visible and not _online.visible:
		_show_lines()
		_play.grab_focus()


## The menu's lines and its pad make room for the picker or the licences page.
func _hide_lines() -> void:
	_lines.visible = false
	_licences.visible = false
	_pad.close()
	_pad.visible = false


## The menu's lines in their place again.
func _show_lines() -> void:
	_lines.visible = true
	_licences.visible = true
	_version.visible = true
	_pad.visible = true
	_pad.open(_menu_rows())


## Back from the picker: the menu's buttons, the focus where it was.
func _on_picker_closed() -> void:
	_show_lines()
	var back_to: Button = _play
	if _picking_for == PICK_HOST:
		back_to = _host
	elif _picking_for == PICK_UNLOCKED:
		back_to = _unlocked
	_picking_for = &""
	back_to.grab_focus()


func _on_licences_pressed() -> void:
	if licences == null:
		licences = LicencesScript.new()
		licences.name = "LicencesPage"
		licences.events = events
		licences.closed.connect(_on_licences_closed)
		add_child(licences)
		licences.pad().start_as(_pad)
	_hide_lines()
	licences.open()


func _on_licences_closed() -> void:
	_show_lines()
	_licences.grab_focus()


## Benchmark (the owner's decision of 2026-11-22, D1: an option of the menu in every build): the
## shipped benchmark (bench/benchmark.gd), as `--benchmark` starts it; it ends on its results screen,
## whose Back brings this menu again.
func _on_benchmark_pressed() -> bool:
	return _launch(BENCHMARK_NODE)


func _on_host_pressed() -> void:
	if events == null:
		push_warning("Main menu: the Events autoload is missing, so Host does nothing.")
		return
	_open_picker(PICK_HOST, "Choose a save to host", Callable(), true)


## Join opens the box for the host's code; nothing is asked of anyone until Connect.
func _on_join_pressed() -> void:
	if events == null:
		push_warning("Main menu: the Events autoload is missing, so Join does nothing.")
		return
	_hosting = false
	# A joiner plays in the host's game, on no save of its own.
	events.save_slot_chosen.emit(SaveSlots.NONE)
	_open_online()
	_show_online(EventsScript.ONLINE_OFF, "", &"", {})
	# Paste, not the box: the d-pad would move its caret and a pad could only Paste anyway.
	_paste.grab_focus()


## The online box takes the place of the menu's buttons (the two do not fit the screen together).
func _open_online() -> void:
	_set_online_open(true)
	_mine.text = ""
	_theirs.text = ""
	# Host: the focus was on the picker, now hidden; Cancel until the other's code is wanted.
	_cancel.grab_focus()


func _set_online_open(open: bool) -> void:
	_online.visible = open
	_hush_online_line(open)
	if not picker.visible:
		_pad.open(_online_rows() if open else _menu_rows())
	_show_prompts()
	for button: Control in [_play, _unlocked, _fullscreen, _benchmark, _licences, _host.get_parent() as Control, _hint, %Tagline as Control]:
		button.visible = not open
	if not open:
		_fullscreen.visible = display != null


## The name gives way where the online box needs its room (a long reason, large text): Cancel stays in view.
func _make_room_online() -> void:
	var logo: Control = %Logo
	var needed: float = logo.custom_minimum_size.y + _online.get_combined_minimum_size().y
	logo.visible = not _online.visible or needed <= PictureGrid.SIZE.y - TOP - PROMPT_ROOM


## The online box says why hosting or joining failed; the HUD's online line, drawn over this menu,
## does not say it again while the box is open.
func _hush_online_line(on: bool) -> void:
	if is_inside_tree():
		get_tree().call_group(OnlineLineScript.GROUP, &"hush", on)


func _exit_tree() -> void:
	# The menu goes (a run starts): the line speaks again.
	get_tree().call_group(OnlineLineScript.GROUP, &"hush", false)


func _on_copy_pressed() -> void:
	if _mine.text != "":
		DisplayServer.clipboard_set(_mine.text)
		_copy.text = "Copied"


## The box's own paste keys are the menu's (see the top): the box never pastes by itself.
func _on_box_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_paste"):
		_theirs.accept_event()
		_on_paste_pressed()


## Paste: the box holds what the clipboard holds. In a browser that text arrives a moment later.
func _on_paste_pressed() -> void:
	var text: String = String(clipboard_reader.call())
	if not clipboard_is_late:
		_fill_box(text)
		return
	_paste_checks = PASTE_CHECKS
	_paste_wait = PASTE_WAIT
	set_process(true)


func _process(delta: float) -> void:
	_paste_wait -= delta
	if _paste_wait > 0.0 or _paste_checks <= 0:
		return
	_paste_wait = PASTE_WAIT
	_paste_checks -= 1
	_fill_box(String(clipboard_reader.call()))
	if _paste_checks <= 0:
		set_process(false)


func _fill_box(text: String) -> void:
	if text != "":
		_theirs.text = text.substr(0, CODE_MAX_CHARS)
		_theirs.caret_column = _theirs.text.length()
		# A code is in: Connect is the next thing a pad wants.
		if _paste.has_focus():
			_connect.grab_focus()


## The other player's code is passed on as it is: the host's to Join, the one sent back to Host.
func _on_connect_pressed() -> void:
	if events == null or _theirs.text.strip_edges() == "":
		return
	if _hosting:
		events.online_answer_requested.emit(MENU_PLAYER, _theirs.text)
	else:
		events.online_join_requested.emit(MENU_PLAYER, _theirs.text)


func _on_cancel_pressed() -> void:
	_set_online_open(false)
	if events != null:
		events.online_leave_requested.emit(MENU_PLAYER)
	_host.grab_focus()


func _on_online_changed(phase: StringName, code: String, reason: StringName, facts: Dictionary) -> void:
	if _online.visible:
		_show_online(phase, code, reason, facts)


## The online box for `phase`: its line of words, this machine's code once made, and the box for
## the other's code while one is wanted (the host: once its own is made; Join: before any).
func _show_online(phase: StringName, code: String, reason: StringName, facts: Dictionary) -> void:
	var words: Array = ONLINE_TEXT.get(phase, ["", ""])
	var text: String = words[0 if _hosting else 1]
	var note: String = OnlineWords.said(reason, facts)
	if note != "":
		text = note if text == "" else "%s %s" % [note, text]
	elif phase == EventsScript.ONLINE_FAILED:
		text = "That didn't work. " + text
	_online_status.text = text
	if _mine.text != code:
		_mine.text = code
		_copy.text = "Copy"
	_mine_row.visible = code != ""
	var wants_code: bool = phase == EventsScript.ONLINE_CODE if _hosting else (phase == EventsScript.ONLINE_OFF or phase == EventsScript.ONLINE_FAILED)
	var was_wanted: bool = _theirs_row.visible
	var in_row: bool = _paste.has_focus() or _connect.has_focus() or _theirs.has_focus()
	_theirs_row.visible = wants_code
	# The box for the other's code has just come: the focus goes to its Paste (it was on Cancel);
	# just gone: the focus it held goes to Cancel, never nowhere.
	if wants_code and not was_wanted and _cancel.has_focus():
		_paste.grab_focus()
	elif not wants_code and in_row:
		_cancel.grab_focus()


func _on_fullscreen_pressed() -> void:
	if display != null:
		display.call("toggle_fullscreen")
	_show_fullscreen()


## Writes the switch's word from the window itself.
func _show_fullscreen() -> void:
	var on: bool = display != null and bool(display.call("is_fullscreen"))
	_fullscreen.text = "Fullscreen: %s" % ("On" if on else "Off")
