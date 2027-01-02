extends CanvasLayer
## The corner panels of all players: the autoload "Hud". P1 is top left, P2 top
## right, P3 bottom left and P4 bottom right (nodes Root/Panel1 to Root/Panel4).
##
## A panel is shown for a joined player once a room has been entered, and hidden
## when the player leaves. A run starting or ending hides all panels and clears
## their numbers, so none stays over the menu. Numbers come only from `player_stats_changed`; the
## "MENU" word follows `UIFocus.opened` and `closed` for that player. Nothing is
## polled and nothing here takes input, so a player in their builder never makes
## another panel wait.
##
## Menus open only while a room is active, and close when the run starts or ends, so none is
## ever left open over the main menu. The pause menu's "Main menu" (`main_menu_requested`) clears
## them all and makes the main menu the current scene again (`main_menu`).
##
## Under each panel's health line, one row per staff with cards (owner, 2026-10-27): its cast
## sequence comes from `staff_changed` (the plain `Spells.staff_view`, icons asked of `Spells`
## once per plan), and its next cast and delay are read each frame from `Spells.cast_index` and
## `Spells.cooldown_left`, plain numbers that allocate nothing (`step_staffs`), and its mana line
## from `staff_mana_changed`.
##
## A panel is the body its seat drives (items I8; owner, 2026-11-13, which replaces "always the
## player's own wizard" of 2026-10-28): its numbers and staff rows (`player_stats_changed`,
## `staff_changed` and the timing of `Spells.shown_of_seat`) are a possessed body's while the seat
## possesses one, and the wizard's while an enemy's AI drives the wizard, so a player sees the body
## they play. Their own wizard's health shows over its head meanwhile (Feel), and the possession's
## time over the possessed actor (`PossessedLook`). When the seat says its things anew
## (`inventory_announced`: the body shown changed, or its wizard was made again) its builder and
## inventory close, so neither sends a request about a staff of the body shown before.
##
## The loading screen (`loading/`, node Root/Loading, over everything but the journey, the pause
## menu, the pad line and the frame rate readout)
## shows from `loading_started` to `loading_finished`, while flow compiles the shaders before the
## first room, and over the black while a departure's next world is built. The departure's darkening
## (`loading/departure_dark.gd`, node Root/DepartureDark, just under it) darkens the screen to black
## in dithered steps while the party departs for a run (from late in its rise, `party_rising`) or back
## to the hub (`run_departure_changed`), and the loading screen follows it (`follow`; the owner,
## 2026-12-04: "use the loading screen when loading stuff").
##
## The boss bar (`boss/boss_bar.gd`, node Root/BossBar, hanging from the top edge at the middle) and the entrance banner
## (`boss/boss_banner.gd`, node Root/BossBanner, over the world, under the panels) show what
## `boss_shown`, `boss_health_changed` and `boss_hidden` say (boss plan OB16); the bar is under the
## menus, and the banner waits while the game is paused. Going back to the menu clears them.
##
## The boss intro's overlay (`boss/boss_intro.gd`, node Root/BossIntro, over the world, the corner
## panels and the boss bar, under the menus and the pause shade; docs/milestones/boss-intro.md, rule
## 5) plays a boss's intro from `boss_intro_opened`, `boss_intro_paged` and `boss_intro_closed`, stepped
## every frame (the tree is paused for the whole intro). While it is open a seat's `accept` is its
## (`BossIntro.press`: the next page's command for a seat of this machine), the builder and the
## inventory do not open, and the ones open as it opens close, so A is never two menus' at
## once; the pause menu still opens, and while it is open its A is the menu's. A boss with an intro
## (`boss_shown`'s `has_intro`) keeps the bar and the banner back until its intro is over (a
## `BossIntroWait`, `core/base/`): the bar then fades in; the banner shows only when no intro played.
##
## A red vignette (`vignette/`, node Root/Vignette, behind the panels) glows when a
## wizard's health falls, strongest toward that wizard's corner and fading in under
## half a second. It is read from `player_stats_changed` alone (a drop in health),
## never from a node, and it takes no input.
##
## The buttons that open menus are read here, from the press counters of `core/input` (a tap
## released within a frame is not lost); each menu then takes its input through
## `core/ui_focus` (owner, 2026-10-26):
## - `back` (B; E on the keyboard) opens that player's radial spell builder
##   (`hud/builder/radial_builder.gd`, nodes Root/Radial1 to Root/Radial4, made here; owner,
##   2026-10-26) when they have no menu open, are not down and the pause menu is not open. It
##   never pauses the game; it is the full builder at any time, fights included (staffs A6a).
##   Inside a menu `back` is that menu's own (UIFocus `cancelled`), so a press only opens the
##   builder when the player had no menu open at the poll before it too. (The older list
##   builder is gone, owner 2026-11-11.) The pause menu's Settings page sets the radial's ring (its
##   layout, or a ring style from `builder/rings/`) and full-slot choice
##   (`builder_options_changed`). The same page switches where every corner panel's staff rows
##   show a staff's delay, on the button glyph (the default) or on the next cast
##   (`reload_style_changed`; owner, 2026-10-27).
## - `inventory` (Select; Tab) opens that player's Equipment panel (`hud/menus/equipment/`, nodes
##   Root/Equipment1 to Root/Equipment4, made here; the owner's B3, 2026-12-21: one panel for what is
##   worn and the bag, in place of the Equipment and Inventory tabs), laid out in the whole view with one
##   player (centred, sized to what it holds) and in the seat's quarter with several (`select_room`; in
##   its corner), under the same conditions as the builder. Its Select closes it, as do B with nothing
##   carried or chosen and Start. The corner panel hides while it covers it.
## - `pause` (Start; Escape) closes the menu its player has open (the builder, or the pause menu
##   they opened); with none open it opens the pause menu (`hud/menus/pause/`, node
##   Root/PauseMenu), which stops the game for everyone and is worked by the player who opened
##   it. Another player's `pause` while it is open is told whose it is ("P1 has the menu", on the
##   pad line, `PadLine.tell_menu_owner`). `inventory` (Select) closes the seat's own menu open as
##   `pause` does (`_close_own_menu`).
## - The pad line (`hud/widgets/pad_line.gd`, node Root/PadLine, made here; owner, 2026-11-13):
##   while the game waits for a seat's unplugged gamepad (`pad_wait_changed`), whose controller is
##   gone and how to go on. A waiting seat's open pause menu closes, and the pause menu another
##   player opens offers "Leave game" for this machine's waiting seats.
## - The online line (`hud/widgets/online_line.gd`, node Root/OnlineLine, made here; netcode spike
##   S4): what playing with other machines has to say, at the top middle (`online_changed`'s
##   reason and the line of `online_line_changed`, worded by `hud/widgets/online_words.gd`).
## - A seat played on another machine says so on its corner panel (online-lobby L5c): while this
##   machine plays with others (`online_changed`), a joined seat with no real device of this
##   machine on it (`core/input`) shows ONLINE (`PlayerPanel.set_online`, `poll`).
## - The run starter (online-lobby L1): while the hub's stone (the great rune circle) is lit
##   (`start_stone_changed`), a player's `take` (the pickup key: A on a pad, F or Enter on the
##   keyboard; never `accept`, so never Space, the owner's playtest of 2026-12-04) with no menu open
##   sends the command `run_requested` (`poll`); an `accept` there does nothing. Each joined seat is
##   shown "<glyph> to begin" over the lit stone, its own device's `take` glyph, fading in and out
##   (`stone_prompts.gd`, node Root/StonePrompts, made here, in the item hints' look). No line at the
##   top of the screen says so (the owner, 2026-12-03, hub awakening HA-N: the old "Everyone into the
##   circle" line was a developer's text).
## - The circle's line (meta progression MP13, "Pacts"): while any pact is on (`pacts_changed`) and
##   the stone stands, "Pacts: Thin Veil, Lean Purse" in a glass plate under the stone's top edge
##   (`pact_line.gd`, node Root/PactLine, made here), fading in and out: stepping in is consent. Under
##   it the perks set (MP14, `perks_changed`): "Perks: Dowsing Rod", a line of their own.
## - The line at the door to the run's last boss while the wizard is awake (`last_fight_door_shown`): what the run is won
##   by, as a wizard comes near (`last_door_line.gd`, node Root/LastDoorLine, made here).
## - The boss's invitation (open-world OW12, decision 17): a seat offered to join a boss fight its
##   gate opened without it (`boss_join_offered`) is shown "<glyph> to join the boss" in its own view,
##   a bar draining to the seal under it (`boss_join_prompts.gd`, node Root/BossJoinPrompts, made
##   here); its `take` with no menu open sends the command `boss_join_requested`, before anything else
##   A would do there. While the boss's intro is open A is the intro's.
## - The reward menus (`hud/menus/reward/`, nodes Root/Reward1 to Root/Reward4, made here;
##   connected biomes CB10): a seat's offer not yet picked, "pick 1 of 3". It never opens by itself
##   (the owner, 2026-11-19): a present seat's reward lies as an item in the cleared room, and A at
##   it (the item hints' `reward_of`) opens that offer; a seat with an offer lying nowhere (rolled
##   while away) opens its oldest such on `take` with no menu open and nothing
##   else for A (no lit stone, no item in reach; `take_owner`), "Open reward" said over its
##   wizard meanwhile (`BossJoinPrompts.set_note`). A refused pick opens it again on that
##   offer once the seat may open a menu (`RewardMenu.wants_open`). Its pick is the command
##   `reward_pick_requested`; `back`, `pause` and a boss's intro close it, the offer left unspent.
##   Each corner panel says the seat's coins and its unspent rewards (the coin stack in the coins
##   bag of the body the seat drives, as the rest of the HUD: a possessed foe's while possessing,
##   0 for a body with no coins; `bag_changed`: coins are an inventory item, the owner's of
##   2026-11-19; `rewards_waiting_changed`; `PlayerPanel.set_purse`). Beside the coins, each panel
##   shows the keys in that same currency bag (keys are each body's own, the owner's of 2026-11-19:
##   a possessed foe's while possessing; `PlayerPanel.set_keys`, `hud/widgets/key_count.gd`, Smooth:
##   a change of body plays from the count shown to the new body's).
## - The speech box (`speech_box.gd`, node Root/SpeechBox, made here; hub awakening HA-N): what the
##   hub's guide (the Runekeeper) says, one box for the party over it. Any seat's A (`take`) moves it on,
##   last of all: only when nothing above wants that seat's A (the lit stone, an item, a shop's item, a
##   reward, the merge stone, the Armory's stands, an offer lying nowhere) and the box is
##   open or the seat stands beside the awake guide (`SpeechBox.wants_accept`).
##   It pauses nothing and is off while the game is automated (`CommandLine.automated()`).
## - The item hints (`item_hints.gd`, node Root/ItemHints, made here; items I6): over the item in
##   reach of each player's driven body (`item_near_changed`), its name and the A glyph, a staff's
##   numbers and cards under it, shaking red when a take is refused (`item_refused`). `take` (A; F or
##   Enter, never Space, which casts) with no menu open and no lit stone takes it
##   (`item_take_requested`). With no ground item in reach, a shop's item where the wizard stands
##   (`shelf_near_changed`) is shown the same way, "Buy" and its price, and `take` buys it
##   (`shelf_buy_requested`; connected biomes CB11's follow-up): what the wizard stands at decides
##   what A does. A waiting reward's comes after. At a shop's altar
##   (docs/milestones/run-loop.md, RL4) Y (`extra`, R on the keyboard, no menu open) steps what A does
##   there (`ItemHints.step_action`): buy, reroll the altar with a reward reroll
##   (`altar_reroll_requested`), sell a card held (`card_sell_requested`); on a pad Y is the map's
##   too, so a held Y there steps once and shows the peek, and a tap there opens no large map. X
##   (`alternate`, no menu open)
##   over a staff's popover steps the hand it is compared with, wherever it shows (the owner,
##   2026-12-07: X does the same in the hint and the reward menu). The items' popovers (`widgets/popover.gd`, the owner's of 2026-12-07 and 2026-12-21) are made from one
##   `ItemCardData` (`widgets/item_card_data.gd`, made here), shared by the hints and the reward menus.
## - The map (the owner, 2026-12-08): a hold of `map` (Y; M) is Feel's small peek and picks nothing;
##   a tap opens the seat's large map (`map_full.gd`), which holds its input as a menu does: the d-pad
##   and the left stick step the pick (`map_picker.gd`), A teleports (`map_teleport_requested`), B or
##   Y closes it. Its legend and the A "Teleport" tag by the pick are `map_legend.gd`'s (node
##   Root/MapLegend, made here).
## - The merge menus (`hud/menus/merge/`, nodes Root/Merge1 to Root/Merge4, made here; run loop RL6b):
##   at a Spellmerger's stone with a pair to merge, A (the item hints' `merger_of`, after a reward item)
##   opens the seat's own merge menu, in its reward menu's room under the middle; it pauses nothing, so four
##   players merge at once. Its rows send `card_merge_requested`; `back`, `pause` and a boss's intro
##   close it.
## - The card trick's menus (`hud/menus/card_hat/`, nodes Root/CardHat1 to Root/CardHat4, made here;
##   docs/milestones/magician.md): at the Magician's hat A (the item hints' `card_hat_of`) opens the seat's own, as
##   the merge menu's.
## - The Sendoff's menus (`hud/menus/sendoff/`, nodes Root/Sendoff1 to Root/Sendoff4, made here; kept staffs KS3,
##   docs/milestones/kept-staffs.md): at the slingshot A (the item hints' `sendoff_of`) opens the seat's own, as the merge
##   menu's.
## - The Armory (run loop RL8): at a stand in the hub, A (the item hints' `armory_of`, after the merge
##   menu's) sends `starter_pick_requested` with the stand's build; the hint says when it is the pick.
## - The cheat code (`hud/widgets/cheat_code.gd`, node CheatCode, made here; owner, 2026-11-19):
##   the word `CheatCode.CODE` typed on the keyboard, or `CheatCode.PAD_CODE` on a gamepad, sends `all_cards_requested` (every card, in
##   the hub).
## - The developer menus (`hud/menus/dev/`, node Root/DevMenus, made here; the owner, 2026-12-09): a
##   gamepad's Back and Start, or the keyboard's F12, held 2 s open the seat's developer menu (Give,
##   Spawn), only where this machine's seats are the host's; each poll Back's and Start's presses pass
##   its gate first (on a gamepad in play they act as let go, so the combo opens neither's menu).
## - The performance overlay (`hud/menus/dev/perf_overlay.gd`, node PerfOverlay, a layer of its own
##   made here; the owner, 2026-12-14): F3 shows a frame's costs and number keys that switch parts of
##   the picture off (`DevView`, core/display/dev_view.gd). The HUD names its panels as one part,
##   `hud` (Root hidden; the overlay stays).
## - The frame rate readout (`hud/widgets/fps_counter.gd`, node Root/FpsCounter, made here; owner,
##   2026-11-02): "60 FPS" at the bottom middle, over everything, shown while the pause menu's
##   "Show FPS" switch is on (read after the menu is bound, then `show_fps_changed`).

const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const PauseMenuScript := preload("res://hud/menus/pause/pause_menu.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RadialScript := preload("res://hud/builder/radial_builder.gd")
const EquipmentScript := preload("res://hud/menus/equipment/equipment_menu.gd")
const RingZoomScript := preload("res://hud/builder/rings/ring_zoom.gd")
const RingKindsScript := preload("res://hud/builder/rings/ring_kinds.gd")
const PlayerPanelScript := preload("res://hud/panels/player_panel/player_panel.gd")
const StaffRowScript := preload("res://hud/panels/player_panel/staff_row.gd")
const VignetteScript := preload("res://hud/panels/vignette/vignette.gd")
const NEWER_SAVE_WORDS: String = "A newer version of the game saved in this slot. This run is not saved: start the game again."
const PAID_BACK_WORDS: String = "Some cards you built are now in every run from the start. You got %d Runedust back."
const RunMovedLineScript := preload("res://hud/panels/run_moved_line.gd")
const LoadingScript := preload("res://hud/panels/loading/loading_screen.gd")
const LostLinkScript := preload("res://hud/panels/online/lost_link.gd")
const DepartureDarkScript := preload("res://hud/panels/loading/departure_dark.gd")
const FpsCounterScript := preload("res://hud/widgets/fps_counter.gd")
const OnlineLineScript := preload("res://hud/widgets/online_line.gd")
const PadLineScript := preload("res://hud/widgets/pad_line.gd")
const ItemHintsScript := preload("res://hud/panels/item_hints.gd")
const StonePromptsScript := preload("res://hud/panels/stone_prompts.gd")
const PactLineScript := preload("res://hud/panels/pact_line.gd")
const LastDoorLineScript := preload("res://hud/panels/last_door_line.gd")
const RunSwitchSignScript := preload("res://hud/panels/run_switch_sign.gd")
const JoinSelectorsScript := preload("res://hud/panels/join_selectors.gd")
const BossJoinPromptsScript := preload("res://hud/panels/boss_join_prompts.gd")
## How far under a seat's corner panel its boss's invitation prompt stands (Root's pixels).
const UNDER_PANEL: float = 48.0
## How far over a bottom panel its prompt's lower edge stands (its draining bar fits between).
const OVER_PANEL: float = 8.0
const RefusalNotesScript := preload("res://hud/panels/refusal_notes.gd")
const SpeechBoxScript := preload("res://hud/panels/speech_box.gd")
const MapPickerScript := preload("res://hud/panels/map_picker.gd")
const MapLegendScript := preload("res://hud/panels/map_legend.gd")
const MapFullScript := preload("res://hud/panels/map_full.gd")
const MapCoversScript := preload("res://hud/panels/map_covers.gd")
const QuickSlotsScript := preload("res://hud/panels/quick_slots.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
## The registry folder of the run definitions (content/runs).
const RUN_FOLDER: StringName = &"runs"
const EndingWordsScript := preload("res://hud/panels/ending/ending_words.gd")
const SaveKeeperScript := preload("res://hud/panels/save_keeper.gd")
const RunedustCountScript := preload("res://hud/widgets/runedust_count.gd")
const HeartwoodCountScript := preload("res://hud/widgets/heartwood_count.gd")
const RewardMenuScript := preload("res://hud/menus/reward/reward_menu.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const MergeMenuScript := preload("res://hud/menus/merge/merge_menu.gd")
const CardHatMenuScript := preload("res://hud/menus/card_hat/card_hat_menu.gd")
const SendoffMenuScript := preload("res://hud/menus/sendoff/sendoff_menu.gd")
const StaffsMenuScript := preload("res://hud/menus/rack/staffs_menu.gd")
const RackMenuScript := preload("res://hud/menus/rack/rack_menu.gd")
const SmithMenuScript := preload("res://hud/menus/smith/smith_menu.gd")
const PlaceMenuScript := preload("res://hud/menus/place/place_menu.gd")
const EndPanelScript := preload("res://hud/panels/end/end_panel.gd")
const BossBarScript := preload("res://hud/panels/boss/boss_bar.gd")
const BossBannerScript := preload("res://hud/panels/boss/boss_banner.gd")
const BossIntroScript := preload("res://hud/panels/boss/boss_intro.gd")
const SeatCornersScript := preload("res://hud/panels/seat_corners.gd")
const DevMenusScript := preload("res://hud/menus/dev/dev_menus.gd")
const PerfOverlayScript := preload("res://hud/menus/dev/perf_overlay.gd")

const PLAYER_COUNT: int = 4
const PAUSE_ACTION: StringName = &"pause"
const BUILDER_ACTION: StringName = &"back"
## Select (Tab) opens the inventory (items I7); the inventory closes itself on it.
const INVENTORY_ACTION: StringName = &"inventory"
## `take` (A, F or Enter, never Space, which casts) is A in play, whatever it does there (`take_owner`;
## online-lobby L1, the owner's playtest of 2026-12-04: the pickup key, never `accept`, so a cast never
## opens anything). `accept` (A, Enter, Space) is A only in the boss's intro, and while the guide talks
## it reads its line on before a hub place's menu.
const START_ACTION: StringName = &"accept"
const TAKE_ACTION: StringName = &"take"
## X in play: at an altar, the next of what A does there (docs/milestones/run-loop.md, RL4).
const ALTERNATE_ACTION: StringName = &"alternate"
## Y (R on the keyboard): at an altar, the next of what A does there.
const EXTRA_ACTION: StringName = &"extra"
## The map's button (Y; M): held the peek (Feel's), tapped the large map (`map_full.gd`).
const MAP_ACTION: StringName = &"map"
## What a seat's A does in play (`take_owner`), first to last.
enum Take { NONE, STONE, BOSS_JOIN, ITEM, SHELF, REWARD, MERGER, HAT, SENDOFF, ARMORY, PLACE, AWAY, SPEECH }
## The words of A's prompt over a seat's wizard where A does something lying nowhere in the world: an
## offer rolled while away (`BossJoinPrompts.set_note`).
const AWAY_VERB: String = "Open"
const AWAY_NAME: String = "reward"
## Space between the screen edge and a panel.
const EDGE_MARGIN: float = 4.0
## How far below the top the pad line sits: under the online line and the boss bar.
const PAD_LINE_DROP: float = 36.0
## How far below the top the online line sits while the boss bar hangs from the top edge (it docks
## there, HUD redesign H3): just under the bar.
const ONLINE_UNDER_BOSS: float = 2.0

## The event bus, the UI focus service, the input manager and the spell runtime (the
## radials ask it for names and icons). Only tests set these, before adding the
## node; otherwise the "Events", "UIFocus", "PlayerInput" and "Spells" autoloads.
var events: EventsScript = null
var ui_focus: UIFocusScript = null
var input: InputManagerScript = null
var spells: SpellsScript = null
## The machine's settings file the menu keeps its settings in; the game's own (`SettingsFile`) when null.
var settings: SettingsFile = null
## The save slots' catalogue the save keeper writes the playtime and a run's stats to (`save_keeper.gd`);
## the game's own when null. Tests give their own.
var slots: SaveSlots = null
## The main menu shown on `main_menu_requested`; null: the game's own (its main scene,
## `hud/menus/main_menu/`). Tests give their own.
var main_menu: PackedScene = null

var _save_keeper: SaveKeeperScript = null
## The hub's Runedust counter (`runedust_count.gd`, MP5d): the save's balance, shown only in the hub.
var _runedust: RunedustCountScript = null
## And its Heartwood counter beside it (kept staffs KS5), once the save has had any.
var _heartwood: HeartwoodCountScript = null
var _panels: Array[PlayerPanelScript] = []
var _radials: Array[RadialScript] = []
## Each seat's Equipment panel (`hud/menus/equipment/`).
var _equipments: Array[EquipmentScript] = []
var _rewards: Array[RewardMenuScript] = []
## What every item card shows (the hints' and the reward menus'): the seats' hands, Spells, the registry.
var _card_data: ItemCardDataScript = null
var _merges: Array[MergeMenuScript] = []
var _card_hats: Array[CardHatMenuScript] = []
var _sendoffs: Array[SendoffMenuScript] = []
var _racks: Array[RackMenuScript] = []
var _smiths: Array[SmithMenuScript] = []
## Each seat's two of them (`_staffs_menus`), an Array[StaffsMenuScript] a seat.
var _over_staffs: Array[Array] = []
## Each seat's menu at a hub place (meta progression MP6: the Runekeeper's boons; `menus/place/`).
var _places: Array[PlaceMenuScript] = []
## Each seat's end panel (run loop RL9), the summary heard last (`run_summary_told`, the view's only;
## emptied once shown), whether it waits for the hub to stand, whether the party is in the hub
## (`hub_changed`) and whether the departure's cover is wanted (`run_departure_changed`).
var _ends: Array[EndPanelScript] = []
var _end_rows: Array[Dictionary] = []
## The run's meta line heard last (`meta_told`, before the summary: meta progression MP5), plain
## values for each end panel's row (`meta`: `runedust`, `deeds` by name); emptied as the summary comes.
var _end_meta: Dictionary = {}
## The staffs bosses hung on the save's rack since the last run's end (`staff_given`), a view each (`staff`, `name`).
var _end_staffs: Array[Dictionary] = []
var _end_due: bool = false
var _in_hub: bool = false
var _departing: bool = false
## Where each seat's panel and menus sit (`hud_corners_changed`: the equal split's panes move them,
## the owner, 2026-11-20; `seat_corners.gd`), and each seat's quarter as last handed to its menus.
var _corners: SeatCornersScript = SeatCornersScript.new()
## Where the corner panels lie, for what Feel draws by the screen (`SeatPanels`, published on the root).
var _seat_panels: SeatPanels = SeatPanels.new()
var _menus_at: PackedVector2Array = PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
## By seat: the coins in its currency bag and its offers waiting (`bag_changed`,
## `rewards_waiting_changed`), for its corner panel.
var _coins: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The corner panel's ward slots of each actor's relics, as their summary says them (`relics_changed`,
## `RelicEffects.sign_bits`, run loop RL7c), by actor id; and what each seat's panel was told last
## (-1: nothing yet). A panel shows its shown body's (`step_staffs`), a possessed foe's while possessing.
var _relic_signs: Dictionary[int, int] = {}
## Each told body's stagger meter (`stagger_changed`: a wizard's), by actor id: the share full. The
## panel of the seat that shows it draws it (`step_staffs`).
var _staggers: Dictionary[int, float] = {}
## By seat: the seconds for which all the staffs of its body are still shut, and of how many (`staffs_shut`).
var _shut_left: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _shut_whole: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _signs_told: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _unspent: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _pause_menu: PauseMenuScript = null
## Said once a saved run went on in a new map, or is not saved over a newer version's.
var _moved_line: RunMovedLineScript = null
## Per player: the `pause` and `back` press counts at the last poll, and whether a menu of
## theirs was open then.
var _seen_pause: Array[int] = [0, 0, 0, 0]
var _seen_back: Array[int] = [0, 0, 0, 0]
var _seen_inventory: Array[int] = [0, 0, 0, 0]
var _seen_start: Array[int] = [0, 0, 0, 0]
var _seen_take: Array[int] = [0, 0, 0, 0]
var _seen_alternate: Array[int] = [0, 0, 0, 0]
var _seen_extra: Array[int] = [0, 0, 0, 0]
var _seen_map: Array[int] = [0, 0, 0, 0]
## By seat * 4 + slot: each d-pad arm's (`quick_*`) press count at the last poll.
var _seen_quick: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
## By seat: `InputManager.presses_of` at its last whole poll (`_quiet_seat`).
var _seen_presses: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Off by default: every frame polls every seat whole, a quiet one too (the tests' twin,
## `tests/hud/test_hud_on_change.gd`).
var poll_every_frame: bool = false
## How many seats' polls were skipped as quiet (for tests).
var polls_skipped: int = 0
## True while the hub's teleporter stone is lit (`start_stone_changed`).
var _stone_lit: bool = false
## Whether this machine plays with others now (`online_changed`): only then is a seat marked.
var _online: bool = false
var _had_menu: Array[bool] = [false, false, false, false]
## Each seat's staffs' mana and what their sustained cards hold (`staff_mana_changed`,
## `mana_reserved`), by seat * STAFF_COUNT + staff: what a press could pay, for the staff rows.
var _staff_mana: PackedFloat32Array = PackedFloat32Array()
var _staff_reserved: PackedFloat32Array = PackedFloat32Array()
var _joined: Array[bool] = [false, false, false, false]
var _in_room: bool = false
var _vignette: VignetteScript = null
var _loading: LoadingScript = null
var _lost_link: LostLinkScript = null
var _lost_link_was_open: bool = false
var _dark: DepartureDarkScript = null
## The way to the next place of a chamber run (hud/panels/journey/), over the loading screen.
var _journey: JourneyScreen = null
## The frame rate readout (see the top).
var _fps: FpsCounterScript = null
var _online_line: OnlineLineScript = null
## Every player's hint over the item in reach (items I6), and by player whether a menu hides it
## (filled each frame in place).
var _item_hints: ItemHintsScript = null
## The open maps' cover over the hints and notes of the seats beside them.
var _map_covers: MapCoversScript = MapCoversScript.new()
## The "<glyph> to begin" prompts over the hub's lit stone.
var _stone_prompts: StonePromptsScript = null
## The circle's line: the pacts on, at the hub's stone (MP13).
var _pact_line: PactLineScript = null
## The line at the door to the run's last boss (`last_fight_door_shown`).
var _last_door_line: LastDoorLineScript = null
## The run switch's sign in the hub (chamber runs CH1c, for the trial).
var _run_switch_sign: RunSwitchSignScript = null
## The selectors of the seats that join a run that is going (`join_selectors.gd`, node Root/JoinSelectors).
var _join_selectors: JoinSelectorsScript = null
## The boss's invitation prompts (open-world OW12, `boss_join_prompts.gd`, node Root/BossJoinPrompts).
var _boss_join_prompts: BossJoinPromptsScript = null
## Why a press in play did nothing, by each seat's corner panel (`refusal_notes.gd`, node Root/RefusalNotes).
var _refusal_notes: RefusalNotesScript = null
## By seat, under its corner panel (`_under_panels`).
var _under_panel: PackedVector2Array = PackedVector2Array()
var _speech: SpeechBoxScript = null
## The pick on each seat's large map: a room to teleport to (the owner, 2026-11-19; `map_picker.gd`).
var _map_picker: MapPickerScript = MapPickerScript.new()
## Each seat's large map, opened by a tap of Y (the owner, 2026-12-08; `map_full.gd`).
var _map_full: MapFullScript = MapFullScript.new()
## Each seat's quick-use slots on its corner panel (the owner, 2026-11-20; `quick_slots.gd`).
var _quick_slots: QuickSlotsScript = QuickSlotsScript.new()
## The map's legend inside each seat's frame and the A "Teleport" tag by its pick (`map_legend.gd`).
var _map_legend: MapLegendScript = null
var _hint_menus: Array[bool] = [false, false, false, false]
## By seat: whether its item hint hides this frame (a menu, or another A first; filled in place).
var _hints_hidden: Array[bool] = [false, false, false, false]
var _pad_line: PadLineScript = null
## The boss bar (top middle) and the entrance banner (upper middle), boss plan OB16.
var _boss_bar: BossBarScript = null
var _boss_banner: BossBannerScript = null
## The boss intro's overlay, and what keeps a boss with an intro off the bar and the banner meanwhile.
var _boss_intro: BossIntroScript = null
## The words over the run's ending.
var _ending: EndingWordsScript = null
var _intro_wait: BossIntroWait = BossIntroWait.new()
## The menus' focus sounds (sound plan AU8; `widgets/ui_sounds.gd`).
var _ui_sounds: UiSounds = null
## The cheat code's listener (`widgets/cheat_code.gd`).
var _cheat_code: CheatCode = null
## The developer menus and their hidden combo (`menus/dev/`; the owner, 2026-12-09).
var _dev: DevMenusScript = null


func _exit_tree() -> void:
	SeatPanels.withdraw(get_tree().root, _seat_panels)


func _ready() -> void:
	# Laid out in layout pixels (640 x 360) and drawn at the picture's scale (core/display/picture_grid.gd).
	PictureGrid.keep_fitted(self, get_node("Root") as Control)
	# Every glyph the HUD draws rasterized now, never in play (core/base/glyph_warmup.gd: safe with
	# a separate render thread).
	GlyphWarmup.warm_game()
	_staff_mana.resize(PLAYER_COUNT * PlayerPanelScript.STAFF_COUNT)
	_staff_mana.fill(INF)
	_staff_reserved.resize(PLAYER_COUNT * PlayerPanelScript.STAFF_COUNT)
	# The pause menu is worked while the game is paused, so the HUD runs then too.
	process_mode = Node.PROCESS_MODE_ALWAYS
	SeatPanels.publish(get_tree().root, _seat_panels)
	# Behind the panels: the first child of Root.
	_vignette = VignetteScript.new()
	_vignette.name = "Vignette"
	var root_control: Control = get_node("Root") as Control
	root_control.add_child(_vignette)
	root_control.move_child(_vignette, 0)
	for player in PLAYER_COUNT:
		var panel := get_node("Root/Panel%d" % (player + 1)) as PlayerPanelScript
		panel.visible = false
		_panels.append(panel)
	_pause_menu = get_node("Root/PauseMenu") as PauseMenuScript
	for player in PLAYER_COUNT:
		var radial := RadialScript.new()
		radial.name = "Radial%d" % (player + 1)
		radial.index = player
		root_control.add_child(radial)
		# Under the corner panels (its shade leaves their band free but never dims them).
		root_control.move_child(radial, _panels[0].get_index())
		_radials.append(radial)
	for player in PLAYER_COUNT:
		var equipment := EquipmentScript.new()
		equipment.name = "Equipment%d" % (player + 1)
		equipment.index = player
		root_control.add_child(equipment)
		# Under the corner panels, as the builders.
		root_control.move_child(equipment, _panels[0].get_index())
		_equipments.append(equipment)
	for player in PLAYER_COUNT:
		var reward := RewardMenuScript.new()
		reward.name = "Reward%d" % (player + 1)
		reward.index = player
		root_control.add_child(reward)
		_rewards.append(reward)
	for player in PLAYER_COUNT:
		var merge := MergeMenuScript.new()
		merge.name = "Merge%d" % (player + 1)
		merge.index = player
		root_control.add_child(merge)
		_merges.append(merge)
		var hat := CardHatMenuScript.new()
		hat.name = "CardHat%d" % (player + 1)
		hat.index = player
		root_control.add_child(hat)
		_card_hats.append(hat)
		var sendoff := SendoffMenuScript.new()
		sendoff.name = "Sendoff%d" % (player + 1)
		sendoff.index = player
		root_control.add_child(sendoff)
		_sendoffs.append(sendoff)
		var rack := RackMenuScript.new()
		rack.name = "Rack%d" % (player + 1)
		rack.index = player
		root_control.add_child(rack)
		_racks.append(rack)
		var smith := SmithMenuScript.new()
		smith.name = "Smith%d" % (player + 1)
		smith.index = player
		root_control.add_child(smith)
		_smiths.append(smith)
		_over_staffs.append([rack, smith] as Array[StaffsMenuScript])
	for player in PLAYER_COUNT:
		var place := PlaceMenuScript.new()
		place.name = "Place%d" % (player + 1)
		place.index = player
		root_control.add_child(place)
		_places.append(place)
	for player in PLAYER_COUNT:
		var end := EndPanelScript.new()
		end.name = "End%d" % (player + 1)
		end.index = player
		root_control.add_child(end)
		# Under the corner panels and the menus (it stops nothing, and a menu opened over it is on top).
		root_control.move_child(end, _panels[0].get_index())
		_ends.append(end)
	if events == null:
		events = EventBus.of(self)
	if ui_focus == null:
		ui_focus = get_node_or_null("/root/UIFocus") as UIFocusScript
	if input == null:
		input = get_node_or_null("/root/PlayerInput") as InputManagerScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	# The loading screen (put over everything below, once the rest is made).
	_dark = DepartureDarkScript.new()
	_dark.events = events
	root_control.add_child(_dark)
	_loading = LoadingScript.new()
	_loading.events = events
	_loading.follow(_dark)
	root_control.add_child(_loading)
	_lost_link = LostLinkScript.new()
	_lost_link.opened.connect(_on_lost_link_opened)
	root_control.add_child(_lost_link)
	root_control.move_child(_lost_link, _dark.get_index())
	_journey = JourneyScreen.new()
	root_control.add_child(_journey)
	if input != null:
		for player in PLAYER_COUNT:
			_seen_pause[player] = input.get_press_count(player, PAUSE_ACTION)
			_seen_back[player] = input.get_press_count(player, BUILDER_ACTION)
			_seen_inventory[player] = input.get_press_count(player, INVENTORY_ACTION)
			_seen_start[player] = input.get_press_count(player, START_ACTION)
			_seen_take[player] = input.get_press_count(player, TAKE_ACTION)
			_seen_alternate[player] = input.get_press_count(player, ALTERNATE_ACTION)
			_seen_extra[player] = input.get_press_count(player, EXTRA_ACTION)
			_seen_map[player] = input.get_press_count(player, MAP_ACTION)
			_dpad_pressed(player)
	# The menus' focus moves and backs, heard before any menu hears UIFocus, so it knows a press
	# was a choice or a back before that menu moves the focus in answer (ui_sounds.gd).
	_ui_sounds = UiSounds.new()
	_ui_sounds.name = "UiSounds"
	add_child(_ui_sounds)
	_ui_sounds.bind(events, ui_focus, input)
	_save_keeper = SaveKeeperScript.new()
	_save_keeper.name = "SaveKeeper"
	add_child(_save_keeper)
	_save_keeper.bind(events, get_node_or_null(^"/root/Frames") as SaveKeeperScript.FramesScript, get_node_or_null(^"/root/Registry") as RegistryScript, slots)
	# The hub's Runedust counter (MP5d) at the bottom middle, told the save's balance by the keeper.
	_save_keeper.run.refused_newer.connect(func() -> void: _moved_line.say(NEWER_SAVE_WORDS))
	_runedust = RunedustCountScript.new()
	_runedust.name = "RunedustCount"
	root_control.add_child(_runedust)
	_heartwood = HeartwoodCountScript.new()
	_heartwood.name = "HeartwoodCount"
	root_control.add_child(_heartwood)
	_save_keeper.runedust_told.connect(_on_runedust_told)
	_save_keeper.paid_back.connect(func(amount: int) -> void: _moved_line.say(PAID_BACK_WORDS % amount))
	_cheat_code = CheatCode.new()
	_cheat_code.name = "CheatCode"
	add_child(_cheat_code)
	_cheat_code.bind(events, input)
	_dev = DevMenusScript.new()
	_dev.name = "DevMenus"
	root_control.add_child(_dev)
	# Over the other menus, under the loading screen and the departure's darkening.
	root_control.move_child(_dev, _dark.get_index())
	var frames_node: Node = get_node_or_null(^"/root/Frames")
	if frames_node != null and frames_node.has_method(&"is_playing"):
		_dev.is_host = func() -> bool: return not bool(frames_node.call(&"is_playing"))
	_dev.bind(events, ui_focus, spells, input, get_node_or_null(^"/root/Registry") as RegistryScript)
	if get_node_or_null(^"/root/Hud") == self:
		# The game's own HUD alone (not a test's): the performance overlay and the panels' part.
		var overlay := PerfOverlayScript.new()
		overlay.name = "PerfOverlay"
		add_child(overlay)
		if events != null:
			ViewLater.hear(events.effects_row_changed, func(row: int) -> void: overlay.effects_row = row)
		DevView.main().add_part(&"hud", "HUD panels", _show_panels)
	_pause_menu.settings = settings
	_pause_menu.run_standing = _save_keeper.run.standing
	_pause_menu.is_host = _dev.is_host
	_moved_line = RunMovedLineScript.new()
	_moved_line.name = "RunMovedLine"
	root_control.add_child(_moved_line)
	root_control.move_child(_moved_line, _dark.get_index())
	_moved_line.bind(events, get_node_or_null(^"/root/Registry") as RegistryScript, _loading.is_up)
	_pause_menu.bind(events, ui_focus, input)
	for end in _ends:
		end.bind(input)
	for radial in _radials:
		radial.bind(events, ui_focus, spells, input)
	_card_data = ItemCardDataScript.new()
	_card_data.spells = spells
	_card_data.registry = get_node_or_null(^"/root/Registry")
	_card_data.bind(events)
	for equipment in _equipments:
		equipment.card_data = _card_data
		equipment.bind(events, ui_focus, input)
	for reward in _rewards:
		reward.card_data = _card_data
		reward.bind(events, ui_focus)
	for merge in _merges:
		merge.bind(events, ui_focus)
	for hat in _card_hats:
		hat.bind(events, ui_focus)
	for sendoff in _sendoffs:
		sendoff.registry = get_node_or_null(^"/root/Registry")
		sendoff.bind(events, ui_focus)
	for player in PLAYER_COUNT:
		for menu in _staffs_menus(player):
			menu.registry = get_node_or_null(^"/root/Registry")
			menu.bind(events, ui_focus)
	for place in _places:
		place.bind(events, ui_focus, get_node_or_null(^"/root/Registry"))
	_pause_menu.builder_options_changed.connect(_on_builder_options_changed)
	_pause_menu.reload_style_changed.connect(_on_reload_style_changed)
	# The frame rate readout: over everything, at the bottom middle.
	_fps = FpsCounterScript.new()
	_fps.name = "FpsCounter"
	root_control.add_child(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(EDGE_MARGIN))
	_fps.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fps.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fps.visible = _pause_menu.show_fps
	_pause_menu.show_fps_changed.connect(_on_show_fps_changed)
	# The online line: at the top middle, while a run is played with another machine.
	_online_line = OnlineLineScript.new()
	_online_line.name = "OnlineLine"
	root_control.add_child(_online_line)
	_online_line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, int(EDGE_MARGIN))
	_online_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_online_line.bind(events)
	# The pad line: under those, while the game waits for a seat's unplugged gamepad.
	_pad_line = PadLineScript.new()
	_pad_line.name = "PadLine"
	root_control.add_child(_pad_line)
	_pad_line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, int(EDGE_MARGIN + PAD_LINE_DROP))
	_pad_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pad_line.bind(events, input)
	# The boss bar: at the top middle, under the online line, while a boss is in play (boss plan OB16).
	_boss_bar = BossBarScript.new()
	_boss_bar.name = "BossBar"
	root_control.add_child(_boss_bar)
	_boss_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	_boss_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_bar.signs_known = _save_keeper.boss_signs_known
	_boss_bar.bind(events)
	# Under the menus and the loading screen (the pause menu's shade dims it).
	root_control.move_child(_boss_bar, _pause_menu.get_index())
	# The entrance banner: over play, under the panels and the menus (just over the vignette).
	_boss_banner = BossBannerScript.new()
	_boss_banner.name = "BossBanner"
	root_control.add_child(_boss_banner)
	root_control.move_child(_boss_banner, 1)
	_boss_banner.bind(events)
	# The boss intro's overlay: over the world, the corner panels and the bar, under the menus.
	_boss_intro = BossIntroScript.new()
	_boss_intro.name = "BossIntro"
	_boss_intro.menu_open = _pause_menu.is_open
	_boss_intro.input = input
	root_control.add_child(_boss_intro)
	root_control.move_child(_boss_intro, _pause_menu.get_index())
	_boss_intro.bind(events)
	_ending = EndingWordsScript.new()
	_ending.name = "EndingWords"
	_ending.menu_open = _pause_menu.is_open
	_ending.was_seen = _save_keeper.was_ending_seen
	_ending.tell_seen = _save_keeper.keep_ending_seen
	root_control.add_child(_ending)
	root_control.move_child(_ending, _pause_menu.get_index())
	_ending.bind(events)
	_intro_wait.bind(events)
	_intro_wait.released.connect(_boss_bar.release)
	_intro_wait.released.connect(_boss_banner.release)
	# The item hints: in the world's picture, under the panels and the builders.
	_item_hints = ItemHintsScript.new()
	_item_hints.name = "ItemHints"
	root_control.add_child(_item_hints)
	root_control.move_child(_item_hints, 1)
	_item_hints.registry = get_node_or_null(^"/root/Registry")
	_item_hints.card_data = _card_data
	_item_hints.bind(events, input, spells)
	_item_hints.covers = _map_covers
	_map_covers.bind(events)
	# The run starter's prompts: over the lit stone, with the hints.
	_stone_prompts = StonePromptsScript.new()
	_stone_prompts.name = "StonePrompts"
	root_control.add_child(_stone_prompts)
	root_control.move_child(_stone_prompts, _item_hints.get_index() + 1)
	_stone_prompts.bind(events, input)
	# The circle's line (MP13): the pacts on, under the stone's prompts.
	_pact_line = PactLineScript.new()
	_pact_line.name = "PactLine"
	root_control.add_child(_pact_line)
	root_control.move_child(_pact_line, _stone_prompts.get_index())
	_pact_line.bind(events)
	_last_door_line = LastDoorLineScript.new()
	_last_door_line.name = "LastDoorLine"
	root_control.add_child(_last_door_line)
	root_control.move_child(_last_door_line, _pact_line.get_index())
	_last_door_line.bind(events)
	_run_switch_sign = RunSwitchSignScript.new()
	_run_switch_sign.name = "RunSwitchSign"
	root_control.add_child(_run_switch_sign)
	root_control.move_child(_run_switch_sign, _pact_line.get_index())
	_run_switch_sign.bind(events)
	_boss_join_prompts = BossJoinPromptsScript.new()
	_boss_join_prompts.name = "BossJoinPrompts"
	root_control.add_child(_boss_join_prompts)
	root_control.move_child(_boss_join_prompts, _stone_prompts.get_index() + 1)
	_boss_join_prompts.bind(events, input)
	_boss_join_prompts.covers = _map_covers
	_join_selectors = JoinSelectorsScript.new()
	_join_selectors.name = "JoinSelectors"
	_join_selectors.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.add_child(_join_selectors)
	root_control.move_child(_join_selectors, _panels[0].get_index())
	_join_selectors.bind(events, input, get_node_or_null(^"/root/Registry") as RegistryScript)
	_refusal_notes = RefusalNotesScript.new()
	_refusal_notes.name = "RefusalNotes"
	root_control.add_child(_refusal_notes)
	root_control.move_child(_refusal_notes, _boss_join_prompts.get_index() + 1)
	_refusal_notes.bind(events, _panels)
	# The speech box: in the world's picture with the hints, over them.
	_speech = SpeechBoxScript.new()
	_speech.name = "SpeechBox"
	root_control.add_child(_speech)
	root_control.move_child(_speech, _item_hints.get_index() + 1)
	_speech.enabled = not CommandLine.automated()
	_speech.bind(events, input)
	_map_picker.bind(events)
	_map_full.bind(events, input)
	# The map's legend: over the map (Feel's layer, under this one), under the panels and menus.
	_map_legend = MapLegendScript.new()
	_map_legend.name = "MapLegend"
	root_control.add_child(_map_legend)
	root_control.move_child(_map_legend, _item_hints.get_index() + 1)
	_map_legend.bind(events, input)
	# The departure's darkening and the loading screen over every line and overlay made above. Over
	# them: the pause menu and the pad line, since either stops the game, and a departure from the
	# stone with it (the screen stays black until the run starts), and the frame rate readout (the
	# freeze it covers is what that counts).
	root_control.move_child(_dark, -1)
	root_control.move_child(_loading, -1)
	root_control.move_child(_journey, -1)
	_bind_journey()
	for over: Control in [_pause_menu, _pad_line, _fps]:
		root_control.move_child(over, -1)
	if events != null:
		ViewLater.hear(events.pad_wait_changed, _on_pad_wait_changed)
		ViewLater.hear(events.player_joined, _on_player_joined)
		ViewLater.hear(events.player_left, _on_player_left)
		ViewLater.hear(events.player_stats_changed, _on_stats_changed)
		ViewLater.hear(events.room_entered, _on_room_entered)
		ViewLater.hear(events.start_stone_changed, _on_start_stone_changed)
		ViewLater.hear(events.meta_told, _on_meta_told)
		ViewLater.hear(events.staff_given, _on_staff_given)
		ViewLater.hear(events.run_summary_told, _on_run_summary_told)
		ViewLater.hear(events.hub_changed, _on_hub_changed)
		ViewLater.hear(events.run_departure_changed, _on_run_departure_changed)
		ViewLater.hear(events.online_changed, _on_online_changed)
		_lost_link.bind(events, input, _loading)
		ViewLater.hear(events.staff_changed, _on_staff_changed)
		ViewLater.hear(events.inventory_announced, _on_inventory_announced)
		ViewLater.hear(events.relics_changed, _on_relics_changed)
		ViewLater.hear(events.staff_mana_changed, _on_staff_mana_changed)
		ViewLater.hear(events.staff_sigils_live, _on_staff_sigils_live)
		ViewLater.hear(events.mana_reserved, _on_mana_reserved)
		ViewLater.hear(events.cast_fizzled, _on_cast_fizzled)
		ViewLater.hear(events.stagger_changed, _on_stagger_changed)
		ViewLater.hear(events.staffs_shut, _on_staffs_shut)
		ViewLater.hear(events.run_started, _on_run_started)
		ViewLater.hear(events.run_ended, _on_run_ended)
		ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)
		ViewLater.hear(events.boss_intro_opened, _on_boss_intro_opened)
		ViewLater.hear(events.bag_changed, _on_bag_changed)
		ViewLater.hear(events.rewards_waiting_changed, _on_rewards_waiting_changed)
		ViewLater.hear(events.hud_corners_changed, _corners.set_spots)
	_quick_slots.bind(events, _panels, get_node_or_null("/root/Registry") as RegistryScript, spells)
	if ui_focus != null:
		ui_focus.opened.connect(_on_menu_opened)
		ui_focus.closed.connect(_on_menu_closed)


func _process(delta: float) -> void:
	poll(delta)
	step_hints(delta)
	_vignette.step(delta)
	# The intro plays while the tree is paused for it; a boss it held back shows once it is over.
	_boss_intro.step(delta)
	_journey.step(delta)
	var ending_was: bool = _ending.is_showing()
	_ending.step(0.0 if get_tree().paused else delta)
	if _ending.is_showing() and not ending_was:
		_close_play_menus()
	_intro_wait.settle()
	_boss_bar.step(delta)
	step_online_line()
	_pad_line.step(delta)
	step_runedust()
	if not get_tree().paused:
		# The entrance waits while the game is paused.
		_boss_banner.step(delta)
	step_staffs()
	step_corners()
	_join_selectors.step(delta, _corners.spots)
	for reward in _rewards:
		reward.step()
	for merge in _merges:
		merge.step()
	for hat in _card_hats:
		hat.step()
	for sendoff in _sendoffs:
		sendoff.step()
	for player in PLAYER_COUNT:
		for menu in _staffs_menus(player):
			menu.step()
	for place in _places:
		place.step()
	step_ends()


## Every seat's corner panel on its spot (slid there by whole pixels when it changed), and its
## builder, inventory and reward menu moved with its quarter. Called every frame; tests call it.
func step_corners() -> void:
	var view: Vector2 = (get_node("Root") as Control).size
	for player in PLAYER_COUNT:
		var panel: PlayerPanelScript = _panels[player]
		_corners.step(player, view, panel.size)
		panel.position = _corners.panel_at(player)
		_seat_panels.boxes[player] = transform * Rect2(panel.position, panel.size) if panel.visible else Rect2()
		panel.set_corner(SeatCornersScript.corner_of(_corners.spots[player]))
		var at: Vector2 = _corners.quarter_at(player)
		if at != _menus_at[player]:
			_menus_at[player] = at
			_radials[player].move_quarter(at)
			_rewards[player].move_room(reward_room(player))
			_merges[player].move_room(reward_room(player))
			_card_hats[player].move_room(reward_room(player))
			_sendoffs[player].move_room(reward_room(player))
			_places[player].move_room(reward_room(player))
			_ends[player].move_room(reward_room(player))
		# Each frame (each returns at once when unchanged): a seat joining makes the whole view a quarter.
		var room: Rect2 = select_room_in(player, view)
		_equipments[player].move_room(room)
		_dev.move_room(player, room)
		for menu in _staffs_menus(player):
			if menu.visible:
				# Also as another seat comes or goes under it.
				menu.move_room(_rack_room(player))
		_refresh_in(player, view)


## The online line at the top middle, or just under the boss bar while it hangs from the top edge, and
## the pad line under both (never over the bar or the online line, at either text size): each slid to
## its place by whole pixels (Smooth), never jumping as a boss comes and goes. Called every frame.
func step_online_line() -> void:
	var online: float = _boss_bar.size.y + ONLINE_UNDER_BOSS if _boss_bar.visible else EDGE_MARGIN
	_slide_y(_online_line, online)
	var pad: float = EDGE_MARGIN + PAD_LINE_DROP
	if _boss_bar.visible:
		pad = maxf(pad, online + _online_line.size.y + ONLINE_UNDER_BOSS)
	_slide_y(_pad_line, pad)


## `control` slid a step toward its top at `goal` (whole pixels; `SeatCorners.slide`).
static func _slide_y(control: Control, goal: float) -> void:
	var at: Vector2 = control.position
	if at.y != goal:
		control.position = SeatCornersScript.slide(at, Vector2(at.x, goal))


## Where seats' panels and menus sit (for tests and screenshots).
func get_corners() -> SeatCornersScript:
	return _corners


## Put every player's item hint over its item, and the run starter's prompts over the lit stone, as
## the camera shows it now (none outside a room, and none for a player with a menu open). Called every frame; tests call it directly.
func step_hints(delta: float) -> void:
	var menus: Array[bool] = _hint_menus
	for player in PLAYER_COUNT:
		menus[player] = not _in_room or _has_menu(player) or (_pause_menu != null and _pause_menu.is_open())
	var viewport: Viewport = get_viewport()
	var to_screen: Transform2D = viewport.get_canvas_transform() if viewport != null else Transform2D.IDENTITY
	# The layer's own way back from the screen, the world's way onto it, and the views: once for all below.
	var layer: Transform2D = transform.affine_inverse()
	var from_world: Transform2D = layer * to_screen
	var views: ScreenViews = ScreenViews.on(viewport)
	_map_covers.step(delta, layer)
	# The invitation first: whether it wants a seat's A hides that seat's item hint, which A would not take.
	_boss_join_prompts.step(delta, menus, views, layer, _under_panels(), is_inside_tree() and get_tree().paused, SeatSpots.on(viewport))
	var hidden: Array[bool] = _hints_hidden
	var invited: int = 0
	var equipped: int = 0
	for player in PLAYER_COUNT:
		# A before the item hints' (`take_owner`): the lit stone's or the invitation's, never two prompts for one A.
		hidden[player] = menus[player] or _stone_lit or _boss_join_prompts.wants(player)
		invited |= int(_boss_join_prompts.wants(player)) << player
		equipped |= int(_equipments[player].is_open()) << player
	_refusal_notes.step(delta, menus, equipped, invited)
	# While the screen is split (connected biomes CB6) each hint follows its player's own view.
	_item_hints.step(delta, hidden, from_world, views, layer)
	_stone_prompts.step(delta, menus, from_world, views, layer)
	_last_door_line.step(delta, from_world, views, layer)
	_pact_line.step(delta, from_world, views, layer)
	_run_switch_sign.step(delta, from_world, views, layer)
	for player in PLAYER_COUNT:
		# A that does something lying nowhere in the world is said over the seat's wizard.
		var does: Take = take_owner(player) if not menus[player] else Take.NONE
		if does == Take.AWAY:
			_boss_join_prompts.set_note(player, AWAY_VERB, AWAY_NAME)
		else:
			_boss_join_prompts.set_note(player, "", "")
	_speech.step(delta, menus, from_world, views, layer)
	var picking: int = 0
	var full: int = 0
	var tap_spent: int = 0
	for player in PLAYER_COUNT:
		if _map_picker.picking(player):
			picking |= 1 << player
		if _map_full.is_open(player):
			full |= 1 << player
		if _map_tap_spent(player):
			tap_spent |= 1 << player
	_map_legend.step(delta, full, picking, layer, tap_spent)


## True when a tap of seat `player`'s map button does something else now, so the peek shows no hint
## to tap: on a pad Y is also `extra`, which at an altar steps its action (and opens no large map).
func _map_tap_spent(player: int) -> bool:
	return input != null and input.is_joined(player) and input.device_of(player) != InputManagerScript.KEYBOARD \
		and _item_hints.steps_action(player)


## The pick on the large map (for tests and screenshots).
func get_map_picker() -> MapPickerScript:
	return _map_picker


## Each seat's large map (for tests and screenshots).
func get_map_full() -> MapFullScript:
	return _map_full


## The map's legend (for tests and screenshots).
func get_map_legend() -> MapLegendScript:
	return _map_legend


## The speech box (for tests and screenshots).
func get_speech_box() -> SpeechBoxScript:
	return _speech


## The item hints (for tests and screenshots).
func get_item_hints() -> ItemHintsScript:
	return _item_hints


## The run starter's prompts over the lit stone (for tests and screenshots).
func get_stone_prompts() -> StonePromptsScript:
	return _stone_prompts


## The circle's line: the pacts on, at the hub's stone (for tests and screenshots).
func get_pact_line() -> PactLineScript:
	return _pact_line


## The run switch's sign (for tests and screenshots).
func get_run_switch_sign() -> RunSwitchSignScript:
	return _run_switch_sign


## By seat, the point by its corner panel (under a top one, over a bottom one: no room under it) where its prompts stand (Root's pixels; the boss's
## invitation, `boss_join_prompts.gd`, in a picture not split). Written into one array kept.
func _under_panels() -> PackedVector2Array:
	_under_panel.resize(PLAYER_COUNT)
	for player in PLAYER_COUNT:
		var rect: Rect2 = _panels[player].get_rect()
		var below: bool = rect.end.y + UNDER_PANEL <= _panels[player].get_parent_area_size().y
		_under_panel[player] = Vector2(rect.get_center().x, rect.end.y + UNDER_PANEL if below else rect.position.y - OVER_PANEL + BossJoinPromptsScript.LIFT)
	return _under_panel


## The selectors of the seats that join (for tests and screenshots).
func get_join_selectors() -> JoinSelectorsScript:
	return _join_selectors


func get_boss_join_prompts() -> BossJoinPromptsScript:
	return _boss_join_prompts


## Why a press in play did nothing, by each seat (for tests and screenshots).
func get_refusal_notes() -> RefusalNotesScript:
	return _refusal_notes


## The menus' focus sounds (for tests).
func get_ui_sounds() -> UiSounds:
	return _ui_sounds


## Read every joined player's `pause`, `back` and `accept` presses since the last poll (several
## presses in one frame count once) and open or close menus as the top of this file says; `take`
## with no menu open does what `take_owner` says A does there; a tap of `map` opens the seat's large
## map (`map_full.gd`), `delta` real seconds after the last poll. Presses outside a room are
## dropped. Called every frame by _process; tests call it directly. One player's press never
## touches another player's menus. **Work only on change** (hud/README.md): a quiet seat
## (`_quiet_seat`) is not read, only its poll's end done.
func poll(delta: float = 1.0 / 60.0) -> void:
	if input == null:
		return
	# The press that closed the lost link's screen since the last poll was that screen's.
	var lost_link: bool = _lost_link.is_open or _lost_link_was_open
	_lost_link_was_open = _lost_link.is_open
	for player in PLAYER_COUNT:
		if _quiet_seat(player):
			polls_skipped += 1
			_end_poll(player)
			continue
		_seen_presses[player] = input.presses_of(player)
		var pause_count: int = input.get_press_count(player, PAUSE_ACTION)
		var paused_now: bool = pause_count > _seen_pause[player]
		_seen_pause[player] = pause_count
		var back_count: int = input.get_press_count(player, BUILDER_ACTION)
		var back_now: bool = back_count > _seen_back[player]
		_seen_back[player] = back_count
		var inventory_count: int = input.get_press_count(player, INVENTORY_ACTION)
		var inventory_now: bool = inventory_count > _seen_inventory[player]
		_seen_inventory[player] = inventory_count
		var start_count: int = input.get_press_count(player, START_ACTION)
		var start_now: bool = start_count > _seen_start[player]
		_seen_start[player] = start_count
		var take_count: int = input.get_press_count(player, TAKE_ACTION)
		var take_now: bool = take_count > _seen_take[player]
		_seen_take[player] = take_count
		var alternate_count: int = input.get_press_count(player, ALTERNATE_ACTION)
		var alternate_now: bool = alternate_count > _seen_alternate[player]
		_seen_alternate[player] = alternate_count
		var extra_count: int = input.get_press_count(player, EXTRA_ACTION)
		var extra_now: bool = extra_count > _seen_extra[player]
		_seen_extra[player] = extra_count
		var map_count: int = input.get_press_count(player, MAP_ACTION)
		var map_now: bool = map_count > _seen_map[player]
		_seen_map[player] = map_count
		var dpad: int = _dpad_pressed(player)
		if lost_link:
			# Its buttons alone are pressed.
			_end_poll(player)
			continue
		if _join_selectors.is_open(player):
			# It chooses its wizard: its presses are the selector's alone.
			_end_poll(player)
			continue
		var had_menu: bool = _had_menu[player]
		# Back and Start on a gamepad act as let go where they would open a menu, so holding both for the
		# developer menu opens neither (`menus/dev/dev_combo.gd`).
		var gated: Array[bool] = _dev.gate(player, paused_now, inventory_now, input.is_joined(player) and not had_menu and not _has_menu(player) and not _pause_menu.is_open())
		paused_now = gated[0]
		inventory_now = gated[1]
		if _map_full.is_open(player):
			# The large map holds the seat's input, as a menu does: its presses are the map's alone.
			_poll_full_map(player, start_now or take_now, back_now or paused_now or inventory_now, map_now, delta)
			if paused_now and not take_now and not _map_full.is_open(player) and input.is_joined(player) and _may_open_menu(player, false):
				# Start closes the map and opens the pause menu on the same press, as from play (where the
				# seat may open a menu: not down, no intro; never with a teleport's A in the same poll).
				_on_pause_pressed(player)
			_end_poll(player)
			continue
		_map_picker.poll(player, false, Vector2.ZERO, false)
		if dpad != 0 and input.is_joined(player) and _may_open_menu(player, had_menu) and events != null:
			# A d-pad arm in play uses the item bound to it (the owner, 2026-11-20), the peek held or not.
			for slot in InputManagerScript.QUICK_ACTIONS.size():
				if dpad & (1 << slot) != 0:
					events.quick_use_requested.emit(player, slot)
		if input.is_joined(player):
			if _journey.is_showing():
				# A hurries the party on, whoever's it is.
				if start_now and not _pause_menu.is_open():
					_journey.press()
			elif _boss_intro.is_showing():
				# A is the intro's while it shows, its leaving too (it asks whether the pause menu is open), so
				# an A mashed through it takes nothing and opens nothing as it goes.
				if start_now and _boss_intro.is_open() and not had_menu and not _has_menu(player):
					_boss_intro.press(player)
			elif _ending.is_showing():
				# The run's ending: accept skips it for one who has seen it, and does nothing else.
				if start_now and not had_menu and not _has_menu(player):
					_ending.press(player)
			elif (take_now or back_now) and _ends[player].is_open() and not had_menu and not _has_menu(player) and not _pause_menu.is_open():
				# The seat's end panel (run loop RL9): its A closes it and still does what A does there (a pick
				# at the Armory, an item taken), so no press is lost to it; its B closes it and opens nothing.
				_ends[player].close_panel()
				if take_now and events != null:
					_take(player, take_owner(player, start_now))
				back_now = false
			elif take_now and not had_menu and not _has_menu(player) and not _pause_menu.is_open() and events != null:
				# The pickup key alone (A on a pad; F or Enter, never Space, which casts: the owner's playtest of
				# 2026-12-04), so a cast never does what A does in play.
				_take(player, take_owner(player, start_now))
			if alternate_now and not had_menu and not _has_menu(player) and not _pause_menu.is_open() and not _picture_held():
				_item_hints.cycle(player)
			if extra_now and not had_menu and not _has_menu(player) and not _pause_menu.is_open() and not _picture_held():
				# Not kept from the map: on a pad Y is the map's button too, so a Y that steps an
				# altar's action opens no large map (its hold still peeks).
				if _item_hints.step_action(player) and map_now:
					_map_full.spoil(player)
			if (paused_now or inventory_now) and _ends[player].is_open():
				# Start or Select over the end panel: it rolls up under the menu they open.
				_ends[player].close_panel()
			if paused_now:
				_on_pause_pressed(player)
			elif inventory_now and _close_own_menu(player, false):
				# Select closes the seat's own menu open, as Start does (its Select menu's tabs are its own).
				pass
			elif back_now and _may_open_menu(player, had_menu):
				_radials[player].open_builder()
			elif inventory_now and _may_open_menu(player, had_menu):
				# Select opens its menu on the tab last shown (the owner, 2026-12-16; Equipment first).
				_open_select_menu(player)
			elif _rewards[player].wants_open() and _may_open_menu(player, had_menu):
				# A refused pick (or a reroll of another count) opens again once the seat is free for it.
				_open_reward(player, _rewards[player].wanted())
		# A tap of the map's button opens the large map (`map_full.gd`); its hold is Feel's peek.
		_map_full.poll(player, map_now, input.is_held(player, MAP_ACTION), _may_open_map(player, had_menu), delta)
		# The developer menu's hidden combo (`menus/dev/`): it opens as the hold fills.
		_dev.poll_seat(player, _may_open_menu(player, had_menu), select_room(player), delta)
		_end_poll(player)


## True when seat `player`'s whole poll would do nothing this frame: no press of theirs since its last
## whole poll (`InputManager.presses_of`), and nothing of theirs under way by itself: no large map
## open or pick shown, no tap or hold of `map` timed, the developer combo at rest, no reward menu
## waiting to open. The presses read and the rest then change nothing, so only `_end_poll` is left.
func _quiet_seat(player: int) -> bool:
	return not poll_every_frame and input.presses_of(player) == _seen_presses[player] and not _map_full.is_open(player) \
		and _map_full.is_idle(player) and not _map_picker.picking(player) and _dev.is_idle(player) and not _rewards[player].wants_open()


## The end of seat `player`'s poll, whatever it did: its menus noted, its online mark set.
func _end_poll(player: int) -> void:
	_had_menu[player] = _has_menu(player)
	# A seat in the game with no device of this machine on it is played on another one. Asked
	# of the input layer each frame: a device handed over or mirrored sends no event.
	_panels[player].set_online(_online and _joined[player] and not _plays_here(player))


## Seat `player`'s poll while its large map is open (`map_full.gd`): its menu stepper (the d-pad, the
## left stick or the move keys, `MapFull.step`) steps the pick (`map_picker.gd`), A (`take_now`) asks
## the teleport and closes the map, B, Start or Select (`close_now`) closes it, and so does a press of
## the map's button (`map_now`) as it is let go. Nothing else of the seat's is done meanwhile.
func _poll_full_map(player: int, take_now: bool, close_now: bool, map_now: bool, delta: float) -> void:
	var way := Vector2(_map_full.step(player, delta))
	if close_now or not input.is_joined(player):
		_map_full.close(player)
	elif _map_picker.poll(player, true, way, take_now):
		_map_full.close(player)
	else:
		_map_full.poll(player, map_now, input.is_held(player, MAP_ACTION), false, delta)
	if not _map_full.is_open(player):
		_map_picker.poll(player, false, Vector2.ZERO, false)


## What seat `player`'s A does in play now (`Take`), first to last: the lit stone starts the run, the
## boss's invitation, the item hints' thing in reach (a ground item, a shop's, the seat's own reward
## item, a Spellmerger's stone, the Magician's hat, an Armory stand, a hub place), an offer lying
## nowhere, the guide's speech box. One answer for the press (`poll`) and for what the prompts show
## (`step_hints`), so A always does what the screen says. `accept_too`: the press is also `accept` (a
## pad's A, Enter), which reads the guide's line on first while it talks, before a hub place's menu.
func take_owner(player: int, accept_too: bool = false) -> Take:
	if _stone_lit:
		return Take.STONE
	if _boss_join_prompts.wants(player):
		return Take.BOSS_JOIN
	var downed: bool = _panels[player].is_downed()
	if _item_hints.item_of(player) >= 0:
		return Take.ITEM
	if _item_hints.shelf_of(player) >= 0:
		return Take.SHELF
	if _item_hints.reward_of(player) >= 0 and not downed:
		return Take.REWARD
	if _item_hints.merger_of(player) and not downed:
		return Take.MERGER
	if _item_hints.card_hat_of(player) and not downed:
		return Take.HAT
	if _item_hints.sendoff_of(player) and not downed:
		return Take.SENDOFF
	if _item_hints.armory_of(player) != &"":
		return Take.ARMORY
	if _item_hints.place_of(player) != &"" and not (accept_too and _speech.is_talking()):
		return Take.PLACE
	if _rewards[player].waiting_away() > 0 and _in_room and not downed:
		return Take.AWAY
	if _speech.wants_accept(player):
		return Take.SPEECH
	return Take.NONE


## Seat `player`'s A does `does` (`take_owner`).
func _take(player: int, does: Take) -> void:
	match does:
		Take.STONE:
			events.run_requested.emit(player)
		Take.BOSS_JOIN:
			# The boss's invitation (open-world OW12): the seat's wizard teleports in.
			events.boss_join_requested.emit(player)
		Take.ITEM:
			events.item_take_requested.emit(player, _item_hints.item_of(player))
		Take.SHELF:
			# A shop's item (or reroll sign): A buys it (connected biomes CB11's follow-up); at an altar, A
			# does the action Y stepped to (RL4: a sale, a reward reroll of the altar).
			_do_shelf_action(player)
		Take.REWARD:
			# The seat's own reward item where its body stands opens its pick (the owner, 2026-11-19).
			_open_reward(player, _item_hints.reward_of(player))
		Take.MERGER:
			# A Spellmerger's stone with a pair to merge (run loop RL6b): the seat's own merge menu.
			_open_merge(player)
		Take.HAT:
			# The Magician's hat (his card trick): the seat's own menu of its bag's cards.
			_open_card_hat(player)
		Take.SENDOFF:
			# A Sendoff's slingshot (kept staffs KS3): the seat's own menu of its staffs.
			_open_sendoff(player)
		Take.ARMORY:
			# An Armory stand in the hub (run loop RL8): its starter build for the next run.
			events.starter_pick_requested.emit(player, _item_hints.armory_of(player))
		Take.PLACE:
			# A hub place (meta progression MP6: the Runekeeper): the seat's own menu of it.
			_open_place(player)
		Take.AWAY:
			# An offer lying nowhere (rolled while away): A anywhere opens it.
			_open_reward(player)
		Take.SPEECH:
			# Last of all: the guide's speech box (its next line, or beside it the intro again).
			_speech.press(player)


## Seat `player`'s A at the shop thing its hint shows: the action the hint shows (`ItemHints.shelf_action`):
## a buy (`shelf_buy_requested`), an altar's reward reroll (`altar_reroll_requested`) or a sale
## (`card_sell_requested`, the card at its level: run loop RL6a).
func _do_shelf_action(player: int) -> void:
	var action: Dictionary = _item_hints.shelf_action(player)
	match StringName(action.get("what", &"")):
		ItemHintsScript.BUY_ACTION:
			events.shelf_buy_requested.emit(player, int(action["item"]))
		ItemHintsScript.REROLL_ACTION:
			events.altar_reroll_requested.emit(player, int(action["altar"]))
		ItemHintsScript.SELL_ACTION:
			events.card_sell_requested.emit(player, StringName(action.get("id", &"")), int(action.get("level", CardLevels.FIRST)))


## The d-pad arms (`quick_*`) seat `player` pressed since the last poll, a bit a slot (several presses
## of one arm count once).
func _dpad_pressed(player: int) -> int:
	var fresh: int = 0
	for slot in InputManagerScript.QUICK_ACTIONS.size():
		var count: int = input.get_press_count(player, InputManagerScript.QUICK_ACTIONS[slot])
		if count > _seen_quick[player * 4 + slot]:
			fresh |= 1 << slot
		_seen_quick[player * 4 + slot] = count
	return fresh


## Whether seat `player` is played on this machine: a real device sits on it (another machine's
## seat is a virtual device here, as a bot's is; `core/input`).
func _plays_here(player: int) -> bool:
	return input.is_joined(player) and not InputManagerScript.is_virtual(input.device_of(player))


## Playing with other machines began or ended (`online_changed`): the seats are marked only while
## it lasts (a room open or a run played), so offline a bot's or a recording's seat is not called
## online.
func _on_online_changed(phase: StringName, _code: String, _reason: StringName, _facts: Dictionary) -> void:
	_online = phase == EventsScript.ONLINE_CODE or phase == EventsScript.ONLINE_LINKED or phase == EventsScript.ONLINE_PLAYING


## Whether `player` may open their builder or inventory now: in a room, no menu of theirs open at
## this poll or the one before (`had_menu`: the press that closed one never opens another), the
## pause menu closed and not down.
func _may_open_menu(player: int, had_menu: bool) -> bool:
	return not had_menu and not _has_menu(player) and _in_room and not _pause_menu.is_open() and not _panels[player].is_downed() and not _picture_held()


## A picture holds the screen and its presses: a boss's intro or the run's ending.
func _picture_held() -> bool:
	return _journey.is_showing() or _boss_intro.is_showing() or _ending.is_showing()


## The journey's screen over the loading screen: what it needs of the party, and the loading screen's word.
func _bind_journey() -> void:
	_journey.party = _party
	_journey.opened.connect(_close_play_menus)
	_journey.loading_is_up = func() -> bool: return _loading.visible
	_journey.is_held = _pause_menu.is_open
	_journey.settings = settings if settings != null else SettingsFile.new()
	_journey.enabled = not CommandLine.automated()
	_journey.bind(events, get_node_or_null(^"/root/Registry") as RegistryScript)
	_loading.may_show = _journey.let_go
	_loading.stays = _journey.is_covering
	_loading.is_quiet = _journey.is_due
	_lost_link.is_under = _journey.is_showing


## The seats that play now.
func _party() -> Array[int]:
	var out: Array[int] = []
	for player in PLAYER_COUNT:
		if _joined[player]:
			out.append(player)
	return out


## Whether seat `player` may open its large map now: as it may open a menu (`_may_open_menu`), and
## joined with its input held by nothing.
func _may_open_map(player: int, had_menu: bool) -> bool:
	return _may_open_menu(player, had_menu) and input.is_joined(player) and not input.is_captured(player)


## Whether `player` has a menu open: their builder, their inventory, their large map, or the pause
## menu they work.
func _has_menu(player: int) -> bool:
	return _map_full.is_open(player) or _radials[player].is_open() or _equipments[player].is_open() or _rewards[player].is_open() or _merges[player].is_open() or _card_hats[player].is_open() or _sendoffs[player].is_open() or _racks[player].is_open() or _smiths[player].is_open() or _places[player].is_open() or _dev.is_open(player) or _pause_menu.owner_player == player




## Open seat `player`'s reward menu on its offer `offer` (-1: its oldest lying nowhere), its cards laid out in their quarter of the view while several
## play, so four open at once never cover each other (a quarter is inside the seat's own cell of a
## split screen, CB6), or in the whole view for one player.
func _open_reward(player: int, offer: int = -1) -> void:
	var reward: RewardMenuScript = _rewards[player]
	reward.room = reward_room(player)
	reward.open_menu(offer)


## Open seat `player`'s merge menu (run loop RL6b), in the room its reward menu would lie in.
func _open_merge(player: int) -> void:
	var merge: MergeMenuScript = _merges[player]
	merge.room = reward_room(player)
	merge.open_menu()


## Open seat `player`'s menu at the Magician's hat, in the room its reward menu would lie in.
func _open_card_hat(player: int) -> void:
	var hat: CardHatMenuScript = _card_hats[player]
	hat.room = reward_room(player)
	hat.open_menu()


## Open seat `player`'s menu at a Sendoff's slingshot, in the room its reward menu would lie in.
func _open_sendoff(player: int) -> void:
	var sendoff: SendoffMenuScript = _sendoffs[player]
	sendoff.room = reward_room(player)
	sendoff.open_menu()


## Open seat `player`'s menu at the hub place it stands at (meta progression MP6), in the room its
## reward menu would lie in.
func _open_place(player: int) -> void:
	for menu in _staffs_menus(player):
		if _item_hints.place_of(player) == menu.place_id():
			menu.room = _rack_room(player)
			menu.open_menu()
			return
	var place: PlaceMenuScript = _places[player]
	place.room = reward_room(player)
	place.open_menu()


## Seat `player`'s menus over the save's staffs: at the rack, and at the Staffsmith.
func _staffs_menus(player: int) -> Array[StaffsMenuScript]:
	return _over_staffs[player]


## The room seat `player`'s menus over the save's staffs lie in: the lower half of its reward menu's side, below the rack, where no other seat
## in play has it; else its reward menu's.
func _rack_room(player: int) -> Rect2:
	var room: Rect2 = reward_room(player)
	for other in PLAYER_COUNT:
		if other != player and _joined[other]:
			var theirs: Rect2 = reward_room(other)
			if theirs.position.y > room.position.y and theirs.get_center().x > room.position.x and theirs.get_center().x < room.end.x:
				return room
	var height: float = (get_node("Root") as Control).size.y
	return Rect2(room.position.x, floorf(height * 0.5), room.size.x, ceilf(height * 0.5) - REWARD_CORNER_BAND)


## The place menu of seat `player` (for tests and screenshots).
func get_place(player: int) -> PlaceMenuScript:
	return _places[player]


## The rack's menu of seat `player` (for tests and screenshots).
func get_rack(player: int) -> RackMenuScript:
	return _racks[player]


## The Staffsmith's menu of seat `player` (for tests and screenshots).
func get_smith(player: int) -> SmithMenuScript:
	return _smiths[player]


## The Sendoff's menu of seat `player` (for tests and screenshots).
func get_sendoff(player: int) -> SendoffMenuScript:
	return _sendoffs[player]


## The card trick's menu of seat `player` (for tests and screenshots).
func get_card_hat(player: int) -> CardHatMenuScript:
	return _card_hats[player]


## The merge menu of seat `player` (for tests and screenshots).
func get_merge(player: int) -> MergeMenuScript:
	return _merges[player]


## The room seat `player`'s reward menu lays its cards out in (view pixels).
func reward_room(player: int) -> Rect2:
	var view: Vector2 = (get_node("Root") as Control).size
	if _joined.count(true) <= 1:
		return Rect2(Vector2(0.0, REWARD_CORNER_BAND), view - Vector2(0.0, REWARD_CORNER_BAND * 2.0))
	var quarter: Vector2 = (view * 0.5).floor()
	# Its seat's quarter now (its own corner's, or its pane's on the equal split: `_corners`).
	var origin: Vector2 = _corners.quarter_at(player) if _menus_at[player].is_finite() else SeatCornersScript.quarter_origin(player, view)
	# The panels' band at the top row's top, none at the bottom row's, in between while sliding (so
	# an open menu moves with its quarter, never jumping by the band).
	var top: float = roundf(REWARD_CORNER_BAND * (1.0 - clampf(origin.y / maxf(quarter.y, 1.0), 0.0, 1.0)))
	return Rect2(origin + Vector2(0.0, top), quarter - Vector2(0.0, REWARD_CORNER_BAND))


## The reward menus keep off the band of the screen's top and bottom edges the corner panels sit in.
const REWARD_CORNER_BAND: float = 32.0


## The reward menu of seat `player` (for tests and screenshots).
func get_reward(player: int) -> RewardMenuScript:
	return _rewards[player]


## A bag of the seat's shown body changed: its currency bag is the purse's coins, its keys and its
## reward rerolls.
func _on_bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, _capacity: int, _levels: PackedInt32Array) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	if bag != ItemKinds.bag_of(ItemKinds.COIN):
		return
	var at: int = ids.find(CoinBase.ID)
	_coins[player] = counts[at] if at >= 0 and at < counts.size() else 0
	_panels[player].set_purse(_coins[player], _unspent[player])
	_panels[player].set_keys(_count_in(ids, counts, KeyBase.ID), false)
	_panels[player].set_rerolls(_count_in(ids, counts, RerollBase.REWARD), false)


## The count of `id` in a bag's `ids` and `counts` (0 when it holds none).
static func _count_in(ids: Array[StringName], counts: PackedInt32Array, id: StringName) -> int:
	var at: int = ids.find(id)
	return counts[at] if at >= 0 and at < counts.size() else 0


func _on_rewards_waiting_changed(player: int, offers: Array[Dictionary]) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		# What A anywhere opens: an offer lying as an item waits in its room, its chest says so.
		var away: int = 0
		for offer: Dictionary in offers:
			if not bool(offer.get("lying", false)):
				away += 1
		_unspent[player] = away
		_panels[player].set_purse(_coins[player], away)


## `pause`: close the player's open menu, or open the pause menu for them. Another seat's `pause`
## while the pause menu is open is told whose it is (`PadLine.tell_menu_owner`).
func _on_pause_pressed(player: int) -> void:
	if _close_own_menu(player, true):
		return
	if _pause_menu.is_open():
		_pad_line.tell_menu_owner(_pause_menu.owner_player)
	elif _in_room:
		_pause_menu.open_menu(player)


## Close seat `player`'s own menu open, if any (its builder, Select menu, reward, merge or place menu,
## developer menu, large map, or the pause menu it works); true when one closed. `select_menu` false
## leaves its Equipment panel be: Select is that panel's own there.
func _close_own_menu(player: int, select_menu: bool) -> bool:
	if _radials[player].is_open():
		_radials[player].close_builder()
	elif select_menu and _equipments[player].is_open():
		_equipments[player].close_equipment()
	elif _rewards[player].is_open():
		_rewards[player].close_menu()
	elif _merges[player].is_open():
		_merges[player].close_menu()
	elif _card_hats[player].is_open():
		_card_hats[player].close_menu()
	elif _sendoffs[player].is_open():
		_sendoffs[player].close_menu()
	elif _racks[player].is_open():
		_racks[player].close_menu()
	elif _smiths[player].is_open():
		_smiths[player].close_menu()
	elif _places[player].is_open():
		_places[player].close_menu()
	elif _dev.is_open(player):
		_dev.close(player)
	elif _map_full.is_open(player):
		_map_full.close(player)
	elif _pause_menu.is_open() and _pause_menu.owner_player == player:
		_pause_menu.close_menu()
	else:
		return false
	return true


## The seats the game waits for (their gamepad is unplugged; `pad_wait_changed`). A waiting seat
## cannot work a menu, so whatever it had open closes (its builder, or the pause menu, which another
## player may then open), as when a device left; the pause menu offers "Leave game" for the waiting
## seats of this machine (another machine's are its own to let go).
func _on_pad_wait_changed(seats: int) -> void:
	var here: int = 0
	for player in PLAYER_COUNT:
		if seats & (1 << player) == 0:
			continue
		if ui_focus != null:
			ui_focus.close(player)
		if input != null and input.is_waiting(player):
			here |= 1 << player
	_pause_menu.set_waiting_seats(here)


## The pad line (for tests and screenshots).
func get_pad_line() -> PadLineScript:
	return _pad_line


## The pause menu (for tests and screenshots).
func get_pause_menu() -> PauseMenuScript:
	return _pause_menu


## The radial builder of `player`, or null for a bad index.
func get_radial(player: int) -> RadialScript:
	if player < 0 or player >= PLAYER_COUNT:
		return null
	return _radials[player]


## The developer menus and their combo (`menus/dev/`; for tests and screenshots).
## The developer's view's `hud` part: the panels and menus (Root) drawn or not.
func _show_panels(on: bool) -> void:
	var root_control := get_node_or_null(^"Root") as Control
	if on:
		DevView.show_again(root_control, &"hud")
	else:
		DevView.hide(root_control, &"hud")


func get_dev_menus() -> DevMenusScript:
	return _dev


## The Equipment panel of `player`, or null for a bad index.
func get_equipment(player: int) -> EquipmentScript:
	if player < 0 or player >= PLAYER_COUNT:
		return null
	return _equipments[player]


## Open seat `player`'s Equipment panel in its room.
func _open_select_menu(player: int) -> void:
	_equipments[player].move_room(select_room(player))
	_equipments[player].open_equipment()


## Where seat `player`'s Equipment panel lies: the whole view with one
## player, else the seat's quarter (its own corner's, or its pane's on the equal split).
func select_room(player: int) -> Rect2:
	return select_room_in(player, (get_node("Root") as Control).size)


## `select_room` on a view of `view` pixels (`step_corners` has it at hand).
func select_room_in(player: int, view: Vector2) -> Rect2:
	if _joined.count(true) <= 1:
		return Rect2(Vector2.ZERO, view)
	var origin: Vector2 = _corners.quarter_at(player) if _menus_at[player].is_finite() else SeatCornersScript.quarter_origin(player, view)
	return Rect2(origin, (view * 0.5).floor())



## The pause menu's builder switches: the radial's ring and what a full slot does.
func _on_builder_options_changed(ring: PauseMenuScript.Ring, push: bool) -> void:
	for builder in _radials:
		builder.layout = RadialScript.Layout.KIND if ring == PauseMenuScript.Ring.ONE_KIND else RadialScript.Layout.ALL
		builder.put = RadialScript.Put.PUSH if push else RadialScript.Put.REPLACE
		# Each radial its own style object: they keep per-player state.
		match ring:
			PauseMenuScript.Ring.ZOOM:
				builder.ring_picker = RingZoomScript.new()
			PauseMenuScript.Ring.KINDS_HOLD:
				builder.ring_picker = RingKindsScript.new(RingKindsScript.Enter.HOLD)
			PauseMenuScript.Ring.KINDS_DEPTH:
				builder.ring_picker = RingKindsScript.new(RingKindsScript.Enter.DEPTH)
			_:
				builder.ring_picker = null


## The pause menu's reload switch: every panel's staff rows show the delay on the button glyph,
## or on the next cast.
func _on_reload_style_changed(on_button: bool) -> void:
	var style: StaffRowScript.Style = StaffRowScript.Style.BUTTON if on_button else StaffRowScript.Style.NEXT_CAST
	for panel in _panels:
		panel.set_reload_style(style)


func _on_show_fps_changed(on: bool) -> void:
	_fps.visible = on
	if on:
		_fps.refresh()


## The frame rate readout (for tests and screenshots).
func get_fps_counter() -> FpsCounterScript:
	return _fps


## The boss bar and the entrance banner (for tests).
func get_boss_bar() -> BossBarScript:
	return _boss_bar


func get_boss_banner() -> BossBannerScript:
	return _boss_banner


## The boss intro's overlay (for tests and screenshots).
func get_boss_intro() -> BossIntroScript:
	return _boss_intro


## A boss's intro opened: every builder and inventory closes, so A is only the
## intro's (the pause menu stays as it is).
func _on_boss_intro_opened(_actor: int, _boss_name: String, _lore: String, _intro: BossIntro, _page: int, _fresh: bool) -> void:
	_close_play_menus()


## The link was lost: nothing stands open under the screen that says so.
func _on_lost_link_opened() -> void:
	_close_play_menus()
	_pause_menu.close_menu()
	_journey.put_away()


## Every seat's own menus close (a picture takes the screen).
func _close_play_menus() -> void:
	for player in PLAYER_COUNT:
		_map_full.close(player)
		_radials[player].close_builder()
		_equipments[player].close_equipment()
		_dev.close(player)
		_rewards[player].close_menu()
		_merges[player].close_menu()
		_card_hats[player].close_menu()
		_sendoffs[player].close_menu()
		_racks[player].close_menu()
		_smiths[player].close_menu()
		_places[player].close_menu()


## The red vignette (for tests).
func get_vignette() -> VignetteScript:
	return _vignette


## The panel of `player`, or null for a bad index.
func get_panel(player: int) -> PlayerPanelScript:
	if player < 0 or player >= PLAYER_COUNT:
		return null
	return _panels[player]


## A corner panel shows while its player is in a room, except while their radial builder,
## inventory or reward menu is open over it: the menu shows the bars itself, so its column can sit where the panel
## was (owner, 2026-10-31, docs/milestones/M2-builder-tree.md); a menu open in another quarter than
## its panel leaves the panel shown (the owner, 2026-11-20: hidden only if it would be covered).
## The menus are shown before they open and hidden before they close, so `visible` is already right
## when UIFocus says so; `step_corners` asks again each frame (panels and quarters slide, a reward
## menu unrolls).
func _refresh(player: int) -> void:
	_refresh_in(player, (get_node("Root") as Control).size)


## `_refresh` on a view of `view` pixels (`step_corners` has it at hand).
func _refresh_in(player: int, view: Vector2) -> void:
	_panels[player].visible = _in_room and _joined[player] and not _covered(player, view) and not _join_selectors.is_open(player)


## True while seat `player`'s open builder, inventory or reward menu lies over its corner panel, on
## a view of `view` pixels: a reward menu by its whole laid-out height (so rolling up and down for a
## reroll never shows the panel between), a builder or inventory by its quarter, and while panel
## and quarter slide (their paths differ) the panel stays hidden under them.
func _covered(player: int, view: Vector2) -> bool:
	var panel: PlayerPanelScript = _panels[player]
	var at := Rect2(panel.position, panel.size)
	var reward: RewardMenuScript = _rewards[player]
	if reward.visible and Rect2(reward.position, Vector2(reward.size.x, reward.full_height())).intersects(at):
		return true
	var merge: MergeMenuScript = _merges[player]
	if merge.visible and Rect2(merge.position, merge.size).intersects(at):
		return true
	var hat: CardHatMenuScript = _card_hats[player]
	if hat.visible and Rect2(hat.position, hat.size).intersects(at):
		return true
	var sendoff: SendoffMenuScript = _sendoffs[player]
	if sendoff.visible and Rect2(sendoff.position, sendoff.size).intersects(at):
		return true
	for menu in _staffs_menus(player):
		if menu.visible and Rect2(menu.position, menu.size).intersects(at):
			return true
	var place: PlaceMenuScript = _places[player]
	if place.visible and Rect2(place.position, place.size).intersects(at):
		return true
	# The Equipment panel while open (fading out, the corner panel shows again under it), by the panel's
	# own rect.
	var equipment: EquipmentScript = _equipments[player]
	if equipment.is_open() and Rect2(equipment.position + equipment.panel_rect().position, equipment.panel_rect().size).intersects(at):
		return true
	var dev: Control = _dev.menu(player)
	if dev.is_open() and Rect2(dev.position, dev.size).intersects(at):
		return true
	if not _radials[player].visible:
		return false
	if _corners.is_sliding(player):
		return true
	var origin: Vector2 = _menus_at[player] if _menus_at[player].is_finite() else SeatCornersScript.quarter_origin(player, view)
	return menu_covers(origin, view, at)


## True when a builder or inventory laid in the quarter at `origin` of a view of `view` pixels lies
## over a panel at `panel` (they fill their quarter).
static func menu_covers(origin: Vector2, view: Vector2, panel: Rect2) -> bool:
	return Rect2(origin, (view * 0.5).floor()).intersects(panel)


func _on_player_joined(player: int) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_joined[player] = true
	_pause_menu.refresh()
	_refresh(player)


func _on_player_left(player: int) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	_joined[player] = false
	_pause_menu.refresh()
	_panels[player].reset()
	_panels[player].clear_staffs()
	_ends[player].close_panel()
	_refresh(player)


## The hub's stone lit or out: while lit, a seat's `take` with no menu open starts the run.
func _on_start_stone_changed(standing: int, _wizards: int, lit: bool) -> void:
	_stone_lit = lit
	if standing > 0:
		# Anyone stepping on the teleporter closes every end panel (run loop RL9).
		close_ends()


func _on_room_entered(_room_id: StringName, _room: int) -> void:
	_in_room = true
	for player in PLAYER_COUNT:
		_refresh(player)


## A staff was built or changed: its row shows the plan's cast sequence, with each card's icon
## asked of `Spells` once here (never per frame).
func _on_staff_changed(player: int, staff: int, plan: Dictionary) -> void:
	if player < 0 or player >= PLAYER_COUNT:
		return
	var icons: Array[Texture2D] = []
	for id: Variant in plan.get("cards", []):
		var card: StringName = StringName(id)
		icons.append(spells.component_icon_for(card, StaffRowScript.ICON) if spells != null and card != &"" else null)
	# Its sigils' icons (staff-language L4), from their content, once here.
	var sigil_icons: Array[Texture2D] = []
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	for id: Variant in plan.get("sigils", []):
		var sigil: ItemContent = ItemKinds.content(ItemKinds.SIGIL, StringName(id), registry) as ItemContent
		sigil_icons.append(IconDetail.fitting(sigil.icon, sigil.icon_small, StaffRowScript.ICON) if sigil != null else null)
	_panels[player].set_staff_plan(staff, plan, icons, sigil_icons, _signs_of(plan, registry))


## The small signs on the tile of a staff that copies (`plan` has `copied`): the sigil that copies, then
## the held spell's first element that is not wasted (null for none); none for a staff of its own cards.
func _signs_of(plan: Dictionary, registry: RegistryScript) -> Array[Texture2D]:
	var signs: Array[Texture2D] = []
	if not plan.get("copied", false) or spells == null:
		return signs
	signs.resize(2)
	for id: Variant in plan.get("sigils", []):
		var sigil: SigilBase = ItemKinds.content(ItemKinds.SIGIL, StringName(id), registry) as SigilBase
		if sigil != null and sigil.copies():
			signs[0] = IconDetail.fitting(sigil.icon, sigil.icon_small, StaffRowScript.ICON)
	var cards: Array = plan.get("cards", [])
	for cast: Dictionary in plan.get("casts", []):
		for slot: int in cast.get("slots", PackedInt32Array()):
			if signs[1] == null and slot >= 0 and slot < cards.size() and not (cast.get("wasted", {}) as Dictionary).has(slot) \
					and spells.component_kind(StringName(cards[slot])) == &"element":
				signs[1] = spells.component_icon_for(StringName(cards[slot]), StaffRowScript.ICON)
	return signs


## A staff's sigils began or stopped holding (staff-language L4): its row's sigils glow, or stop.
func _on_staff_sigils_live(player: int, staff: int, on: bool) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_panels[player].set_sigils_live(staff, on)


## Each shown panel's staff rows get their staff's next cast and delay left from `Spells`' view
## (`SpellsView`, core/spells/spells_view.gd: plain numbers; nothing allocated). Called every frame
## by _process; tests call it directly.
func step_staffs() -> void:
	if spells == null:
		return
	var seen: SpellsView = spells.view
	for player in PLAYER_COUNT:
		var panel: PlayerPanelScript = _panels[player]
		if not panel.visible:
			continue
		# Spells keeps staffs by caster (actors G3b): the body the seat drives, else its wizard.
		var actor: int = seen.shown_of_seat(player)
		# Its wards (RL7b, RL7c), as the shown body's relics' summary says them.
		var signs: int = _relic_signs.get(actor, 0)
		if signs != _signs_told[player]:
			panel.set_wards(signs, false)
			_signs_told[player] = signs
		# Its stagger meter (the line eases by itself; a value told again draws nothing).
		panel.set_stagger(_staggers.get(actor, 0.0))
		var shut: float = _shut_whole[player]
		for staff in PlayerPanelScript.STAFF_COUNT:
			# The cast a press would fire with the staff's mana (one it cannot pay is skipped;
			# docs/milestones/cast-timing.md); unknown until the staff's mana was told.
			var mana: float = _staff_mana[player * PlayerPanelScript.STAFF_COUNT + staff]
			var firing: int = StaffRowScript.FIRING_UNKNOWN
			if is_finite(mana):
				firing = seen.firing_cast(actor, staff, maxf(mana - _staff_reserved[player * PlayerPanelScript.STAFF_COUNT + staff], 0.0))
			var left: float = seen.cooldown_left(actor, staff)
			if shut > 0.0:
				panel.set_staff_timing(staff, seen.cast_index(actor, staff), maxf(left, _shut_left[player]), false, firing, maxf(left, shut))
			else:
				panel.set_staff_timing(staff, seen.cast_index(actor, staff), left, seen.is_winding(actor, staff), firing)


## The stagger meter of the actor `actor` changed (`stagger_changed`, a told kind's: a wizard's).
func _on_stagger_changed(actor: int, share: float, _mark_share: float, _dazed: bool) -> void:
	if share > 0.0:
		_staggers[actor] = share
	else:
		_staggers.erase(actor)


## All of seat `player`'s staffs are shut for `left` more seconds of `whole` (`staffs_shut`; 0, 0: they are open).
func _on_staffs_shut(player: int, left: float, whole: float) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_shut_left[player] = left
		_shut_whole[player] = whole


## A new run starts with no room entered yet: panels wait for `room_entered`.
func _on_run_started(_player_count: int) -> void:
	_reset_all()
	_staggers.clear()
	_shut_left.fill(0.0)
	_shut_whole.fill(0.0)
	_staff_mana.fill(INF)
	_staff_reserved.fill(0.0)


## A run is over: no panels over the menu, and the next run starts clean (its wizards announce
## their staffs again when they appear).
func _on_run_ended(_victory: bool) -> void:
	_reset_all()
	_item_hints.clear()
	_quick_slots.clear()
	_refusal_notes.clear()
	for panel in _panels:
		panel.clear_staffs()


## This machine goes back to the main menu (`main_menu_requested`): no panel or menu stays, and
## the main menu becomes the current scene again (Flow takes the run's world away itself). Nothing
## here asks Flow or net/: each does its own part of leaving.
func _on_main_menu_requested(_player: int) -> void:
	_end_staffs = []
	_on_run_ended(false)
	_end_rows.clear()
	_end_due = false
	close_ends()
	# The run's stops went with it (Flow); a seat still waiting says so again in the next room.
	_pad_line.show_seats(0)
	_pause_menu.set_waiting_seats(0)
	_join_selectors.close_all()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene: PackedScene = main_menu
	if scene == null:
		scene = load("res://hud/menus/main_menu/main_menu.tscn") as PackedScene
	var stands: Node = tree.current_scene
	if scene != null and stands != null and not stands.is_queued_for_deletion() and scene.resource_path != "" and stands.scene_file_path == scene.resource_path:
		# Never left yet (somebody gave up on the way into a friend's game): a second one would stand for good.
		return
	var menu: Node = scene.instantiate() if scene != null else null
	if menu == null:
		push_warning("Hud: the main menu could not be made.")
		return
	tree.root.add_child(menu)
	tree.current_scene = menu


func _reset_all() -> void:
	_in_room = false
	_vignette.clear()
	_boss_bar.clear()
	_boss_banner.clear()
	_boss_intro.clear()
	_journey.clear()
	_ending.clear()
	_intro_wait.clear()
	_pause_menu.close_menu()
	for player in PLAYER_COUNT:
		_map_full.close(player)
		_radials[player].close_builder()
		_equipments[player].close_equipment()
		_dev.close(player)
		_merges[player].close_menu()
		_card_hats[player].close_menu()
		_sendoffs[player].close_menu()
		_racks[player].close_menu()
		_smiths[player].close_menu()
		_places[player].close_menu()
		_panels[player].reset()
		_refresh(player)


## A seat's numbers: the panel shows the health (each staff row its own mana, from
## `staff_mana_changed`).
func _on_stats_changed(player: int, health: float, max_health: float, _mana: float, _max_mana: float) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		var before: float = _panels[player].health()
		_panels[player].set_stats(health, max_health)
		if _in_room and before >= 0.0 and health < before:
			_vignette.flash_hit(player, (before - health) / maxf(max_health, 1.0), _joined.count(true))
		if health <= 0.0:
			_map_full.close(player)
			_radials[player].close_builder()
			_equipments[player].close_equipment()
			_dev.close(player)


## What the relics of the actor `actor` do now (`relics_changed`, run loop RL7c): its ward slots kept
## (`RelicEffects.sign_bits`), shown by the panel of the seat that shows it (`step_staffs`).
func _on_relics_changed(actor: int, effects: RelicEffects) -> void:
	if effects == null:
		return
	_relic_signs[actor] = effects.sign_bits()


## The seat says its things anew (the body shown changed, items I8, or its wizard was made again):
## its builder and inventory close, so neither names a staff of the body shown before, and its
## panel's numbers start over (the body's own follow at once).
func _on_inventory_announced(player: int, _body: int) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_map_full.close(player)
		_radials[player].close_builder()
		_equipments[player].close_equipment()
		_dev.close(player)
		# Another body's numbers follow: no hit flash for the change, and none of the last body's
		# mana held or told is read for this one's staff rows (review, items I8).
		_panels[player].forget_health()
		# The purse is the new body's: 0 until its currency bag is said (a body with none says nothing).
		_coins[player] = 0
		_panels[player].set_purse(0, _unspent[player])
		for staff in PlayerPanelScript.STAFF_COUNT:
			_staff_mana[player * PlayerPanelScript.STAFF_COUNT + staff] = INF
			_staff_reserved[player * PlayerPanelScript.STAFF_COUNT + staff] = 0.0
			_panels[player].set_staff_mana(staff, INF, 0.0)




func _on_menu_opened(player: int) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_panels[player].set_menu_open(true)
		_refresh(player)


func _on_menu_closed(player: int) -> void:
	if player >= 0 and player < PLAYER_COUNT:
		_panels[player].set_menu_open(false)
		_refresh(player)


## A seat's staff's mana changed (the player sends whole numbers): its row's mana line, and what a
## press could pay.
func _on_staff_mana_changed(player: int, staff: int, mana: float, max_mana: float) -> void:
	if player >= 0 and player < PLAYER_COUNT and staff >= 0 and staff < PlayerPanelScript.STAFF_COUNT:
		_staff_mana[player * PlayerPanelScript.STAFF_COUNT + staff] = mana
		_panels[player].set_staff_mana(staff, mana, max_mana)


## What a seat's staff's sustained cards hold of its mana.
func _on_mana_reserved(player: int, staff: int, amount: float) -> void:
	if player >= 0 and player < PLAYER_COUNT and staff >= 0 and staff < PlayerPanelScript.STAFF_COUNT:
		_staff_reserved[player * PlayerPanelScript.STAFF_COUNT + staff] = amount


## A press found no cast its mana pays (docs/milestones/cast-timing.md): the seat whose shown body
## it was shows it on that staff's row.
func _on_cast_fizzled(caster: int, staff: int) -> void:
	if spells == null:
		return
	for player in PLAYER_COUNT:
		if spells.view.shown_of_seat(player) == caster:
			_panels[player].staff_fizzled(staff)



# --- The end panels (run loop RL9, docs/milestones/run-loop.md, "The run's end") -------------------

## The run's summary (`run_summary_told`, before the restart to the hub): kept until the hub stands.
func _on_run_summary_told(rows: Array[Dictionary]) -> void:
	_end_rows = rows.duplicate(true)
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	for row: Dictionary in _end_rows:
		var played: RunDefinition = registry.get_resource(RUN_FOLDER, StringName(row.get("run", &""))) as RunDefinition if registry != null else null
		row["run_name"] = played.display_name if played != null else ""
		row["meta"] = _end_meta.duplicate(true)
		row["staffs_home"] = _end_staffs.duplicate()
	_end_meta = {}
	_end_staffs = []
	_end_due = not _end_rows.is_empty()


## A boss's staff hangs on the save's rack (`staff_given`): a line of the run's end.
func _on_staff_given(kept: KeptStaff) -> void:
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	var staff: StaffBase = registry.get_resource(&"wizard", kept.id) as StaffBase if registry != null else null
	if staff != null:
		_end_staffs.append({"staff": staff, "name": staff.shown_name()})


## The run's meta line (`meta_told`, Progression's, at the run's end): kept for the summary that
## follows, the blueprints kept counted, the deeds by their names (`DeedRule.shown_name`; an id the registry lacks, in words).
func _on_meta_told(runedust: int, deeds: Array[StringName], finds: Array[StringName], heartwood: int) -> void:
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript
	var names := PackedStringArray()
	for id: StringName in deeds:
		var deed: DeedRule = registry.get_resource(RegistryScript.META_FOLDER, id) as DeedRule if registry != null else null
		names.append(deed.shown_name() if deed != null else String(id).capitalize())
	# The finds are the blueprints the run kept (MP9): their count.
	_end_meta = {"runedust": runedust, "heartwood": heartwood, "deeds": names, "blueprints": finds.size()}


func _on_hub_changed(in_hub: bool) -> void:
	_in_hub = in_hub
	_show_runedust()
	if not in_hub:
		# Off for a run: the panels of the run before go, and what was given in the hub is no news of this one's.
		_end_staffs = []
		close_ends()


func _on_run_departure_changed(departing: bool) -> void:
	_departing = departing


## The save keeper's word of the slot in play's Runedust balance (a change written, a slot chosen).
func _on_runedust_told(balance: int) -> void:
	if _runedust != null:
		_runedust.set_balance(balance)
		_show_runedust()


## The Runedust counter shown only in the hub with a save in play, its balance read as it lands
## (a quit run's Runedust was the save's as each pile was taken: right at once).
func _show_runedust() -> void:
	if _runedust == null or _save_keeper == null:
		return
	var shown: bool = _in_hub and _save_keeper.has_slot()
	if shown and not _runedust.is_wanted():
		_runedust.set_balance(_save_keeper.runedust(), true)
	_runedust.set_shown(shown)
	var kept: SaveMeta = _save_keeper.meta() if shown else null
	var has_wood: bool = kept != null and kept.knows_heartwood()
	if has_wood:
		_heartwood.set_balance(kept.heartwood, not _heartwood.is_wanted())
	_heartwood.set_shown(has_wood)


## The Runedust counter at the bottom middle, the Heartwood's beside it when it shows, EDGE_MARGIN over the edge (over the
## frame counter when that shows), at their own size (whole pixels). Called every frame while it shows; tests call it.
func step_runedust() -> void:
	if _runedust == null or not _runedust.visible:
		return
	var view: Vector2 = (_runedust.get_parent() as Control).size
	# Over the frame counter when it shows (it sits at the bottom middle too).
	var under: float = _fps.size.y + EDGE_MARGIN if _fps != null and _fps.visible else 0.0
	var wide: float = _runedust.size.x + (_heartwood.size.x + EDGE_MARGIN if _heartwood.is_wanted() or _heartwood.visible else 0.0)
	_runedust.position = Vector2(roundf((view.x - wide) * 0.5), view.y - EDGE_MARGIN - under - _runedust.size.y)
	_heartwood.position = _runedust.position + Vector2(_runedust.size.x + EDGE_MARGIN, _runedust.size.y - _heartwood.size.y)


## One frame of the end panels: each steps, and once the hub stands and the departure's cover is gone,
## each joined seat of the summary gets its panel (not one another machine plays while online: its player
## sees it there, as the ONLINE word says), in its own room of the view; the summary is then
## forgotten (a machine that joins later has none). Called every frame; tests call it.
func step_ends() -> void:
	_open_ends_when_due()
	for end in _ends:
		end.step()


func _open_ends_when_due() -> void:
	if not _end_due or not _in_hub or _departing:
		return
	_end_due = false
	for summary: Dictionary in _end_rows:
		var seat: int = int(summary.get("seat", -1))
		if seat < 0 or seat >= PLAYER_COUNT or not _joined[seat] or (_online and input != null and not _plays_here(seat)):
			continue
		var end: EndPanelScript = _ends[seat]
		end.room = reward_room(seat)
		end.open_panel(summary)
	_end_rows.clear()


## Close every seat's end panel (each rolls up).
func close_ends() -> void:
	for end in _ends:
		end.close_panel()


## The end panel of seat `player` (for tests and screenshots).
func get_end_panel(player: int) -> EndPanelScript:
	return _ends[player]
