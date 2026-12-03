# HUD

## Purpose

Everything the players see and click: panels, the radial spell builder, menus, shared widgets and the one theme. Readable with 4 players on one screen, fully usable with a gamepad.

## Contract

- **Sub-folders:** `panels/` (the autoload `Hud`, `panels.tscn`/`panels.gd`, corner panels, overlays), `builder/` (the radial builder, `builder/rings/` its ring styles), `menus/` (main, pause, inventory, reward), `widgets/` (shared controls), `theme/`.
- **Events both ways.** The HUD shows only what `core/events` state events say, and sends player-intent requests carrying the seat (0–3), never an outcome. It never calls gameplay or names `net/`, sends no state events, and uses only `core/`. Other areas never reach into the HUD; each scene's root script is its own entry.
- **A request the simulation hears is a command:** listed in `InputFrame.COMMAND_NAMES` (core/sim/README.md, "Input"), e.g. `run_requested`, `staff_cards_requested`, `reward_pick_requested`, `quick_use_requested`. The HUD is the one sender of its requests; definitions in `core/events/events.gd`, listeners in [gameplay/README.md](../gameplay/README.md).
- **The HUD hears what the simulation tells through `ViewLater`** (perf plan T4-9, core/sim/README.md "The tick"): `ViewLater.hear(events.bag_changed, _on_bag_changed)` (and `hears`, `unhear`), never `connect`, so a tick's events are heard after its steps; `tests/core/test_view_listeners.gd` fails for a direct connection.
- A request about a body names it by the key `inventory_announced` gave (`body`), so a seat refuses one for a body it no longer shows.
- **No single player:** widgets build on `core/ui_focus`, so a panel takes input only from its owner; only the pause menu pauses the game.
- **Buttons:** staffs on the shoulders (`staff_1`–`staff_4`); `accept` (A), `back` (B), `alternate` (X) are the menus'; `back` opens the builder, `inventory` (Select) the inventory, `pause` (Start) the pause menu; `take` (A, F, Enter; never Space) takes an item. The d-pad never walks: in play it is `quick_use_requested(seat, slot)`, in a menu it steps focus, under the held Y map it moves the teleport pick.
- **Layout pixels at the picture's scale:** lay out in 640×360 layout pixels (drawn 2x); use `PictureGrid.keep_fitted`, `PictureGrid.fit_control`, `PictureGrid.layout_of(viewport)`, never `get_viewport_rect()`.
- **The theme** is `theme/spellmerge_theme.tres` (the project theme). Use it; never style single controls by hand. Player colours: `PlayerLabel1-4`, and a menu's or panel's small corner L (`HudArt.corner_mark`); a menu's quiet fill with no border `MenuPanel` (the pause menu), its rows `BareButton` (words in their outline, no box); the corner panel's margins `OpenPanel` (no background). Buttons, panels and `MenuPanel` have no border; focus is a thin gold line (ART4; `tests/hud/test_panels.gd`). It names no file (no `ext_resource`; `tests/hud/test_title_type.gd`): a look needing one gets a theme of its own beside it (`theme/title_theme.tres`).
- **Accessibility:** readable text, nothing by colour alone (words: DOWN, MENU, WAIT, ONLINE), gamepad everywhere. **Smooth** (docs/STYLE.md): changes step by whole pixels over at least 3 frames.
- **A panel is always the seat's own** staffs and numbers, also while possessing or possessed; a possession is drawn in the world.
- **A staff row's numbers come from Spells' view** (perf plan T4-10e): each frame the panels ask `spells.view` (`SpellsView`, core/README.md, "The spell runtime's view") for the body a seat's panel is about (`shown_of_seat`) and its staffs' next cast, delay left and wind-up (`cast_index`, `cooldown_left`, `is_winding`, `firing_cast`), never the runtime, which a tick on a thread of its own writes while a frame is drawn. What never changes is asked of Spells itself (`component_*`, `staff_view` for a preview); everything else comes as events. `tests/core/test_view_reads_spells.gd` fails on a new question asked of the runtime.
- **A seat's corner on the equal split** (`panels/seat_corners.gd`): each seat's panel, builder, inventory and reward menu sit by `hud_corners_changed` in its own quarter of its pane; two players sharing a half have each their own quarter of it; never on a remote seat's home spot. A panel hides only while its own menu covers it. Tests: `tests/hud/test_seat_corners.gd`, `tests/hud/test_shared_half_menus.gd`.
- **The merge menu** (`menus/merge/merge_menu.gd`, `merge_row.gd`; docs/milestones/run-loop.md, RL6b): at a Spellmerger's stone the item hint says "Merge cards" (`merger_near_changed`; a note with nothing to merge), and the seat's A opens its own menu, a row a pair it may merge (the two copies, the card a level up with its pips, the price, red when short); A on a row sends `card_merge_requested` and waits for `card_merged` or `card_merge_refused`, said in its title. It never pauses, so four players merge at once; it closes on B, `pause`, a boss's intro, or leaving the stone. Smooth: it unrolls and rolls up a step a frame, its height steps as its pairs change, the rim slides between rows. Test: `tests/hud/test_merge_menu.gd`.
- **The armory hint** (`panels/item_hints.gd`, docs/milestones/run-loop.md, RL8): at one of the hub's Armory stands (`armory_near_changed`) the item hint says "Take" and the build's name, its play word under it, and the seat's A sends `starter_pick_requested` (`armory_of`); once it is the seat's pick (`starter_picked`) a note says so ("Brawler picked"). It comes after the merge stone's in the hint's order. Test: `tests/hud/test_armory_hint.gd`.
- **The end panels** (`panels/end/end_panel.gd`, nodes Root/End1 to Root/End4; docs/milestones/run-loop.md, RL9): the HUD keeps the run's summary (`run_summary_told`, view only) and, once the hub stands (`hub_changed`) and the loading screen is gone (`run_departure_changed`), opens each joined seat's panel in its own room of the view: VICTORY or DEFEAT, the run's time, the seat's stats and, while several played, the party's best of each in words ("best: you", "best 310 P2"). It takes no focus and stops nothing (the builder and the inventory open over it; the hub plays on). A seat another machine plays (online, the ONLINE word's rule) gets none here. That seat's A closes it and still does what A does there (an Armory pick, an item taken), so no press is lost; anyone stepping on the teleporter (`start_stone_changed`) closes every one; the summary opens once and the main menu forgets it, so a machine that joins in the hub afterwards has none. Smooth: it unrolls and rolls up a step a frame. Test: `tests/hud/test_end_panel.gd`.
- **The reward menu never opens by itself** (`menus/reward/reward_menu.gd`, the owner, 2026-11-19): a present seat's A at its reward item (`reward_near_changed`) opens that offer; a seat that was away opens its oldest waiting offer with A when nothing else takes A (`waiting_away`).
- **The corner panels are drawn once** (`widgets/cached_view.gd`, `CachedView`): a widget changes its look only through `queue_redraw` (no bare `modulate`, no TIME shader) and only when its pixels change; what moves every frame goes on the live layer (`PlayerPanel._draw_live`). Test: `tests/hud/test_cached_view.gd`.
- **Frames at the art's detail** (ART4): a frame, a slot's edge or a line's trough drawn in code goes through `widgets/hud_art.gd` (`HudArt.frame`, `tile`, `dashed_tile`, `trough`, `line_fill`, `meter`, `rule`, `drop_shadow`, `corner_mark`), which draws in art pixels (half a layout pixel: a one-picture-pixel Outline, corners cut, lit top-left, palette ramps); places and sizes stay whole layout pixels. The corner panel has no frame and no background (the owner, 2026-11-27): its parts sit on the game with their own outlines and hard shadows, its player told by the corner mark in the player's ramp (`player_panel.gd`). The menus and big panels the same way (ART4 part 2): no box round the builder's or the inventory's lines (troughs, `meter`) or info (a `rule` along its top), none round the reward menu (its cards keep their outlines), the boss bar a trough, the boss's dialog box a dark field with a rule; a menu over the game keeps only a light backdrop, its words in their outline (the owner, 2026-11-27: the builder's and the inventory's quarter, `RadialMenu.SHADE`; the pause menu's `MenuPanel`). Test: `tests/hud/test_hud_art.gd`. **The HUD's own icons** (ART4 part 3) are pixel art at the same detail, baked as `PixelShape`s (core/display): the action glyphs (`widgets/action_glyph.gd`: key caps on their lip, bumpers, triggers, shaded face buttons, the PlayStation symbols from their strokes, the mouse and the d-pad), the quick cross's digits (in their Outline, no box). The cursor and the markers are Feel's and the player's look, drawn the same way: the aim reticle (`StaffLook`), the teammate and foe markers, the map's wizard dots and its teleport pick.
- **Draw calls and glyphs:** icons come from `widgets/icon_atlas.gd` (`IconAtlas.region_of`, uploaded by `TextureUpload`); draw shapes, then icons, then text. A label at a new font size or outline adds its pair to `GlyphWarmup.GAME_SIZES`.
- **Sounds and rumbles:** the HUD never plays a sound or names Audio; it sends `ui_sound_requested(id)` (`UiSounds`: `ui_choose`, `ui_back`, `ui_deny`) and rumbles with `UiHaptics`; one press is one sound or rumble; moving is felt, not heard. Test: `tests/hud/test_ui_sounds.gd`.
- **Menus show mirrors, hold no rules:** the builder and inventory read `widgets/inventory_mirror.gd` (`bag_changed`, `owned_staff_changed`, `hands_changed`, forgotten on `inventory_announced`); both use the shared `widgets/radial_menu.gd`. **A card's level** (run loop RL6a) is told with its stack (`bag_changed`'s `levels`, a plan's `levels`): a card at each level is a tile and an entry of its own, asked for at its level (`staff_change_requested`'s `level`, `staff_cards_requested`'s `levels`, `bag_drop_requested`'s `level`), and drawn with its pips (`widgets/level_pips.gd`, none at the first level).
- **Settings:** a new saved setting takes its default from core/settings, saves under its key, and is sent on its core event when changed (and on bind only if not default). A setting that changes the game is a run rule, sent as a command (`shot_cap_requested`). A setting the game reads once as it starts (the Performance tab's "Simulation thread (experimental)", `SimThreadSetting`, perf plan T4-11j) is saved and sent nowhere: its row says "(next start)" while the saved choice is not the game's ("(after reload)" on the web, `sim_thread_later`), and it is made only where it applies (`sim_thread_shown`: a build with threads, the desktop's and, since the owner's word of 2026-12-03, the web's).

## The words for playing online

`widgets/online_words.gd` is the one place playing online is worded: reasons come as `OnlineWhy` names with facts (`core/events/online_why.gd`), never sentences; the main menu's online box and `widgets/online_line.gd` ask `OnlineWords.said` and `OnlineWords.line`. A new `OnlineWhy` name needs its sentence here (`tests/hud/test_online_words.gd`). The altar's code is Feel's (`gameplay/feel/altar_code.gd`).

## Allowed files

`.gd`, `.tscn`, `.tres`, UI art (`.png`, `.svg`), plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB for anything else. Typed GDScript only; no banned APIs. Tests go in `tests/hud/`.

## Steps

1. Reuse widgets from `widgets/` before adding new ones.
2. Add UI art lines to `art/manifest.json`.
3. Run the checks below, then open a PR using the template, with a screenshot or short GIF.

## Example to copy

- A menu button: `hud/menus/main_menu/` (Play sends `hub_requested(0)` and nothing else; test `tests/gameplay/flow/test_flow.gd`).
- A panel: `hud/panels/player_panel/` (gets numbers through methods, listens to nothing, styles through theme variations); container `hud/panels/panels.gd`; tests `tests/hud/test_panels.gd`, `tests/hud/test_staff_strip.gd`.
- The builder: `hud/builder/` (`tests/hud/test_radial_*.gd`). Its tree shows each card a relic grafted on a carrier (run loop RL7a: a row's `grafts`) after that row's own tiles, framed in gold with the relic's small icon in its corner (the view's `relic_icons`); a graft is no slot, and a new one opens in stepped frames (`tree_view.gd`, `GRAFT_STAGES`). Its preview hands the plan's `relics` back to `Spells.staff_view`. A ring style is one file in `builder/rings/`, its test, and its entry in `PauseMenu.Ring` and `panels.gd`.
- A ring menu: `hud/menus/inventory/` (`tests/hud/test_inventory_menu.gd`).
- A page menu: `hud/menus/pause/` (one UIFocus list, answering only signals naming its player; `tests/hud/test_pause_menu.gd`).
- More tests: `tests/hud/` (`test_quick_use`, `test_map_picker`, `test_key_count`, `test_cheat_code`, `test_boss_intro`, ...); screenshots `tests/screenshots/shot_*.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

- Is it readable with 4 players at 1× on a small screen?
- Can it be fully used with a gamepad, and does each panel respond only to its owner?
- Does it reuse the shared theme and widgets?

History and reasons: [docs/history/hud-README.md](../docs/history/hud-README.md).
