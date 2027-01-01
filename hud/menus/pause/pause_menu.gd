extends PanelContainer
## The pause menu (owner, 2026-10-26): `pause` (Start; Escape on the keyboard) opens it for the
## player who pressed it, and it stops the game for everyone (co-op rule 6: only the real pause
## menu stops the game, and any player can open it). `hud/panels/panels.gd` opens and closes it
## (node Root/PauseMenu); it sits in the middle of the view.
##
## Pages, one list of buttons each:
## - **Main:** Resume, Settings, Online, Leave
##   game (`seat_leave_requested`: the seat that opened the menu lets its device go and its wizard
##   leaves, at its tick on every machine; the others play on; items I2, in place of the `leave`
##   action; the menu closes first; only where several play here, naming who leaves), "Leave game: P2 (no controller)" (only while a seat of this
##   machine waits for its unplugged gamepad, `set_waiting_seats`; the lowest such seat: it leaves
##   by the same `seat_leave_requested`, the game goes on once no seat waits, and the menu stays
##   open), Main menu (`main_menu_requested`: this machine leaves the run,
##   online too, and the main menu shows again; the menu closes first), and in a run what becomes of it then
##   under that row ("Your run is saved...", `run_standing`; run saves RS7, docs/milestones/run-saves.md). In a run
##   of this machine's own (never a guest's) also Give up run.
## - **Give up run** (the owner, 2026-12-30): a question with its cost, Keep playing focused; Give up run there ends
##   the run as lost (the command `run_give_up_requested`; the menu closes first).
## - **Online** (the owner, 2026-12-30: "a player can pause the game in run, and select "online" which then shows the
##   code"; not on a guest's machine): opening the page opens this party to others (`online_open_requested`, when no room
##   is open) and shows the code large, how long it works and who is there (`hud/widgets/room_code.gd`), with New code
##   (`online_code_requested`; also once the code has run out) and Close the room (`online_close_requested`; whoever is in stays).
##   Leaving the page or the menu leaves the room open.
## - **Settings** (the owner, 2026-11-18: "move the different settings groups ... into tabs instead
##   of fold out entries. Tabs can be moved through with RB, LB"): one page with a row of tabs across
##   its top (`hud/widgets/menu_tabs.gd`), "Graphics", "Performance", "Audio", "Interface", "Gameplay", named as
##   games name them, and under them the selected tab's rows. LB and RB (`page_prev`, `page_next`
##   through UIFocus `paged`; Z and C on the keyboard) go to the previous and the next tab, wrapping
##   round from the last to the first and back, as most games' tabs do; their glyphs are drawn at the
##   tab row's ends for the device of the player working the menu. A switch focuses the row the seat was last on in
##   that tab (`_kept_rows`), else its first row that is not greyed, and the selected tab's underline slides there while the rows step in 6 px from
##   the side it goes toward (a wrap too), by whole pixels, never cut (Smooth). Settings opens where its seat left it, the tab and the
##   row (Graphics, its first row, the first time); each seat's place is kept until a run starts or ends (the owner,
##   2026-12-16: "menus remember focus per seat until the run ends"; `forget_places`). There is no Back row:
##   `back` (B; E) goes up to the main page on its Settings row, as
##   the prompts under the rows say with the `back` glyph; the menu takes no mouse anywhere. Every row
##   of every tab is as wide as the widest words of any tab focused, either way (`_fit_widths`), and
##   the rows' box is as tall as the tallest tab, so the panel keeps its size as the focus moves, a
##   switch flips and the tab changes. Every saved
##   setting below is read when the menu is bound and sent again only when it is not its default
##   (each default lives in core/settings, which feel reads too, so neither reads the other).
## - **Graphics** tab: "Fullscreen: Off" (or On), "Effects: Auto" (or Low, Medium, High; the owner,
##   2026-11-21: `EffectsSetting`, `accept` steps to the next mode, saved as `effects` and sent as
##   `effects_changed` whenever the menu is bound, since feel draws the high row until told: Auto lets
##   feel's frame-time watcher choose how much the effects cost, shown with the row it draws now,
##   "Auto (Medium)", as feel says it, `effects_row_changed`; the others fix the row; this machine's
##   view only), "Frame rate: 60" (or 120, Display; the owner, 2026-12-14: `FrameCap`, 60 by default on
##   the web and Display on the desktop, `accept` steps to the next, saved as `frame_cap` and sent as
##   `frame_cap_changed`, which core/display applies as `Engine.max_fps`; the saved choice is applied as
##   the game starts, `Display.take_saved_frame_cap`, so the menu only shows it when bound), on the web
##   "Picture enlarged by: Game" (or Browser: `PictureEnlarging`, who makes the picture as large as the
##   window; saved as `picture_enlarging`, sent as `picture_enlarging_changed` and applied the same way),
##   "Dynamic lighting: On", "Shadows: On", "Fog: On",
##   "Dust in the air: On", "Moving plants and props: On", "Floor marks: On".
##   "Fullscreen" asks `Display` (core) to fill the screen or not and stays on the tab; its word
##   follows the window itself, read each time the tab is shown, so leaving fullscreen with the
##   browser's Escape shows Off again. The others are switches flipping on `accept` from the
##   platform's default, each saved and sent on its core event, which feel applies
##   (docs/milestones/atmosphere.md, "Settings"). "Dynamic lighting" (`SpellLightSetting`; P3a's
##   spell light and atmosphere A: the light buffer, the room's dark and tint, the wizards' carried
##   lights) was "Spell light" and keeps its save key (`spell_light`) and event
##   (`spell_light_changed`), so a saved choice carries over. "Shadows" (`ShadowsSetting`, saved as
##   `shadows`, `shadows_changed`; atmosphere C: light blocked by walls and pillars, the bodies'
##   shadows), "Fog" (`FogSetting`, `fog`, `fog_changed`; F, the floor mist) and "Dust in the air"
##   (`AmbientParticles`, `ambient_particles`, `ambient_particles_changed`; B, the air's dust) need
##   the light: while "Dynamic lighting" is off they show their choice greyed (`disabled`, which
##   UIFocus skips) and change nothing. "Moving plants and props" (`EnvironmentInteraction`,
##   `environment_interaction`, `environment_interaction_changed`; E: the lights, the cover, the dust
##   and the mist pushed by shots and blasts). "Floor marks" (`FloorMarks`, `floor_marks`,
##   `floor_marks_changed`; spell spectacle P2a: off frees the room's marks).
## - **Gameplay** tab (last): "Enemy attack warnings: Off" and "Boss attack warnings: On" (the owner, 2026-12-07: whether
##   those wind-ups draw their lane, but a foe's that `shows_lanes`; `TelegraphLanes`, saved as `enemy_telegraphs` and `boss_telegraphs`, sent as
##   `enemy_telegraphs_changed` and `boss_telegraphs_changed`, heard by feel's `Lanes`), "Brighter dark halls:
##   Off" (docs/milestones/wizards-castle.md: a hall that starts black drawn dim; `DarkHallsSetting`, saved
##   as `dark_halls_dim`, sent as `dark_halls_dim_changed`, heard by feel), and "Hit
##   stop: On" (the owner, 2026-12-14: whether hits hold bodies and shots and a downed wizard or a
##   boss's death stops the game; `HitStopSetting`, saved as `hit_stop`, sent as `hit_stop_changed`,
##   heard by the frames service: a rule of the game, `SessionRules.hit_stop`; asked for in the run
##   playing by the command `hit_stop_requested`, applied at the next tick; online the host's applies),
##   and "30 ticks a second (experimental): Off" (the owner's trial of 2026-12-14: the next runs'
##   simulation at 30 ticks a second; `SimRateSetting`, saved as `sim_rate_30`, sent as
##   `sim_rate_changed` when flipped, heard by the frames service: a rule of the game,
##   `SessionRules.sim_rate`, taken at the next run's start, never the run playing's).
## - **Performance** tab: "Max effects: 256", "Particles: High", "Particle amount: Full", "Particles without
##   tails: 2048", "Max shots: 6000": sliders. Left and right move one a step and keep the
##   focus; held, they repeat on UIFocus's beat, quickening, and stop at the end (the owner,
##   2026-12-16); `accept` steps it up (from the top back to the bottom), up and down leave it.
##   "Max effects" (the owner, 2026-10-27; `EffectSlots` in core/settings: its STEP, from MIN to
##   MAX) sends `effect_slots_changed`, which feel applies; it is kept in memory only, not saved.
##   "Particles" (docs/milestones/spell-spectacle.md, P1a) steps through `MoteCap.STOPS` (Minimal,
##   Low, Medium, High) from the platform's cap (`MoteCap.default_cap()`), sends `mote_cap_changed`
##   (feel's motes in the air end) and is saved (`mote_cap`). "Particle amount" (P1b) steps through
##   `MoteDensity.STOPS` (None, Half, Full, Double: the share of its count every burst of motes
##   throws), sends `mote_density_changed` and is saved (`mote_density`). "Particles without tails" (a dev
##   slider, S5 step 4: "no tails, more motes") steps through `TaillessMotes.STOPS` (2048, 4096,
##   8192: the births' pool with the tails off), sends `tailless_motes_changed`, which the
##   projectile manager and feel apply, and is saved (`tailless_motes`). "Max shots" (owner,
##   2026-11-02) steps through `ShotCap.STOPS` from the platform's cap (`ShotCap.default_cap()`),
##   sends `projectile_cap_changed`, which the projectile manager applies at once (the shots in the
##   air end), asks for it in the run playing (`shot_cap_requested`) and is saved (`projectile_cap`).
##   "Simulation thread (experimental): Off" (or On; perf plan T4-11j, the owner's Q5 of 2026-12-02:
##   in the menu from the start, marked experimental), a switch, the last row: the game's steps on
##   a thread of their own while the frame is drawn (`SimThreadSetting`). Saved (`sim_thread`) and
##   sent nowhere: the game reads it once as it starts, so it changes nothing in the run it is set
##   in, and while the saved choice differs from the game's it says so ("On (next start)"; on the
##   web "On (after reload)", where a reload is the next start and the save is the browser's). Also
##   "On (would not start)" when the thread was asked but its start was given up (the web's bounded
##   start: no free worker): the game runs on one thread for the session. Only in a build with threads (`sim_thread_shown`; the desktop's and, since
##   the owner's word of 2026-12-03, the web's): elsewhere the row is never made.
## - **Audio** tab: "Music volume: 100%", "Sound volume: 100%", "Ambience volume: 100%" and "UI
##   volume: 100%" (sound plan AU8, docs/milestones/sound.md, section 5), sliders like those, each
##   from `AmbienceVolume.MIN` to MAX by its STEP (0% to 100% by 10%; `AmbienceVolume.DEFAULT`,
##   100%), made from one table (VOLUME_ROWS): each is saved under its `AudioVolumes` key (the
##   ambience's keeps `ambience_volume`) and sent as its own event (`music_volume_changed`,
##   `sound_volume_changed`, `ambience_volume_changed`, `ui_volume_changed`), which Audio eases its
##   bus to (`Music`, `SFX`, `Ambience`, `UI`; heard on `AudioVolumes.share_of`'s curve, 0% silent).
## - **Interface** tab: "Screen shake: On" (or Off; melee I6: `screen_shake_changed`, saved as
##   `screen_shake`), "Flashes: On" (or Off; docs/milestones/run-loop.md, RL1: loot's flashes, for
##   photosensitivity; `screen_flash_changed`, saved as `screen_flash`), "Split screen: Dynamic" (or Equal; the owner, 2026-11-19: `SplitScreenSetting`,
##   `accept` steps to the next mode, saved as `split_screen` and sent as `split_screen_changed`,
##   which feel lays its split views out by: the Voronoi split, or equal panes a player; this
##   machine's view only), "Text size: Normal" (or Large; HUD redesign H1, the owner, 2026-12-07:
##   `TextSize`, `accept` steps to the next size, saved as `text_size` and sent as
##   `text_size_changed`, which core/display applies to the HUD's thin text roles, `UiText`; this
##   machine's view only), "Damage numbers: On" (or Off; props W5: `damage_numbers_changed`, which feel
##   applies to every actor's numbers, saved as `damage_numbers`), "Show FPS: Off" (or On; owner,
##   2026-11-02: saved as `show_fps`, sending `show_fps_changed`, which `hud/panels` applies to its
##   frame rate readout, `hud/widgets/fps_counter.gd`, and reads once after binding the menu), the
##   builder switches (owner, 2026-10-26; flipping on `accept`, not saved): "Ring:" ("Every card",
##   "One kind", or the ring styles to try, owner 2026-10-30: "Zoom", "Kinds: hold", "Kinds:
##   depth"; `accept` steps to the next, `Ring`) and "Full slot: Push right" or "Replace" (the radial
##   builder's options), each sending `builder_options_changed`, which `hud/panels` applies to every
##   player's builder; "Reload: Button" (the default) or "Next cast" (owner, 2026-10-27): where the
##   corner panels' staff rows show a staff's delay, sending `reload_style_changed`. (The
##   Gameplay page, with "Friendly fire" and "Enemy fire", went in actors G3c: every spell hits
##   everything, always. The "Tails" and "Tail motes" dev switches went when the owner picked tails
##   as motes, 2026-11-05.)
## No other tab: every setting there is fits one of these four (a Gameplay or Controls tab would
## stand empty, or take one row from where players look for it), and a tab is added only with
## settings of its own.
##
## **The flat look** (HUD redesign H4a, the owner's "Rail" of 2026-12-07; hud/README.md, "The flat
## look"): a centred glass card (`GlassCard`, `HudArt.glass` at `GLASS_MENU`: its light edge, its
## gold accent stretch at the top left), Settings' small label over its title ("PAUSED" over
## "Settings"), whose menu it is told at the top right by the owner's seat mark and pips (no P1-P4
## tag), the tabs in small capitals with a gold underline (`MenuTabs`), every row a `RailRow`
## (`hud/widgets/rail_row.gd`: its words at the left, a switch or a choice as segmented cells, a
## slider as its value's word and a flat track), and the prompts along the bottom as slim chips
## with their words (`accept`: "Choose" on the main page, "Change" on Settings; `back`: "Resume",
## "Back"). Between pages the card's height eases to the new page's (Smooth: `_ease_height`); the
## main page has no small label over its title. Its text is the thin face's (`UiText`), so the card follows the Text size setting: on
## NOTIFICATION_THEME_CHANGED it lays its rows out again (`_fit_widths`).
##
## Only the player who opened it works it, through `core/ui_focus`: up and down move (a fresh push
## round from the last row to the first, a held repeat stopping at the end); left and right adjust
## the focused Settings row (the owner, 2026-12-16: a slider a step, a switch or a list a choice back
## or forward as its cells lie, stopping at its ends, and repeating while held; `accept` still steps a
## list forward, round from the last) and do nothing on the main page, a list down the page; the
## prompts add the d-pad's "Adjust" while the focused row adjusts (`adjusts`). `accept` (A)
## activates, `back` (B) goes up a page and closes it from the main page, LB and RB page the
## Settings tabs; `pause` again closes it (panels.gd). Every button of every page and tab
## is in one UIFocus list and the buttons of the other pages and tabs are hidden, so UIFocus skips
## them. The focused row has the gold focus ring round it, which eases in and out (Smooth), never
## told by colour alone. Opening it stops the game and closing it (or its player's
## device leaving) lets it go: the command `pause_requested` (online-ready N4: a stop is the game's
## state, `Sim.stop`, one reason of its own, so another stop stands apart and the game goes on
## only when none stops it). The Tick pauses the tree for the picture. While a replay
## plays (its commands are the recording's) the menu pauses the tree itself, and the replay waits.

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const MenuTabsScript := preload("res://hud/widgets/menu_tabs.gd")
const RunKeeperScript := preload("res://hud/panels/run_keeper.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const RoomCodeScript := preload("res://hud/widgets/room_code.gd")
const RailRowScript := preload("res://hud/widgets/rail_row.gd")
const InputGlyphsScript := preload("res://core/input/input_glyphs.gd")

const PLAYER_COUNT: int = 4
enum Page { MAIN, SETTINGS, GIVE_UP, ONLINE }
## The Settings page's tabs, left to right.
enum Tab { GRAPHICS, PERFORMANCE, AUDIO, INTERFACE, GAMEPLAY }
## The name each tab shows.
const TAB_NAMES: Array[String] = ["Graphics", "Performance", "Audio", "Interface", "Gameplay"]
## How far the rows of a tab switched to start to the side the tabs' box goes toward, in pixels; they
## step in with it (`MenuTabs.remaining`). The rows' box is this much wider on each side than the rows,
## so a row stepping in is never cut.
const ROW_SHIFT: float = 6.0
## The words beside the `accept` and the `back` glyphs under the rows, by Page.
const ACCEPT_HINTS: Array[String] = ["Choose", "Change", "Choose", "Choose"]
const BACK_HINTS: Array[String] = ["Resume", "Back", "Back", "Back"]
## The words of the left and right prompt, shown on a row that adjusts.
const ADJUST_HINT: String = "Adjust"
## The room between a prompt's glyph and its words, and between two prompts.
const HINT_GAP: int = 3
const HINTS_GAP: int = 10
## The radial builder's ring (see the top): the plain one with every card or one kind at a time,
## or a ring style from `hud/builder/rings/`.
enum Ring { EVERY_CARD, ONE_KIND, ZOOM, KINDS_HOLD, KINDS_DEPTH }
## The title of each page, and the small label over Settings' (written in capitals; the main page
## has none: the owner, 2026-12-07, "just Paused").
const TITLES: Dictionary = {Page.MAIN: "Paused", Page.SETTINGS: "Settings", Page.GIVE_UP: "Give up this run?", Page.ONLINE: "Online"}
## What giving up costs, and what becomes of the run at the main menu, by how it stands with its slot.
const GIVE_UP_COST: String = "It counts as a lost run.\nYou keep what you've earned for the hub."
const STANDING_WORDS: Dictionary[int, String] = {
	RunKeeperScript.Standing.NONE: "",
	RunKeeperScript.Standing.NOT_YET: "Your run is saved from the next room on.",
	RunKeeperScript.Standing.SAVED: "Your run is saved.\nYou'll continue from the start of this room.",
	RunKeeperScript.Standing.NEWER: "A newer version of the game saved in this slot.\nThis run is not saved.",
	RunKeeperScript.Standing.FAILED: "The last save went wrong.\nThis room may be lost.",
}
const OVERLINE: String = "PAUSED"
## How long the card takes to ease to a new page's height (Smooth), and the most a frame moves it on:
## a slow frame still shows at least 3 frames of it.
const HEIGHT_SECONDS: float = 0.12
const HEIGHT_MAX_STEP: float = HEIGHT_SECONDS / 3.0
## The meta key that keeps a row's words (shown with `RailRow.show_words`).
const BASE_TEXT_META: StringName = &"base_text"
## The meta key that keeps a slider row's longest words (its width is made for them).
const LONGEST_META: StringName = &"longest_text"
## The words a switch shows, either way, in the order its cells show them.
const ON_OFF: Array[String] = ["Off", "On"]

## The menu closed (resumed). Carries the player who had it.
signal closed_menu(player: int)
## A builder switch on the Interface page flipped: the radial builder's ring, a full slot pushed
## right or replaced.
signal builder_options_changed(ring: Ring, push: bool)
## The reload switch on the Interface page flipped: the staff rows show the delay on the button
## glyph, or on the next cast.
signal reload_style_changed(on_button: bool)
## The "Show FPS" switch on the Interface page flipped.
signal show_fps_changed(on: bool)

const RING_TEXT: String = "Ring: %s"
const RING_WORDS: Array[String] = ["Every card", "One kind", "Zoom", "Kinds: hold", "Kinds: depth"]
const PUT_TEXT: String = "Full slot: %s"
const RELOAD_TEXT: String = "Reload: %s"
## The row that lets the menu's owner go; in a run its wizard waits there for whoever picks it.
const LEAVE_TEXT: String = "Player %d leaves"
const LEAVE_KEPT_TEXT: String = "Player %d leaves, the wizard stays"
const LEAVE_WAITING_TEXT: String = "Leave game: P%d (controller off)"
const FULLSCREEN_TEXT: String = "Fullscreen: %s"
const EFFECT_SLOTS_TEXT: String = "Max effects: %d"
const SHAKE_TEXT: String = "Screen shake: %s"
## The saved setting that holds the choice.
const SHAKE_SETTING: StringName = &"screen_shake"
const FLASH_TEXT: String = "Flashes: %s"
const FLASH_SETTING: StringName = &"screen_flash"
const SPLIT_TEXT: String = "Split screen: %s"
const TEXT_SIZE_TEXT: String = "Text size: %s"
const EFFECTS_TEXT: String = "Effects: %s"
const FRAME_CAP_TEXT: String = "Frame rate: %s"
const ENLARGING_TEXT: String = "Picture enlarged by: %s"
const NUMBERS_TEXT: String = "Damage numbers: %s"
const NUMBERS_SETTING: StringName = &"damage_numbers"
const SHOT_CAP_TEXT: String = "Max shots: %d"
const MOTE_CAP_TEXT: String = "Particles: %s"
const MOTE_CAP_SETTING: StringName = &"mote_cap"
const MOTE_DENSITY_TEXT: String = "Particle amount: %s"
const MOTE_DENSITY_SETTING: StringName = &"mote_density"
const MARKS_TEXT: String = "Floor marks: %s"
const MARKS_SETTING: StringName = &"floor_marks"
const ENEMY_LANES_TEXT: String = "Enemy attack warnings: %s"
const ENEMY_LANES_SETTING: StringName = &"enemy_telegraphs"
const BOSS_LANES_TEXT: String = "Boss attack warnings: %s"
const BOSS_LANES_SETTING: StringName = &"boss_telegraphs"
const DIM_HALLS_TEXT: String = "Brighter dark halls: %s"
const DIM_HALLS_SETTING: StringName = &"dark_halls_dim"
const HIT_STOP_TEXT: String = "Pause on big hits: %s"
const SIM_RATE_TEXT: String = "30 ticks a second (experimental): %s"
## "Dynamic lighting" (once "Spell light": its save key kept, so a saved choice carries over).
const LIGHT_TEXT: String = "Dynamic lighting: %s"
const LIGHT_SETTING: StringName = &"spell_light"
const SHADOWS_TEXT: String = "Shadows: %s"
const SHADOWS_SETTING: StringName = &"shadows"
const FOG_TEXT: String = "Fog: %s"
const FOG_SETTING: StringName = &"fog"
const AIR_TEXT: String = "Dust in the air: %s"
const AIR_SETTING: StringName = &"ambient_particles"
const STIRS_TEXT: String = "Moving plants and props: %s"
const STIRS_SETTING: StringName = &"environment_interaction"
## The Audio tab's volume sliders, top to bottom (see the top): each row's node name, words and
## saved key (`AudioVolumes`); its event is `_volume_event`'s.
enum Volume { MUSIC, SOUND, AMBIENCE, UI }
const VOLUME_ROWS: Array[String] = ["MusicVolume", "SoundVolume", "AmbienceVolume", "UiVolume"]
const VOLUME_TEXTS: Array[String] = ["Music volume: %s", "Sound volume: %s", "Ambience volume: %s", "UI volume: %s"]
const VOLUME_KEYS: Array[StringName] = [AudioVolumes.MUSIC_KEY, AudioVolumes.SOUND_KEY, AudioVolumes.AMBIENCE_KEY, AudioVolumes.UI_KEY]
const TAILLESS_TEXT: String = "Particles without tails: %s"
const TAILLESS_SETTING: StringName = &"tailless_motes"
const SIM_THREAD_TEXT: String = "Simulation thread (experimental): %s"
## After the switch's word while the saved choice is not the game's (it takes hold at the next start;
## on the web a reload is that).
const NEXT_START: String = " (next start)"
const AFTER_RELOAD: String = " (after reload)"
## After "On" when the game asked for the thread but it would not start (the web's bounded start: no
## free worker in the browser's pool): the game runs on one thread for this session.
const WOULD_NOT_START: String = " (would not start)"
const FPS_TEXT: String = "Show FPS: %s"
const FPS_SETTING: StringName = &"show_fps"
## How far in from the card's right edge the owner's seat mark sits, and down from its top.
const MARK_INSET: Vector2 = Vector2(4.0, 4.0)

## The player working the menu (0-3), or -1 while it is closed.
var owner_player: int = -1
## The page shown.
var page: Page = Page.MAIN
## The Settings tab shown (Graphics when Settings opens).
var tab: Tab = Tab.GRAPHICS

var _events: EventsScript = null
var _ui_focus: UIFocusScript = null
## The pads its moves rumble (`UiHaptics`); none in a test that gives none.
var _input: InputManagerScript = null
## The seats of this machine that wait for their unplugged gamepad, a bit each (`set_waiting_seats`).
var _waiting_seats: int = 0
## The player whose menu is closing, for the command that lets the game go.
var _closing_player: int = 0
var _focused: Control = null
var _controls: Array[Control] = []
## Page -> its buttons, in order (Settings: every tab's).
var _pages: Dictionary = {}
## Tab -> its buttons, in order.
var _tab_rows: Dictionary = {}
## Button name -> the button, every page's.
var _by_name: Dictionary = {}
## Which side the rows of the tab switched to step in from: +1 the right, -1 the left (the way the
## tabs' box goes, `MenuTabs.travel_side`).
var _shift_side: float = 0.0
## The prompts under the rows: the `accept` and `back` glyphs and their words.
var _hint_row: HBoxContainer = null
var _accept_glyph: ActionGlyphScript = null
var _accept_words: Label = null
var _back_words: Label = null
## The "Adjust" prompt (left and right), shown while the focused row adjusts (`adjusts`).
var _adjust_glyph: ActionGlyphScript = null
var _adjust_words: Label = null
## Room over the prompts that the card's height eases through (`_show_height`), and the Settings
## rows' box at its full height (the tallest tab); the box is clipped below it while the card grows.
var _spacer: Control = null
var _body_full: float = 0.0
## The card's height as drawn now, the height it eases from and to, and how far it is (0 to 1; 1
## when still).
var _shown_height: float = 0.0
var _height_from: float = 0.0
var _height_to: float = 0.0
var _height_t: float = 1.0
## The builder switches (see the top).
var ring: Ring = Ring.EVERY_CARD
var put_push: bool = true
## The reload switch (see the top); the button glyph by default (owner, 2026-10-27).
var reload_on_button: bool = true
## The "Max effects" setting (see the top).
var effect_slots: int = EffectSlots.DEFAULT
## The "Screen shake" setting (see the top): on by default.
var screen_shake: bool = true
## The "Flashes" setting (see the top): on by default.
var screen_flash: bool = true
## The "Split screen" setting (see the top): `SplitScreenSetting.DEFAULT` (Dynamic) by default.
var split_screen: int = SplitScreenSetting.DEFAULT
## The "Text size" setting (see the top): `TextSize.DEFAULT` (Normal) by default.
var text_size: int = TextSize.DEFAULT
## The "Effects" setting (see the top): `EffectsSetting.DEFAULT` (Auto) by default.
var effects: int = EffectsSetting.DEFAULT
## The row feel draws now (`effects_row_changed`: `EffectsSetting.LOW`, MEDIUM or HIGH; -1 before it
## says), shown after Auto: "Effects: Auto (Medium)".
var effects_row: int = -1
## The "Frame rate" setting (see the top): `FrameCap.default_here()` by default (60 on the web, Display
## on the desktop).
var frame_cap: int = FrameCap.default_here()
## The "Picture enlarged by" setting (see the top), and whether its row is made (the web's; tests set it
## before the menu is in the tree).
var picture_enlarging: int = PictureEnlarging.DEFAULT
var picture_enlarging_shown: bool = PictureEnlarging.shown()
## The "Damage numbers" setting (see the top): on by default.
var damage_numbers: bool = true
## The "Max shots" setting (see the top): the platform's cap by default.
var shot_cap: int = ShotCap.default_cap()
## The "Particles" setting (see the top): the platform's cap by default.
var mote_cap: int = MoteCap.default_cap()
## The "Particle amount" setting (see the top): `MoteDensity.DEFAULT` by default.
var mote_density: float = MoteDensity.DEFAULT
## The "Floor marks" setting (see the top): the platform's default.
var floor_marks: bool = FloorMarks.default_on()
## The "Enemy attack warnings" and "Boss attack warnings" settings (see the top): `TelegraphLanes`' defaults.
var enemy_telegraphs: bool = TelegraphLanes.DEFAULT_ENEMIES
var boss_telegraphs: bool = TelegraphLanes.DEFAULT_BOSSES
## The "Brighter dark halls" setting (see the top): off, so black, by default.
var dark_halls_dim: bool = DarkHallsSetting.DEFAULT_DIM
## The "Pause on big hits" setting (see the top): on by default.
var hit_stop: bool = HitStopSetting.DEFAULT
## The "30 ticks a second" setting (see the top): off by default.
var sim_rate_30: bool = SimRateSetting.DEFAULT
## The "Show FPS" setting (see the top): off by default.
var show_fps: bool = false
## The "Dynamic lighting" setting (once "Spell light"; see the top): the platform's default.
var spell_light: bool = SpellLightSetting.default_on()
## The atmosphere's switches (see the top): their platforms' defaults.
var shadows: bool = ShadowsSetting.default_on()
var fog: bool = FogSetting.default_on()
var ambient_particles: bool = AmbientParticles.default_on()
var environment_interaction: bool = EnvironmentInteraction.default_on()
## The Audio tab's volumes in percent, by `Volume` (see the top): 100% by default.
var volumes: Array[int] = [AmbienceVolume.DEFAULT, AmbienceVolume.DEFAULT, AmbienceVolume.DEFAULT, AmbienceVolume.DEFAULT]
## The "Particles without tails" dev setting (see the top): `TaillessMotes.DEFAULT` by default.
var tailless_motes: int = TaillessMotes.DEFAULT
## The "Simulation thread" setting's saved choice (see the top); the row says when it differs from
## how the game runs (the game's Tick's `threaded`: on only once its thread started).
var sim_thread: bool = SimThreadSetting.DEFAULT
## Whether the "Simulation thread" row is made (the desktop's; a test sets it before the menu is
## ready, as it sets `settings`).
var sim_thread_shown: bool = SimThreadSetting.shown()
## The words after the switch's while it is not the game's (NEXT_START, AFTER_RELOAD on the web; a
## test sets it before the menu is ready).
var sim_thread_later: String = AFTER_RELOAD if OS.has_feature("web") else NEXT_START
## How the run in play stands with its save slot (a `RunKeeper.Standing`), and whether this machine plays the run
## itself, not a guest or a replay; `panels.gd` gives both.
var run_standing: Callable = Callable()
var is_host: Callable = Callable()
## True until it is known whether anybody plays on after a seat was let go.
var _going_home: bool = false
## True from a run's beginning until the hub or the main menu.
var _in_run: bool = false
## The machine's settings file (core/save, shared by every save slot); made when the menu is bound,
## unless a test set its own first.
var settings: SettingsFile = null
## The window service (`core/display`, the `Display` autoload); tests may set their own first.
var display: Node = null

@onready var _title: Label = %Title
@onready var _overline: Label = %Overline
@onready var _rows: VBoxContainer = %Rows
@onready var _resume: Button = _add(Page.MAIN, "Resume", "Resume")
@onready var _settings: Button = _add(Page.MAIN, "Settings", "Settings")
@onready var _online: Button = _add(Page.MAIN, "Online", "Online")
@onready var _leave: Button = _add(Page.MAIN, "LeaveGame", LEAVE_TEXT % 1)
@onready var _leave_waiting: Button = _add(Page.MAIN, "LeaveWaiting", LEAVE_WAITING_TEXT % 1)
@onready var _give_up: Button = _add(Page.MAIN, "GiveUp", "Give up run")
@onready var _main_menu: Button = _add(Page.MAIN, "MainMenu", "Main menu")
@onready var _standing: Label = _add_words("Standing")
## The Give up page: what it costs, and the two answers.
@onready var _give_up_cost: Label = _add_words("GiveUpCost", GIVE_UP_COST)
@onready var _keep_playing: Button = _add(Page.GIVE_UP, "KeepPlaying", "Keep playing")
@onready var _give_up_now: Button = _add(Page.GIVE_UP, "GiveUpNow", "Give up run")
## The Online page: the code others join by, and what to do with it.
@onready var _room: RoomCodeScript = _add_room()
@onready var _new_code: Button = _add(Page.ONLINE, "NewCode", "New code")
@onready var _close_room: Button = _add(Page.ONLINE, "CloseRoom", "Close the room")
## The Settings page: its tabs, the box the tab's rows stand in (clipped as they step in), the rows
## and the hint under them.
@onready var _tabs: MenuTabsScript = _add_tabs()
@onready var _body: Control = _add_body()
@onready var _tab_box: VBoxContainer = _add_tab_box()
@onready var _fullscreen: Button = _add_setting(Tab.GRAPHICS, "Fullscreen", FULLSCREEN_TEXT % "Off")
@onready var _effects_row: Button = _add_setting(Tab.GRAPHICS, "Effects", EFFECTS_TEXT % EffectsSetting.word_of(effects))
@onready var _frame_cap: Button = _add_setting(Tab.GRAPHICS, "FrameCap", FRAME_CAP_TEXT % FrameCap.word_of(frame_cap))
## Null where the row is not shown (`picture_enlarging_shown`).
@onready var _enlarging: Button = _add_setting(Tab.GRAPHICS, "PictureEnlarging", ENLARGING_TEXT % PictureEnlarging.word_of(picture_enlarging)) if picture_enlarging_shown else null
@onready var _light: Button = _add_setting(Tab.GRAPHICS, "SpellLight", LIGHT_TEXT % _word(spell_light))
@onready var _shadows: Button = _add_setting(Tab.GRAPHICS, "Shadows", SHADOWS_TEXT % _word(shadows))
@onready var _fog: Button = _add_setting(Tab.GRAPHICS, "Fog", FOG_TEXT % _word(fog))
@onready var _air: Button = _add_setting(Tab.GRAPHICS, "AmbientParticles", AIR_TEXT % _word(ambient_particles))
@onready var _stirs: Button = _add_setting(Tab.GRAPHICS, "EnvironmentInteraction", STIRS_TEXT % _word(environment_interaction))
@onready var _marks: Button = _add_setting(Tab.GRAPHICS, "FloorMarks", MARKS_TEXT % _word(floor_marks))
@onready var _effects: Button = _add_setting(Tab.PERFORMANCE, "EffectSlots", EFFECT_SLOTS_TEXT % EffectSlots.DEFAULT)
@onready var _effects_bar: HSlider = _add_slider(_effects, EffectSlots.MIN, EffectSlots.MAX, EffectSlots.STEP, effect_slots, EFFECT_SLOTS_TEXT % EffectSlots.MAX)
@onready var _motes: Button = _add_setting(Tab.PERFORMANCE, "MoteCap", MOTE_CAP_TEXT % MoteCap.word_of(mote_cap))
@onready var _motes_bar: HSlider = _add_slider(_motes, 0, MoteCap.STOPS.size() - 1, 1, MoteCap.index_of(mote_cap), MOTE_CAP_TEXT % "Medium")
@onready var _density: Button = _add_setting(Tab.PERFORMANCE, "MoteDensity", MOTE_DENSITY_TEXT % MoteDensity.word_of(mote_density))
@onready var _density_bar: HSlider = _add_slider(_density, 0, MoteDensity.STOPS.size() - 1, 1, MoteDensity.index_of(mote_density), MOTE_DENSITY_TEXT % "Double")
@onready var _tailless: Button = _add_setting(Tab.PERFORMANCE, "TaillessMotes", TAILLESS_TEXT % TaillessMotes.word_of(tailless_motes))
@onready var _tailless_bar: HSlider = _add_slider(_tailless, 0, TaillessMotes.STOPS.size() - 1, 1, TaillessMotes.index_of(tailless_motes), TAILLESS_TEXT % TaillessMotes.STOPS[-1])
@onready var _shots: Button = _add_setting(Tab.PERFORMANCE, "ShotCap", SHOT_CAP_TEXT % shot_cap)
@onready var _shots_bar: HSlider = _add_slider(_shots, 0, ShotCap.STOPS.size() - 1, 1, ShotCap.index_of(shot_cap), SHOT_CAP_TEXT % ShotCap.STOPS[-1])
## Null where the row is not shown (`sim_thread_shown`).
@onready var _sim_thread: Button = _add_setting(Tab.PERFORMANCE, "SimThread", _sim_thread_text()) if sim_thread_shown else null
## The choice rows (switches and lists): a ChoiceRow by row (`_choice`).
var _choice_rows: Dictionary = {}
## Per seat, until the run ends (the owner, 2026-12-16): the Settings tab it was last on (-1: none
## yet, Graphics) and, per tab, the row it was last on there; Settings opens where the seat left it.
var _kept_tab: Array[int] = [-1, -1, -1, -1]
var _kept_rows: Array[Dictionary] = [{}, {}, {}, {}]
## The Audio tab's volume rows and their bars, by `Volume`.
var _volume_bars: Array[HSlider] = []
@onready var _volume_rows: Array[Button] = _add_volumes()
@onready var _shake: Button = _add_setting(Tab.INTERFACE, "ScreenShake", SHAKE_TEXT % "On")
@onready var _flash: Button = _add_setting(Tab.INTERFACE, "ScreenFlash", FLASH_TEXT % "On")
@onready var _split: Button = _add_setting(Tab.INTERFACE, "SplitScreen", SPLIT_TEXT % SplitScreenSetting.word_of(split_screen))
@onready var _text_size: Button = _add_setting(Tab.INTERFACE, "TextSize", TEXT_SIZE_TEXT % TextSize.word_of(text_size))
@onready var _numbers: Button = _add_setting(Tab.INTERFACE, "DamageNumbers", NUMBERS_TEXT % "On")
@onready var _enemy_lanes: Button = _add_setting(Tab.GAMEPLAY, "EnemyTelegraphs", ENEMY_LANES_TEXT % _word(enemy_telegraphs))
@onready var _boss_lanes: Button = _add_setting(Tab.GAMEPLAY, "BossTelegraphs", BOSS_LANES_TEXT % _word(boss_telegraphs))
@onready var _dim_halls: Button = _add_setting(Tab.GAMEPLAY, "DimHalls", DIM_HALLS_TEXT % _word(dark_halls_dim))
@onready var _hit_stop: Button = _add_setting(Tab.GAMEPLAY, "HitStop", HIT_STOP_TEXT % _word(hit_stop))
@onready var _sim_rate: Button = _add_setting(Tab.GAMEPLAY, "SimRate", SIM_RATE_TEXT % _word(sim_rate_30))
@onready var _fps: Button = _add_setting(Tab.INTERFACE, "ShowFps", FPS_TEXT % "Off")
@onready var _ring_style: Button = _add_setting(Tab.INTERFACE, "RingStyle", RING_TEXT % "Every card")
@onready var _put_style: Button = _add_setting(Tab.INTERFACE, "PutStyle", PUT_TEXT % "Push right")
@onready var _reload_style: Button = _add_setting(Tab.INTERFACE, "ReloadStyle", RELOAD_TEXT % "Button")
@onready var _hint_glyph: ActionGlyphScript = _add_hint()


func _ready() -> void:
	# Worked while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Steps only while its height eases (`step_height`).
	set_process(false)
	if display == null:
		display = get_node_or_null(^"/root/Display")
	visible = false
	theme_type_variation = &"GlassCard"
	# The hairline over the prompts follows where the rows put them.
	_rows.sort_children.connect(queue_redraw)
	_make_choices()
	# Its rows measured themselves as they became ready, just before it.
	_fit_widths(false)
	_show_page(Page.MAIN)


func _notification(what: int) -> void:
	# The Text size changed (`UiText.apply`): the rows are laid out again at the new size.
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_fit_widths()
		# The labels and chips measure again after their parent hears it: the height is read again
		# once they have (view only: a deferred call is the HUD's, never the simulation's).
		_ease_height.call_deferred(false)


## Each row's choice, as its cells show it (`RailRow.set_choices`), and how it is read and set (one
## table, `_choice_rows`): the switches Off | On, the lists their words; the sliders have their
## track (`_add_slider`), the main page's rows neither.
func _make_choices() -> void:
	_switch(_light, func() -> bool: return spell_light, _set_light)
	_switch(_shadows, func() -> bool: return shadows, _set_shadows)
	_switch(_fog, func() -> bool: return fog, _set_fog)
	_switch(_air, func() -> bool: return ambient_particles, _set_ambient_particles)
	_switch(_stirs, func() -> bool: return environment_interaction, _set_environment_interaction)
	_switch(_marks, func() -> bool: return floor_marks, _set_floor_marks)
	_switch(_shake, func() -> bool: return screen_shake, _set_shake)
	_switch(_flash, func() -> bool: return screen_flash, _set_flash)
	_switch(_numbers, func() -> bool: return damage_numbers, _set_numbers)
	_switch(_fps, func() -> bool: return show_fps, _set_fps)
	_switch(_enemy_lanes, func() -> bool: return enemy_telegraphs, _set_enemy_telegraphs)
	_switch(_boss_lanes, func() -> bool: return boss_telegraphs, _set_boss_telegraphs)
	_switch(_dim_halls, func() -> bool: return dark_halls_dim, _set_dark_halls_dim)
	_switch(_hit_stop, func() -> bool: return hit_stop, _set_hit_stop)
	_switch(_sim_rate, func() -> bool: return sim_rate_30, _set_sim_rate)
	_switch(_sim_thread, func() -> bool: return sim_thread, _set_sim_thread)
	_switch(_fullscreen, _is_fullscreen, _set_fullscreen)
	_choice(_effects_row, EffectsSetting.WORDS, func() -> int: return effects, _set_effects)
	_choice(_frame_cap, FrameCap.WORDS, func() -> int: return frame_cap, _set_frame_cap)
	if _enlarging != null:
		_choice(_enlarging, PictureEnlarging.WORDS, func() -> int: return picture_enlarging, _set_picture_enlarging)
	_choice(_split, SplitScreenSetting.WORDS, func() -> int: return split_screen, _set_split)
	_choice(_text_size, TextSize.WORDS, func() -> int: return text_size, _set_text_size)
	_choice(_ring_style, RING_WORDS, func() -> int: return ring, _set_ring)
	# The first word is the default, on: "Push right", "Button".
	_choice(_put_style, ["Push right", "Replace"] as Array[String], func() -> int: return 0 if put_push else 1, func(at: int) -> void: _set_put_push(at == 0))
	_choice(_reload_style, ["Button", "Next cast"] as Array[String], func() -> int: return 0 if reload_on_button else 1, func(at: int) -> void: _set_reload_on_button(at == 0))


## A switch row (null: not made): Off | On, read by `is_on`, set by `set_on(on)`.
func _switch(row: Button, is_on: Callable, set_on: Callable) -> void:
	if row != null:
		_choice(row, ON_OFF, func() -> int: return 1 if bool(is_on.call()) else 0, func(at: int) -> void: set_on.call(at == 1))


## A choice row: its cells `words`, the one chosen read by `chosen` (an index of them), one chosen
## by `choose(at)` (shown, saved and sent as that row does).
func _choice(row: Button, words: Array[String], chosen: Callable, choose: Callable) -> void:
	(row as RailRowScript).set_choices(words)
	_choice_rows[row] = ChoiceRow.new(words.size(), chosen, choose)


## Step the choice of `row` (a choice row) by `step`: with `wrap` round from the last to the first
## (A), without it stopping at the ends (left and right, as the cells lie). True when it changed.
func _step_choice(row: Button, step: int, wrap: bool) -> bool:
	var choice: ChoiceRow = _choice_rows[row]
	var at: int = int(choice.chosen.call())
	var next: int = posmod(at + step, choice.count) if wrap else clampi(at + step, 0, choice.count - 1)
	if next == at:
		return false
	choice.choose.call(next)
	return true


## Whether left and right adjust `control` (a choice or a slider row): the prompts show "Adjust"
## (public for tests and screenshots).
func adjusts(control: Control) -> bool:
	return control != null and (_choice_rows.has(control) or (control is RailRowScript and (control as RailRowScript).track() != null))


## Every row of every page as wide as the widest: its longest words either way (a switch's On and
## Off, a list's every word, a slider's longest), so the card keeps its width as a switch flips, the
## tab and the page change. Measured afresh each time, so it follows the Text size.
func _fit_widths(measure_rows: bool = true) -> void:
	# A parent hears a theme change before its children: the tabs and rows measure again first
	# (`measure_rows`; not as it starts, its rows measured as they became ready).
	if measure_rows:
		_tabs.measure()
	var needs: Dictionary = {}
	for row: Button in _controls:
		if measure_rows:
			(row as RailRowScript).measure()
		needs[row] = _width_of(row, [str(row.get_meta(BASE_TEXT_META, "")), str(row.get_meta(LONGEST_META, ""))])
	var switches: Dictionary = {
		_fullscreen: FULLSCREEN_TEXT, _light: LIGHT_TEXT, _shadows: SHADOWS_TEXT, _fog: FOG_TEXT,
		_air: AIR_TEXT, _stirs: STIRS_TEXT, _marks: MARKS_TEXT, _shake: SHAKE_TEXT,
		_flash: FLASH_TEXT, _numbers: NUMBERS_TEXT, _fps: FPS_TEXT,
		_enemy_lanes: ENEMY_LANES_TEXT, _boss_lanes: BOSS_LANES_TEXT, _dim_halls: DIM_HALLS_TEXT, _hit_stop: HIT_STOP_TEXT,
		_sim_rate: SIM_RATE_TEXT,
	}
	for row: Button in switches:
		needs[row] = maxf(needs[row], _width_of(row, _worded(switches[row], ON_OFF)))
	if _sim_thread != null:
		needs[_sim_thread] = maxf(needs[_sim_thread], _width_of(_sim_thread, _worded(SIM_THREAD_TEXT, ["On" + sim_thread_later, "Off" + sim_thread_later, "On" + WOULD_NOT_START])))
	needs[_ring_style] = maxf(needs[_ring_style], _width_of(_ring_style, _worded(RING_TEXT, RING_WORDS)))
	needs[_put_style] = maxf(needs[_put_style], _width_of(_put_style, _worded(PUT_TEXT, ["Push right", "Replace"])))
	needs[_reload_style] = maxf(needs[_reload_style], _width_of(_reload_style, _worded(RELOAD_TEXT, ["Button", "Next cast"])))
	needs[_split] = maxf(needs[_split], _width_of(_split, _worded(SPLIT_TEXT, SplitScreenSetting.WORDS)))
	needs[_text_size] = maxf(needs[_text_size], _width_of(_text_size, _worded(TEXT_SIZE_TEXT, TextSize.WORDS)))
	needs[_effects_row] = maxf(needs[_effects_row], _width_of(_effects_row, _worded(EFFECTS_TEXT, EffectsSetting.every_word())))
	needs[_frame_cap] = maxf(needs[_frame_cap], _width_of(_frame_cap, _worded(FRAME_CAP_TEXT, FrameCap.WORDS)))
	if _enlarging != null:
		needs[_enlarging] = maxf(needs[_enlarging], _width_of(_enlarging, _worded(ENLARGING_TEXT, PictureEnlarging.WORDS)))
	# One width for every page, so the card keeps it as the page changes.
	var widest: float = _tabs.get_combined_minimum_size().x - 2.0 * ROW_SHIFT
	for row: Button in _controls:
		widest = maxf(widest, needs[row])
	# An even width, so the card centred in the view stands on whole pixels.
	widest = ceilf(widest / 2.0) * 2.0
	for row: Button in _controls:
		row.custom_minimum_size.x = widest
	# The main page's rows (centred) stand where the Settings rows do, in a card as wide.
	_rows.custom_minimum_size.x = widest + 2.0 * ROW_SHIFT
	_fit_body()


## The box the Settings rows stand in as wide as they are and as tall as the tallest tab, so the
## panel keeps its size whichever tab shows.
func _fit_body() -> void:
	var gap: float = float(_tab_box.get_theme_constant(&"separation"))
	var tallest: float = 0.0
	var wide: float = 0.0
	for on_tab: int in _tab_rows:
		var tall: float = 0.0
		for row: Button in _tab_rows[on_tab]:
			var least: Vector2 = row.get_combined_minimum_size()
			tall += least.y + (gap if tall > 0.0 else 0.0)
			wide = maxf(wide, least.x)
		tallest = maxf(tallest, tall)
	_body.custom_minimum_size = Vector2(wide + 2.0 * ROW_SHIFT, tallest)
	_body_full = tallest
	_tab_box.size = Vector2(wide, tallest)
	_on_slide_stepped(0.0)
	_ease_height(false)


## `format` with each of `words`.
static func _worded(format: String, words: Array) -> Array[String]:
	var texts: Array[String] = []
	for word: Variant in words:
		texts.append(format % word)
	return texts


## How wide `row` must be for the longest of `texts` (`RailRow.width_for`).
func _width_of(row: Button, texts: Array[String]) -> float:
	return (row as RailRowScript).width_for(texts)


## Connect to the event bus, the focus service and the input manager the glyphs follow (null: the
## "PlayerInput" autoload) (called once by `panels.gd`).
func bind(events: EventsScript, ui_focus: UIFocusScript, input: InputManagerScript = null) -> void:
	_events = events
	_ui_focus = ui_focus
	_input = input
	_tabs.bind(input)
	_room.bind(events, input)
	_hint_glyph.bind(input)
	_accept_glyph.bind(input)
	_adjust_glyph.bind(input)
	if settings == null:
		settings = SettingsFile.new()
	_load_shake()
	_load_flash()
	_load_split()
	_load_text_size()
	if _events != null:
		ViewLater.hear(_events.effects_row_changed, _on_effects_row_changed)
		ViewLater.hear(_events.run_started, _on_run_started)
		ViewLater.hear(_events.run_ended, _on_run_ended)
		ViewLater.hear(_events.run_begun, _on_run_begun)
		ViewLater.hear(_events.run_restored, func(run_id: StringName, _room_id: StringName) -> void: _on_run_begun(run_id, 0))
		ViewLater.hear(_events.run_outcome_decided, _on_run_outcome_decided)
		ViewLater.hear(_events.ending_opened, _on_ending_opened)
		ViewLater.hear(_events.hub_changed, _on_hub_changed)
		ViewLater.hear(_events.main_menu_requested, _on_main_menu_requested)
		ViewLater.hear(_events.seat_leave_requested, _on_seat_leave_requested)
	_load_effects()
	_load_frame_cap()
	_load_picture_enlarging()
	_load_numbers()
	_load_shot_cap()
	_load_mote_cap()
	_load_mote_density()
	_load_floor_marks()
	_load_telegraphs()
	_load_dark_halls()
	_load_hit_stop()
	_load_sim_rate()
	_load_light()
	_load_atmosphere()
	_load_volumes()
	_load_tailless_motes()
	_load_sim_thread()
	_load_fps()
	if _ui_focus != null:
		_ui_focus.closed.connect(_on_closed)
		_ui_focus.activated.connect(_on_activated)
		_ui_focus.cancelled.connect(_on_cancelled)
		_ui_focus.focus_changed.connect(_on_focus_changed)
		_ui_focus.paged.connect(_on_paged)


func is_open() -> bool:
	return owner_player >= 0


## Open the menu for `player` on its main page and pause the game. False when it is open
## already, or the player has no device.
func open_menu(player: int) -> bool:
	if is_open() or _ui_focus == null or player < 0 or player >= PLAYER_COUNT:
		return false
	# Close the player's builder first: its `closed` would hide this node if it came during open.
	_ui_focus.close(player)
	owner_player = player
	queue_redraw()
	_tabs.show_for(player)
	_hint_glyph.show_action(player, &"back")
	_accept_glyph.show_action(player, &"accept")
	_adjust_glyph.show_action(player, InputGlyphsScript.DPAD_MOVE)
	_show_page(Page.MAIN)
	visible = true
	if not _ui_focus.open(player, _controls):
		owner_player = -1
		visible = false
		return false
	# Left and right adjust a Settings row and stay on a main page row; up and down move as usual.
	_ui_focus.set_navigator(player, _navigate)
	_set_paused(true)
	_focus_first()
	return true


## Close the menu if it is open; the game goes on.
func close_menu() -> bool:
	if not is_open() or _ui_focus == null:
		return false
	return _ui_focus.close(owner_player)


## The button of a page by its node name (for tests and screenshots), or null.
func button(button_name: String) -> Button:
	return _by_name.get(button_name) as Button


## The page `control` (a button) is on (MAIN for none).
func page_of(control: Control) -> Page:
	for on_page: int in _pages:
		if (_pages[on_page] as Array).has(control):
			return on_page as Page
	return Page.MAIN


## The Settings tab `control` (a button) is on, or -1 for a button on no tab.
func tab_of(control: Control) -> int:
	for on_tab: int in _tab_rows:
		if (_tab_rows[on_tab] as Array).has(control):
			return on_tab
	return -1


## The Settings page's tab row (for tests and screenshots).
func tabs() -> MenuTabsScript:
	return _tabs


## The box the Settings rows stand in (for tests and screenshots).
func tab_body() -> Control:
	return _body


## The `back` glyph of the prompts under the rows (for tests and screenshots).
func hint_glyph() -> ActionGlyphScript:
	return _hint_glyph


## The `accept` glyph of the prompts under the rows (for tests and screenshots).
func accept_glyph() -> ActionGlyphScript:
	return _accept_glyph


## The row focused now (null: none; for tests and screenshots).
func focused_row() -> Button:
	return _focused as Button


## "On" or "Off".
static func _word(on: bool) -> String:
	return "On" if on else "Off"


## The buttons of the page shown (on Settings, of the tab shown), in order.
func shown_buttons() -> Array[Button]:
	var shown: Array[Button] = []
	var rows: Array = _tab_rows[tab] if page == Page.SETTINGS else _pages[page]
	for control: Button in rows:
		if control.visible:
			shown.append(control)
	return shown


func _add(on_page: Page, node_name: String, text: String, parent: Control = null) -> Button:
	# A flat row on the glass (`RailRow`): its words and its value drawn in code, the focused one
	# ringed in gold.
	var made := RailRowScript.new()
	made.name = node_name
	made.set_meta(BASE_TEXT_META, text)
	made.show_words(text)
	if on_page != Page.SETTINGS:
		made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	(parent if parent != null else _rows).add_child(made)
	_controls.append(made)
	_by_name[node_name] = made
	if not _pages.has(on_page):
		_pages[on_page] = []
	(_pages[on_page] as Array).append(made)
	return made


## Words on a page of its own, in the middle, that take no focus (hidden until `_show_page` shows them).
func _add_words(node_name: String, words: String = "") -> Label:
	var made := Label.new()
	made.name = node_name
	made.text = words
	made.theme_type_variation = &"MenuPrompt"
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(made)
	return made


func _add_room() -> RoomCodeScript:
	var made := RoomCodeScript.new(RoomCodeScript.Lay.TALL)
	made.name = "Room"
	made.state_changed.connect(_on_room_changed)
	_rows.add_child(made)
	return made


## A row of the Settings page, on tab `on_tab`.
func _add_setting(on_tab: Tab, node_name: String, text: String) -> Button:
	var made: Button = _add(Page.SETTINGS, node_name, text, _tab_box)
	if not _tab_rows.has(on_tab):
		_tab_rows[on_tab] = []
	(_tab_rows[on_tab] as Array).append(made)
	return made


## The Settings page's tab row, under the title.
func _add_tabs() -> MenuTabsScript:
	var made := MenuTabsScript.new()
	made.name = "Tabs"
	made.set_tabs(TAB_NAMES)
	made.slide_stepped.connect(_on_slide_stepped)
	_rows.add_child(made)
	return made


## The box the Settings rows stand in, ROW_SHIFT wider than them on each side (clipped to it).
func _add_body() -> Control:
	var made := Control.new()
	made.name = "TabBody"
	made.clip_contents = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(made)
	return made


## The rows of the Settings tabs, a column placed by hand in the box (so it can step in).
func _add_tab_box() -> VBoxContainer:
	var made := VBoxContainer.new()
	made.name = "TabRows"
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The rows touch: each has its own room round its words.
	made.add_theme_constant_override(&"separation", 0)
	_body.add_child(made)
	return made


## The prompts under the rows, flat chips along the bottom: the `accept` glyph and its words, the
## d-pad and "Adjust" (only while the focused row adjusts), the `back` glyph and its words
## (ACCEPT_HINTS, BACK_HINTS). Returns the `back` glyph.
func _add_hint() -> ActionGlyphScript:
	_hint_row = HBoxContainer.new()
	_hint_row.name = "Hint"
	_hint_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_row.add_theme_constant_override(&"separation", HINTS_GAP)
	_accept_glyph = ActionGlyphScript.new()
	_accept_words = _add_prompt("Accept", _accept_glyph)
	_adjust_glyph = ActionGlyphScript.new()
	_adjust_words = _add_prompt("Adjust", _adjust_glyph)
	_adjust_words.text = ADJUST_HINT
	var glyph := ActionGlyphScript.new()
	_back_words = _add_prompt("Back", glyph)
	_spacer = Control.new()
	_spacer.name = "HeightRoom"
	_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(_spacer)
	_rows.add_child(_hint_row)
	return glyph


## One prompt of the row: `glyph` as a slim chip and its words in the theme's `MenuPrompt` (the thin
## face's body role, muted). Returns the words.
func _add_prompt(node_name: String, glyph: ActionGlyphScript) -> Label:
	var pair := HBoxContainer.new()
	pair.name = node_name
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_theme_constant_override(&"separation", HINT_GAP)
	glyph.name = node_name + "Glyph"
	glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pair.add_child(glyph)
	var words := Label.new()
	words.name = node_name + "Words"
	words.theme_type_variation = &"MenuPrompt"
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pair.add_child(words)
	_hint_row.add_child(pair)
	return words


## A slider in `row` (`RailRow.add_track`: its value's word and a flat track at its right), for
## show only: the menu works it (see the top). `longest_text` is the row's longest words, which the
## row is made wide enough for (`_fit_widths`).
func _add_slider(row: Button, low: int, high: int, step: int, value: int, longest_text: String) -> HSlider:
	row.set_meta(LONGEST_META, longest_text)
	return (row as RailRowScript).add_track(low, high, step, value) as HSlider


## The menu's navigator for UIFocus: left and right adjust the row and keep the focus there (a
## slider a step, a switch or a list a choice back or forward, stopping at its ends; held, they
## repeat by UIFocus's beat, quickening), with the move's rumble when it changed (UIFocus sends
## none: the focus stays; at an end nothing moves and nothing is felt). On a main page row they do
## nothing (it is a list down the page). Up and down go on as usual (null).
func _navigate(control: Control, direction: Vector2i) -> Control:
	if control == null or direction.x == 0:
		return null
	var words: String = str(control.get_meta(BASE_TEXT_META, ""))
	if _choice_rows.has(control):
		_step_choice(control as Button, direction.x, false)
	else:
		_step_slider(control, direction)
	if str(control.get_meta(BASE_TEXT_META, "")) != words:
		UiHaptics.pulse(_input, owner_player, UiHaptics.POINT)
	return control


## Left and right on a slider step it; the slider, or null when `control` is none or the move is up
## or down.
func _step_slider(control: Control, direction: Vector2i) -> Control:
	if control == _effects and direction.x != 0:
		_set_effect_slots(effect_slots + direction.x * EffectSlots.STEP)
		return _effects
	if control == _motes and direction.x != 0:
		var stop: int = clampi(MoteCap.index_of(mote_cap) + direction.x, 0, MoteCap.STOPS.size() - 1)
		_set_mote_cap(MoteCap.STOPS[stop])
		return _motes
	if control == _density and direction.x != 0:
		var step: int = clampi(MoteDensity.index_of(mote_density) + direction.x, 0, MoteDensity.STOPS.size() - 1)
		_set_mote_density(MoteDensity.STOPS[step])
		return _density
	if control == _tailless and direction.x != 0:
		var pick: int = clampi(TaillessMotes.index_of(tailless_motes) + direction.x, 0, TaillessMotes.STOPS.size() - 1)
		_set_tailless_motes(TaillessMotes.STOPS[pick])
		return _tailless
	var volume_at: int = _volume_rows.find(control)
	if volume_at >= 0 and direction.x != 0:
		_set_volume(volume_at, volumes[volume_at] + direction.x * AmbienceVolume.STEP)
		return control
	if control == _shots and direction.x != 0:
		var at: int = clampi(ShotCap.index_of(shot_cap) + direction.x, 0, ShotCap.STOPS.size() - 1)
		_set_shot_cap(ShotCap.STOPS[at])
		return _shots
	return null


## Move the slider to `slots` (inside its range), show it and tell feel.
func _set_effect_slots(slots: int) -> void:
	var next: int = clampi(slots, EffectSlots.MIN, EffectSlots.MAX)
	if next == effect_slots:
		return
	effect_slots = next
	_effects.set_meta(BASE_TEXT_META, EFFECT_SLOTS_TEXT % effect_slots)
	_effects_bar.value = effect_slots
	_mark_focus()
	if _events != null:
		_events.effect_slots_changed.emit(effect_slots)


func _show_page(next: Page) -> void:
	page = next
	_title.text = TITLES[next]
	_overline.text = OVERLINE
	_overline.visible = next == Page.SETTINGS
	_accept_words.text = ACCEPT_HINTS[next]
	_back_words.text = BACK_HINTS[next]
	for on_page: int in _pages:
		for control: Button in _pages[on_page]:
			control.visible = on_page == next and (on_page != Page.SETTINGS or tab_of(control) == tab)
	for settings_part: Control in [_tabs, _body]:
		settings_part.visible = next == Page.SETTINGS
	if next == Page.SETTINGS:
		# How the game runs is the Tick's, decided after the menu was made.
		_show_sim_thread()
	_show_run(next)
	_leave_waiting.visible = next == Page.MAIN and _waiting_seats != 0
	_leave_waiting.set_meta(BASE_TEXT_META, LEAVE_WAITING_TEXT % (waiting_seat() + 1))
	_mark_focus()
	_ease_height(true)


## What the page `next` says of the run in play.
func _show_run(next: Page) -> void:
	var host: bool = not is_host.is_valid() or bool(is_host.call())
	_give_up.visible = next == Page.MAIN and _in_run and host
	var standing: int = int(run_standing.call()) if _in_run and run_standing.is_valid() else int(RunKeeperScript.Standing.NONE)
	_standing.text = STANDING_WORDS[standing]
	_standing.visible = next == Page.MAIN and _standing.text != ""
	_give_up_cost.visible = next == Page.GIVE_UP
	# Another machine's game is not this one's to open.
	_online.visible = next == Page.MAIN and host
	_room.visible = next == Page.ONLINE
	_close_room.visible = next == Page.ONLINE and _room.is_open()
	# One alone has Main menu: "Leave game" would read as the way to stop for today (the run is kept there).
	_leave.visible = next == Page.MAIN and _players_here() > 1
	_leave.set_meta(BASE_TEXT_META, (LEAVE_KEPT_TEXT if _in_run else LEAVE_TEXT) % (maxi(owner_player, 0) + 1))


## The room stands otherwise now (net's word): its page follows.
func _on_room_changed() -> void:
	if page == Page.ONLINE:
		refresh()


## How many play on this machine (online, not those on another's).
func _players_here() -> int:
	return _input.own_joined_count() if _input != null else 0


## The card's height eased (Smooth) to what the page shown needs, from the height drawn now
## (`smooth`, while open), or put there at once (closed, or laid out again for the text size). The
## rows change at once; the card's edge moves over HEIGHT_SECONDS, eased out, by whole layout pixels:
## growing, the Settings rows' box is clipped until there is room; shrinking, room is kept over the
## prompts until it is gone.
func _ease_height(smooth: bool) -> void:
	if _spacer == null:
		return
	_spacer.custom_minimum_size.y = 0.0
	_body.custom_minimum_size.y = _body_full
	_room.custom_minimum_size.y = _room.full_size().y
	var target: float = get_combined_minimum_size().y
	if smooth and _height_t < 1.0 and target == _height_to:
		# Already on its way there (a tab paged mid-ease): it goes on as it was.
		_show_height(_shown_height)
		return
	_height_to = target
	# The main page can only keep room, never clip: a taller main page is shown at once.
	var can_ease: bool = smooth and is_open() and _shown_height > 0.0 and (page == Page.SETTINGS or page == Page.ONLINE or _shown_height >= _height_to)
	if can_ease and _shown_height != _height_to:
		_height_from = _shown_height
		_height_t = 0.0
		set_process(true)
	else:
		_height_from = _height_to
		_height_t = 1.0
	_show_height(_height_from if _height_t < 1.0 else _height_to)


## Draw the card `shown` high: room over the prompts where the page needs less, the Settings rows'
## box clipped where it needs more.
func _show_height(shown: float) -> void:
	_shown_height = shown
	var short: float = _height_to - shown
	_spacer.custom_minimum_size.y = maxf(0.0, -short)
	_body.custom_minimum_size.y = maxf(0.0, _body_full - maxf(0.0, short))
	_room.custom_minimum_size.y = maxf(0.0, _room.full_size().y - maxf(0.0, short))


## Move the card's height on by `delta` seconds (`_process` calls it; tests call it directly).
func step_height(delta: float) -> void:
	if _height_t >= 1.0:
		set_process(false)
		return
	_height_t = minf(1.0, _height_t + minf(delta, HEIGHT_MAX_STEP) / HEIGHT_SECONDS)
	var left: float = 1.0 - _height_t
	_show_height(roundf(lerpf(_height_from, _height_to, 1.0 - left * left * left)))
	if _height_t >= 1.0:
		set_process(false)


## Whether the card's height is still easing to its page's.
func is_resizing() -> bool:
	return _height_t < 1.0


func _process(delta: float) -> void:
	step_height(delta)


## Show the Settings page on tab `next`, the row its player was last on there focused (`_kept_rows`),
## or its first row that is not greyed. `side` is the way the player paged (+1 to the next tab, -1 to
## the previous): the tabs' box slides and the rows step in from the side it goes toward (on a wrap,
## the far end); 0 shows it at once (Settings opening).
func _show_tab(next: Tab, side: int = 0) -> void:
	tab = next
	_tabs.select(next)
	# The way the box goes (on a wrap, the other way from the paging), so rows and box agree.
	_shift_side = float(_tabs.travel_side())
	if side == 0:
		_tabs.snap()
	else:
		_on_slide_stepped(_tabs.remaining())
	_show_page(Page.SETTINGS)
	if next == Tab.GRAPHICS:
		_show_fullscreen()
	# Read before the first row takes the focus (and is kept in its place).
	var kept: Button = _kept_rows[owner_player].get(next) as Button if is_open() else null
	_focus_first()
	if is_open():
		_kept_tab[owner_player] = next
		if kept != null and _ui_focus.focus(owner_player, kept):
			_focused = _ui_focus.focused(owner_player)
			_mark_focus()


## Settings opened: on the tab and the row the seat was last on (Graphics the first time).
func _open_settings() -> void:
	var kept: int = _kept_tab[owner_player]
	var at: int = kept if kept >= 0 else int(Tab.GRAPHICS)
	_show_tab(at as Tab)


## Forget every seat's place in Settings (a run's start and end: the owner, 2026-12-16; public for
## tests).
func forget_places() -> void:
	for seat in PLAYER_COUNT:
		_kept_tab[seat] = -1
		_kept_rows[seat].clear()


func _on_run_started(_player_count: int) -> void:
	forget_places()


func _on_run_ended(_victory: bool) -> void:
	forget_places()
	_in_run = false


func _on_run_begun(_run_id: StringName, _players: int) -> void:
	_in_run = true


## Won or lost already: nothing to save or give up any more.
func _on_run_outcome_decided(_victory: bool) -> void:
	_leave_run()


## The last boss fell: the run is as good as won (Main menu counts it so), though what lies there may still be taken.
func _on_ending_opened(_seat: int, _fell_at: Vector2, _ticks: int, _fresh: bool, _farewell: bool) -> void:
	_leave_run()


## There is no run any more to give up or to go on with; a menu open shows it.
func _leave_run() -> void:
	_in_run = false
	if is_open():
		if page == Page.GIVE_UP:
			_go(Page.MAIN)
		else:
			refresh()


## The last player here was let go (its gamepad gone, or one who still chose a wizard): the machine goes to the
## main menu, and the run stays saved (the owner, 2026-12-30: it can be left and come back to). Asked once
## the input layer has let the seat go, whoever hears the request first.
func _on_seat_leave_requested(player: int) -> void:
	if not _going_home:
		_going_home = true
		_go_home_if_empty.call_deferred(player)


func _go_home_if_empty(player: int) -> void:
	_going_home = false
	refresh()
	if _input != null and _players_here() == 0:
		_events.main_menu_requested.emit(player)


## The page open laid out again: who plays or what the run is changed under it.
func refresh() -> void:
	if not is_open():
		return
	_show_page(page)
	if _focused != null and not _focused.visible:
		_focus_first()


func _on_hub_changed(in_hub: bool) -> void:
	if in_hub:
		_in_run = false


func _on_main_menu_requested(_player: int) -> void:
	_in_run = false


## The rows follow the tabs' box: `left` of the slide to go (eased, 1 to 0), by whole pixels.
func _on_slide_stepped(left: float) -> void:
	_tab_box.position = Vector2(ROW_SHIFT + roundf(_shift_side * ROW_SHIFT * left), 0.0)


## LB or RB on the Settings page: the previous or the next tab, round from the ends.
func _on_paged(player: int, step: int) -> void:
	if player != owner_player or page != Page.SETTINGS or step == 0:
		return
	UiHaptics.pulse(_input, owner_player, UiHaptics.POINT)
	_show_tab(posmod(tab + signi(step), Tab.size()) as Tab, signi(step))


## Show the page `next` with its first row focused, or `focused` when given (a row of it).
func _go(next: Page, focused: Button = null) -> void:
	_show_page(next)
	_focus_first()
	if focused != null and _ui_focus != null and is_open():
		_ui_focus.focus(owner_player, focused)
		_focused = _ui_focus.focused(owner_player)
		_mark_focus()


func _focus_first() -> void:
	if _ui_focus == null or not is_open():
		return
	for row: Button in shown_buttons():
		if not row.disabled and _ui_focus.focus(owner_player, row):
			break
	_focused = _ui_focus.focused(owner_player)
	_mark_focus()


func _mark_focus() -> void:
	for control in _controls:
		var shown := control as RailRowScript
		shown.show_words(str(shown.get_meta(BASE_TEXT_META, "")))
		shown.set_focused(shown == _focused)
	if _adjust_words != null:
		# With the page's prompts: they change with the row focused, as the page's words do.
		_adjust_words.get_parent().visible = adjusts(_focused)


## Open or close the game's pause. Offline the game stops for everyone by the command
## `pause_requested` (the simulation's own stop, Coop's). While a replay file plays, a live command
## would change what it replays, so the menu only stands the picture still (the tree's pause, which
## runs no tick: core/sim/tick.gd) and the replay waits. Online (a live replay) the command goes to
## the host as the seat's, and stops both machines when it comes back.
func _set_paused(on: bool) -> void:
	if not is_inside_tree():
		return
	var frames: FramesScript = get_node_or_null(^"/root/Frames") as FramesScript
	var seat: int = owner_player if owner_player >= 0 else _closing_player
	if frames != null and not frames.hears_commands(seat):
		var tick: Node = get_node_or_null(^"/root/Tick")
		if tick != null:
			# (It may hold the tree still itself, a run's world half made.)
			tick.call(&"pause_tree", on)
		else:
			get_tree().paused = on
	elif _events != null:
		_events.pause_requested.emit(seat, 1 if on else 0)


## The seats of this machine whose gamepad is unplugged (a bit each; `panels.gd` tells): while any
## waits, the main page offers to let the lowest leave. If the row focused goes, the first is.
func set_waiting_seats(seats: int) -> void:
	if seats == _waiting_seats:
		return
	_waiting_seats = seats
	_show_page(page)
	if is_open() and _focused != null and not _focused.visible:
		_focus_first()


## The lowest seat waiting for its gamepad (the one "Leave game: P2" lets go), or -1.
func waiting_seat() -> int:
	for seat in PLAYER_COUNT:
		if _waiting_seats & (1 << seat) != 0:
			return seat
	return -1


## Over the theme's `GlassCard` fill: the glass's light edge, its shadow and its gold accent stretch
## (`HudArt.glass`), a hairline over the prompts, and at the top right the owner's seat mark with its
## pips in the seat's colour (`HudArt.seat_mark`): whose menu it is, by its pips as well as its colour.
func _draw() -> void:
	HudArt.glass(self, Rect2(Vector2.ZERO, size), 0.0, 0, HudArt.GOLD)
	if _hint_row != null and _hint_row.visible:
		var rule_y: float = _rows.position.y + _hint_row.position.y - floorf(_rows.get_theme_constant(&"separation") / 2.0) - HudArt.A
		HudArt.hairline(self, Vector2(_rows.position.x, rule_y), _rows.size.x, HudArt.EDGE_SIDE)
	if owner_player >= 0:
		var pips: float = HudArt.PIP_GAP + HudArt.PIP_STEP * owner_player + HudArt.PIP
		var corner := Vector2(size.x - MARK_INSET.x - HudArt.MARK_ARM - pips, MARK_INSET.y)
		HudArt.seat_mark(self, corner, Vector2.ONE, owner_player, HudArt.player_ramp(owner_player)[HudArt.LIGHT])


func _on_closed(player: int) -> void:
	if player != owner_player:
		return
	owner_player = -1
	_focused = null
	visible = false
	_show_page(Page.MAIN)
	_closing_player = player
	_set_paused(false)
	closed_menu.emit(player)


func _on_focus_changed(player: int, control: Control) -> void:
	if player == owner_player:
		_focused = control
		_mark_focus()
		var on_tab: int = tab_of(control)
		if on_tab >= 0:
			_kept_rows[player][on_tab] = control


func _on_activated(player: int, control: Control) -> void:
	if player != owner_player:
		return
	# Every row does something on `accept` (sound plan AU8; `UiSounds`).
	UiSounds.send(_events, UiSounds.CHOOSE)
	if control == _resume:
		close_menu()
	elif control == _settings:
		_open_settings()
	elif control == _leave:
		# Closed first, so the game is let go before the seat leaves it.
		close_menu()
		if _events != null:
			_events.seat_leave_requested.emit(player)
	elif control == _leave_waiting:
		var seat: int = waiting_seat()
		if _events != null and seat >= 0:
			# Gone from the row at once, so a second press never asks again before co-op says so.
			set_waiting_seats(_waiting_seats & ~(1 << seat))
			_events.seat_leave_requested.emit(seat)
	elif control == _give_up:
		_go(Page.GIVE_UP)
	elif control == _online:
		_go(Page.ONLINE)
		_room.show_at_once()
		if _events != null and not _room.is_open():
			_events.online_open_requested.emit(player)
	elif control == _new_code:
		if _events != null:
			_events.online_code_requested.emit(player)
	elif control == _close_room:
		_go(Page.MAIN, _online)
		if _events != null:
			_events.online_close_requested.emit(player)
	elif control == _keep_playing:
		_go(Page.MAIN, _give_up)
	elif control == _give_up_now:
		# Closed first, so the game is let go before the run ends.
		close_menu()
		if _events != null:
			_events.run_give_up_requested.emit(player)
	elif control == _main_menu:
		# Closed first, so the game is let go before this machine leaves it.
		close_menu()
		if _events != null:
			_events.main_menu_requested.emit(player)
	elif _choice_rows.has(control):
		# A switch flips, a list steps to its next choice, round from the last.
		_step_choice(control as Button, 1, true)
	elif control == _effects:
		_set_effect_slots(EffectSlots.MIN if effect_slots >= EffectSlots.MAX else effect_slots + EffectSlots.STEP)
	elif control == _motes:
		_set_mote_cap(MoteCap.STOPS[(MoteCap.index_of(mote_cap) + 1) % MoteCap.STOPS.size()])
	elif control == _density:
		_set_mote_density(MoteDensity.STOPS[(MoteDensity.index_of(mote_density) + 1) % MoteDensity.STOPS.size()])
	elif control == _shots:
		_set_shot_cap(ShotCap.STOPS[(ShotCap.index_of(shot_cap) + 1) % ShotCap.STOPS.size()])
	elif _volume_rows.has(control):
		var at: int = _volume_rows.find(control)
		_set_volume(at, AmbienceVolume.MIN if volumes[at] >= AmbienceVolume.MAX else volumes[at] + AmbienceVolume.STEP)
	elif control == _tailless:
		_set_tailless_motes(TaillessMotes.STOPS[(TaillessMotes.index_of(tailless_motes) + 1) % TaillessMotes.STOPS.size()])


## `back` goes up a page; on the main page it resumes.
func _on_cancelled(player: int) -> void:
	if player != owner_player:
		return
	match page:
		Page.MAIN:
			close_menu()
		Page.SETTINGS:
			# Up to the main page on its Settings row (no Back row: `back` is the way up).
			_go(Page.MAIN, _settings)
		Page.GIVE_UP:
			_go(Page.MAIN, _give_up)
		Page.ONLINE:
			_go(Page.MAIN, _online)


## Read the saved choice and show it; feel is told only when it is off (on is feel's own default).
func _load_shake() -> void:
	screen_shake = bool(settings.get_setting(SHAKE_SETTING, true))
	_shake.set_meta(BASE_TEXT_META, SHAKE_TEXT % ("On" if screen_shake else "Off"))
	_mark_focus()
	if not screen_shake and _events != null:
		_events.screen_shake_changed.emit(false)


## Read the saved "Flashes" choice and show it; feel is told only when it is off (on is feel's own
## default).
func _load_flash() -> void:
	screen_flash = bool(settings.get_setting(FLASH_SETTING, true))
	_flash.set_meta(BASE_TEXT_META, FLASH_TEXT % ("On" if screen_flash else "Off"))
	_mark_focus()
	if not screen_flash and _events != null:
		_events.screen_flash_changed.emit(false)


## Read the saved "Split screen" mode and show it; feel is told only when it is not the default
## (the default is feel's own).
func _load_split() -> void:
	split_screen = SplitScreenSetting.snap(int(settings.get_setting(SplitScreenSetting.KEY, SplitScreenSetting.DEFAULT)))
	_split.set_meta(BASE_TEXT_META, SPLIT_TEXT % SplitScreenSetting.word_of(split_screen))
	_mark_focus()
	if split_screen != SplitScreenSetting.DEFAULT and _events != null:
		_events.split_screen_changed.emit(split_screen)


## Read the saved "Text size" and show it; core/display is told only when it is not the default
## (the default is its own).
func _load_text_size() -> void:
	text_size = TextSize.snap(int(settings.get_setting(TextSize.KEY, TextSize.DEFAULT)))
	_text_size.set_meta(BASE_TEXT_META, TEXT_SIZE_TEXT % TextSize.word_of(text_size))
	_mark_focus()
	if text_size != TextSize.DEFAULT and _events != null:
		_events.text_size_changed.emit(text_size)


## The "Text size" set to `size`: shown, saved and sent.
func _set_text_size(size: int) -> void:
	text_size = TextSize.snap(size)
	_text_size.set_meta(BASE_TEXT_META, TEXT_SIZE_TEXT % TextSize.word_of(text_size))
	_mark_focus()
	settings.set_setting(TextSize.KEY, text_size)
	if _events != null:
		_events.text_size_changed.emit(text_size)


## Read the saved "Effects" mode and show it; feel is told always (it draws the high row until told,
## while the menu's default is Auto).
func _load_effects() -> void:
	effects = EffectsSetting.snap(int(settings.get_setting(EffectsSetting.KEY, EffectsSetting.DEFAULT)))
	_show_effects()
	if _events != null:
		_events.effects_changed.emit(effects)


## The "Effects" mode set to `mode`: shown, saved and sent.
func _set_effects(mode: int) -> void:
	effects = EffectsSetting.snap(mode)
	_show_effects()
	settings.set_setting(EffectsSetting.KEY, effects)
	if _events != null:
		_events.effects_changed.emit(effects)


## Read the saved "Frame rate" and show it (core/display applied it as the game started).
func _load_frame_cap() -> void:
	frame_cap = FrameCap.saved(settings, OS.has_feature("web"))
	_show_frame_cap()


## The "Frame rate" set to `mode`: shown, saved and sent.
func _set_frame_cap(mode: int) -> void:
	frame_cap = FrameCap.snap(mode, FrameCap.default_here())
	_show_frame_cap()
	settings.set_setting(FrameCap.KEY, frame_cap)
	if _events != null:
		_events.frame_cap_changed.emit(frame_cap)


func _show_frame_cap() -> void:
	_frame_cap.set_meta(BASE_TEXT_META, FRAME_CAP_TEXT % FrameCap.word_of(frame_cap))
	_mark_focus()


## Read the saved "Picture enlarged by" and show it (core/display applied it as the game started).
func _load_picture_enlarging() -> void:
	picture_enlarging = PictureEnlarging.saved(settings)
	_show_picture_enlarging()


## "Picture enlarged by" set to `mode`: shown, saved and sent.
func _set_picture_enlarging(mode: int) -> void:
	picture_enlarging = PictureEnlarging.snap(mode)
	_show_picture_enlarging()
	settings.set_setting(PictureEnlarging.KEY, picture_enlarging)
	if _events != null:
		_events.picture_enlarging_changed.emit(picture_enlarging)


func _show_picture_enlarging() -> void:
	if _enlarging == null:
		return
	_enlarging.set_meta(BASE_TEXT_META, ENLARGING_TEXT % PictureEnlarging.word_of(picture_enlarging))
	_mark_focus()


## The row feel draws now: shown after Auto ("Auto (Medium)"), as it changes.
func _on_effects_row_changed(row: int) -> void:
	effects_row = row
	_show_effects()


func _show_effects() -> void:
	_effects_row.set_meta(BASE_TEXT_META, EFFECTS_TEXT % EffectsSetting.word_of(effects, effects_row))
	_mark_focus()


## The "Split screen" mode set to `mode`: shown, saved and sent.
func _set_split(mode: int) -> void:
	split_screen = SplitScreenSetting.snap(mode)
	_split.set_meta(BASE_TEXT_META, SPLIT_TEXT % SplitScreenSetting.word_of(split_screen))
	_mark_focus()
	settings.set_setting(SplitScreenSetting.KEY, split_screen)
	if _events != null:
		_events.split_screen_changed.emit(split_screen)


## Read the saved "Damage numbers" choice and show it; feel is told only when it is off (on is
## feel's own default).
func _load_numbers() -> void:
	damage_numbers = bool(settings.get_setting(NUMBERS_SETTING, true))
	_numbers.set_meta(BASE_TEXT_META, NUMBERS_TEXT % ("On" if damage_numbers else "Off"))
	_mark_focus()
	if not damage_numbers and _events != null:
		_events.damage_numbers_changed.emit(false)


## Flip the "Damage numbers" switch: show it, save it and tell feel.
func _set_numbers(on: bool) -> void:
	damage_numbers = on
	_numbers.set_meta(BASE_TEXT_META, NUMBERS_TEXT % ("On" if on else "Off"))
	_mark_focus()
	settings.set_setting(NUMBERS_SETTING, on)
	if _events != null:
		_events.damage_numbers_changed.emit(on)


## Read the saved "Dynamic lighting" choice and show it; feel is told only when it is not the
## default.
func _load_light() -> void:
	spell_light = bool(settings.get_setting(LIGHT_SETTING, SpellLightSetting.default_on()))
	_light.set_meta(BASE_TEXT_META, LIGHT_TEXT % _word(spell_light))
	_show_needs_light()
	if spell_light != SpellLightSetting.default_on() and _events != null:
		_events.spell_light_changed.emit(spell_light)


## Flip the "Dynamic lighting" switch: show it, save it and tell feel.
func _set_light(on: bool) -> void:
	spell_light = on
	_light.set_meta(BASE_TEXT_META, LIGHT_TEXT % _word(on))
	_show_needs_light()
	settings.set_setting(LIGHT_SETTING, on)
	if _events != null:
		_events.spell_light_changed.emit(on)


## The rows that need the light ("Shadows", "Fog", "Dust in the air") greyed while it is off: they
## keep their choice, and UIFocus skips them.
func _show_needs_light() -> void:
	for row: Button in [_shadows, _fog, _air]:
		row.disabled = not spell_light
	_mark_focus()


## Read the saved atmosphere switches ("Shadows", "Fog", "Dust in the air", "Environment
## interaction") and show them; feel is told of each only when it is not the platform's default.
func _load_atmosphere() -> void:
	shadows = _load_switch(_shadows, SHADOWS_TEXT, SHADOWS_SETTING, ShadowsSetting.default_on(), _events.shadows_changed if _events != null else Signal())
	fog = _load_switch(_fog, FOG_TEXT, FOG_SETTING, FogSetting.default_on(), _events.fog_changed if _events != null else Signal())
	ambient_particles = _load_switch(_air, AIR_TEXT, AIR_SETTING, AmbientParticles.default_on(), _events.ambient_particles_changed if _events != null else Signal())
	environment_interaction = _load_switch(_stirs, STIRS_TEXT, STIRS_SETTING, EnvironmentInteraction.default_on(), _events.environment_interaction_changed if _events != null else Signal())


## A saved switch read (`key`; `default` when none) and shown on `row` in `words`; `changed` (the
## bus's event; null with no bus) is sent it when it is not `default`. Returns it.
func _load_switch(row: Button, words: String, key: StringName, default: bool, changed: Signal) -> bool:
	var on: bool = bool(settings.get_setting(key, default))
	row.set_meta(BASE_TEXT_META, words % _word(on))
	_mark_focus()
	if on != default and not changed.is_null():
		changed.emit(on)
	return on


## A switch flipped to `on`: shown on `row` in `words`, saved (`key`) and sent on `changed` (the
## bus's event; null with no bus).
func _flip_switch(row: Button, words: String, key: StringName, on: bool, changed: Signal) -> void:
	row.set_meta(BASE_TEXT_META, words % _word(on))
	_mark_focus()
	settings.set_setting(key, on)
	if not changed.is_null():
		changed.emit(on)


func _set_shadows(on: bool) -> void:
	shadows = on
	_flip_switch(_shadows, SHADOWS_TEXT, SHADOWS_SETTING, on, _events.shadows_changed if _events != null else Signal())


func _set_fog(on: bool) -> void:
	fog = on
	_flip_switch(_fog, FOG_TEXT, FOG_SETTING, on, _events.fog_changed if _events != null else Signal())


func _set_ambient_particles(on: bool) -> void:
	ambient_particles = on
	_flip_switch(_air, AIR_TEXT, AIR_SETTING, on, _events.ambient_particles_changed if _events != null else Signal())


func _set_environment_interaction(on: bool) -> void:
	environment_interaction = on
	_flip_switch(_stirs, STIRS_TEXT, STIRS_SETTING, on, _events.environment_interaction_changed if _events != null else Signal())


## The Audio tab's volume rows, each with its slider (VOLUME_ROWS, in order).
func _add_volumes() -> Array[Button]:
	var rows: Array[Button] = []
	for at in VOLUME_ROWS.size():
		var row: Button = _add_setting(Tab.AUDIO, VOLUME_ROWS[at], VOLUME_TEXTS[at] % AmbienceVolume.word_of(volumes[at]))
		_volume_bars.append(_add_slider(row, AmbienceVolume.MIN, AmbienceVolume.MAX, AmbienceVolume.STEP, volumes[at], VOLUME_TEXTS[at] % AmbienceVolume.word_of(AmbienceVolume.MAX)))
		rows.append(row)
	return rows


## The volume `which` (a `Volume`) is set to, in percent.
func volume(which: Volume) -> int:
	return volumes[which]


## The event volume `at` (a `Volume`) is sent on; null with no bus.
func _volume_event(at: int) -> Signal:
	if _events == null:
		return Signal()
	match at:
		Volume.MUSIC:
			return _events.music_volume_changed
		Volume.SOUND:
			return _events.sound_volume_changed
		Volume.AMBIENCE:
			return _events.ambience_volume_changed
	return _events.ui_volume_changed


## Read the saved volumes and show them; Audio is told of each only when it is not the default.
func _load_volumes() -> void:
	for at in VOLUME_ROWS.size():
		var saved: int = AmbienceVolume.snap(int(settings.get_setting(VOLUME_KEYS[at], AmbienceVolume.DEFAULT)))
		_show_volume(at, saved)
		var changed: Signal = _volume_event(at)
		if saved != AmbienceVolume.DEFAULT and not changed.is_null():
			changed.emit(saved)


## Move volume `at`'s slider to `percent` (snapped inside its range): show it, save it and tell
## Audio.
func _set_volume(at: int, percent: int) -> void:
	var next: int = AmbienceVolume.snap(percent)
	if next == volumes[at]:
		return
	_show_volume(at, next)
	settings.set_setting(VOLUME_KEYS[at], next)
	var changed: Signal = _volume_event(at)
	if not changed.is_null():
		changed.emit(next)


func _show_volume(at: int, percent: int) -> void:
	volumes[at] = percent
	_volume_rows[at].set_meta(BASE_TEXT_META, VOLUME_TEXTS[at] % AmbienceVolume.word_of(percent))
	_volume_bars[at].value = percent
	_mark_focus()


## Flip the switch: show it, save it and tell feel.
func _set_shake(on: bool) -> void:
	screen_shake = on
	_shake.set_meta(BASE_TEXT_META, SHAKE_TEXT % ("On" if on else "Off"))
	_mark_focus()
	settings.set_setting(SHAKE_SETTING, on)
	if _events != null:
		_events.screen_shake_changed.emit(on)


## Flip the "Flashes" switch: show it, save it and tell feel.
func _set_flash(on: bool) -> void:
	screen_flash = on
	_flash.set_meta(BASE_TEXT_META, FLASH_TEXT % ("On" if on else "Off"))
	_mark_focus()
	settings.set_setting(FLASH_SETTING, on)
	if _events != null:
		_events.screen_flash_changed.emit(on)


## Read the saved cap and show it; the simulation is told only when it is not the platform's (the
## machine's default, `SessionRules.defaults()`): the next run takes it.
func _load_shot_cap() -> void:
	var saved: int = ShotCap.snap(int(settings.get_setting(ShotCap.KEY, ShotCap.default_cap())))
	_show_shot_cap(saved)
	if saved != ShotCap.default_cap() and _events != null:
		_events.projectile_cap_changed.emit(saved)


## Move the "Max shots" slider to `cap` (a stop): show it, save it, make it this machine's (the
## next run's) and ask for it in the run playing now (a command, applied at the next tick: the
## shots in the air end; online-ready N11).
func _set_shot_cap(cap: int) -> void:
	if cap == shot_cap:
		return
	_show_shot_cap(cap)
	settings.set_setting(ShotCap.KEY, cap)
	if _events != null:
		_events.projectile_cap_changed.emit(cap)
		if owner_player >= 0:
			_events.shot_cap_requested.emit(owner_player, cap)


func _show_shot_cap(cap: int) -> void:
	shot_cap = cap
	_shots.set_meta(BASE_TEXT_META, SHOT_CAP_TEXT % cap)
	_shots_bar.value = ShotCap.index_of(cap)
	_mark_focus()


## Read the saved particles cap and show it; feel is told only when it is not the platform's (feel's
## own default).
func _load_mote_cap() -> void:
	var saved: int = MoteCap.snap(int(settings.get_setting(MOTE_CAP_SETTING, MoteCap.default_cap())))
	_show_mote_cap(saved)
	if saved != MoteCap.default_cap() and _events != null:
		_events.mote_cap_changed.emit(saved)


## Move the "Particles" slider to `cap` (a stop): show it, save it and tell feel.
func _set_mote_cap(cap: int) -> void:
	if cap == mote_cap:
		return
	_show_mote_cap(cap)
	settings.set_setting(MOTE_CAP_SETTING, cap)
	if _events != null:
		_events.mote_cap_changed.emit(cap)


func _show_mote_cap(cap: int) -> void:
	mote_cap = cap
	_motes.set_meta(BASE_TEXT_META, MOTE_CAP_TEXT % MoteCap.word_of(cap))
	_motes_bar.value = MoteCap.index_of(cap)
	_mark_focus()


## Read the saved "Particles without tails" pool and show it; the manager and feel are told only when it
## is not the default.
func _load_tailless_motes() -> void:
	var saved: int = TaillessMotes.snap(int(settings.get_setting(TAILLESS_SETTING, TaillessMotes.DEFAULT)))
	_show_tailless_motes(saved)
	if saved != TaillessMotes.DEFAULT and _events != null:
		_events.tailless_motes_changed.emit(saved)


## Move the "Particles without tails" slider to `pool` (a stop): show it, save it and tell the manager and
## feel.
func _set_tailless_motes(pool: int) -> void:
	if pool == tailless_motes:
		return
	_show_tailless_motes(pool)
	settings.set_setting(TAILLESS_SETTING, pool)
	if _events != null:
		_events.tailless_motes_changed.emit(pool)


func _show_tailless_motes(pool: int) -> void:
	tailless_motes = pool
	_tailless.set_meta(BASE_TEXT_META, TAILLESS_TEXT % TaillessMotes.word_of(pool))
	_tailless_bar.value = TaillessMotes.index_of(pool)
	_mark_focus()


## Read the saved particle amount and show it; feel is told only when it is not the default.
func _load_mote_density() -> void:
	var saved: float = MoteDensity.snap(float(settings.get_setting(MOTE_DENSITY_SETTING, MoteDensity.DEFAULT)))
	_show_mote_density(saved)
	if saved != MoteDensity.DEFAULT and _events != null:
		_events.mote_density_changed.emit(saved)


## Move the "Particle amount" slider to `density` (a stop): show it, save it and tell feel.
func _set_mote_density(density: float) -> void:
	if density == mote_density:
		return
	_show_mote_density(density)
	settings.set_setting(MOTE_DENSITY_SETTING, density)
	if _events != null:
		_events.mote_density_changed.emit(density)


func _show_mote_density(density: float) -> void:
	mote_density = density
	_density.set_meta(BASE_TEXT_META, MOTE_DENSITY_TEXT % MoteDensity.word_of(density))
	_density_bar.value = MoteDensity.index_of(density)
	_mark_focus()


## Read the saved "Floor marks" choice and show it; feel is told only when it is not the platform's
## (feel's own default).
func _load_floor_marks() -> void:
	floor_marks = bool(settings.get_setting(MARKS_SETTING, FloorMarks.default_on()))
	_marks.set_meta(BASE_TEXT_META, MARKS_TEXT % ("On" if floor_marks else "Off"))
	_mark_focus()
	if floor_marks != FloorMarks.default_on() and _events != null:
		_events.floor_marks_changed.emit(floor_marks)


## Flip the "Floor marks" switch: show it, save it and tell feel.
func _set_floor_marks(on: bool) -> void:
	floor_marks = on
	_marks.set_meta(BASE_TEXT_META, MARKS_TEXT % ("On" if on else "Off"))
	_mark_focus()
	settings.set_setting(MARKS_SETTING, on)
	if _events != null:
		_events.floor_marks_changed.emit(on)


## Read the saved "Enemy attack warnings" and "Boss attack warnings" choices and show them; feel is told of
## each only when it is not the default.
func _load_telegraphs() -> void:
	enemy_telegraphs = _load_switch(_enemy_lanes, ENEMY_LANES_TEXT, ENEMY_LANES_SETTING, TelegraphLanes.DEFAULT_ENEMIES, _events.enemy_telegraphs_changed if _events != null else Signal())
	boss_telegraphs = _load_switch(_boss_lanes, BOSS_LANES_TEXT, BOSS_LANES_SETTING, TelegraphLanes.DEFAULT_BOSSES, _events.boss_telegraphs_changed if _events != null else Signal())


func _set_enemy_telegraphs(on: bool) -> void:
	enemy_telegraphs = on
	_flip_switch(_enemy_lanes, ENEMY_LANES_TEXT, ENEMY_LANES_SETTING, on, _events.enemy_telegraphs_changed if _events != null else Signal())


func _set_boss_telegraphs(on: bool) -> void:
	boss_telegraphs = on
	_flip_switch(_boss_lanes, BOSS_LANES_TEXT, BOSS_LANES_SETTING, on, _events.boss_telegraphs_changed if _events != null else Signal())


## Read the saved "Brighter dark halls" choice and show it; feel is told only when it is not the default.
func _load_dark_halls() -> void:
	dark_halls_dim = _load_switch(_dim_halls, DIM_HALLS_TEXT, DIM_HALLS_SETTING, DarkHallsSetting.DEFAULT_DIM, _events.dark_halls_dim_changed if _events != null else Signal())


func _set_dark_halls_dim(on: bool) -> void:
	dark_halls_dim = on
	_flip_switch(_dim_halls, DIM_HALLS_TEXT, DIM_HALLS_SETTING, on, _events.dark_halls_dim_changed if _events != null else Signal())


## Read the saved "Pause on big hits" choice and show it; the frames service is told only when it is not the
## default (the default is `SessionRules`' own).
func _load_hit_stop() -> void:
	hit_stop = _load_switch(_hit_stop, HIT_STOP_TEXT, HitStopSetting.KEY, HitStopSetting.DEFAULT, _events.hit_stop_changed if _events != null else Signal())


## Flip the "Pause on big hits" switch: show it, save it, make it this machine's rule (the next run's) and
## ask for it in the run playing now (a command, applied at the next tick; the owner, 2026-12-14).
func _set_hit_stop(on: bool) -> void:
	hit_stop = on
	_flip_switch(_hit_stop, HIT_STOP_TEXT, HitStopSetting.KEY, on, _events.hit_stop_changed if _events != null else Signal())
	if _events != null and owner_player >= 0:
		_events.hit_stop_requested.emit(owner_player, HitStopSetting.rule_of(on))


## Read the saved "30 ticks a second" choice and show it. Nothing is told: the frames service read
## the saved choice (and `--sim-rate`, which wins over it) as the game started.
func _load_sim_rate() -> void:
	sim_rate_30 = SimRateSetting.saved(settings)
	_sim_rate.set_meta(BASE_TEXT_META, SIM_RATE_TEXT % _word(sim_rate_30))
	_mark_focus()


## Flip the "30 ticks a second" switch: show it, save it and make it this machine's rule for the runs
## that start from now on (never the run playing's).
func _set_sim_rate(on: bool) -> void:
	sim_rate_30 = on
	_flip_switch(_sim_rate, SIM_RATE_TEXT, SimRateSetting.KEY, on, _events.sim_rate_changed if _events != null else Signal())


## Read the saved "Simulation thread" choice and show it (nothing is told: the game took its own at
## its start).
func _load_sim_thread() -> void:
	sim_thread = SimThreadSetting.saved(settings)
	_show_sim_thread()


## Flip the "Simulation thread" switch: show it and save it. Nothing else: it takes hold at the next
## start (`SimThreadSetting.at_start`).
func _set_sim_thread(on: bool) -> void:
	sim_thread = on
	settings.set_setting(SimThreadSetting.KEY, on)
	_show_sim_thread()


func _show_sim_thread() -> void:
	if _sim_thread != null:
		_sim_thread.set_meta(BASE_TEXT_META, _sim_thread_text())
		_mark_focus()


## The row's words: the saved choice, and "(next start)" while the game runs the other way.
func _sim_thread_text() -> String:
	var note: String = ""
	if sim_thread != sim_thread_running():
		note = WOULD_NOT_START if sim_thread and sim_thread_refused() else sim_thread_later
	return SIM_THREAD_TEXT % (_word(sim_thread) + note)


## True when the game runs its tick on a thread of its own now (the Tick's threaded mode): what the
## row compares the saved choice with, asked each time it is shown.
func sim_thread_running() -> bool:
	var tick: Node = get_node_or_null(^"/root/Tick") if is_inside_tree() else null
	return tick != null and bool(tick.get(&"threaded"))


## True when the game's Tick asked for its thread and gave up on its start (`TickThread.is_late`).
func sim_thread_refused() -> bool:
	var tick: Node = get_node_or_null(^"/root/Tick") if is_inside_tree() else null
	var thread: TickThread = tick.get(&"thread") as TickThread if tick != null else null
	return thread != null and thread.is_late()


## Read the saved "Show FPS" choice and show it (panels reads `show_fps` after binding).
func _load_fps() -> void:
	show_fps = bool(settings.get_setting(FPS_SETTING, false))
	_fps.set_meta(BASE_TEXT_META, FPS_TEXT % ("On" if show_fps else "Off"))
	_mark_focus()


## Flip the "Show FPS" switch: show it, save it and tell panels.
func _set_fps(on: bool) -> void:
	show_fps = on
	_fps.set_meta(BASE_TEXT_META, FPS_TEXT % ("On" if on else "Off"))
	_mark_focus()
	settings.set_setting(FPS_SETTING, on)
	show_fps_changed.emit(on)


## Whether the window fills the screen (Off with no `Display`).
func _is_fullscreen() -> bool:
	return display != null and bool(display.call("is_fullscreen"))


## Ask `Display` to fill the screen (`on`) or not, and show the window's own state.
func _set_fullscreen(on: bool) -> void:
	if display != null and on != _is_fullscreen():
		display.call("toggle_fullscreen")
	_show_fullscreen()


## The builder's ring style set to `style` (a `Ring`): shown and sent.
func _set_ring(style: int) -> void:
	ring = style as Ring
	_show_builder_options()


## The builder's full slot set to push right (`push`) or replace: shown and sent.
func _set_put_push(push: bool) -> void:
	put_push = push
	_show_builder_options()


## Where the staff rows show the reload: on the button (`on_button`) or at the next cast; shown and
## sent.
func _set_reload_on_button(on_button: bool) -> void:
	reload_on_button = on_button
	_reload_style.set_meta(BASE_TEXT_META, RELOAD_TEXT % ("Button" if on_button else "Next cast"))
	_mark_focus()
	reload_style_changed.emit(on_button)


## Write the fullscreen switch's word from the window itself.
func _show_fullscreen() -> void:
	var on: bool = _is_fullscreen()
	_fullscreen.set_meta(BASE_TEXT_META, FULLSCREEN_TEXT % ("On" if on else "Off"))
	_mark_focus()


## Write the switches' words and tell `hud/panels`.
func _show_builder_options() -> void:
	_ring_style.set_meta(BASE_TEXT_META, RING_TEXT % RING_WORDS[ring])
	_put_style.set_meta(BASE_TEXT_META, PUT_TEXT % ("Push right" if put_push else "Replace"))
	_mark_focus()
	builder_options_changed.emit(ring, put_push)


## A choice row of `_choice_rows`: how many choices it has, the chosen one's index (`chosen`, no
## arguments) and how one is chosen (`choose(at)`).
class ChoiceRow:
	var count: int
	var chosen: Callable
	var choose: Callable

	func _init(choices: int, chosen_now: Callable, choose_one: Callable) -> void:
		count = choices
		chosen = chosen_now
		choose = choose_one
